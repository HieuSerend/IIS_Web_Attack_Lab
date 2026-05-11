# 04 — Web app cố ý có lỗi upload

Mục tiêu: deploy một ứng dụng ASP.NET WebForms tối giản có 2 lỗi cố ý:

1. **Không kiểm tra extension/Content-Type** của file upload — attacker upload được `.aspx`.
2. **Lưu thẳng vào thư mục có execute handler** cho `.aspx` (mặc định IIS map `.aspx` → `aspnet_isapi.dll` ở mọi nơi trong site).

Kết quả: attacker upload `cmdasp.aspx` → truy cập `/app/uploads/cmdasp.aspx` → thực thi lệnh dưới quyền `IIS APPPOOL\WebPool`.

## 1. Cấu trúc project

```
lab-vuln-app/
├── Default.aspx       
├── web.config        
└── uploads/
    └── .gitkeep       
```

Nội dung file:

- [lab-vuln-app/Default.aspx](../lab-vuln-app/Default.aspx)
- [lab-vuln-app/web.config](../lab-vuln-app/web.config)

## 2. Phân tích lỗi tại Default.aspx

```c#
protected void Upload_Click(object sender, EventArgs e) {
    if (FileUpload1.HasFile) {
        string save = Server.MapPath("~/uploads/") + FileUpload1.FileName;
        FileUpload1.SaveAs(save);  
        Status.Text = "Uploaded: " + FileUpload1.FileName;
    }
}
```

Các sai lầm:

| Lỗi | Hậu quả |
|---|---|
| Không filter `*.aspx`, `*.asp`, `*.aspxh`, `*.config`... | upload script được |
| Không sanitize `FileName` | path traversal (`../../`) |
| Không random hoá tên file | attacker biết URL kết quả |
| Lưu vào folder đã có execute handler | script chạy ngay |

> Trong `web.config` cố tình không thêm `<handlers remove>` cho `uploads/` — giữ y nguyên hành vi default của IIS để attack thành công.

## 3. Deploy lên WEB01

1. Trên host, copy thư mục `lab-vuln-app/` sang WEB01 qua sharedFolder của VM.
2. Đặt vào `C:\inetpub\wwwroot\app\`.
3. Trong IIS Manager → chuột phải `Default Web Site` → **Add Application**:
   - Alias: `app`
   - Application pool: `WebPool`
   - Physical path: `C:\inetpub\wwwroot\app`
4. Cấp quyền ghi cho app pool vào `uploads`:
   ```powershell
   icacls "C:\inetpub\wwwroot\app\uploads" /grant "IIS APPPOOL\WebPool:(OI)(CI)M"
   ```

## 4. Kiểm tra hoạt động
Browse `http://10.10.10.20/app/Default.aspx` bằng trình duyệt — thấy form upload đơn giản, có nút "Upload".

## 5. Test upload (dùng tệp text vô hại trước)

```bash
echo 'hello' > /tmp/hi.txt
curl -X POST http://10.10.10.20/app/Default.aspx \
     -F "__EVENTTARGET=" -F "__EVENTARGUMENT=" \
     -F "FileUpload1=@/tmp/hi.txt" \
     -F "ctl02=Upload" -i
```

Sau đó truy cập `http://10.10.10.20/app/uploads/hi.txt` → thấy nội dung `hello`. Nếu OK, lỗi upload đã hoạt động.

> **Lưu ý**: ASP.NET WebForms thêm các field hidden `__VIEWSTATE`, `__EVENTVALIDATION`. Lab này set `enableViewStateMac="false" enableEventValidation="false"` trong `web.config` để upload qua `curl` đơn giản. Trong môi trường thật, attacker thường replay request từ Burp Suite.

→ Chuyển sang [05 — Setup Kali attacker](05-kali-attacker.md)
