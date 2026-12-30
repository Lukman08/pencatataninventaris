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
  Tampilan kaca frosted berlapis (`backdrop-filter`, specular rim, serta dukungan `prefers-reduced-transparency`) dengan tombol **🌙 Gelap / ☀ Terang** di pojok kanan atas serta **macOS Dock** di bawah (`01 Home`, `02 Rekap ruangan`, `03 Ringkasan kondisi`, `04 Data inventaris`).
- 🔐 **Access Gate (Kode Akses) & Mode Sleep Khusus PC Server (10 Menit)**  
  Aplikasi aman di jaringan intranet karena dilindungi layar kunci kode akses setiap tab baru dibuka. Khusus di **PC Server** (deteksi IP lokal / `localhost`), apabila website terbuka tanpa aktivitas selama **10 menit**, aplikasi otomatis memasuki **Mode Sleep** ala macOS Lock Screen berlatar kaca blur lembut (mengunci tampilan, menjeda polling latar belakang, dan meminta konfirmasi **sandi / kode akses** kembali saat akan digunakan — tersedia juga tombol cepat **💤 Sleep 10m** di kanan atas). PC klien di jaringan **hanya** menampilkan fitur catatan & deteksi perangkat klien tanpa tombol **Sleep**, **Export Rekap**, **Import CSV**, **Export**, maupun tab administrasi server (**Manual Book** klien difokuskan pada deteksi otomatis & pengisian data tanpa bagian mulai-cepat server). *(Hubungi **Team IT** untuk mendapatkan kode akses.)*
- ⚡ **Deteksi Perangkat Otomatis & Cepat (Server & Client) + Copy-Paste PowerShell (Windows 7 – Windows 11)**  
  Saat halaman dibuka atau tombol **`⌕ Deteksi spesifikasi PC ini`** diklik di **PC Server** maupun **PC Klien**, spesifikasi langsung terdeteksi otomatis (**Nama PC**, **Merk/Model**, **CPU**, **RAM + DDR**, **Hardisk/SSD**, **Monitor**, **Printer Kabel**, **Scanner**) dan tampil sebagai ringkasan chip di hero serta otomatis masuk ke formulir. Kapasitas **Hardisk/SSD** (`~111 GB`, `~238 GB`, `~465 GB`, `~931 GB`, dst.) otomatis dikonversi ke ukuran komersial **`Merk (Size)`**. Untuk PC klien workgroup tanpa WinRM/WMI, cukup salin 1 baris perintah **PowerShell** dari **Manual Book** (tanpa download `.bat`, bebas proxy stall & `Expect100Continue`) — hasil deteksi langsung masuk otomatis dalam hitungan detik!
- 🏥 **Daftar Gedung & Ruangan Lengkap + Tahun Inventaris Bebas**  
  Mendukung seluruh area rumah sakit/kantor, termasuk **KIDANG MAS** & **MALGOVA** (`GINCU 2–4`, `NICU`, `ICU 1`, `ICU 2`, dll.) pada **RUANG RAWAT INAP**, **IGD VK** & **MCU** pada **POLIKLINIK**, **KESLING** & **K3RS** pada **UNIT**, **KASIR MCU** pada **KASIR**, serta **MJKN & LANSIA** pada **PENDAFTARAN**. **Tahun inventaris** tidak dibatasi rentang tahun tertentu, cukup menggunakan format **4 digit angka** (mis. `2026`). Formulir **Tambah / Edit data** juga dirancang anti-tertutup tidak sengaja *(hanya tertutup lewat tombol **`×`** / **Batal**)* sehingga isian tidak hilang jika terklik di luar kotak atau menekan `Esc`.
- 📊 **Rekap Ruangan Interaktif**  
  Jumlah PC, Monitor, Printer, dan Scanner otomatis dijumlahkan per gedung & ruangan dengan total keseluruhan di bagian bawah tabel, kolom pencarian cepat, tombol **Export Rekap** (**CSV**, **PDF**, **Word `.docx`**), serta **klik baris ruangan** untuk langsung memfilter daftar perangkat!
- 🏢 **Proporsi Kesehatan PC, Filter Gedung & Kondisi Interaktif**  
  Grafik bar kesehatan PC real-time serta kartu **Total PC**, **Kondisi Baik**, **Perlu Perbaikan (Rusak Ringan)**, dan **Rusak (Rusak Berat)** yang bisa **langsung diklik untuk memfilter data** — lengkap dengan **Filter Chips** aktif dan **1-klik Reset Filter**.
- 👁️ **Detail Aset, Sorting & Pilihan Baris per Halaman**  
  Klik nama lokasi atau ikon **👁** untuk melihat kartu detail lengkap perangkat, klik judul kolom (**No**, **Lokasi**, **Kondisi**) untuk mengurutkan data, serta tampilan default **5 data per halaman** (sisanya pada tab halaman berikutnya; dapat diubah ke **5 / 10 / 25 / 50**).
- 🔎 **Spotlight Search Shortcut & Notifikasi Sync**  
  Tekan **`Ctrl + K`** (atau **`/`**) kapan saja untuk langsung fokus ke kolom pencarian, klik **⟳ Sync** di kanan atas untuk menyinkronkan ulang data dengan notifikasi status langsung, dan tekan **`Esc`** untuk menutup modal detail, QR Code, ekspor, progres impor, atau Manual Book *(kecuali formulir input yang dikunci agar hanya tertutup lewat **`×`** / **Batal**)*.
- 🏷️ **QR Code & Cetak Label**  
  Generate QR Code untuk tiap unit perangkat, unduh sebagai PNG, atau langsung cetak label stiker.
- 📥 **Import CSV Anti-Duplikat & Multi-Format Export (Khusus PC Server)**  
  Khusus di **PC Server**: tombol **Export Rekap**, **↑ Import CSV** *(aman, popup persentase progres ala macOS tanpa menimpa data lama, dan otomatis memberitahu jika datanya sudah sama semua)*, serta **Export** (**CSV**, **PDF**, **Word `.docx`**) tersedia langsung — sementara pada PC klien tombol-tombol ini otomatis disembunyikan.
- 🖨️ **Deteksi Printer Kabel & Scanner Otomatis**  
  Hanya printer aktif yang **tersambung langsung lewat kabel** (USB/LPT/COM — printer sharing/jaringan maupun virtual PDF/XPS/Fax tidak ditampilkan) dan scanner aktif yang terdeteksi; perangkat multifungsi yang merk/model printer & scanner-nya sama cukup ditampilkan pada **Printer** saja (tidak diduplikasi ke Scanner). Saat **＋ Tambah data**, bagian **Ada printer?** dan **Ada scanner?** selalu tetap tampil: jika terdeteksi, otomatis disetel ke **Ya** dengan jumlah & model terisi otomatis; jika tidak terdeteksi, otomatis disetel ke **Tidak** dan tetap dapat diubah manual kapan saja. Tahun inventaris & kondisi tetap diisi manual.
- 📄 **Format Printer & Scanner di CSV/PDF/Word**  
  Hasil ekspor kini menampilkan `Printer 1: EPSON L3210 · Tahun 2024 · Kondisi Baik` (kolom **Printer** & **Scanner** tunggal di CSV; Import CSV tetap membaca format ini maupun format kolom lama).
- 🚀 **Super Ringan, Multi-Klien & Fast Sync**  
  Server mendukung koneksi paralel (`RunspacePool` 2–8 thread dengan pembersihan idle otomatis), penulisan header + body HTTP dalam satu paket (`NoDelay` + coalesced buffer), pembacaan HTTP *chunked buffer*, `/favicon.ico` & `/api/specs?mode=fast` tanpa error log, pembacaan/penulisan CSV cepat (`TextFieldParser` + `StringBuilder`), serialisasi JSON cepat (`JavaScriptSerializer`), pre-warm cache spesifikasi server, kompresi **Gzip**, **ETag + `304 Not Modified`**, tombol pill **Server aktif** 1-klik salin URL, segmented control & traffic lights ala macOS pada seluruh modal, serta rendering GPU/DOM super ringan (`backdrop-filter` khusus lapisan mengambang, `content-visibility`, dedupe cache snapshot, dan cache elemen filter/sort) agar mulus dibuka dari server maupun klien!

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

### 🛌 Mode Sleep Otomatis PC Server (10 Menit)
- Fitur **Mode Sleep** berjalan otomatis **khusus di komputer server** (`localhost` / IP lokal komputer server).
- Jika halaman web terbuka di PC server tanpa aktivitas selama **10 menit**, tampilan otomatis terkunci ke layar **Mode Sleep** ala macOS Lock Screen dan sinkronisasi latar belakang dijeda agar lebih hemat daya & aman.
- Saat akan dipakai kembali, pengguna cukup memasukkan **sandi / kode akses** pada layar konfirmasi untuk melanjutkan sesi sebelumnya (Anda juga dapat menekan **💤 Sleep 10m** di kanan atas untuk mengunci seketika).

---

## 🌐 Cara Akses & Deteksi Spesifikasi dari Komputer Lain

1. Pastikan komputer server sedang menjalankan `start-inventaris.bat`.
2. Hubungkan PC/laptop/HP ke jaringan LAN atau Wi-Fi kantor yang sama.
3. Buka Chrome / Edge / Safari / Firefox, lalu ketik alamat IP server *(atau klik pill **Server aktif** di kanan atas PC Server untuk menyalin URL langsung)*:
   ```text
   http://<IP-KOMPUTER-SERVER>:8765/
   ```
   *(atau `http://<NAMA-KOMPUTER-SERVER>:8765/`)*
4. Masukkan kode akses dari **Team IT**, dan aplikasi siap dipakai bersama secara real-time tanpa mode sleep! ✨

### ⚡ Tips Deteksi PC Client Lengkap (Support Windows 7 – Windows 11)
- Jika jaringan sudah mengizinkan remote WinRM/WMI, spesifikasi PC client (termasuk printer kabel & scanner) langsung terbaca otomatis saat halaman dibuka.
- Jika belum aktif (PC workgroup biasa, **Windows 7 hingga Windows 11**), panel **Deteksi lengkap PC Klien** langsung muncul otomatis di bagian atas halaman dan di dalam formulir **Tambah data** (dan otomatis hilang setelah lengkap), atau bisa juga disalin dari **▤ Manual Book**:
  1. Klik **Salin Perintah PowerShell**.
  2. Tempel di **Win + R** atau **PowerShell** (atau **CMD**) lalu tekan **Enter**:
     ```text
     powershell -w hidden -nop -ep bypass -c "[Net.WebRequest]::DefaultWebProxy=[Net.GlobalProxySelection]::GetEmptyWebProxy();(New-Object Net.WebClient).DownloadString('http://<IP-KOMPUTER-SERVER>:8765/api/scan')|iex"
     ```
  3. Kembali ke browser — spesifikasi lengkap (Nama PC, Merk, Processor, RAM DDR, Storage, Monitor, Printer Kabel, Scanner) langsung masuk & mengisi formulir otomatis dalam hitungan detik! 🚀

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
| Komputer lain tidak bisa akses server | Pastikan satu jaringan LAN/Wi-Fi, klik pill **Server aktif** di topbar untuk menyalin URL lengkap server, dan izinkan TCP `8765` di Windows Firewall server. |
| Gagal simpan ke database CSV | Tutup file `database\datainventarisit2026.csv` jika sedang dibuka atau dikunci oleh Excel/aplikasi lain, lalu coba simpan lagi. |
| Deteksi PC klien belum lengkap | Jalankan perintah satu baris dari **▤ Manual Book** (Mulai Cepat & Deteksi Otomatis) di CMD/PowerShell PC klien, lalu klik ulang **Deteksi spesifikasi PC ini**. |
| Lupa kode akses | Hubungi **Team IT** untuk mendapatkan kode akses. 😉 |

---

## 💙 Credits

*From wild ideas to working solutions — crafted with ♥ by **IT TEAM** · 2026*  
Dibuat oleh **Lukman Hakim, S.Tr.Kom.**

🚀 *Keep Learning, Keep Growing, and Keep Innovating!*
