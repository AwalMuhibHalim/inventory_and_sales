# POS App (Flutter)

Aplikasi Point of Sale (POS) sederhana dengan dua modul utama:

- **Inventory** — kelola produk, HPP/modal, harga jual, dan stok menipis.
- **Penjualan** — checkout toko atau pencatatan manual Gojek, Shopee, dan Grab; stok otomatis berkurang.
- **Diskon & promo** — admin dapat mengatur nominal/persentase per item atau per transaksi, periode berlaku, dan status aktif; promo bisa dipilih saat checkout maupun saat membuat pesanan terjadwal.
- **Pemesanan terjadwal** — simpan pesanan dengan jadwal, pengiriman, rekening pembayaran, dan snapshot promo; saat selesai, diskon tetap tercatat pada transaksi.
- **Dashboard** — ringkasan penjualan hari ini, total produk, total stok, dan peringatan stok menipis.
- **Tampilan & peringatan stok** — ukuran teks aplikasi fleksibel dan ambang stok menipis dapat diatur per perangkat.
- **Riwayat Transaksi** — daftar transaksi beserta saluran, omzet, komisi, pendapatan bersih, dan estimasi laba/margin. Edit tanggal dan penghapusan transaksi hanya tersedia maksimal 1 minggu dari tanggal transaksi; penghapusan mengembalikan stok item.
- **Laporan Penjualan** — ringkasan dan grafik dengan filter periode/tanggal serta pencarian transaksi/produk. Grafik dapat ditampilkan sebagai batang, area, garis, atau bulat dengan animasi transisi dan label berkontras tinggi. Ekspor PDF mengikuti filter dan menyertakan omzet, komisi, pendapatan bersih, HPP, laba, dan margin.
- **Cetak struk** — struk pelanggan hanya memuat produk, harga jual, dan total; rincian internal kasir dipilih terpisah dan memuat omzet, komisi, HPP, laba, serta margin.
- **Backup & Restore** — bagikan backup lengkap melalui menu berbagi perangkat dan pulihkan di perangkat lain.

Data disimpan secara lokal menggunakan **SQLite** (`sqflite`), sehingga aplikasi tetap berfungsi tanpa koneksi internet/backend.

### Tampilan aplikasi

Antarmuka menggunakan **Flutter Material 3** dengan tema terpusat, tipografi
Geist, dan komponen **shadcn_ui** untuk kartu serta aksi di layar-layar utama.
State management **Provider** tetap dipakai agar pembaruan visual tidak
mengubah alur atau perilaku fitur.

### Penjualan e-commerce dan laporan margin

- Admin dapat mengatur komisi default tiap platform. Tarif juga dapat disesuaikan saat transaksi; tarif yang dipakai, biaya platform, saluran, dan HPP produk disimpan sebagai snapshot transaksi.
- Harga platform dihitung dengan rumus gross-up `harga jual ÷ (1 − komisi/100)` dan dibulatkan ke Rupiah. Hasil bersih dapat berbeda sedikit karena pembulatan.
- Margin estimasi dihitung dari `(pendapatan bersih − HPP) ÷ pendapatan bersih`. Transaksi lama/produk tanpa snapshot HPP ditandai belum tersedia, bukan dianggap berlaba penuh.
- Sinkronisasi Google Sheets membawa HPP, saluran, komisi, biaya platform, dan rincian margin. Jika memakai Apps Script, salin template terbaru dari pengaturan aplikasi dan deploy versi baru; header tambahan akan ditambahkan ke akhir sheet yang sudah ada.

### Pemindahan data antarperangkat

Admin membuka kartu **Backup & restore data** di dashboard, lalu memilih **Buat
& bagikan backup**. Pilih aplikasi transfer/penyimpanan tepercaya untuk mengirim
file `.posbackup`; di perangkat tujuan, pilih **Pulihkan backup perangkat lain**
pada halaman setup akun atau buka menu yang sama dari dashboard. Backup meliputi
produk dan foto, stok, riwayat transaksi, diskon dan promo, akun pengguna, serta seluruh
pengaturan lokal. Restore mengganti seluruh data perangkat tujuan secara atomik
dan akan meminta login ulang menggunakan akun dari backup. Hanya file backup
dengan versi skema yang sama yang diterima. File tidak dienkripsi dan memuat
data sensitif termasuk token Google Sheets, jadi jangan dibagikan secara publik.

### Tampilan dan batas stok menipis

Menu **Atur tampilan** di header beranda menyediakan pemilihan warna latar dan
pengatur ukuran teks dari 85% sampai 120% (pengaturan aksesibilitas sistem tetap
dihormati). Di dashboard, tombol batas di bagian **Stok menipis** menentukan
stok maksimum yang ditandai sebagai menipis; batas tersebut tersimpan lokal dan
digunakan juga pada warna stok di halaman Inventory. Nilai awalnya 5 unit.
Pengelolaan akun admin/kasir tersedia sebagai kartu di dashboard supaya menu
navigasi bawah tetap ringkas.

## Struktur Proyek

```
lib/
├── main.dart                     # Entry point + setup Provider
├── models/
│   ├── product.dart               # Model produk
│   ├── discount_promo.dart        # Master diskon dan promo
│   └── transaction.dart           # Model transaksi & item transaksi
├── services/
│   ├── db_helper.dart             # Helper SQLite (CRUD produk & transaksi)
│   ├── backup_restore_service.dart # Validasi, ekspor, dan pemulihan backup
│   ├── receipt_service.dart        # Cetak dan berbagi struk PDF
│   └── sales_report_pdf_service.dart # Ekspor laporan penjualan ke PDF
├── providers/
│   ├── inventory_provider.dart    # State management modul inventory
│   └── cart_provider.dart         # State management keranjang & checkout
├── screens/
│   ├── home_screen.dart           # Bottom navigation utama
│   ├── dashboard_screen.dart
│   ├── backup_restore_screen.dart # Berbagi/pemulihan data antarperangkat
│   ├── inventory_screen.dart
│   ├── product_form_screen.dart   # Form tambah/edit produk
│   ├── sales_screen.dart          # Pilih produk untuk dijual
│   ├── cart_screen.dart           # Keranjang & checkout
│   ├── discount_promos_screen.dart # Master diskon dan promo
│   ├── history_screen.dart
│   ├── sales_report_screen.dart    # Filter, grafik, dan rincian laporan penjualan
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
- `fl_chart` — grafik tren penjualan
- `pdf` + `printing` — membuat dan mengekspor struk/laporan PDF
- `share_plus` + `file_picker` — membagikan backup dan memilih file untuk restore

## Pengembangan Selanjutnya (Saran)

- Laporan lanjutan, misalnya ringkasan per kasir atau metode pembayaran
- Barcode scanner untuk pencarian produk lebih cepat
