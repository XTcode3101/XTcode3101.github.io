---
title: "Attention là gì?"
description: "Hành trình tiến hóa của Attention trong Transformer: Additive, Self-Attention, Multi-Head, Causal, Cross, Disentangled, GQA, Sliding Window và Flash Attention."
date: 2026-12-01 07:36:00 +0700
categories:
  - AI & Agent
  - LLM
tags:
  - attention
  - self-attention
  - transformer
  - gqa
  - flash-attention
  - llm
pin: false
toc: true
---

Chào anh em yêu công nghệ! Nếu [Tokenization](./2026-12-01-Tổng%20quan%20Tokenization%20trong%20NLP.md) là cánh cổng biến câu chữ thành những con số đầu vào, thì **Attention** chính là "trái tim" giúp mô hình ngôn ngữ hiểu được từ nào đang liên kết với từ nào giữa cả một biển ngữ cảnh. Khởi nguồn từ bài toán dịch máy neural năm 2014 rồi bùng nổ cùng kiến trúc Transformer năm 2017, cơ chế Attention đã liên tục tiến hóa để vừa thông minh hơn, vừa chạy nhanh và tiết kiệm bộ nhớ hơn trên GPU. Hôm nay, mình sẽ cùng anh em đi trọn vẹn hành trình đó — từ **Additive Attention**, **Self-Attention** cho tới **GQA**, **Sliding Window** và **Flash Attention**.

---

## I. Các cơ chế Attention nền tảng

### 1. Additive Attention

Câu chuyện Attention bắt đầu từ năm 2014, khi **Additive Attention** (cơ chế Bahdanau) tạo nên cú hích bùng nổ cho các mô hình dịch máy neural (*Neural Machine Translation — NMT*).

Trước khi có Attention, các mô hình dịch máy dùng kiến trúc Encoder–Decoder dựa trên RNN hoạt động khá gò bó:

- **Encoder** đọc toàn bộ câu nguồn rồi nén tất cả thành **một vector cố định duy nhất**.
- **Decoder** chỉ nhìn vào đúng vector nén đó để sinh ra cả câu đích.

![Mô hình dịch máy sequence-to-sequence cổ điển dùng Encoder RNN và Decoder RNN](../assets/img/posts/attn-additive-overview.png)
*Mô hình dịch máy seq2seq cổ điển dùng RNN nén toàn bộ câu nguồn vào một vector trạng thái cố định.*

Cách làm này nhanh chóng đụng phải hai vấn đề lớn: khi câu nguồn quá dài, việc ép hết vào một vector gây mất mát thông tin (**information bottleneck**); đồng thời Decoder hoàn toàn không biết mình đang cần chú ý vào phần nào của câu nguồn khi sinh từng từ.

**Ý tưởng cốt lõi** của Additive Attention rất tự nhiên: thay vì nén cả câu vào một vector chết, mỗi khi sinh một từ đầu ra, Decoder sẽ **"nhìn lại" toàn bộ input** và tự gán mức độ quan trọng cho từng token.

![Decoder nhìn lại toàn bộ hidden states của Encoder để tính trọng số chú ý](../assets/img/posts/attn-additive-decoder-lookback.png)
*Thay vì phụ thuộc vào một vector tĩnh duy nhất, Decoder chủ động truy vấn lại toàn bộ chuỗi trạng thái ẩn của Encoder.*

Về mặt cơ chế, gọi các *hidden states* mà Encoder tạo ra là `h_1, h_2, ..., h_n`, còn trạng thái hiện tại của Decoder là `s_t`. Quy trình diễn ra qua 3 bước:

**Bước 1 — Tính độ liên quan**: đưa cặp `(s_t, h_i)` qua một mạng neural nhỏ (*additive scoring*) để chấm điểm mức độ tương thích:

![Công thức tính điểm tương thích giữa hidden state của Decoder và Encoder](../assets/img/posts/attn-additive-score.png)
*Điểm năng lượng e_ti phản ánh mức độ liên quan giữa từ đang sinh ở bước t và từ thứ i ở câu nguồn.*

**Bước 2 — Chuẩn hóa thành trọng số**: áp dụng hàm `softmax` để chuyển điểm số thành **attention weights** có tổng bằng 1:

![Công thức softmax chuẩn hóa điểm số thành attention weights](../assets/img/posts/attn-additive-softmax.png)
*Softmax biến điểm số thô thành phân phối xác suất để Decoder biết nên dồn bao nhiêu chú ý vào mỗi vị trí.*

**Bước 3 — Tạo context vector**: lấy tổng có trọng số của các hidden state để tạo thành **context vector** `c_t`:

![Công thức tính context vector bằng tổng có trọng số các hidden states](../assets/img/posts/attn-additive-context.png)
*Context vector c_t là bản tóm tắt động được may đo riêng cho bước giải mã t.*

Cuối cùng, Decoder kết hợp `c_t` và `s_t` để dự đoán từ tiếp theo. Nhờ đó, Additive Attention đã phá vỡ *information bottleneck* của kiến trúc seq2seq cổ điển và mở đường cho toàn bộ thế hệ Attention sau này.

### 2. Self-Attention

Từ ý tưởng "Decoder nhìn vào Encoder", các nhà nghiên cứu đặt một câu hỏi táo bạo hơn: tại sao các từ trong **cùng một câu** không tự "nhìn" lẫn nhau để tự hiểu ngữ cảnh của chính mình? Đó chính là **Self-Attention** — cơ chế cho phép mỗi token trong một chuỗi *attend* tới tất cả token khác trong cùng chuỗi để tạo ra biểu diễn giàu ngữ cảnh hơn, và cũng là trái tim của kiến trúc Transformer.

#### Khởi động với phiên bản đơn giản (không cần tham số học)

Để dễ hình dung trước khi đưa các ma trận trọng số vào, hãy xem cách một **Simple Self-Attention** hoạt động hoàn toàn dựa trên tích vô hướng thuần túy giữa các token embedding (với ví dụ câu `"Your journey starts ... step"` và ta đang xét token thứ 2 `x^(2)`):

![Tổng quan Simple Self-Attention tính context vector z2 từ các input embedding](../assets/img/posts/attn-simple-self-1.png)
*Mỗi token đầu ra z^(2) là tổ hợp có trọng số của toàn bộ chuỗi đầu vào.*

**Bước 1 — Tính attention scores**: lấy token đang xét `x^(2)` làm truy vấn, nhân tích vô hướng (*dot product*) với lần lượt mọi token `x^(1), ..., x^(T)` để đo độ tương đồng `ω`:

![Tính attention score bằng dot product giữa query x2 và các input tokens](../assets/img/posts/attn-simple-self-2.png)
*Token nào càng gần hướng với x^(2) thì điểm số ω càng cao.*

**Bước 2 — Chuẩn hóa trọng số**: đưa dãy điểm `ω` qua hàm `softmax` để thu được các trọng số `α` nằm trong `[0, 1]` và có tổng bằng 1:

![Chuẩn hóa attention scores omega thành attention weights alpha qua softmax](../assets/img/posts/attn-simple-self-3.png)
*Chuẩn hóa giúp trọng số ổn định bất kể độ dài câu.*

**Bước 3 — Tổng hợp thành context vector**: nhân từng vector đầu vào `x^(i)` với trọng số `α_2i` tương ứng rồi cộng lại để thu được `z^(2)`:

![Nhân từng input vector với attention weight tương ứng và cộng lại thành z2](../assets/img/posts/attn-simple-self-4.png)
*Context vector z^(2) giờ đây đã mang thông tin của cả câu, nhấn mạnh vào những từ liên quan nhất với "journey".*

#### Self-Attention đầy đủ với bộ ba Query – Key – Value

Phiên bản đơn giản ở trên chưa đủ linh hoạt vì mọi token đều dùng chung một vector cho cả việc "hỏi" lẫn "trả lời". Trong Transformer chuẩn, mỗi token embedding `x_i` được chiếu thành **3 vector có tham số học được**:

- **Query (`Q`)**: vector truy vấn khi token đặt câu hỏi ("tôi đang tìm thông tin gì?").
- **Key (`K`)**: vector khóa khi token giới thiệu bản thân ("tôi có thông tin gì để khớp?").
- **Value (`V`)**: vector chứa giá trị thông tin thực sự của token sẽ được truyền đi.

![Biến đổi mỗi token embedding thành ba vector Query, Key và Value](../assets/img/posts/attn-self-qkv.png)
*Ba ma trận trọng số W_q, W_k, W_v cho phép mô hình học các vai trò tách biệt khi tìm kiếm và truyền tin.*

Quá trình tính toán diễn ra qua các bước rất rõ ràng:

**Bước 1 — Tính attention score và chuẩn hóa**: lấy tích vô hướng giữa Query và Key để đo mức độ liên quan, sau đó chia cho `√d_k` và đưa qua `softmax`:

![Tính tích vô hướng giữa Query và Key để đo độ liên quan](../assets/img/posts/attn-self-score.png)
*Điểm số thô là tích vô hướng Q_i · K_j.*

![Chia cho căn bậc hai của d_k và chuẩn hóa qua softmax](../assets/img/posts/attn-self-scaled-softmax.png)
*Scaled Dot-Product Attention giúp kiểm soát độ lớn của tích vô hướng trước khi vào softmax.*

Tại sao lại phải chia cho `√d_k`? Khi chiều vector `d_k` lớn, phương sai của tích vô hướng tăng tỉ lệ thuận theo `d_k`, dễ đẩy `softmax` vào vùng bão hòa và làm gradient biến mất. Chia cho `√d_k` giúp chuẩn hóa phương sai về lại 1. Minh họa dưới đây cho thấy luồng tính attention score `ω` từ `q^(2)` và `k^(i)` rồi chuẩn hóa thành trọng số `α`:

![Minh họa tính attention score từ q2 và các vector key k rồi chuẩn hóa softmax thành attention weight](../assets/img/posts/attn-self-variance-scale.png)
*Từ các vector q^(2) và k^(i), mô hình tính điểm số ω rồi đi qua softmax để thu được trọng số chú ý α.*

**Bước 2 — Tổng hợp thông tin Value**: cuối cùng, lấy tổng có trọng số của toàn bộ các vector `V` theo attention weights vừa tính:

![Tổng hợp thông tin các token bằng tổng có trọng số trên vector Value](../assets/img/posts/attn-self-weighted-v.png)
*Mỗi token đầu ra là tổ hợp tuyến tính của các vector Value theo trọng số vừa tính.*

Hình minh họa dưới đây khép lại trọn vẹn quy trình đó trên ví dụ `"Your journey starts ... step"` — nhân từng vector `v^(i)` với trọng số `α_2i` rồi cộng lại thành context vector `z^(2)`:

![Minh họa bước nhân từng vector Value với attention weight tương ứng rồi cộng thành context vector z2](../assets/img/posts/attn-self-matrix-formula.png)
*Context vector z^(2) được tổng hợp bằng cách nhân từng value vector với attention weight tương ứng rồi cộng lại.*

Nhờ phép tính ma trận đồng loạt, Self-Attention mang lại **ba ưu thế lớn**: xử lý cả chuỗi **song song** (không phải chờ tuần tự từng bước như RNN), **ghi nhớ phụ thuộc dài hạn** (hai token cách nhau hàng nghìn vị trí vẫn nối thẳng với nhau qua 1 bước), và linh hoạt hơn hẳn Additive Attention cũ. Đổi lại, nhược điểm chí mạng của nó là **tốn RAM và tính toán phức tạp** theo bình phương độ dài chuỗi `O(N^2)` khi sequence dài ra — bài toán mà lát nữa Flash Attention sẽ đứng ra giải quyết.

### 3. Multi-Head Attention

Nếu chỉ dùng một bộ `(Q, K, V)` duy nhất, mọi loại quan hệ trong câu — từ cấu trúc ngữ pháp, quan hệ chủ–vị đến đồng tham chiếu (*coreference*) — đều bị ép chen chúc vào một không gian chú ý duy nhất.

**Multi-Head Attention (MHA)** giải quyết điều đó bằng cách nhân bản cơ chế Self-Attention thành nhiều "đầu" (*heads*) chạy song song, giúp mô hình nhìn cùng một câu dưới nhiều góc độ khác nhau cùng một lúc. Đầu ra từ các head sau đó được nối (*concat*) lại và chiếu qua một ma trận tuyến tính `W^O`:

![Công thức Multi-Head Attention chạy song song nhiều head độc lập rồi concat và chiếu qua W_O](../assets/img/posts/attn-mha-heads.png)
*Mỗi head sở hữu bộ phép chiếu W_i^Q, W_i^K, W_i^V riêng, sau đó đầu ra các head được nối lại và chiếu qua W^O.*

Sơ đồ dưới đây minh họa trực quan kiến trúc 2 head song song với các ma trận `W_q1/W_q2`, `W_k1/W_k2`, `W_v1/W_v2`, tạo ra hai tập context vector `Z_1` và `Z_2` trước khi gộp thành `Z`:

![Sơ đồ Multi-Head Attention 2 heads ghép Z1 và Z2 thành context vector tổng hợp Z](../assets/img/posts/attn-mha-concat.png)
*Đầu ra từ tất cả các góc nhìn được hợp nhất lại thành một biểu diễn thống nhất.*

Cách tiếp cận này mang lại ba giá trị thực tiễn: mỗi head học một góc nhìn riêng (head 1 bắt cú pháp gần, head 2 bắt vai trò ngữ nghĩa chủ ngữ–vị ngữ...), quá trình học **ổn định hơn** so với dùng một attention lớn đơn lẻ, và **tăng sức biểu diễn (*expressiveness*)** nhờ khai thác nhiều không gian con (*subspaces*).

### 4. Causal Attention (Masked Self-Attention)

MHA ở trên cho phép mọi token nhìn thấy cả hai phía trái và phải — rất tuyệt cho bài toán hiểu văn bản (như BERT). Nhưng với các mô hình **sinh văn bản** (*autoregressive*) kiểu GPT, việc cho phép token đứng trước "nhìn trộm" những từ ở tương lai chẳng khác nào cho học sinh chép đáp án trước khi thi.

**Causal Attention** (hay **Masked Self-Attention**) siết lại quy tắc này: mỗi token chỉ được phép nhìn về **quá khứ và chính nó**, tuyệt đối không được nhìn thấy **tương lai**.

Cách hoạt động rất đơn giản: ta áp một **mặt nạ (mask)** tam giác trên để che toàn bộ vị trí tương lai trước khi tính softmax. Giả sử chuỗi có độ dài `4`, ma trận quyền nhìn sẽ có dạng:

```text
      j →
i ↓   1   2   3   4
    ----------------
1  |  ✓   x   x   x
2  |  ✓   ✓   x   x
3  |  ✓   ✓   ✓   x
4  |  ✓   ✓   ✓   ✓
```

Trước tiên, ta tính ma trận attention score ban đầu `S = QK^T`:

![Công thức tính ma trận attention score ban đầu S = QK^T](../assets/img/posts/attn-causal-mask.png)
*Ma trận S chứa điểm chú ý thô giữa mọi cặp vị trí trước khi che mặt nạ.*

Sau đó, ta cộng thêm ma trận mặt nạ `M` (gán `0` cho các ô `j ≤ i` và `-∞` cho các ô tương lai `j > i`) vào `S` trước khi qua `softmax` để xác suất chú ý vào các token tương lai rớt đúng về `0`:

![Công thức Causal Self-Attention cộng thêm mặt nạ M với giá trị 0 hoặc âm vô cùng](../assets/img/posts/attn-causal-formula.png)
*Mặt nạ M được cộng vào trước hàm softmax để triệt tiêu trọng số tại các vị trí tương lai.*

Nhờ vậy, mô hình không bị **rò rỉ thông tin (*information leakage*)** khi học sinh từ và mô phỏng đúng quy trình viết nối tiếp từng token của con người.

### 5. Cross-Attention

Ngoài việc các token trong cùng một chuỗi tự tương tác với nhau, nhiều bài toán đòi hỏi cầu nối giữa **hai nguồn thông tin khác nhau**. Đó là lúc **Cross-Attention** vào cuộc: `Query (Q)` đến từ một nguồn (ví dụ Decoder), còn `Key (K)` và `Value (V)` đến từ nguồn khác (ví dụ Encoder của Transformer).

![Công thức Attention trong Cross-Attention với điều kiện Q khác nguồn K và V](../assets/img/posts/attn-cross-attention.png)
*Cross-Attention giữ nguyên công thức Scaled Dot-Product Attention nhưng Q và cặp K, V đến từ hai nguồn khác nhau.*

Cross-Attention là cơ chế trích xuất thông tin có điều kiện cực kỳ hiệu quả giữa hai biểu diễn khác nhau — có thể là hai văn bản (như bài toán dịch máy) hoặc thậm chí hai phương thức dữ liệu khác nhau (*multimodal*, như text truy vấn vào đặc trưng ảnh).

---

## II. Các biến thể Attention cải tiến

Nền tảng Attention đã vững, nhưng khi bước vào kỷ nguyên LLM với hàng chục tỷ tham số và ngữ cảnh dài hàng chục nghìn token, Self-Attention và MHA chuẩn bắt đầu lộ những điểm nghẽn về biểu diễn vị trí, bộ nhớ KV cache và chi phí tính toán. Ba biến thể dưới đây ra đời để nâng cấp đúng những điểm đó.

### 1. Disentangled Attention (DeBERTa)

Trong Transformer gốc, thông tin nội dung từ (*content*) và thông tin vị trí (*position*) được cộng gộp ngay từ tầng embedding đầu vào, khiến `Q` và `K` đều bị "trộn lẫn" cả hai yếu tố. Hệ quả là mô hình khó tách bạch rõ từ đó mang nghĩa gì với việc từ đó đang đứng ở vị trí tương đối nào.

**Disentangled Attention** (nổi tiếng từ bài báo **DeBERTa**) giải quyết bằng cách **tách riêng** biểu diễn nội dung (*content embedding*) và biểu diễn vị trí tương đối (*position embedding*), rồi mô hình hóa tương tác giữa chúng thành 3 thành phần rõ ràng trong attention score: **content-to-content**, **content-to-position**, và **position-to-content**.

![Biểu diễn 3 thành phần điểm chú ý tách biệt trong Disentangled Attention](../assets/img/posts/attn-disentangled-diagram.png)
*Tách nội dung và vị trí giúp mô hình đánh giá độc lập sự tương đồng ngữ nghĩa lẫn khoảng cách tương đối.*

Công thức cụ thể của Disentangled Attention được viết như sau:

![Công thức đầy đủ của Disentangled Attention với Qc, Kc, Vc, Qr, Kr](../assets/img/posts/attn-disentangled-formula.png)
*Các ma trận chiếu nội dung c và vị trí tương đối r được tính riêng rồi tổng hợp trước khi chia căn bậc hai của 3d.*

Trong đó:
- `Q_c`, `K_c`, `V_c`: các vector query, key, value của phần **nội dung** (*content*).
- `Q_r`, `K_r`: các vector query, key biểu diễn **vị trí tương đối** (*relative position*).

Nhờ phân tách rạch ròi giữa ngữ nghĩa và cấu trúc câu, Disentangled Attention tăng cường rõ rệt khả năng hiểu quan hệ phụ thuộc, tổng quát tốt hơn trên câu dài và đặc biệt hiệu quả với các tác vụ logic, suy luận.

### 2. Grouped Query Attention (GQA)

Khi triển khai LLM ở giai đoạn *inference* (sinh từng token mới), bộ nhớ dành cho **KV Cache** và băng thông đọc/ghi bộ nhớ là nút thắt cực lớn. Trong Multi-Head Attention truyền thống, mỗi head đều phải giữ bộ `Q, K, V` riêng, khiến chi phí RAM và bandwidth phình to nhanh chóng theo độ dài ngữ cảnh.

**Grouped Query Attention (GQA)** đưa ra một sự dung hòa cực kỳ thông minh: thay vì mọi head đều có `K, V` riêng, ta **giảm số lượng `K, V` heads** nhưng vẫn giữ nguyên số lượng **`Q` heads** — cụ thể, `Q` có `H` heads, còn `K, V` chỉ có `G` heads (`G < H`), và các `Q` heads được chia nhóm để **dùng chung `K, V`**.

Ý tưởng đằng sau thiết kế này rất sâu sắc: không phải mọi thành phần trong Attention đều cần mức độ đa dạng như nhau. `Q` đại diện cho góc nhìn và câu hỏi nên cần đa dạng; trong khi `K, V` đóng vai trò kho thông tin để tra cứu nên cần ít đa dạng hơn. Nhờ đó, GQA **giảm mạnh bộ nhớ và băng thông**, **tăng tốc inference rõ rệt** mà **không làm giảm hiệu năng đáng kể** — và trở thành chuẩn mực trong hầu hết các LLM hiện đại như **Llama, Mistral, Qwen, DeepSeek**.

### 3. Sliding Window Attention (SWA)

Với chuỗi rất dài, việc bắt mỗi token phải chú ý tới toàn bộ chuỗi khiến chi phí tính toán tăng vọt. **Sliding Window Attention (SWA)** chọn cách cắt giảm phạm vi chú ý từ "nhìn toàn bộ chuỗi" xuống chỉ **"nhìn vùng lân cận"** trong một cửa sổ (*window*) cố định quanh token hiện tại.

Ví dụ với `window_size = 2` hai phía, token ở vị trí `t` chỉ nhìn các token: `[t-2, t-1, t, t+1, t+2]`.

Cách làm này giúp **giảm mạnh độ phức tạp tính toán, giảm bộ nhớ và tăng tốc inference**, dựa trên giả định rằng thông tin quan trọng thường tập trung gần nhau. Tuy nhiên, SWA có thể làm mất các **phụ thuộc tầm xa (*long-range dependency*)**; để truyền thông tin qua khoảng cách dài, thông tin buộc phải "đi chuyền" qua nhiều tầng (*layers*) liên tiếp. Trong thực tế, SWA từng được dùng trong **Mistral 7B** hay **Longformer**.

---

## III. Flash Attention: Tối ưu Attention theo kiến trúc bộ nhớ GPU

Nếu GQA và SWA thay đổi cấu trúc toán học của Attention để tiết kiệm tài nguyên, thì **Flash Attention** lại trả lời một câu hỏi hoàn toàn khác: *có thể giữ nguyên 100% kết quả toán học chính xác của Self-Attention chuẩn mà vẫn tăng tốc vượt bậc và đưa bộ nhớ về tuyến tính `O(N)` hay không?* Câu trả lời là **có**, bằng cách nhìn thẳng vào phần cứng GPU.

### Nút thắt thực sự nằm ở hệ thống bộ nhớ GPU

Trên GPU, bộ nhớ không đồng nhất mà được phân tầng rất rõ rệt về dung lượng lẫn băng thông:

![Tháp phân tầng bộ nhớ GPU với băng thông và dung lượng của SRAM, HBM và CPU DRAM](../assets/img/posts/attn-flash-gpu-memory.png)
*GPU SRAM cực nhanh (19 TB/s) nhưng rất nhỏ (khoảng 20 MB), còn HBM rộng rãi hơn (40 GB) nhưng chậm hơn nhiều (1.5 TB/s).*

Trong khi đó, thuật toán Self-Attention tiêu chuẩn lại thực hiện tính toàn bộ ma trận `S = QK^T` kích thước `N × N`, ghi ra **HBM**, đọc lại từ HBM để tính `softmax` ra ma trận `P` kích thước `N × N`, rồi lại ghi ra HBM và đọc lại để nhân với `V`:

![Các bước thuật toán Self-Attention tiêu chuẩn ghi đọc trung gian trên HBM](../assets/img/posts/attn-flash-standard-algo.png)
*Self-Attention chuẩn tiêu tốn O(N^2) cả về bộ nhớ HBM lẫn lưu lượng đọc/ghi qua lại.*

Chính sự chậm chạp từ số lượng phép tính `O(N^2)` và đặc biệt là **chi phí truy cập bộ nhớ HBM liên tục** mới là thủ phạm bóp nghẹt tốc độ. Trước Flash Attention, các phương pháp như *Sparse approximation* (chỉ attend một tập con như local/window attention) hay *Low-rank approximation* (dùng các ma trận hạng thấp để xấp xỉ `Q, K, V`) đều cố giảm số phép tính — nhưng chúng vừa phải **đánh đổi độ chính xác**, vừa **không vượt hẳn** attention chuẩn về tốc độ thực tế vì chưa chạm tới chi phí truy xuất bộ nhớ (*I/O-awareness*).

![Công thức tổng quát của Attention gốc cần được tối ưu](../assets/img/posts/attn-flash-standard-formula.png)
*Mục tiêu của Flash Attention là tính ra đúng kết quả của công thức chuẩn này mà không bao giờ phải vật chất hóa ma trận N × N trên HBM.*

### Hai kỹ thuật cốt lõi đưa bộ nhớ về `O(N)`

Để tính chính xác tuyệt đối phép Attention mà chỉ tốn **`O(N)` bộ nhớ**, Flash Attention kết hợp hai kỹ thuật then chốt: **Tiling** và **Recomputation**.

#### 1. Tiling (Chia khối tính trên SRAM)

Thay vì ôm cả ma trận `Q, K, V` khổng lồ vào tính một lần, **Tiling** chia `Q, K, V` thành từng **block nhỏ**, load từng block từ **HBM vào SRAM** để tận dụng tốc độ băng thông siêu cao của SRAM.

Thách thức nằm ở hàm `softmax`, vì bình thường `softmax` cần biết giá trị lớn nhất và tổng hàm mũ trên **toàn bộ hàng** chứ không phải một block đơn lẻ. Flash Attention giải quyết bằng kỹ thuật *online softmax* — lưu thêm hai biến thống kê chạy theo từng block là `m` (giá trị max cục bộ) và `l` (tổng lũy thừa chuẩn hóa):

![Công thức phân tách softmax an toàn trên một block với giá trị cực đại m và tổng chuẩn hóa l](../assets/img/posts/attn-flash-tiling-softmax-1.png)
*Trên mỗi block, softmax được biểu diễn qua giá trị cực đại m(x) và tổng chuẩn hóa l(x).*

Khi ghép hai block lại với nhau, ta hoàn toàn có thể cập nhật `m` và `l` mới rồi tỉ lệ hóa lại kết quả cũ mà không cần lưu toàn bộ ma trận điểm số:

![Công thức gộp và tái chuẩn hóa softmax khi nối các block liên tiếp](../assets/img/posts/attn-flash-tiling-softmax-2.png)
*Nhờ giữ lại m và l, Flash Attention cộng dồn chính xác kết quả qua từng block trong SRAM.*

#### 2. Recomputation (Tính lại ở backward pass)

Ở lượt truyền ngược (*backward pass*) khi huấn luyện, thay vì lưu ma trận attention `N × N` tốn hàng gigabyte trên HBM, Flash Attention chỉ giữ lại output cuối cùng cùng hai vector thống kê gọn nhẹ `m` và `l` (`O(N)`), rồi **tính lại (recompute)** ma trận `S` của từng block ngay trên SRAM nhanh và scale lại bằng `m, l`. Nhờ tốc độ tính toán trên SRAM nhanh hơn rất nhiều so với đọc ghi HBM, việc tính lại này còn **nhanh hơn** cả việc lưu rồi đọc lại từ HBM!

Thuật toán đầy đủ của Flash Attention kết nối hai kỹ thuật này trong vòng lặp lồng nhau giữa các block `K_j, V_j` và `Q_i`:

![Mã giả Algorithm 1 của FlashAttention với vòng lặp tiling trên HBM và SRAM](../assets/img/posts/attn-flash-recomputation.png)
*Toàn bộ phép nhân QK^T, online softmax và nhân V cho từng block đều gói gọn trên SRAM trước khi ghi kết quả cuối O_i ra HBM.*

### Bốn ưu điểm vượt trội của Flash Attention

- **Không thay đổi cấu trúc mô hình và kết quả Attention**: cho đầu ra chính xác tương đương Attention chuẩn (*exact attention*).
- **Tăng tốc độ đáng kể** nhờ cắt giảm mạnh số lần đọc/ghi qua lại trên HBM.
- **Tương thích sâu với kiến trúc phần cứng GPU**, tận dụng tối đa SRAM tốc độ cao.
- **Xử lý rất tốt *long context*** nhờ độ phức tạp bộ nhớ giảm từ `O(N^2)` xuống `O(N)`.

---

## Lời kết

Nhìn lại chặng đường của cơ chế Attention, mỗi bước tiến hóa đều giải quyết một nút thắt rất cụ thể:

- **Additive Attention** phá vỡ *information bottleneck* của RNN seq2seq để Decoder biết nhìn đúng chỗ.
- **Self-Attention & Multi-Head Attention** (cùng **Causal** và **Cross-Attention**) dựng nên xương sống của Transformer — song song hóa tính toán và nắm bắt đa chiều quan hệ giữa các token.
- **Disentangled Attention, GQA và Sliding Window** tinh chỉnh cấu trúc toán học để tách bạch vị trí, cắt giảm KV Cache và thu gọn phạm vi chú ý.
- **Flash Attention** giải quyết bài toán từ góc nhìn hệ thống GPU — dùng **Tiling** và **Recomputation** để vừa giữ nguyên độ chính xác tuyệt đối, vừa hạ bộ nhớ xuống `O(N)`.

Tuy nhiên, bản thân Self-Attention có một đặc tính thú vị: nếu bạn đảo lộn thứ tự các từ trong câu, kết quả Self-Attention thuần túy gần như không đổi vì nó "mù thứ tự". Làm thế nào để mô hình biết từ nào đứng trước, từ nào đứng sau — và mở rộng được tới hàng trăm nghìn token? Đó sẽ là câu chuyện của bài viết tiếp theo về [**Positional Encoding**](./2026-12-01-positional-encoding-tu-sinusoidal-rope-den-long-context-va-qwen25.md)! Anh em cũng có thể ghé repo thực hành bên dưới để xem code chạy thực tế nhé.

---

## Đọc tiếp

- **Bài tiếp theo:** [Positional Encoding: Từ Sinusoidal, RoPE đến mở rộng Long Context và kiến trúc Qwen 2.5](./2026-12-01-positional-encoding-tu-sinusoidal-rope-den-long-context-va-qwen25.md) — Giải bài toán thứ tự từ cho Self-Attention, mở rộng Long Context (PI, NTK-aware, YaRN) và ghép nối hoàn chỉnh kiến trúc Qwen 2.5.
- **Bài trước:** [Tokenization trong NLP: Từ BPE, WordPiece đến Unigram](./2026-12-01-Tổng%20quan%20Tokenization%20trong%20NLP.md) — Cách biến văn bản thô thành chuỗi Token IDs đầu vào cho mô hình.

---

## Tài liệu tham khảo

- [Tài liệu thực hành: study-pretrain-qwen (GitHub)](https://github.com/XTcode3101/study-pretrain-qwen)
- [FlashAttention: Fast and Memory-Efficient Exact Attention with IO-Awareness (Viblo)](https://viblo.asia/p/llm-101-flashattention-fast-and-memory-efficient-exact-attention-with-io-awareness-yZjJY3jXVOE)
- [DeBERTa: Decoding-enhanced BERT with Disentangled Attention (arXiv)](https://arxiv.org/abs/2006.03654)
- [Large Language Models: DeBERTa with Disentangled Attention (Towards Data Science)](https://towardsdatascience.com/large-language-models-deberta-decoding-enhanced-bert-with-disentangled-attention-90016668db4b/)
