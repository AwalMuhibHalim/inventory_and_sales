# Pembuatan Image (Build Image)
docker build -t flutter-dev-image .

# Build APK Setelah image berhasil dibuat, kapan saja Anda ingin mengompilasi kode Flutter Anda menjadi file APK Android di Windows, cukup jalankan 1 baris perintah ini,
# File APK hasil kompilasi akan langsung otomatis tersimpan di folder laptop Anda pada lokasi:build\app\outputs\flutter-apk\app-release.apk 
docker run --rm -v "${PWD}/build:/app/build" flutter-dev-image flutter build apk --release