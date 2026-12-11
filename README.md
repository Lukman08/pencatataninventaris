# 💻 Inventaris Tim IT — Catatan Aset Versi Web

Halo, bestie IT! 👋✨  
Selamat datang di **Aplikasi Pencatatan Inventaris Tim IT** — web app ringan bergaya **macOS Liquid Glass** (nuansa **Orange & Biru** yang clean & cozy) buat nyatet, mantau, dan ngerapiin semua aset perangkat kantor dari satu tempat.

Nggak perlu install macem-macem, nggak perlu download file client tambahan lagi — **tinggal buka di browser, masukin kode akses, beres!** 🚀

---

## 📦 Download Aplikasi di Sini

Ambil langsung versi terbaru dari repository resmi [`Lukman08/pencatataninventaris`](https://github.com/Lukman08/pencatataninventaris.git):

- 🌐 **Download Langsung (Browser):**  
  👉 **[Download Aplikasi — `pencatatinventaris.zip`](https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip)**  
  *(Jika browser menyimpan sebagai `pencatataninventaris-master.zip`, cukup ekstrak atau ubah namanya menjadi `pencatatinventaris.zip`.)*

- ⚡ **Download Otomatis Langsung Jadi `pencatatinventaris.zip` (PowerShell / CMD):**
  ```powershell
  powershell -nop -c "iwr https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip -OutFile pencatatinventaris.zip"
  ```
  atau via `curl`:
  ```bash
  curl -L -o pencatatinventaris.zip https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip
  ```

- 🧑‍💻 **Via Git Clone:**
  ```bash
  git clone https://github.com/Lukman08/pencatataninventaris.git
  ```

---

## ✨ Vibe & Fitur Utama

- 🪟 **macOS Glass UI + Bottom Dock**  
  Tampilan kaca frosted yang ringan & smooth, lengkap dengan macOS Dock di bawah (`01 Home`, `02 Rekap ruangan`, `03 Ringkasan kondisi`, `04 Data inventaris`) biar pindah section tinggal klik.
- 🔐 **Access Gate (Kode Akses)**  
  Aplikasi aman di jaringan intranet karena dilindungi layar kunci kode akses saat tab baru dibuka. *(Hubungi **Team IT** untuk kode aksesnya, ya!)*
- ⚡ **Deteksi Perangkat Langsung & Lengkap (Windows 7 – Windows 11)**  
  Klik **⌕ Deteksi spesifikasi PC ini** di halaman depan — otomatis kebaca lewat browser/WinRM jaringan. Butuh deteksi lengkap **Nama PC, Merk/Model, Processor, RAM (beserta DDR), Hardisk/SSD, & Monitor (inch)** di PC client Windows 7 hingga Windows 11 tanpa download `.bat`? Tinggal salin 1 baris perintah dari **Manual Book** (`Salin Perintah`) ke **Command Prompt (CMD) / PowerShell**!
- 📊 **Rekap Otomatis per Gedung & Ruangan**  
  Jumlah PC, Monitor, Printer, dan Scanner otomatis ke-rekap rapi per gedung & ruangan, lengkap dengan tombol **Export Rekap** (**CSV**, **PDF**, & **Word `.docx`**).
- 🏢 **Filter Gedung & Ringkasan Kondisi**  
  Cek total PC (`Baik`, `Rusak Ringan`, `Rusak Berat`) dalam sekali lihat. Klik kartu nama gedung buat langsung filter, klik lagi buat reset!
- 🔎 **Spotlight Search Shortcut**  
  Tekan **`Ctrl + K`** (atau **`/`**) kapan aja buat langsung loncat ke kolom pencarian.
- 🏷️ **QR Code & Cetak Label**  
  Generate QR Code untuk tiap unit perangkat, tinggal unduh PNG atau langsung cetak labelnya.
- 📥 **Import & Multi-Format Export**  
  Impor berkas **`.csv`** dengan aman *(hanya data baru yang ditambahkan tanpa me-replace data yang sudah sama)*, serta download laporan kapan aja dalam format **CSV (`.csv`)**, **PDF**, atau **Word (`.docx`)**.
- 🚀 **Super Ringan & Fast Sync**  
  Sudah di-optimize pakai **Gzip compression**, **ETag / 304 cache**, dan sinkronisasi otomatis tiap 10 detik tanpa reload halaman.

---

## 🛠️ Yang Perlu Disiapkan (No Ribet!)

1. 💻 **1 Komputer Server Windows** sebagai host server & penyimpan database CSV.
2. 📊 **Database CSV** di `database\datainventarisit2026.csv` *(bisa langsung dibuka di Excel / Notepad / VS Code)*.
3. 🌐 **Jaringan LAN / Wi-Fi** yang terhubung antar komputer kantor.
4. 🔥 **Windows Firewall** izinkan port TCP `8765` untuk jaringan lokal tepercaya.

> 💡 Nggak butuh Node.js, nggak butuh Python, nggak butuh database server eksternal — pure PowerShell bawaan Windows + browser modern!

---

## 🚀 Cara Menjalankan (Di Komputer Server)

1. Pastikan folder `database` dan file CSV sudah tersedia (otomatis dibuat jika belum ada):
   ```text
   database\datainventarisit2026.csv
   ```
2. Klik dua kali:
   ```text
   start-inventaris.bat
   ```
3. Browser akan terbuka otomatis ke alamat server, misalnya:
   ```text
   http://localhost:8765/
   ```
   atau alamat IP lokal server seperti `http://192.168.x.x:8765/`.

### 🛑 Cara Menghentikan Server
Klik dua kali file:
```text
end-inventaris.bat
```
*(Pastikan nggak ada rekan tim lain yang lagi input data sebelum server dimatikan, ya!)*

---

## 🌐 Cara Akses & Deteksi Spesifikasi dari Komputer Lain

1. Pastikan komputer server sedang menjalankan `start-inventaris.bat`.
2. Hubungkan PC/laptop/HP ke jaringan LAN atau Wi-Fi kantor yang sama.
3. Buka Chrome / Edge / Safari / Firefox, lalu ketik alamat IP server:
   ```text
   http://<IP-KOMPUTER-SERVER>:8765/
   ```
   Contoh: `http://192.168.20.128:8765/`
4. Masukkan kode akses dari **Team IT**, dan aplikasi langsung siap dipakai bareng-bareng secara real-time! ✨

### ⚡ Tips Biar Deteksi PC Client Lengkap (Support Windows 7 – Windows 11)
- Jika jaringan sudah mengizinkan remote WinRM/WMI, semua spesifikasi PC client langsung terisi otomatis saat dibuka.
- Jika belum aktif (PC workgroup biasa, berlaku untuk **Windows 7, 8, 10, sampai Windows 11**), tinggal lakukan 3 langkah kilat ini tanpa download `.bat`:
  1. Buka tombol **▤ Manual Book** di aplikasi, lalu klik **Salin Perintah**.
  2. Buka **Command Prompt (CMD)** atau **PowerShell** di PC client, lalu tempel (**`Ctrl + V`**) dan tekan **Enter** (perintahnya seperti di bawah ini, otomatis menyesuaikan IP server):
     ```text
     powershell -w hidden -nop -ep bypass -c "(New-Object Net.WebClient).DownloadString('http://<IP-KOMPUTER-SERVER>:8765/api/scan')|iex"
     ```
  3. Klik **⌕ Deteksi spesifikasi PC ini** di halaman depan — semua spesifikasi langsung muncul lengkap persis seperti di server! 🚀

---

## 📁 Struktur Folder Sekarang

Simpel dan bersih banget — cuma ini isinya:

```text
.
├── database/
│   └── datainventarisit2026.csv    # Penyimpanan utama data inventaris (CSV, mudah dibuka langsung)
├── index.html                      # Tampilan web all-in-one (HTML, CSS macOS Glass, & JS)
├── server.ps1                      # HTTP server ringan (Gzip + ETag cache + API CSV)
├── start-inventaris.bat            # Menjalankan server (background)
├── start-inventaris.vbs            # Launcher senyap tanpa jendela terminal
├── end-inventaris.bat              # Menghentikan server
├── end-inventaris.ps1              # Script penghenti proses server
└── README.md                       # Panduan ini
```

---

## ❓ Troubleshooting Singkat

| Kendala | Solusi Santai |
|---|---|
| Tampilan lama masih muncul setelah update | Tekan **`Ctrl + F5`** (hard refresh) di browser & restart server (`end-inventaris.bat` -> `start-inventaris.bat`). |
| Komputer lain nggak bisa akses | Cek koneksi LAN/Wi-Fi, pastikan IP benar, dan izinkan port `8765` di Windows Firewall server. |
| Gagal simpan ke database CSV | Tutup dulu file `datainventarisit2026.csv` jika sedang dibuka atau dikunci Excel/aplikasi lain, lalu coba simpan lagi. |
| Lupa kode akses | Langsung colek **Team IT** biar dikasih kodenya. 😉 |

---

## 💙 Credits

*From wild ideas to working solutions — crafted with ♥ by **IT TEAM** · 2026*  
Dibuat oleh **Lukman Hakim, S.Tr.Kom.**

🚀 *Keep Learning, Keep Growing, and Keep Innovating!*
