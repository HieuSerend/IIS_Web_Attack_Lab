# 07 — Defense & Detection (blue team)

Sau khi đã thấy chuỗi tấn công thành công ở [docs/06](06-attack-walkthrough.md), bài này hướng dẫn cách phòng thủ và phát hiện ở từng mắt xích.

## 1. Bản đồ MITRE ATT&CK của chuỗi tấn công

| Bước | Technique | ID |
|---|---|---|
| Upload .aspx → RCE | Server Software Component: Web Shell | T1505.003 |
| Webshell thực thi `cmd.exe` | Command and Scripting Interpreter | T1059.003 |
| PrintSpoofer abuse SeImpersonate | Access Token Manipulation | T1134.001 (Token Impersonation) + T1134.002 (Create Process with Token) |
| Dump LSASS | OS Credential Dumping: LSASS Memory | T1003.001 |

## 2. Mitigation theo từng tầng

### 2.1 Tầng web app (chặn vector ban đầu)

| Vấn đề | Khắc phục |
|---|---|
| Upload không validate extension | Whitelist extension (`.png/.jpg/.pdf`), kiểm tra magic bytes, deny `.aspx/.asp/.config/.cer/.exe` |
| Lưu file vào folder execute được | Dùng folder ngoài web root; nếu phải trong web root, thêm `web.config` chặn handler: |

```xml
<!-- C:\inetpub\wwwroot\app\uploads\web.config -->
<configuration>
  <system.webServer>
    <handlers accessPolicy="Read" />
    <staticContent>
      <clientCache cacheControlMode="DisableCache" />
    </staticContent>
  </system.webServer>
</configuration>
```

```xml
<!-- requestFiltering chặn extension nguy hiểm -->
<security>
  <requestFiltering>
    <fileExtensions>
      <add fileExtension=".aspx" allowed="false" />
      <add fileExtension=".asp"  allowed="false" />
      <add fileExtension=".config" allowed="false" />
    </fileExtensions>
  </requestFiltering>
</security>
```

### 2.2 Tầng IIS / Windows (loại bỏ SeImpersonatePrivilege)

| Vấn đề | Khắc phục |
|---|---|
| App pool có `SeImpersonatePrivilege` | Cách triệt để: chạy app pool dưới một **domain user thường** không có privilege đặc biệt. Set `processModel.identityType = SpecificUser`. |
| Print Spooler chạy trên web server | **Tắt service** `Spooler` trên server không phải print server: `Set-Service Spooler -StartupType Disabled; Stop-Service Spooler`. PrintSpoofer sẽ fail (`[-] No printers... pipe spoolss not available`). |
| Webshell ghi vào `C:\Windows\Temp` | AppLocker / WDAC: chặn execute từ `C:\Windows\Temp`, `C:\inetpub\wwwroot\*\uploads`. |
| AV/EDR | Bật Defender đầy đủ + Cloud-delivered protection + ASR rules (xem 2.4). |

Test sau khi hardening:
```powershell
# Trên SYSTEM shell webshell sau khi đã hardening
sc.exe query Spooler
# STATE: STOPPED
# Thử PrintSpoofer:
C:\Windows\Temp\ps.exe -i -c "calc.exe"
# Output: [-] CreateNamedPipe(\\.\pipe\spoolss) failed... -> attack thất bại
```

### 2.3 Tầng LSASS (làm dump khó hoặc vô dụng)

| Biện pháp | Lệnh / cấu hình |
|---|---|
| **LSASS Protected Process Light (PPL)** — chặn user-mode process đọc memory LSASS | `reg add HKLM\SYSTEM\CurrentControlSet\Control\Lsa /v RunAsPPL /t REG_DWORD /d 1 /f` rồi reboot. Sau đó `procdump -ma lsass` báo `0x80070005`. |
| **Credential Guard** (Server 2022) — đẩy LSA secrets vào VBS isolated process | Group Policy: *Computer Config → Admin Templates → System → Device Guard → Turn on Virtualization Based Security → Credential Guard Configuration = Enabled with UEFI lock*. |
| **Disable WDigest** (chặn cleartext) | `reg add HKLM\SYSTEM\CurrentControlSet\Control\SecurityProviders\WDigest /v UseLogonCredential /t REG_DWORD /d 0 /f` (mặc định trên Server 2022). |
| **Restricted Admin / Remote Credential Guard** | Khi RDP, cred không cache vào LSASS đích. |

Sau khi bật PPL + Credential Guard, dù chiếm SYSTEM trên WEB01 attacker cũng:
- Không dump được LSASS qua API tiêu chuẩn (cần driver kernel hoặc COM elevation).
- Nếu dump được, hash NT của domain user **không nằm trong dump** (chỉ còn TGT đã mã hoá VBS).

### 2.4 Tầng EDR — ASR rules của Microsoft Defender

```powershell
# Block credential stealing from LSASS
Add-MpPreference -AttackSurfaceReductionRules_Ids 9e6c4e1f-7d60-472f-ba1a-a39ef669e4b2 `
                 -AttackSurfaceReductionRules_Actions Enabled

# Block executable content from email/webmail
Add-MpPreference -AttackSurfaceReductionRules_Ids be9ba2d9-53ea-4cdc-84e5-9b1eeee46550 `
                 -AttackSurfaceReductionRules_Actions Enabled

# Block process creations from PSExec/WMI
Add-MpPreference -AttackSurfaceReductionRules_Ids d1e49aac-8f56-4280-b9ba-993a6d77406c `
                 -AttackSurfaceReductionRules_Actions Enabled
```

### 2.5 Tầng AD / lateral movement

| Biện pháp | Mô tả |
|---|---|
| Tier model | Domain Admin **không bao giờ** RDP/login vào tier-2 server (như WEB01). Mất WEB01 ≠ mất domain. |
| LAPS | Mỗi máy có local admin password riêng, lưu trong AD. Mất hash local admin của WEB01 không leo sang máy khác. |
| Privileged Access Workstation (PAW) | Máy quản trị riêng, không cùng tier với production. |

## 3. Detection — log và Sysmon

### 3.1 Window Event Log & Sysmon config

**Setup group policy cho Window Event Logs**
![Setup GP](/Assets/SetupGP.png)

**Setup sysmon**

![Setup Sysmon](/Assets/SetupSysmon.png)

### 3.2 Bảng detection các bước tấn công

| Bước | Source | Event ID | Trường key | Pattern phát hiện |
|---|---|---|---|---|
| Webshell tạo process | Sysmon | 1 | `ParentImage`, `Image`, `User` | `ParentImage = w3wp.exe` AND `Image = cmd.exe` AND `User = IIS APPPOOL\*` |
| Webshell tải file qua iwr | Sysmon | 1 + 22 (DNSQuery) | `CommandLine` | `powershell ... iwr|Invoke-WebRequest` từ `w3wp.exe` |
| Tạo file `.exe` ở Temp | Sysmon | 11 (FileCreate) | `TargetFilename` | `C:\Windows\Temp\*.exe` ghi bởi process con của `w3wp.exe` |
| PrintSpoofer mở pipe spoolss | Sysmon | 17/18 (PipeEvent) | `PipeName` | `\\.\pipe\spoolss` mở bởi user `IIS APPPOOL\*` |
| PrintSpoofer impersonate SYSTEM | Windows Security | 4673/4674 | `PrivilegeList` | `SeImpersonatePrivilege` được dùng + new logon as SYSTEM |
| Tạo process SYSTEM từ webshell | Sysmon | 1 | `ParentUser`, `User` | `ParentUser = IIS APPPOOL\*` AND `User = NT AUTHORITY\SYSTEM` |
| Reverse shell ra ngoài | Sysmon | 3 (NetworkConnect) | `Image`, `DestinationIp` | `nc.exe` hoặc `cmd.exe` connect tới IP ngoài subnet web bình thường |
| Dump LSASS | Sysmon | 10 (ProcessAccess) | `TargetImage`, `GrantedAccess` | `TargetImage = lsass.exe` AND `GrantedAccess` chứa `0x1010`, `0x1410`, `0x1438`, `0x143a`, `0x1fffff` |
| Procdump cụ thể | Sysmon | 1 + 11 | `CommandLine`, `TargetFilename` | `procdump*` trong CommandLine; file `*.dmp` được tạo |

Báo cáo chi tiết xem tại Final_Report.pdf

