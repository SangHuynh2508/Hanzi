# Test tay

Mỗi kịch bản ghi kết quả thật và ngày chạy. **Chưa chạy** nghĩa là chưa ai thử, không suy ra từ test tự động. Lỗi thì mở GitHub Issue và ghi số issue vào cột kết quả.

Máy thử: MuMu là máy ảo Android 15 trên máy leader. Điện thoại thật chưa thử.

## Tài khoản

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| A1 | Đăng ký bằng email mới, mật khẩu nhập lại khớp | Vào Trang chủ, tài khoản mới chưa có bộ nào | Chưa chạy | |
| A2 | Đăng ký với hai mật khẩu khác nhau | Báo lỗi ở ô nhập lại, không gửi đi | Chưa chạy | |
| A3 | Đăng nhập sai mật khẩu | Báo lỗi tiếng Việt, vẫn ở màn đăng nhập | Chưa chạy | |
| A4 | Đăng nhập, tắt hẳn app, mở lại | Vào thẳng Trang chủ | Đạt trên MuMu | 31/12/2026 |

## Bộ từ và thẻ

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| B1 | Bộ từ → Tạo bộ → HSK 1 | Có bộ HSK 1 với 150 thẻ | Chưa chạy | |
| B2 | Tạo bộ trống → Thêm thẻ → gõ 学生 → chọn gợi ý → Lưu thẻ | Pinyin, Hán-Việt, nghĩa tự điền; thẻ nằm trong bộ | Chưa chạy | |
| B3 | Vuốt xoá một thẻ → Hoàn tác | Thẻ biến mất rồi hiện lại | Chưa chạy | |
| B4 | Đổi tên bộ, rồi xoá bộ | Tên mới hiện ngay; bộ mất khỏi danh sách | Chưa chạy | |

## Tra từ

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| T1 | Tìm lần lượt `学生`, `xuesheng`, `học sinh` | Cả ba đều ra 学生, âm HỌC SINH | MuMu: `xuesheng` ra 学生, HỌC SINH; hai cách còn lại chưa chạy | 31/12/2026 |
| T2 | Mở 你, 长城, 校长 | NHĨ, TRƯỜNG THÀNH, HIỆU TRƯỞNG | Đạt trên MuMu (mở 你好 thay cho 你). Lần đầu ra NỄ HẢO, đã sửa ở PR 21 | 31/12/2026 |
| T3 | Ở chi tiết từ bấm Nghe phát âm | Nghe đúng tiếng Trung | Chưa chạy | |
| T4 | Thêm vào bộ… → chọn bộ | Có thông báo đã thêm; thẻ nằm trong bộ đó | Chưa chạy | |

## Ôn tập

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| O1 | Ôn ngay → Lật thẻ → Hiện đáp án → chọn một nút | Sang thẻ kế; mỗi nút ghi khoảng cách tới lần ôn sau | Chưa chạy | |
| O2 | Kiểu Gõ pinyin: gõ `xue2sheng1`, rồi gõ sai thanh ở thẻ khác | Đúng; sai thanh vẫn được tính nhưng báo là sai thanh | Chưa chạy | |
| O3 | Kiểu Trắc nghiệm, chọn sai một câu | Hiện đáp án đúng, thẻ được ôn lại sớm | Chưa chạy | |
| O4 | Ôn hết phiên → Về Trang chủ | Có tổng kết; số thẻ cần ôn giảm | Chưa chạy | |

## Thống kê và cài đặt

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| S1 | Ôn vài thẻ rồi mở Thống kê | Chuỗi ngày và biểu đồ dự báo thay đổi | Chưa chạy | |
| S2 | Cài đặt → Giao diện → Tối, mở lại app | Nền tối được giữ | Chưa chạy | |
| S3 | Đổi Từ mới mỗi ngày | Số thẻ mới ở Trang chủ đổi theo | Chưa chạy | |
| S4 | Mở Nguồn dữ liệu và giấy phép | Có đủ sáu nguồn, gồm hanviet-pinyin-wordlist | Đạt trên MuMu | 31/12/2026 |

## Nhắc ôn

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| N1 | Bật Nhắc ôn hằng ngày, đặt giờ sau 2 phút, về màn hình chính | Xin quyền thông báo; tới giờ có thông báo (có thể trễ vài phút) | Chưa chạy | |
| N2 | Từ chối quyền thông báo | App báo chưa có quyền, không bị lỗi | Chưa chạy | |
| N3 | Bấm vào thông báo | Mở Trang chủ | Chưa chạy | |

## Mạng và đồng bộ

| # | Bước | Kết quả mong đợi | Kết quả thực tế | Ngày |
|---|---|---|---|---|
| M1 | Tắt mạng, ôn một thẻ | Ôn bình thường; Trang chủ báo chưa đồng bộ | Đạt trên MuMu | 01/01/2027 |
| M2 | Bật mạng lại | Tự đồng bộ, trạng thái đổi | Đạt trên MuMu, đẩy lên Firestore thật trong 14 giây | 01/01/2027 |
| M4 | Tắt mạng, ôn một thẻ rồi thoát giữa phiên | Trang chủ hiện số mục đang chờ, không hiện "Đã đồng bộ" | Đạt trên MuMu: hiện 2 mục đang chờ | 01/01/2027 |
| M3 | Đăng xuất khi còn dữ liệu chưa đẩy lên và đang mất mạng | Có cảnh báo mất dữ liệu; Huỷ thì còn nguyên | Chưa chạy | |

# Đồng bộ: test tự động và việc còn chờ

## D5 – Firestore SyncService

### Đã kiểm thử tự động

- Push deck, card, review log và settings; xác nhận document có `serverUpdatedAt` và dirty flag được dọn sau commit.
- LWW: giữ local mới hơn; lấy remote mới hơn, bao gồm tombstone; settings được pull.
- Review log trùng ID không được chèn lần hai.
- Offline, exception và timeout giữ nguyên dirty flag; status phản ánh offline/error.
- Chia batch 501 bản ghi thành batch không quá 500 thao tác.
- Hai lần `syncNow()` đồng thời chỉ chạy một lượt; thay đổi local phát sinh trong lúc push vẫn dirty.
- Fake Firestore rules cho phép người dùng đọc/ghi dữ liệu của mình, từ chối người dùng khác và đường dẫn công khai.

### Còn chờ xác minh trên Firebase Rules Playground

Rules thật chưa được deploy và Firebase CLI/Firestore Emulator chưa có trong môi trường này. Trong Firebase Console mở Rules Playground, dùng rules ở `firestore.rules` rồi kiểm tra:

| Authentication | Operation | Path | Kết quả mong đợi |
|---|---|---|---|
| Không đăng nhập | get | `/users/user-a/decks/deck-1` | Deny |
| UID `user-a` | get | `/users/user-a/decks/deck-1` | Allow |
| UID `user-a` | create/update/delete | `/users/user-a/cards/card-1` | Allow |
| UID `user-a` | get/write | `/users/user-b/reviewLogs/log-1` | Deny |
| UID `user-a` | get/write | `/public/deck-1` | Deny |

Chưa ghi nhận các phép thử Console này là đã chạy.

## D6 – Tự động đồng bộ và đăng xuất

### Kiểm thử tự động

- SyncCubit kích hoạt đồng bộ lúc khởi động, resume, mạng trở lại, hoàn tất ôn và thao tác thủ công; các yêu cầu không chạy chồng.
- Trạng thái đồng bộ được ánh xạ ra nhãn tiếng Việt; Trang chủ hiển thị trạng thái và Cài đặt có nút đồng bộ thủ công.
- Log ôn mới kéo về được replay theo lịch sử của thẻ, không nhân đôi log; cập nhật lịch thẻ replay được đẩy lại.
- Hai máy (hai DB, chung Fake Firestore): đăng nhập máy mới giữ nguyên ngày ôn; máy kia sửa thẻ sau không làm mất lần ôn; ôn một thẻ không tải lại cả bộ sưu tập.
- Đăng xuất rồi đăng nhập lại vẫn đồng bộ; đăng xuất huỷ thông báo nhắc ôn.
- Đăng xuất: đồng bộ trước khi hiện xác nhận khi online; Huỷ giữ nguyên dữ liệu; xác nhận bỏ dữ liệu pending chỉ xoá dữ liệu người dùng cục bộ, không xoá Firestore.
- Đổi tài khoản dọn dữ liệu người dùng cục bộ trước khi đồng bộ tài khoản mới; listener được đóng cùng cubit.

`flutter analyze` và toàn bộ `flutter test` đều đạt. Kiểm thử này dùng DB in-memory và Fake Firestore; chưa chứng minh quyền truy cập với Firebase project thật.

### Hai thiết bị Android – còn chờ thực hiện

1. Cài cùng bản app và đăng nhập cùng một tài khoản trên thiết bị A và B.
2. Đồng bộ ban đầu trên cả hai thiết bị để lấy chung bộ từ/thẻ.
3. Tắt mạng trên cả hai thiết bị. Trên A ôn một thẻ; trên B ôn một thẻ khác. Ghi lại hai thẻ và trạng thái trước khi nối mạng.
4. Bật mạng ở A rồi B, chờ trạng thái đồng bộ hoàn tất trên cả hai.
5. Kiểm tra hai thiết bị có đủ cả hai review log, lịch FSRS của mỗi thẻ đã replay từ toàn bộ log, không có log trùng và dữ liệu vẫn đúng sau khi đóng/mở app.
6. Lặp lại với một bộ/thẻ bị xoá mềm trên A để xác nhận tombstone không làm dữ liệu xuất hiện lại ở B.

Chưa chạy kiểm thử hai thiết bị; cần tài khoản Firebase thử nghiệm và hai điện thoại/emulator có quyền truy cập cùng Firebase project.
