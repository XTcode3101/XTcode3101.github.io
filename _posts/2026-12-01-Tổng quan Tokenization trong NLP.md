---
title: "Tokenization trong NLP: Từ BPE, WordPiece đến Unigram"
description: "Giải mã Tokenization trong LLM: vai trò với Scaling Laws, 3 thuật toán subword cốt lõi (BPE, WordPiece, Unigram) và cách các thư viện hiện đại triển khai."
date: 2026-12-01 07:35:00 +0700
categories:
  - AI & Agent
  - LLM
tags:
  - tokenization
  - bpe
  - wordpiece
  - unigram
  - nlp
  - llm
pin: false
toc: true
---

Chào anh em yêu công nghệ! Trước khi một mô hình ngôn ngữ lớn (LLM) có thể suy luận, viết code hay trả lời câu hỏi, nó phải giải quyết một bài toán nghe tưởng đơn giản nhưng cực kỳ cốt lõi: biến những dòng chữ lộn xộn của con người thành những con số mà máy tính hiểu được. Quá trình đó chính là **Tokenization**. Hôm nay, mình sẽ cùng anh em đi từ những cách tách từ sơ khai nhất, mổ xẻ ba thuật toán subword kinh điển (**BPE**, **WordPiece**, **Unigram**), cho đến lý do vì sao BPE lại thống trị hầu hết các LLM trong thực tế.

---

## 1. Vai trò của Tokenization trong NLP

Về bản chất, **Tokenization** là quá trình chia văn bản thành các đơn vị nhỏ hơn gọi là **token**. Mục tiêu của bước này là chuyển dữ liệu dạng chuỗi (*string*) sang dữ liệu dạng số bằng cách ánh xạ mỗi token tới một ID duy nhất — tập hợp các ánh xạ đó tạo thành **Vocabulary (Vocab)**.

Nghe qua tưởng chỉ là khâu tiền xử lý phụ, nhưng Tokenization lại ảnh hưởng trực tiếp đến hàng loạt yếu tố sống còn: cách mô hình hiểu từ vựng, độ dài chuỗi đầu vào, mức tiêu thụ bộ nhớ, tốc độ huấn luyện lẫn tốc độ suy luận (*inference*). Đặc biệt dưới góc nhìn **Scaling Laws** — nơi hiệu suất mô hình tăng theo quy luật khi mở rộng số tham số, dữ liệu huấn luyện và năng lực tính toán (*compute*) — thì Tokenization tác động thẳng vào lượng **dữ liệu huấn luyện (tính bằng số token)**. Một tokenizer tốt sẽ giúp **giảm độ dài chuỗi** mà vẫn **giữ trọn thông tin ngữ nghĩa** trong từng token.

### Ba cách tiếp cận sơ khai và giới hạn của chúng

Trước khi các thuật toán subword ra đời, NLP từng dựa vào 3 hướng tiếp cận cơ bản:

- **Word-level tokenization**: chia câu theo từ và khoảng trắng (ví dụ `"I love NLP"` → `["I", "love", "NLP"]`). Vấn đề là không xử lý được các từ ngoài từ điển (*Out-of-Vocabulary — OOV*) và kích thước vocab phình rất lớn.
- **Character-level tokenization**: chia nhỏ tới từng ký tự (ví dụ `"NLP"` → `["N", "L", "P"]`). Cách này loại bỏ OOV nhưng làm chuỗi dài ra gấp nhiều lần, khiến mô hình rất khó học ngữ nghĩa.
- **Rule-based tokenization**: chia dựa trên bộ luật và từ điển có sẵn (ví dụ `"don't"` → `["do", "n't"]`). Tuy nhiên, cách này khó mở rộng (*scale*) và phụ thuộc nặng nề vào luật ngôn ngữ viết tay.

### Những kỹ thuật nền tảng khi xây dựng Vocab

Dù dùng chiến lược nào, khi xây dựng một bộ từ vựng cho mô hình ngôn ngữ, ta luôn cần lưu ý bốn điểm kỹ thuật:

- Xây dựng cặp hàm **`encode`** (chuyển token thành token ID) và **`decode`** (chuyển token ID ngược lại thành văn bản).
- Xử lý các từ không có trong vocab (thường thay bằng token đặc biệt `<unk>`).
- Bổ sung các token chuyên dụng phục vụ cấu trúc câu và batching như `<eos>` (kết thúc chuỗi), `<pad>` (đệm độ dài)...
- Giới hạn kích thước vocab phù hợp với bài toán, phổ biến nhất là lọc theo tần suất xuất hiện.

Làm sao để vừa tránh vocab khổng lồ như Word-level, vừa không làm chuỗi dài lê thê như Character-level? Câu trả lời chính là **Subword Tokenization** — mà đại diện nổi tiếng nhất là **BPE**.

---

## 2. BPE (Byte Pair Encoding)

**BPE (Byte Pair Encoding)** là thuật toán *subword tokenization* dùng để xây dựng vocabulary, và cũng là cái tên phổ biến nhất hiện nay (được dùng trong GPT-2, GPT-3 trở đi...). Ý tưởng cốt lõi của BPE cực kỳ thanh lịch: liên tục tìm **cặp token xuất hiện cạnh nhau nhiều nhất** rồi gộp (**merge**) chúng lại thành một token mới.

### Bốn bước thực hiện thuật toán BPE

- **Input**: một tập văn bản (*corpus*) và số lần merge (hoặc kích thước `vocab_size` mong muốn).
- **Output**: bảng **Vocabulary** và danh sách **Merge rules**.

Quy trình huấn luyện BPE diễn ra qua 4 bước:

1. **Bước 1**: Tách tất cả các từ thành từng ký tự riêng lẻ, đồng thời thêm ký hiệu kết thúc từ (thường là `</w>`). Ví dụ:
   - `low` → `l o w </w>`
   - `lower` → `l o w e r </w>`
   - `newest` → `n e w e s t </w>`
   - `widest` → `w i d e s t </w>`
2. **Bước 2**: Đếm tần suất xuất hiện của các cặp token liền kề nhau — chẳng hạn `(l, o)`, `(o, w)`, `(w, </w>)`, `(e, s)`, `(s, t)`...
3. **Bước 3**: Chọn cặp phổ biến nhất và gộp chúng lại. Giả sử cặp `("e", "s")` xuất hiện nhiều nhất, ta gộp `e s` → `es`.
4. **Bước 4**: Lặp lại Bước 2 và Bước 3 cho đến khi đạt đủ số lần merge mong muốn hoặc chạm ngưỡng `vocab_size`.

Đến lúc *inference* (mã hóa văn bản mới), ta không cần đếm lại corpus nữa mà chỉ việc áp dụng tuần tự các **merge rules** đã học để tách từ.

### Ưu điểm và nhược điểm của BPE

BPE được ưa chuộng nhờ hàng loạt ưu thế thực dụng:

- Giảm mạnh tình trạng OOV và giữ kích thước vocab ở mức gọn gàng, cân bằng tốt giữa cấp độ từ và cấp độ ký tự.
- Học được cấu trúc hình thái của từ (tiền tố, hậu tố), dễ cài đặt và tốc độ tokenize rất nhanh.
- Đặc biệt với **Byte-level BPE** (chia theo từng byte thay vì ký tự rồi mới merge): hỗ trợ đa ngôn ngữ tốt hơn, xử lý mượt các ký tự đặc biệt như emoji, code, URL, đồng thời tránh được lỗi Unicode hoặc dữ liệu lỗi định dạng.

Tuy vậy, BPE cũng có những hạn chế riêng:

- Chỉ dựa vào tần suất cục bộ (*local*) tại từng bước nên không đảm bảo tối ưu toàn cục (*global*).
- Phụ thuộc mạnh vào corpus huấn luyện, khó debug và không tự động thích ứng với domain mới sau khi đã huấn luyện xong.
- BPE truyền thống (dựa trên ký tự) xử lý đa ngôn ngữ chưa tốt; còn Byte-level BPE đôi khi sinh ra các token nhìn "không đẹp" hoặc bị tách lẻ theo byte.

---

## 3. WordPiece

Nếu BPE là "gương mặt đại diện" của dòng GPT, thì **WordPiece** lại là thuật toán gắn liền với thế hệ mô hình encoder đình đám như **BERT** và **ALBERT**. Một ví dụ kinh điển của WordPiece là cách nó tách `"playing"` thành `["play", "##ing"]` (ký hiệu `##` đánh dấu phần tiếp nối bên trong một từ).

Khác với BPE chỉ đếm tần suất thô, ý tưởng chính của WordPiece là chọn cặp subword để gộp sao cho **làm tăng xác suất (likelihood) của toàn bộ corpus lên lớn nhất**.

### Quy trình thuật toán WordPiece

1. **Bước 1**: Khởi tạo bằng cách tách toàn bộ từ trong corpus thành các ký tự riêng lẻ.
2. **Bước 2**: Thử các phương án gộp cặp subword và chọn cặp mang lại mức tăng *likelihood* cao nhất — tức ưu tiên những cặp thường xuyên đi cùng nhau nhưng ít khi xuất hiện rời rạc:

![Công thức tính điểm merge trong WordPiece dựa trên xác suất kết hợp chia cho tích xác suất thành phần](../assets/img/posts/tok-wordpiece-likelihood.png)
*Điểm merge của WordPiece thưởng cho những cặp có xác suất đi kèm nhau cao vượt trội so với xác suất đứng riêng lẻ.*

3. **Bước 3**: Lặp lại bước trên cho đến khi đạt được kích thước vocab mong muốn.

Khi *inference*, WordPiece không lưu thứ tự merge rules như BPE mà áp dụng chiến lược **greedy longest-match** (tìm chuỗi con dài nhất có trong vocab tính từ đầu từ) để phân tách.

### Ưu điểm và nhược điểm của WordPiece

- **Ưu điểm**: giảm OOV hiệu quả, thường cho chất lượng tách từ tốt hơn BPE về mặt ngữ nghĩa và xử lý từ hiếm tốt hơn.
- **Nhược điểm**: huấn luyện phức tạp hơn BPE, xây dựng vocab chậm hơn và vẫn phụ thuộc mạnh vào corpus ban đầu.

---

## 4. Unigram

Đi theo hướng hoàn toàn trái ngược với BPE và WordPiece (vốn đi từ nhỏ lên lớn bằng cách gộp dần), **Unigram** — thuật toán dùng trong **T5**, **XLNet** — lại đi từ lớn xuống nhỏ: khởi đầu với một **vocab rất lớn**, rồi **loại bỏ dần** những token kém quan trọng nhất.

### Quy trình thuật toán Unigram

1. **Bước 1**: Tạo một vocab khởi tạo thật lớn chứa nhiều cách phân tách từ khác nhau (ví dụ với `"playing"`, ta có thể có `play + ing`, `pl + ay + ing`, `p + l + a + y + ing`, `playing`, `play`...).
2. **Bước 2**: Gán xác suất ban đầu cho từng token trong vocab.
3. **Bước 3**: Tối ưu xác suất cho toàn corpus (thường qua thuật toán EM) bằng cách chọn cách phân tách sao cho tổng xác suất sinh ra corpus là cao nhất:

![Công thức tối ưu xác suất phân tách chuỗi token trên corpus của Unigram](../assets/img/posts/tok-unigram-prob.png)
*Unigram đánh giá độ "đáng giữ" của mỗi token dựa trên mức đóng góp vào xác suất của toàn corpus.*

4. **Bước 4**: Tính lại xác suất các token và loại bỏ đi những token ít quan trọng nhất (những token khi bỏ đi làm giảm xác suất corpus ít nhất), lặp lại tới khi đạt kích thước vocab mục tiêu.

Khi *inference*, Unigram sử dụng **quy hoạch động (Dynamic Programming — thuật toán Viterbi)** để tìm ra chuỗi phân tách có xác suất cao nhất cho mỗi từ.

### Ưu điểm và nhược điểm của Unigram

- **Ưu điểm**: hỗ trợ nhiều cách tách từ cho cùng một từ (rất hữu ích cho kỹ thuật *subword regularization* khi train), thường cho độ hợp lý ngữ nghĩa tốt hơn BPE.
- **Nhược điểm**: quá trình training chậm, tốn bộ nhớ và bước *inference* phức tạp hơn so với BPE.

---

## 5. So sánh các thuật toán và triển khai trong thực tế

Nhìn vào bức tranh các LLM hiện đại, ta thấy sự phân chia khá thú vị giữa các "ông lớn":

- **Nhóm dùng BPE**:
  - *Encoder-Only*: RoBERTa
  - *Decoder-Only*: dòng GPT (GPT-2, 3, 4, 5), Claude, Qwen, Grok
- **Nhóm dùng Unigram**:
  - *Decoder-Only*: Gemini, Mistral, Llama, PaLM, Gemma
  - *Encoder-Decoder*: T5, mT5
- **Nhóm dùng WordPiece**:
  - *Encoder-Only*: BERT, DeBERTa

Từ danh sách trên, có thể rút ra vài nhận xét rõ ràng:

- Các mô hình *Decoder-only* và sản phẩm thương mại (*production*) thường ưu tiên **BPE** hoặc **Unigram (qua SentencePiece)**.
- Các mô hình phục vụ nghiên cứu hoặc kiến trúc *Encoder-Decoder* hay chọn **Unigram** — Google và Meta cũng rất chuộng hướng này vì sự linh hoạt, khả năng phân tách (*segmentation*) tốt và hỗ trợ đa ngôn ngữ mượt mà.
- **WordPiece** hiện nay ít được sử dụng trong các kiến trúc mới.

### Vì sao BPE vẫn là "vua" trong môi trường Production?

Dù Unigram tinh tế về mặt xác suất, **BPE** vẫn là thuật toán phổ biến nhất khi đưa mô hình ra thực tế vì 6 lý do rất thực dụng:

- Quá trình training nhanh và đơn giản.
- Dễ áp dụng các kỹ thuật tối ưu hiệu năng cao bằng cache, Rust hay C++.
- Dễ debug vì quá trình merge mang tính **tất định (deterministic)** — mỗi đầu vào có một lộ trình tách rõ ràng, duy nhất.
- Không đòi hỏi tiền xử lý phức tạp.
- Bền vững (*robust*) với mọi domain dữ liệu (từ văn bản tự nhiên tới mã nguồn).
- Độ ổn định ngữ nghĩa đã đủ tốt mà không cần đánh đổi thêm chi phí tối ưu phức tạp.

### Thư viện triển khai: HuggingFace Tokenizers vs. SentencePiece vs. tiktoken

Trong hệ sinh thái thực hành, **BPE của HuggingFace** (`tokenizers`) được sử dụng cực kỳ rộng rãi nhờ ba lợi thế:

- Được lập trình bằng **Rust**, tận dụng tốt xử lý song song — chạy nhanh hơn **SentencePiece** (viết bằng C++) và tiệm cận tốc độ của **tiktoken** (OpenAI).
- Rất dễ tùy chỉnh vì kiến trúc được tách bạch thành **4 bước riêng biệt**: `normalizer → pre-tokenizer → model → post-processor`. Ngược lại, `tiktoken` chủ yếu đóng vai trò bộ đếm/mã hóa cho bảng mã riêng của OpenAI, còn `SentencePiece` lại đóng gói gần như một "hộp đen" hoàn chỉnh.
- BPE dạng character-level trong HuggingFace đơn giản, dễ kiểm soát, phù hợp cả với các bài toán NLP truyền thống lẫn việc huấn luyện lại từ đầu.

---

## Lời kết

Tóm lại, Tokenization không chỉ là bước "cắt chữ thành số" mà là nền móng định hình toàn bộ hiệu quả của mô hình ngôn ngữ:

- **Word-level** vướng OOV, **Character-level** làm dài chuỗi quá mức — **Subword Tokenization** là điểm cân bằng vàng.
- **BPE** thắng ở sự đơn giản, tốc độ và tính tất định; **WordPiece** tối ưu theo *likelihood*; còn **Unigram** chọn lọc ngược từ trên xuống với nền tảng xác suất vững chắc.
- Trong thực tế triển khai, hiểu rõ đường ống 4 bước của HuggingFace Tokenizers hay cơ chế Byte-level BPE sẽ giúp bạn làm chủ từ khâu chuẩn bị dữ liệu cho tới quá trình pretrain LLM.

Để thực hành trực tiếp cách xây dựng tokenizer và pretrain mô hình theo kiến trúc Qwen, anh em có thể tham khảo ngay repo bên dưới nhé!

---

## Đọc tiếp

- **Bài tiếp theo:** [Attention là gì?](./2026-12-01-attention-la-gi.md) — Sau khi văn bản đã được cắt thành chuỗi Token IDs, các token "nhìn" và kết nối ngữ cảnh với nhau như thế nào từ Additive, Self-Attention đến GQA và Flash Attention?
- **Phần 3 cùng chuỗi:** [Positional Encoding: Từ Sinusoidal, RoPE đến mở rộng Long Context và kiến trúc Qwen 2.5](./2026-12-01-positional-encoding-tu-sinusoidal-rope-den-long-context-va-qwen25.md) — Cách đưa thông tin vị trí vào Transformer và mảnh ghép hoàn thiện kiến trúc Qwen 2.5.

---

## Tài liệu tham khảo

- [Tài liệu thực hành: study-pretrain-qwen (GitHub)](https://github.com/XTcode3101/study-pretrain-qwen)
