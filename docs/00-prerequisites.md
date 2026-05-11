# 00 — Prerequisites

## 1. Phần cứng (Host)

| Tài nguyên | Tối thiểu | Khuyến nghị |
|---|---|---|
| RAM | 16 GB | 32 GB |
| CPU | 4 core, hỗ trợ VT-x/AMD-V (bật trong BIOS) | 8 core |
| Ổ cứng trống | 80 GB | 150 GB SSD |
| Hệ điều hành | Windows 10/11, macOS, Linux | bất kỳ host nào chạy được VirtualBox 7 |

> Mỗi VM Windows Server cần ~25 GB ổ cứng + 4 GB RAM khi chạy. Kali cần ~20 GB + 4 GB RAM.

## 2. Phần mềm trên host

- **VirtualBox 7.0+** — https://www.virtualbox.org/wiki/Downloads
- **VirtualBox Extension Pack** (cùng phiên bản) — cho USB 2.0/3.0 và RDP integration
- (Tuỳ chọn) **7-Zip** để giải nén tool; **PowerShell 7** trên host để chạy script tự động.

## 3. Image (ISO/OVA)

| Image | Nguồn | Dung lượng |
|---|---|---|
| Windows Server 2022 Evaluation (180 ngày) | https://www.microsoft.com/en-us/evalcenter/evaluate-windows-server-2022 | ~5 GB ISO |
| Kali Linux 2026.x (Installer hoặc Live) | https://www.kali.org/get-kali/ | ~4 GB ISO hoặc OVA |

## 4. Tool tấn công cần tải vào Kali

| Tool | Phiên bản tham chiếu | URL nguồn |
|---|---|---|
| `PrintSpoofer64.exe` | v1.0 (itm4n) | https://github.com/itm4n/PrintSpoofer/releases |
| `procdump64.exe` | Sysinternals (chứa trong `Procdump.zip`) | https://download.sysinternals.com/files/Procdump.zip |
| `nc64.exe` (netcat for Windows) | int0x33 build | https://github.com/int0x33/nc.exe/ |

## 5. Mật khẩu sẽ dùng trong lab

| Tài khoản | Mật khẩu | Chú thích |
|---|---|---|
| Local `Administrator` (DC01) | `LabRoot@2026!` | Đặt khi cài Windows |
| Local `Administrator` (WEB01) | `LabRoot@2026!` | Đặt khi cài Windows |
| Domain `helpdesk` | `Hdsk#2026!` | Cache LSASS |
| Domain `webadmin` | `WebAdm!n2026` | Local admin WEB01 |
| Domain `ladmin` | `RootOps#2026` | Domain Admin |
| Kali user `kali` | `kali` (mặc định) | |


→ Chuyển sang [01 — VirtualBox network](01-virtualbox-network.md)
