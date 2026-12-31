# Test cases thực tế – đồng bộ Hanzi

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
