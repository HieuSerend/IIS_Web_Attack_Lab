# 01 — VirtualBox Host-Only Network

Mục tiêu: tạo mạng riêng `10.10.10.0/24` cô lập, không có route ra Internet, để 3 VM (DC01, WEB01, Kali) giao tiếp với nhau và với host nhưng không leak traffic tấn công ra ngoài.

## 1. Tạo Host-Only adapter

1. Mở **VirtualBox** → menu **File → Tools → Network Manager** (hoặc nhấn `Ctrl+H`).
2. Tab **Host-only Networks** → bấm **Create**.
3. Adapter mới sẽ tên dạng `VirtualBox Host-Only Ethernet Adapter #N`. Chọn nó → tab **Adapter**:
   - IPv4 Address: `10.10.10.1`
   - IPv4 Network Mask: `255.255.255.0`
   - IPv6: bỏ trống
4. Tab **DHCP Server**: **bỏ tick** "Enable Server" (Gán IP tĩnh thủ công cho dễ kiểm soát).
5. Bấm **Apply**.

## 2. Bảng IP và adapter cho từng VM

| VM | Adapter 1 (Lab) | IP tĩnh trong VM | Adapter 2 (chỉ khi setup) |
|---|---|---|---|
| DC01 | Host-Only `vboxnet0` | `10.10.10.10/24`, GW `10.10.10.1`, DNS `127.0.0.1` | NAT (TẮT khi vào pha tấn công) |
| WEB01 | Host-Only `vboxnet0` | `10.10.10.20/24`, GW `10.10.10.1`, DNS `10.10.10.10` | NAT (TẮT khi vào pha tấn công) |
| Kali | Host-Only `vboxnet0` | `10.10.10.50/24`, GW không cần (hoặc `10.10.10.1`) | NAT (giữ để cập nhật `apt`) |

> **Lý do bật NAT tạm thời**: cần để Windows Update + tải ISO/tool. Sau khi setup xong → **TẮT NAT trên DC01 và WEB01** để giả lập môi trường nội bộ và tránh leak dump LSASS / payload ra Internet thật.

## 3. Cấu hình adapter cho mỗi VM trong VirtualBox

Khi tạo VM mới (sẽ làm ở phase tiếp theo), vào **Settings → Network**:

### Adapter 1 — luôn bật, gắn vào Host-Only

- Enable Network Adapter: **ON**
- Attached to: **Host-only Adapter**
- Name: chọn adapter `10.10.10.x` đã tạo ở mục 1
- Promiscuous Mode: **Allow All** (cần cho tcpdump/wireshark debug)
- Cable Connected: **ON**

### Adapter 2 — chỉ bật khi cần Internet để cập nhật

- Enable Network Adapter: **ON** (chỉ trong pha setup)
- Attached to: **NAT**
- Cable Connected: **ON**

→ **Tắt Adapter 2 trước khi bắt đầu pha tấn công** .

## 4. Sơ đồ mạng cuối cùng

```mermaid
flowchart LR
    Host["Host PC<br/>10.10.10.1"]
    subgraph hostOnly [Host-Only 10.10.10.0/24]
      DC01["DC01<br/>10.10.10.10"]
      WEB01["WEB01<br/>10.10.10.20"]
      Kali["Kali<br/>10.10.10.50"]
    end
    Host -.- DC01
    Host -.- WEB01
    Host -.- Kali
    Kali --> WEB01
    WEB01 --> DC01
    Kali --> DC01
```

→ Chuyển sang [02 — Cài DC01](02-setup-dc01.md)
