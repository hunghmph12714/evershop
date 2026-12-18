# Hướng dẫn build EverShop

Tài liệu này dành cho repo [hunghmph12714/evershop](https://github.com/hunghmph12714/evershop): EverShop 2.4.0 đã Việt hóa dữ liệu mẫu, dùng tiền VND, có sẵn vùng giao hàng Việt Nam và thanh toán COD.

| Muốn làm gì | Xem |
|---|---|
| Chạy trên máy để phát triển | [1. Môi trường dev](#1-môi-trường-dev) |
| Build bản production không dùng Docker | [2. Build production](#2-build-production-không-dùng-docker) |
| Đưa lên server / mở ra internet | [3. Docker và triển khai](#3-docker-và-triển-khai) |
| Hiểu và cập nhật dữ liệu mẫu | [4. Dữ liệu mẫu](#4-dữ-liệu-mẫu-database) |

## Yêu cầu

- **Node.js ≥ 20** và npm ≥ 10
- **Docker** (để chạy PostgreSQL và các script nạp dữ liệu). Không có Docker thì cần PostgreSQL ≥ 13 cài sẵn.
- RAM ≥ 4 GB: bước build webpack khá nặng.

## 1. Môi trường dev

### 1.1. Lấy code và cài thư viện

```bash
git clone https://github.com/hunghmph12714/evershop.git
cd evershop
npm install
```

### 1.2. Compile

Code nằm ở `packages/*/src` (TypeScript), runtime chạy từ `dist/`. Phải compile **cả hai** package, query builder trước:

```bash
npm run compile:db
npm run compile
```

> `npm install` chạy trước khi có `dist/`, nên lệnh `evershop` không được liên kết và `npm run setup` / `npm run seed` báo `evershop: not found`. Gọi trực tiếp `node packages/evershop/dist/bin/evershop.js <lệnh>` như các bước dưới, hoặc chạy lại `npm install` một lần sau khi compile.

### 1.3. PostgreSQL

```bash
docker run -d --name evershop-db --restart unless-stopped \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=evershop \
  -p 127.0.0.1:5432:5432 -v evershop-pgdata:/var/lib/postgresql/data postgres:16
```

Cổng 5432 đã bận thì đổi thành `-p 127.0.0.1:5433:5432` và nhập 5433 ở bước sau.

### 1.4. Cài đặt (tạo `.env`, bảng và tài khoản admin)

```bash
node packages/evershop/dist/bin/evershop.js install
```

Trả lời: host `localhost`, port `5432` (hoặc 5433), database `evershop`, user `postgres`, mật khẩu `postgres`, rồi email và mật khẩu admin (≥ 8 ký tự, có chữ và số). Lệnh này tạo file `.env` ở thư mục gốc — file đó **không** được commit.

### 1.5. Nạp dữ liệu mẫu tiếng Việt

```bash
./database/restore-dev.sh
```

Script thay toàn bộ nội dung database trong `.env` bằng `database/evershop.dump` và giải nén ảnh vào `media/`. Dump **không chứa tài khoản admin**, nên tạo lại admin (tài khoản ở bước 1.4 bị thay thế):

```bash
node packages/evershop/dist/bin/evershop.js user:create -n "Admin" -e admin@example.com -p 'MatKhau123'
```

Muốn dữ liệu demo tiếng Anh gốc thay vì bản Việt hóa: bỏ qua bước này và chạy `node packages/evershop/dist/bin/evershop.js seed --all`.

### 1.6. Chạy

```bash
npm run dev
```

- Cửa hàng: http://localhost:3000 — Admin: http://localhost:3000/admin
- Cổng 3000 bận: thêm `PORT=3001` vào `.env`.
- Lần mở trang đầu tiên chậm (webpack build lần đầu).

**Khi dev server đang chạy**, sửa code trong `src/` rồi compile bằng `npm run compile:dev`, **không** dùng `npm run compile` (lệnh đó xóa `dist/` và làm watcher của dev server rebuild liên tục). Chỉ dùng `npm run compile` khi đã xóa file nguồn, rồi khởi động lại dev server.

### Lệnh khác

```bash
npm test          # Jest
npm run lint      # ESLint
```

## 2. Build production (không dùng Docker)

Sau bước 1.1–1.5 (hoặc trên server có Node + PostgreSQL và file `.env`):

```bash
npm run compile:db
npm run compile
npm run build     # webpack bundle cho storefront và admin → .evershop/build
npm run start     # NODE_ENV=production, tự chạy migration khi khởi động
```

Giữ tiến trình chạy nền bằng pm2 hoặc systemd. Trước khi chạy thật, đặt các biến bí mật trong `.env` (xem bảng biến môi trường ở [deploy/README.md](deploy/README.md)) — tối thiểu `JWT_*_SECRET`, `ORDER_TRACKING_TOKEN_SECRET`, `CART_RECOVERY_TOKEN_SECRET`, `EVERSHOP_HOME_URL`, và `system.session.cookieSecret` trong `config/production.json` (mặc định là chuỗi công khai `keyboard cat`).

## 3. Docker và triển khai

Thư mục [`deploy/`](deploy/) có bộ triển khai đầy đủ, đã chạy thử:

- `docker-compose.prod.yml` — build image từ [Dockerfile](Dockerfile) của repo + PostgreSQL 16
- `docker-compose.tunnel.yml` — Cloudflare Tunnel (miễn phí, không cần mở port)
- `nginx/evershop.conf` — reverse proxy + HTTPS cho VPS
- `scripts/` — tạo `.env.production`, nạp dữ liệu, sao lưu

Tóm tắt (chi tiết trong [deploy/README.md](deploy/README.md)):

```bash
cd deploy
./scripts/gen-env.sh https://shop.cuaban.vn
docker compose -f docker-compose.prod.yml --env-file .env.production build
./scripts/restore-db.sh        # không có transfer/ thì nạp dữ liệu mẫu từ ../database/
docker compose -f docker-compose.prod.yml --env-file .env.production exec app \
  node packages/evershop/dist/bin/evershop.js user:create -n "Admin" -e admin@example.com -p 'MatKhau123'
```

Lưu ý: [docker-compose.yml](docker-compose.yml) ở thư mục gốc dùng image `evershop/evershop:latest` từ npm — **không** chứa code của repo này.

Không chạy được trên Vercel/Netlify (cần server Node chạy liên tục, tiến trình nền và ổ đĩa lưu ảnh).

## 4. Dữ liệu mẫu (`database/`)

| File | Nội dung |
|---|---|
| `evershop.dump` | Dump PostgreSQL (định dạng custom của `pg_dump`) |
| `media.tar.gz` | Ảnh sản phẩm, giải nén ra `media/` |
| `restore-dev.sh` | Nạp vào database trong `.env` (môi trường dev) |
| `export-demo.sh` | Tạo lại hai file trên từ database local |

**Có trong dump:** 15 sản phẩm, danh mục, bộ sưu tập, thuộc tính (tiếng Việt), giá VND, blog, trang "Về chúng tôi", widget trang chủ và menu, ngôn ngữ cửa hàng + admin là tiếng Việt, vùng giao hàng Việt Nam (phí cố định 30.000 ₫), COD đã bật.

**Đã loại bỏ** (repo công khai): tài khoản admin, khách hàng, đơn hàng, giỏ hàng, phiên đăng nhập, key thanh toán. Email/số điện thoại/địa chỉ cửa hàng là giá trị giả — sửa trong **Cài đặt → Cửa hàng** sau khi nạp.

### Cập nhật dữ liệu mẫu

Sau khi sửa dữ liệu trên máy dev (container Postgres tên `evershop-db`):

```bash
./database/export-demo.sh            # hoặc: ./database/export-demo.sh <tên-container>
git add database && git commit -m "Update demo data" && git push
```

Script làm việc trên một bản sao tạm, database đang dùng không bị đổi. **Đừng** commit dump tạo bằng `pg_dump` trực tiếp — nó chứa tài khoản, đơn hàng và thông tin cá nhân.

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân / cách sửa |
|---|---|
| `sh: swc: not found` | Chưa `npm install`. |
| `evershop: not found` | Xem ghi chú ở 1.2; dùng `node packages/evershop/dist/bin/evershop.js …`. |
| `Cannot find module …/postgres-query-builder/dist` | Chưa chạy `npm run compile:db`. |
| `Bind for 127.0.0.1:5432 failed: port is already allocated` | Postgres khác đang chiếm cổng — dùng cổng khác (vd. 5433). |
| Dev server rebuild liên tục, cùng một hash | Đã chạy `npm run compile` khi dev server đang chạy. Khởi động lại dev server. |
| Checkout báo "Hiện chưa thể giao hàng" | Chưa có vùng giao hàng: **Cài đặt → Cài đặt giao hàng** (dữ liệu mẫu đã có sẵn). |
| Checkout báo "Không có phương thức thanh toán" | Bật COD/Stripe/PayPal trong **Cài đặt → Cài đặt thanh toán**. |
