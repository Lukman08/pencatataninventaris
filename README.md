# 💻 APLIKASI INVENTARIS TIM IT

Selamat datang di **Aplikasi Inventaris Tim IT!** 👋

Aplikasi ini dibuat untuk membantu Tim IT dalam mencatat dan mengelola data perangkat komputer dan perlengkapan IT lainnya dengan lebih mudah, cepat, dan rapi. 📊

Melalui aplikasi ini, pengguna dapat melihat data perangkat, mengetahui lokasi perangkat, memeriksa kondisi barang, serta mencari informasi inventaris tanpa harus membuka dan memeriksa file Excel secara manual.

💡 **Cukup buka aplikasi melalui browser, semua data inventaris dapat dikelola dalam satu tempat!**

---

## ✨ Apa Saja yang Bisa Dilakukan?

Berikut beberapa fitur yang tersedia di dalam aplikasi:

- 🏢 **Data Gedung dan Ruangan**  
  Mencatat nama gedung dan ruangan tempat perangkat berada.

- 🖥️ **Data Komputer dan Monitor**  
  Mencatat perangkat komputer dan monitor yang digunakan.

- 🖨️ **Data Printer dan Scanner**  
  Mendata printer dan scanner beserta lokasi penempatannya.

- 🔧 **Kondisi Perangkat**  
  Mengetahui apakah perangkat dalam kondisi baik, rusak, atau membutuhkan perbaikan.

- 📝 **Catatan Perangkat**  
  Menambahkan informasi penting mengenai masing-masing perangkat.

- 📊 **Rekap Inventaris**  
  Melihat jumlah perangkat berdasarkan gedung dan ruangan secara otomatis.

- 🔍 **Pencarian Data**  
  Memudahkan pengguna menemukan perangkat yang ingin dicari.

- 📥 **Ekspor Data**  
  Mengunduh data inventaris untuk keperluan laporan atau dokumentasi.

- 📦 **Download Aplikasi Client**  
  Mengunduh aplikasi tambahan untuk digunakan pada komputer lain.

- 🌐 **Deteksi IP Server Otomatis**  
  Aplikasi membantu menemukan alamat komputer server agar bisa diakses oleh komputer lain.

---

## 🛠️ Apa yang Harus Disiapkan?

Sebelum menggunakan aplikasi, siapkan beberapa hal berikut:

1. 💻 **Komputer Server**  
   Satu komputer Windows yang akan menjadi tempat penyimpanan data sekaligus menjalankan aplikasi.

2. 📊 **File Database Excel**  
   File Excel yang berisi data inventaris perangkat.

3. 🌐 **Koneksi Jaringan**  
   Komputer server dan komputer pengguna harus terhubung melalui jaringan yang dapat saling berkomunikasi, misalnya Wi-Fi atau LAN kantor.

4. 🔥 **Windows Firewall**  
   Pastikan koneksi melalui port `8765` diizinkan pada jaringan privat agar komputer lain dapat mengakses aplikasi.

ℹ️ Tidak perlu menginstal Node.js atau program tambahan lainnya. Aplikasi sudah menggunakan PowerShell, HTML, CSS, dan JavaScript yang tersedia dalam paket aplikasi.

---

## 📊 1. Menyiapkan File Database

Database adalah tempat penyimpanan seluruh data inventaris yang digunakan aplikasi.

Aplikasi membutuhkan file Excel dengan nama:

`datainventarisit2026.xlsx`

📁 Letakkan file tersebut di dalam folder:

```text
database\datainventarisit2026.xlsx
```

Langkah-langkahnya:

1. 📂 Buka folder aplikasi.
2. 📁 Cari atau buat folder bernama `database`.
3. 📊 Siapkan file Excel inventaris yang sesuai dengan format aplikasi.
4. 📥 Masukkan file Excel ke dalam folder `database`.
5. ✅ Pastikan nama file sudah benar.

⚠️ **Perhatian:**
- File Excel harus tersedia sebelum server dijalankan.
- Aplikasi tidak membuat database Excel secara otomatis.
- Jangan sembarangan mengubah struktur workbook karena dapat memengaruhi aplikasi.
- Sebaiknya buat salinan file Excel sebagai cadangan sebelum digunakan.

---

## 🚀 2. Cara Menjalankan Aplikasi (Komputer Server)

Komputer server adalah komputer utama yang menyimpan data dan menjalankan aplikasi.

Ikuti langkah berikut:

**Langkah 1.** 💻 Nyalakan komputer yang akan digunakan sebagai server.

**Langkah 2.** 📂 Buka folder aplikasi inventaris.

**Langkah 3.** 📊 Pastikan file database Excel sudah tersedia.

**Langkah 4.** ▶️ Klik dua kali file berikut:

```text
start-inventaris.bat
```

**Langkah 5.** 🌐 Tunggu beberapa saat sampai aplikasi terbuka secara otomatis di browser.

**Langkah 6.** 📡 Perhatikan alamat aplikasi yang muncul pada browser. Alamat tersebut nantinya digunakan oleh komputer lain.

Contoh alamat aplikasi:

```text
http://192.168.1.10:8765/
```

💡 Angka IP di atas hanya contoh. Setiap komputer server bisa memiliki alamat IP yang berbeda.

### 🛑 Cara Menghentikan Server

Jika aplikasi sudah tidak digunakan, buka folder aplikasi kemudian klik dua kali:

```text
end-inventaris.bat
```

⚠️ Selama komputer lain masih menggunakan aplikasi, sebaiknya jangan menghentikan server.

---

## 🖥️ 3. Cara Mengakses Aplikasi dari Komputer Lain

Aplikasi dapat digunakan oleh beberapa komputer selama komputer tersebut dapat terhubung ke server.

Contohnya:
- 💻 Komputer 1 sebagai server.
- 🖥️ Komputer 2 sebagai pengguna.
- 🖥️ Komputer 3 sebagai pengguna.
- 🖥️ Komputer 4 sebagai pengguna.

Semua komputer pengguna akan mengakses data yang sama melalui komputer server.

**Cara mengaksesnya:**

1. 🌐 Pastikan komputer server sudah menjalankan aplikasi.
2. 💻 Nyalakan komputer yang ingin digunakan.
3. 🌐 Buka Google Chrome, Microsoft Edge, atau browser lainnya.
4. 🔗 Ketik alamat IP server pada kolom alamat browser.

Contoh:

```text
http://192.168.1.10:8765/
```

5. ✅ Tekan Enter.
6. 🎉 Aplikasi inventaris siap digunakan!

💡 Dengan cara ini, pengguna tidak perlu menyimpan database Excel di setiap komputer. Semua data tetap tersimpan di komputer server.

---

## 📦 4. Cara Mengunduh Aplikasi Client

Selain menggunakan browser, aplikasi juga menyediakan paket Client yang dapat diunduh langsung.

**Langkah-langkahnya:**

1. 🌐 Buka aplikasi inventaris melalui browser.
2. 📖 Pilih menu **Manual Book**.
3. 📥 Klik tombol **Download Client (.zip)**.
4. 📂 Buka file ZIP yang sudah diunduh.
5. 📦 Ekstrak file ZIP ke folder komputer.
6. ▶️ Pilih aplikasi Client yang ingin digunakan.

### 🌐 A. Client Web

Untuk menjalankan aplikasi melalui browser sekaligus mendeteksi informasi komputer lokal, buka file:

```text
client-web\INVENTARIS_WEB_CLIENT.bat
```

Kelebihan:
- 🌍 Dibuka melalui browser.
- 💻 Dapat mendeteksi spesifikasi komputer.
- 📡 Terhubung dengan server inventaris.

### 🖥️ B. Client Desktop

Untuk menggunakan aplikasi dalam bentuk jendela program Windows, buka file:

```text
client-desktop\INVENTARIS_CLIENT.bat
```

Kelebihan:
- 🪟 Tampilan aplikasi desktop Windows.
- 📝 Menggunakan formulir untuk mengelola data.
- 📡 Data tetap dibaca dan disimpan melalui server.

💡 **Apa perbedaannya?**

Client Web menggunakan browser, sedangkan Client Desktop menggunakan tampilan aplikasi tersendiri. Keduanya tetap menggunakan data yang tersimpan di komputer server.

---

## 🔐 5. Hal yang Perlu Diperhatikan

Agar aplikasi berjalan dengan lancar dan data tetap aman, perhatikan beberapa hal berikut:

- 💻 Komputer server harus tetap menyala selama aplikasi digunakan.
- 🌐 Pastikan jaringan antara server dan komputer pengguna tidak terputus.
- 📊 Jangan menghapus atau memindahkan file database Excel saat aplikasi sedang digunakan.
- 💾 Lakukan pencadangan database secara berkala.
- 🔒 Gunakan aplikasi hanya pada jaringan kantor yang terpercaya.
- ⚠️ Aplikasi belum memiliki fitur login atau pembatasan hak akses pengguna.
- 🚫 Jangan membuka akses aplikasi secara langsung ke internet publik.

---

## 📁 6. Susunan Folder Aplikasi

Berikut susunan file utama yang terdapat di dalam aplikasi:

```text
.
|-- client\
|   |-- client-desktop\
|   |-- client-web\
|   |-- deteksi-pc.ps1
|   `-- MANUAL_BOOK_CLIENT.txt
|
|-- database\
|   `-- datainventarisit2026.xlsx
|
|-- index.html
|-- server.ps1
|-- start-inventaris.bat
`-- end-inventaris.bat
```

Keterangan:

- 📁 `client` : Berisi aplikasi tambahan untuk komputer pengguna.
- 📁 `client-desktop` : Aplikasi inventaris versi desktop Windows.
- 📁 `client-web` : Aplikasi inventaris versi browser.
- 📁 `database` : Tempat penyimpanan file Excel inventaris.
- 📄 `index.html` : Tampilan utama aplikasi.
- 📄 `server.ps1` : Program yang menjalankan server dan mengelola data.
- ▶️ `start-inventaris.bat` : Untuk menjalankan aplikasi.
- 🛑 `end-inventaris.bat` : Untuk menghentikan aplikasi.

---

## ❓ 7. Jika Aplikasi Tidak Bisa Dibuka

Jangan panik! 😊 Coba periksa beberapa hal berikut:

| Permasalahan | Solusi |
|---|---|
| Aplikasi tidak terbuka | Periksa apakah `start-inventaris.bat` sudah dijalankan. |
| Data tidak muncul | Periksa keberadaan file database Excel. |
| Komputer lain tidak bisa mengakses aplikasi | Periksa jaringan dan Windows Firewall. |
| Aplikasi tidak bisa menyimpan data | Periksa koneksi ke server dan kondisi database. |
| Client tidak terhubung | Pastikan alamat IP server yang digunakan sudah benar. |

💡 Jika masih mengalami kendala, hubungi Tim IT untuk mendapatkan bantuan.

---

## ❤️ SALAM HANGAT

Aplikasi ini dibuat dengan sepenuh hati oleh

### 👨‍💻 Lukman Hakim, S.Tr.Kom.

✨ Dengan cinta, dedikasi, dan semangat untuk menghadirkan solusi teknologi yang bermanfaat.

🚀 **Salam hangat, salam teknologi!**

💙 Semoga aplikasi ini dapat membantu pekerjaan Tim IT menjadi lebih mudah, cepat, tertata, dan efisien.

**Terima kasih telah menggunakan Aplikasi Inventaris Tim IT!** 🙏
