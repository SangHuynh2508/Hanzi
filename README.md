# Hanzi

Ứng dụng học từ vựng tiếng Trung cho người Việt: HSK 1–6, âm Hán-Việt (学生 = HỌC SINH), tách bộ thủ, lịch ôn FSRS-6, chạy offline và đồng bộ Firestore.

Đồ án môn **CMP177 – Lập trình trên thiết bị di động**. Đề xuất: [DE_XUAT_DE_TAI.md](DE_XUAT_DE_TAI.md) · Thiết kế: [docs/superpowers/specs](docs/superpowers/specs) · Quy trình nhóm: [CONTRIBUTING.md](CONTRIBUTING.md) · **Thành viên mới: [docs/BAT_DAU.md](docs/BAT_DAU.md)**

## Ảnh màn hình

| Trang chủ | Chi tiết từ | Lật thẻ |
|---|---|---|
| <img src="docs/screenshots/trang-chu.png" width="240" alt="Trang chủ"> | <img src="docs/screenshots/chi-tiet-tu.png" width="240" alt="Chi tiết từ"> | <img src="docs/screenshots/lat-the.png" width="240" alt="Lật thẻ"> |

| Trắc nghiệm | Thống kê | Nền tối |
|---|---|---|
| <img src="docs/screenshots/trac-nghiem.png" width="240" alt="Trắc nghiệm"> | <img src="docs/screenshots/thong-ke.png" width="240" alt="Thống kê"> | <img src="docs/screenshots/trang-chu-toi.png" width="240" alt="Nền tối"> |

## Cài đặt

- Flutter stable 3.50.1, Dart 3.14.0, Android minSdk 23.
- `flutter pub get`
- `dart run build_runner build --delete-conflicting-outputs` (chỉ khi sửa bảng drift; file `*.g.dart` đã được commit)
- Từ khi có đăng nhập (D3): chép `google-services.json` (leader gửi riêng) vào `android/app/`.
- `flutter test`, `flutter run`

## Đáp ứng yêu cầu đồ án

| Yêu cầu | Đáp ứng | Bằng chứng |
|---|---|---|
| Flutter/Dart | Toàn bộ app | [pubspec.yaml](pubspec.yaml), [app.dart](lib/app.dart) |
| Cấu trúc phân lớp | `lib/core`, `lib/data`, `lib/presentation` | [lib](lib/), [architecture_test.dart](test/architecture_test.dart) |
| UI đồng bộ, responsive, animation | Theme sáng/tối, NavigationRail ≥600dp, chuyển trang, skeleton, lật thẻ 3D, Hero | [app_theme.dart](lib/core/theme/app_theme.dart), [responsive_test.dart](test/presentation/responsive_test.dart) (3 cỡ màn × 2 theme), [animations_test.dart](test/presentation/animations_test.dart) |
| Quản lý trạng thái | Cubit (`flutter_bloc`) | [lib/presentation/state](lib/presentation/state/), [test/presentation/state](test/presentation/state/) |
| UI tách khỏi logic | screen → cubit → repository | [architecture_test.dart](test/architecture_test.dart) |
| API: timeout, mất mạng, cache | Firestore timeout 10s, offline-first, SQLite là cache | [sync_service.dart](lib/data/remote/sync_service.dart), [sync_service_test.dart](test/data/remote/sync_service_test.dart); Rules Playground và hai thiết bị còn chờ thử tay |
| Xử lý lỗi | Lỗi đọc/ghi hiện SnackBar, chép từ điển hỏng thì thử lại được | [error_states_test.dart](test/presentation/error_states_test.dart), [splash_test.dart](test/splash_test.dart) |
| Kiểm thử | Unit, cubit, widget, so khớp FSRS với py-fsrs | [test](test/), [srs_scheduler_test.dart](test/data/srs/srs_scheduler_test.dart), CI: [ci.yml](.github/workflows/ci.yml) |
| CRUD | Bộ từ, thẻ | [deck_repository.dart](lib/data/repositories/deck_repository.dart), [card_repository.dart](lib/data/repositories/card_repository.dart), [deck_flow_test.dart](test/presentation/screens/deck_flow_test.dart) |
| Thống kê/biểu đồ | Chuỗi ngày ôn và 3 biểu đồ `fl_chart`: từ theo HSK, dự báo 30 ngày, đường cong lãng quên | [widgets/charts](lib/presentation/widgets/charts/), [stats_screen_test.dart](test/presentation/screens/stats_screen_test.dart) |
| Đăng nhập/Đăng ký | Firebase Auth, phiên đăng nhập được khôi phục, email/password/reset/logout | [auth_repository.dart](lib/data/repositories/auth_repository.dart), [auth_cubit_test.dart](test/presentation/state/auth_cubit_test.dart), [auth_flow_test.dart](test/presentation/screens/auth_flow_test.dart), [responsive_test.dart](test/presentation/responsive_test.dart). `flutter analyze` và `flutter test` đạt; APK debug chờ NDK local được sửa. |
| Thông báo | Local notification nhắc ôn hằng ngày, quyền Android 13+, khôi phục lịch và báo trạng thái quyền | D4: code và test tự động xong; còn thử trên Android 13+ thật. [notification_service.dart](lib/data/services/notification_service.dart), [connectivity_service.dart](lib/data/services/connectivity_service.dart), [notification_service_test.dart](test/data/services/notification_service_test.dart), [settings_screen.dart](lib/presentation/screens/settings/settings_screen.dart) |
| Tìm kiếm | FTS5 theo chữ Hán, pinyin, Hán-Việt, nghĩa | [dictionary_repository.dart](lib/data/repositories/dictionary_repository.dart), [dictionary_repository_test.dart](test/data/repositories/dictionary_repository_test.dart) |
| Lưu cục bộ + đám mây | drift (SQLite) + Firestore; tự đồng bộ khi mở app, resume, có mạng trở lại và kết thúc ôn; trạng thái ở Trang chủ, đồng bộ thủ công và đăng xuất an toàn trong Cài đặt | [app_database.dart](lib/data/db/app_database.dart), [sync_service.dart](lib/data/remote/sync_service.dart), [sync_cubit.dart](lib/presentation/state/sync/sync_cubit.dart), [sync_cubit_test.dart](test/presentation/state/sync_cubit_test.dart), [docs/test-cases.md](docs/test-cases.md); Rules Playground và thử hai thiết bị với Firebase thật còn chờ |

## Nguồn dữ liệu & giấy phép

| Dữ liệu | Nguồn | Giấy phép |
|---|---|---|
| Nghĩa tiếng Việt | CVDICT | CC BY-SA 4.0 |
| Nghĩa tiếng Anh, pinyin | CC-CEDICT (bản MDBG hiện hành) | CC BY-SA 4.0 |
| Âm Hán-Việt | Unihan `kVietnamese` | Unicode License |
| Bộ thủ | Make Me a Hanzi (`dictionary.txt`) | LGPL-3.0+ |
| Danh sách HSK | complete-hsk-vocabulary | MIT |

File `assets/dictionary.sqlite` do nhóm build từ các nguồn trên, phát hành theo CC BY-SA 4.0.
