
# 💻 APLIKASI PENCATATAN INVENTARIS TIM IT

👋 **Halo, teman-teman! Selamat datang!**

Kenalan dulu yuk dengan **Aplikasi Pencatatan Inventaris Tim IT**! 😎

Aplikasi ini dibuat untuk membantu pekerjaan Tim IT supaya urusan pendataan barang jadi lebih praktis, rapi, dan nggak ribet.

Mulai dari komputer, monitor, printer, scanner, sampai kondisi dan lokasi barang, semuanya bisa dicatat dalam satu aplikasi.

Jadi, nggak perlu lagi repot mencari data satu per satu di catatan atau file yang berbeda. Semuanya bisa dikelola dari satu tempat. 😉

✨ **Satu aplikasi, semua inventaris jadi lebih terorganisir!**

---

## 📥 DOWNLOAD APLIKASI

Mau langsung mencoba aplikasinya? Gas, bro! 🚀

### ⬇️ DOWNLOAD APLIKASI INVENTARIS

[📦 KLIK DI SINI UNTUK DOWNLOAD APLIKASI](https://github.com/Lukman08/pencatataninventaris/archive/refs/heads/master.zip?utm_source=chatgpt.com)

**Cara download-nya gampang banget:**

1. 📥 Klik tombol download di atas.
2. Tunggu sampai file selesai diunduh.
3. Buka folder **Downloads** di komputer.
4. Cari file ZIP yang sudah diunduh.
5. Klik kanan file ZIP, lalu pilih **Extract All** atau **Ekstrak Semua**.
6. Buka folder hasil ekstrak.
7. Selesai! Sekarang tinggal ikuti petunjuk penggunaan di bawah ini. 🎉

💡 **Tips:** Simpan folder aplikasi di tempat yang mudah ditemukan supaya nanti nggak kesulitan saat ingin menjalankannya.

📦 Nama file yang diinginkan: `apppencatatinventaris.zip`.

*Catatan: GitHub menggunakan nama arsip bawaan berdasarkan repository dan branch. Jika ingin nama file unduhan persis `apppencatatinventaris.zip`, file ZIP perlu diunggah melalui GitHub Releases.*

---

## ✨ APA SAJA YANG BISA DILAKUKAN?

Banyak hal yang bisa kamu kelola lewat aplikasi ini. Yuk, intip fiturnya!

- 🏢 **Data Gedung dan Ruangan**  
  Mencatat lokasi gedung dan ruangan tempat perangkat berada.

- 🖥️ **Data Komputer**  
  Mengelola informasi komputer yang digunakan.

- 🖥️ **Data Monitor**  
  Mencatat monitor yang tersedia di setiap ruangan.

- 🖨️ **Data Printer**  
  Mengelola data printer agar lebih mudah dipantau.

- 📠 **Data Scanner**  
  Mencatat perangkat scanner yang tersedia.

- 🔧 **Kondisi Perangkat**  
  Memantau kondisi barang, apakah masih bagus, rusak, atau perlu diperbaiki.

- 📝 **Catatan Tambahan**  
  Menambahkan informasi penting pada setiap barang.

- 📊 **Rekap Inventaris**  
  Melihat jumlah perangkat berdasarkan gedung dan ruangan.

- 🔍 **Pencarian Data**  
  Mencari barang dengan lebih cepat tanpa harus mengecek satu per satu.

- 📥 **Ekspor Data**  
  Mengunduh data inventaris untuk kebutuhan laporan.

- 🌐 **Akses Bersama**  
  Aplikasi bisa digunakan dari beberapa komputer yang terhubung ke jaringan.

- 📦 **Download Client**  
  Tersedia aplikasi tambahan untuk komputer pengguna.

---

## 🛠️ APA SAJA YANG PERLU DISIAPKAN?

Tenang, nggak banyak kok! Sebelum mulai, siapkan beberapa hal berikut:

1. 💻 **Komputer Utama**  
   Satu komputer Windows yang akan menjadi tempat menjalankan aplikasi dan menyimpan data.

2. 📊 **File Excel**  
   File Excel untuk menyimpan seluruh data inventaris.

3. 🌐 **Jaringan LAN atau Wi-Fi**  
   Komputer utama dan komputer pengguna harus saling terhubung melalui jaringan yang dapat berkomunikasi.

4. 🔥 **Windows Firewall**  
   Pastikan port `8765` diizinkan untuk jaringan kantor yang dipercaya.

💡 Kabar baiknya, aplikasi ini tidak membutuhkan Node.js atau instalasi program tambahan lainnya. Jadi, lebih simpel!

---

## 📊 1. SIAPKAN DATABASE EXCEL

Database itu sederhananya tempat menyimpan semua data inventaris.

Aplikasi ini menggunakan file Excel dengan nama:

`datainventarisit2026.xlsx`

📁 Letakkan file tersebut di dalam folder:

```text
database\datainventarisit2026.xlsx
```

**Cara menyiapkannya:**

1. Buka folder aplikasi.
2. Cari folder bernama `database`.
3. Siapkan file Excel sesuai format aplikasi.
4. Masukkan file Excel ke folder tersebut.
5. Pastikan nama file sudah benar.

⚠️ **Penting, ya!**

- File Excel harus tersedia sebelum aplikasi dijalankan.
- Aplikasi tidak membuat file Excel secara otomatis.
- Jangan sembarangan mengubah susunan tabel Excel.
- Sebaiknya buat salinan file sebagai cadangan data.

---

## 🚀 2. CARA MENJALANKAN APLIKASI

Bagian ini dilakukan di komputer utama atau komputer server.

Ikuti langkah-langkah berikut:

**Langkah 1.** 💻 Nyalakan komputer utama.

**Langkah 2.** 📂 Buka folder Aplikasi Pencatatan Inventaris Tim IT.

**Langkah 3.** 📊 Pastikan file Excel sudah tersedia di folder `database`.

**Langkah 4.** ▶️ Cari file berikut:

```text
start-inventaris.bat
```

Klik dua kali file tersebut.

**Langkah 5.** ⏳ Tunggu beberapa saat sampai aplikasi berjalan.

**Langkah 6.** 🌐 Buka browser seperti Google Chrome atau Microsoft Edge jika belum terbuka secara otomatis.

**Langkah 7.** Masukkan alamat berikut jika ingin membuka aplikasi dari komputer utama:

```text
http://localhost:8765/
```

🎉 Jika halaman aplikasi sudah terbuka, berarti aplikasi berhasil dijalankan!

### 🛑 CARA MENGHENTIKAN APLIKASI

Kalau sudah selesai digunakan, kamu bisa menghentikan aplikasi dengan cara:

1. Buka folder aplikasi.
2. Cari file:

```text
end-inventaris.bat
```

3. Klik dua kali file tersebut.

Selesai! Server akan dihentikan.

⚠️ Jangan menghentikan server jika masih ada komputer lain yang sedang menggunakan aplikasi.

---

## 🌐 3. CARA MEMBUKA APLIKASI DARI KOMPUTER LAIN

Nah, ini salah satu fitur yang menarik! 😎

Aplikasi tidak hanya bisa dibuka dari komputer utama. Komputer lain juga bisa mengaksesnya selama terhubung ke jaringan yang sama atau jaringan yang dapat menjangkau komputer utama.

**Contohnya:**

- 💻 Komputer utama menyimpan data.
- 🖥️ Komputer bagian IT membuka aplikasi.
- 🖥️ Komputer bagian administrasi juga bisa mengaksesnya.
- 🖥️ Komputer lainnya bisa ikut menggunakan aplikasi.

**Cara mengaksesnya:**

1. Pastikan komputer utama sudah menjalankan aplikasi.
2. Hubungkan komputer pengguna ke jaringan kantor.
3. Buka Google Chrome atau Microsoft Edge.
4. Masukkan alamat IP komputer utama.

Contoh alamat:

```text
http://192.168.1.10:8765/
```

5. Tekan Enter.
6. Tunggu sampai aplikasi terbuka.

🎉 Nah, sekarang aplikasi sudah bisa digunakan dari komputer tersebut!

💡 Alamat IP di atas hanya contoh. Gunakan alamat IP yang muncul pada komputer utama.

**Catatan:** Semua komputer akan menggunakan data inventaris yang sama dari komputer utama.

---

## 📦 4. DOWNLOAD APLIKASI CLIENT

Selain menggunakan browser, tersedia juga aplikasi tambahan untuk komputer pengguna.

Untuk mengunduhnya:

1. Buka aplikasi melalui browser.
2. Masuk ke menu **Manual Book**.
3. Cari tombol **Download Client (.zip)**.
4. Klik tombol tersebut.
5. Tunggu sampai file selesai diunduh.
6. Ekstrak file ZIP.
7. Pilih aplikasi yang ingin digunakan.

Ada dua pilihan client:

### 🌐 A. CLIENT WEB

Untuk menggunakan aplikasi melalui browser, jalankan file:

```text
client-web\INVENTARIS_WEB_CLIENT.bat
```

Cocok buat kamu yang lebih nyaman menggunakan browser.

### 🖥️ B. CLIENT DESKTOP

Untuk menggunakan aplikasi dalam bentuk jendela program Windows, jalankan file:

```text
client-desktop\INVENTARIS_CLIENT.bat
```

Cocok buat kamu yang lebih suka aplikasi dengan tampilan seperti program komputer biasa.

💡 **Apa bedanya?**

Client Web dibuka melalui browser, sedangkan Client Desktop dibuka seperti aplikasi Windows. Keduanya tetap terhubung ke data yang tersimpan di komputer utama.

---

## 🔐 5. TIPS AGAR APLIKASI TETAP AMAN

Supaya aplikasi berjalan lancar dan data tetap terjaga, ada beberapa hal yang perlu diperhatikan:

- 💻 Pastikan komputer utama tetap menyala saat aplikasi digunakan.
- 🌐 Jaga koneksi jaringan agar tidak terputus.
- 📊 Jangan menghapus file Excel database.
- 💾 Biasakan membuat salinan data secara berkala.
- 🔒 Gunakan aplikasi hanya pada jaringan kantor yang dipercaya.
- ⚠️ Aplikasi belum dilengkapi fitur login atau kata sandi.
- 🚫 Jangan membuka akses aplikasi ke internet publik.

Ingat, data inventaris itu penting. Jadi, jangan lupa backup secara berkala, ya! 😉

---

## 📁 6. SUSUNAN FOLDER APLIKASI

Biar nggak bingung, berikut susunan folder dan file di dalam aplikasi:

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

**Penjelasan singkatnya:**

- 📁 `client` : Tempat aplikasi untuk komputer pengguna.
- 📁 `client-desktop` : Aplikasi versi desktop Windows.
- 📁 `client-web` : Aplikasi versi browser.
- 📁 `database` : Tempat menyimpan data Excel.
- 📄 `index.html` : Tampilan utama aplikasi.
- 📄 `server.ps1` : Program untuk menjalankan aplikasi.
- ▶️ `start-inventaris.bat` : Untuk menjalankan aplikasi.
- 🛑 `end-inventaris.bat` : Untuk menghentikan aplikasi.

---

## ❓ 7. KALAU ADA MASALAH, GIMANA?

Santai, jangan panik dulu! 😁

Berikut beberapa masalah yang mungkin terjadi dan cara mengatasinya:

| Masalah | Solusi |
|---|---|
| Aplikasi tidak terbuka | Pastikan file `start-inventaris.bat` sudah dijalankan. |
| Data tidak muncul | Periksa file Excel di folder `database`. |
| Komputer lain tidak bisa masuk | Periksa jaringan dan Windows Firewall. |
| Data tidak bisa disimpan | Pastikan server di komputer utama masih berjalan. |
| Client tidak terhubung | Periksa alamat IP komputer utama. |
| Aplikasi tiba-tiba terputus | Periksa koneksi jaringan dan komputer utama. |

💡 Kalau masih mengalami kendala, jangan ragu untuk meminta bantuan Tim IT.

---

## ❤️ PENUTUP

Terima kasih sudah mampir dan menggunakan **Aplikasi Pencatatan Inventaris Tim IT**!

Aplikasi ini dibuat dengan sepenuh hati oleh:

### 👨‍💻 Lukman Hakim, S.Tr.Kom.

Dibuat dengan cinta, semangat belajar, dan keinginan untuk menghadirkan teknologi yang bermanfaat. ✨

Semoga aplikasi ini bisa membantu pekerjaan menjadi lebih mudah, data lebih tertata, dan pengelolaan inventaris semakin praktis.

🚀 **Keep Learning, Keep Growing, and Keep Innovating!**

💙 Salam hangat, salam teknologi!
