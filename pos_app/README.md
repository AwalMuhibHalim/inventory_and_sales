# POS App (Flutter)

Aplikasi Point of Sale (POS) sederhana dengan dua modul utama:

- **Inventory** — kelola daftar produk (tambah, edit, hapus, cari, pantau stok menipis).
- **Penjualan** — pilih produk, masukkan ke keranjang, checkout, stok otomatis berkurang.
- **Dashboard** — ringkasan penjualan hari ini, total produk, total stok, dan peringatan stok menipis.
- **Riwayat Transaksi** — daftar transaksi yang sudah terjadi beserta detail item.
- **Laporan Penjualan** — ringkasan, grafik, dan rincian transaksi dengan filter periode/tanggal serta pencarian berdasarkan ID transaksi atau nama produk. Laporan yang sedang ditampilkan dapat diekspor sebagai PDF untuk disimpan atau dibagikan.

Data disimpan secara lokal menggunakan **SQLite** (`sqflite`), sehingga aplikasi tetap berfungsi tanpa koneksi internet/backend.

## Struktur Proyek

```
lib/
├── main.dart                     # Entry point + setup Provider
├── models/
│   ├── product.dart               # Model produk
│   └── transaction.dart           # Model transaksi & item transaksi
├── services/
│   ├── db_helper.dart             # Helper SQLite (CRUD produk & transaksi)
│   ├── receipt_service.dart        # Cetak dan berbagi struk PDF
│   └── sales_report_pdf_service.dart # Ekspor laporan penjualan ke PDF
├── providers/
│   ├── inventory_provider.dart    # State management modul inventory
│   └── cart_provider.dart         # State management keranjang & checkout
├── screens/
│   ├── home_screen.dart           # Bottom navigation utama
│   ├── dashboard_screen.dart
│   ├── inventory_screen.dart
│   ├── product_form_screen.dart   # Form tambah/edit produk
│   ├── sales_screen.dart          # Pilih produk untuk dijual
│   ├── cart_screen.dart           # Keranjang & checkout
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
- `sqflite` + `path` — database lokal
- `intl` — format Rupiah & tanggal
- `uuid` — generate ID unik untuk produk & transaksi
- `fl_chart` — grafik tren penjualan
- `pdf` + `printing` — membuat dan mengekspor struk/laporan PDF

## Pengembangan Selanjutnya (Saran)

- Laporan lanjutan, misalnya ringkasan per kasir atau metode pembayaran
- Backup dan pemulihan database lokal
- Barcode scanner untuk pencarian produk lebih cepat
