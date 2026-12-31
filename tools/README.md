# Pipeline từ điển Hanzi

Pipeline tạo `assets/dictionary.sqlite` dùng schema SQL chuẩn trong
`lib/data/db/dictionary.drift`. Script Python chỉ chạy lúc build dữ liệu; app
Flutter tiếp tục mở bản SQLite chỉ đọc đã đóng gói trong assets.

## Nguồn và giấy phép

| Dữ liệu | Nguồn đã dùng | Giấy phép |
|---|---|---|
| Chữ giản thể/phồn thể, pinyin, nghĩa Anh | [CC-CEDICT/MDBG](https://www.mdbg.net/chinese/dictionary?page=cc-cedict), bản tải ngày 2026-12-28 | CC BY-SA 4.0 |
| Nghĩa Việt | [CVDICT](https://github.com/ph0ngp/CVDICT), commit `c379d909e308343a247e51619f7839a2060a271c` | CC BY-SA 4.0 |
| Cấp HSK 2.0 và thứ hạng tần suất | [complete-hsk-vocabulary](https://github.com/drkameleon/complete-hsk-vocabulary), commit `7ac65bf1a6387d35f1ade478906172a19311c7f9` | MIT |
| Âm Hán-Việt theo ký tự và pinyin | [hanviet-pinyin-wordlist](https://github.com/ph0ngp/hanviet-pinyin-wordlist), commit `b9923df92c8b55f013001390e37cddd35e986dc1` | MIT |
| Cặp chữ giản thể/phồn thể, tần suất cách đọc | [Unicode Unihan](https://www.unicode.org/Public/18.0.0/ucd/Unihan.zip), UCD 18.0.0 | Unicode Terms of Use |
| Bộ thủ, decomposition, nghĩa ký tự | [Make Me a Hanzi](https://github.com/skishore/makemeahanzi), chỉ `dictionary.txt`, commit `bddc96d41bef78427ed0e034e9f7e31d71fd1b92` | LGPL-3.0-or-later |

**Thay đổi giấy phép CC-CEDICT so với kế hoạch ban đầu:** tài liệu cũ ghi
CC BY-SA 3.0; trang tải chính thức MDBG hiện ghi CC BY-SA 4.0. Dùng bản hiện hành
theo CC BY-SA 4.0 theo xác nhận của người phụ trách D2. CVDICT cũng ghi rõ giấy
phép CC BY-SA 4.0 và nguồn gốc dịch từ CC-CEDICT. Cần giữ bảng attribution này
khi phân phối database.

Raw source không commit vào repository. Tải vào các đường dẫn đã bị `.gitignore`
loại trừ (`tools/raw/`):

```powershell
New-Item -ItemType Directory -Force tools/raw/cedict,tools/raw/cvdict,tools/raw/hsk,tools/raw/unihan,tools/raw/hanviet,tools/raw/makemeahanzi
Invoke-WebRequest 'https://www.mdbg.net/chinese/export/cedict/cedict_1_0_ts_utf-8_mdbg.zip' -OutFile tools/raw/cedict/cedict.zip
Invoke-WebRequest 'https://raw.githubusercontent.com/ph0ngp/CVDICT/c379d909e308343a247e51619f7839a2060a271c/CVDICT.u8' -OutFile tools/raw/cvdict/CVDICT.u8
Invoke-WebRequest 'https://raw.githubusercontent.com/drkameleon/complete-hsk-vocabulary/7ac65bf1a6387d35f1ade478906172a19311c7f9/complete.json' -OutFile tools/raw/hsk/complete.json
Invoke-WebRequest 'https://www.unicode.org/Public/18.0.0/ucd/Unihan.zip' -OutFile tools/raw/unihan/Unihan.zip
Invoke-WebRequest 'https://raw.githubusercontent.com/ph0ngp/hanviet-pinyin-wordlist/b9923df92c8b55f013001390e37cddd35e986dc1/hanviet.csv' -OutFile tools/raw/hanviet/hanviet.csv
Invoke-WebRequest 'https://raw.githubusercontent.com/skishore/makemeahanzi/bddc96d41bef78427ed0e034e9f7e31d71fd1b92/dictionary.txt' -OutFile tools/raw/makemeahanzi/dictionary.txt
```

CC-CEDICT is served as a latest-release URL rather than an immutable URL. Check
its release date and retain the SHA-256 printed by the builder when rebuilding.

## Quy tắc build

- Chỉ nhận `old-1` đến `old-6` từ HSK JSON; bỏ nhãn HSK 3.0 (`new-*`). Nếu một từ
  xuất hiện ở nhiều cấp HSK 2.0, gán cấp nhỏ nhất vào cột `hsk_level`.
- `hsk_level` chỉ gán cho cách đọc mà HSK dạy, không gán cho họ người, dị thể hay
  âm hiếm của cùng chữ. Chọn theo tần suất `kHanyuPinlu` của Unihan; từ nào quy tắc
  chọn sai thì ghi trong `HSK_READINGS` (`build_dictionary.py`). Từ HSK liệt kê hai
  cách đọc (长, 还, 得, 只, 过) có hai mục.
- Pinyin viết hoa (họ, tên riêng) là mục riêng: 能 [Neng2] không gộp với 能 [neng2].
- CC-CEDICT là nguồn mục từ. CVDICT ghép chính xác theo giản thể và pinyin đã
  chuẩn hóa, ưu tiên đúng cả phồn thể; không fuzzy-match. Khi thiếu nghĩa Việt thì dùng nghĩa Anh theo spec.
- Ba từ HSK 2.0 không có trong snapshot CC-CEDICT đã tải được bổ sung bằng pinyin,
  phồn thể và nghĩa Anh từ chính entry HSK MIT. Không tự tạo nội dung.
- `pinyin` được chuyển từ số thanh sang dấu thanh; `*_plain` và `meaning_vi_plain`
  theo contract `test/fixtures/normalize_samples.json`.
- Âm tiết chỉ có phụ âm như `m2` không có nguyên âm để đặt dấu; giữ số thanh ở
  `pinyin` để không gộp các phát âm khác nhau. `pinyin_plain` vẫn là `m`.
- Âm Hán-Việt tra theo chữ phồn thể **và pinyin của chữ đó trong từ** (长城 là
  "trường thành", 校长 là "hiệu trưởng"); nhiều âm thì lấy âm đầu tiên trong nguồn.
  Không dùng Unihan `kVietnamese` vì lẫn âm Nôm (你 "nể", 年 "nên"). Sửa âm
  của một chữ ở `overrides/hanviet_chars.csv` (theo pinyin, áp cho mọi từ); sửa riêng
  một từ ở `overrides/hanviet.csv`.
  Thiếu âm của một chữ thì để trống cả từ (北京 không thành "kinh"). Radical, decomposition và nghĩa ký tự lấy từ
  Make Me a Hanzi `dictionary.txt`.
- Bảng được tạo bằng cách chạy nguyên văn `dictionary.drift`, rồi rebuild FTS5.
  Không thêm cột ngoài schema và không đưa từ loại/ví dụ vào database vì schema
  hiện tại không có các trường đó.
- `freq_rank` chỉ có cho mục xuất hiện trong HSK source; các mục CC-CEDICT khác để
  `NULL` thay vì tự suy đoán thứ hạng.

## Chạy

Từ thư mục gốc repository, với Python 3.11 trở lên:

```powershell
python -m unittest discover -s tools -p "test_*.py"
python tools/build_dictionary.py
python tools/check_dictionary.py
```

Các đường dẫn nguồn có thể truyền riêng bằng `--cedict`, `--cvdict`, `--hsk`,
`--unihan`, `--hanviet`, `--makemeahanzi`; `--schema`, override CSV và `--output` cũng nhận
đường dẫn riêng. Builder dùng standard library, không cần pip package mới.

Mặc định builder giữ toàn bộ CC-CEDICT (hơn 100.000 mục) và mọi từ HSK 2.0.
Nếu asset lớn hơn 40 MB, có thể thử `--hsk-plus-top 30000`: vẫn giữ toàn bộ HSK
2.0 và thêm các từ trong HSK source có `frequency <= 30000`. Đây là cutoff trên
trường rank mà HSK source cung cấp, không phải một corpus top-30.000 độc lập.

Override CSV có header bắt buộc:

```text
meaning_vi.csv: simplified,pinyin,meaning_vi
hanviet.csv: simplified,han_viet
```

`pinyin` viết cách từng âm tiết, số thanh hoặc dấu thanh đều được (`nü3 ren2`,
`nǚ rén`); tên riêng viết hoa. Dòng không khớp mục nào làm build dừng và báo lỗi.
Lệnh build in danh sách từ HSK còn thiếu Hán-Việt, xếp theo cấp.

## Kiểm tra đầu ra

`check_dictionary.py` kiểm tra `user_version`, `integrity_check`, số lượng mục,
không trùng khóa từ điển, đủ từ ở cả sáu cấp HSK, mẫu `学生` (Hán-Việt, pinyin
plain, HSK 1), truy vấn FTS `xue*`, và in các từ HSK đang dùng nghĩa Anh fallback.
Script builder cũng in số dòng nguồn/trùng đã gộp, số ký tự Hanzi, thiếu Hán-Việt,
kích thước SQLite và SHA-256 của các file raw đã dùng.

**Attribution:** CC-CEDICT © contributors, via MDBG; CVDICT và hanviet-pinyin-wordlist © Phong Phan;
complete-hsk-vocabulary © Yanis Zafirópulos; Make Me a Hanzi © Skishore; Unicode
Consortium. Database chứa dữ liệu từ nhiều nguồn; xem giấy phép từng nguồn ở bảng
trên trước khi phân phối.
