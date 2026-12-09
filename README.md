# Aplikasi Inventaris Tim IT

Aplikasi inventaris perangkat berbasis web dengan server PowerShell. Data dibaca dan disimpan pada workbook Excel di komputer server; komputer client dapat menggunakan browser atau aplikasi desktop Windows.

## Fitur

- Mencatat lokasi gedung, ruangan, PC, monitor, printer, scanner, kondisi, dan catatan.
- Menampilkan rekap jumlah perangkat per gedung dan ruangan.
- Mencari serta memfilter data inventaris.
- Mengekspor data dan mengunduh paket client dari aplikasi.
- Mendeteksi alamat IPv4 server secara otomatis saat server dijalankan.

## Persyaratan

- Komputer server Windows dengan Windows PowerShell.
- Workbook Excel yang kompatibel dengan aplikasi.
- Komputer client terhubung ke jaringan LAN/Wi-Fi yang sama atau dapat menjangkau server.
- TCP port `8765` diizinkan pada Windows Firewall untuk jaringan privat.

Aplikasi ini tidak memerlukan Node.js atau instalasi package tambahan. Server memakai PowerShell dan frontend web memakai HTML, CSS, serta JavaScript.

## Menyiapkan workbook

Server memerlukan workbook dengan nama dan lokasi berikut:

```text
database\datainventarisit2026.xlsx
```

Server tidak membuat workbook baru secara otomatis. Buat folder `database` bila belum ada, lalu tempatkan workbook inventaris yang kompatibel di dalamnya. Saat pertama dijalankan, server dapat memperbarui format workbook agar sesuai dengan versi aplikasi.

Workbook berada di dalam folder proyek dan akan ikut terunggah ke GitHub bersama file lainnya. Workbook dapat berisi lokasi aset dan informasi inventaris internal. Sebelum mengunggah, pastikan Anda berwenang membagikan isinya. Gunakan repositori private untuk data internal; jangan unggah data sensitif ke repositori public.

## Menjalankan server

1. Clone atau unduh repositori ke komputer Windows yang akan menjadi server.
2. Pastikan workbook tersedia di `database\datainventarisit2026.xlsx`.
3. Jalankan `start-inventaris.bat`.
4. Browser server akan membuka aplikasi. Alamatnya menggunakan IP server yang terdeteksi otomatis dan port `8765`.
5. Untuk berhenti, jalankan `end-inventaris.bat`.

Komputer client dapat membuka alamat server yang tampil pada address bar browser server, misalnya `http://192.168.1.10:8765/`. Izinkan koneksi TCP port `8765` pada Windows Firewall hanya untuk jaringan privat yang dipercaya.

## Menyiapkan komputer client

1. Buka aplikasi melalui browser di komputer client menggunakan alamat server.
2. Klik **Manual Book**, lalu **Download Client (.zip)**.
3. Ekstrak ZIP ke folder pada komputer client.
4. Jalankan salah satu pilihan:
   - `client-web\INVENTARIS_WEB_CLIENT.bat` untuk menggunakan browser dan deteksi spesifikasi PC lokal.
   - `client-desktop\INVENTARIS_CLIENT.bat` untuk menggunakan formulir desktop Windows.

Paket yang diunduh dari aplikasi sudah dikonfigurasi untuk alamat server aktif. Pastikan server tetap berjalan saat client membaca atau menyimpan data.

## Mengunggah kode ke GitHub

1. Buat repositori baru yang kosong di GitHub. Jangan pilih opsi untuk membuat README atau file tambahan dari GitHub karena semua file proyek akan diunggah dari komputer Anda.
2. Buka PowerShell pada folder proyek, lalu jalankan:

   ```powershell
   git init
   git add .
   git status --short
   ```

3. Periksa hasil `git status --short`. Semua file proyek, termasuk `database\datainventarisit2026.xlsx`, akan ditambahkan. Pastikan isi workbook aman dan memang boleh dibagikan ke repositori tersebut.
4. Commit dan hubungkan dengan repositori GitHub:

   ```powershell
   git commit -m "Initial commit"
   git branch -M main
   git remote add origin https://github.com/USERNAME/NAMA-REPOSITORY.git
   git push -u origin main
   ```

   Ganti `USERNAME` dan `NAMA-REPOSITORY` sesuai repositori GitHub milik Anda.

Repositori ini berisi backend PowerShell, sehingga GitHub Pages saja tidak dapat menjalankan aplikasi. Jalankan server pada komputer Windows di jaringan yang dipercaya. Aplikasi belum memiliki autentikasi; jangan mengekspos server ke internet publik.

## Struktur penting

```text
.
|-- client\
|   |-- client-desktop\
|   |-- client-web\
|   |-- deteksi-pc.ps1
|   `-- MANUAL_BOOK_CLIENT.txt
|-- database\
|   `-- datainventarisit2026.xlsx   # workbook inventaris yang ikut diunggah
|-- index.html
|-- server.ps1
|-- start-inventaris.bat
`-- end-inventaris.bat
```

## Salam hangat

Program ini dibuat dengan sepenuh hati oleh **Lukman Hakim, S.Tr.Kom.**, dengan cinta. Salam hangat.
