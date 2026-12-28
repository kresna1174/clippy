# Audit Clippy • 28 Desember 2026

Cakupan mencakup kode lokal kedua mode panel, clipboard, OCR, Shortcuts, Passwords, SSH, pengaturan dan instalasi. Folder Passwords dan Tunnels masih untracked saat diperiksa. Referensi baris mengikuti salinan lokal ini.

Build debug berhasil dengan peringatan AppIcon.icns belum dideklarasikan sebagai resource atau dikecualikan. swift test berhenti dengan “no tests found”. Audit UI berdasarkan kode dan alur interaksi. Aplikasi, installer, Keychain, sesi SSH dan riwayat asli pengguna tidak dijalankan atau diakses. Hanya perilaku URL di bawah yang diuji dengan data sintetis. Risiko lainnya disimpulkan dari kode.

## Prioritas rilis

### P0 • Password bisa masuk riwayat biasa

PasswordsPanel.swift 269–271 dan NotchPanelContent.swift 324–334 meneruskan hasil generator dan password ke jalur teks umum. FloatingPanelController.swift 118–125 dan NotchPanelController.swift 130–137 menulis string biasa. ClipboardMonitor.swift 21–54 membaca setiap 500 ms dan menyimpan isi serta 1.000 karakter awal sebagai preview. Jika masih ada ketika dipantau, rahasia bisa muncul di pencarian dan history.db meski kolom password di tabel passwords terenkripsi.

Pisahkan penulisan rahasia, tandai item pasteboard sebagai sensitif dalam satu operasi dan abaikan penanda tersebut sebelum parsing. Bersihkan setelah jeda hanya jika changeCount belum berubah. Beri pengguna opsi meninjau dan menghapus entri lama. Perubahan monitor hanya mencegah entri baru.

Uji dengan password dummy melalui Copy, Paste dan generator pada kedua panel. Tunggu beberapa siklus, buka ulang aplikasi dan pastikan isi maupun preview tidak ada di tabel items. Salin teks lain sebelum timer berakhir dan pastikan teks itu tetap ada.

### P1 • Paste bisa mengirim isi lama atau menuju aplikasi yang salah

ClipboardPasteboardWriter.swift 10–23 keluar tanpa status jika item sudah hilang. Kedua controller tetap menutup panel dan memanggil simulatePaste. PasteHelper.swift 4–25 mengirim ⌘V global setelah 100 ms tanpa memeriksa ulang aplikasi aktif atau isi pasteboard. Contohnya, riwayat terhapus saat panel masih memegang daftar lama.

Kembalikan hasil tulis, hentikan paste jika gagal dan tampilkan alasan. Periksa kembali aplikasi tujuan dan changeCount sebelum mengirim. Uji item hilang, pergantian fokus, perubahan clipboard dan izin Accessibility mati. Tidak boleh ada paste tak disengaja.

### P1 • Pengguna bisa kehilangan kredensial tanpa peringatan

NotchPanelContent.swift 474–478 langsung menghapus password saat Delete ditekan pada pilihan aktif. PasswordsViewModel.swift 13–24 mengabaikan kegagalan baca, simpan dan hapus. PasswordsPanel.swift 242–250 menutup formulir setelah pemanggilan simpan. PasswordStore.swift 109–126 membuka seluruh password saat reload dan mengganti kegagalan dekripsi dengan string kosong. Reload juga terjadi saat membuka panel clipboard (NotchPanelContent.swift 213–217).

Konfirmasi penghapusan dengan nama akun, pertahankan formulir saat gagal dan bedakan kondisi kosong dari kegagalan akses. Muat metadata daftar saja dan buka rahasia saat diperlukan. Uji pembatalan Delete, kegagalan tulis, serta akses Keychain ditolak. Entri lama harus tetap utuh.

### P1 • Pemulihan file tidak mempertahankan path

ClipboardMonitor.swift 49–60 memeriksa teks dahulu dan hanya menyimpan path URL pertama. ClipboardPasteboardWriter.swift 20–22 memakai URL(string:). Uji Swift lokal dengan /tmp/Invoice #1.pdf menghasilkan isFileURL false dan path /tmp/Invoice dengan spasi di akhir. URL(fileURLWithPath:) mempertahankan nama lengkap.

Utamakan tipe file eksplisit, simpan daftar URL file, dukung format path lama. Uji Finder dengan beberapa file, spasi, Unicode dan #. Pastikan URL web tetap berupa tautan.

### P1 • Status dan kendali SSH bisa tidak sesuai proses

SSHTunnelManager.swift 63–102 menganggap proses hidup setelah 1,2 detik sebagai koneksi berhasil. Saat disconnect lalu reconnect cepat, callback proses lama dapat menghapus proses baru dari dictionary karena hanya memeriksa ID tunnel. UI bisa kehilangan kemampuan menghentikan proses baru.

Periksa identitas proses atau generasi sesi di semua callback, termasuk timer dan pembaruan UI. Tampilkan Connecting sampai ada bukti forwarding siap. Uji koneksi lambat, port terpakai dan reconnect cepat dengan proses tiruan. Disconnect terakhir harus menghentikan sesi terbaru.

## UI dan pengalaman penggunaan

| Prioritas | Masalah dan bukti | Perbaikan dan kriteria lulus |
|---|---|---|
| P1 | Launch at login mengatur SMAppService saja (SettingsView.swift 113–122). install.sh juga memasang LaunchAgent dengan RunAtLoad dan KeepAlive. Toggle off bisa tetap membuka aplikasi saat login dan Quit bisa diikuti relaunch. | Gunakan satu mekanisme, migrasikan agent lama, tampilkan kegagalan. Uji login ulang setelah toggle off dan pastikan Quit bertahan. |
| P2 | Gambar yang dipin bisa selalu membuka OCR meski salinan terbaru teks. NotchPanelContent.swift 218 memilih item pertama dari urutan pin dahulu di ClipboardStore.swift 81–87. | Gunakan waktu salin terbaru terlepas dari pin atau ingat tab pilihan. Uji pin gambar lalu salin teks. |
| P2 | Slider MB berubah tetapi batas aktif bersifat tetap sejak startup. Used hanya dihitung saat tampilan muncul (SettingsView.swift 85–110, AppDelegate.swift 41–45 dan 113–115, ClipboardStore.swift 5–22). | Terapkan batas saat slider selesai digeser, beri peringatan sebelum penghapusan dan perbarui pemakaian setelah Clear. Jelaskan jika pin melebihi batas. |
| P2 | Ikon disembunyikan dan klik hanya dipantau pada layar dengan notch (MenuBarController.swift 12–29). Pengguna monitor eksternal harus mengetahui ⌘⇧V. | Tampilkan petunjuk pertama kali dan opsi ikon menu dengan Open, Settings dan Quit. Uji akses tanpa notch dan tanpa hotkey. |
| P2 | Lima tab, Settings dan Clear berbagi satu baris dengan panel floating 480 pt (NotchPanelContent.swift 90–129, FloatingPanelWindow.swift 4). Navigasi panah dari search hanya menangani Clipboard dan Passwords (NotchPanelContent.swift 369). | Verifikasi pemotongan label secara visual, uji VoiceOver dan fokus keyboard di semua tab. Sediakan akses keyboard ke aksi utama dan menu tambahan bila ruang sempit. |

## Sistem dan pemeliharaan

- ClipboardMonitor.swift 19–38 dan 62–85 melakukan konversi PNG dan OCR sinkron di antrean polling. Salinan di antara dua pembacaan dapat terlewat. Pisahkan OCR dari pencatatan awal, batasi antrean dan kaitkan hasil ke ID aktual setelah deduplikasi. Uji gambar besar diikuti beberapa teks dan ukur waktu sampai hasil terlihat.
- AppDelegate.swift 41–50 menghentikan seluruh aplikasi bila salah satu store gagal dibuka. Tampilkan opsi pemulihan tanpa menghapus database. Uji migrasi gagal pada salinan database sementara.
- PanelCoordinator.swift dan AppDelegate.swift sudah merujuk modul baru. Sertakan keempat direktori untracked saat menyiapkan commit. Verifikasi build dari checkout bersih. Tambahkan target XCTest dengan database sementara, pasteboard terpisah dan proses SSH tiruan. Prioritaskan regresi P0 dan P1.
- Pertahankan proyeksi ClipboardItemSummary yang mengecualikan blob konten, thumbnail kecil, serta deduplikasi yang mempertahankan pin. Tambahkan tes agar perilaku ini tidak berubah.

## Urutan pengerjaan

1. Tutup jalur kebocoran password dan validasi tujuan paste. Tambahkan tes sebelum mendistribusikan fitur Passwords.
2. Lindungi aksi hapus dan simpan, perbaiki pemulihan file, siklus proses SSH dan autostart.
3. Selaraskan preferensi dengan keadaan aplikasi, uji keyboard, VoiceOver, multimonitor dan tampilan kedua panel pada Mac uji.
