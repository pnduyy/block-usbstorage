# 🔌 Block / Unblock USB Storage

![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?logo=windows&logoColor=white)
![Admin](https://img.shields.io/badge/Requires-Administrator-red)

Script PowerShell để **chặn / mở chặn ổ lưu trữ USB cho toàn bộ máy** (mọi tài khoản, kể cả admin) bằng cách tắt/bật driver `USBSTOR` và `UASPStor`.
Chuột, bàn phím USB **không bị ảnh hưởng**.

> [!NOTE]
> Script tạo user [`New-LenovoUser.ps1`](README-CreateUser.md) đã tự chặn USB cho cả máy, nên admin cũng không dùng được USB.
> Dùng script này khi cần **mở USB tạm thời**, xong việc thì **chặn lại**.

## 📑 Mục lục

- [Thành phần](#-thành-phần)
- [Cơ chế hoạt động](#️-cơ-chế-hoạt-động)
- [Cách sử dụng](#-cách-sử-dụng)
- [Lưu ý](#️-lưu-ý)

## 📦 Thành phần

| File | Mô tả |
|---|---|
| `block-unblock_usb.ps1` | Script chính: menu tương tác hoặc chạy bằng tham số. |
| `RUN-block_unblock.bat` | File chạy nhanh: gọi script với `-ExecutionPolicy Bypass`, giữ cửa sổ mở. |

**Yêu cầu:** Windows 10/11, Windows PowerShell 5.1+, **quyền Administrator**.

## ⚙️ Cơ chế hoạt động

Script chỉ sửa giá trị `Start` của 2 driver lưu trữ USB trong registry:

```mermaid
flowchart LR
    U["💾 USB flash / ổ SSD-HDD gắn ngoài"] --> D{"Driver<br/>USBSTOR / UASPStor"}
    D -- "Start = 3<br/>(Unblock)" --> OK["✅ Nhận ổ đĩa"]
    D -- "Start = 4<br/>(Block)" --> NO["⛔ Không nạp driver<br/>ổ đĩa không hiện"]
    M["🖱️ Chuột / ⌨️ Bàn phím"] --> H["Driver HID<br/>(không bị đụng tới)"] --> OK2["✅ Hoạt động bình thường"]
```

| Driver | Dùng cho | Registry |
|---|---|---|
| `USBSTOR` | USB flash, ổ cứng gắn ngoài thông thường | `HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR\Start` |
| `UASPStor` | Box SSD/HDD chuẩn UASP (tốc độ cao) | `HKLM\SYSTEM\CurrentControlSet\Services\UASPStor\Start` |

| Giá trị `Start` | Ý nghĩa |
|---|---|
| `3` | Mặc định Windows: nạp driver khi cắm thiết bị → **Unblocked** |
| `4` | Driver bị tắt → **Blocked** |

Chặn ở mức driver sẽ chặn được cả **ổ USB báo là ổ cố định (Fixed)** như box SSD/HDD. Policy *RemovableStorageDevices* trong HKCU không chặn được loại ổ này.
Nếu một driver không có trên bản Windows đang dùng, script bỏ qua và không tạo key mới.

### Trạng thái

```mermaid
stateDiagram-v2
    direction LR
    Unblocked --> Blocked: [B] Block
    Blocked --> Unblocked: [U] Unblock
    Mixed --> Blocked: [B] Block
    Mixed --> Unblocked: [U] Unblock
    note right of Mixed: Một driver bật, một driver tắt
```

Menu chỉ hiện lựa chọn **ngược với trạng thái hiện tại** (đang Blocked thì chỉ có `[U]`). Ở trạng thái `Mixed` thì hiện cả hai.

## 🚀 Cách sử dụng

### Cách 1: File .bat (menu)

Chuột phải `RUN-block_unblock.bat` → **Run as administrator**.

```text
==============================================================
   BLOCK / UNBLOCK USB STORAGE (whole machine)
   USBSTOR + UASPStor  |  Mouse/keyboard not affected
==============================================================

 >> CURRENT STATUS
--------------------------------------------------------------
   USBSTOR          : Blocked (Start=4)
   UASPStor         : Blocked (Start=4)
   USB storage      : Blocked

   [U] Unblock   [Q] Quit
   Choice:
```

### Cách 2: Tham số (tự động hóa)

```powershell
# Xem trạng thái
powershell.exe -ExecutionPolicy Bypass -File .\block-unblock_usb.ps1 -Action Status

# Mở USB tạm thời
powershell.exe -ExecutionPolicy Bypass -File .\block-unblock_usb.ps1 -Action Unblock

# Chặn lại
powershell.exe -ExecutionPolicy Bypass -File .\block-unblock_usb.ps1 -Action Block
```

| Tham số | Giá trị | Ghi chú |
|---|---|---|
| `-Action` | `Block`, `Unblock`, `Status` | Bỏ trống → hiện menu |

> [!TIP]
> Khi chạy bằng tham số, script không dừng chờ Enter và trả về **exit code 1** nếu lỗi, phù hợp chạy từ Task Scheduler / GPO.

## ⚠️ Lưu ý

> [!IMPORTANT]
> Thay đổi chỉ có hiệu lực **sau khi rút ra cắm lại thiết bị USB** (hoặc khởi động lại máy).
> USB đang cắm lúc Block vẫn dùng được cho tới khi rút ra.

> [!WARNING]
> Khi đang **Unblocked**, user thường cũng dùng được box SSD/HDD gắn ngoài. Xong việc nhớ **Block lại**.

- Script **không** sửa policy *RemovableStorageDevices* trong HKCU của user (do `New-LenovoUser.ps1` đặt). Vì vậy kể cả khi Unblock, user `lenovo` vẫn bị chặn USB flash / thẻ nhớ / điện thoại MTP / CD-DVD. Chỉ ổ báo là Fixed mới dùng được.
- Script báo lỗi nếu máy không có cả `USBSTOR` lẫn `UASPStor`.
