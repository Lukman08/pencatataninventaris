# 💻 Inventaris Tim IT — Catatan Aset Versi Web

Halo, bestie IT! 👋✨  
Selamat datang di **Aplikasi Pencatatan Inventaris Tim IT** — web app ringan bergaya **macOS Liquid Glass** (tersedia mode **Terang & Gelap** bernuansa **Orange & Biru** yang clean & interaktif) untuk mencatat, memantau, dan merapikan seluruh aset perangkat kantor dari satu tempat.

Tidak perlu install runtime tambahan, tidak perlu download file client lagi — **cukup jalankan server, buka di browser, masukkan kode akses, selesai!** 🚀

---

## 📦 Download Aplikasi di Sini

Ambil langsung versi terbaru dari repository [`Lukman08/pencatataninventaris`](https://github.com/Lukman08/pencatataninventaris.git):

- 🌐 **Download Langsung (Browser):**  
  👉 **[Download Aplikasi — `pencatataninventaris.zip`](https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip)**  
  *(Jika browser menyimpan sebagai `pencatataninventaris-master.zip`, ekstrak langsung ke folder kerja Anda.)*

- ⚡ **Download Otomatis Langsung Jadi `pencatataninventaris.zip` (PowerShell / CMD):**
  ```powershell
  powershell -nop -c "iwr https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip -OutFile pencatataninventaris.zip"
  ```
  atau via `curl`:
  ```bash
  curl -L -o pencatataninventaris.zip https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip
  ```

- 🧑‍💻 **Via Git Clone:**
  ```bash
  git clone https://github.com/Lukman08/pencatataninventaris.git
  ```

---

## ✨ Fitur Utama & Peningkatan Terbaru

- 🪟 **macOS Liquid Glass UI (Mode Terang & Gelap) + Bottom Dock**  
  Tampilan kaca frosted modern dengan tombol **🌙 Gelap / ☀ Terang** di pojok kanan atas serta **macOS Dock** di bawah (`01 Home`, `02 Rekap ruangan`, `03 Ringkasan kondisi`, `04 Data inventaris`).
- 🔐 **Access Gate (Kode Akses)**  
  Aplikasi aman di jaringan intranet karena dilindungi layar kunci kode akses setiap tab baru dibuka. *(Hubungi **Team IT** untuk mendapatkan kode akses.)*
- ⚡ **Deteksi Perangkat Langsung & Lengkap (Support Windows 7 – Windows 11)**  
  Klik **⌕ Deteksi spesifikasi PC ini** di halaman depan — otomatis terbaca lewat browser/WinRM jaringan. Untuk deteksi lengkap **Nama PC, Merk/Model, Processor, RAM (beserta tipe DDR), Hardisk/SSD, & Monitor (inch)** di PC client workgroup **Windows 7 (PowerShell 2.0) hingga Windows 11** tanpa download `.bat`, tinggal salin 1 baris perintah dari **Manual Book** (`Salin Perintah`) ke **Command Prompt (CMD) / PowerShell**!
- 📊 **Rekap Ruangan Interaktif**  
  Jumlah PC, Monitor, Printer, dan Scanner otomatis dijumlahkan per gedung & ruangan dengan total keseluruhan di bagian bawah tabel, kolom pencarian cepat, tombol **Export Rekap** (**CSV**, **PDF**, **Word `.docx`**), serta **klik baris ruangan** untuk langsung memfilter daftar perangkat!
- 🏢 **Proporsi Kesehatan PC, Filter Gedung & Kondisi Interaktif**  
  Grafik bar kesehatan PC real-time serta kartu **Total PC**, **Kondisi Baik**, **Perlu Perbaikan (Rusak Ringan)**, dan **Rusak (Rusak Berat)** yang bisa **langsung diklik untuk memfilter data** — lengkap dengan **Filter Chips** aktif dan **1-klik Reset Filter**.
- 👁️ **Detail Aset, Sorting & Pilihan Baris per Halaman**  
  Klik nama lokasi atau ikon **👁** untuk melihat kartu detail lengkap perangkat, klik judul kolom (**No**, **Lokasi**, **Kondisi**) untuk mengurutkan data, serta pilih tampilan **5 / 10 / 25 / 50 data per halaman**.
- 🔎 **Spotlight Search Shortcut**  
  Tekan **`Ctrl + K`** (atau **`/`**) kapan saja untuk langsung fokus ke kolom pencarian, dan **`Esc`** untuk menutup modal apa pun.
- 🏷️ **QR Code & Cetak Label**  
  Generate QR Code untuk tiap unit perangkat, unduh sebagai PNG, atau langsung cetak label stiker.
- 📥 **Import CSV Anti-Duplikat (Popup Progres macOS) & Multi-Format Export**  
  Impor berkas **`.csv`** dengan popup persentase progres ala macOS secara real-time *(aman, hanya menambahkan data baru tanpa menimpa data yang sudah sama)*, serta ekspor laporan dalam format **CSV (`.csv`)**, **PDF**, atau **Word (`.docx`)**.
- 🚀 **Super Ringan, Multi-Klien & Fast Sync**  
  Server mendukung koneksi paralel (`RunspacePool`), pembacaan/penulisan CSV cepat (`TextFieldParser` + `StringBuilder`), serialisasi JSON cepat (`JavaScriptSerializer`), pre-warm cache spesifikasi server, kompresi **Gzip**, **ETag + `304 Not Modified`**, dan snapshot cache browser lokal sehingga akses data sangat ringan dan responsif!

---

## 🛠️ Yang Perlu Disiapkan

1. 💻 **1 Komputer Server Windows** (Windows 7 / 10 / 11) sebagai host server & penyimpan database CSV.
2. 📊 **Database CSV** di `database\datainventarisit2026.csv` *(format UTF-8 BOM, langsung bisa dibuka di Excel / Notepad / VS Code)*.
3. 🌐 **Jaringan LAN / Wi-Fi** yang terhubung antar komputer kantor.
4. 🔥 **Windows Firewall** izinkan port TCP `8765` untuk jaringan lokal:
   Jalankan di **PowerShell / CMD (Run as Administrator)** pada komputer server:
   ```cmd
   netsh advfirewall firewall add rule name="Inventaris Tim IT (TCP 8765)" dir=in action=allow protocol=TCP localport=8765
   ```

> 💡 Tidak membutuhkan Node.js, Python, atau database server eksternal — murni PowerShell bawaan Windows + browser modern!

---

## 🚀 Cara Menjalankan & Menghentikan Server

### ▶️ Menjalankan Server (Di Komputer Server)
1. Pastikan folder `database` dan file `database\datainventarisit2026.csv` tersedia *(otomatis dibuat/diperbaiki jika belum ada atau kosong)*.
2. Klik dua kali:
   ```text
   start-inventaris.bat
   ```
   - Jika server belum berjalan, server otomatis menyala di latar belakang tanpa jendela terminal dan browser terbuka otomatis ke alamat server (mis. `http://192.168.x.x:8765/` atau `http://localhost:8765/`).
   - Jika server sudah berjalan, klik ulang `start-inventaris.bat` akan langsung membuka browser ke server yang aktif tanpa error duplikat.
   - Jika port utama `8765` diblokir/dipakai sistem lain (mis. Hyper-V/WSL), server otomatis beralih ke port cadangan yang tersedia (`8780`, `8767`, dst.).
   - Jika terjadi error startup, pesan detail otomatis muncul di jendela popup dan tercatat di `%TEMP%\inventaris-server-error.log`.

### 🛑 Menghentikan Server
Klik dua kali file:
```text
end-inventaris.bat
```
*(Pastikan tidak ada rekan tim lain yang sedang menyimpan data sebelum server dimatikan.)*

---

## 🌐 Cara Akses & Deteksi Spesifikasi dari Komputer Lain

1. Pastikan komputer server sedang menjalankan `start-inventaris.bat`.
2. Hubungkan PC/laptop/HP ke jaringan LAN atau Wi-Fi kantor yang sama.
3. Buka Chrome / Edge / Safari / Firefox, lalu ketik alamat IP server *(bisa disalin langsung dengan mengklik pill **Server aktif** di kanan atas aplikasi)*:
   ```text
   http://<IP-KOMPUTER-SERVER>:8765/
   ```
4. Masukkan kode akses dari **Team IT**, dan aplikasi siap dipakai bersama secara real-time! ✨

### ⚡ Tips Deteksi PC Client Lengkap (Support Windows 7 – Windows 11)
- Jika jaringan sudah mengizinkan remote WinRM/WMI, spesifikasi PC client terbaca otomatis saat dibuka.
- Jika belum aktif (PC workgroup biasa, berlaku untuk **Windows 7 hingga Windows 11**), lakukan 3 langkah cepat ini tanpa download `.bat`:
  1. Buka tombol **▤ Manual Book** di aplikasi → tab **🖥️ Deteksi PC (Win 7–11)** → klik **Salin Perintah**.
  2. Buka **Command Prompt (CMD)** atau **PowerShell** di PC client, tempel (**`Ctrl + V`**), lalu tekan **Enter** *(IP server otomatis terisi sesuai server aktif)*:
     ```text
     powershell -w hidden -nop -ep bypass -c "(New-Object Net.WebClient).DownloadString('http://<IP-KOMPUTER-SERVER>:8765/api/scan')|iex"
     ```
  3. Klik **⌕ Deteksi spesifikasi PC ini** di halaman depan — semua spesifikasi langsung terdeteksi lengkap! 🚀

---

## 📁 Struktur Folder

```text
.
├── database/
│   └── datainventarisit2026.csv    # Penyimpanan utama data inventaris (CSV UTF-8 BOM)
├── index.html                      # Web app all-in-one (HTML, CSS Liquid Glass Light/Dark, JS, QR, Export DOCX/PDF/CSV)
├── server.ps1                      # HTTP server paralel (RunspacePool + Gzip + ETag/304 + Fast CSV/JSON + API)
├── start-inventaris.bat            # Menjalankan server secara senyap
├── start-inventaris.vbs            # Launcher pintar (cek duplikat, port fallback, & dialog error jika gagal)
├── end-inventaris.bat              # Menghentikan server
├── end-inventaris.ps1              # Script penghenti proses server (CIM / WMI / netstat fallback)
└── README.md                       # Panduan lengkap ini
```

---

## ❓ Troubleshooting

| Kendala | Solusi |
|---|---|
| `start-inventaris.bat` gagal dijalankan | Lihat pesan error di dialog popup atau cek `%TEMP%\inventaris-server-error.log`. Pastikan PowerShell tidak diblokir antivirus/policy. |
| Tampilan lama masih muncul setelah update | Tekan **`Ctrl + F5`** (hard refresh) di browser & restart server (`end-inventaris.bat` → `start-inventaris.bat`). |
| Komputer lain tidak bisa akses server | Pastikan satu jaringan LAN/Wi-Fi, IP & port benar (cek badge **Server aktif** di topbar), dan izinkan TCP `8765` di Windows Firewall server. |
| Gagal simpan ke database CSV | Tutup file `database\datainventarisit2026.csv` jika sedang dibuka atau dikunci oleh Excel/aplikasi lain, lalu coba simpan lagi. |
| Deteksi PC klien belum lengkap | Jalankan perintah satu baris dari **Manual Book → Deteksi PC (Win 7–11)** di CMD/PowerShell PC klien, lalu klik ulang **Deteksi spesifikasi PC ini**. |
| Lupa kode akses | Hubungi **Team IT** untuk mendapatkan kode akses. 😉 |

---

## 💙 Credits

*From wild ideas to working solutions — crafted with ♥ by **IT TEAM** · 2026*  
Dibuat oleh **Lukman Hakim, S.Tr.Kom.**

🚀 *Keep Learning, Keep Growing, and Keep Innovating!*
