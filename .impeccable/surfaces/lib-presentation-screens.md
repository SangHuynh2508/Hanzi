---
version: 1
slug: "lib-presentation-screens"
primary_target: "lib/presentation/screens"
related_targets: []
---

# Surface: Hanzi Android app – luồng chính (Figma)

Mode: Operate. Phone (Android compact, 412×915), light scheme first; dark scheme later.
Scope: Trang chủ, Phiên ôn (lật thẻ mặt trước/mặt sau, trắc nghiệm), Tổng kết, Bộ từ, Chi tiết bộ, Tra từ, Chi tiết từ, Thống kê.
Deliverable: Figma file Qpw0kYQUvop9MHjPFThWbx (editable layers, local components, variables). No web build.

## Direction contract

THESIS: Mỗi từ là một mục từ điển Hán-Việt in chì: chữ Hán đầu mục, âm HÁN-VIỆT in hoa, pinyin nghiêng, nghĩa đánh số. Từ chối bố cục mặc định của ngành: lưới card bo tròn, con số khổng lồ kiểu dashboard, gamification.

OWN-WORLD: Giấy in xám trắng lạnh (#F6F6F3), mực chì (#121212), một màu son (#C62828) cho đầu mục và việc cần làm, xanh đá (#3A4A5C) cho pinyin/chú thích. Chữ Hán đặt bằng Noto Serif SC (kiểu Tống in sách); giao diện Roboto. Mục phân cách bằng đường kẻ 1 px, không card nổi, bo góc 4 dp. Mục lục có dấu chấm dẫn (HSK 1 ······ 12).

STORY: Mở app là thấy trang mục lục hôm nay: bao nhiêu thẻ cần ôn, bắt đầu một chạm. Ôn là lật từng mục từ; mặt sau là mục từ đầy đủ, chấm điểm bằng 4 nút có khoảng ôn thật từ FSRS.

FIRST VIEWPORT: Trang chủ: câu đầu mục “Hôm nay” cỡ headline, dòng nêu số thẻ ôn và từ mới, nút “Ôn ngay” filled màu son trong vùng ngón cái; bên dưới là mục lục bộ từ với dấu chấm dẫn và số đến hạn; thanh điều hướng 4 tab Material.

FORM: Trang từ điển Hán-Việt, vị trí 1 trong danh sách của mình (IMPECCABLE’S PICK); seed key 33b7e45b. Kỷ luật mượn từ các hướng bị loại: thứ bậc chỉ bằng cỡ chữ; ba giá trị + một màu son; mỗi lượt ôn để lại dấu chấm điểm, số còn lại luôn hiện; chỉ một điểm nhấn trên mục đang chọn.

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
