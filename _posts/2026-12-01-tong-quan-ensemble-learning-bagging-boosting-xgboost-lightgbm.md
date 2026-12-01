---
title: "Ensemble Learning: Từ Bagging, Boosting đến XGBoost và LightGBM"
description: "Tổng quan Ensemble Learning từ Bagging, AdaBoost, Gradient Boosting đến các tối ưu của XGBoost và LightGBM (GOSS, EFB)."
date: 2026-12-01 07:30:00 +0700
categories:
  - Machine Learning
  - Ensemble Learning
tags:
  - ensemble-learning
  - bagging
  - boosting
  - xgboost
  - lightgbm
  - machine-learning
pin: false
toc: true
media_subpath: /assets/img/posts/
---

Chào anh em yêu công nghệ! Nếu từng làm việc với dữ liệu dạng bảng (tabular data) trên Kaggle hay trong các bài toán thực tế, chắc hẳn anh em đã quá quen với những cái tên như Random Forest, XGBoost hay LightGBM. Đứng sau sức mạnh của chúng chính là **Ensemble Learning** — triết lý kết hợp nhiều mô hình đơn lẻ thành một tập thể đủ mạnh để áp đảo bất kỳ mô hình đơn độc nào. Hôm nay mình sẽ cùng anh em đi một vòng từ nguyên lý nền tảng của Bagging và Boosting, cho tới những tối ưu kỹ thuật đã làm nên tên tuổi của XGBoost và LightGBM.

---

## I. Tổng quan về Ensemble Learning

Ý tưởng cốt lõi của Ensemble Learning rất trực quan: thay vì cố gắng xây dựng một mô hình thật hoàn hảo ngay từ đầu, ta xây dựng một **họ các mô hình yếu hơn một chút**, rồi kết hợp chúng lại một cách khéo léo để thu được một mô hình tổng hợp vượt trội hơn hẳn.

Trong thực tế, Ensemble Learning thường được chia thành **3 trường phái chính**:

- **Bagging (Bootstrap Aggregating)**: xây dựng nhiều mô hình (thường cùng loại) trên các tập con dữ liệu (subsamples) khác nhau lấy từ tập huấn luyện. Các mô hình này được train **độc lập và song song**, sau đó đầu ra được lấy trung bình (hoặc bỏ phiếu) để cho ra kết quả cuối cùng.
- **Boosting**: các mô hình được xây dựng **tuần tự**, mô hình đi sau học cách sửa những lỗi sai mà mô hình đi trước để lại.
- **Stacking**: xây dựng một số mô hình (thường khác loại nhau) cùng một **meta-model** (supervisor model). Các mô hình cơ sở được train độc lập, rồi meta-model học cách kết hợp kết quả dự báo của chúng sao cho tối ưu nhất.

Dù đi theo hướng nào, Ensemble Learning đều chia sẻ một số đặc điểm rất đáng nhớ:

- **Cần sự khác biệt hơn là sức mạnh đơn lẻ**: Ensemble tốt không cần từng model phải thật xuất sắc, mà cần các model **sai khác nhau** (đó là lý do Decision Tree thường được chọn làm base model).
- **Giảm variance tốt hơn bias**: đặc biệt rõ ở Bagging.
- **Đánh đổi khả năng diễn giải lấy độ chính xác**: một cây quyết định dễ giải thích, nhưng một rừng hàng trăm cây thì không.
- **Dữ liệu thiếu đa dạng sẽ phản tác dụng**: nếu các model nhìn thấy dữ liệu giống hệt nhau và mắc lỗi giống hệt nhau, việc gộp lại không còn ý nghĩa.
- **Nhiều chưa chắc đã tốt**: không phải cứ tăng số lượng model mãi là hiệu năng tăng mãi — cần chọn số lượng ở **điểm bão hòa**.

---

## II. Bagging: sức mạnh của số đông độc lập

Hiểu bức tranh chung rồi, hãy bắt đầu với trường phái đầu tiên: **Bagging**. Ý tưởng của Bagging rất gọn: train nhiều mô hình trên các lát cắt dữ liệu khác nhau, rồi lấy trung bình cộng (hoặc bỏ phiếu) kết quả của tất cả các mô hình đó.

Quy trình thực hiện Bagging gồm 4 bước:

1. **Bước 1**: Tạo nhiều tập con từ tập dữ liệu gốc, mỗi tập con có cùng số lượng mẫu bằng cách chọn mẫu **có hoàn lại** (*bootstrap sampling*).
2. **Bước 2**: Huấn luyện một mô hình cơ sở (*base model*) trên mỗi tập con vừa tạo.
3. **Bước 3**: Các mô hình được huấn luyện **song song**, hoàn toàn độc lập với nhau.
4. **Bước 4**: Dự đoán cuối cùng được tổng hợp bằng cách lấy trung bình (với bài toán hồi quy) hoặc bỏ phiếu (với bài toán phân loại).

Sơ đồ dưới đây minh họa trọn vẹn vòng đời của Bagging — từ dữ liệu gốc tách thành nhiều tập bootstrap, qua từng classifier độc lập rồi hội tụ về Ensemble Classifier:

![Sơ đồ quy trình Bagging: Original Data qua Bootstrapping, Aggregating để tạo Ensemble Classifier](ensemble-learning-image17.png)
*Bootstrap sampling tạo ra các tập con hơi khác nhau, giúp các cây quyết định phát triển theo nhiều hướng đa dạng.*

Nhờ cách làm này, Bagging mang lại ba đặc trưng nổi bật:

- **Giảm variance rất mạnh**, nhưng giảm rất ít bias.
- Các model dễ dàng được **train song song hóa**.
- **Bootstrap sampling** chính là nguồn tạo ra sự đa dạng (*diversity*) cốt lõi cho toàn hệ thống.

---

## III. Boosting: học từ chính sai lầm của quá khứ

Bagging rất hiệu quả trong việc hạ variance, nhưng nó cũng bộc lộ một điểm yếu: các model trong Bagging học hoàn toàn riêng rẽ, không liên quan hay ảnh hưởng gì tới nhau. Trong một số trường hợp, nhiều model có thể "vô tình" học ra cùng một kết quả hoặc lặp lại cùng một sai lầm — ta không thể kiểm soát hướng phát triển của từng model con được thêm vào.

**Boosting** ra đời để giải quyết đúng nút thắt đó. Thay vì chạy song song, Boosting tạo ra một chuỗi các model yếu **học bổ sung lẫn nhau**: model đi sau tập trung vào những điểm mà model đi trước làm chưa tốt.

### III.1. AdaBoost (Adaptive Boosting)

Đại diện kinh điển đầu tiên của Boosting là **AdaBoost**. Ý tưởng của AdaBoost rất dễ hình dung: ban đầu, nó gán trọng số bằng nhau cho mọi mẫu huấn luyện; qua từng vòng lặp, nó tăng trọng số cho những điểm dữ liệu bị phân loại sai để mô hình tiếp theo buộc phải "để mắt" nhiều hơn tới chúng.

Nhờ cơ chế này, AdaBoost giảm được cả **bias** lẫn **variance**, rất hiệu quả cho các bài toán phân loại — dù cái giá phải trả là nó khá nhạy cảm với dữ liệu nhiễu và các điểm ngoại lai (*outliers*).

Quy trình thực hiện AdaBoost diễn ra như sau:

- Khởi tạo trọng số bằng nhau cho tất cả điểm dữ liệu.
- Tại vòng lặp thứ `i`:
  1. Train model `i` với bộ trọng số `w_i`.
  2. Tính giá trị loss, từ đó suy ra **confidence score** `c_i` của model `i`.
  3. Cập nhật lại trọng số cho các điểm dữ liệu: điểm nào dự đoán sai thì **tăng** trọng số, điểm nào dự đoán đúng thì **giảm** trọng số.

Hình minh họa dưới đây cho thấy rõ cách các mẫu bị phân loại sai (ô dấu X đỏ) được dồn trọng số lớn hơn khi chuyển sang classifier kế tiếp:

![Minh họa AdaBoost: dữ liệu được gán lại trọng số qua từng vòng lặp dựa trên kết quả đúng/sai](ensemble-learning-image4.png)
*Mỗi vòng lặp là một lần điều chỉnh "sự chú ý" về phía những mẫu khó nhằn.*

Về đặc điểm, AdaBoost **giảm bias rất mạnh**, nhưng cũng vì cố bám sát các mẫu bị đoán sai mà nó **rất nhạy với nhiễu và outlier**.

Khi đi vào công thức thực hành, độ tin cậy (trọng số) của mô hình thứ `i` được tính theo biểu thức:

![Công thức tính trọng số mô hình trong AdaBoost](ensemble-learning-image19.png)
*Mô hình có sai số càng thấp thì tiếng nói trong kết quả cuối cùng càng lớn.*

Và đây là một ví dụ cho công thức cập nhật trọng số của từng điểm dữ liệu sau mỗi vòng lặp:

![Công thức cập nhật trọng số dữ liệu trong AdaBoost](ensemble-learning-image13.png)
*Trọng số dữ liệu thay đổi theo hàm mũ dựa trên mức độ tin cậy của mô hình vừa chạy.*

### III.2. Gradient Boosting

AdaBoost tập trung vào việc điều chỉnh trọng số mẫu cho bài toán phân loại. **Gradient Boosting** đi xa hơn một bước: nó là dạng **tổng quát hóa** của AdaBoost, cho phép mỗi mô hình mới được huấn luyện để tối thiểu hóa một **hàm mất mát (loss function) bất kỳ**.

Thay vì chỉnh trọng số mẫu, việc huấn luyện mô hình mới trong Gradient Boosting tương đương với việc tính gradient của hàm mất mát rồi cập nhật mô hình hiện tại theo hướng giảm loss — giống như thực hiện **gradient descent trong không gian hàm**.

Ba công thức dưới đây tóm tắt cách Gradient Boosting phát biểu bài toán tối ưu và tính đạo hàm theo dự đoán hiện tại:

![Hàm mục tiêu và công thức cập nhật mô hình trong Gradient Boosting](ensemble-learning-image11.png)
*Mô hình tổng được cộng dồn dần qua từng bước lặp theo hướng giảm hàm mất mát.*

![Công thức tính gradient của hàm mất mát theo giá trị dự đoán](ensemble-learning-image16.png)
*Gradient đóng vai trò "la bàn" chỉ hướng cho cây tiếp theo cần học gì.*

![Biểu diễn pseudo-residual từ âm gradient của hàm mất mát](ensemble-learning-image10.png)
*Pseudo-residual chính là phần sai số còn sót lại mà mô hình kế tiếp cần bù đắp.*

Các bước thực hiện của Gradient Boosting rất mạch lạc:

- Khởi tạo mô hình ban đầu `F_0` fit với bộ dữ liệu.
- Tại vòng lặp thứ `i`:
  1. Tính **pseudo-residual** mới bằng cách lấy gradient của hàm loss cho từng mẫu dữ liệu.
  2. Train một model mới để fit với các giá trị pseudo-residual vừa tính được.
  3. Cập nhật mô hình tổng bằng cách cộng thêm đóng góp của model mới.

Sơ đồ dưới đây cho thấy trực quan chuỗi cây nối tiếp nhau: cây sau học trực tiếp trên phần dư (`r_1`, `r_2`, ...) do cây trước để lại:

![Sơ đồ Gradient Boosted Trees: Tree 1 dự đoán tạo phần dư r1 cho Tree 2, tiếp tục tới Tree N](ensemble-learning-image6.png)
*Mỗi cây mới không học lại từ đầu mà chỉ học phần sai số còn dư của tập thể trước đó.*

Một vài đặc điểm quan trọng của Gradient Boosting:

- Thường áp dụng **learning rate** để mô hình học từ từ, ổn định và tránh overfitting:

![Công thức cập nhật Gradient Boosting có hệ số learning rate](ensemble-learning-image21.png)
*Learning rate thu nhỏ bước nhảy của mỗi cây mới để mô hình hội tụ mượt hơn.*

- **Train tuần tự**, không thể song song hóa trực tiếp giữa các cây.
- Vẫn **nhạy cảm với nhiễu**.
- Kết quả dự đoán cuối cùng là **tổng cộng dồn** của tất cả các cây.

Trong thực hành, để tối ưu bước cập nhật, Gradient Boosting dùng thêm tham số **gamma** (bước Newton) và **pseudo-Newton residuals**:

![Công thức tham số gamma (Newton step) trong Gradient Boosting](ensemble-learning-image7.png)
*Bước nhảy gamma giúp tối ưu độ lớn đóng góp của từng vùng lá trên cây.*

![Công thức pseudo-Newton residuals trong Gradient Boosting](ensemble-learning-image1.png)
*Sử dụng thông tin bậc hai giúp ước lượng phần dư chính xác hơn.*

---

## IV. XGBoost: khi Gradient Boosting được tối ưu tới từng bit

Từ nền tảng Gradient Boosting, cộng đồng Machine Learning đã tạo ra một bước nhảy vọt mang tên **XGBoost** (*eXtreme Gradient Boosting*). Đây là thuật toán thuộc họ boosting cực kỳ phổ biến cho cả bài toán regression lẫn classification, nổi tiếng nhờ ba chữ: **chính xác cao + chạy nhanh + ổn định**.

### IV.1. Regularized and Gradient Tree Boosting

Để tránh overfitting, XGBoost sử dụng **Shrinkage** (tốc độ học) và **Column Subsampling** (chỉ lấy một phần các cột đặc trưng khi chia cây). Quan trọng hơn, nó đưa thẳng đại lượng **hiệu chỉnh (regularization)** vào hàm mục tiêu để kiểm soát độ phức tạp của cây:

![Hàm mục tiêu có thành phần regularization của XGBoost](ensemble-learning-image12.png)
*Hàm mục tiêu của XGBoost cân bằng giữa sai số dự đoán và độ phức tạp của cây (số lá và trọng số lá).*

Khi áp dụng khai triển Taylor bậc hai, hàm mục tiêu của Gradient Tree Boosting được biến đổi thành:

![Khai triển Taylor bậc hai cho hàm mục tiêu của XGBoost](ensemble-learning-image2.png)
*Việc dùng cả gradient (bậc 1) và hessian (bậc 2) giúp tối ưu cây nhanh và tổng quát hơn.*

Giải phương trình trên theo trọng số tối ưu ở mỗi lá, ta thu được nghiệm tường minh:

![Nghiệm trọng số tối ưu và giá trị hàm mục tiêu tối thiểu của XGBoost](ensemble-learning-image3.png)
*Trọng số tối ưu tại mỗi lá được tính trực tiếp từ tổng gradient và tổng hessian.*

Và để quyết định xem có nên chia tiếp một node thành hai lá con hay không, XGBoost tính **Gain** theo công thức:

![Công thức Gain khi chia lá trong XGBoost](ensemble-learning-image20.png)
*Một phép chia chỉ đáng giá nếu Gain vượt qua ngưỡng regularization gamma.*

### IV.2. Thuật toán chia cây của XGBoost

Với dữ liệu lớn, việc duyệt qua mọi ngưỡng chia có thể trên từng feature rất tốn kém. XGBoost giải quyết bằng cách chia các giá trị của feature thành các **thùng (buckets/bins)**, tính tổng Gradient và Hessian trong từng thùng, rồi tìm mốc chia tốt nhất dựa trên các mốc của thùng.

![Minh họa thuật toán chia cây dựa trên quantile sketch và tổng hợp Gradient/Hessian theo thùng](ensemble-learning-image8.png)
*Weighted Quantile Sketch giúp chọn các điểm chia ứng viên thông minh dựa trên phân phối dữ liệu.*

Điểm tinh tế là các điểm chia được đánh **rank dựa trên Hessian** thu được sau khi chia — tức những vùng dữ liệu có độ bất định cao (Hessian lớn) sẽ được chia thùng mịn hơn.

### IV.3. Sparsity-aware Split Finding

Dữ liệu thực tế rất hay bị thiếu giá trị (missing values) hoặc thưa (sparse). Thay vì bắt người dùng phải điền tay toàn bộ, XGBoost tự động học hướng đi tối ưu cho dữ liệu thiếu: tại mỗi điểm chia, nó thử đẩy toàn bộ dữ liệu thiếu sang **nhánh trái** rồi sang **nhánh phải**, xem bên nào cho điểm **Gain** cao hơn thì chọn hướng đó làm nhánh mặc định (*default direction*).

![Thuật toán Sparsity-aware Split Finding của XGBoost thử hướng mặc định trái/phải cho giá trị thiếu](ensemble-learning-image5.png)
*XGBoost biến việc xử lý missing values thành một phần tự nhiên của thuật toán tìm điểm chia.*

### IV.4. Column Block, Cache-aware Access và Out-of-core Computation

Không chỉ mạnh về toán, XGBoost còn là một kiệt tác về kỹ thuật hệ thống:

- **Column Block for Parallel Learning**: XGBoost sắp xếp và lưu sẵn các cột feature kèm index trên RAM dưới dạng các **Column Block**. Nhờ dữ liệu đã được sort sẵn theo cột, việc tìm điểm chia có thể chạy song song trên nhiều luồng CPU.

![Cấu trúc Column Block lưu trữ cột feature đã sắp xếp kèm index để xử lý song song](ensemble-learning-image18.png)
*Column Block giúp tránh việc phải sắp xếp lại dữ liệu ở mỗi tầng của cây.*

- **Cache-aware Access**: khi truy xuất gradient theo index không liên tục, CPU rất dễ bị nhảy cóc bộ nhớ (*cache miss*). XGBoost khắc phục bằng cách cấp cho mỗi luồng một bộ đệm nhỏ để lưu trước các giá trị gradient, giúp truy xuất nhanh hơn hẳn.
- **Blocks for Out-of-core Computation**: khi dataset lớn vượt quá dung lượng RAM, thay vì để CPU ngồi chờ ổ cứng (vốn chậm hơn RAM hàng nghìn lần) nạp từng dòng, XGBoost dùng cơ chế quản lý luồng thông minh:
  - **Phân mảnh dữ liệu thành các Block**: toàn bộ dataset được chia nhỏ và lưu trên ổ cứng dưới dạng từng Block.
  - **Luồng nạp dữ liệu độc lập (Independent Thread)**: trong khi các nhân CPU đang tính toán trên Block ở RAM, một luồng khác chạy ngầm để "đọc trước" (*prefetch*) các Block tiếp theo từ ổ cứng.
  - **Tính toán cuốn chiếu**: ngay khi CPU xử lý xong một Block, Block tiếp theo đã nằm sẵn trong RAM, giúp che giấu độ trễ ổ cứng và giữ CPU luôn hoạt động liên tục.
  - **Nén dữ liệu (Block Compression)**: dữ liệu trên ổ cứng được nén theo cột (*Columnar Compression*); luồng nạp sẽ giải nén **ngay trong lúc nạp** vào RAM — tốn thêm một chút CPU nhưng giảm mạnh lượng dữ liệu phải đọc từ ổ cứng (nút thắt cổ chai lớn nhất).
  - **Phân mảnh đa ổ đĩa (Disk Sharding)**: nếu hệ thống có nhiều ổ cứng, XGBoost đọc song song từ nhiều nguồn để nhân băng thông đọc, đảm bảo CPU không bao giờ bị "đói" dữ liệu.

---

## V. LightGBM: nhẹ hơn, nhanh hơn cho dữ liệu khổng lồ

XGBoost đã rất nhanh, nhưng khi kích thước dữ liệu tăng lên hàng chục triệu dòng và hàng nghìn chiều đặc trưng, thời gian huấn luyện vẫn là một bài toán nan giải. **LightGBM** (*Light Gradient Boosting Machine*), do **Microsoft** phát triển, ra đời để giải quyết đúng hai nút thắt đó của GBDT truyền thống: **số lượng mẫu dữ liệu lớn** và **số lượng chiều dữ liệu lớn**.

### V.1. Gradient-based One-Side Sampling (GOSS)

Trong GBDT truyền thống, việc tính Information Gain trên toàn bộ tập dữ liệu ở mỗi node cực kỳ tốn kém khi số lượng mẫu (`N`) quá lớn. **GOSS** giải quyết bằng cách **giảm số lượng mẫu** nhưng vẫn giữ lại những mẫu "có giá trị nhất" để xây cây.

**Nguyên lý cốt lõi**: GOSS dựa trên nhận định rằng các mẫu có **Gradient lớn** đóng góp nhiều hơn vào việc tính Information Gain:

- **Gradient lớn**: mẫu đang bị sai số nhiều, mô hình cần ưu tiên học từ những mẫu này.
- **Gradient nhỏ**: mẫu đã được học tốt (sai số thấp), đóng góp ít vào việc thay đổi cấu trúc cây.

**Quy trình xử lý của GOSS** (thay vì vứt bỏ hoàn toàn nhóm gradient nhỏ — điều sẽ làm méo phân phối dữ liệu):

1. **Sắp xếp**: sắp xếp tất cả các mẫu dữ liệu theo giá trị tuyệt đối của Gradient giảm dần.
2. **Giữ lại nhóm "Top" (`a`)**: lấy `a` tỷ lệ mẫu có Gradient lớn nhất (gọi là tập `A`).
3. **Lấy mẫu nhóm "Bottom" (`b`)**: từ phần còn lại (nhóm Gradient nhỏ), lấy ngẫu nhiên ra một tập con `B`.
4. **Nhân trọng số (Weight Scaling)**: để bù đắp cho việc giảm số lượng mẫu ở nhóm Gradient nhỏ, GOSS nhân Gradient của các mẫu trong tập `B` với hệ số `(1 - a) / b`. Nhờ vậy, tổng trọng số dữ liệu quay về gần với kích thước ban đầu, đảm bảo tính khách quan khi tính Information Gain.

Thuật toán chi tiết của GOSS được mô tả gọn ghẽ trong mã giả dưới đây:

![Mã giả thuật toán GOSS (Gradient-based One-Side Sampling) trong LightGBM](ensemble-learning-image9.png)
*GOSS giữ trọn các mẫu sai số lớn và lấy mẫu có hoàn chỉnh trọng số ở phần còn lại.*

### V.2. Exclusive Feature Bundling (EFB)

Nếu GOSS giải quyết chiều "dọc" (số lượng mẫu), thì **EFB** (*Exclusive Feature Bundling*) xử lý chiều "ngang" — "lời nguyền số chiều" (*curse of dimensionality*) khi số lượng features quá lớn và thưa (*sparse*).

Trong các bộ dữ liệu thực tế (đặc biệt sau khi One-Hot Encoding), dữ liệu thường rất thưa: nhiều đặc trưng không bao giờ đồng thời khác 0. EFB tận dụng đúng tính chất này để nén số lượng đặc trưng mà gần như không làm mất thông tin.

**Nguyên lý cốt lõi**: trong không gian dữ liệu thưa, nhiều cặp đặc trưng mang tính **xung khắc** (*mutually exclusive*): nếu tính năng A có giá trị khác 0 thì tính năng B bằng 0 và ngược lại. EFB gộp các đặc trưng xung khắc này lại thành một đặc trưng duy nhất (một **Bundle**), giảm đáng kể số chiều cần tính toán.

**Bước 1 — Thuật toán chia nhóm các đặc trưng (Greedy Bundling)**:

- Xây dựng một đồ thị trong đó mỗi đỉnh là một đặc trưng.
- Nối các cạnh giữa các đặc trưng có xung đột (cùng khác 0 trên nhiều mẫu).
- Dùng thuật toán tham lam (**Greedy**) để gom các đặc trưng ít xung đột nhất vào cùng một nhóm.

![Mã giả thuật toán Greedy Bundling và Merge Exclusive Features trong LightGBM](ensemble-learning-image15.png)
*Thuật toán Greedy Bundling (trái) gom các đặc trưng ít xung đột thành từng bundle.*

**Bước 2 — Thuật toán gộp các đặc trưng (Merge Exclusive Features)**:

Để gộp các đặc trưng trong cùng một nhóm mà mô hình vẫn phân biệt được chúng, EFB thêm một **khoảng bù (offset)** vào giá trị ban đầu của từng đặc trưng.

Ví dụ: giả sử Feature A có dải giá trị `[0, 10]` và Feature B có dải giá trị `[0, 20]`. Để gộp A và B, ta giữ nguyên A và cộng thêm `10` vào giá trị của B. Khi đó, đặc trưng mới (Bundle) có dải giá trị `[0, 30]` — khi mô hình quét qua dải giá trị này, nó vẫn tách bạch được đâu là ngưỡng của A và đâu là ngưỡng của B.

![Mã giả thuật toán Merge Exclusive Features dùng offset để gộp nhiều feature thành một](ensemble-learning-image15.png)
*Thuật toán Merge Exclusive Features (phải) cộng offset theo dải bin để giữ nguyên ranh giới giữa các đặc trưng.*

---

## Lời kết

Đi hết hành trình từ những ý tưởng đầu tiên của Ensemble Learning cho tới các thuật toán hiện đại, ta thấy một mạch tiến hóa rất rõ ràng:

- **Bagging** dạy chúng ta sức mạnh của sự đa dạng độc lập để hạ **variance**.
- **Boosting** (AdaBoost, Gradient Boosting) cho thấy cách học tuần tự từ sai lầm để hạ **bias** và tối ưu hàm mất mát bất kỳ.
- **XGBoost** đưa Gradient Boosting lên chuẩn công nghiệp nhờ regularization, khai triển bậc hai, xử lý missing values thông minh và tối ưu phần cứng từ cache tới ổ đĩa.
- **LightGBM** tiếp tục phá vỡ giới hạn dữ liệu lớn bằng **GOSS** (giảm mẫu thông minh) và **EFB** (nén chiều thưa).

Nếu anh em đang bắt đầu với dữ liệu dạng bảng, hiểu rõ bản chất của từng mảnh ghép trên sẽ giúp việc chọn mô hình và tinh chỉnh tham số có cơ sở hơn rất nhiều thay vì thử mò mẫm. Anh em có thể xem thêm phần code thực hành ở repo bên dưới để tự tay chạy thử nhé!

---

## Tài liệu tham khảo

- [Tài liệu thực hành: study-ensemble-learning (GitHub)](https://github.com/XTcode3101/study-ensemble-learning)
