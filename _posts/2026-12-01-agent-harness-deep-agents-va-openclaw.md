---
title: "Agent = Model + Harness: Tổng quan Deep Agents"
description: "Agent = Model + Harness: mổ xẻ 4 trụ cột Execution Environment, Context, Delegation, Steering của Deep Agents và so sánh với OpenClaw."
date: 2026-12-01 07:20:00 +0700
categories:
  - AI & Agent
  - LangChain
tags:
  - deep-agents
  - agent-harness
  - langchain
  - context-engineering
  - subagent
  - openclaw
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Chào anh em yêu công nghệ! Hôm nay mình cùng "mở nắp ca-pô" của **Deep Agents** — thư viện mã nguồn mở do đội ngũ **LangChain** phát triển, ra mắt từ giữa năm 2025 và được xây trên nền LangGraph. Nói gọn, Deep Agents cung cấp sẵn một bộ "harness" hoàn chỉnh để anh em dựng những agent có thể lập kế hoạch, thao tác file, chia việc cho subagent và chạy các tác vụ dài hơi mà không phải tự viết lại từ đầu toàn bộ phần khung bao quanh LLM.

---

## Agent Harness: lớp vỏ biến một LLM thành Agent

Một LLM, dù thông minh đến đâu, về bản chất vẫn chỉ làm được một việc: nhận văn bản vào và sinh văn bản ra. Nó không tự đọc được file, không tự gọi API, không nhớ gì sau khi phiên kết thúc. Vậy làm sao để biến "cỗ máy sinh chữ" ấy thành một agent có thể tự mình hoàn thành nhiệm vụ nhiều bước?

Câu trả lời nằm ở **Agent Harness** — lớp phần mềm bao quanh mô hình ngôn ngữ. Harness điều phối vòng lặp qua lại giữa model và môi trường bên ngoài: nó cung cấp và thực thi các công cụ, quản lý ngữ cảnh và trạng thái, kiểm soát quá trình thực thi, đồng thời áp đặt các giới hạn và ghi nhận lại toàn bộ hoạt động của agent.

Hình minh họa dưới đây cho thấy rất trực quan: model nằm ở trung tâm, còn harness là cả "vòng đai" bao quanh với skills, tools, context, subagents, system prompt và memory.

![Agent = Model + Harness: model ở trung tâm, bao quanh là skills, tools, context, subagents, system prompt, memory](harness-deepagent-image8.png)
*Model là bộ não, còn harness là toàn bộ cơ thể và giác quan giúp bộ não ấy hành động.*

Từ đó, ta có thể khái quát bằng một công thức rất gọn:

> **Agent = Model + Harness**

Trong đó, hai vế đảm nhận hai vai trò tách bạch:

- **Model** chịu trách nhiệm suy luận và quyết định hành động tiếp theo.
- **Harness** chịu trách nhiệm cung cấp môi trường và các cơ chế cần thiết để model thực hiện những quyết định đó một cách có kiểm soát.

Điều thú vị là khái niệm harness **không có một cấu trúc cố định** — mỗi framework, mỗi hệ thống agent lại tổ chức nó theo cách riêng, với các mảnh ghép như quản lý context, tool, memory, state và cơ chế điều phối thực thi. Chẳng hạn, LangChain/LangGraph cung cấp cho anh em đủ loại "viên gạch" để tự xây harness: prompt, message, tool, memory, checkpointer và state.

Deep Agents thì đi xa hơn một bước: thay vì để anh em tự lắp ráp, nó tổ chức các chức năng của harness thành **bốn trụ cột** rõ ràng:

- **Execution Environment** – cung cấp môi trường và khả năng để agent thực thi hành động.
- **Context** – cung cấp và quản lý thông tin mà agent cần trong quá trình suy luận.
- **Delegation** – cho phép agent phân chia nhiệm vụ và giao việc cho các agent hoặc subagent khác.
- **Steering** – định hướng, kiểm soát và giới hạn hành vi của agent trong quá trình thực thi.

Bốn trụ cột này tạo thành nền móng của Deep Agent Harness, giúp agent không chỉ biết suy luận mà còn biết thực thi, duy trì ngữ cảnh, chia việc và vận hành dưới các cơ chế kiểm soát phù hợp. Giờ hãy lần lượt đi qua từng trụ cột một.

## Execution Environment: nơi Agent thực sự "ra tay"

Một agent chỉ biết nghĩ mà không biết làm thì chẳng khác gì một nhà tư vấn ngồi phòng lạnh. Trụ cột đầu tiên — **Execution Environment** — chính là môi trường trao cho agent đôi tay để thực thi hành động, xử lý dữ liệu và tương tác với hệ thống. Nó được dựng lên từ ba thành phần cơ bản:

- **Tools**: các công cụ để agent thực hiện hành động.
- **Backend**: môi trường và cơ chế thực thi các thao tác của agent.
- **Interpreter**: workspace trong bộ nhớ cho phép agent thực thi code và xử lý logic ngay trong agent loop.

### 1. Tools

Deep Agents cho phép agent sử dụng các tool do người dùng tự cung cấp, bao gồm **custom tools** và **MCP tools**. Nhưng ngay cả khi anh em chưa khai báo gì, agent cũng không "tay trắng": thư viện đã tích hợp sẵn một bộ **built-in tools** phục vụ thao tác filesystem và điều phối tác vụ, tùy theo backend và cấu hình.

Bảng dưới đây liệt kê những tool mặc định được cài sẵn khi tạo agent — từ `ls`, `read_file`, `write_file`, `edit_file` đến `glob`, `grep`, `execute` và đặc biệt là `task` để sinh subagent.

![Danh sách built-in tools mặc định của Deep Agents: ls, read_file, write_file, edit_file, delete, glob, grep, execute, task](harness-deepagent-image6.png)
*Bộ công cụ "đồ nghề" mặc định của một Deep Agent — lưu ý `execute` chỉ khả dụng với sandbox backend.*

Có công cụ trong tay rồi, câu hỏi tiếp theo là: khi agent gọi `write_file`, file ấy thực sự được ghi vào đâu? Đó là việc của Backend.

### 2. Backend

**Backend** là lớp cung cấp môi trường và cơ chế thực thi cho agent. Deep Agents hỗ trợ nhiều loại backend: filesystem, shell (tùy chọn) và sandbox (môi trường thực thi cô lập).

Chính backend quyết định cách các thao tác như đọc/ghi file, tìm kiếm dữ liệu hay chạy lệnh Bash được thực hiện ra sao. Đi kèm với đó, Deep Agents còn hỗ trợ cấu hình **permission** để kiểm soát chặt những thao tác mà agent được phép làm trên từng backend.

Nhìn vào bảng dưới, anh em sẽ thấy dải lựa chọn khá rộng: từ backend mặc định lưu file trong state của LangGraph, đến filesystem cục bộ, store bền vững xuyên thread, sandbox cô lập, local shell, và cả Composite backend cho phép định tuyến từng đường dẫn tới backend khác nhau.

![Các loại backend Deep Agents hỗ trợ: Default, Local filesystem, Durable store, Context Hub, Sandbox, Local shell, Composite](harness-deepagent-image1.png)
*Mỗi backend là một sự đánh đổi giữa mức độ bền vững, mức độ cô lập và độ linh hoạt.*

### 3. Interpreter

Thành phần cuối cùng của Execution Environment là **Interpreter** — một workspace lập trình **in-memory** nằm ngay bên trong agent loop. Tại đây, agent có thể viết và thực thi code để tính toán, xử lý dữ liệu, kết hợp nhiều tools, giữ các trạng thái trung gian và — điểm rất đáng giá — tự kiểm soát thông tin nào được trả về cho model.

Đến đây chắc anh em sẽ thắc mắc: đã có Shell/Sandbox rồi thì cần Interpreter làm gì? Thực ra hai thành phần này phục vụ hai mục đích khác nhau:

- **Shell/Sandbox** tập trung vào việc cho agent tương tác với một môi trường thực thi **bên ngoài**: chạy command, cài dependency, thao tác với file.
- **Interpreter** tập trung vào việc thực thi **logic**, phối hợp tools và xử lý dữ liệu **ngay trong agent loop**.

Với Interpreter, agent có thể viết code để gọi các tool hoặc gọi subagent theo cấu hình — mở đường cho những workflow động mà ta sẽ gặp lại ở phần Delegation.

## Context: Agent cần biết gì, và biết vào lúc nào?

Có đôi tay rồi, nhưng một agent làm việc tốt hay dở lại phụ thuộc phần lớn vào những gì nó "nhìn thấy" trong đầu. **Context** là tập hợp thông tin và hướng dẫn được cung cấp cho agent trong quá trình thực thi, giúp nó hiểu nhiệm vụ, nắm trạng thái hiện tại và đưa ra quyết định phù hợp.

Trong Deep Agents, context có thể đến từ nhiều nguồn, với bốn cơ chế quan trọng:

- **Profiles**: cấu hình harness dành riêng cho một model hoặc provider, cho phép tùy chỉnh system prompt, tool descriptions, tools, middleware và cấu hình subagent.
- **Skill**: các hướng dẫn chuyên biệt giúp agent thực hiện một loại tác vụ cụ thể.
- **Memory**: thông tin được lưu từ các tương tác hoặc phiên làm việc trước và được đưa vào context khi cần.
- **Retrieved Context**: thông tin agent truy xuất trong quá trình thực thi thông qua tools, MCP, search, database, RAG...

Gói gọn tất cả lại là khái niệm **Context Engineering** — quá trình lựa chọn, tổ chức và cung cấp **đúng thông tin và tools, dưới đúng định dạng, vào đúng thời điểm** để agent thực hiện nhiệm vụ một cách đáng tin cậy. Hãy xem từng cơ chế góp phần vào bức tranh này thế nào.

### 1. Profiles

Mỗi model có "tính nết" riêng: prompt hợp với model này chưa chắc đã hợp với model kia. **Profiles** sinh ra để giải quyết đúng chuyện đó — chúng là các cấu hình giúp tùy chỉnh cách Deep Agents khởi tạo model và vận hành harness theo từng model hoặc provider cụ thể. Có hai loại profile chính.

**Harness Profile** tùy chỉnh hành vi của harness cho một model/provider, bao gồm system prompt, tool descriptions, tools, middleware và cấu hình general-purpose subagent. Điểm hay là các thiết lập này được **tự động áp dụng** khi agent dùng model/provider tương ứng, không cần sửa code khởi tạo agent. Bảng dưới tóm tắt các thành phần có thể cấu hình:

![Các thành phần của Harness Profile: base_system_prompt, system_prompt_suffix, tool_description_overrides, excluded_tools, excluded_middleware, extra_middleware, general_purpose_subagent](harness-deepagent-image7.png)
*Harness Profile cho phép "tinh chỉnh" gần như mọi lớp của harness theo từng model.*

**Provider Profile** thì cấu hình các tham số mặc định khi khởi tạo model, như `temperature`, `timeout` và các logic xử lý trước khi khởi tạo. Provider Profile **không thay đổi harness**, mà chủ yếu phục vụ việc đóng gói integration, thiết lập giá trị mặc định hoặc tính toán cấu hình tại runtime:

![Các thành phần của Provider Profile: init_kwargs, pre_init, init_kwargs_factory](harness-deepagent-image3.png)
*Provider Profile chỉ can thiệp vào khâu khởi tạo model, không đụng tới harness.*

Có thể hiểu đơn giản:

- **Harness Profile** → cấu hình agent/harness **hoạt động** như thế nào.
- **Provider Profile** → cấu hình model được **khởi tạo** như thế nào.

### 2. Skill

Một trong những "kẻ thù" lớn nhất của agent là **context bloat** — nhồi quá nhiều hướng dẫn vào context ngay từ đầu khiến model loãng sự chú ý và tốn token. **Skills** né tránh vấn đề này bằng cơ chế nạp theo nhu cầu: khi agent khởi động, nó chỉ thấy phần tóm tắt của từng skill; chỉ khi nhận ra một task cần đến skill nào, agent mới đọc file `SKILL.md` để nạp đầy đủ hướng dẫn vào context.

Skills còn có thể chia sẻ giữa nhiều agent/project, và một agent có thể kết hợp nhiều skill, mỗi skill đảm nhiệm một capability riêng. Một skill thường gồm các thành phần sau:

- **Name**: tên định danh của skill.
- **Description**: mô tả ngắn gọn capability của skill và khi nào agent nên dùng nó. Đây là phần **quan trọng nhất** để agent quyết định có cần load skill hay không.
- **Instructions**: hướng dẫn chi tiết cách thực hiện task, quy trình, các bước cần tuân thủ và nguyên tắc liên quan.
- **Resources**: các tài nguyên skill cần dùng, chẳng hạn:
  - **Tools**: các tool/API/MCP tool cần thiết.
  - **Files**: file dữ liệu, template hoặc cấu hình.
  - **References**: tài liệu tham khảo, documentation hoặc knowledge base.
  - **Scripts**: các script/code có sẵn để agent thực thi.
- **Examples**: ví dụ về input/output hoặc cách dùng skill trong các tình huống điển hình.
- **Constraints / Rules**: các giới hạn, điều kiện hoặc quy tắc agent phải tuân thủ khi dùng skill.
- **Dependencies**: các skill, tool, package hoặc tài nguyên khác mà skill phụ thuộc.
- **Output format**: quy định cấu trúc hoặc định dạng đầu ra agent cần tạo.
- **Directory structure**: cấu trúc thư mục chứa `SKILL.md` và các resource đi kèm.

Cấu trúc thư mục điển hình của một skill trông như sau — `SKILL.md` làm "cửa chính", còn references, scripts, templates và assets là các "phòng chức năng" phía sau:

![Cấu trúc thư mục của một skill: SKILL.md, references/, scripts/, templates/, assets/](harness-deepagent-image5.png)
*Một skill được đóng gói gọn gàng, dễ chia sẻ giữa nhiều agent và project.*

### 3. Memory

Skills giúp agent biết "cách làm", còn **Memory** giúp agent "nhớ chuyện cũ". Memory cho phép agent ghi nhớ và sử dụng thông tin giữa các lần tương tác hoặc các phiên làm việc, từ đó duy trì kiến thức và xử lý tốt hơn các task trong tương lai.

Deep Agents chọn một cách tiếp cận rất thực dụng: **filesystem-backed memory**, tức memory được lưu dưới dạng các file. Agent đọc, ghi và cập nhật memory bằng chính các filesystem tools quen thuộc như `read_file`, `write_file`, `edit_file`... Vị trí và cách lưu trữ các file memory do **Backend** mà agent sử dụng quyết định — một lần nữa cho thấy các trụ cột của harness đan cài vào nhau chặt chẽ thế nào.

Memory cũng có thể được tổ chức và phân tách theo **user** hoặc theo **session/thread**, tùy cách cấu hình backend và cơ chế lưu trữ. Ví dụ, với memory theo user, mỗi user có thể có một namespace hoặc thư mục memory riêng.

### 4. Retrieved Context

Mảnh ghép cuối cùng của Context là **Retrieved Context** — những thông tin agent chủ động truy xuất từ các nguồn dữ liệu bên ngoài trong quá trình thực thi, rồi đưa vào context để LLM sử dụng khi xử lý task.

Cơ chế này giúp agent vượt qua hai hạn chế cố hữu của LLM:

- **Giới hạn context**: chỉ lấy những thông tin liên quan thay vì đổ toàn bộ dữ liệu vào context.
- **Kiến thức tĩnh**: truy xuất được dữ liệu mới hoặc dữ liệu nằm ngoài training data của model.

Nguồn của Retrieved Context có thể rất đa dạng:

- **RAG / Vector Database**: truy xuất các document hoặc đoạn văn liên quan.
- **Database**: lấy dữ liệu theo query.
- **Search**: tìm kiếm thông tin trên web hoặc hệ thống nội bộ.
- **Tools / MCP**: truy xuất dữ liệu từ các hệ thống, API hoặc dịch vụ bên ngoài.
- **Files**: đọc các file mà agent được cấp quyền truy cập.

## Delegation: khi một Agent biết "giao việc"

Quản lý context khéo đến đâu thì một agent đơn độc vẫn có giới hạn. Khi task phình to, giải pháp tự nhiên nhất — cũng giống như trong một đội ngũ con người — là chia việc. **Delegation** là khả năng agent phân rã một nhiệm vụ thành các subtask và giao chúng cho các subagent thực hiện. Model đóng vai trò lập kế hoạch, xác định khi nào cần giao việc và chọn subagent phù hợp.

Deep Agents hỗ trợ subagent cho các nhiệm vụ chuyên biệt: agent chính dùng tool `task()` để giao việc cho subagent và nhận lại kết quả.

Một trong những lý do quan trọng nhất để dùng subagent chính là chống **Context Bloat**. Trong quá trình làm việc, agent có thể phải gọi rất nhiều tools — web search, đọc file, truy vấn database — sinh ra một lượng lớn kết quả trung gian và nhanh chóng lấp đầy context window của agent chính. Subagent giúp **cô lập** quá trình xử lý chi tiết: các tool calls và intermediate results nằm gọn trong context của subagent, còn agent chính chủ yếu chỉ nhận kết quả cuối cùng. Nhờ vậy, context của agent chính luôn gọn gàng và tập trung vào việc điều phối ở tầm cao.

Vậy khi nào nên dùng subagent? Đây là những tình huống phù hợp nhất:

- **Multi-step tasks**: task có nhiều bước xử lý, dễ làm context của agent chính phình quá lớn.
- **Specialized domains**: task đòi hỏi instructions, tools hoặc kiến thức chuyên biệt.
- **Different model capabilities**: task cần một model có năng lực hoặc cấu hình khác với agent chính.
- **High-level coordination**: muốn agent chính tập trung lập kế hoạch và điều phối thay vì sa đà vào chi tiết từng subtask.

Đặc biệt hơn, Deep Agents còn cho phép agent dùng **code** để tạo và điều phối workflow hoặc **dynamic subagents** ngay trong lúc thực thi. Thay vì phải định nghĩa trước toàn bộ workflow, agent dựa vào yêu cầu thực tế của task để tạo subagent, giao nhiệm vụ, kết hợp nhiều bước xử lý và điều phối chúng — workflow được "may đo" theo từng task.

Hai sơ đồ dưới đây minh họa hai mẫu điều phối điển hình. Đầu tiên là mẫu **phân loại – định tuyến**: một classifier đọc task rồi chuyển đến đúng agent chuyên trách (bug, feature hay question).

![Mẫu định tuyến: Task đi qua Classifier rồi được chuyển tới Agent A, B hoặc C tùy loại bug, feature, question](harness-deepagent-image2.png)
*Routing: mỗi loại việc đến đúng "chuyên gia" của nó.*

Tiếp theo là mẫu **fan-out / fan-in**: danh sách công việc được chia cho nhiều worker chạy song song, kết quả được gom lại rồi tổng hợp thành đầu ra cuối cùng.

![Mẫu fan-out/fan-in: Items được chia cho nhiều Worker song song, sau đó Collect và Synthesize](harness-deepagent-image4.png)
*Fan-out / fan-in: chia để trị, rồi hợp lại để tổng kết.*

## Steering: con người vẫn cầm vô-lăng

Một agent có thể tự hành động, tự nhớ và tự chia việc — nghe thì tuyệt, nhưng cũng đủ khiến anh em lo lắng: lỡ nó gửi nhầm email cho sếp, hay xóa sạch database thì sao? Đó là lý do trụ cột cuối cùng, **Steering**, tồn tại.

Steering là khả năng con người **can thiệp và điều chỉnh** quá trình thực thi của agent ngay khi agent đang chạy. Thay vì để agent tự động làm tất cả, người dùng giữ quyền kiểm soát những hành động quan trọng.

Deep Agents hỗ trợ **Human-in-the-Loop (HITL)** thông qua cơ chế interrupt của LangGraph. Với tham số `interrupt_on`, anh em có thể cấu hình chính xác những tool nào cần **human approval** trước khi được thực thi.

Steering đặc biệt hữu ích với các thao tác có side effect hoặc rủi ro: gửi email, xóa dữ liệu, thay đổi cấu hình hay thực hiện hành động trên hệ thống bên ngoài. Ngoài việc phê duyệt, Steering còn cho phép theo dõi, điều chỉnh hoặc dừng agent/subagent giữa chừng, giúp con người luôn nắm quyền kiểm soát đối với những workflow phức tạp.

## OpenClaw: đặt Deep Agents lên bàn cân

Hiểu rõ bốn trụ cột của Deep Agents rồi, sẽ rất thú vị nếu ta đặt nó cạnh một cái tên đang rất được chú ý: **OpenClaw** — trợ lý AI cá nhân mã nguồn mở chạy trên máy của chính người dùng. Thoạt nhìn hai hệ thống có vẻ giống nhau, nhưng càng soi kỹ càng thấy chúng đứng ở những tầng rất khác nhau.

### Điểm giống

Trước hết, cả hai chia sẻ khá nhiều "ADN" chung:

- **Cùng dựa trên mô hình Agent = Model + Harness.** Cả hai đều có vòng lặp model gọi tool, nhận kết quả, rồi lặp lại đến khi xong việc.
- **Cùng có công cụ và môi trường thực thi.** Cả hai hỗ trợ tool tùy chỉnh, MCP, thao tác file và shell, và đều chạy được trong sandbox (OpenClaw thường dùng tool `exec` để chạy lệnh).
- **Cùng dùng Skills** để nạp hướng dẫn chuyên biệt theo nhu cầu (OpenClaw theo chuẩn AgentSkills).
- **Cùng có Memory** để agent nhớ thông tin qua nhiều phiên.
- **Cùng có cơ chế xử lý context dài**, như compaction.
- **Cùng hỗ trợ subagent** để chia việc.
- **Cùng có kiểm soát của con người** với thao tác rủi ro: Deep Agents qua `interrupt_on`, OpenClaw qua exec approval và hook chặn tool.

### Điểm khác

Nhưng điểm giống chỉ là bề mặt. Bảng so sánh dưới đây cho thấy sự khác biệt nằm ở chính **bản chất và phạm vi** của từng hệ thống:

| Tiêu chí | Deep Agents | OpenClaw |
|---|---|---|
| Bản chất | Harness cho vòng lặp agent, là thư viện để xây agent | Gateway (server chạy nền) bao quanh một harness |
| Phạm vi | Bên trong vòng lặp agent: execution, context, delegation, steering | Cả lớp bên ngoài vòng lặp: kênh chat, phiên, định tuyến, chạy chủ động |
| Đầu vào | Prompt hoặc lời gọi từ code của ứng dụng | Tin nhắn từ các app chat (Telegram, Slack, WhatsApp, Zalo...), lịch cron, webhook |
| Trạng thái | Phụ thuộc cách ứng dụng cấu hình backend và checkpointer | Phiên và transcript lưu bền vững trong Gateway (SQLite) |
| Cách chạy | Chạy khi ứng dụng gọi | Chạy liên tục (always-on), tự kích hoạt được |
| Vòng lặp agent | Harness chính là vòng lặp | Có runtime `openclaw` tích hợp, và thay được bằng harness khác (Codex, Copilot, Claude CLI) |
| Mở rộng | Qua middleware, profile, tool | Qua hệ plugin (kênh, provider, memory, harness, tool) |
| Steering | Ngắt trước khi chạy tool (HITL của LangGraph) | Chen tin nhắn giữa chừng (steer, interrupt), duyệt ngay trong chat, hook chặn tool |
| Bảo mật mặc định | Tùy cấu hình backend và permission | Sandbox và exec approval tắt mặc định, cần cứng hóa có chủ đích |
| Thiết bị | Không thuộc phạm vi | Có node (điện thoại, máy tính) cho camera, màn hình, vị trí |

### Nhận xét

Nhìn tổng thể, hai hệ thống nằm ở **hai tầng khác nhau** chứ không cạnh tranh trực tiếp. Deep Agents trả lời câu hỏi *"làm sao để agent suy luận, thực thi và phối hợp tốt"*. Còn OpenClaw trả lời câu hỏi *"làm sao để agent trở thành một trợ lý chạy liên tục, nhận lệnh qua chat và hoạt động an toàn trên máy của người dùng"*. Và vì OpenClaw cho phép thay runtime, về nguyên tắc một harness kiểu Deep Agents hoàn toàn có thể trở thành lớp nằm bên dưới Gateway của OpenClaw.

---

## Lời kết

Hành trình mổ xẻ hôm nay có thể đúc kết lại trong vài điểm then chốt:

- **Agent = Model + Harness**: model lo suy luận, còn harness lo mọi thứ còn lại để suy luận đó biến thành hành động có kiểm soát.
- **Deep Agents tổ chức harness thành 4 trụ cột** — Execution Environment, Context, Delegation, Steering — giúp việc xây agent trở nên có hệ thống thay vì chắp vá.
- **Chống context bloat là sợi chỉ đỏ xuyên suốt**: từ Skills nạp theo nhu cầu, Retrieved Context chỉ lấy thứ cần thiết, đến subagent cô lập kết quả trung gian.
- **Deep Agents và OpenClaw bổ trợ cho nhau**: một bên tối ưu "bên trong" vòng lặp agent, một bên lo "bên ngoài" — kênh giao tiếp, phiên và vận hành liên tục.

Nếu anh em đang định xây một agent cho riêng mình, hãy bắt đầu bằng câu hỏi: harness của mình đã đủ bốn trụ cột chưa? Còn anh em thì sao — đang dùng Deep Agents, OpenClaw hay tự "chế" harness riêng? Để lại chia sẻ bên dưới để cùng thảo luận nhé. Hẹn gặp lại trong bài viết tiếp theo!

---

## Tài liệu tham khảo

- [Deep Agents Overview — LangChain Docs](https://docs.langchain.com/oss/python/deepagents/overview)
- [Tài liệu thực hành: study-deepagents (GitHub)](https://github.com/XTcode3101/study-deepagents)
