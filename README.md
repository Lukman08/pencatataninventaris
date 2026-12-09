
# 💻 Aplikasi Inventaris Tim IT

Aplikasi inventaris perangkat berbasis web dengan server PowerShell. 📦 Aplikasi ini digunakan untuk mencatat, mengelola, memantau, dan merekap data inventaris perangkat IT secara terpusat.

Data dibaca dan disimpan melalui workbook Excel yang berada di komputer server. 💾 Komputer client dapat mengakses aplikasi melalui browser maupun aplikasi desktop Windows. 🖥️

## ✨ Fitur Aplikasi

- 🏢 Mencatat lokasi gedung dan ruangan.
- 🖥️ Mendata perangkat PC dan monitor.
- 🖨️ Mendata printer dan scanner.
- 🔧 Mencatat kondisi perangkat serta keterangan tambahan.
- 📊 Menampilkan rekap jumlah perangkat berdasarkan gedung dan ruangan.
- 🔍 Mencari dan memfilter data inventaris dengan mudah.
- 📥 Mengekspor data inventaris.
- 📦 Mengunduh paket aplikasi client langsung dari aplikasi.
- 🌐 Mendeteksi alamat IPv4 server secara otomatis saat server dijalankan.

## 🛠️ Persyaratan Sistem

Sebelum menjalankan aplikasi, pastikan beberapa kebutuhan berikut sudah tersedia:

- 💻 **Komputer Server:** Windows dengan Windows PowerShell.
- 📊 **Database:** Workbook Excel yang kompatibel dengan aplikasi.
- 🌐 **Jaringan:** Komputer server dan client terhubung ke jaringan LAN/Wi-Fi yang sama atau dapat menjangkau server.
- 🔥 **Windows Firewall:** TCP port `8765` diizinkan untuk jaringan privat.

ℹ️ Aplikasi ini tidak memerlukan Node.js maupun instalasi package tambahan. Server menggunakan PowerShell, sedangkan tampilan aplikasi menggunakan HTML, CSS, dan JavaScript.

## 📊 Menyiapkan Database Excel

Aplikasi membutuhkan workbook Excel dengan nama dan lokasi berikut:

```text
database\datainventarisit2026.xlsx
```

📌 Langkah persiapan:

1. 📁 Buat folder bernama `database` apabila belum tersedia.
2. 📊 Siapkan workbook Excel yang kompatibel dengan aplikasi.
3. 📥 Letakkan workbook di dalam folder `database`.
4. ✅ Pastikan nama file sesuai dengan yang dibutuhkan aplikasi.

⚠️ **Penting:** Server tidak membuat workbook baru secara otomatis. Saat pertama kali dijalankan, server dapat memperbarui format workbook agar sesuai dengan versi aplikasi.

## 🚀 Menjalankan Server

Ikuti langkah berikut untuk menjalankan aplikasi pada komputer server:

1. 📥 Clone atau unduh repositori aplikasi ke komputer Windows yang akan digunakan sebagai server.
2. 📊 Pastikan database Excel sudah tersedia di folder `database`.
3. ▶️ Jalankan file `start-inventaris.bat`.
4. 🌐 Browser akan terbuka secara otomatis untuk menampilkan aplikasi.
5. 📡 Gunakan alamat IP server yang terdeteksi otomatis untuk mengakses aplikasi dari komputer client.

🛑 **Untuk menghentikan server**, jalankan file:

```text
end-inventaris.bat
```

💡 Contoh alamat aplikasi yang dapat diakses oleh komputer client:

```text
http://192.168.1.10:8765/
```

*Alamat IP di atas hanya contoh. Gunakan alamat IP server yang sebenarnya.*

## 🖥️ Menyiapkan Komputer Client

Komputer client dapat mengakses aplikasi tanpa perlu menjalankan server sendiri.

📌 Ikuti langkah berikut:

1. 🌐 Buka browser pada komputer client.
2. 🔗 Masukkan alamat IP server beserta port `8765`.
3. 📖 Buka menu **Manual Book** pada aplikasi.
4. 📦 Klik **Download Client (.zip)** untuk mengunduh paket aplikasi.
5. 📂 Ekstrak file ZIP ke folder komputer client.
6. ▶️ Pilih aplikasi client sesuai kebutuhan.

### Pilihan Aplikasi Client

**🌐 1. Client Web**

Jalankan file:

```text
client-web\INVENTARIS_WEB_CLIENT.bat
```

Fungsi:
- 🌍 Mengakses aplikasi melalui browser.
- 💻 Mendeteksi spesifikasi komputer lokal.
- 📡 Terhubung ke server inventaris.

**🖥️ 2. Client Desktop**

Jalankan file:

```text
client-desktop\INVENTARIS_CLIENT.bat
```

Fungsi:
- 🪟 Menggunakan formulir aplikasi desktop Windows.
- 📝 Mempermudah pengelolaan data inventaris.
- 📡 Membaca dan menyimpan data melalui server.

⚠️ **Catatan penting:**
- Server harus tetap aktif selama client menggunakan aplikasi.
- Pastikan komputer client dapat menjangkau alamat IP server.
- Pastikan koneksi jaringan berjalan dengan baik.

## 🔐 Keamanan Aplikasi

Demi menjaga keamanan data inventaris:

- 🔒 Gunakan aplikasi hanya pada jaringan internal yang terpercaya.
- 🔥 Izinkan TCP port `8765` hanya untuk jaringan privat yang dipercaya.
- 📊 Pastikan workbook Excel tidak dibagikan kepada pihak yang tidak berwenang.
- ⚠️ Aplikasi belum dilengkapi autentikasi pengguna. Jangan mengekspos server secara langsung ke internet publik.

## 📁 Struktur Folder Aplikasi

```text
.
|-- client\
|   |-- client-desktop\
|   |-- client-web\
|   |-- deteksi-pc.ps1
|   `-- MANUAL_BOOK_CLIENT.txt
|-- database\
|   `-- datainventarisit2026.xlsx
|-- index.html
|-- server.ps1
|-- start-inventaris.bat
`-- end-inventaris.bat
```

## ❤️ Salam Hangat

Dibuat dengan sepenuh hati oleh

**Lukman Hakim, S.Tr.Kom.** 👨‍💻

✨ Dengan cinta, dedikasi, dan semangat untuk menghadirkan solusi teknologi yang bermanfaat.

🚀 **Salam hangat, salam teknologi!**

💙 *Semoga aplikasi ini dapat membantu pekerjaan Tim IT menjadi lebih mudah, cepat, tertata, dan efisien.*
