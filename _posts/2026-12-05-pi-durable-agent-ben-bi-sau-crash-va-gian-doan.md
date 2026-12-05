---
title: "Pi Durable: Agent bền bỉ qua crash và những lần gián đoạn"
description: "Tìm hiểu Pi Durable của Earendil Works: Harness, Conversation, Scheduler, Session và Storage, cơ chế commit nguyên tử, phục hồi sau crash và các lưu ý khi triển khai."
date: 2026-12-05 09:30:00 +0700
categories:
  - AI & Agent
  - Coding Agent
tags:
  - pi-durable
  - durable-execution
  - agent-harness
  - scheduler
  - crash-recovery
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Chào anh em yêu công nghệ! Sau bài về kiến trúc Pi Coding Agent, hôm nay mình đi tiếp sang một "người anh em" thú vị của nó: **Pi Durable** (`@earendil-works/pi-durable`), cũng do **Earendil Works** phát triển. Đây là một harness giúp agent chạy bền bỉ: tiến độ được lưu lại từng bước, nên dù tiến trình chết giữa chừng, ứng dụng vẫn mở lại được cuộc hội thoại và làm tiếp. Gói hiện ở phiên bản 1.7.0 và vẫn được đánh dấu **Experimental**, nghĩa là API có thể còn thay đổi giữa các bản.

---

### I. Pi Durable dùng để làm gì?

Pi Durable là một **harness** giúp ứng dụng quản lý các cuộc hội thoại (`Conversation`), điều phối công việc của agent và lưu tiến độ vào `Storage`.

Nếu so với Pi Coding Agent thì trọng tâm khác nhau khá rõ. Ở Pi Coding Agent, trọng tâm là vòng lặp tương tác với model. Ở Pi Durable, trọng tâm là **cuộc hội thoại** và những công việc đang diễn ra trong đó.

Một cuộc hội thoại có thể gồm nhiều **run**. Mỗi run bắt đầu khi agent tiếp nhận một input và kết thúc khi có kết quả cho lượt đó. Trong một run, harness điều phối một hoặc nhiều `Task`, chẳng hạn một task gọi model, một task thực thi tool, rồi một task gọi lại model với kết quả của tool.

#### Khi nào nên dùng Pi Durable?

Pi Durable phù hợp khi agent cần **tiếp tục công việc sau gián đoạn**. Với storage bền vững, ứng dụng có thể mở lại hội thoại và tiếp tục từ tiến độ đã lưu. Một vài tình huống điển hình:

- **Một bước rất lâu mới xong**: ví dụ crawl dữ liệu, xử lý văn bản hàng loạt.
- **Khoảng cách giữa hai bước rất dài**: ví dụ AI nhắc lịch, AI phỏng vấn.
- **Công việc gồm nhiều bước**: ví dụ một agent phân tích thị trường, rồi viết báo cáo, rồi đề xuất phương án.
- **Nhiều nhiệm vụ cần xử lý đồng thời**: ví dụ muốn agent vừa nhắc lịch vừa xử lý email.

Hiểu được "dùng để làm gì" rồi, câu hỏi tiếp theo là bên dưới nắp ca-pô, những bộ phận nào cùng làm nên khả năng bền bỉ này.

### II. Kiến trúc của Pi Durable

Harness của Pi Durable quản lý các conversation và điều phối công việc bên trong mỗi conversation. Có hai thành phần chính hỗ trợ:

- **Scheduler** quyết định task nào có thể chạy.
- **Session** gom những thay đổi cần ghi cùng nhau, còn **Storage** lưu chúng để ứng dụng có thể mở lại hội thoại và tiếp tục công việc.

Sơ đồ dưới đây cho thấy toàn cảnh cách các thành phần này nối với nhau.

![Kiến trúc tổng thể của Pi Durable](pid-architecture.png)
*Harness, Scheduler, Session, Writer và Storage phối hợp xung quanh một conversation.*

#### Một run có gọi tool diễn ra thế nào?

Để thấy các mảnh ghép vận hành ra sao, hãy theo dõi một run cụ thể. Trong ví dụ dưới đây, A và C là hai `GenerationTask` phụ trách hai lượt gọi model. B là `ToolTask` thực thi yêu cầu mà model đưa ra ở lượt đầu.

![Một run có gọi tool: A, B, C](pid-run-with-tool.png)
*Chuỗi task A → B → C trong một run có gọi tool.*

Đi theo sơ đồ, ta có 5 bước:

1. **Ứng dụng gửi input vào conversation.** Khi conversation đang rảnh, Session ghi tin nhắn và tạo task A trong cùng một commit để bắt đầu run. Khi conversation đang bận, input mới mặc định vào hàng đợi.
2. **Scheduler chạy A.** Sau khi nhận thông báo commit, Scheduler thấy A đủ điều kiện chạy. A dựng ngữ cảnh từ lịch sử hội thoại, chuẩn bị danh sách tool rồi gửi request đến model.
3. **Model yêu cầu gọi tool.** Trong cùng một commit, A lưu yêu cầu của model, tạo task B và chuyển trạng thái của mình sang `waiting`. Scheduler nhận thông báo và cho B chạy.
4. **B ghi kết quả, A tiếp tục.** B thực thi tool và ghi kết quả vào conversation. Khi B hoàn tất, Scheduler đánh thức A. A tạo task C để xử lý lượt gọi model kế tiếp rồi kết thúc.
5. **C gọi model với kết quả của B.** Scheduler chạy C. Lúc này, ngữ cảnh gửi đến model đã có kết quả của tool. Nếu model đưa ra câu trả lời cuối cùng, C ghi câu trả lời thành một `entry` trong conversation và kết thúc run. Ứng dụng nhận ID của entry để đọc nội dung.

Chú ý rằng ở mỗi bước, trạng thái đều được ghi qua commit. Vậy một commit thực sự được lưu và phục hồi như thế nào? Đó là phần thú vị nhất.

#### Từ một lần commit đến lúc phục hồi

Hình dưới đây đi qua hành trình của một commit, từ lúc được gom lại cho đến lúc hệ thống khởi động lại và khôi phục các task dang dở.

![Từ commit nguyên tử đến phục hồi sau crash](pid-commit-recovery.png)
*Session gom batch, Writer đẩy xuống Storage, Scheduler khôi phục task khi mở lại.*

1. **Session gom các thay đổi cần ghi cùng nhau.** Với một commit thông thường có dữ liệu cần ghi, Session tạo một `Tx`. Một batch có thể gồm entry mới, task mới, thay đổi trạng thái hoặc checkpoint của task và nội dung document đã sửa. Session chuyển batch sang Writer.
2. **Writer gửi dữ liệu xuống Storage.** Mỗi lượt ghi có thể gồm nhiều batch đang chờ (cơ chế group commit). Storage ghi từng batch một cách nguyên tử và xác nhận bằng số thứ tự `seq` riêng. Với commit thông thường, Session nhận xác nhận rồi mới thông báo thay đổi cho Scheduler và watcher.
3. **Scheduler khôi phục các task còn dang dở.** Khi ứng dụng gọi `Harness.open()` ở chế độ ghi, Scheduler nạp các task chưa kết thúc. Task còn ở trạng thái `running` được đưa về `pending`, giữ checkpoint đã lưu và tăng bộ đếm `restarts`. Sau đó, `Harness.resume()` bật Scheduler để các task đủ điều kiện tiếp tục theo quy tắc phục hồi tương ứng.

Nhờ quy tắc "ghi xong mới thông báo", không ai nhìn thấy một thay đổi mà Storage chưa lưu. Đó cũng là nền tảng của khả năng phục hồi.

#### Theo dõi cùng một conversation từ nhiều giao diện

Một ưu điểm nữa của thiết kế này là nhiều giao diện có thể cùng "xem" một conversation. Mỗi giao diện gọi `conversation.watch()`, hiển thị trạng thái ban đầu từ `watch.value`, rồi gọi `watch.start()` để nhận các thay đổi tiếp theo. Giao diện đọc `entries` để hiển thị lịch sử hội thoại và `docs["pi.live"]` để hiển thị tiến độ. Với *deferred commit*, watcher có thể thấy tiến độ trước khi Storage ghi xong.

Trong lúc theo dõi, người dùng có thể gửi `steer` để điều hướng run hiện tại, hoặc xếp hàng một `follow-up` cho lượt sau.

![Nhiều giao diện cùng theo dõi một conversation](pid-watch.png)
*Nhiều giao diện cùng watch một conversation, kèm steer và follow-up.*

Đến đây ta đã nắm cơ chế bên trong. Giờ hãy đứng từ phía ứng dụng để xem toàn bộ luồng được dùng ra sao trong thực tế.

### III. Luồng hoạt động từ phía ứng dụng

Sơ đồ sau minh họa cách một ứng dụng mở lại harness, cho phép công việc dang dở tiếp tục và gửi yêu cầu qua conversation. Sau khi Scheduler được bật, ứng dụng có thể tiếp nhận input trong khi các task cũ tiếp tục chạy.

```mermaid
flowchart TD
    A([Ứng dụng khởi động]) --> B["1. Chuẩn bị registry<br/>Cài các extension và tool cần dùng"]
    B --> C["2. Mở Harness với Storage, models, registry và env<br/>Ví dụ về Storage bền vững gồm SQLite, JSONL và Durable Object"]
    C --> D{Đã có conversation gốc?}
    D -- Chưa --> D1[Tạo conversation]
    D -- Có --> D2[Mở lại conversation đã lưu]
    D1 --> E[Gán model cho conversation]
    D2 --> E
    E --> F["3. Bật Scheduler bằng harness.resume()"]

    F --> G[Tiếp tục các task đủ điều kiện từ checkpoint đã lưu]
    G --> G2{Với tool bị ngắt sau khi ghi intent,<br/>cả hai replay policy đều là safe?}
    G2 -- Có --> G3[Cho phép chạy lại tool]
    G2 -- Không --> G4["Trả lỗi interrupted cho model<br/>để model quyết định bước tiếp theo"]

    F --> H["4. Gửi input bằng submit() kèm requestId"]
    H --> I{requestId đã có trong conversation?}
    I -- Có --> I1[Trả về submission đã có]
    I -- Chưa --> I2[Ghi nhận yêu cầu mới trong một commit nguyên tử]
    I1 --> J["Gọi wait() trên submission"]
    I2 --> J
    J --> K([Nhận kết quả])
```

#### Những điểm cần nhớ khi triển khai

- **Gửi lại yêu cầu sau khi mất kết nối.** Client dùng lại cùng `requestId` trong cùng conversation. Harness trả về submission đã ghi nhận, kể cả khi yêu cầu vẫn đang xếp hàng.
- **Chuẩn bị môi trường cho tool.** Registry chứa các định nghĩa do extension cài đặt, chẳng hạn tool `read` trong README. Ứng dụng cần nạp lại những tool mà task dang dở còn dùng. Ở mỗi lần gọi, hàm `env` cung cấp môi trường thực thi (`ExecutionEnv`) để tool biết đọc tệp hoặc chạy lệnh ở đâu.
- **Phân biệt retry của model với replay của tool.** Nếu tiến trình dừng giữa một model request, request đó có thể được gửi lại theo chính sách retry. Nếu tool đã ghi intent trước khi bị ngắt, việc chạy lại đòi hỏi cả policy đã lưu lẫn policy hiện tại đều là `safe`. Với tác động bên ngoài, dịch vụ nhận yêu cầu cần bảo đảm idempotency để tránh thực hiện cùng một thao tác hai lần.
- **Chia sẻ trạng thái qua `Document`.** Agent có thể lưu danh sách việc cần làm, kế hoạch hoặc tiến độ vào document. Các lượt xử lý sau và giao diện đều có thể đọc dữ liệu này.

### Thực hành cùng Pi Durable

Cách nhớ lâu nhất vẫn là tự chạy thử. Mình đã gom tài liệu thực hành, report và danh sách tài liệu chọn lọc vào một repo công khai: [XTcode3101/study-pi-durable](https://github.com/XTcode3101/study-pi-durable).

Gợi ý lộ trình:

1. Đọc [README của Pi Durable](https://github.com/earendil-works/pi/blob/main/packages/durable/README.md) (Quick Start và mục Concepts) để nắm khung.
2. Đọc [đặc tả `docs/spec.md`](https://github.com/earendil-works/pi/blob/main/packages/durable/docs/spec.md) để hiểu hợp đồng Session, Storage và Task cùng quy tắc commit.
3. Chạy thử một agent với `Harness.open`, `root()`, `submit()` và `wait()` theo Quick Start, rồi thử tắt tiến trình giữa chừng và mở lại để quan sát cơ chế phục hồi.
4. Muốn vận hành thật, xem cách chạy Pi Durable trong [Hatchet](https://docs.hatchet.run/cookbooks/pi-durable-coding-agent). Lưu ý Pi Durable không có khóa liên tiến trình, nên mỗi storage cần đúng một owner.

### Tài liệu tham khảo

**Tài liệu chính thống**

- [README của @earendil-works/pi-durable](https://github.com/earendil-works/pi/blob/main/packages/durable/README.md) (v1.7.0).
- [docs/spec.md](https://github.com/earendil-works/pi/blob/main/packages/durable/docs/spec.md): đặc tả chuẩn về Session, Storage và Task.
- [docs/group-commit.md](https://github.com/earendil-works/pi/blob/main/packages/durable/docs/group-commit.md): thiết kế group commit của Writer.
- [CHANGELOG.md](https://github.com/earendil-works/pi/blob/main/packages/durable/CHANGELOG.md): các thay đổi breaking giữa các phiên bản.
- [docs/suspendable](https://github.com/earendil-works/pi/tree/main/packages/durable/docs/suspendable): task có thể tạm dừng, nền của sleep/wait trong tool.
- [Repo earendil-works/pi](https://github.com/earendil-works/pi) (monorepo, Pi Durable nằm ở `packages/durable`).

**Hướng dẫn thực hành**

- [Durable Coding Agent, Hatchet Docs](https://docs.hatchet.run/cookbooks/pi-durable-coding-agent).
- [Pi, Cloudflare Agents docs](https://developers.cloudflare.com/agents/harnesses/pi/) và [changelog 2026-10-02](https://developers.cloudflare.com/changelog/post/2026-10-02-pi-harness/).
- [How to build agents that survive crashes with Pi Durable](https://flaviocopes.com/pi-durable/), Flavio Copes.
- [Scheduling Work with Pi, Vercel Docs](https://vercel.com/docs/schedules/agents/pi): đây là `durable-harness/pi` của Vercel, khác với Scheduler nội bộ của Pi Durable.

**Bài phân tích và thảo luận**

- [making every harness durable](https://vercel.com/blog/making-every-harness-durable), Vercel.
- [What Durable Agent Harnesses Actually Guarantee: Pi Durable in Context](https://redreamality.com/blog/pi-durable-agent-harness-durable-execution/).
- [Pi Durable, Explained, Pi Pocket](https://tannermidd.github.io/pi-pocket/durable.html).
- [Thảo luận trên Hacker News](https://news.ycombinator.com/item?id=49925969).

---

### Lời kết

Tóm lại, Pi Durable biến một agent "chạy một mạch rồi mất sạch khi lỗi" thành một hệ thống có thể dừng và đi tiếp:

- **Harness** quản lý các conversation, **Scheduler** quyết định task nào chạy, **Session** và **Storage** lưu tiến độ.
- Mỗi commit là **nguyên tử** và chỉ được thông báo sau khi Storage đã lưu.
- Sau crash, task `running` quay về `pending`, giữ checkpoint và tăng `restarts`.
- `requestId` giúp gửi lại yêu cầu an toàn, còn replay policy và idempotency giúp kiểm soát tác động bên ngoài của tool.

Nếu agent của bạn phải chạy lâu, nhiều bước hoặc cách quãng, Pi Durable rất đáng thử, nhưng nhớ rằng gói vẫn đang ở trạng thái Experimental. Còn anh em thì sao, bạn đang xử lý chuyện agent bị gián đoạn giữa chừng bằng cách nào? Chia sẻ ở phần bình luận nhé, hẹn gặp lại ở bài sau!
