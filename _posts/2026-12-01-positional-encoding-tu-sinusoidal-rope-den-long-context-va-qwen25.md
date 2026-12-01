---
title: "Positional Encoding: Từ Sinusoidal, RoPE đến mở rộng Long Context và kiến trúc Qwen 2.5"
description: "Khám phá Positional Encoding trong Transformer: Sinusoidal, Learned, RoPE, các kỹ thuật kéo dài context (PI, NTK-aware, YaRN) và cách mọi thứ ghép lại trong Qwen 2.5."
date: 2026-12-01 07:37:00 +0700
categories:
  - AI & Agent
  - LLM
tags:
  - positional-encoding
  - rope
  - long-context
  - yarn
  - qwen
  - transformer
pin: false
toc: true
---

Chào anh em yêu công nghệ! Ở hai bài trước, chúng ta đã đi qua [**Tokenization**](./2026-12-01-Tổng%20quan%20Tokenization%20trong%20NLP.md) (cắt văn bản thành số) và [**Attention**](./2026-12-01-attention-la-gi.md) (cơ chế giúp các token giao tiếp song song với nhau). Nhưng có một điểm rất thú vị ở Self-Attention thuần túy: nếu bạn đảo lộn thứ tự các từ trong câu *"Mèo đuổi chuột"* thành *"Chuột đuổi mèo"*, phép tính tích vô hướng giữa các vector không hề tự biết từ nào đứng trước, từ nào đứng sau! Để Transformer cảm nhận được trật tự câu, ta cần **Positional Encoding**. Hôm nay, mình sẽ cùng anh em khám phá hành trình từ **Sinusoidal**, **Learned Embeddings** đến **RoPE**, cách mở rộng ngữ cảnh siêu dài (**PI**, **NTK-aware**, **YaRN**), và cuối cùng xem mọi mảnh ghép hội tụ ra sao trong kiến trúc **Qwen 2.5**.

---

## I. Các phương pháp Positional Encoding nền tảng

### 1. Sinusoidal Positional Encoding

Trong bài báo Transformer kinh điển năm 2017, nhóm tác giả đề xuất **Sinusoidal Positional Encoding** — mã hóa vị trí hoàn toàn bằng hàm toán học cố định chứ không cần tham số học.

Mỗi vị trí `pos` được ánh xạ thành một vector gồm nhiều "sóng sin/cos" có tần số khác nhau theo từng chiều `k` của vector embedding:

![Công thức Sinusoidal Positional Encoding dùng hàm sin cho chiều chẵn và cos cho chiều lẻ](../assets/img/posts/pos-sinusoidal-formula.png)
*Các chiều chẵn dùng hàm sin, chiều lẻ dùng hàm cos với bước sóng tăng dần theo cấp số nhân.*

Trong đó các đại lượng được định nghĩa rõ ràng qua chú thích dưới đây:

![Giải thích các biến pos, i và d_model trong công thức Positional Encoding](../assets/img/posts/pos-sinusoidal-vars.png)
*Mỗi vị trí pos nhận được một vector có cùng kích thước d_model với word embedding.*

Nhờ sự biến thiên tần số theo chiều vector:
- **Các chiều thấp (dim thấp)** dao động nhanh → nhạy cảm với khoảng cách **gần**.
- **Các chiều cao (dim cao)** dao động chậm → nhìn được quan hệ **xa**.

Kết quả là mỗi vị trí trong chuỗi sở hữu một **"chữ ký sóng"** duy nhất. Thay vì nối thêm (*concatenate*) làm tăng số chiều, vector Positional Encoding này được **cộng trực tiếp** vào vector Word Embedding:

![Cộng trực tiếp vector Positional Encoding vào Word Embedding đầu vào](../assets/img/posts/pos-add-embedding.png)
*Thông tin ngữ nghĩa và thông tin vị trí được hợp nhất ngay tại tầng đầu vào của Transformer.*

Lý do hàm `sin` và `cos` được chọn nằm ở ba ưu điểm:

- Giá trị luôn bị chặn trong khoảng `[-1, 1]`, giúp quá trình huấn luyện ổn định và **không cần học thêm tham số**.
- Nhờ tính chất lượng giác, một phép dịch vị trí `pos + k` có thể biểu diễn tuyến tính từ `pos`, giúp mô hình dễ dàng học **quan hệ vị trí tương đối**.
- Biến "thứ tự rời rạc" thành không gian sóng liên tục, giúp mô hình có khả năng tổng quát với những câu dài hơn cả độ dài từng thấy lúc huấn luyện.

### 2. Learned Positional Embeddings

Một hướng tiếp cận khác — được dùng phổ biến trong **BERT** và **GPT-2** — là **Learned Positional Embeddings**: coi mỗi vị trí như một token đặc biệt có vector embedding riêng và để mô hình tự tối ưu thông qua lan truyền ngược giống như học từ vựng.

Cách này hoạt động bằng cách cộng trực tiếp vector vị trí học được vào word embedding. Nó thường cho kết quả rất tốt khi độ dài chuỗi (*sequence length*) cố định trong phạm vi đã huấn luyện, nhưng lại **không tổng quát tốt** khi gặp chuỗi dài hơn lúc train và khá khó diễn giải.

*(Ngoài hai cách trên, một hướng khác như DeBERTa chọn giữ nguyên embedding nội dung rồi tách riêng thông tin vị trí tương đối vào phép tính **Disentangled Attention** — phần này mình đã phân tích chi tiết ở bài [Attention là gì?](./2026-12-01-attention-la-gi.md).)*

---

## II. RoPE (Rotary Position Embedding)

Cả Sinusoidal lẫn Learned Positional Embedding đều cộng thông tin vị trí vào ngay từ đầu vào (tuyệt đối). Thế nhưng trong ngôn ngữ tự nhiên, điều ta thực sự quan tâm thường là **khoảng cách tương đối** giữa hai từ (*"Mèo"* cách *"Chuột"* bao nhiêu chữ) chứ không phải từ *"Mèo"* nằm ở vị trí số 5 hay số 500.

**RoPE (Rotary Positional Embedding)** giải quyết bài toán này theo một cách hoàn toàn khác biệt: thay vì cộng vector vị trí, RoPE **xoay (rotate)** trực tiếp vector **Query (`Q`)** và **Key (`K`)** trong không gian 2 chiều theo góc tỉ lệ với vị trí token!

Mục tiêu toán học của RoPE được gói gọn trong đẳng thức dưới đây: tích vô hướng giữa `Q` ở vị trí `m` và `K` ở vị trí `n` chỉ còn phụ thuộc vào nội dung `x_m, x_n` và **khoảng cách tương đối `(m - n)`**:

![Đẳng thức cốt lõi của RoPE: tích vô hướng chỉ phụ thuộc khoảng cách tương đối m - n](../assets/img/posts/pos-rope-relative-property.png)
*RoPE biến phép nhân dot-product attention thành một hàm tự nhiên của khoảng cách tương đối.*

Hãy hình dung bằng một ví dụ nhỏ: từ `"Mèo"` đứng ở vị trí `m` và từ `"Chuột"` đứng ở vị trí `n`:

![Ví dụ minh họa xoay vector query của từ Mèo góc m*theta và key của từ Chuột góc n*theta](../assets/img/posts/pos-rope-cat-mouse-example.png)
*Mỗi vị trí tương ứng với một góc xoay riêng trên mặt phẳng 2D.*

Tại sao phép xoay lại làm được điều kỳ diệu đó? Bí mật nằm ở **số phức và phép quay Euler**:

![Liên hệ giữa số phức, dạng cực và công thức Euler trong phép quay](../assets/img/posts/pos-rope-complex-rotation.png)
*Trong mặt phẳng phức, xoay một vector đi góc θ tương ứng với nhân cho e^(iθ).*

Khi biểu diễn vector dưới dạng số phức và lấy phần thực của tích vô hướng, góc quay của `Q` (`mθ`) và góc quay của `K` (`nθ`) tự động trừ cho nhau thành `(m - n)θ`:

![Công thức tích vô hướng dưới dạng số phức cho thấy góc xoay triệt tiêu thành (m - n)theta_0](../assets/img/posts/pos-rope-dot-product-complex.png)
*Hiệu góc (m - n)θ_0 xuất hiện hoàn toàn tự nhiên mà không cần thêm ma trận bias phức tạp.*

Trong triển khai thực tế, RoPE chia vector embedding thành từng **cặp 2 chiều liên tiếp** `(x_1, x_2), (x_3, x_4), ...` Mỗi cặp được xem như một điểm trên mặt phẳng 2D và được xoay bằng **ma trận quay 2×2**:

![Ma trận quay 2D tổng quát xoay cặp tọa độ (x, y) một góc theta](../assets/img/posts/pos-rope-2d-matrix.png)
*Phép quay bảo toàn hoàn toàn độ dài (norm) của vector embedding.*

Áp dụng cho cặp chiều `(q_1, q_2)` tại vị trí `m`, ta có phép biến đổi cụ thể:

![Ma trận quay 2D áp dụng cho cặp vector (q_1, q_2) ở vị trí m với góc m*theta](../assets/img/posts/pos-rope-q-rotation-matrix.png)
*Vector Query ở vị trí m được xoay góc mθ trước khi nhân với Key.*

Nhờ thiết kế thông minh này, RoPE hội tụ hàng loạt ưu điểm khiến gần như toàn bộ LLM hiện đại (**Llama, GPT, Claude, Mistral, Gemini, Qwen...**) đều tin dùng:

- **Tự động mã hóa vị trí tương đối** thông qua khoảng cách `(i - j)` thay vì phụ thuộc cứng vào vị trí tuyệt đối `i, j`.
- **Không phá vỡ cấu trúc embedding** (bảo toàn chuẩn vector do phép quay là phép biến đổi trực giao).
- **Tính toán đơn giản, nhanh** và **scaling tốt hơn** cho ngữ cảnh dài.

---

## III. Xử lý Long Context với RoPE

Dù RoPE tổng quát hóa vị trí rất tốt, nhưng khi chiều dài ngữ cảnh lúc *inference* vượt quá đáng kể độ dài lúc huấn luyện (ví dụ train trên 4K token nhưng suy luận tới 32K hay 128K token), RoPE vẫn bắt đầu "đuối sức":

- Góc quay tăng quá lớn vượt ngoài dải góc mô hình từng gặp.
- Xuất hiện hiện tượng **phase aliasing** (nhiễu pha chu kỳ).
- Attention ở khoảng cách xa trở nên nhiễu, kéo theo khả năng truy xuất thông tin (*retrieval*) và suy luận dài (*long-range reasoning*) suy giảm mạnh.

Để "kéo giãn" tầm nhìn của RoPE mà không phải huấn luyện lại từ đầu với chi phí khổng lồ, ba kỹ thuật nổi bật đã lần lượt ra đời.

### 1. Nội suy tuyến tính (Position Interpolation — PI)

Ý tưởng của **Position Interpolation (PI)** cực kỳ trực diện: nén toàn bộ dải vị trí dài về đúng dải vị trí mà mô hình đã từng học lúc train. Chẳng hạn, mô hình được train với context `L_train = 4096` nhưng muốn suy luận ở `L_test = 32768`, ta ánh xạ tuyến tính vị trí `p` sang `p'` theo tỷ lệ `L_train / L_test`:

![Công thức Position Interpolation: p' = p * (L_train / L_test)](../assets/img/posts/pos-pi-formula.png)
*PI ép các góc quay dài nằm gọn trong vùng góc an toàn mà RoPE đã quen thuộc.*

- **Ưu điểm**: đơn giản, mở rộng context khá hiệu quả và thậm chí không nhất thiết phải retrain lại mô hình từ đầu.
- **Nhược điểm**: vì mọi khoảng cách bị nén đều lại, độ phân giải ở khoảng cách gần (*local range*) bị giảm đi, khiến các token đứng sát nhau khó phân biệt hơn và chất lượng ở **short-context bị suy giảm**.

### 2. NTK-aware Scaling

Để khắc phục điểm yếu mất độ phân giải cục bộ của PI, **NTK-aware Scaling** (phát triển từ phân tích Neural Tangent Kernel trên Transformer dùng RoPE) nhìn vào công thức tần số quay của từng chiều embedding:

![Công thức tần số quay theta_i = base^(-2i/d) trong RoPE](../assets/img/posts/pos-ntk-freq-formula.png)
*Các chiều i nhỏ ứng với tần số cao (quan hệ gần), còn các chiều i lớn ứng với tần số thấp (quan hệ xa).*

Ý tưởng của NTK-aware Scaling là **thay đổi giá trị `base`**: các chiều tần số cao vốn chịu trách nhiệm học phụ thuộc cục bộ (*local dependency*) cần được giữ ổn định hơn, trong khi tần số thấp học phụ thuộc xa (*long-range dependency*) được giãn ra để chứa ngữ cảnh dài.

- **Ưu điểm**: giữ chất lượng **short-context tốt hơn** PI và ngoại suy mượt mà hơn.
- **Nhược điểm**: tinh chỉnh (*tuning*) phức tạp hơn và vẫn chưa triệt tiêu hoàn toàn hiện tượng suy giảm khi gặp context cực dài.

### 3. YaRN (Yet another RoPE extensioN)

**YaRN** tiến thêm một bước hoàn thiện bằng cách kết hợp tinh hoa của PI và NTK-aware Scaling: **không scale mọi tần số giống nhau**, mà áp dụng mức scale khác nhau theo từng dải tần số để cân bằng giữa *local attention* và *long-range attention*:

- **Các thành phần tần số thấp (low-frequency)** → scale mạnh hơn để hỗ trợ *long context*.
- **Các thành phần tần số cao (high-frequency)** → scale ít hơn (hoặc giữ nguyên) để bảo toàn cấu trúc cục bộ (*local structure*).

YaRN định nghĩa hệ số nội suy chuyển tiếp mượt `γ(r(i))` dựa trên chỉ số tần số chuẩn hóa `r(i)`:

![Công thức chính của YaRN với hệ số nội suy gamma(r(i)) theo từng dải tần số](../assets/img/posts/pos-yarn-main-formula.png)
*Hệ số γ điều phối mức độ nội suy trơn tru từ giữ nguyên tần số gốc đến chia cho hệ số mở rộng s.*

Cụ thể, ở vùng **tần số cao** (bắt *local dependency*), `γ = 0` nên giữ nguyên tốc độ quay gốc:

![Trường hợp tần số cao trong YaRN: gamma bằng 0 nên giữ nguyên theta_i](../assets/img/posts/pos-yarn-high-freq.png)
*Tần số cao được bảo toàn nguyên vẹn để không làm mờ ngữ nghĩa cục bộ.*

Ngược lại, ở vùng **tần số thấp** (bắt *long-range dependency*), `γ = 1` nên tần số được scale giảm đi theo tỷ lệ `s`:

![Trường hợp tần số thấp trong YaRN: gamma bằng 1 nên chia tần số cho s](../assets/img/posts/pos-yarn-low-freq.png)
*Tần số thấp được giãn chu kỳ giúp mô hình nhìn xa hơn mà không bị lặp pha.*

Vùng chuyển tiếp giữa hai ngưỡng `α` và `β` được nội suy tuyến tính bằng hàm ramp:

![Hàm ramp chuyển tiếp tuyến tính giữa ngưỡng alpha và beta trong YaRN](../assets/img/posts/pos-yarn-ramp-vars.png)
*Hàm ramp γ(r) nối mượt hai vùng tần số cao và thấp.*

- **Ưu điểm**: chất lượng ổn định hơn PI, ít suy giảm *short-context* và hỗ trợ context rất dài (`32k`, `128k`, thậm chí lớn hơn).
- **Nhược điểm**: cài đặt phức tạp hơn và thường cần *fine-tuning* bổ sung ngắn để đạt hiệu quả tối ưu.

---

## IV. Mảnh ghép hoàn thiện trong Qwen 2.5

Hiểu được Tokenization, Attention (GQA) và Positional Encoding (RoPE) rồi, hãy xem những mảnh ghép này thực sự ghép vào một LLM mã nguồn mở hàng đầu như **Qwen 2.5** ra sao. Ngoài RoPE và GQA, Qwen 2.5 còn sử dụng hai cải tiến rất quan trọng ở tầng chuẩn hóa và mạng truyền thẳng (*FFN*).

### 1. RMSNorm (Pre-norm)

Trong Transformer 2017 gốc, mỗi khối dùng **LayerNorm**, đòi hỏi phải tính cả giá trị trung bình (*mean* `μ`), phương sai (*variance* `σ²`) và cộng thêm tham số *bias* `b_i`:

![Công thức chuẩn hóa LayerNorm gốc cần tính mean, variance và bias](../assets/img/posts/pos-layernorm-formula.png)
*LayerNorm truyền thống tốn thêm bước tính trung bình cộng và phép trừ dịch chuyển.*

**RMSNorm** (*Root Mean Square Layer Normalization*) loại bỏ hoàn toàn bước tính *mean* và tham số *bias*, bởi trong mạng sâu các tầng tuyến tính phía sau hoàn toàn có thể tự học phần dịch chuyển (*offset*) đó:

![Công thức RMSNorm bỏ tính mean và bias giúp giảm FLOPs và tối ưu kernel GPU](../assets/img/posts/pos-rmsnorm-formula.png)
*RMSNorm chỉ chuẩn hóa theo căn bậc hai trung bình bình phương (RMS).*

Nhờ tối giản đó, RMSNorm giúp train và inference nhanh hơn một chút, giảm số lần truy xuất bộ nhớ và rất dễ thực hiện **kernel fusion** trên GPU. Đặc biệt, việc đặt RMSNorm ở **trước** khối Attention (**pre-norm**) giúp luồng gradient ổn định hơn hẳn trong suốt quá trình huấn luyện.

### 2. SwiGLU Activation

Ở tầng Feed-Forward Network (**FFN / MLP**), Transformer cổ điển sử dụng hai lớp tuyến tính nối tiếp qua một hàm kích hoạt đơn lẻ (như ReLU hoặc GELU):

![Cấu trúc FFN cổ điển của Transformer gồm hai phép biến đổi tuyến tính](../assets/img/posts/pos-ffn-classic-1.png)
*Kiến trúc FFN truyền thống đi thẳng qua một hàm kích hoạt phi tuyến.*

![Biểu diễn công thức chi tiết của FFN cổ điển với hàm kích hoạt chuẩn](../assets/img/posts/pos-ffn-classic-2.png)
*Mọi chiều thông tin đi qua cùng một đường biến đổi duy nhất.*

Các LLM hiện đại như Qwen 2.5 thay thế khối này bằng **SwiGLU** — tách luồng tính toán thành **hai nhánh song song**: một nhánh đóng vai trò mang thông tin (`W_a`) và một nhánh đi qua hàm kích hoạt **SiLU (Swish)** đóng vai trò cổng kiểm soát (**gate** `W_b`), rồi nhân từng phần tử (*element-wise*) với nhau:

![Công thức SwiGLU tách thành nhánh value W_a và nhánh gate W_b nhân element-wise](../assets/img/posts/pos-swiglu-1.png)
*Cơ chế cổng (gating) cho phép mạng tự điều tiết thông tin nào đáng được giữ lại.*

Và để đưa về lại kích thước chiều ẩn ban đầu, kết quả nhân cổng được chiếu qua ma trận đầu ra `W_c`:

![Công thức đầy đủ của khối MLP dùng SwiGLU với ma trận đầu ra W_c](../assets/img/posts/pos-swiglu-2.png)
*SwiGLU mang lại chất lượng hội tụ khi training lẫn độ chính xác khi inference vượt trội so với ReLU/GELU truyền thống.*

### 3. Bức tranh tổng thể một Transformer Block trong Qwen 2.5

Khi ghép tất cả kiến thức từ cả 3 bài viết lại, mỗi tầng Transformer bên trong **Qwen 2.5** vận hành theo một luồng cực kỳ gọn gàng và mạch lạc:

1. **Input** (Token IDs từ BPE Tokenizer được ánh xạ thành embedding)
2. **RMSNorm** (*pre-norm*)
3. **Self-Attention**:
   - Chiếu `Q, K, V` (*QKV projection*)
   - Xoay vị trí bằng **RoPE** áp trực tiếp lên `Q` và `K`
   - Tính chú ý bằng **GQA (Grouped Query Attention)**
4. **Residual connection**: `x = x + attention_out`
5. **RMSNorm**
6. **FFN / MLP**: sử dụng hàm kích hoạt **SwiGLU**
7. **Residual connection**: `x = x + mlp_out`

---

## Lời kết

Vậy là chúng ta đã khép lại trọn vẹn bộ 3 bài viết giải phẫu kiến trúc cốt lõi đằng sau một LLM hiện đại:

- Từ **Tokenization** (BPE, WordPiece, Unigram) biến ngôn ngữ thành chuỗi ID.
- Qua **Attention** (Self-Attention, MHA, Causal, GQA, Flash Attention) kết nối ngữ nghĩa và tối ưu tốc độ trên GPU.
- Đến **Positional Encoding** (Sinusoidal, RoPE, PI/NTK/YaRN) cùng **RMSNorm** và **SwiGLU** để định hình nên kiến trúc chuẩn mực như **Qwen 2.5**.

Lý thuyết chỉ thực sự "ngấm" khi anh em tự tay viết code và chạy thử từng thành phần. Toàn bộ mã nguồn thực hành cho cả 3 phần này đã được mình tổng hợp trong repo bên dưới — anh em hãy clone về vọc thử và cùng thảo luận nhé!

---

## Đọc thêm trong chuỗi bài viết

- **Phần 1:** [Tokenization trong NLP: Từ BPE, WordPiece đến Unigram](./2026-12-01-Tổng%20quan%20Tokenization%20trong%20NLP.md) — Cánh cổng biến văn bản thành chuỗi số với BPE, WordPiece và Unigram.
- **Phần 2:** [Attention là gì?](./2026-12-01-attention-la-gi.md) — Hành trình từ Additive, Self-Attention đến GQA và Flash Attention trên GPU.

---

## Tài liệu tham khảo

- [Tài liệu thực hành: study-pretrain-qwen (GitHub)](https://github.com/XTcode3101/study-pretrain-qwen)
- [RoFormer: Enhanced Transformer with Rotary Position Embedding (arXiv)](https://arxiv.org/pdf/2104.09864)
- [Rotary Position Embedding (RoPE) — Sợi dây thắt chặt mối liên hệ vị trí trong Transformer (Viblo)](https://viblo.asia/p/rotary-position-embedding-rope-soi-day-that-chat-moi-lien-he-ve-mat-vi-tri-trong-mo-hinh-transformer-m2vJPNBMVeK)
- [Understanding Sinusoidal Positional Encoding in Transformers (Medium)](https://medium.com/@pranay.janupalli/understanding-sinusoidal-positional-encoding-in-transformers-26c4c161b7cc)
- [Transformer Architecture: The Positional Encoding (Kazemnejad)](https://kazemnejad.com/blog/transformer_architecture_positional_encoding/)
- [Visualizing Sinusoidal Positional Encoding (mfaizan)](https://mfaizan.github.io/2023/04/02/sines.html)
- [NTK-Aware Scaling for Context Extension (mbrenndoerfer)](https://mbrenndoerfer.com/writing/ntk-aware-scaling-context-extension)
