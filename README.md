# POS System Kasir (Open-Source MIT)

Sistem Point of Sale (POS) open-source untuk **Warteg, Rumah Makan, Rumah Makan Padang, Cafe, Kedai Kopi, Angkringan, UMKM, dan Restoran**.

## Struktur Monorepo

1. `backend/` — REST API (TypeScript, Express, PostgreSQL 17, Midtrans QRIS Dinamis, RBAC JWT)
2. `web-admin/` — Dashboard Web Admin (React, Vite, Tailwind CSS, TypeScript)
3. `mobile-kasir/` — Aplikasi Kasir Android APK (Flutter/Dart) dengan modul Bluetooth Thermal ESC/POS bawaan (58mm & 80mm, tanpa spooler tambahan)

---

## Prasyarat

- **Node.js** (v18+ / v20+)
- **PostgreSQL 17** berjalan di `localhost:5432` dengan database `pos_db` dan user `postgres`
- **Flutter SDK** (`3.47.9`) & **Android SDK** (`37.0.0`) untuk build APK `mobile-kasir/`

---

## 1. Setup Database & Backend (`backend/`)

### Konfigurasi `.env`
Salin `backend/.env.example` ke `backend/.env` (sudah disiapkan untuk dev lokal) dan sesuaikan `PASSWORD_KAMU` serta kredensial Midtrans Anda:

```env
PORT=4000
DATABASE_URL=postgresql://postgres:PASSWORD_KAMU@localhost:5432/pos_db
JWT_SECRET=dev_super_secret_jwt_key_change_in_production
MIDTRANS_SERVER_KEY=SB-Mid-server-XXXXXXXXXXXXXXXXXXXX
MIDTRANS_CLIENT_KEY=SB-Mid-client-XXXXXXXXXXXXXXXXXXXX
MIDTRANS_IS_PRODUCTION=false
```

### Instalasi, Migrasi & Seed Database (Windows `cmd.exe`)

```cmd
cd backend
npm install
npm run migrate
npm run seed
npm run dev
```

### Verifikasi Tabel PostgreSQL di Windows `cmd.exe`

Jalankan perintah berikut untuk memastikan seluruh 8 tabel (`roles`, `users`, `shifts`, `products`, `transactions`, `transaction_details`, `expenses`, `printers`) telah terbentuk:

```cmd
"C:\Program Files\PostgreSQL\17\bin\psql.exe" -U postgres -d pos_db -c "\dt"
```

### Akun Seed Awal
Semua akun seed menggunakan password: `password123`
- **Admin**: `admin@poskasir.id`
- **Kasir**: `kasir@poskasir.id`
- **Petugas**: `petugas@poskasir.id`

---

## 2. Setup Web Admin (`web-admin/`)

```cmd
cd web-admin
npm install
npm run dev
```

Dashboard berjalan di `http://localhost:5173` (terhubung ke API `http://localhost:4000/api`).

---

## 3. Setup Mobile Kasir (`mobile-kasir/`)

```cmd
cd mobile-kasir
flutter pub get
flutter run
```

Untuk build APK release:
```cmd
flutter build apk --release
```

> **Catatan URL API Android Emulator**: Default API URL di `mobile-kasir/lib/config/api_config.dart` adalah `http://10.0.2.2:4000/api` (emulator Android). Untuk perangkat fisik, ubah ke IP LAN komputer Anda (misal `http://192.168.1.10:4000/api`).

---

## Lisensi

Proyek ini dirilis di bawah lisensi [MIT](LICENSE).
