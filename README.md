# Lab Privilege Escalation: Webshell → SeImpersonate → SYSTEM → LSASS Dump → Lateral Movement

Lab cyber security mô phỏng chuỗi tấn công kinh điển trên môi trường Windows Server / Active Directory:

```
[Attacker - Kali]  →  Upload .aspx webshell  →  RCE as IIS APPPOOL\WebPool
                                                       │
                                                       ▼
                                       SeImpersonatePrivilege (Enabled)
                                                       │
                                          PrintSpoofer abuse spoolss pipe
                                                       │
                                                       ▼
                                            NT AUTHORITY\SYSTEM shell
                                                       │
                                              procdump → lsass.dmp
```

---

## CẢNH BÁO PHÁP LÝ

> **Bộ tài liệu này chỉ phục vụ mục đích học tập và nghiên cứu cá nhân trong môi trường lab cô lập.**
>
> - Tuyệt đối **KHÔNG** áp dụng các kỹ thuật trong tài liệu này vào bất kỳ hệ thống nào không được uỷ quyền kiểm thử.
> - Tuyệt đối **KHÔNG** kết nối các VM trong lab này vào mạng nội bộ doanh nghiệp hoặc Internet công cộng khi đang ở pha tấn công.

---

## Kiến trúc lab

| Máy | Vai trò | OS | IP | Thông tin |
|---|---|---|---|---|
| `DC01` | Domain Controller | Windows Server 2022 | `10.10.10.10` | AD DS + DNS cho `lab.local` |
| `WEB01` | Web server (mục tiêu) | Windows Server 2022 | `10.10.10.20` | IIS + ASP.NET 4.8, member của `lab.local` |
| `Kali` | Attacker | Kali Linux 2026.x | `10.10.10.50` | máy mô phỏng tấn công |

Mạng: VirtualBox **Host-Only** `10.10.10.0/24`, không có NAT khi vào pha tấn công.

---

## Cây tài liệu (đọc theo thứ tự)

| # | Tài liệu | Nội dung |
|---|---|---|
| 0 | [docs/00-prerequisites.md](docs/00-prerequisites.md) | Phần cứng, ISO, danh sách tool, checksum |
| 1 | [docs/01-virtualbox-network.md](docs/01-virtualbox-network.md) | Tạo Host-Only network, cấu hình adapter |
| 2 | [docs/02-setup-dc01.md](docs/02-setup-dc01.md) | Cài DC01, promote AD, tạo user domain |
| 3 | [docs/03-setup-web01.md](docs/03-setup-web01.md) | Cài WEB01, IIS, join domain, cache LSASS cred |
| 4 | [docs/04-vulnerable-app.md](docs/04-vulnerable-app.md) | Deploy ứng dụng web có lỗi upload |
| 5 | [docs/05-kali-attacker.md](docs/05-kali-attacker.md) | Setup Kali + tải tool tấn công |
| 6 | [docs/06-attack-walkthrough.md](docs/06-attack-walkthrough.md) | **Chuỗi tấn công đầy đủ — 12 bước** |
| 7 | [docs/07-defense-detection.md](docs/07-defense-detection.md) | Mitigation + detection (Sysmon, Event log) |

**Báo cáo chi tiết tại:** [HN_LeTrungHieu_FinalProject.pdf](/HN_LeTrungHieu_FinalProject.pdf)