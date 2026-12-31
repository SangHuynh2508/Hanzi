# Thuật toán

Mỗi người viết mục thuật toán mình phụ trách. Công thức dưới đây đã đối chiếu với mã nguồn package `fsrs` 2.0.1 (port của py-fsrs commit `6fd0857`) và wiki awesome-fsrs/The-Algorithm (mục FSRS-6).

## FSRS-6 (leader)

**Ba biến của một thẻ**
- **D – Difficulty** (1–10): thẻ khó cỡ nào. Bấm Again/Hard làm D tăng, Easy làm D giảm.
- **S – Stability** (ngày): số ngày để xác suất nhớ tụt từ 100% xuống 90%.
- **R – Retrievability** (0–1): xác suất còn nhớ tại thời điểm t ngày sau lần ôn trước.

**Đường lãng quên** (w20 học được, mặc định 0.2):

R(t) = (1 + F · t / S)^(−w20), với F = 0.9^(−1/w20) − 1 (chọn F để R(S) = 0.9).

Đuôi của hàm này rất dài: thẻ S ≈ 13 ngày sau 10 năm vẫn còn R ≈ 0.44.

**Khoảng ôn tiếp theo** (r = tỉ lệ ghi nhớ mong muốn, mặc định 0.9):

I = round(S / F · (r^(−1/w20) − 1)), tối thiểu 1 ngày. Với r = 0.9 thì I = S.

**Lần ôn đầu** (G = rating 1–4):
- S₀ = w[G−1] (ví dụ Good → w2 = 3.2602 ngày).
- D₀ = w4 − e^(w5·(G−1)) + 1, kẹp trong [1, 10].

**Sau mỗi lần ôn**
- D mới: D + (10 − D)·(−w6·(G−3))/9 (tăng chậm dần khi đã gần 10), rồi kéo về D₀(Easy) với trọng số w7 (mean reversion).
- Nhớ (Hard/Good/Easy): S' = S · (1 + e^w8 · (11 − D) · S^(−w9) · (e^((1−R)·w10) − 1) · hard · easy), với hard = w15 nếu Hard, easy = w16 nếu Easy.
  - R càng thấp lúc ôn mà vẫn nhớ thì S tăng càng nhiều (hiệu ứng ngắt quãng).
  - S càng lớn thì tăng càng chậm (S^(−w9)); D càng cao thì tăng càng ít (11 − D).
- Quên (Again): S' = min(w11 · D^(−w12) · ((S+1)^w13 − 1) · e^((1−R)·w14), S / e^(w17·w18)).
- Ôn lại trong cùng ngày (FSRS-6 mới có): S' = S · e^(w17·(G − 3 + w18)) · S^(−w19).

**Trạng thái**: learning (bước 1 phút, 10 phút) → review → (quên) relearning (bước 10 phút) → review.

**Trong app**: `lib/data/srs/srs_scheduler.dart` bọc package, luôn tắt fuzzing để chạy lại log khi đồng bộ cho kết quả giống hệt. `test/data/srs/srs_scheduler_test.dart` so 20 chuỗi ôn (159 bước) với py-fsrs và tính tay S₀, D₀.

**Phát hiện khi viết test** (dùng cho nghiên cứu 9.3): mức tăng S kỳ vọng `R·S'(Good) + (1−R)·S'(Again) − S` **không âm** ngay cả khi R rất thấp, vì S'(Good) sau một khoảng nghỉ dài rất lớn. Chiến lược "mức tăng S lớn nhất" vì vậy có xu hướng ưu tiên thẻ quá hạn lâu; cần xem kỹ trong mô phỏng.

## Mô phỏng dồn bài (leader)

**Câu hỏi**: nghỉ N ngày rồi quay lại, thẻ đến hạn nhiều hơn K lượt/ngày thì ôn thẻ nào trước? Code: `research/sim/`.

**Ba cách xếp** (`strategies.py`, hoà nhau thì thẻ có hạn sớm hơn trước, rồi tới id nhỏ hơn)
- Theo hạn: `due` tăng dần (app dùng khi không dồn bài).
- R thấp nhất: R tăng dần.
- Tăng S nhiều nhất: `R·S'(Good) + (1−R)·S'(Again) − S` giảm dần.

**Người học ảo** (`learner.py`): trí nhớ thật theo FSRS-6, mỗi tham số = mặc định × e^N(0; 0,1), kẹp trong giới hạn của py-fsrs. App vẫn xếp lịch bằng tham số mặc định nên chỉ ước lượng được R và S. Mỗi thẻ có dãy ngẫu nhiên riêng, nên cùng seed thì ba cách xếp gặp cùng "vận may" và so được từng cặp.

**Kịch bản**: 90 ngày, 1000 thẻ, 10 từ mới/ngày, nghỉ từ ngày 30; N ∈ {7, 14, 30}, K ∈ {50, 100}, 20 seed. Thẻ mới chấm Good; thẻ cũ nhớ thì Good, quên thì Again.

**Kết quả** (`research/figures/backlog_summary.csv`): số từ còn nhớ ở ngày 90, chênh so với theo hạn, ± khoảng tin cậy 95%.

| Nghỉ | Lượt/ngày | Theo hạn | R thấp nhất | Tăng S nhiều nhất |
|---|---|---|---|---|
| 7 | 50 | 725,8 | +6,4 ± 1,7 | -1,2 ± 1,8 |
| 7 | 100 | 778,1 | -0,1 ± 0,0 | +0,1 ± 0,7 |
| 14 | 50 | 642,0 | +1,0 ± 1,7 | -0,2 ± 2,1 |
| 14 | 100 | 703,8 | -0,3 ± 0,1 | +0,4 ± 0,1 |
| 30 | 50 | 508,5 | +0,0 ± 0,7 | +1,2 ± 1,4 |
| 30 | 100 | 541,8 | -0,1 ± 0,1 | -0,3 ± 0,1 |

- Ba cách gần như hoà: chênh lệch lớn nhất chưa tới 1% tổng số từ. Số ngày hết dồn bài cũng chênh không quá 0,2 ngày.
- Chỗ khác biệt rõ nhất là nghỉ 7 ngày, 50 lượt/ngày: R thấp nhất hơn vài từ. Phần hơn này gần bằng số từ mới học thêm được (cột `learned`), không phải do nhớ từ cũ tốt hơn.
- Vài chênh lệch ở K = 100 có khoảng tin cậy không chứa 0 nhưng chỉ dưới nửa từ, không có ý nghĩa thực tế.
- Nghỉ bao lâu và học bao nhiêu lượt mỗi ngày ảnh hưởng lớn hơn nhiều so với cách xếp.

**Chạy lại (C6, 31/12/2026)**: cả 360 lượt mô phỏng cho CSV và hình giống hệt bản đã lưu.

**Trong app**: khi số thẻ đến hạn vượt giới hạn trong ngày, `ReviewQueueBuilder` xếp theo R thấp nhất: có một kịch bản hơn rõ, các kịch bản khác kém không quá 0,3 từ. Không dồn bài thì vẫn theo hạn.

**Giới hạn**: một phiên mỗi ngày nên bước học 1 và 10 phút dồn sang hôm sau; không có Hard/Easy; dồn bài chỉ vài trăm thẻ; trí nhớ thật vẫn cùng dạng công thức với bộ lập lịch.

**Chạy lại**
- `research/.venv/Scripts/python -m pip install -r research/requirements.txt`
- `research/.venv/Scripts/python -m unittest discover -s research/tests`
- `research/.venv/Scripts/python research/sim/simulate.py` (ghi lại CSV và hình trong `research/figures/`)

## SM-2 (C)

Thuật toán của Wozniak (SuperMemo, 1990), làm mốc để so với FSRS. Code: `research/srs/sm2.py`, đối chiếu với [bài gốc](https://super-memory.com/english/ol/sm2.htm) và [mã nguồn của tác giả](https://super-memory.com/english/ol/sm2source.htm).

**Ba biến của một thẻ**
- **EF – easiness factor**: thẻ dễ cỡ nào, bắt đầu 2,5, không bao giờ dưới 1,3.
- **n**: số lần nhớ liên tiếp.
- **I**: khoảng cách tới lần ôn sau (ngày).

**Mỗi lần ôn** người học tự chấm q từ 0 đến 5. Nút trong app đổi thành: Again → 1, Hard → 3, Good → 4, Easy → 5.
- Nhớ (q ≥ 3): I = 1 ở lần đầu, 6 ở lần hai, sau đó I = I trước × EF, làm tròn.
- Quên (q < 3): n về 0, I về 1 ngày, học lại từ đầu.
- Sau đó EF' = EF + 0,1 − (5 − q)·(0,08 + (5 − q)·0,02). Tức là Easy +0,1; Good giữ nguyên; Hard −0,14; Again −0,54.

**Ví dụ** ba lần Easy: I = 1, 6, rồi 6 × 2,7 = 16,2 → 16 ngày. EF dùng để nhân là EF **trước** lần ôn đó (2,7), sau lần ôn mới thành 2,8.

**Chỗ phải tự quyết**
- Khi quên, bài viết gốc nói giữ nguyên EF nhưng mã nguồn của tác giả vẫn giảm EF. Nhóm theo mã nguồn, giống srs-benchmark.
- SM-2 không dự đoán xác suất nhớ. Để so được với FSRS và HLR, nhóm giả định nhớ 90% đúng ngày hẹn và quên theo hàm mũ: p = 0,9^(t / I). Đây là giả định của nhóm, không thuộc SM-2, nên sai số đo được là của cả SM-2 lẫn giả định này.
- Khoảng cách tối đa 36500 ngày, giống py-fsrs.

**Khác FSRS**
- SM-2 chỉ nhìn điểm chấm, không nhìn thực tế đã nghỉ bao lâu: ôn trễ 30 ngày mà vẫn nhớ thì I tính ra y như ôn đúng hẹn. FSRS thì tăng S nhiều hơn vì R lúc đó thấp.
- Mọi thẻ đều bắt đầu 1 rồi 6 ngày, dù lần đầu bấm Hard hay Easy.
- Không đặt được mức ghi nhớ mong muốn.

## HLR (C)

Half-life regression (Settles & Meeder, Duolingo, 2016): học từ dữ liệu xem một từ bao lâu thì quên một nửa. Code: `research/srs/hlr.py`, đối chiếu với [mã nguồn của Duolingo](https://github.com/duolingo/halflife-regression) và `models/hlr.py` của srs-benchmark.

**Công thức**
- Xác suất nhớ sau Δ ngày: p = 2^(−Δ / h), với h là **chu kỳ bán rã** (ngày). Đúng h ngày thì còn nhớ 50%.
- h = 2^(θ · x), với x = [√(1 + số lần nhớ), √(1 + số lần quên), 1].
- θ gồm 3 số học từ dữ liệu. θ₁ dương: nhớ càng nhiều lần thì h càng dài. θ₂ âm: quên càng nhiều thì h càng ngắn. θ₃ là mức chung.

**Ví dụ** θ = [1, −1, 1], thẻ đã nhớ 3 lần, chưa quên: x = [2, 1, 1], h = 2^(2 − 1 + 1) = 4 ngày. Sau 8 ngày p = 2^(−2) = 25%.

**Tìm θ**: chọn θ làm log-loss nhỏ nhất, tức là làm cho những gì đã xảy ra (nhớ hay quên) có xác suất cao nhất. Hàm này lồi nên chỉ có một đáy; dùng phương pháp Newton nên bắt đầu từ đâu cũng ra cùng kết quả. Có thêm một lượng phạt rất nhỏ (l2 = 0,001) để θ không chạy ra vô cùng khi dữ liệu không có lần quên nào.

**Khác bản gốc của Duolingo**
- Duolingo dùng sai số bình phương trên tỉ lệ nhớ của cả một buổi học. Mỗi lần ôn Anki chỉ có nhớ hoặc quên, nên nhóm dùng log-loss, giống srs-benchmark.
- Bỏ trọng số riêng cho từng từ, vì thẻ Anki của mỗi người là khác nhau.
- h tối đa 36500 ngày thay vì 274 ngày, vì có người học Anki nhiều năm.

**Khác FSRS**
- HLR chỉ đếm số lần nhớ và quên, không biết thứ tự và khoảng cách giữa các lần ôn. Ôn 5 lần trong 5 ngày hay trong 5 tháng cho cùng một h.
- Hard, Good, Easy đều tính như nhau là "nhớ".
- Đường quên hàm mũ rơi về 0 nhanh hơn nhiều so với hàm luỹ thừa của FSRS khi nghỉ lâu.

## So sánh trên dữ liệu thật (C)

**Câu hỏi**: trước mỗi lần ôn, mô hình nào đoán xác suất nhớ đúng nhất? Code: `research/eval/`. Dữ liệu và giấy phép: [research/README.md](../research/README.md).

**Cách làm**
- 199 người dùng Anki, chia ngẫu nhiên theo người: 159 người để học (5,9 triệu lượt ôn), 40 người để thử (gần 2 triệu lượt). Không ai nằm ở cả hai phần.
- Mỗi thẻ mỗi ngày chỉ giữ lần ôn đầu tiên. Lần ôn đầu tiên của thẻ không được tính vì chưa có lịch sử để đoán.
- FSRS-6 dùng tham số mặc định, giống app. SM-2 không có gì để học. HLR và "đoán cố định" (luôn đoán tỉ lệ nhớ chung 84,1%) học từ 159 người.
- Tính chỉ số cho từng người rồi lấy trung bình, giống srs-benchmark.

**Ba chỉ số**
- Log-loss (thấp là tốt): phạt nặng khi đoán chắc chắn mà sai.
- RMSE(bins) (thấp là tốt): gom các lượt ôn giống nhau, so xác suất đoán với tỉ lệ nhớ thật.
- AUC (cao là tốt): khả năng xếp lượt nhớ cao hơn lượt quên; 0,5 là đoán mò.

**Kết quả** (`research/figures/eval_summary.csv`; ± là khoảng tin cậy 95% theo người dùng)

| Mô hình | Log-loss | RMSE(bins) | AUC |
|---|---|---|---|
| **FSRS-6** (mặc định) | **0,411 ± 0,061** | **0,107 ± 0,020** | **0,696 ± 0,032** |
| Đoán cố định | 0,461 ± 0,065 | 0,150 ± 0,025 | 0,500 |
| HLR | 0,569 ± 0,094 | 0,182 ± 0,025 | 0,607 ± 0,039 |
| SM-2 | 0,873 ± 0,167 | 0,219 ± 0,024 | 0,624 ± 0,035 |

Số srs-benchmark công bố (10 nghìn người, không tính ôn lại trong ngày, commit `d26d979`):

| Mô hình | Log-loss | RMSE(bins) | AUC |
|---|---|---|---|
| FSRS-6 (tối ưu cho từng người) | 0,346 | 0,065 | 0,703 |
| AVG (tỉ lệ nhớ của từng người) | 0,395 | 0,103 | 0,500 |
| HLR (học cho từng người) | 0,469 | 0,128 | 0,637 |
| SM-2 | không có trong bảng | | |

- FSRS-6 tốt nhất ở cả ba chỉ số. Xét log-loss từng người, FSRS-6 hơn SM-2 ở 38/40 người, hơn HLR ở 39/40, hơn đoán cố định ở 35/40.
- HLR và SM-2 thua cả đoán cố định về log-loss và RMSE, dù AUC cao hơn 0,5: chúng biết thẻ nào dễ quên hơn nhưng nói sai con số. Hình `eval_calibration.png` cho thấy khi hai mô hình này đoán gần 0% thì thực tế vẫn nhớ khoảng 60%.
- Thứ tự FSRS-6 > đoán trung bình > HLR trùng với srs-benchmark.

**Không so trực tiếp số tuyệt đối với srs-benchmark được**, vì họ học tham số riêng cho từng người theo thời gian, có 10 nghìn người, và lọc bớt lượt ôn bất thường. Chỉ nên so thứ tự.

**Giới hạn**
- Điểm của SM-2 phụ thuộc vào giả định p = 0,9^(t / I) của nhóm, SM-2 gốc không đoán xác suất. Kết quả này không nói lịch ôn của SM-2 tệ bao nhiêu.
- Tham số mặc định của FSRS-6 được tác giả rút ra từ dữ liệu người dùng Anki, có thể gồm cả những người trong phần thử, nên FSRS-6 có thể được lợi.
- 40 người là ít, khoảng tin cậy còn rộng. Người dùng Anki học nhiều môn, không chỉ tiếng Trung.
