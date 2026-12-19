# POS App (Flutter)

Aplikasi Point of Sale (POS) sederhana dengan dua modul utama:

- **Inventory** — kelola daftar produk (tambah, edit, hapus, cari, pantau stok menipis), termasuk mengisi nama dan harga dari foto price list.
- **Penjualan** — pilih produk, masukkan ke keranjang, checkout, stok otomatis berkurang.
- **Dashboard** — ringkasan penjualan hari ini, total produk, total stok, dan peringatan stok menipis.
- **Riwayat Transaksi** — daftar transaksi yang sudah terjadi beserta detail item.
- **Tampilan & stok** — ukuran teks aplikasi dapat diatur; batas peringatan stok menipis dapat diubah dari dashboard.

Data disimpan secara lokal menggunakan **SQLite** (`sqflite`), sehingga aplikasi tetap berfungsi tanpa koneksi internet/backend.

### Tampilan aplikasi

Antarmuka menggunakan **Flutter Material 3** dengan sistem tema terpusat
(warna, tipografi Geist, kartu, input, tombol, dan navigasi) serta komponen
**shadcn_ui** pada beranda, dashboard, inventory, penjualan, riwayat, dan
laporan. State management **Provider** dipertahankan agar perubahan visual
tidak mengubah alur maupun perilaku fitur yang sudah ada.

### Backup dan pemindahan perangkat

Admin dapat membuat file backup lengkap (`.posbackup`) dari dashboard dan
membagikannya melalui menu berbagi perangkat, misalnya ke perangkat lain atau
penyimpanan cloud. Pada perangkat baru, backup juga dapat dipulihkan langsung
dari halaman setup akun; pada perangkat yang sudah digunakan, buka
**Backup & Restore** dari dashboard. Backup mencakup produk dan foto, stok,
transaksi beserta item, akun pengguna, serta pengaturan. Restore mengganti
seluruh data lokal dan memerlukan backup dari versi skema aplikasi yang sama;
akun dari backup dipakai untuk masuk kembali. File backup tidak dienkripsi dan
memuat data sensitif, jadi bagikan hanya melalui saluran tepercaya.

## Struktur Proyek

```
lib/
├── main.dart                     # Entry point + setup Provider
├── models/
│   ├── product.dart               # Model produk
│   └── transaction.dart           # Model transaksi & item transaksi
├── services/
│   ├── db_helper.dart             # Helper SQLite (CRUD produk & transaksi)
│   └── backup_restore_service.dart # Ekspor dan pemulihan data lokal
├── providers/
│   ├── inventory_provider.dart    # State management modul inventory
│   └── cart_provider.dart         # State management keranjang & checkout
├── screens/
│   ├── home_screen.dart           # Bottom navigation utama
│   ├── dashboard_screen.dart
│   ├── backup_restore_screen.dart # Berbagi dan memulihkan backup antarperangkat
│   ├── inventory_screen.dart
│   ├── product_form_screen.dart   # Form tambah/edit produk
│   ├── sales_screen.dart          # Pilih produk untuk dijual
│   ├── cart_screen.dart           # Keranjang & checkout
│   ├── history_screen.dart
│   └── transaction_detail_screen.dart
└── utils/
    └── formatters.dart            # Format mata uang & tanggal (locale id_ID)
```

## Cara Menjalankan

1. Pastikan Flutter SDK sudah terpasang: https://docs.flutter.dev/get-started/install
2. Masuk ke folder proyek:
   ```bash
   cd pos_app
   ```
3. Ambil dependency:
   ```bash
   flutter pub get
   ```
4. Jalankan di emulator/device:
   ```bash
   flutter run
   ```

## Dependency Utama

- `provider` — state management
- `shadcn_ui` — komponen UI
- `sqflite` + `path` — database lokal
- `intl` — format Rupiah & tanggal
- `uuid` — generate ID unik untuk produk & transaksi

## Pengembangan Selanjutnya (Saran)

- Tambah autentikasi kasir/admin
- Tambah cetak struk (bluetooth printer / PDF)
- Sinkronisasi ke backend/cloud (misal Firebase atau REST API)
- Laporan penjualan per periode (grafik)
- Barcode scanner untuk pencarian produk lebih cepat
