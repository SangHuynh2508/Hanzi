# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

Người Việt học từ vựng tiếng Trung, từ người mới bắt đầu (HSK 1–2, chưa quen pinyin và thanh điệu) tới người học lâu năm (HSK 5–6). App hướng tới cách dùng giống Anki: mở app, ôn hết số thẻ đến hạn trong ngày, thêm từ mới theo giới hạn, quay lại hôm sau. Người dùng tự quản lý bộ từ của mình, có sẵn bộ HSK 1–6 để bắt đầu.

## Product Purpose

Giúp người Việt nhớ từ vựng tiếng Trung lâu dài với ít lượt ôn nhất: lịch ôn tính bằng FSRS-6, mỗi thẻ có chữ Hán, pinyin, âm Hán-Việt, nghĩa tiếng Việt và cách tách bộ thủ. Thành công là người học giữ được thói quen ôn mỗi ngày và số từ "đang nhớ" tăng dần.

Đồ án môn CMP177 (Lập trình trên thiết bị di động), nhóm 3 người, demo trên điện thoại Android thật.

## Positioning

Âm Hán-Việt là trung tâm: 学生 = HỌC SINH. Đây là cầu nối riêng của người Việt mà Anki hay các app học tiếng Trung cho người nói tiếng Anh không có. Âm Hán-Việt được hiển thị ngang hàng với pinyin và nghĩa, không phải thông tin phụ.

## Operating Context

- Phiên ôn ngắn trên điện thoại, mỗi ngày, có thể hoàn toàn offline.
- Bốn kiểu ôn: lật thẻ (tự chấm Again/Hard/Good/Easy, mỗi nút hiện khoảng cách tới lần ôn sau), trắc nghiệm nghĩa, gõ pinyin (nhận `xue2sheng1` hoặc `xuéshēng`), nghe chọn chữ Hán. Thẻ mới luôn hiện kiểu lật thẻ ở lần đầu.
- Người học nghỉ nhiều ngày sẽ bị dồn bài; app chọn thẻ ưu tiên khi số thẻ đến hạn vượt giới hạn trong ngày.
- Nhắc ôn bằng thông báo cục bộ hằng ngày.

## Capabilities and Constraints

- Flutter, Android minSdk 23; không làm iOS. Cấu trúc 4 tab: Trang chủ, Bộ từ, Tra từ, Thống kê; ≥600 dp dùng NavigationRail.
- Chữ hiển thị trong app bằng tiếng Việt.
- Tra từ offline theo chữ Hán, pinyin (có hoặc không dấu), Hán-Việt (có hoặc không dấu), nghĩa; phát âm bằng TTS.
- Thống kê: số từ theo HSK, streak, dự báo số thẻ đến hạn 30 ngày, đường cong lãng quên.
- Cài đặt: tỉ lệ ghi nhớ mong muốn (0.80–0.95), số từ mới mỗi ngày (mặc định 10), giờ nhắc, sáng/tối.
- Đăng nhập Firebase, đồng bộ Firestore; trạng thái đồng bộ phải nhìn thấy được.
- Không làm: chấm thanh điệu, hoạt hình thứ tự nét, optimizer tham số FSRS.

## Brand Commitments

- Tên app: **Hanzi**.

## Evidence on Hand

- Từ điển nhóm tự build từ CVDICT, CC-CEDICT, Unihan `kVietnamese`, Make Me a Hanzi, danh sách HSK 2.0 (`assets/dictionary.sqlite`, giấy phép CC BY-SA 4.0; app phải có màn "Nguồn dữ liệu & giấy phép").
- Chưa có người dùng thật, đánh giá, số liệu sử dụng hay ảnh minh hoạ. Không bịa các thứ này trong thiết kế.

## Product Principles

1. Hán-Việt đi cùng mọi lần chữ Hán xuất hiện.
2. Hôm nay cần làm gì phải rõ ngay khi mở app; mọi thứ khác đứng sau.
3. Ôn nhanh bằng một tay: thao tác chính trong tầm ngón cái, không bắt người học suy nghĩ về giao diện.
4. Trung thực về trí nhớ: hiển thị số liệu thật từ FSRS (khoảng ôn, độ nhớ), không gamification giả.
5. Dùng được offline như online.
