# Triển khai EverShop lên server

Bộ file trong thư mục này chạy EverShop **build từ chính source code của repo này** (kèm mọi chỉnh sửa và extension), cùng PostgreSQL 16, bằng Docker Compose. Nginx đứng trước để xử lý tên miền và HTTPS.

```
deploy/
├── docker-compose.prod.yml          app + database
├── config/                          cấu hình node-config cho production
├── nginx/evershop.conf              reverse proxy
├── scripts/
│   ├── export-local.sh              (máy dev) xuất database + ảnh
│   ├── gen-env.sh                   (server) tạo .env.production với secret ngẫu nhiên
│   ├── restore-db.sh                (server) nạp database + ảnh
│   └── backup.sh                    (server) sao lưu hằng đêm
├── transfer/                        (tự tạo) dữ liệu chuyển từ máy dev lên
└── data/media/                      (tự tạo) ảnh sản phẩm trên server
```

## Yêu cầu

- VPS Linux (Ubuntu 22.04/24.04), tối thiểu **2 vCPU / 4 GB RAM** — bước build webpack trong Docker cần nhiều RAM.
- Tên miền đã trỏ bản ghi A về IP server.
- Trên server: Docker + Docker Compose plugin, Nginx, certbot.

```bash
curl -fsSL https://get.docker.com | sh
sudo apt install -y nginx certbot python3-certbot-nginx
```

## Bước 1 — Máy dev: xuất dữ liệu

Từ thư mục gốc repo:

```bash
./deploy/scripts/export-local.sh
```

Tạo ra `deploy/transfer/evershop.dump` (database: sản phẩm, cài đặt, vùng giao hàng, COD…) và `deploy/transfer/media.tar.gz` (ảnh).

## Bước 2 — Đưa source code lên server

Ví dụ đặt ở `/opt/evershop`. Dùng git nếu có repo riêng, hoặc rsync:

```bash
rsync -az --exclude node_modules --exclude .evershop --exclude 'packages/*/dist' \
  --exclude .env --exclude backup --exclude media --exclude ".env.production" \
  ./ user@server:/opt/evershop/
```

`deploy/transfer/` được copy theo cùng lệnh này.

## Bước 3 — Server: tạo file môi trường

```bash
cd /opt/evershop/deploy
./scripts/gen-env.sh https://shop.cuaban.vn
```

File `.env.production` chứa mật khẩu database và các secret ký phiên đăng nhập/token. Không commit, không chia sẻ.

## Bước 4 — Build và nạp dữ liệu

```bash
cd /opt/evershop/deploy
docker compose -f docker-compose.prod.yml --env-file .env.production build   # 5–15 phút lần đầu
./scripts/restore-db.sh
```

`restore-db.sh` bật database, nạp `evershop.dump`, giải nén ảnh vào `data/media/`, rồi chạy app. Khi khởi động, app tự chạy migration nếu bản code mới hơn database.

Kiểm tra: `curl -I http://127.0.0.1:3000` phải trả về `200`.

## Bước 5 — Tên miền và HTTPS

```bash
sudo cp /opt/evershop/deploy/nginx/evershop.conf /etc/nginx/sites-available/
sudo sed -i 's/shop.example.vn/shop.cuaban.vn/' /etc/nginx/sites-available/evershop.conf
sudo ln -s /etc/nginx/sites-available/evershop.conf /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo certbot --nginx -d shop.cuaban.vn
sudo ufw allow 'Nginx Full' && sudo ufw allow OpenSSH && sudo ufw enable
```

## Bước 6 — Việc cần làm sau khi lên

1. **Đổi mật khẩu admin.** Database mang theo tài khoản admin của máy dev:
   ```bash
   docker compose -f docker-compose.prod.yml --env-file .env.production exec app node packages/evershop/dist/bin/evershop.js user:changePassword -e admin@evershop.test -p 'MatKhauMoi123'
   ```
2. **Cài đặt → Cửa hàng:** đổi múi giờ sang `Asia/Ho_Chi_Minh`, kiểm tra email/địa chỉ cửa hàng.
3. **Cài đặt → Thanh toán:** nhập key **live** nếu dùng Stripe/PayPal.
4. **Sao lưu hằng đêm** (`crontab -e`):
   ```
   30 2 * * * /opt/evershop/deploy/scripts/backup.sh >> /var/log/evershop-backup.log 2>&1
   ```
   Nên copy thêm thư mục `deploy/backups/` ra ngoài server (S3, Google Drive…).

## Phương án miễn phí: chạy trên máy của bạn + Cloudflare Tunnel

Không cần VPS, không cần mở port hay IP tĩnh. Máy phải bật 24/7. Thay cho Bước 2 và Bước 5 ở trên (không cần Nginx/certbot — Cloudflare lo HTTPS). File `docker-compose.tunnel.yml` thêm một container `cloudflared`.

Viết tắt dùng bên dưới (chạy trong thư mục `deploy/`):

```bash
C="docker compose -f docker-compose.prod.yml -f docker-compose.tunnel.yml --env-file .env.production"
```

Nếu cổng 3000 trên máy đã bận, thêm `APP_PORT=3002` vào `.env.production` (cổng này chỉ dùng để truy cập từ chính máy đó; tunnel nói chuyện với app qua mạng nội bộ Docker).

### A. Link tạm `*.trycloudflare.com` (không cần tài khoản)

```bash
./scripts/gen-env.sh https://tam-thoi.trycloudflare.com   # URL tạm, sửa ở bước dưới
./scripts/restore-db.sh
$C --profile quick up -d tunnel-quick
$C logs tunnel-quick | grep trycloudflare.com               # lấy link công khai
```

Sửa `EVERSHOP_HOME_URL` trong `.env.production` thành link vừa lấy, rồi `$C up -d app`. Link mới cần 1–2 phút để DNS nhận.

Link **đổi mỗi khi container `tunnel-quick` khởi động lại** (reboot máy, `down`/`up`), Cloudflare không cam kết uptime cho loại này. Chỉ dùng để demo.

### B. Tên miền riêng (miễn phí, cần tài khoản Cloudflare + tên miền)

1. Thêm tên miền vào Cloudflare (gói Free) và đổi nameserver ở nhà đăng ký sang Cloudflare.
2. Cloudflare dashboard → **Zero Trust → Networks → Tunnels → Create a tunnel** → loại **Cloudflared**, đặt tên (vd. `evershop`).
3. Ở bước cài connector, chọn **Docker** và copy chuỗi token sau `--token` (bắt đầu bằng `eyJ…`). Thêm vào `.env.production`:
   ```
   TUNNEL_TOKEN=eyJ...
   ```
4. Tab **Public Hostname**: hostname `shop.cuaban.vn`, Service `HTTP` → `app:3000`.
5. Đặt `EVERSHOP_HOME_URL=https://shop.cuaban.vn` trong `.env.production`, rồi:
   ```bash
   $C --profile quick rm -sf tunnel-quick
   $C --profile named up -d
   ```

Tunnel có tên tự kết nối lại sau khi máy khởi động lại (`restart: unless-stopped`), URL không đổi.

## Cập nhật phiên bản sau này

```bash
cd /opt/evershop && git pull            # hoặc rsync lại source
cd deploy
./scripts/backup.sh
docker compose -f docker-compose.prod.yml --env-file .env.production up -d --build
```

Database và ảnh nằm ngoài image (volume `postgres-data` và `data/media/`), nên build lại không làm mất dữ liệu.

## Lệnh hay dùng

```bash
docker compose -f docker-compose.prod.yml --env-file .env.production logs -f app   # xem log
docker compose -f docker-compose.prod.yml --env-file .env.production restart app    # khởi động lại
docker compose -f docker-compose.prod.yml --env-file .env.production ps             # trạng thái
```

## Lưu ý

- Cookie phiên đăng nhập hiện được đặt `secure = false` ngay cả khi production (`packages/evershop/src/bin/lib/addDefaultMiddlewareFuncs.ts`). Chạy sau HTTPS vẫn ổn, chỉ là cookie không có cờ "chỉ HTTPS".
- `docker-compose.yml` ở thư mục gốc dùng image `evershop/evershop:latest` (bản gốc trên npm) — **không** chứa code của repo này. Dùng `deploy/docker-compose.prod.yml`.
