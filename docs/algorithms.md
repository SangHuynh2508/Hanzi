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
- Theo hạn: `due` tăng dần (app đang dùng).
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

**Trong app**: khi số thẻ đến hạn vượt giới hạn trong ngày, `ReviewQueueBuilder` xếp theo R thấp nhất: có một kịch bản hơn rõ, các kịch bản khác kém không quá 0,3 từ. Không dồn bài thì vẫn theo hạn.

**Giới hạn**: một phiên mỗi ngày nên bước học 1 và 10 phút dồn sang hôm sau; không có Hard/Easy; dồn bài chỉ vài trăm thẻ; trí nhớ thật vẫn cùng dạng công thức với bộ lập lịch.

**Chạy lại**
- `research/.venv/Scripts/python -m pip install -r research/requirements.txt`
- `research/.venv/Scripts/python -m unittest discover -s research/tests`
- `research/.venv/Scripts/python research/sim/simulate.py` (ghi lại CSV và hình trong `research/figures/`)

## SM-2 (C)

## HLR (C)
