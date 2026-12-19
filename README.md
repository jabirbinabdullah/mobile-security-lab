# Mobile Application Security Laboratory

A cross-platform mobile security testing and reverse engineering laboratory setup for Android application security assessments.

---

## 📁 Repository Structure

```text
mobile-security-lab/
├── README.md                   # Project overview & roadmap
├── docs/
│   ├── audits/
│   │   ├── linux_mint_baseline.md   # Baseline audit on Linux Mint 22.3
│   │   └── windows_11_baseline.md  # Baseline audit on Windows 11
│   └── guides/
│       ├── static_analysis.md      # Apktool, JADX, MobSF static analysis
│       ├── proxy_ca_setup.md       # Root CA injection for Android 7+
│       └── frida_instrumentation.md# Frida & Objection workflow guide
├── scripts/
│   ├── setup_linux.sh              # Linux automated environment installer
│   ├── install_optional.sh         # Optional components (Ghidra, MobSF, Burp, ...)
│   ├── setup_windows.ps1           # Windows PowerShell setup script
│   └── audit_windows.ps1           # Read-only data collector for the Windows audit
├── configs/
│   ├── README.md
│   └── network_security_config_debug.xml.template
└── snippets/
    ├── list_classes.js             # Enumerate loaded classes matching a filter
    └── trace_method.js             # Trace args/return value of a target method
```

---

## 🧪 Laboratory Architecture & Tooling

| Category | Recommended Tool | Purpose |
| :--- | :--- | :--- |
| **Bridge & Management** | `adb`, `fastboot` | Android debugging, shell access, APK installation |
| **Virtualization / Emulation** | Android AVD (KVM/WHPX) / Rooted Device | Running test targets with root privileges |
| **Static Decompilation** | JADX-GUI, Apktool | Decompiling DEX/Smali and inspecting AndroidManifest.xml |
| **Native Disassembly** | Ghidra, Radare2 | Reverse engineering native `.so` shared libraries |
| **Dynamic Instrumentation** | Frida, Objection | Runtime hooking, method tracing, bypassing SSL pinning |
| **Traffic Interception** | Burp Suite Community, mitmproxy | Intercepting HTTP/HTTPS/WebSocket API endpoints |
| **Automated Auditing** | MobSF (via Docker) | Automated static and dynamic vulnerability scanning |

---

## 🚀 Getting Started

### On Linux (Linux Mint / Ubuntu):
Run the setup script to install dependencies, Java JDK, platform tools, and Python virtual environment:
```bash
chmod +x scripts/setup_linux.sh
./scripts/setup_linux.sh
```

### On Windows 11:
Run the PowerShell setup script in an elevated PowerShell session:
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\scripts\setup_windows.ps1
```

---

## 📖 Guides
- [Static Analysis (Apktool, JADX, MobSF)](docs/guides/static_analysis.md) — decompiling and triaging an APK
- [Proxy CA Setup (Android 7+)](docs/guides/proxy_ca_setup.md) — installing a Burp/mitmproxy CA into the system trust store
- [Frida & Objection Instrumentation](docs/guides/frida_instrumentation.md) — dynamic instrumentation workflow

---

## 📊 OS Comparison
See the detailed baseline reports comparing system performance, driver compatibility, and tooling convenience:
- [Linux Mint Baseline Audit](docs/audits/linux_mint_baseline.md)
- [Windows 11 Baseline Audit](docs/audits/windows_11_baseline.md)

---

## 🗺️ Roadmap

Status per 2026-12-19. Audit Linux Mint di repo ini berasal dari mesin lain, bukan server yang sekarang dipakai.

### ✅ Selesai
- [x] Struktur repo dan audit baseline Linux Mint 22.3
- [x] Installer Linux (`setup_linux.sh`, `install_optional.sh`), termasuk perbaikan Docker idempoten, URL Burp, dan folder Downloads
- [x] Panduan proxy CA dan instrumentasi Frida/Objection
- [x] Snippet Frida dasar dan template `network_security_config`

### 🔜 Berikutnya
- [x] Panduan analisis statis: JADX, Apktool, dan alur kerja MobSF
- [x] Lengkapi `setup_windows.ps1` dan tambah `audit_windows.ps1` (belum diuji di Windows)
- [ ] Jalankan `setup_windows.ps1` dan `audit_windows.ps1` di Windows 11, lalu isi `windows_11_baseline.md`

### ⏸️ Ditunda
Pengujian aplikasi mobile belum mendesak, dan server Linux yang dipakai sudah menghosting aplikasi lain dengan sumber daya terbatas (RAM sekitar 8 GiB, partisi `/` kecil, tanpa KVM). Pemasangan toolchain di server ini ditunda sampai ada kebutuhan pengujian.

- [ ] Pasang toolchain secara bertahap, bukan menjalankan kedua skrip utuh:
  1. JADX, Apktool, dan venv Frida/Objection di `/home` (tanpa `sudo`)
  2. `adb`, `apksigner`, `zipalign` lewat APT, cek dulu dengan `apt --dry-run`
- [ ] Lewati di server ini: Docker MobSF (MobSF sudah terpasang dari source), Ghidra, dan JDK 17 tambahan (JDK 21 sudah ada)
- [ ] Pasang dan verifikasi Burp Suite Community
- [ ] Selidiki KVM (`/dev/kvm` tidak ada) jika emulator AVD dibutuhkan
- [ ] Tulis audit baseline khusus mesin ini; audit Linux saat ini dibuat di mesin lain

### 💡 Nanti
- [ ] Isi bagian perbandingan Linux vs Windows setelah audit Windows selesai
- [ ] Tambah snippet Frida (mis. SSL pinning, enumerasi kelas native)
- [ ] Alur kerja end-to-end dari APK target sampai laporan temuan
