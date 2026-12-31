# Nghiên cứu

So sánh FSRS-6, SM-2, HLR và mô phỏng dồn bài. Giải thích thuật toán và kết quả: [docs/algorithms.md](../docs/algorithms.md).

## Cài đặt

Python 3.11 trở lên, chạy ở thư mục gốc của repo:

```powershell
python -m venv research/.venv
research/.venv/Scripts/python -m pip install -r research/requirements.txt
```

## Chạy

| Lệnh (sau `research/.venv/Scripts/python`) | Việc |
|---|---|
| `-m unittest discover -s research/tests` | Test, không cần dữ liệu |
| `research/sim/simulate.py` | Mô phỏng dồn bài |
| `research/eval/evaluate.py` | So ba mô hình trên dữ liệu Anki (khoảng 20 giây) |

Kết quả ghi vào `research/figures/`.

## Dữ liệu: anki-revlogs-10k

[anki-revlogs-10k](https://huggingface.co/datasets/open-spaced-repetition/anki-revlogs-10k) gồm lịch sử ôn của 10 nghìn người dùng Anki. Nhóm chỉ dùng `revlogs/` của người dùng 1 đến 199 (243 MB).

**Điều khoản** (tóm tắt file LICENSE của bộ dữ liệu):
- Dữ liệu được đưa cho dự án FSRS để nghiên cứu trí nhớ. Sinh viên và cá nhân được dùng cho nghiên cứu của mình.
- **Không phát tán lại công khai**, chỉ được dẫn link. Vì vậy `research/data/` nằm trong `.gitignore`; không gửi lên GitHub, Drive công khai, cũng không nộp kèm báo cáo.
- Dùng vào việc khác phải xin phép qua https://anki.tenderapp.com.

**Tải về:** đăng nhập Hugging Face, xin quyền ở trang trên, rồi:

```powershell
research/.venv/Scripts/python -m pip install huggingface_hub
research/.venv/Scripts/hf auth login
research/.venv/Scripts/hf download open-spaced-repetition/anki-revlogs-10k --repo-type dataset --include "revlogs/user_id=[1-9]/*" --include "revlogs/user_id=[1-9][0-9]/*" --include "revlogs/user_id=1[0-9][0-9]/*" --include "LICENSE" --include "README.md" --local-dir research/data/anki-revlogs-10k
```
