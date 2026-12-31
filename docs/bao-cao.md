# Báo cáo đồ án: Hanzi

Ứng dụng học từ vựng tiếng Trung cho người Việt. Môn CMP177 – Lập trình trên thiết bị di động.

> Bản nháp để nhóm sửa lại bằng lời của mình. Chỗ có **[cần điền]** là việc nhóm phải tự làm hoặc tự đo.

## 1. Giới thiệu

### 1.1 Bài toán

Người Việt học tiếng Trung có một lợi thế mà app nước ngoài thường bỏ qua: rất nhiều từ tiếng Trung có âm Hán-Việt quen thuộc. 学生 đọc là "học sinh", 注意 là "chú ý". Hanzi đặt âm Hán-Việt cạnh chữ, pinyin và nghĩa tiếng Việt trên mọi thẻ.

Vấn đề thứ hai là quên. Ôn mọi từ mỗi ngày thì tốn thời gian, ôn quá thưa thì quên. App dùng thuật toán FSRS-6 để đoán lúc nào người học sắp quên từng từ và xếp lịch ôn quanh thời điểm đó.

### 1.2 Chức năng

| Nhóm | Chức năng |
|---|---|
| Tài khoản | Đăng ký, đăng nhập, quên mật khẩu, đăng xuất an toàn |
| Bộ từ | Thêm, sửa, xoá bộ và thẻ; hoàn tác khi xoá; bộ HSK 1–6 có sẵn |
| Tra từ | Tìm theo chữ Hán, pinyin, Hán-Việt hoặc nghĩa; nghe phát âm; tách chữ thành bộ thủ |
| Ôn tập | Lật thẻ, trắc nghiệm, gõ pinyin, nghe chọn từ, hoặc trộn |
| Thống kê | Chuỗi ngày ôn, số từ theo HSK, dự báo 30 ngày, đường cong lãng quên |
| Khác | Nhắc ôn hằng ngày, đồng bộ nhiều máy, nền sáng và tối |

App chạy không cần mạng sau lần đăng nhập đầu.

### 1.3 Phân công

| Người | Phần |
|---|---|
| Sang (leader) | Quy trình, lịch ôn FSRS, giao diện, mô phỏng dồn bài |
| Ly | CI, dữ liệu từ điển, đăng nhập, thông báo, đồng bộ, build APK |
| Nhi | **[cần điền]** theo phần thực làm |

Theo kế hoạch, SM-2, HLR, đánh giá trên dữ liệu thật và soát dữ liệu là phần của Nhi; đến nay phần code do leader làm thay. Bảng này phải khớp với lịch sử commit.

## 2. Kiến trúc

### 2.1 Các lớp

```
Màn hình (presentation/screens)
   ↓ gọi hàm, nghe trạng thái
Cubit (presentation/state)
   ↓
Repository (data/repositories)
   ↓
SQLite (data/db)   Firestore (data/remote)   Lịch ôn (data/srs)
```

- **Màn hình** chỉ vẽ, không biết dữ liệu nằm ở đâu.
- **Cubit** giữ trạng thái của màn hình. Chọn Cubit vì ít code hơn Bloc và dễ test.
- **Repository** là nơi duy nhất đọc và ghi dữ liệu.
- **`data/srs`** là Dart thuần, không phụ thuộc Flutter.

Quy tắc "màn hình không gọi thẳng database hay Firestore" được một test tự động kiểm tra (`test/architecture_test.dart`), nên vi phạm thì CI báo đỏ.

### 2.2 Công nghệ

| Việc | Chọn | Lý do |
|---|---|---|
| Trạng thái | `flutter_bloc` (Cubit) | Gọn, tách UI khỏi logic |
| Lưu trên máy | `drift` (SQLite) | Câu truy vấn được kiểm tra lúc biên dịch, có tìm kiếm toàn văn FTS5 |
| Đám mây | Firebase Auth, Firestore | Có sẵn đăng nhập và phân quyền theo người dùng |
| Lịch ôn | package `fsrs` | Bản Dart của FSRS-6 |
| Biểu đồ | `fl_chart` | |
| Nghiên cứu | Python | Xử lý hàng triệu lượt ôn, vẽ hình |

### 2.3 Dữ liệu

App có hai file SQLite tách rời:

- **Từ điển** (`dictionary.sqlite`, 125.645 mục, 42,6 MB): chỉ đọc, đóng gói trong app, chép ra máy ở lần mở đầu.
- **Dữ liệu người dùng** (`app.sqlite`): bộ từ, thẻ, lịch sử ôn, cài đặt. Đây là phần được đồng bộ.

Quan hệ: một người dùng có nhiều bộ, một bộ có nhiều thẻ, một thẻ có nhiều lượt ôn. Thẻ chép nội dung từ từ điển nên người dùng sửa được mà không ảnh hưởng từ điển.

**Âm Hán-Việt** phải chọn theo pinyin, vì một chữ có thể có nhiều âm: 长 đọc *cháng* là "trường" (长城, trường thành), đọc *zhǎng* là "trưởng" (校长, hiệu trưởng). Chương trình `tools/build_dictionary.py` tra theo cả chữ và pinyin; nguồn có chỗ ghi âm Nôm (冷 "lạnh") hoặc âm ít dùng, nên nhóm sửa 31 mục theo chữ (`tools/overrides/hanviet_chars.csv`) và 41 từ có âm riêng (`tools/overrides/hanviet.csv`). Thiếu âm của một chữ thì app để trống cả từ, không ghép một nửa.

### 2.4 Đồng bộ

Mọi thao tác ghi vào SQLite trước và đánh dấu "chưa đồng bộ". Có mạng thì app **kéo về trước, đẩy lên sau**:

- **Bộ, thẻ, cài đặt**: bản sửa sau cùng thắng, theo giờ sửa. Xoá là đánh dấu đã xoá, để máy khác biết mà xoá theo.
- **Lượt ôn**: chỉ thêm, mỗi lượt một mã riêng, nên hai máy ôn hai nơi thì gộp lại đủ cả.
- **Lịch của thẻ**: khi có lượt ôn mới kéo về, app tính lại từ đầu theo toàn bộ lịch sử. FSRS được tắt phần ngẫu nhiên nên hai máy tính ra cùng một kết quả.

Mỗi lời gọi Firestore chờ tối đa 10 giây. Lỗi thì dữ liệu vẫn nằm trên máy và thử lại ở lần sau. App đồng bộ khi mở, khi quay lại từ nền, khi có mạng trở lại, khi ôn xong và khi bấm nút.

## 3. Thuật toán

Công thức đầy đủ và ví dụ tính tay: [algorithms.md](algorithms.md).

### 3.1 FSRS-6 (dùng trong app)

Mỗi thẻ có ba số: độ khó **D** (1–10), độ bền **S** (số ngày để xác suất nhớ tụt còn 90%) và xác suất đang nhớ **R**.

R(t) = (1 + F · t / S)^(−w20)

Khi R sắp xuống dưới mức người dùng chọn (mặc định 90%) thì thẻ đến hạn. Ôn mà nhớ thì S tăng, và tăng nhiều hơn nếu lúc đó R đã thấp. Quên thì S giảm. App dùng 21 tham số mặc định, và được so với bản Python gốc trên 20 chuỗi ôn (159 bước), sai số dưới 10⁻⁶.

### 3.2 SM-2 (để so sánh)

Thuật toán năm 1990. Khoảng cách ôn là 1 ngày, 6 ngày, rồi nhân với hệ số dễ EF. Quên thì quay về 1 ngày. SM-2 không xét người học đã nghỉ bao lâu và không cho biết xác suất nhớ. Nhóm giả định p = 0,9^(t / I) để so được.

### 3.3 HLR (để so sánh)

Mô hình của Duolingo. Xác suất nhớ p = 2^(−Δ / h), với chu kỳ bán rã h tính từ số lần nhớ và số lần quên. Ba hệ số được học từ dữ liệu bằng phương pháp Newton.

## 4. Kết quả nghiên cứu

### 4.1 Mô hình nào đoán trí nhớ đúng nhất?

> Bảng này chờ leader đọc duyệt trước khi nộp.

Dữ liệu: lịch sử ôn thật của 199 người dùng Anki; 159 người để học, 40 người khác (gần 2 triệu lượt ôn) để thử. Trước mỗi lượt ôn, mô hình đoán xác suất nhớ chỉ từ lịch sử trước đó. Số sau ± là khoảng tin cậy 95%.

| Mô hình | Log-loss (thấp là tốt) | RMSE(bins) (thấp là tốt) | AUC (cao là tốt) |
|---|---|---|---|
| **FSRS-6** | **0,411 ± 0,061** | **0,107 ± 0,020** | **0,696 ± 0,032** |
| Đoán cố định | 0,461 ± 0,065 | 0,150 ± 0,025 | 0,500 |
| HLR | 0,569 ± 0,094 | 0,182 ± 0,025 | 0,607 ± 0,039 |
| SM-2 | 0,873 ± 0,167 | 0,219 ± 0,024 | 0,624 ± 0,035 |

![Xác suất đoán so với tỉ lệ nhớ thật](../research/figures/eval_calibration.png)

FSRS-6 tốt nhất ở cả ba chỉ số, và có log-loss thấp hơn SM-2 ở 38/40 người, thấp hơn HLR ở 39/40. HLR và SM-2 biết thẻ nào dễ quên hơn (AUC trên 0,5) nhưng đoán sai con số, nên thua cả cách luôn đoán một số cố định. Thứ tự FSRS-6, đoán trung bình, HLR giống bảng công bố của srs-benchmark. Không so được số tuyệt đối, vì srs-benchmark học tham số riêng cho từng người.

### 4.2 Nghỉ lâu ngày thì ôn thẻ nào trước?

Mô phỏng 90 ngày, 1.000 thẻ, 10 từ mới mỗi ngày. Người học nghỉ 7, 14 hoặc 30 ngày, sau đó ôn tối đa 50 hoặc 100 lượt mỗi ngày. So ba cách xếp, mỗi kịch bản chạy 20 lần. Bảng ghi số từ còn nhớ ở ngày 90.

| Nghỉ (ngày) | Lượt/ngày | Theo hạn | Dễ quên nhất trước | Lợi nhiều nhất trước |
|---|---|---|---|---|
| 7 | 50 | 725,8 | +6,4 ± 1,7 | −1,2 ± 1,8 |
| 7 | 100 | 778,1 | −0,1 ± 0,0 | +0,1 ± 0,7 |
| 14 | 50 | 642,0 | +1,0 ± 1,7 | −0,2 ± 2,1 |
| 14 | 100 | 703,8 | −0,3 ± 0,1 | +0,4 ± 0,1 |
| 30 | 50 | 508,5 | +0,0 ± 0,7 | +1,2 ± 1,4 |
| 30 | 100 | 541,8 | −0,1 ± 0,1 | −0,3 ± 0,1 |

![Số từ còn nhớ ở ngày 90](../research/figures/backlog_total_r.png)

Ba cách gần như hoà, chênh nhau chưa tới 1% tổng số từ. Nghỉ bao lâu và ôn bao nhiêu lượt mỗi ngày quan trọng hơn nhiều so với thứ tự ôn. App chọn "dễ quên nhất trước" khi có hơn 200 thẻ đến hạn, vì cách này hơn rõ ở một kịch bản và không thua đáng kể ở kịch bản nào.

## 5. Kiểm thử

| Loại | Số lượng | Nội dung |
|---|---|---|
| Test tự động của app | 317 | Lịch ôn, repository, cubit, màn hình ở 3 cỡ và 2 nền, đồng bộ hai máy giả lập |
| Test chương trình tạo từ điển | 9 | Ghép âm Hán-Việt, pinyin, trùng mục |
| Test nghiên cứu | 38 | SM-2, HLR, chỉ số đánh giá, mô phỏng |
| Test tay | [test-cases.md](test-cases.md) | **[cần điền]** kết quả trên điện thoại thật |

Mỗi pull request phải qua `flutter analyze` và toàn bộ test của app trên GitHub Actions. Test Python chạy trên máy, chưa có trong CI.

Hiệu năng trên điện thoại thật (thời gian mở app, tra từ): **[cần điền]** theo biểu mẫu D7 trong README.

## 6. Hạn chế

- **Đồng bộ dựa vào đồng hồ máy.** Hai máy cùng sửa một thẻ mà một máy chạy sai giờ thì bản cũ hơn có thể thắng. Lượt ôn không bị mất vì chỉ thêm.
- **Điểm SM-2 phụ thuộc giả định của nhóm.** SM-2 gốc không đoán xác suất, nên kết quả không nói lịch ôn của SM-2 kém bao nhiêu.
- **FSRS dùng tham số mặc định**, không chỉnh theo từng người. Tham số này rút từ người dùng Anki, có thể gồm cả người trong phần thử, nên FSRS-6 có thể được lợi.
- **Mẫu thử nhỏ**: 40 người, học nhiều môn khác nhau, không riêng tiếng Trung.
- **Mô phỏng** giả sử trí nhớ thật cũng theo dạng công thức FSRS.
- **Từ điển chưa được người soát hết.** Nghĩa tiếng Việt lấy từ CVDICT. Âm Hán-Việt của từ HSK được tra tự động rồi rà theo từng chữ với sự hỗ trợ của AI.
- App chỉ build và thử trên Android.

## 7. Nguồn dữ liệu và giấy phép

| Dữ liệu | Nguồn | Giấy phép |
|---|---|---|
| Nghĩa tiếng Việt | CVDICT | CC BY-SA 4.0 |
| Nghĩa tiếng Anh, pinyin | CC-CEDICT | CC BY-SA 4.0 |
| Âm Hán-Việt | hanviet-pinyin-wordlist (Phong Phan) | MIT |
| Cặp chữ giản thể và phồn thể | Unicode Unihan | Unicode License |
| Bộ thủ | Make Me a Hanzi | LGPL-3.0+ |
| Danh sách HSK | complete-hsk-vocabulary | MIT |
| Lịch sử ôn (chỉ dùng cho nghiên cứu) | anki-revlogs-10k | Cho phép dùng nghiên cứu, không phát tán lại |

File từ điển đóng gói trong app phát hành theo CC BY-SA 4.0. Dữ liệu Anki không nằm trong app, trong repo hay trong bài nộp.

## 8. Tài liệu tham khảo

- P. Wozniak, *SuperMemo 2*, 1990. https://super-memory.com/english/ol/sm2.htm
- B. Settles, B. Meeder, *A Trainable Spaced Repetition Model for Language Learning*, ACL 2016.
- Open Spaced Repetition, *The Algorithm*. https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm
- Open Spaced Repetition, *srs-benchmark*. https://github.com/open-spaced-repetition/srs-benchmark
- Open Spaced Repetition, *anki-revlogs-10k*. https://huggingface.co/datasets/open-spaced-repetition/anki-revlogs-10k
