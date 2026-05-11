# 03 — Cài WEB01 (IIS member server)

Mục tiêu: dựng VM WEB01, join domain `lab.local`, cài IIS + ASP.NET 4.8, tạo app pool có `SeImpersonatePrivilege`, tắt Defender, và **cache credential vào LSASS** để pha dump LSASS lấy được hash domain user.

## 1. Tạo VM trong VirtualBox

1. **New** → tên `WEB01`, RAM `4096 MB`, 2 vCPU, ổ động `40 GB`, type *Windows 2022 (64-bit)*.
2. **Settings → Network** → Adapter 1: Host-Only; Adapter 2: NAT (chỉ trong pha cài đặt).
3. Cài Windows Server 2022 Standard (Desktop Experience), mật khẩu `Administrator` = `LabRoot@2026!`.
4. Cài Guest Additions.

## 2. Cấu hình IP, đổi tên, join domain

```powershell
# Set IP tĩnh, DNS = DC01
New-NetIPAddress -InterfaceAlias 'Ethernet 2' -IPAddress 10.10.10.20 `
                 -PrefixLength 24 -DefaultGateway 10.10.10.1
Set-DnsClientServerAddress -InterfaceAlias 'Ethernet 2' -ServerAddresses 10.10.10.10

# Test DNS phải trả lời tên dc01.lab.local
Resolve-DnsName dc01.lab.local

# Đổi tên + join domain trong 1 lần (sẽ reboot)
$cred = Get-Credential 'lab\Administrator'
Add-Computer -DomainName lab.local -NewName WEB01 -Credential $cred -Restart -Force
```

> Khi `Get-Credential` hỏi mật khẩu, nhập `LabRoot@2026!` (mật khẩu Administrator của domain — chính là mật khẩu local Administrator của DC01 vì sau promote nó trở thành domain admin).

Sau reboot, đăng nhập với `LAB\Administrator`.

## 3. Add `LAB\webadmin` vào Local Administrators của WEB01

```powershell
Add-LocalGroupMember -Group 'Administrators' -Member 'LAB\webadmin'
```

## 4. Cài role IIS + ASP.NET 4.8

```powershell
Install-WindowsFeature `
  Web-Server, Web-Common-Http, Web-Default-Doc, Web-Static-Content, `
  Web-Asp-Net45, Web-Net-Ext45, Web-ISAPI-Ext, Web-ISAPI-Filter, `
  Web-Mgmt-Console, Web-Scripting-Tools `
  -IncludeManagementTools
```

Kiểm tra `http://localhost/` → trang IIS Welcome xuất hiện.

## 5. Tạo Application Pool `WebPool` (giữ ApplicationPoolIdentity)

```powershell
Import-Module WebAdministration

if (Test-Path IIS:\AppPools\WebPool) { Remove-WebAppPool WebPool }
New-WebAppPool -Name 'WebPool' | Out-Null

Set-ItemProperty IIS:\AppPools\WebPool -Name processModel.identityType -Value ApplicationPoolIdentity
Set-ItemProperty IIS:\AppPools\WebPool -Name managedRuntimeVersion     -Value 'v4.0'
Set-ItemProperty IIS:\AppPools\WebPool -Name enable32BitAppOnWin64     -Value $false

Restart-WebAppPool WebPool
```

> Identity `ApplicationPoolIdentity` của một app pool tự động sinh ra "virtual account" `IIS APPPOOL\WebPool` và được Windows tự cấp **`SeImpersonatePrivilege`** + **`SeAssignPrimaryTokenPrivilege`** + **`SeIncreaseQuotaPrivilege`**. Đây chính là điểm yếu mà PrintSpoofer khai thác.

## 6. Tắt Windows Defender real-time protection (LAB ONLY)

```powershell
# Tắt RTP để PrintSpoofer & procdump chạy không bị quarantine
Set-MpPreference -DisableRealtimeMonitoring $true
Set-MpPreference -DisableIntrusionPreventionSystem $true
Set-MpPreference -DisableIOAVProtection $true
Set-MpPreference -DisableScriptScanning $true
Set-MpPreference -SubmitSamplesConsent NeverSend
Set-MpPreference -MAPSReporting Disabled

# Loại trừ thư mục tấn công
Add-MpPreference -ExclusionPath 'C:\Windows\Temp'
Add-MpPreference -ExclusionPath 'C:\inetpub\wwwroot\app\uploads'
```

Bật lại sau khi kết thúc lab:
```powershell
# Bật lại Realtime Protection và các tính năng đã tắt
Set-MpPreference -DisableRealtimeMonitoring $false
Set-MpPreference -DisableIntrusionPreventionSystem $false
Set-MpPreference -DisableIOAVProtection $false
Set-MpPreference -DisableScriptScanning $false
Set-MpPreference -SubmitSamplesConsent SendSafeSamples
Set-MpPreference -MAPSReporting Advanced

# Xoá exclusion path đã thêm
Remove-MpPreference -ExclusionPath 'C:\Windows\Temp'
Remove-MpPreference -ExclusionPath 'C:\inetpub\wwwroot\app\uploads'
```

## 7. Cache credential vào LSASS

Mục đích: để khi attacker dump LSASS từ WEB01, file dump chứa được hash NTLM của các domain user (`helpdesk`, `ladmin`).
### 7.1 Tạo scheduled task chạy như `LAB\helpdesk`

```powershell
$cred    = Get-Credential 'lab\helpdesk'
$action  = New-ScheduledTaskAction  -Execute 'powershell.exe' `
           -Argument '-NoProfile -WindowStyle Hidden -Command "while($true){Start-Sleep 600}"'
$trigger = New-ScheduledTaskTrigger -AtStartup
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable

Register-ScheduledTask -TaskName 'HelpdeskKeepalive' `
    -Action $action -Trigger $trigger -Settings $settings `
    -User $cred.UserName -Password $cred.GetNetworkCredential().Password

Start-ScheduledTask -TaskName 'HelpdeskKeepalive'
```

Sau bước này, kiểm tra LSASS đã có session của `helpdesk`:

```powershell
qwinsta              # liệt kê session
Get-Process powershell -IncludeUserName | Where-Object UserName -like '*helpdesk*'
```

### 7.2 RDP một lần với `LAB\ladmin` (mô phỏng admin login bảo trì)
Dùng Remote Desktop Connection từ Windows host:
- Computer: `10.10.10.20`
- User: `lab\ladmin`
- Password: `LadminP@ss2026`

Sau khi đăng nhập thành công, KHÔNG sign out, chỉ disconnect (`X` cửa sổ). Việc giữ session ở trạng thái Disconnected khiến cred của `ladmin` vẫn ở trong LSASS đến khi reboot — đây là lỗi bảo mật rất hay gặp ở môi trường thật.

> Mẹo lab: nếu khó RDP do firewall, có thể thay bằng `runas /user:lab\ladmin powershell` rồi để cửa sổ chạy trong nền — cũng cache cred vào LSASS.

## 8. Mở port

```powershell
Get-NetFirewallRule -DisplayGroup 'World Wide Web Services (HTTP)' | Enable-NetFirewallRule
```

→ Chuyển sang [04 — Web app dính lỗi upload](04-vulnerable-app.md)
