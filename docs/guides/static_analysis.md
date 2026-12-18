# Analisis Statis APK: Apktool, JADX, dan MobSF

Panduan analisis statis aplikasi Android (tanpa menjalankan aplikasi) di lab ini. Gunakan hanya pada aplikasi yang Anda berwenang untuk diuji. Untuk analisis dinamis, lihat [frida_instrumentation.md](frida_instrumentation.md); untuk intersepsi traffic, lihat [proxy_ca_setup.md](proxy_ca_setup.md).

Ketiga alat saling melengkapi:

| Alat | Keluaran | Paling cocok untuk |
| :--- | :--- | :--- |
| **Apktool** | Smali + resource ter-decode (`AndroidManifest.xml` terbaca) | Memeriksa manifest/resource, memodifikasi dan membangun ulang APK |
| **JADX** | Kode Java/Kotlin hasil dekompilasi | Membaca logika aplikasi, mencari string, URL, kunci, dan pemakaian API |
| **MobSF** | Laporan otomatis (izin, komponen, kelemahan umum, skor) | Triase cepat sebelum analisis manual |

Alur yang disarankan: **MobSF dulu** (gambaran umum) → **Apktool** (manifest dan resource) → **JADX** (menelusuri kode pada temuan yang menarik).

---

## 1. Persiapan

```bash
mkdir -p ~/work/<nama-target> && cd ~/work/<nama-target>
cp /path/ke/target.apk app.apk
sha256sum app.apk | tee app.apk.sha256     # catat hash untuk laporan
```

Jika APK berasal dari perangkat:

```bash
adb shell pm path com.example.app           # bisa berisi beberapa baris (split APK)
adb pull /data/app/.../base.apk app.apk
```

Aplikasi dengan *split APK* perlu seluruh bagian (`base.apk` dan `split_*.apk`) dianalisis; kode utama biasanya ada di `base.apk`.

---

## 2. Apktool: manifest dan resource

```bash
apktool d app.apk -o out_apktool           # decode
apktool d app.apk -o out_apktool -f        # timpa hasil sebelumnya
```

Hasil: `AndroidManifest.xml` (teks), `res/`, `smali*/`, `assets/`, `lib/`.

Hal yang diperiksa di `AndroidManifest.xml`:

```bash
grep -nE 'debuggable|allowBackup|usesCleartextTraffic|networkSecurityConfig|testOnly' out_apktool/AndroidManifest.xml
grep -nE 'exported="true"' out_apktool/AndroidManifest.xml
grep -n 'uses-permission' out_apktool/AndroidManifest.xml
```

| Temuan | Arti |
| :--- | :--- |
| `android:debuggable="true"` | Aplikasi bisa di-debug; tidak lazim pada build rilis |
| `android:allowBackup="true"` | Data aplikasi bisa diambil lewat `adb backup` (tergantung versi Android) |
| `usesCleartextTraffic="true"` | Mengizinkan HTTP tanpa TLS |
| `exported="true"` pada activity/service/receiver/provider | Komponen bisa dipanggil aplikasi lain; periksa apakah dilindungi permission dan memvalidasi input |
| `android:networkSecurityConfig` | Buka `res/xml/network_security_config.xml`: periksa `trust-anchors` dan `pin-set` (relevan untuk [proxy_ca_setup.md](proxy_ca_setup.md)) |

Periksa juga hal berikut:
- `assets/` dan `res/raw/`: file konfigurasi, sertifikat, database yang ikut dikemas.
- `lib/<abi>/*.so`: library native; analisis lanjut dengan Ghidra.

Membangun ulang (hanya untuk pengujian pada aplikasi yang diizinkan; hasilnya **harus ditandatangani ulang**, dan tanda tangan asli hilang):

```bash
apktool b out_apktool -o rebuilt.apk
zipalign -p 4 rebuilt.apk rebuilt-aligned.apk
keytool -genkeypair -v -keystore lab.jks -alias lab -keyalg RSA -keysize 2048 -validity 10000
apksigner sign --ks lab.jks rebuilt-aligned.apk
adb install -r rebuilt-aligned.apk
```

---

## 3. JADX: membaca kode

```bash
jadx -d out_jadx app.apk                   # CLI, keluaran ke out_jadx/sources
jadx --show-bad-code -d out_jadx app.apk   # tetap tulis metode yang gagal didekompilasi
jadx-gui app.apk &                         # GUI: navigasi, cari, rename
```

Di JADX-GUI, `Ctrl+Shift+F` mencari teks di seluruh kode, `X` pada simbol menampilkan semua referensinya, dan `N` me-rename simbol hasil obfuscation agar mudah dibaca.

Pencarian awal yang berguna pada hasil CLI:

```bash
cd out_jadx/sources
grep -rnE 'https?://' . | grep -v 'schemas.android.com' | head -50     # endpoint dan URL
grep -rniE 'api[_-]?key|secret|token|password|passwd' . | head -50    # kandidat kredensial/hardcoded secret
grep -rnE 'SSLContext|TrustManager|HostnameVerifier|CertificatePinner' .   # logika TLS / pinning
grep -rnE 'MODE_WORLD_READABLE|MODE_WORLD_WRITEABLE|setJavaScriptEnabled|addJavascriptInterface' .
grep -rnE 'MessageDigest\.getInstance\("(MD5|SHA-?1)"\)|Cipher\.getInstance\("(DES|AES/ECB)' .   # kripto lemah
```

Hasil `grep` hanyalah **kandidat**. Buka konteksnya di JADX dan pastikan nilainya benar-benar dipakai dan bukan contoh, kode mati, atau library pihak ketiga.

Catatan praktis:
- Aplikasi ter-obfuscate (R8/ProGuard) menghasilkan nama seperti `a.b.c`. Mulailah dari titik yang nama aslinya tetap: string literal, nama komponen di manifest, API Android yang dipanggil.
- Jika JADX menampilkan `Code decompiled incorrectly`, baca versi smali dari Apktool untuk metode yang sama.
- Aplikasi ber-packer atau yang memuat DEX dari `assets` saat runtime tidak akan terlihat penuh secara statis; lanjutkan dengan analisis dinamis.

---

## 4. MobSF: triase otomatis

Jalankan lewat launcher yang dipasang oleh `scripts/install_optional.sh`:

```bash
mobsf            # tersedia di http://localhost:8000
```

Login bawaan MobSF adalah `mobsf` / `mobsf`; **ganti** bila instance dapat diakses dari jaringan.

Catatan: launcher ini memakai `docker run --rm` tanpa volume, sehingga **riwayat pemindaian hilang saat container berhenti**. Ekspor laporan (PDF/JSON) sebelum menutupnya, atau tambahkan volume, misalnya:

```bash
docker run -it --rm -p 127.0.0.1:8000:8000 \
  -v ~/.MobSF:/home/mobsf/.MobSF \
  opensecurity/mobile-security-framework-mobsf:latest
```

Pemakaian:
1. Buka `http://localhost:8000`, unggah `app.apk` (*Upload & Analyze*).
2. Baca ringkasan: skor, izin berbahaya, daftar komponen *exported*, hasil *Code Analysis*, *Binary Analysis*, dan *Network Security*.
3. Unduh laporan (PDF atau JSON) dan simpan bersama `app.apk.sha256`.

Cara membaca hasilnya:
- Perlakukan sebagai **daftar petunjuk**, bukan daftar kerentanan terkonfirmasi. Temuan otomatis sering berupa positif palsu atau tidak berdampak pada konteks aplikasi.
- Verifikasi tiap temuan penting secara manual di JADX/Apktool sebelum masuk laporan.
- Fitur analisis dinamis MobSF memerlukan emulator/perangkat yang terhubung dan konfigurasi tambahan; panduan ini hanya mencakup analisis statis.

---

## 5. Daftar periksa ringkas

- [ ] Hash APK dicatat; versi dan *package name* tercatat
- [ ] Pemindaian MobSF selesai dan laporan diekspor
- [ ] Manifest diperiksa: `debuggable`, `allowBackup`, cleartext, komponen *exported*, izin
- [ ] `network_security_config.xml` dan indikasi *pinning* diperiksa
- [ ] Pencarian string: URL/endpoint, kunci/token hardcoded, kripto lemah
- [ ] Library native (`lib/`) dicatat untuk analisis Ghidra
- [ ] Setiap temuan otomatis diverifikasi manual sebelum dilaporkan
