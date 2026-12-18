# Hướng dẫn build EverShop

Tài liệu này áp dụng cho repo [hunghmph12714/evershop](https://github.com/hunghmph12714/evershop). Repo là EverShop 2.4.0 đã Việt hóa dữ liệu mẫu, dùng tiền VND, có sẵn vùng giao hàng Việt Nam và thanh toán khi nhận hàng (COD).

Từ một máy trống đến cửa hàng chạy được có 6 bước: cài thư viện, compile, bật PostgreSQL, cài đặt, nạp dữ liệu mẫu, chạy.

| Muốn làm gì | Xem |
|---|---|
| Hiểu các bước build tạo ra gì | [Tổng quan quá trình build](#tổng-quan-quá-trình-build) |
| Chạy trên máy để phát triển | [1. Môi trường dev](#1-môi-trường-dev) |
| Build bản production không dùng Docker | [2. Build production](#2-build-production-không-dùng-docker) |
| Đưa lên VPS bằng Docker | [3. Triển khai bằng Docker](#3-triển-khai-bằng-docker) |
| Mở ra internet miễn phí từ máy của bạn | [4. Cloudflare Tunnel](#4-cloudflare-tunnel-miễn-phí) |
| Hiểu và cập nhật dữ liệu mẫu | [5. Dữ liệu mẫu](#5-dữ-liệu-mẫu-database) |
| Gặp lỗi | [Lỗi thường gặp](#lỗi-thường-gặp) |

## Yêu cầu

| Thành phần | Tối thiểu | Ghi chú |
|---|---|---|
| Node.js | 20 | Kèm npm ≥ 10 |
| Docker | Bản hiện hành | Dùng để chạy PostgreSQL và các script nạp dữ liệu |
| PostgreSQL | 13 (khuyến nghị 16) | Không có Docker thì cài trực tiếp. EverShop chỉ hỗ trợ PostgreSQL |
| RAM | 4 GB | Bước build webpack tốn nhiều bộ nhớ |
| Hệ điều hành | Linux hoặc macOS | Các script viết bằng bash. Trên Windows, chạy trong WSL2 |

## Tổng quan quá trình build

Repo là một npm workspace gồm hai package. Mã nguồn TypeScript nằm trong `src/`, nhưng Node chạy bản JavaScript trong `dist/`. Vì vậy phải compile trước khi chạy bất cứ lệnh nào.

```
packages/postgres-query-builder/src ──(npm run compile:db, tsc)──▶ packages/postgres-query-builder/dist
packages/evershop/src ───────────────(npm run compile, swc)──────▶ packages/evershop/dist
                                                                          │
                     ┌────────────────────────────────────────────────────┴───────────┐
                     ▼                                                                ▼
              npm run dev                                                      npm run build
     webpack build trong bộ nhớ, HMR,                              bundle storefront + admin
     client tự render (không SSR)                                  ──▶ .evershop/build/
                                                                              │
                                                                              ▼
                                                                       npm run start
                                                               NODE_ENV=production, SSR thật,
                                                               tự chạy migration khi khởi động
```

| Lệnh | Làm gì | Kết quả |
|---|---|---|
| `npm run compile:db` | Compile query builder bằng `tsc` | `packages/postgres-query-builder/dist/` |
| `npm run compile` | Xóa `dist/` rồi compile lõi bằng SWC | `packages/evershop/dist/` |
| `npm run compile:dev` | Như `compile` nhưng không xóa `dist/` | Ghi đè tại chỗ, dùng khi dev server đang chạy |
| `npm run dev` | Chạy server dev với webpack-dev-middleware | Không tạo file build |
| `npm run build` | Build webpack cho production | `.evershop/build/` |
| `npm run start` | Chạy server production | Đọc bundle trong `.evershop/build/` |

Query builder phải compile **trước**, vì lõi import nó từ `dist/`.

## 1. Môi trường dev

### 1.1. Lấy code và cài thư viện

```bash
git clone https://github.com/hunghmph12714/evershop.git
cd evershop
npm install
```

### 1.2. Compile

```bash
npm run compile:db
npm run compile
```

`npm install` chạy khi chưa có `dist/`, nên npm không tạo được lệnh `evershop`. Hậu quả là `npm run setup` và `npm run seed` báo `evershop: not found`. Có hai cách xử lý:

- Gọi trực tiếp `node packages/evershop/dist/bin/evershop.js <lệnh>`, như các bước dưới đây.
- Hoặc chạy lại `npm install` một lần sau khi compile.

### 1.3. PostgreSQL

```bash
docker run -d --name evershop-db --restart unless-stopped \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=evershop \
  -p 127.0.0.1:5432:5432 -v evershop-pgdata:/var/lib/postgresql/data postgres:16
```

Nếu cổng 5432 đã bận, đổi thành `-p 127.0.0.1:5433:5432` và nhập 5433 ở bước sau.

### 1.4. Cài đặt

```bash
node packages/evershop/dist/bin/evershop.js install
```

Lệnh hỏi lần lượt các thông tin sau:

| Câu hỏi | Trả lời |
|---|---|
| Host | `localhost` |
| Port | `5432` (hoặc 5433) |
| Database | `evershop` |
| User / mật khẩu | `postgres` / `postgres` |
| Email, mật khẩu admin | Mật khẩu ≥ 8 ký tự, có cả chữ và số |

Lệnh tạo file `.env` ở thư mục gốc, tạo bảng và tài khoản admin. File `.env` **không** được commit.

### 1.5. Nạp dữ liệu mẫu tiếng Việt

```bash
./database/restore-dev.sh
```

Script thay toàn bộ nội dung database ghi trong `.env` bằng `database/evershop.dump`, rồi giải nén ảnh vào `media/`.

Dump **không chứa tài khoản admin**, nên tài khoản tạo ở bước 1.4 bị xóa. Tạo lại admin:

```bash
node packages/evershop/dist/bin/evershop.js user:create -n "Admin" -e admin@example.com -p 'MatKhau123'
```

Nếu muốn dữ liệu demo tiếng Anh gốc thay vì bản Việt hóa, bỏ qua bước này và chạy:

```bash
node packages/evershop/dist/bin/evershop.js seed --all
```

### 1.6. Chạy

```bash
npm run dev
```

- Cửa hàng: http://localhost:3000. Trang quản trị: http://localhost:3000/admin.
- Nếu cổng 3000 bận, thêm `PORT=3001` vào `.env`.
- Lần mở trang đầu tiên chậm vì webpack phải build lần đầu.

### 1.7. Sửa code khi dev server đang chạy

Sửa file trong `src/`, rồi compile bằng:

```bash
npm run compile:dev
```

**Không** dùng `npm run compile` lúc này. Lệnh đó xóa `dist/`, làm watcher của dev server rebuild liên tục với cùng một hash. Chỉ dùng `npm run compile` khi đã xóa một file nguồn, và khởi động lại dev server sau đó.

Cài đặt cửa hàng (ngôn ngữ, tiền tệ, tên cửa hàng) được cache trong bộ nhớ. Nếu sửa thẳng trong database, khởi động lại server để thấy thay đổi.

### 1.8. Kiểm tra code

```bash
npm test          # Jest
npm run lint      # ESLint
```

## 2. Build production (không dùng Docker)

Dùng khi server có sẵn Node.js và PostgreSQL. Trên server, làm bước 1.1 đến 1.5, rồi:

```bash
npm run compile:db
npm run compile
npm run build
npm run start
```

`npm run start` chạy ở chế độ production và tự chạy migration khi khởi động. Giữ tiến trình chạy nền bằng pm2 hoặc systemd, và đặt Nginx phía trước để có HTTPS (mẫu cấu hình ở `deploy/nginx/evershop.conf`).

### Biến môi trường bắt buộc

Trước khi chạy thật, thêm các biến sau vào `.env`. Tạo chuỗi ngẫu nhiên bằng `openssl rand -hex 32`.

| Biến | Dùng cho |
|---|---|
| `EVERSHOP_HOME_URL` | URL công khai của cửa hàng, ví dụ `https://shop.cuaban.vn`. Dùng trong email và link tuyệt đối |
| `JWT_ADMIN_SECRET`, `JWT_ADMIN_REFRESH_SECRET` | Ký token đăng nhập admin |
| `JWT_CUSTOMER_SECRET`, `JWT_CUSTOMER_REFRESH_SECRET` | Ký token đăng nhập khách hàng |
| `ORDER_TRACKING_TOKEN_SECRET` | Ký link tra cứu đơn hàng |
| `CART_RECOVERY_TOKEN_SECRET` | Ký link khôi phục giỏ hàng |
| `TRUST_PROXY_HOPS` | Đặt `1` khi chạy sau Nginx, để app nhận đúng IP khách |
| `PORT` | Cổng app, mặc định 3000 |

Ngoài ra phải đặt khóa ký session trong `config/production.json`. Nếu bỏ qua, khóa sẽ là chuỗi công khai mặc định `keyboard cat`:

```json
{
  "system": {
    "session": {
      "cookieSecret": "<chuỗi ngẫu nhiên>"
    }
  }
}
```

## 3. Triển khai bằng Docker

Thư mục [`deploy/`](deploy/) có bộ triển khai đầy đủ, đã chạy thử:

| File | Nội dung |
|---|---|
| `docker-compose.prod.yml` | Build image từ [Dockerfile](Dockerfile) của repo, kèm PostgreSQL 16 |
| `docker-compose.tunnel.yml` | Cloudflare Tunnel, xem mục 4 |
| `nginx/evershop.conf` | Reverse proxy và HTTPS cho VPS |
| `config/` | Đọc khóa session từ biến `COOKIE_SECRET` |
| `scripts/gen-env.sh` | Tạo `.env.production` với các secret ngẫu nhiên |
| `scripts/restore-db.sh` | Nạp database và ảnh vào stack |
| `scripts/backup.sh` | Sao lưu database và ảnh, giữ 14 ngày |
| `scripts/export-local.sh` | Xuất dữ liệu thật từ máy dev ra `transfer/` |

Các bước trên server (chi tiết trong [deploy/README.md](deploy/README.md)):

```bash
cd deploy
./scripts/gen-env.sh https://shop.cuaban.vn
docker compose -f docker-compose.prod.yml --env-file .env.production build
./scripts/restore-db.sh
docker compose -f docker-compose.prod.yml --env-file .env.production exec app \
  node packages/evershop/dist/bin/evershop.js user:create -n "Admin" -e admin@example.com -p 'MatKhau123'
```

`restore-db.sh` lấy dữ liệu từ `deploy/transfer/` nếu có. Nếu không, nó nạp dữ liệu mẫu trong `database/`.

Database và ảnh nằm ngoài image (volume `postgres-data` và thư mục `deploy/data/media/`), nên build lại image không làm mất dữ liệu. Cập nhật phiên bản:

```bash
git pull
cd deploy
./scripts/backup.sh
docker compose -f docker-compose.prod.yml --env-file .env.production up -d --build
```

Hai điều cần biết:

- `docker-compose.yml` ở thư mục gốc dùng image `evershop/evershop:latest` từ npm. Image đó **không** chứa code của repo này, nên phải dùng `deploy/docker-compose.prod.yml`.
- EverShop không chạy được trên Vercel hay Netlify. Nó cần một server Node chạy liên tục, tiến trình nền cho event và cron, và ổ đĩa lưu ảnh.

## 4. Cloudflare Tunnel (miễn phí)

Cách này đưa cửa hàng chạy trên máy của bạn ra internet, có HTTPS, không cần VPS hay mở port. Máy phải bật thì web mới chạy.

Chạy trong thư mục `deploy/`:

```bash
C="docker compose -f docker-compose.prod.yml -f docker-compose.tunnel.yml --env-file .env.production"
```

**Link tạm `*.trycloudflare.com`**, không cần tài khoản:

```bash
./scripts/gen-env.sh https://tam-thoi.trycloudflare.com
./scripts/restore-db.sh
$C --profile quick up -d tunnel-quick
$C logs tunnel-quick | grep trycloudflare.com
```

Lệnh cuối in ra link công khai. Sửa `EVERSHOP_HOME_URL` trong `.env.production` thành link đó, rồi chạy `$C up -d app`. DNS cần 1–2 phút để nhận link mới.

Link tạm đổi mỗi khi container `tunnel-quick` khởi động lại, nên chỉ dùng để demo.

**Tên miền riêng** cần tài khoản Cloudflare và một tên miền. Tạo tunnel trong Cloudflare dashboard, đặt `TUNNEL_TOKEN` vào `.env.production`, rồi chạy `$C --profile named up -d`. Các bước đầy đủ ở [deploy/README.md](deploy/README.md), mục "B. Tên miền riêng".

Nếu cổng 3000 trên máy đã bận, thêm `APP_PORT=3002` vào `.env.production`.

## 5. Dữ liệu mẫu (`database/`)

| File | Nội dung |
|---|---|
| `evershop.dump` | Dump PostgreSQL, định dạng custom của `pg_dump` |
| `media.tar.gz` | Ảnh sản phẩm, giải nén ra `media/` |
| `restore-dev.sh` | Nạp vào database ghi trong `.env` |
| `export-demo.sh` | Tạo lại hai file trên từ database local |

**Có trong dump:**

- 15 sản phẩm, danh mục, bộ sưu tập và thuộc tính bằng tiếng Việt, giá VND.
- Blog, trang "Về chúng tôi", widget trang chủ và menu.
- Ngôn ngữ cửa hàng và trang quản trị là tiếng Việt.
- Vùng giao hàng Việt Nam với phí cố định 30.000 ₫, COD đã bật.

**Đã loại bỏ**, vì repo công khai: tài khoản admin, khách hàng, đơn hàng, giỏ hàng, phiên đăng nhập và key thanh toán. Email, số điện thoại và địa chỉ cửa hàng là giá trị giả. Sửa lại trong **Cài đặt → Cửa hàng** sau khi nạp.

### Cập nhật dữ liệu mẫu

Sau khi sửa dữ liệu trên máy dev (container Postgres tên `evershop-db`):

```bash
./database/export-demo.sh
git add database && git commit -m "Update demo data" && git push
```

Nếu container có tên khác, truyền tên vào: `./database/export-demo.sh <tên-container>`.

Script làm việc trên một bản sao tạm, nên database đang dùng không bị đổi. **Đừng** commit dump tạo bằng `pg_dump` trực tiếp, vì nó chứa tài khoản, đơn hàng và thông tin cá nhân.

## Lỗi thường gặp

| Triệu chứng | Nguyên nhân và cách sửa |
|---|---|
| `sh: swc: not found` | Chưa chạy `npm install`. |
| `evershop: not found` | Lệnh chưa được liên kết, xem mục 1.2. Dùng `node packages/evershop/dist/bin/evershop.js …`. |
| `Cannot find module …/postgres-query-builder/dist` | Chưa chạy `npm run compile:db`. |
| `Bind for 127.0.0.1:5432 failed: port is already allocated` | Một Postgres khác đang dùng cổng. Đổi sang cổng khác, ví dụ 5433. |
| Dev server rebuild liên tục với cùng một hash | Đã chạy `npm run compile` khi dev server đang chạy. Khởi động lại dev server. |
| Sửa cài đặt trong database nhưng web không đổi | Cài đặt được cache trong bộ nhớ. Khởi động lại server. |
| Checkout báo "Hiện chưa thể giao hàng" | Chưa có vùng giao hàng. Thêm trong **Cài đặt → Cài đặt giao hàng** (dữ liệu mẫu đã có sẵn). |
| Checkout báo "Không có phương thức thanh toán" | Bật COD, Stripe hoặc PayPal trong **Cài đặt → Cài đặt thanh toán**. |
| Build webpack bị dừng giữa chừng, báo hết bộ nhớ | Máy dưới 4 GB RAM. Thêm swap hoặc build trên máy mạnh hơn. |
