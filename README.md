# KeepAwake

App menu bar cho macOS: giữ màn hình sáng, xem thông số hệ thống ngay trong popover.

## Tính năng
- Click icon trên menu bar để mở popover; click phải để mở menu nhanh.
- Giữ màn hình sáng, có hẹn giờ tự tắt (15 phút → 8 giờ hoặc vô hạn).
- Thông số: CPU, GPU, RAM, ổ cứng, nhiệt độ, tốc độ mạng, số kết nối TCP, pin. Bật/tắt từng mục bằng nút ⚙︎.
- **Màn hình ảo** (`CGVirtualDisplay`, API riêng của Apple) để macOS coi như có màn hình ngoài.
- **Không ngủ khi gập máy** qua `pmset -a disablesleep` (cần quyền admin; app tự trả lại cài đặt khi hết giờ hoặc thoát).

## Build
Cần Xcode Command Line Tools.

```sh
./build.sh
open KeepAwake.app
```

Icon được vẽ bằng code (`tools/make_icon.swift`) và sinh ra `AppIcon.icns` nếu chưa có.

## Font
Giao diện dùng font FZ Poppins nếu có. Font không nằm trong repo: đặt các file
`FZPoppins-Regular.ttf`, `-Medium.ttf`, `-SemiBold.ttf`, `-Bold.ttf` vào thư mục `fonts/` trước khi build.
Không có thì app dùng font hệ thống.

## Lưu ý
- Nhiệt độ đọc qua API cảm biến không công khai; bản macOS sau có thể không đọc được (hiện N/A).
- Màn hình ảo và `disablesleep` ảnh hưởng tới việc máy ngủ khi gập; nhớ tắt khi bỏ máy vào balo.
