# Handoff Dokumentasi Perubahan Struktur & Konfigurasi Proyek

Dokumen ini merangkum seluruh perubahan struktur kode, konfigurasi Android/Gradle, dan pipeline CI/CD yang telah dilakukan pada repositori `inventory_and_sales` agar dapat langsung dilanjutkan oleh agent atau developer berikutnya.

## UI Material 3 dan shadcn_ui

Tema visual aplikasi kini dipusatkan di `lib/theme/pos_theme.dart` dan dicerminkan
di `pos_app/lib/theme/pos_theme.dart`. Aplikasi memakai Material 3, palet
pine/cream, tipografi Geist, dan komponen shadcn_ui di layar utama. Provider
dipertahankan sesuai keputusan scope agar perubahan hanya menyentuh presentasi,
bukan alur state atau perilaku fitur. Jika menambah layar baru, gunakan tema
terpusat dan komponen Material 3/shadcn_ui yang ada agar tampilannya konsisten.

---

## 1. Gambaran Struktur Direktori & Catatan Duplikasi

* **Root proyek (`d:\project\inventory_and_sales`)**: Berisi `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `android/`, `lib/`, `Dockerfile`, `STEP.MD`, `.github/workflows/build-apk.yml`, serta subdirektori `pos_app/`.
* **Duplikasi kode sumber (`lib/` vs `pos_app/lib/`)**:
  * Build Android dan GitHub Actions memakai `pubspec.yaml` dan `lib/` di **root proyek**.
  * Subdirektori `pos_app/` berisi salinan (`pos_app/lib/`, `pos_app/pubspec.yaml`, `pos_app/README.md`).
  * Perubahan fitur utama, termasuk konektor Google Sheets dan laporan PDF, ditulis pada **`lib/` dan `pos_app/lib/`** agar tetap sinkron.
  * `analysis_options.yaml` mengecualikan `pos_app/**` agar `flutter analyze` di root tidak melaporkan temuan ganda.

---

## 2. Perubahan Struktur Aplikasi (Konektor Google Sheet)

Aplikasi tetap menjadikan **SQLite (`sqflite`)** sebagai penyimpanan utama agar transaksi kasir tetap bekerja saat offline, lalu menyinkronkan data ke **Google Sheet** melalui Web App **Google Apps Script** (HTTPS JSON).

### File Baru (ditambahkan di `lib/` dan `pos_app/lib/`)

1. **`models/google_sheets_settings.dart`**
   * Class `GoogleSheetsSettings` menyimpan konfigurasi konektor:
     * `enabled`, `webhookUrl`, `secretToken`, `productsSheetName` (default `Products`), `transactionsSheetName` (default `Transactions`), `itemsSheetName` (default `TransactionItems`), `autoSync`, `lastSyncAt`, `lastSyncStatus`.
     * Getter `isConfigured` (`enabled && webhookUrl.trim().isNotEmpty`) dan `copyWith`.

2. **`services/google_sheets_service.dart`**
   * Singleton `GoogleSheetsService` menggunakan `dart:io` (`HttpClient`) tanpa menambah dependency baru pada `pubspec.yaml`.
   * Menangani redirect HTTP `301`/`302`/`303`/`307`/`308` milik Google Apps Script Web App (`POST` → redirect `GET`).
   * Aksi yang didukung: `testConnection` (`ping`), `syncProduct` (`upsert_product`), `deleteProduct` (`delete_product`), `syncTransaction` (`upsert_transaction` + pembaruan stok produk), `syncAll` (`sync_all`), dan `fetchProducts` (`get_products`).
   * Menyertakan konstanta `appsScriptTemplate` (`Code.gs` siap tempel untuk Google Apps Script).

3. **`providers/sync_provider.dart`**
   * `SyncProvider` (`ChangeNotifier`) mengelola pemuatan/penyimpanan pengaturan, `testConnection`, `syncAll`, `pullProductsFromSheet`, dan background auto-sync (`syncProductInBackground`, `deleteProductInBackground`, `syncTransactionInBackground`).
   * Kegagalan jaringan saat auto-sync tidak memblokir transaksi lokal; status dicatat di SQLite (`Auto-sync tertunda: ...`).

4. **`screens/google_sheets_settings_screen.dart`**
   * Halaman `GoogleSheetsSettingsScreen` (khusus Admin) berisi:
     * Kartu status mode penyimpanan (`SQLite Lokal Saja` vs `SQLite + Google Sheet`) beserta waktu & status sinkronisasi terakhir.
     * Form konfigurasi (`enabled`, `autoSync`, URL Web App, token rahasia, nama sheet).
     * Tombol **Uji Koneksi**, **Simpan**, **Kirim Semua Data ke Google Sheet**, dan **Tarik Produk dari Google Sheet**.
     * Panduan setup + tombol **Salin Apps Script** dan dialog **Lihat Kode**.

### File yang Dimodifikasi (di `lib/` dan `pos_app/lib/`)

1. **`services/db_helper.dart`**
   * Menggunakan tabel `app_settings` untuk menyimpan konfigurasi Google Sheets dan tarif komisi platform. Versi database sekarang `7`; lihat catatan migrasi di bagian fitur penjualan.
   * Menambahkan method: `getGoogleSheetsSettings`, `saveGoogleSheetsSettings`, `updateGoogleSheetsSyncStatus`, `getProductsByIds`, `upsertProductsFromSheet`.

2. **`providers/inventory_provider.dart` & `providers/cart_provider.dart`**
   * Menambahkan `attachSync(SyncProvider sync)` dan memicu background sync via `unawaited(...)` setelah `addProduct`, `updateProduct`, `deleteProduct`, dan `checkout`.

3. **`main.dart`**
   * Mendaftarkan `SyncProvider` pada `MultiProvider` dan menghubungkannya ke `InventoryProvider` serta `CartProvider` memakai `ChangeNotifierProxyProvider<SyncProvider, ...>`.

4. **`screens/home_screen.dart` & `screens/dashboard_screen.dart`**
   * Menambahkan tombol ikon cloud di header `HomeScreen` (khusus `user.isAdmin`) dan kartu status penyimpanan di `DashboardScreen` untuk membuka `GoogleSheetsSettingsScreen`.

### Laporan Penjualan, Filter, dan Ekspor PDF

Perubahan laporan terbaru sudah diterapkan pada kedua pohon sumber (`lib/` dan `pos_app/lib/`):

* `screens/sales_report_screen.dart` menyediakan rentang **7 hari**, **30 hari**, **bulan ini**, **tahun ini**, dan **rentang tanggal khusus**.
* Filter teks mencari ID transaksi atau nama produk. Filter periode dan teks yang sama diterapkan pada metrik, grafik, daftar transaksi, serta ekspor.
* Metrik laporan memisahkan omzet bruto, komisi platform, pendapatan bersih, total HPP, estimasi laba, dan margin. Margin = laba estimasi ÷ pendapatan bersih × 100%.
* Riwayat dan detail transaksi menunjukkan saluran penjualan, komisi, pendapatan bersih, serta laba/margin jika snapshot HPP tersedia.
* Daftar transaksi laporan dapat dibuka untuk melihat ringkasan omzet/net/laba serta item, kuantitas, harga satuan, dan subtotal.
* Tombol **Ekspor laporan PDF** memakai filter aktif dan menyertakan omzet, komisi, pendapatan bersih, HPP, laba/margin, jumlah transaksi, unit terjual, target/pencapaiannya, serta rincian transaksi. `Printing.sharePdf` membuka lembar berbagi Android.
* `services/sales_report_pdf_service.dart` membangun PDF. Dependency `pdf` dan `printing` sudah ada di kedua `pubspec.yaml`.
* `main.dart` menginisialisasi data tanggal `id_ID` sebelum `runApp`; format tanggal yang dipakai laporan bergantung pada inisialisasi ini.
* `home_screen.dart` me-refresh laporan dan riwayat setelah checkout berhasil; riwayat juga memiliki pencarian serta tombol refresh.

**Status verifikasi terbaru:** pemeriksaan Dart tidak menemukan error pada kedua pohon sumber dan empat unit test perhitungan margin/format struk lulus. APK, migrasi pada perangkat Android, cetak Bluetooth/PDF, serta integrasi Apps Script belum diuji di perangkat nyata/emulator. Runtime web sebelumnya tidak dapat dipakai sebagai verifikasi SQLite Android.

### HPP, penjualan platform, dan margin

* Form produk meminta HPP/modal dan harga jual. Produk yang diimpor dari sheet lama tanpa HPP tetap dapat dibuka; HPP ditampilkan belum diisi sampai ditetapkan.
* Kanal transaksi: toko, Gojek, Shopee, dan Grab. Pengaturan komisi disimpan per platform; tarif bisa disesuaikan di keranjang. Harga gross-up = `harga jual ÷ (1 − komisi/100)`; biaya komisi dibulatkan ke Rupiah dan transaksi platform tidak meminta pembayaran tunai.
* Checkout menyimpan saluran, tarif komisi, biaya platform, harga jual saat transaksi, dan snapshot HPP per item; stok berkurang di transaksi SQLite yang sama.
* `SaleTransaction.costTotal`, `estimatedProfit`, dan `marginPercentage` bersifat nullable bila HPP suatu item tidak diketahui. Data historis tanpa snapshot HPP sengaja tidak diberi margin palsu.
* Migrasi SQLite versi **7** mengubah kolom HPP produk dan item transaksi agar nullable. Nilai HPP nol dari database versi 6 diperlakukan sebagai belum diketahui karena versi itu tidak bisa membedakan nilai nol yang disengaja dengan HPP yang tidak pernah diisi.
* Google Sheets menyinkronkan HPP, kanal, komisi, biaya platform, pendapatan bersih, dan HPP item. Template Apps Script diperbarui dengan kolom baru yang ditambahkan di akhir sheet lama. Salin/deploy ulang template terbaru sebelum mengandalkan sinkronisasi; uji koneksi dan satu transaksi percobaan terlebih dahulu.
* Komisi adalah tarif input manual, bukan verifikasi/pencairan settlement dari platform. Cocokkan tarif dan nilai bersih dengan laporan aktual platform.
* Cetak Bluetooth/PDF default adalah format **pelanggan**: harga jual, jumlah, dan total saja (tanpa label omzet, komisi, HPP, laba, atau margin). Aksi **Cetak rincian kasir** memakai format internal terpisah yang menampilkan omzet, komisi/net untuk platform, HPP, laba, dan margin; jika HPP belum tersimpan, hasil internal menyatakannya belum tersedia.

---

## 3. Perubahan Konfigurasi Android, Analyzer, & CI/CD

### Android
* **`android/app/src/main/AndroidManifest.xml`**:
  * Ditambahkan `<uses-permission android:name="android.permission.INTERNET" />` agar build release Android dapat mengakses Google Apps Script.
* **`android/gradle/wrapper/gradle-wrapper.properties`**:
  * `distributionUrl` diubah dari `gradle-9.1.0-all.zip` menjadi `gradle-9.3.1-all.zip` (karena Flutter `3.50.1` menolak Gradle `< 9.3.1`).
* **`android/gradle.properties`**:
  * `org.gradle.jvmargs` diubah dari `-Xmx8G -XX:MaxMetaspaceSize=4G -XX:ReservedCodeCacheSize=512m -XX:+HeapDumpOnOutOfMemoryError` menjadi `-Xmx4G -XX:MaxMetaspaceSize=1G -XX:ReservedCodeCacheSize=512m -XX:+HeapDumpOnOutOfMemoryError` agar aman untuk memori runner CI.
  * Flag lain tetap: `android.useAndroidX=true`, `android.newDsl=false`, `android.builtInKotlin=false`.
* **`android/build.gradle.kts`**:
  * Menambahkan konfigurasi `subprojects` untuk plugin `com.android.library` (`LibraryAndroidComponentsExtension.finalizeDsl`) agar library plugin dengan `compileSdk < 36` otomatis dinaikkan ke `compileSdk = 36` sesuai kebutuhan plugin Android terkait.
* **`android/settings.gradle.kts`**:
  * `dev.flutter.flutter-plugin-loader` `1.0.0`
  * `com.android.application` dinaikkan dari `9.0.1` ke `9.1.1` (memenuhi syarat minimum Flutter `3.50.1`)
  * `org.jetbrains.kotlin.android` `2.3.20`
* **`android/app/build.gradle.kts` (kondisi saat ini)**:
  * `applicationId = "com.example.inventory_and_sales"`, `compileSdk = flutter.compileSdkVersion`, `JavaVersion.VERSION_17`, `jvmTarget = JvmTarget.JVM_17`, dan `buildTypes.release` menggunakan `signingConfigs.getByName("debug")`.
* **Dependensi izin Android**:
  * `permission_handler` dipin ke `12.0.3` di kedua `pubspec.yaml`. Versi `13.x` menarik Android plugin yang membutuhkan API 37; SDK runner belum menyediakan `platforms;android-37`, jadi versi 12.x mempertahankan kompatibilitas dengan compile SDK 36 yang tersedia.

### Analyzer
* **`analysis_options.yaml`**:
  * Menambahkan `analyzer.exclude: [pos_app/**]` dan `analyzer.errors.deprecated_member_use: ignore` (di Flutter `>=3.47`, `package:flutter/material.dart` memunculkan `info` `deprecated_member_use`).

### GitHub Actions (Cloud Build APK)
* **`.github/workflows/build-apk.yml`**:
  * Trigger: `push` ke `main` / `master` dan `workflow_dispatch`.
  * Runner: `ubuntu-latest`.
  * Steps:
    1. `actions/checkout@v4`
    2. `actions/setup-java@v5` (`temurin`, `java-version: '17'`)
    3. `subosito/flutter-action@v2` (`channel: stable`, `cache: true`)
    4. `yes | flutter doctor --android-licenses || true`
    5. `flutter pub get`
    6. `flutter analyze --no-fatal-infos --no-fatal-warnings`
    7. `flutter build apk --release --verbose`
    8. `actions/upload-artifact@v4` (`name: pos-app-release-apk`, `path: build/app/outputs/flutter-apk/app-release.apk`)

---

## 4. Riwayat Commit & Status CI Terakhir

Remote GitHub: `https://github.com/AwalMuhibHalim/inventory_and_sales.git` (branch `main`).

| Commit | Ringkasan | Status GitHub Actions |
| --- | --- | --- |
| `c606468` | `initital` (berisi aplikasi + konektor Google Sheet + workflow awal) | Gagal di `Analyze code` (34 issues, `deprecated_member_use`) |
| `cfdd253` | `fix analyzer config for flutter` | `Analyze code` lolos; gagal di `Build APK (Release)` karena Gradle `9.1.0 < 9.3.1` |
| `889ab67` | `Upgrade Gradle wrapper to 9.3.1 for Flutter 3.50.1` | `Analyze code` lolos; gagal di `Build APK (Release)` (run `47160816621`) |
| `0b48ff3` | `Tune Gradle JVM memory and CI workflow for release APK` | Run `47163054369`: `Accept Android SDK licenses`, `Install dependencies`, dan `Analyze code` **sukses**; gagal di `Build APK (Release)` karena AGP `9.0.1` < minimum Flutter `3.50.1` (`9.1.1`) |
| *(perbaikan berikutnya, belum di-push)* | Pin `permission_handler` ke `12.0.3`, pulihkan `compileSdk` aplikasi ke Flutter default (36) dan hapus step instalasi API 37 yang tidak tersedia di runner | Push perubahan lalu jalankan ulang workflow |

> **Catatan Lingkungan Lokal:** Pada mesin Windows ini tidak terpasang `flutter`/`dart` CLI di `PATH` dan daemon Docker Desktop tidak berjalan, sehingga verifikasi lokal belum dilakukan.

---

## 5. Panduan Lanjutan untuk Agent Berikutnya

1. **Ambil log detail kegagalan terbaru (`--verbose` sudah aktif)**:
   * Minta user menyalin bagian `FAILURE:` / `Exception` / error terakhir dari step **`Build APK (Release)`** pada run `47163054369` (`https://github.com/AwalMuhibHalim/inventory_and_sales/actions/runs/47163054369`), atau akses langsung jika token/browser tersedia.
2. **Poin evaluasi paling mungkin jika error berasal dari Gradle / AGP**:
   * **Versi JDK di CI (`17` vs `21`)**: Cek apakah AGP `9.0.1` / Gradle `9.3.1` atau komponen Android SDK terbaru membutuhkan `java-version: '21'` di `.github/workflows/build-apk.yml` (sambil tetap menjaga kompatibilitas target proyek).
   * **Kompatibilitas Plugin (`pubspec.lock`) vs AGP `9.0.1`**: `pubspec.lock` memakai `sqflite_android 2.4.6`, `file_picker 8.3.7`, `printing 5.15.1`, `path_provider_android 2.3.1`. Cek apakah ada plugin yang gagal pada `android.newDsl=false`, `android.builtInKotlin=false`, R8/ProGuard, atau `compileSdk` bawaan Flutter `3.50.1`.
   * **Pin versi Flutter stabil di CI (opsi fallback)**: Jika konflik terjadi akibat Flutter `3.50.1` / AGP `9.0.1` terlalu baru bagi salah satu plugin, pertimbangkan menyelaraskan versi Flutter di `subosito/flutter-action@v2` (`flutter-version`) bersama versi AGP/Gradle/Kotlin yang teruji.
3. **Setelah APK berhasil ter-build**:
   * Pastikan file `HANDOFF.md` ikut di-commit atau dihapus bila sudah tidak diperlukan.
   * Ingatkan user menguji konektor Google Sheet di aplikasi menggunakan kode Apps Script yang tersedia di `GoogleSheetsSettingsScreen`.
4. **Lanjutkan verifikasi laporan di Android**:
   * Jalankan aplikasi dari root proyek (`D:\project\inventory_and_sales`) karena itulah pohon sumber yang dipakai build Android.
   * Uji periode bawaan dan rentang khusus, pencarian berdasarkan ID/nama produk, serta pastikan metrik dan daftar transaksi berubah konsisten.
   * Uji tombol ekspor pada perangkat/emulator Android dan pastikan PDF memuat data sesuai filter aktif serta dapat disimpan/dibagikan.

## 6. Backup dan Restore Antarperangkat

Fitur pemindahan data satu kali tersedia sebagai backup/restore snapshot (bukan
sinkronisasi dua arah berkelanjutan):

* `screens/backup_restore_screen.dart` menyediakan aksi **Buat & bagikan backup**
  melalui Android share sheet (`share_plus`) dan pemilihan file `.posbackup` /
  `.json` untuk restore (`file_picker`).
* Fitur dapat dibuka admin dari kartu dashboard **Backup & restore data**.
  Instalasi baru juga dapat memulihkan backup dari halaman setup akun sebelum
  membuat akun lokal.
* `services/backup_restore_service.dart` mengekspor isi tabel secara konsisten
  (`products`, `transactions`, `transaction_items`, `users`, `app_settings`),
  termasuk foto produk yang disimpan sebagai base64 di kolom `images`.
  Envelope backup mencatat versi format/skema dan checksum SHA-256; validasi
  memeriksa versi, kolom, tipe data, item transaksi, akun admin, dan foto sebelum
  restore.
* `DBHelper.restoreBackupData` mengosongkan dan mengisi ulang tabel dalam satu
  transaksi SQLite. Jika insert gagal, transaksi dibatalkan dan data lokal lama
  tetap utuh. Setelah restore dari dashboard, provider dimuat ulang dan sesi
  diputus agar kasir/admin masuk menggunakan akun pada backup.
* Backup hanya kompatibel dengan database schema version **9** dan dibatasi
  **100 MB**. Jika schema aplikasi berubah, perbarui validator/format dan tes
  backup bersamaan dengan migrasi database.
* File backup berupa JSON yang **tidak dienkripsi**. Isinya termasuk hash
  kredensial pengguna, secret token Google Sheets, serta nomor rekening master
  dan snapshot rekening pesanan; checksum mendeteksi kerusakan tak sengaja,
  bukan membuktikan keaslian file. Kirim/simpan hanya lewat saluran tepercaya.
* Dependency `share_plus: ^12.0.2` tercatat di kedua `pubspec.yaml`; root lockfile
  diperbarui dan `flutter pub get` sudah dijalankan untuk salinan `pos_app/`.
  Source utama serta mirror `pos_app/lib/` memuat implementasi yang sama.
* Tes `test/services/backup_restore_service_test.dart` mencakup dokumen valid,
  checksum rusak, versi skema, row invalid, admin hilang, dan item transaksi
  terlepas. Tes Flutter pada sesi ini lulus (9 tes) dan analisis terarah pada
  kedua pohon kode tidak menemukan error. Build APK serta transfer/restore
  langsung antarperangkat belum diuji.

## 7. Navigasi, Ukuran Teks, dan Peringatan Stok

* `HomeScreen` kini menampilkan lima tujuan utama untuk admin (Dashboard,
  Inventory, Penjualan, Riwayat, Laporan). Label hanya tampil untuk tab aktif
  agar jarak pada bottom navigation lebih seimbang; untuk kasir, tiga label
  tetap selalu tampil. Fitur akun admin/kasir tetap tersedia sebagai kartu
  **Akun pengguna** pada dashboard, yang membuka `UserManagementScreen`.
* Menu **Atur tampilan** di header memuat pilihan latar dan ukuran teks aplikasi
  85–120%. Ukuran disimpan dengan key `home_font_scale` di `app_settings` dan
  diterapkan lewat `TextScaler` yang tetap mengalikan skala aksesibilitas sistem.
* Ambang stok menipis memakai key `low_stock_threshold` di `app_settings`;
  default kompatibel adalah 5 unit, batas valid 0–9999. `InventoryProvider`
  memuat nilai tersebut dan menjadi sumber tunggal untuk daftar peringatan
  dashboard serta warna stok di `InventoryScreen`. Pengubahan nilai dari
  dashboard langsung tersimpan dan memicu pembaruan kedua halaman.
* Tidak ada migrasi database baru karena kedua pengaturan memakai tabel
  `app_settings` yang sudah tersedia. Backup/restore yang menyalin seluruh
  `app_settings` ikut membawa pengaturan ini ke perangkat lain.

## 8. Pemesanan Terjadwal dan Pengingat 6 Jam

* Aplikasi memiliki tabel SQLite baru `scheduled_orders` dan database schema
  dinaikkan menjadi versi **8**. Kolom penyimpanan mencakup pelanggan, jatuh
  tempo, status, catatan, total, saluran penjualan, komisi, status pengingat,
  dan snapshot item produk dalam `items_json`.
* Tombol **Jadwalkan pemesanan** di keranjang menyimpan pesanan beserta
  pelanggan dan waktu jatuh tempo tanpa mengurangi stok atau mencatat
  transaksi penjualan. Hanya checkout biasa yang mengurangi stok.
* Halaman **Pemesanan terjadwal** dapat dibuka dari ikon kalender pada header
  layar Penjualan. Halaman memuat daftar berdasarkan waktu jatuh tempo,
  mendukung pencarian status melalui penanda Menunggu/Selesai/Dibatalkan,
  serta aksi Batalkan dan Selesai.
* Layanan pengingat memeriksa pesanan setiap satu menit saat aplikasi terbuka.
  Pesanan berstatus pending dengan jatuh tempo 6 jam ke depan atau lebih awal
  menampilkan dialog popup dan memutar suara sistem; pengingat lokal Android
  ditampilkan melalui channel `scheduled_orders` dengan suara dan getaran.
  Kolom `reminder_sent` mencegah pengulangan pengingat untuk pesanan yang sama.
* AndroidManifest menambahkan izin `POST_NOTIFICATIONS`. Dependency
  `flutter_local_notifications: ^19.5.0` ditambahkan pada proyek root dan
  `pos_app/`. Izin notifikasi harus disetujui pengguna pada Android 13+.
* Backup/restore versi schema 8 menyertakan tabel `scheduled_orders`, dan
  validator backup memeriksa kolom serta nilai status pesanan terjadwal.

### Status verifikasi

* `flutter pub get` berhasil pada proyek root dan `pos_app/`.
* Analisis terarah terhadap model, database, layanan pengingat, layar jadwal,
  keranjang, penjualan, dan beranda selesai tanpa error. Terdapat tiga `info`
  pre-eksekusi pada `db_helper.dart` untuk pola `if` yang tidak memakai blok,
  tanpa efek terhadap fitur.
* Pengujian popup, suara, izin Android, migrasi database dari versi 7 ke 8,
  serta proses jadwal end-to-end belum dilakukan pada emulator/perangkat nyata.

## 9. Informasi Pengiriman dan Master Rekening Pesanan Terjadwal

* Database schema dinaikkan menjadi versi **9**. Tabel `scheduled_orders`
  menyimpan biaya pengiriman, alamat, serta snapshot nama bank, pemilik, dan
  nomor rekening yang dipilih. Snapshot menjaga informasi pesanan lama tetap
  konsisten jika rekening master kemudian diedit atau dihapus.
* Tabel baru `bank_accounts` menjadi master data rekening lokal dengan CRUD
  nama bank, nama pemilik, dan nomor rekening. Master dapat dikelola dari ikon
  rekening di halaman Pemesanan Terjadwal.
* Form jadwal kini meminta nama pemesan, biaya pengiriman, alamat pengiriman,
  dan pilihan rekening dari master. Jika master masih kosong, form mengarahkan
  kasir untuk membuat rekening lebih dulu.
* Nilai `total` tetap menyimpan subtotal produk agar kompatibel dengan alur
  sebelumnya; `grandTotal` menambahkan biaya pengiriman. Daftar pesanan
  menampilkan keduanya serta alamat dan detail rekening.
* Backup/restore schema 9 mencakup `bank_accounts` dan kolom pengiriman serta
  snapshot rekening dalam `scheduled_orders`.
* Tes model `scheduled_order_test.dart` mencakup round-trip persistensi detail
  pengiriman/rekening dan total akhir. Migrasi database dan UI end-to-end
  belum diuji pada perangkat Android.

## 10. Cetak, Bagikan, dan PDF Pesanan Terjadwal

* Setiap kartu di halaman **Pemesanan Terjadwal** memiliki aksi **Cetak**,
  **Bagikan rincian**, dan **Buat PDF**.
* Cetak membuka print dialog dari `printing`. PDF berisi identitas/status dan
  waktu jatuh tempo pesanan, item dan subtotal, biaya pengiriman serta total,
  alamat, snapshot rekening, dan catatan.
* Bagikan menggunakan share sheet sistem dan memuat ringkasan teks pesanan
  dengan rincian barang, biaya, alamat, serta rekening pembayaran.
* Aksi **Buat PDF** menghasilkan PDF dan membuka share sheet agar pengguna
  dapat menyimpan atau mengirim file. Nama file memakai ID pesanan.
* Tes `scheduled_order_document_service_test.dart` memastikan layanan
  menghasilkan dokumen PDF valid. Cetak fisik dan penyimpanan PDF perlu diuji
  pada perangkat.
