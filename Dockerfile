FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

# 1. Install Java 17 & dependensi Linux
RUN apt-get update && apt-get install -y \
    curl git unzip xz-utils zip libglu1-mesa openjdk-17-jdk wget \
    && rm -rf /var/lib/apt/lists/*

# 2. Setup Variable Flutter
ENV FLUTTER_HOME=/opt/flutter
ENV PATH="${FLUTTER_HOME}/bin:${PATH}"

# 3. Clone Flutter Stable SDK
RUN git clone https://github.com/flutter/flutter.git -b stable ${FLUTTER_HOME}

# 4. Verifikasi Flutter
RUN flutter doctor

# 5. Tentukan folder kerja
WORKDIR /app

# 6. Copy seluruh file proyek
COPY . .

# 7. Jalankan pub get (Flutter otomatis menangani format CRLF/LF)
RUN flutter pub get