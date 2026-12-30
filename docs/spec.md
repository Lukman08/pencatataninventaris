# Spesifikasi Teknis & Arsitektur — Inventaris Tim IT (`pencatataninventaris`)

> **Ringkasan Eksekutif:**  
> **Inventaris Tim IT — Catatan Aset** adalah aplikasi web intranet *zero-dependency* untuk pencatatan, pemantauan kondisi, deteksi spesifikasi perangkat keras otomatis, serta pelaporan aset IT (PC, Monitor, Printer kabel, dan Scanner) di lingkungan rumah sakit/kantor berbasis Windows. Seluruh sistem berjalan murni di atas Windows PowerShell bawaan (.NET Framework) tanpa memerlukan Node.js, Python, database server eksternal, atau *build tools*.

| Metadata Proyek | Keterangan |
|---|---|
| **Nama Proyek** | Inventaris Tim IT — Catatan Aset (`pencatataninventaris`) |
| **Platform Target** | Server: Windows 7 / 10 / 11 (PowerShell) · Klien: Browser Modern (Chrome, Edge, Safari, Firefox) |
| **Arsitektur Inti** | PowerShell Multi-Threaded HTTP Server + Single-File SPA (`index.html`) + File CSV UTF-8 BOM |
| **Port Default** | TCP `8765` (otomatis fallback ke `8780`, `8767`, `8768`, `8865`, `8876`, `8965`) |
| **Penyimpanan Utama** | `database/datainventarisit2026.csv` (skema 45 kolom, UTF-8 BOM, tulis atomik) |
| **Pembuat / Kredit** | Lukman Hakim, S.Tr.Kom. — IT TEAM · 2026 |
| **Tanggal Dokumen** | 2026-12-17 |

---

## 1. Ikhtisar Proyek & Stack Teknologi

Aplikasi ini dirancang agar dapat langsung dijalankan pada PC server Windows di jaringan lokal (LAN/Wi-Fi) dan diakses bersama oleh teknisi maupun operator ruangan secara *real-time*.

### 1.1 Stack Teknologi

| Lapisan | Teknologi & Komponen | Detail Implementasi |
|---|---|---|
| **Backend Server** | Windows PowerShell + .NET Framework | `System.Net.Sockets.TcpListener`, `RunspacePool` (2–8 worker), `JavaScriptSerializer`, `Microsoft.VisualBasic.FileIO.TextFieldParser`, `GzipStream`, `System.Management` (WMI/CIM), dan `Microsoft.Win32.Registry`. |
| **Frontend (SPA)** | Single-File Web App (`index.html`) | HTML5, CSS3 (*macOS Liquid Glass* Light & Dark mode), Vanilla JavaScript ES6+, serta pustaka `qrcode-generator` yang tertanam (*embedded*) langsung di dalam `index.html`. |
| **Database** | Flat-File CSV (`datainventarisit2026.csv`) | Format CSV standar RFC-style (UTF-8 BOM, pemisah `,`, akhiran baris CRLF, seluruh sel di-*quote* ganda) yang langsung kompatibel dengan Microsoft Excel. |
| **Lifecycle & Launcher** | Batch + VBScript + PowerShell | `start-inventaris.bat` + `start-inventaris.vbs` (silent background launcher & deteksi duplikat), `end-inventaris.bat` + `end-inventaris.ps1` (penghenti proses server). |
| **Ekspor Dokumen** | Client-Side Pure JS | Generator CSV UTF-8 BOM, HTML Print-to-PDF (A4 Landscape), dan generator file Word `.docx` (OpenXML + CRC-32 + ZIP builder murni JS tanpa pustaka pihak ketiga). |

### 1.2 Struktur Direktori & Inventaris Berkas

```text
pencatataninventaris/
├── database/
│   └── datainventarisit2026.csv   # Database utama aset IT (CSV 45 kolom, UTF-8 BOM)
├── docs/
│   └── spec.md                    # Dokumen spesifikasi teknis & arsitektur ini
├── assets/                        # [LEGACY] Aset statis lama (tidak dimuat oleh index.html saat ini)
│   ├── app.js                     # Skrip frontend versi terdahulu (1.588 baris)
│   ├── styles.css                 # Stylesheet versi terdahulu (443 baris)
│   └── qrcode.min.js              # Pustaka QRCode standalone
├── index.html                     # Aplikasi web all-in-one aktif (5.978 baris, ~335 KB)
├── server.ps1                     # HTTP Server paralel, REST API, & detektor hardware (2.541 baris)
├── start-inventaris.bat           # Entry point untuk menjalankan server secara senyap
├── start-inventaris.vbs           # Launcher pintar (cek instance aktif, port fallback, error dialog)
├── end-inventaris.bat             # Entry point untuk menghentikan server
├── end-inventaris.ps1             # Penghenti proses server (CIM / WMI / netstat fallback)
└── README.md                      # Panduan pengguna & administrator
```

> [!NOTE]
> **Status Direktori `assets/` (Legacy):**  
> `server.ps1` masih menyediakan rute statis `GET /assets/*` melalui fungsi `Resolve-AssetFilePath` dan `Get-AssetCacheEntry`. Namun pada implementasi aktif saat ini, [`index.html`](file:///d:/1.%20Data%20C/Downloads/Documents/pencatataninventaris/index.html) telah menyatukan seluruh CSS (~947 baris), `qrcode-generator` inline, dan logika aplikasi JS (~4.357 baris) ke dalam satu berkas agar pemuatan awal hanya memerlukan satu permintaan HTTP (`GET /`) yang terkompresi Gzip dan di-cache via `ETag`. Berkas di `assets/` tidak lagi direferensikan oleh `index.html`.

---

## 2. Arsitektur Sistem

Sistem mengadopsi arsitektur **Client-Server Intranet Berbasis Single-Node** dengan pemrosesan permintaan HTTP secara konkuren di sisi backend dan pemisahan peran UI berbasis deteksi IP (*Server Host* vs *Client Host*) di sisi frontend.

```mermaid
flowchart TD
    subgraph Launcher["Siklus Hidup Server (Windows Host)"]
        BAT["start-inventaris.bat"] --> VBS["start-inventaris.vbs"]
        VBS -->|"Cek /api/server-info & spawn hidden"| PS["server.ps1 (PowerShell)"]
        ENDBAT["end-inventaris.bat"] --> ENDPS["end-inventaris.ps1 (Kill PID)"]
    end

    subgraph Backend["Backend Engine (server.ps1)"]
        TCP["TcpListener 0.0.0.0:8765"] --> POOL["RunspacePool (2 - 8 Thread)"]
        POOL --> SYNC["$SyncState Synchronized Hashtable + Monitor Locks"]
        SYNC --> CACHE["In-Memory Cache: Index / Asset / Items / Specs / ScanScript"]
        SYNC -->|"Atomic File.Replace"| DB[("database/datainventarisit2026.csv")]
        POOL --> WMI["WMI / CIM / Registry / EDID / Win32_Printer"]
    end

    subgraph Clients["Akses Klien & Deteksi Jaringan"]
        SRVUI["Browser PC Server (Role: server)\nImport CSV, Export, Sleep 10m"]
        CLIUI["Browser PC Klien LAN (Role: client)\nInput & Deteksi Perangkat"]
        AGENT["PowerShell Scan Agent\nGET /api/scan -> POST /api/client-specs"]
    end

    PS --> TCP
    SRVUI <-->|"HTTP + Gzip + ETag/304"| TCP
    CLIUI <-->|"HTTP + Gzip + ETag/304"| TCP
    AGENT -->|"Push JSON Spesifikasi"| TCP
```

### 2.1 Siklus Hidup Startup & Shutdown

1. **Startup (`start-inventaris.bat` → `start-inventaris.vbs` → `server.ps1`):**
   - `start-inventaris.vbs` memeriksa apakah server sudah aktif dengan membaca `%TEMP%\inventaris-server-active.txt` lalu menguji `GET http://127.0.0.1:<port>/api/server-info` (serta fallback port `8765`). Jika sudah aktif (`"app":"inventaris"`), launcher langsung membuka browser ke `lanUrl` atau `localUrl` tanpa menyalakan proses ganda.
   - Jika belum aktif, `start-inventaris.vbs` menghapus log lama dan menjalankan `powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File server.ps1 -NoBrowser`, lalu melakukan polling hingga 40× (jeda 200 ms) sampai `/api/server-info` merespons atau `%TEMP%\inventaris-server-error.log` terisi pesan error.
   - Saat inisialisasi (`server.ps1`), server menguji port kandidat secara berurutan: `8765`, `8780`, `8767`, `8768`, `8865`, `8876`, `8965`. Port yang berhasil di-*bind* dicatat ke `%TEMP%\inventaris-server-active.txt`.
2. **Pemilihan IP LAN Server (`Get-ServerIPv4Address`):**
   - Memindai seluruh antarmuka jaringan berstatus `Up` (mengabaikan `Loopback`, `Tunnel`, alamat APIPA `169.254.*`, serta adapter virtual seperti `vEthernet`, `WSL`, `Hyper-V`, `VirtualBox`, `VMware`, `Tailscale`, `ZeroTier`, `WireGuard`, `OpenVPN`).
   - Memprioritaskan adapter fisik Ethernet/Wi-Fi yang memiliki IPv4 *Default Gateway* (`Priority = 0`).
   - Jika belum ditemukan, melakukan *UDP route probe* ke `192.0.2.1:9` untuk membaca *local endpoint IP*, atau jatuh ke `127.0.0.1`.
   - Seluruh alamat IP lokal milik mesin server dikumpulkan ke `$SyncState.LocalIpSet` untuk identifikasi peran `isServerHost`.
3. **Shutdown (`end-inventaris.bat` → `end-inventaris.ps1`):**
   - Membaca port aktif dari `%TEMP%\inventaris-server-active.txt` (default `8765`).
   - Mencari proses `powershell.exe` / `pwsh.exe` yang argumen *command line*-nya mengandung `*server.ps1*` melalui `Get-CimInstance` atau `Get-WmiObject`.
   - Jika CIM/WMI gagal, menggunakan fallback `netstat.exe -ano -p tcp` pada port aktif untuk mencari PID berstatus `LISTENING`.
   - Menghentikan proses dengan `Stop-Process -Force` dan membersihkan berkas penanda sementara di `%TEMP%`.

---

## 3. Arsitektur Backend (`server.ps1`)

### 3.1 Mesin HTTP & Model Konkurensi

Alih-alih menggunakan `HttpListener` (yang membutuhkan hak Administrator untuk reservasi URL `netsh http add urlacl` pada Windows saat listen di `0.0.0.0`), backend membangun server HTTP/1.1 kustom di atas `System.Net.Sockets.TcpListener`:

- **Accept Loop & Thread Pool:** Loop utama memanggil `$listener.AcceptTcpClientAsync().Wait(1000)`, lalu menyerahkan setiap `TcpClient` ke `RunspacePool(2, 8)` dengan `CleanupInterval` 2 menit. Sebanyak **63 fungsi** dan variabel `$SyncState` disuntikkan ke `InitialSessionState` runspace pool.
- **Konfigurasi Socket:** `NoDelay = $true`, `ReceiveTimeout = 2000` ms, `SendTimeout = 5000` ms.
- **Parser HTTP (`Read-HttpRequest`):** Membaca stream dalam *chunk* 8.192 byte, mendeteksi batas header `\r\n\r\n` (batas maksimum header `16.384` byte / 16 KB), mem-parsing `Content-Length` (batas maksimum body `5.242.880` byte / 5 MB), dan mendukung *coalesced write* untuk respons `<= 65.536` byte (header + body dikirim dalam satu kali `Stream.Write`).
- **Sinkronisasi Thread (`$SyncState`):**
  - `$SyncState.DbLock`: Mengunci seluruh operasi baca-tulis CSV dan regenerasi `ItemsCache` via `System.Threading.Monitor`.
  - `$SyncState.SpecsLock`: Mengunci penyegaran cache spesifikasi perangkat keras lokal server (`SpecsCache`).
  - Koleksi `AssetCache`, `ScanScriptCache`, `RemoteSpecsCache`, dan `PushedClientSpecs` menggunakan `[hashtable]::Synchronized(@{})`.

### 3.2 Strategi Caching & Optimasi Transfer

| Cache Key (`$SyncState`) | Isi | Mekanisme Validasi / TTL | Kompresi & Header |
|---|---|---|---|
| `IndexCache` | Byte mentah & Gzip dari `index.html` | `File.GetLastWriteTimeUtc.Ticks` | Gzip (`Fastest`), `ETag`, `Cache-Control: no-cache`, `304 Not Modified` |
| `AssetCache[path]` | Byte file di `/assets/*` | `File.GetLastWriteTimeUtc.Ticks` | Gzip jika `>= 512` byte, `ETag`, `304 Not Modified` |
| `ItemsCache` | Array `Items`, JSON UTF-8, & Gzip | `DatabasePath` `LastWriteTimeUtc.Ticks` | Gzip jika `>= 256` byte, `ETag`, `304 Not Modified` |
| `SpecsCache` | Spesifikasi hardware PC server | TTL `600` detik (`3` detik saat `refresh=1`; `15` detik jika parsial/incomplete); pre-warm asinkron saat boot | JSON + Gzip jika `>= 512` byte |
| `ScanScriptCache[host]` | Skrip PowerShell `/api/scan` per host | Cached per header `Host` selama server berjalan | `text/plain; charset=utf-8` |
| `RemoteSpecsCache[ip]` | Hasil scan WMI/NetBIOS klien LAN | TTL `5` menit (lengkap) / `45` detik (parsial atau gagal), dilewati jika `ForceRefresh` | JSON |
| `PushedClientSpecs[ip]` | Payload push dari `/api/client-specs` | TTL `12` jam (diprioritaskan sebelum scan WMI) | JSON |

### 3.3 Spesifikasi Endpoint API

| Method | Path & Query | Deskripsi & Perilaku | Status & Format Respons |
|---|---|---|---|
| `GET`, `HEAD` | `/`, `/index.html` | Menyajikan SPA utama dari `IndexCache` | `200 OK` (`text/html`) / `304 Not Modified` |
| `GET`, `HEAD` | `/favicon.ico` | Respons kosong untuk mencegah error log browser | `204 No Content` (`Cache-Control: public, max-age=86400`) |
| `GET`, `HEAD` | `/assets/*` | Menyajikan aset statis legacy dengan validasi path traversal (`Resolve-AssetFilePath`) | `200 OK` / `304` / `404 Not Found` |
| `GET`, `HEAD` | `/api/health`, `/api/server-info` | Info identitas server & deteksi apakah pemanggil adalah PC server (`isServerHost`) | `200 OK` JSON: `{ ok, app, serverIp, port, isServerHost, lanUrl, hostUrl, localUrl }` |
| `GET`, `HEAD` | `/api/items` | Mengambil seluruh data inventaris dari `ItemsCache` (mendukung `If-None-Match`) | `200 OK` JSON `{ items: [...] }` + `ETag` / `304` |
| `POST` | `/api/items` | **Upsert** satu record berdasarkan `id`; memvalidasi payload & menulis ulang CSV atomik | `200 OK` JSON `{ items: [...] }` + `ETag` / `400 Bad Request` |
| `DELETE` | `/api/items/{id}` | Menghapus record berdasarkan `id`, menomori ulang `no`, dan menyimpan CSV | `200 OK` JSON `{ items: [...] }` + `ETag` / `404 Not Found` |
| `POST` | `/api/import` | Mengimpor berkas CSV UTF-8 secara *append-only* dengan deteksi duplikat 3 lapis (lihat 3.4) | `200 OK` JSON `{ items, added, skipped, total }` + `ETag` / `400` |
| `GET`, `HEAD` | `/api/export` | Mengunduh seluruh database dalam format CSV 45-kolom penuh (`inventaris-YYYY-MM-DD.csv`) | `200 OK` (`text/csv; charset=utf-8`, `Content-Disposition: attachment`) |
| `GET`, `HEAD` | `/api/specs` (`?mode=fast`, `?refresh=1`, `?pushedOnly=1`, `?t=<token>`) | Mengembalikan spesifikasi hardware pemanggil (PC Server lokal atau PC Klien remote via token/IP push maupun WinRM/WMI) | `200 OK` JSON spesifikasi / `{ partial: true, machineName }` / `{ available: false }` |
| `GET`, `HEAD` | `/api/scan` (`?t=<token>`) | Menghasilkan skrip PowerShell 2.0/.NET 2.0 (ASCII murni, toleran error WMI, retry 2×) untuk dijalankan di PC klien workgroup | `200 OK` (`text/plain; charset=utf-8`) |
| `POST` | `/api/client-specs` (`?t=<token>`) | Menerima JSON spesifikasi dari skrip `/api/scan` klien & menyimpannya ke `PushedClientSpecs[IP]` dan `PushedClientSpecs["tok:<token>"]` | `200 OK` JSON `{ ok: true }` / `400` |
| `OPTIONS` | `*` | Preflight CORS/Allow header | `204 No Content` (`Allow: GET, HEAD, POST, DELETE, OPTIONS`) |
| *(error)* | *Semua route* | Kesalahan I/O atau file lock Excel mengembalikan pesan diagnostik JSON | `500 Internal Server Error` `{ error }` / `405` / `404` |

### 3.4 Logika Import CSV Anti-Duplikat (`Import-DatabaseCsvBytes`)

Endpoint `POST /api/import` memproses byte CSV melalui `TextFieldParser` (mendukung delimiter `,` maupun `;` serta multi-format kolom: 45-kolom standar, format kolom ringkas `Printer`/`Scanner`, atau kolom terpisah `Nama PC`/`Processor`/`RAM`/`Hardisk/SSD`). Sebelum menambahkan baris baru, sistem melakukan deduplikasi menggunakan 3 kunci:

1. **Explicit ID (`existingIds`):** Cocok apabila CSV memiliki kolom `ID` yang tidak kosong dan sudah ada di database.
2. **Device Key (`existingDeviceKeys`):** Gabungan normalisasi `building | room | pcName` (diekstrak dari pola `Nama PC: ...` pada `Spesifikasi PC`).
3. **Content Key (`existingContentKeys`):** Hash teks gabungan seluruh field (`building`, `room`, `pcModel`, `pcYear`, `pcSpecification`, `monitorModel`, `monitorYear`, `printers`, `scanners`, `condition`, `notes`).

Baris yang cocok dengan salah satu kunci dilewati (`skipped`), sedangkan baris unik ditambahkan (`added`) tanpa menimpa data lama.

### 3.5 Subsistem Deteksi Hardware Otomatis

Seluruh fungsi deteksi hardware pada `server.ps1` (baris 908–1575) ditulis agar **kompatibel mundur hingga PowerShell 2.0 / .NET 2.0** (Windows 7 hingga Windows 11 — bebas `[string]::IsNullOrWhiteSpace` dan bebas karakter non-ASCII), karena blok fungsi yang sama diekstrak oleh `Get-ClientScanScriptText` untuk endpoint `/api/scan` dengan template token `__INVENTARIS_TOKEN_QS__`.

```mermaid
sequenceDiagram
    participant B as Browser Klien / Server
    participant S as server.ps1
    participant W as PC Target (WMI / WinRM / PS Agent)

    B->>S: GET /api/specs?mode=fast&t=<token>
    alt Pemanggil adalah PC Server (LocalIpSet)
        S->>S: Cek SpecsCache (TTL 600s) -> Get-HardwareSpecsValue (Lokal)
        S-->>B: 200 OK { machineName, model, ram, hardDisk, processor, monitorModel, printers[], scanners[] }
    else Pemanggil adalah PC Klien LAN
        S->>S: Cek PushedClientSpecs["tok:<token>"] lalu PushedClientSpecs[ClientIP] (TTL 12j)
        alt Data push sudah tersedia
            S-->>B: 200 OK (Spesifikasi lengkap dari Push Agent)
        else Belum ada push & !pushedOnly
            S->>W: Resolve Hostname (DNS 45ms / NetBIOS 90-130ms) + Uji port 5985 & 135 (140-240ms)
            alt WinRM / DCOM / Classic WMI terbuka & sukses (Hostname dulu lalu IP; fail-fast AccessDenied)
                S->>W: New-CimSession / ManagementScope -> Get-HardwareSpecsValue
                S-->>B: 200 OK (Spesifikasi lengkap remote CIM/WMI)
            else Gagal CIM/WMI (Workgroup / Firewall)
                S-->>B: 200 OK { partial: true, machineName } atau { available: false }
                Note over B: Browser tampilkan spek fallback + panel cepat PowerShell inline (Hero & Form)
                B->>B: Watcher adaptif pushedOnly=1&t=<token> (300ms -> 600ms -> 1200ms)
                W->>S: User salin & jalankan perintah PowerShell bebas-$ (/api/scan?t=<token>)
                W->>S: POST /api/client-specs?t=<token> (JSON lengkap, retry 2x)
                B->>S: GET /api/specs?mode=fast&pushedOnly=1&t=<token>
                S-->>B: 200 OK (Spesifikasi lengkap -> chip & form terisi otomatis, bar cepat tersembunyi)
            end
        end
    end
```

Rincian metode ekstraksi tiap komponen hardware:
- **Identitas & CPU Lokal:** Fast-path membaca Registry `HKLM\HARDWARE\DESCRIPTION\System\CentralProcessor\0\ProcessorNameString` dan `BIOS\SystemManufacturer` / `SystemProductName` (menyaring placeholder OEM seperti `To be filled by O.E.M.`, `Default string`, `System Product Name` dengan fallback ke `BaseBoardManufacturer` / `BaseBoardProduct` untuk PC rakitan), dengan fallback `Win32_ComputerSystem` & `Win32_Processor`.
- **Remote Discovery Klien LAN (`Get-RemoteClientHardwareSpecs`):** Menguji port `5985` (WSMan) dan `135` (DCOM) dalam `140–240 ms`, mencoba target **hostname** terlebih dahulu (untuk autentikasi Kerberos di domain AD) sebelum **IP** (NTLM), *fail-fast* seketika bila menerima `Access is denied`, serta fallback ke `ManagementScope` (`2–2.5 detik` timeout) via port `135` untuk klien Windows 7 (tanpa hang `Get-WmiObject -ComputerName`). Query `Win32_PhysicalMemory` dan `Win32_PnPEntity` hanya meminta properti selektif (`-Property`).
- **Anti Array-Wrapping (`Get-WmiOrCimInstances`):** Mengembalikan `$list.ToArray()` datar (tanpa operator koma unary) agar perangkat dengan multi-keping RAM maupun multi-disk tidak mengalami error casting tipe saat iterasi.
- **RAM & Tipe DDR (`Get-MemoryDdrLabel`):** Menjumlahkan `Capacity` dari `Win32_PhysicalMemory`, membaca `SMBIOSMemoryType` / `MemoryType` (`20=DDR`, `21/22=DDR2`, `24=DDR3`, `26=DDR4`, `34=DDR5`, `27-30/35=LPDDR*`), serta fallback estimasi berdasarkan frekuensi clock (`ConfiguredClockSpeed` / `Speed`).
- **Storage (`Format-StorageDriveSpec`):** Membaca `Win32_DiskDrive`, mengenali 24+ merek (*Samsung, Kingston, WD, Seagate, V-GEN, SanDisk, Crucial, ADATA, Transcend, Toshiba, HGST, Intel, Micron, SK Hynix, Kioxia, Lexar, TeamGroup, PNY, Patriot, Apacer, Gigabyte, Corsair, MSI, Sabrent*), dan mengonversi byte mentah (mis. `~111 GiB`, `~238 GiB`, `~465 GiB`, `~931 GiB`) ke kapasitas komersial (`120 GB`, `256 GB`, `500 GB`, `1 TB`, dst.) dengan format `Merk (Size)`.
- **Monitor:** Membaca `root\wmi` (`WmiMonitorID` & `WmiMonitorBasicDisplayParams`) untuk nama model dan ukuran diagonal inci. Jika gagal, mem-parsing biner **EDID 128-byte** langsung dari Registry `SYSTEM\CurrentControlSet\Enum\<PNPDeviceID>\Device Parameters\EDID` (`ConvertFrom-MonitorEdidBytes`), dan fallback terakhir ke `Win32_DesktopMonitor`.
- **Printer Kabel (`Get-InstalledPrinterNames` & `Test-WiredPrinter`):** Membaca `Win32_Printer` (`Local = TRUE`), **hanya menerima** port kabel langsung (`USB*`, `DOT4*`, `LPT*`, `COM*`, `ESDPRT*`, `TMUSB*`, `EPUSB*`, `USBPRINT*`), menolak printer jaringan/sharing (`Network = true`, `ServerName` terisi, `\\server\...`, `WSD`, `IP_*`, `IPP`, `LPR`, `BTH`), menolak printer virtual (`PDF|XPS|OneNote|Fax|Snagit|AnyDesk|...`), dan melewati printer berstatus offline (`WorkOffline` atau status/error offline).
- **Scanner & Anti-Duplikasi Multifungsi (`Get-InstalledScannerNames` & `Test-SamePeripheralModel`):** Membaca `Win32_PnPEntity` dengan `ClassGuid='{6bdd1fc6-810f-11d0-bec7-08002be2092f}' AND Status='OK'`, menyaring webcam/kamera/IR/virtual, dan menormalisasi nama perangkat (`Get-PeripheralNameKey`). Jika scanner berasal dari perangkat multifungsi yang modelnya sama dengan printer fisik terdaftar, scanner tersebut tidak diduplikasi ke kolom Scanner.

---

## 4. Model Data & Penyimpanan

### 4.1 Skema Database CSV (`database/datainventarisit2026.csv`)

Database disimpan sebagai file CSV tunggal dengan **45 kolom**:

| Kelompok Kolom | Nama Kolom Exact di CSV |
|---|---|
| **Identitas & Lokasi** | `No`, `Lokasi Gedung`, `Ruangan`, `ID` |
| **Perangkat PC** | `Model PC`, `Tahun Inventaris PC`, `Spesifikasi PC` |
| **Monitor** | `Model Monitor`, `Tahun Inventaris Monitor` |
| **Printer (Maks 5)** | `Ada Printer?`, `Jumlah Printer`, `Printer 1 Model`, `Printer 1 Tahun Inventaris`, ..., `Printer 5 Model`, `Printer 5 Tahun Inventaris`, `Printer 1 Kondisi`, ..., `Printer 5 Kondisi` |
| **Scanner (Maks 5)** | `Ada Scanner?`, `Jumlah Scanner`, `Scanner 1 Model`, `Scanner 1 Tahun Inventaris`, ..., `Scanner 5 Model`, `Scanner 5 Tahun Inventaris`, `Scanner 1 Kondisi`, ..., `Scanner 5 Kondisi` |
| **Status & Keterangan** | `Kondisi Perangkat`, `Catatan` |

### 4.2 Struktur Objek JSON API & Aturan Validasi

Saat dipertukarkan melalui `/api/items` dan `POST /api/items`, tiap record direpresentasikan sebagai JSON berikut:

```json
{
  "id": "uuid-v4-string",
  "no": 1,
  "building": "UNIT",
  "room": "IT",
  "pcModel": "Dell OptiPlex 7080",
  "pcYear": 2026,
  "pcSpecification": "Nama PC: PC-IT-01\nProcessor: Intel Core i5\nRAM: 16 GB DDR4\nStorage: Samsung (512 GB)",
  "monitorModel": "DEL DELL P2422H (24 inch)",
  "monitorYear": 2026,
  "printers": [
    { "model": "EPSON L3210", "year": 2024, "condition": "Baik" }
  ],
  "scanners": [
    { "model": "Canon LiDE 300", "year": 2025, "condition": "Baik" }
  ],
  "scannerModel": "Canon LiDE 300",
  "scannerYear": 2025,
  "condition": "Baik",
  "notes": "Catatan opsional"
}
```

**Aturan Validasi Backend (`ConvertTo-InventoryRecord`):**
- `building` & `room`: wajib diisi, maks 100 karakter.
- `pcModel` & `monitorModel`: maks 120 karakter.
- `pcSpecification`: maks 1.000 karakter.
- `notes`: maks 500 karakter.
- **Tahun inventaris** (`pcYear`, `monitorYear`, `printer.year`, `scanner.year`): opsional saat kosong (`0`), atau wajib 4 digit angka `^[1-9]\d{3}$` (tidak dibatasi rentang tahun tertentu di versi aktif `index.html` / `server.ps1`).
- `condition` (PC): wajib salah satu dari `"Baik"`, `"Perlu Perbaikan"`, atau `"Rusak"`.
- `printers` & `scanners`: masing-masing maksimal 5 unit; model maks 120 karakter; kondisi periferal salah satu dari `"Baik"`, `"Perlu Perbaikan"`, `"Rusak"`, atau `"Belum diisi"`.

### 4.3 Persistensi Atomik (`Write-DatabaseRecords`)

Untuk mencegah korupsi file CSV saat operasi tulis bersamaan atau kegagalan daya:
1. Seluruh record diserialisasi menjadi UTF-8 BOM (`0xEF 0xBB 0xBF`) di `Memory`/`StringBuilder` dan ditulis ke file sementara `.inventaris-<guid>.tmp` di folder `database/`.
2. Mengganti file target menggunakan `[System.IO.File]::Replace($temporaryPath, $dbPath, $backupPath)` dengan **3 kali percobaan** (jeda 80 ms) bila terjadi `IOException`.
3. Jika file masih terkunci oleh Excel/aplikasi lain, server mengembalikan error deskriptif agar pengguna menutup file CSV tersebut, lalu membersihkan berkas `.tmp` dan `.bak`.

### 4.4 Taksonomi Gedung & Ruangan

Terdapat **9 kategori gedung kanonik** (`ROOMS_BY_BUILDING` di `index.html`) dan normalisasi alias otomatis di backend maupun frontend (`Resolve-CanonicalBuildingName` / `normalizeBuildingName`):

| Gedung Kanonik | Alias yang Dinormalisasi Otomatis | Daftar Ruangan Terkonfigurasi |
|---|---|---|
| `POLIKLINIK` | `RAWAT JALAN`, `RUANG RAWAT JALAN` | `MAWAR`, `THT`, `GIGI`, `OBGYN`, `BEDAH`, `JANTUNG 2`, `BEDAH SARAF`, `SARAF`, `ANAK 1`, `JANTUNG 1`, `DALAM1`, `DALAM2`, `GERIATRI`, `KULIT`, `FISIOTERAPI`, `ANAK 2`, `REHAB MEDIK`, `ORTHOPEDI`, `MELATI`, `DOTS`, `THALASEMIA`, `HEMODIALISA`, `TB RO`, `IGD`, `IGD VK`, `MCU` |
| `RUANG RAWAT INAP` | `RAWAT INAP` | `GINCU 2`, `GINCU 3`, `GINCU 4`, `NICU`, `ICU 1`, `ICU 2`, `MANALAGI 1`, `MANALAGI 2`, `CENGKIR 1`, `CENGKIR 2`, `CENGKIR 3`, `ARUMANIS`, `KK1`, `KK2`, `KK3`, `GOLEK`, `KIDANG MAS`, `MALGOVA` |
| `FARMASI` | — | `DEPO RANAP`, `DEPO RAJAL`, `DEPO IGD`, `DEPO GUDANG`, `DEPO IBS` |
| `UNIT` | `UNIT LAINYA`, `UNIT LAINNYA` *(kecuali Security/Ambulans/Mortuary)* | `JKN`, `PMKP`, `PKRS`, `KOMPER`, `KOMDIK`, `IPSRS`, `RT`, `IT`, `GIZI`, `LAUNDRY`, `PPI`, `KESLING`, `K3RS` |
| `KASIR` | — | `KASIR RAJAL`, `KASIR RANAP`, `KASIR MCU` |
| `PENDAFTARAN` | — | `PENDAFTARAN RANAP`, `PENDAFTARAN IGD`, `PENDAFTARAN RAJAL & APM`, `MEDREK KANTOR`, `MJKN & LANSIA` |
| `MANAGEMEN` | `MANAJEMEN`, `MANAGEMENT` | `DIREKTUR`, `WADIRUM YAN KEU`, `UMPEG & DIKLAT`, `PPH`, `KEUANGAN`, `PENUNJANG MEDIK`, `PELAYANAN MEDIK`, `BIDANG PERAWATAN` |
| `PENUNJANG MEDIK` | — | `IBS & RR`, `LAB CENTRAL`, `LAB IGD`, `LAB PA`, `CSSD`, `CATH LAB`, `RADIOLOGI SENTRAL`, `RADIOLOGI IGD` |
| `LAINYA` | `LAINNYA`, serta `UNIT LAINYA`/`LAINNYA` untuk ruang `SECURITY`, `AMBULANS`, `MORTUARY` | `SECURITY`, `AMBULANS`, `MORTUARY` |

*(Jika data CSV lama memiliki nama gedung/ruangan di luar daftar di atas, UI otomatis menyisipkannya sebagai `<option data-legacy="true">` agar tetap dapat diedit tanpa kehilangan data.)*

---

## 5. Arsitektur Frontend (`index.html`)

### 5.1 Desain UI/UX & Navigasi

- **Visual System:** *macOS Liquid Glass* (`backdrop-filter: blur(...) saturate(...)`, specular rim highlights, traffic lights macOS pada modal, dukungan `prefers-reduced-transparency` dan `prefers-reduced-motion`).
- **Dual Theme:** Tema Terang & Gelap bernuansa biru (`#007aff` / `#4da8ff`) dan oranye (`#e8771a` / `#ff9a3c`), disimpan di `localStorage["inventarisTheme"]` dan diinisialisasi di `<head>` sebelum *first paint* untuk mencegah *flash*.
- **Bottom / Sticky Dock:** Navigasi 4 bagian (`01 Home`, `02 Rekap ruangan`, `03 Ringkasan kondisi`, `04 Data inventaris`) menggunakan `IntersectionObserver` untuk menyorot bagian yang sedang terlihat.

### 5.2 Pemisahan Peran Host (`server` vs `client`)

Frontend menentukan `isServerPcHost` dari hostname lokal (`localhost`, `127.0.0.1`, `::1`) dan dikonfirmasi oleh field `isServerHost` dari `/api/server-info` (yang mengecek apakah IP klien termasuk dalam `LocalIpSet` server):

| Fitur / Elemen UI | PC Server (`data-host-role="server"`) | PC Klien LAN (`data-host-role="client"`) |
|---|---|---|
| **Mode Sleep Otomatis (10 Menit) & Tombol `💤 Sleep 10m`** | Aktif | Tidak aktif (disembunyikan) |
| **Tombol `Export Rekap` & `Export` (CSV/PDF/DOCX)** | Tampil & aktif | Disembunyikan |
| **Tombol `↑ Import CSV` + Modal Progres** | Tampil & aktif | Disembunyikan |
| **Manual Book Tabs** | 3 tab (`Mulai Cepat`, `Data & Ekspor`, `Server & Mode Sleep`) | Terfokus pada panduan PC klien & deteksi `/api/scan` |
| **Interval Auto-Refresh** | 10 detik | 20 detik |
| **Deteksi Perangkat & CRUD Inventaris** | Aktif penuh | Aktif penuh (dengan watcher push `/api/specs?pushedOnly=1`) |

### 5.3 Manajemen State, Indexing & Sinkronisasi

1. **Snapshot Cache Lokal (`localStorage["inventarisItemsCache_v1"]`):** Menyimpan `{ etag, items }` hingga maksimal 2 MB menggunakan `requestIdleCallback` agar pembukaan halaman berikutnya langsung merender data sambil memvalidasi `ETag` ke server di latar belakang.
2. **Prefetch Paralel Saat Locked:** Saat layar Access Gate masih terbuka, browser sudah memanggil `prefetchItemsInBackground()` (`If-None-Match`) dan `prefetchServerAndSpecsInBackground()` (`/api/server-info` & `/api/specs?mode=fast`).
3. **Pre-Indexing & Optimasi Akses (`prepareIndexedItem`, `itemsById`, `compareIdText`):** Setiap item diberi properti non-enumerable `item._idx` berisi teks pencarian lowercase, HTML sel yang sudah di-escape (`safeText`), dan hitungan unit perangkat, disertai indeks `itemsById` (`Map` O(1)) untuk aksi baris tabel, `Intl.Collator("id")` yang di-hoist (`compareIdText`) untuk pengurutan cepat, serta memoization `overviewDirty`, `lastVisibleSig`/`cachedVisibleItems` (pindah halaman tanpa filter/sort ulang), dan `lastRenderSig`.
4. **Adaptive Polling & Event Revalidation:** Polling dijeda otomatis ketika `document.hidden === true`, sedang dalam Mode Sleep, atau ada modal yang terbuka (`hasAnyOpenModal()`). Sinkronisasi langsung dipicu saat event `visibilitychange`, `focus`, atau `online`.

### 5.4 Modul Fitur Utama

- **Rekap Ruangan (`#roomRecap`):** Mengelompokkan total PC, Monitor, Printer, dan Scanner per pasangan gedung–ruangan, dilengkapi pencarian real-time (debounce 80 ms), baris `Total` pada `<tfoot>`, dan klik baris untuk langsung memfilter tabel utama.
- **Ringkasan Kondisi & Gedung (`#summary`):** Panel **Ruangan Belum Dicatat** (`#unrecordedRoomsSection`, tepat di atas kartu gedung, *collapsed* secara default dengan tombol **Tampilkan** / **Sembunyikan** dan *lazy DOM rendering* saat dibuka) yang hanya menampilkan ruangan kanonik dari `ROOMS_BY_BUILDING` yang belum tercatat (otomatis menyembunyikan seluruh panel jika semua ruangan sudah terdata), menggunakan *precomputed room matcher* (O(1) exact `Map` + `roomTokenCache` + normalisasi sinonim rumah sakit & pencocokan alias kata-terpanjang termasuk pemisahan batas huruf–angka seperti `K3RS`/`K3 RS`) agar variasi nama lama tetap dikenali, serta mendukung klik chip ruangan untuk langsung membuka formulir Tambah Data dengan Gedung & Ruangan terisi otomatis. Di bawahnya terdapat kartu per gedung dengan *mini health bar* 3 warna, *health strip bar* persentase total, serta 4 kartu metrik KPI interaktif (`Total Unit PC`, `Kondisi Baik`, `Perlu Perbaikan`, `Rusak`).
- **Tabel Data Inventaris (`#inventory`):**
  - Pencarian cepat (debounce 100 ms) dengan pintasan keyboard `Ctrl + K` (atau `Cmd + K`) dan `/`.
  - 3 dropdown filter berantai (Gedung → Ruangan → Kondisi) + *Active Filter Chips* + tombol `Reset Filter`.
  - Sorting kolom (`No`, `Lokasi`, `Kondisi`).
  - Paginasi client-side (`5`, `10`, `25`, `50` baris/halaman, preferensi disimpan di `localStorage["inventarisPageSize_v2"]`).
- **Formulir Tambah/Edit (`#formModal`):**
  - 6 fieldset: Lokasi & Identitas PC, Spesifikasi PC, Monitor, Printer (dinamis 1–5), Scanner (dinamis 1–5), dan Catatan.
  - **Anti-Tertutup Tidak Sengaja:** Modal `#formModal` tidak tertutup oleh klik *backdrop* maupun tombol `Esc`; hanya tertutup lewat tombol `×`, `Batal`, atau setelah simpan berhasil.
  - Normalisasi otomatis teks kapasitas storage (`normalizeStorageCapacityText`) saat input berubah maupun saat submit.
  - Validasi kustom inline per field (`validateInventoryForm`).
- **Deteksi Spesifikasi Otomatis & Fallback Browser (`#heroDetectSpecsButton` & `#heroSpecChips`):**
  - Deteksi berjalan otomatis saat halaman dibuka dan dapat dipicu ulang melalui tombol `⌕ Deteksi spesifikasi PC ini` (tanpa modal terpisah), langsung menampilkan chip ringkasan di hero (`#heroSpecChips`) dan mengisi banner formulir.
  - Seluruh fetch `/api/specs` dilindungi timeout `AbortController` (`800–1200 ms` untuk `mode=fast`/`pushedOnly`, `2800 ms` untuk scan klien, `6000 ms` untuk server).
  - Pada **PC Server**, apabila prefetch `/api/specs?mode=fast` gagal atau mengembalikan `{ available: false }`, frontend melakukan *retry* otomatis ke `/api/specs?refresh=1` (hingga 2× jeda 400 ms) sehingga spesifikasi server langsung terbaca penuh saat start.
  - Pada **PC Klien**, jika `/api/specs?mode=fast&t=<token>` belum lengkap, browser menampilkan spek browser instan sambil memicu 1× *background upgrade probe* (`/api/specs?refresh=1&t=<token>`). Bila PC berstatus workgroup tanpa remote WMI, UI otomatis menampilkan bar cepat inline **#clientQuickScanBar** (di Hero) dan **#formClientQuickScan** (di modal Tambah Data) — tersembunyi di PC Server dan otomatis menghilang begitu seluruh spek klien terisi. Perintah PowerShell satu baris menggunakan sintaks bebas-`$` (`[Net.WebRequest]::DefaultWebProxy=[Net.GlobalProxySelection]::GetEmptyWebProxy();(New-Object Net.WebClient).DownloadString('.../api/scan?t=<token>')|iex`) agar aman ditempel langsung ke **PowerShell**, **CMD**, maupun **Win + R** tanpa error ekspansi variabel, sementara `startClientScanWatcher()` memantau `/api/specs?mode=fast&pushedOnly=1&t=<token>` (`300 ms → 600 ms → 1200 ms`, jeda saat tab hidden) dan `checkPushedClientSpecsOnFocus()` mengecek ulang saat fokus kembali ke browser. Fallback browser memanfaatkan `navigator.userAgentData.getHighEntropyValues`, `navigator.hardwareConcurrency`, `navigator.deviceMemory`, renderer GPU WebGL `WEBGL_debug_renderer_info`, dan `window.getScreenDetails()` / `window.screen`.
- **QR Code & Cetak Label (`#qrModal`):**
  - Menggunakan pustaka embedded `qrcode-generator` (level koreksi `M`, fallback `L`, mode `Byte` UTF-8) yang digambar ke `<canvas>` lebar 640 px beserta caption lokasi & nama PC.
  - Mendukung unduh `.png` dan cetak stiker label (lebar `60mm` pada `@page margin: 10mm`).
- **Mesin Ekspor Multi-Format Client-Side:**
  - **CSV:** Ekspor inventaris (13 kolom ringkas dengan format `Printer 1: Model · Tahun YYYY · Kondisi ...`) & ekspor rekap ruangan (7 kolom).
  - **PDF:** Membuka jendela cetak baru dengan dokumen HTML terformat `@page { size: A4 landscape; margin: 10mm }`.
  - **Word (`.docx`):** Membangun dokumen OOXML (`[Content_Types].xml`, `_rels/.rels`, `word/document.xml`) secara utuh di memori dan mengemasnya dengan encoder ZIP + CRC-32 murni JavaScript (`createZipBlob`, `buildDocxBlob`).
- **Import CSV dengan Progres 3 Tahap (`#importProgressModal`):**
  - Tahap 1/3 (8–28%): `FileReader.readAsText` dengan `onprogress` (batas maks file 5 MB).
  - Tahap 2/3 (28–80%): `XMLHttpRequest` ke `POST /api/import` dengan `xhr.upload.onprogress`.
  - Tahap 3/3 (82–100%): Animasi *trickle* saat server memproses deduplikasi & menulis CSV, lalu menampilkan ringkasan (`Ditambahkan`, `Sudah Sama`, `Total Data`).

---

## 6. Keamanan, Kontrol Akses & Batasan Sistem

### 6.1 Access Gate & Manajemen Sesi

- **Verifikasi Kode Akses Client-Side:** Aplikasi terkunci di balik layar `#accessGate` (`body.locked` dan `#appShell[inert]`). Karena `window.crypto.subtle` hanya tersedia di *Secure Context* (HTTPS/`localhost`) dan tidak aktif di HTTP LAN (`http://192.168.x.x`), aplikasi mengimplementasikan fungsi **`sha256Hex()` murni JavaScript** untuk mencocokkan input dengan konstanta `ACCESS_CODE_HASH`.
- **Anti Brute-Force:** Maksimal 5 kali percobaan salah (`ACCESS_MAX_ATTEMPTS = 5`), diikuti penguncian input selama 30 detik (`ACCESS_LOCK_SECONDS = 30`).
- **Sesi Ephemeral:** Tidak menyimpan token/status login permanen. Menutup atau membuka tab baru selalu meminta kode akses ulang. Hanya *reload* (`F5`) dalam rentang `5.000` ms yang diizinkan tetap terbuka melalui penanda sementara `sessionStorage["inventarisAccessReload"]`, serta perlindungan *bfcache* (`pageshow` dengan `event.persisted` memaksa reload).
- **Mode Sleep Khusus PC Server:** Bila tab pada PC Server tidak menerima aktivitas (`pointerdown`, `keydown`, `wheel`, `touchstart`, `input`, `mousemove`) selama **10 menit** (`SERVER_SLEEP_IDLE_MS = 600000`), UI otomatis masuk ke Mode Sleep (layar kunci kaca blur + jam real-time, menghentikan polling, menyimpan flag `sessionStorage["inventarisServerSleeping"]`), dan meminta kode akses ulang untuk membangunkan sesi.

### 6.2 Analisis Risiko & Catatan Keamanan (Threat Model)

| Aspek | Kondisi Implementasi Saat Ini | Risiko / Implikasi |
|---|---|---|
| **Otorisasi API Backend** | Kontrol Access Gate & pemisahan fitur `server`/`client` (Import, Export, Delete) berjalan di **sisi klien (JS)**. Endpoint `server.ps1` (`/api/items`, `/api/import`, `/api/export`, `DELETE`) tidak memverifikasi token sesi ataupun memeriksa `Test-IsLocalServerAddress`. | Pengguna di jaringan LAN yang mengakses endpoint API langsung (mis. via `curl` atau DevTools) dapat membaca/mengubah data tanpa melewati Access Gate maupun batasan UI klien. |
| **Hash Kode Akses di Source** | `ACCESS_CODE_HASH` tertanam di dalam `index.html`. | Cukup efektif sebagai gerbang operasional internal untuk mencegah akses tidak sengaja, namun rentan terhadap *offline dictionary attack* apabila kode akses lemah. |
| **Transportasi HTTP Plaintext** | Server melayani HTTP/1.1 tanpa TLS/HTTPS. | Lalu lintas JSON, CSV, dan perintah `/api/scan` tidak terenkripsi di jaringan LAN; mengandalkan kepercayaan terhadap isolasi LAN/Wi-Fi kantor. |
| **Remote Execution `/api/scan`** | Klien workgroup mengeksekusi skrip PowerShell langsung dari server via `DownloadString('.../api/scan') \| iex`. | Memerlukan `ExecutionPolicy Bypass` dan mengasumsikan jaringan LAN aman dari serangan MITM/DNS spoofing. |
| **Keamanan yang Sudah Diterapkan** | - `safeText()` untuk mitigasi XSS pada seluruh rendering DOM & HTML ekspor.<br>- `xmlSafe()` untuk sanitasi dokumen Word `.docx`.<br>- `Resolve-AssetFilePath()` memvalidasi `GetFullPath` untuk mencegah *Directory/Path Traversal* pada `/assets/*`.<br>- Batas ukuran header (`16 KB`) & body (`5 MB`) mencegah OOM.<br>- Quoting ganda pada seluruh sel CSV. | Memberikan perlindungan memadai terhadap XSS, path traversal, dan malformed payload di lingkungan intranet. |

---

## 7. Operasional, Deployment & Pemeliharaan

### 7.1 Prasyarat & Setup Jaringan

1. **Host Server:** 1 PC Windows (Windows 7, 10, atau 11) dengan PowerShell bawaan dan akses tulis ke folder proyek.
2. **Aturan Windows Firewall (Administrator):**
   ```cmd
   netsh advfirewall firewall add rule name="Inventaris Tim IT (TCP 8765)" dir=in action=allow protocol=TCP localport=8765
   ```
3. **Menjalankan & Menghentikan:**
   - Jalankan: klik dua kali `start-inventaris.bat` (berjalan senyap tanpa jendela terminal, membuka browser otomatis).
   - Hentikan: klik dua kali `end-inventaris.bat` (pastikan tidak ada klien yang sedang menyimpan data).

### 7.2 Diagnostik & Troubleshooting

| Berkas / Gejala | Lokasi / Penanganan |
|---|---|
| **Log Error Startup** | `%TEMP%\inventaris-server-error.log` |
| **Penanda Port Aktif** | `%TEMP%\inventaris-server-active.txt` |
| **Gagal simpan database CSV** | Tutup file `database\datainventarisit2026.csv` apabila sedang terbuka/terkunci di Microsoft Excel. |
| **Tampilan lama masih muncul** | Lakukan hard refresh (`Ctrl + F5`) dan restart server (`end-inventaris.bat` → `start-inventaris.bat`). |
| **Deteksi klien workgroup terbatas** | Salin 1 baris perintah bebas-`$` dari bar cepat inline atau *Manual Book* (`[Net.WebRequest]::DefaultWebProxy=[Net.GlobalProxySelection]::GetEmptyWebProxy();(New-Object Net.WebClient).DownloadString('http://<IP>:8765/api/scan')\|iex`) dan tempel ke Win + R / PowerShell / CMD pada PC klien. |

### 7.3 Utang Teknis & Rekomendasi Pengembangan

1. **Pembersihan Aset Legacy (`assets/`):** Memutuskan apakah berkas di `assets/` (`app.js`, `styles.css`, `qrcode.min.js`) dihapus agar tidak membingungkan developer baru, atau justru memodularisasi ulang `index.html` (5.978 baris) kembali ke berkas terpisah jika ukuran UI terus berkembang.
2. **Penegakan Otorisasi di Backend (`server.ps1`):** Menambahkan validasi token sesi sederhana berbasis cookie/header pada endpoint API tulis (`POST`, `DELETE`) dan membatasi `/api/import` serta `/api/export` menggunakan `Test-IsLocalServerAddress -Address $remoteAddress` agar sinkron dengan aturan UI PC Server.
3. **Konsistensi Format Ekspor CSV:** Menyelaraskan antara ekspor server (`GET /api/export` — 45 kolom lengkap) dan ekspor client (`exportCsv()` — 13 kolom ringkas), serta mempertimbangkan sanitasi *CSV Formula Injection* (awalan `=`, `+`, `-`, `@`) pada sel teks bebas seperti `Catatan`.
4. **Ketidaksinkronan Kode Legacy vs Aktif pada Validasi Tahun:** Di `assets/app.js` masih terdapat batas minimum `min="2005"`, sedangkan pada kode aktif di `index.html` dan `server.ps1` validasi tahun sudah bebas 4 digit (`^[1-9]\d{3}$`). Hal ini mempertegas perlunya pengarsipan/penghapusan `assets/app.js` agar tidak terjadi salah rujukan.