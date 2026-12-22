# POS App (Flutter)

Aplikasi Point of Sale (POS) dengan modul-modul utama:

- **Inventory** — tambah, edit, hapus, dan cari produk; SKU produk baru dibuat otomatis; scan barcode untuk mencari produk; cetak label barcode Code 128 untuk produk fisik; kategori dikelola melalui master kategori; foto produk dapat disimpan; nama dan harga dapat dibaca dari foto price list.
- **Penjualan** — cari produk dengan kamera pemindai barcode atau kata kunci, keranjang, pembayaran tunai, serta penjualan melalui Gojek, Shopee, atau Grab dengan perhitungan komisi.
- **Master diskon & promo** — admin dapat mengatur promo nominal atau persentase untuk item maupun seluruh transaksi, lengkap dengan periode berlaku dan status aktif; promo dapat dipilih dari keranjang dan tersimpan pada riwayat/struk.
- **Pemesanan terjadwal** — simpan pesanan dengan jadwal, data pengiriman, dan rekening pembayaran. Saat ditandai selesai, pesanan menjadi transaksi penjualan dan stok berkurang.
- **Dashboard** — ringkasan penjualan hari ini, jumlah produk dan stok, serta peringatan stok menipis.
- **Riwayat transaksi** — telusuri transaksi dan rincian item; ubah tanggal atau hapus transaksi dalam 1 minggu dari tanggal transaksi (stok dikembalikan saat transaksi dihapus); cetak struk atau bagikan rincian transaksi sebagai PDF.
- **Laporan penjualan** — filter periode, grafik batang/area/garis/bulat dengan animasi, produk terlaris, target penjualan, omzet, komisi, pendapatan bersih, dan estimasi laba/margin; laporan dapat diekspor ke PDF.
- **Akun pengguna** — login admin dan kasir; admin dapat mengelola akun kasir.

Data disimpan secara lokal menggunakan **SQLite** (`sqflite`), sehingga aplikasi tetap berfungsi tanpa koneksi internet/backend.

### Fitur tambahan

- **Impor dari foto price list** — pilih foto dari kamera atau galeri. OCR membaca beberapa nama produk dan harga untuk ditinjau sebelum diisikan ke form produk. Hasil OCR perlu diperiksa; HPP, stok, dan kategori tetap diisi atau dipilih pada form. Fitur OCR tersedia di Android dan iOS.
- **Komisi marketplace** — atur tarif default untuk Gojek, Shopee, dan Grab. Tarif transaksi dapat disesuaikan saat checkout dan disimpan bersama transaksi.
- **Pengingat pesanan** — aplikasi memberi pengingat sekitar enam jam sebelum jatuh tempo saat aplikasi berjalan.
- **Printer termal Bluetooth** — hubungkan printer yang sudah dipasangkan ke perangkat, atur lebar kertas, dan cetak struk tes. Tersedia format struk pelanggan dan rincian internal kasir.
- **Label barcode** — cetak label nama produk, barcode Code 128 dari SKU, dan harga melalui printer termal Bluetooth ESC/POS yang sudah terhubung. Label dapat dipotong dan ditempel pada produk fisik.
- **Pengaturan struk** — ubah header dan ucapan terima kasih pada struk.
- **Google Sheets opsional** — konektor menggunakan URL Web App Google Apps Script, mendukung uji koneksi, impor produk, sinkronisasi data, dan status sinkronisasi. Sinkronisasi otomatis transaksi terjadwal pukul 13.00 dan 17.00 tersedia di Android. Konektor ini memerlukan koneksi internet; penyimpanan SQLite lokal tetap digunakan.
- **Tampilan aplikasi** — pilih warna latar dan atur ukuran teks.
- **Backup & restore** — ekspor atau pulihkan data lokal melalui file `.posbackup`; di Android tersedia backup otomatis harian. Lihat bagian [Backup dan pemindahan perangkat](#backup-dan-pemindahan-perangkat) untuk cakupan data dan catatan keamanan.

### Tampilan aplikasi

Antarmuka menggunakan **Flutter Material 3** dengan sistem tema terpusat
(warna, tipografi Rajdhani dan Orbitron, kartu, input, tombol, dan navigasi) serta komponen
**shadcn_ui** pada beranda, dashboard, inventory, penjualan, riwayat, dan
laporan. State management **Provider** dipertahankan agar perubahan visual
tidak mengubah alur maupun perilaku fitur yang sudah ada.

### Backup dan pemindahan perangkat

Admin dapat membuat file backup lengkap (`.posbackup`) dari dashboard dan
membagikannya melalui menu berbagi perangkat, misalnya ke perangkat lain atau
penyimpanan cloud. Pada perangkat baru, backup juga dapat dipulihkan langsung
dari halaman setup akun; pada perangkat yang sudah digunakan, buka
**Backup & Restore** dari dashboard. Backup mencakup produk dan foto, stok,
transaksi beserta item dan diskon, master promo, akun pengguna, serta pengaturan. Restore mengganti
seluruh data lokal dan memerlukan backup dari versi skema aplikasi yang sama;
akun dari backup dipakai untuk masuk kembali. File backup tidak dienkripsi dan
memuat data sensitif, jadi bagikan hanya melalui saluran tepercaya.

Di Android 10 atau lebih baru, aplikasi menjadwalkan backup harian pukul 00.00
ke `Downloads/POS App/pos_app_auto_backup.posbackup` dan menggantikan file yang
sama setelah backup baru berhasil dibuat. File berada di penyimpanan bersama,
sehingga tetap ada setelah aplikasi dihapus dan dapat dipulihkan dari menu
**Backup & Restore** atau dipindahkan secara manual. Backup otomatis dijadwalkan
setelah aplikasi dibuka setidaknya sekali. Android dapat menunda eksekusi karena
batasan baterai; waktu tepat tidak dijamin. File di Downloads tidak dienkripsi,
dapat dilihat atau disalin melalui pengelola file, dan memuat data sensitif.

## Struktur Proyek

```
lib/
├── main.dart                     # Entry point + setup Provider
├── models/
│   ├── product.dart               # Model produk
│   ├── discount_promo.dart        # Master diskon dan promo
│   └── transaction.dart           # Model transaksi & item transaksi
├── services/
│   ├── db_helper.dart              # Helper SQLite
│   ├── backup_restore_service.dart # Ekspor dan pemulihan data lokal
│   ├── google_sheets_service.dart  # Integrasi Google Sheets
│   ├── price_list_ocr_service.dart # OCR foto price list
│   ├── receipt_service.dart        # Cetak dan format struk
│   └── sales_report_pdf_service.dart # Ekspor laporan penjualan
├── providers/
│   ├── inventory_provider.dart # State management inventory
│   ├── cart_provider.dart      # Keranjang & checkout
│   ├── auth_provider.dart      # Sesi dan autentikasi pengguna
│   └── sync_provider.dart      # Sinkronisasi Google Sheets
├── screens/
│   ├── barcode_scanner_screen.dart # Pemindaian barcode produk dengan kamera
│   ├── home_screen.dart
│   ├── dashboard_screen.dart
│   ├── sales_report_screen.dart
│   ├── scheduled_orders_screen.dart
│   ├── inventory_screen.dart
│   ├── discount_promos_screen.dart # Master diskon dan promo
│   ├── product_form_screen.dart
│   ├── sales_screen.dart
│   ├── cart_screen.dart
│   ├── history_screen.dart
│   ├── transaction_detail_screen.dart
│   ├── user_management_screen.dart
│   ├── google_sheets_settings_screen.dart
│   ├── thermal_printer_settings_screen.dart
│   └── backup_restore_screen.dart
└── utils/
    └── formatters.dart            # Format mata uang & tanggal (locale id_ID)
```

## Cara Menjalankan

1. Pastikan Flutter SDK sudah terpasang: https://docs.flutter.dev/get-started/install
2. Masuk ke root proyek, yaitu folder yang berisi `pubspec.yaml`:
   ```bash
   cd inventory_and_sales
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
- `google_mlkit_text_recognition` + `image_picker` — membaca price list dari foto di Android/iOS
- `mobile_scanner` — pemindaian barcode produk menggunakan kamera
- `printing` + `print_bluetooth_thermal` + `esc_pos_utils_plus` — ekspor PDF, cetak struk, dan label barcode
- `workmanager` — sinkronisasi Google Sheets dan backup otomatis terjadwal di Android

## Pengembangan Selanjutnya (Saran)

- Pencatatan pemasok dan pembelian stok
- Dukungan beberapa cabang/lokasi inventory
- Integrasi backend/API selain konektor Google Sheets
