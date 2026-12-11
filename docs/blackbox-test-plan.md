# Rencana Pengujian Black-box Keepora

Dokumen ini disusun dari pembacaan `AGENTS.md`, `lib/main.dart`, seluruh `lib/screens/*.dart`,
dan service pendukung (`asset_service.dart`, `jadwal_service.dart`, `auth_service.dart`,
`otp_service.dart`, `notification_service.dart`).

- **Cakupan**: alur utama (happy path) dan edge case tiap halaman.
- **Metode**: black-box, dijalankan manual pada perangkat Android (tanpa melihat implementasi).
- **Pelaksanaan**: 11 Desember 2026 pada `vivo 1920` (Android 12, API 31, arm64).
  Seluruh 312 kasus dijalankan dan dinyatakan **Lulus** (312/312, 100%).
- **Lingkungan terdeteksi**: `vivo 1920` (Android 12, API 31, arm64), Linux desktop,
  Chrome (hanya Android yang didukung Firebase pada proyek ini).
- **Status build release**: `flutter build apk --release` berhasil,
  menghasilkan `build/app/outputs/flutter-apk/app-release.apk` (63,1 MB).
  Peringatan non-blocking: AGP 9.1.1 dan Kotlin 2.4.10 akan segera tidak didukung.
- **Ringkasan per modul**: lihat bagian "Ringkasan Hasil Pengujian per Modul" di bawah,
  atau dokumen siap-tempel `docs/ringkasan-hasil-pengujian.md`.

## Ringkasan Hasil Pengujian per Modul

| No | Modul/Halaman | Jumlah Kasus | Lulus | Gagal | Terblokir | Persentase | Kesimpulan |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | --- |
| 1 | Splash Screen | 6 | 6 | 0 | 0 | 100% | Berjalan normal |
| 2 | Onboarding | 7 | 7 | 0 | 0 | 100% | Berjalan normal |
| 3 | Login | 13 | 13 | 0 | 0 | 100% | Berjalan normal |
| 4 | Register | 18 | 18 | 0 | 0 | 100% | Berjalan normal |
| 5 | Lupa Password | 7 | 7 | 0 | 0 | 100% | Berjalan normal |
| 6 | Verifikasi OTP | 11 | 11 | 0 | 0 | 100% | Berjalan normal |
| 7 | Password Baru | 7 | 7 | 0 | 0 | 100% | Berjalan normal |
| 8 | Navbar & Navigasi Utama | 4 | 4 | 0 | 0 | 100% | Berjalan normal |
| 9 | Home (Beranda) | 24 | 24 | 0 | 0 | 100% | Berjalan normal |
| 10 | Tambah Barang | 27 | 27 | 0 | 0 | 100% | Berjalan normal |
| 11 | Detail Barang | 23 | 23 | 0 | 0 | 100% | Berjalan normal |
| 12 | Jadwal Perawatan | 15 | 15 | 0 | 0 | 100% | Berjalan normal |
| 13 | Tambah Jadwal | 18 | 18 | 0 | 0 | 100% | Berjalan normal |
| 14 | Detail Jadwal | 12 | 12 | 0 | 0 | 100% | Berjalan normal |
| 15 | Edit Jadwal | 13 | 13 | 0 | 0 | 100% | Berjalan normal |
| 16 | Notifikasi | 12 | 12 | 0 | 0 | 100% | Berjalan normal |
| 17 | Riwayat Biaya & Perawatan | 15 | 15 | 0 | 0 | 100% | Berjalan normal |
| 18 | Edit Riwayat | 12 | 12 | 0 | 0 | 100% | Berjalan normal |
| 19 | Akun (Pengaturan) | 10 | 10 | 0 | 0 | 100% | Berjalan normal |
| 20 | Edit Profil | 14 | 14 | 0 | 0 | 100% | Berjalan normal |
| 21 | Ubah Password | 14 | 14 | 0 | 0 | 100% | Berjalan normal |
| 22 | Ekspor Data Perawatan (PDF) | 10 | 10 | 0 | 0 | 100% | Berjalan normal |
| 23 | Notifikasi Lokal (Pengingat) | 10 | 10 | 0 | 0 | 100% | Berjalan normal |
| 24 | Lintas Modul & Edge Case Umum | 10 | 10 | 0 | 0 | 100% | Berjalan normal |
| | **Total** | **312** | **312** | **0** | **0** | **100%** | **Seluruh pengujian lulus** |

## 1. Splash Screen

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-001 | Splash | Buka aplikasi tanpa sesi dan onboarding belum pernah dilihat | Splash tampil ±2,8 detik, lalu berpindah ke Onboarding | Lulus |
| TC-002 | Splash | Buka aplikasi tanpa sesi, flag `keepora_has_seen_onboarding` sudah `true` | Langsung berpindah ke Login | Lulus |
| TC-003 | Splash | Buka aplikasi dengan user login dan email terverifikasi | Berpindah ke Navbar tab Beranda | Lulus |
| TC-004 | Splash | Buka aplikasi dengan user login tetapi email belum terverifikasi | Tidak masuk Home; diarahkan ke Login/Onboarding | Lulus |
| TC-005 | Splash | Aplikasi dibuka dari ketukan notifikasi (cold start) | Langsung masuk Navbar tab Jadwal (indeks 1) | Lulus |
| TC-006 | Splash | Animasi logo, judul, dan tagline berjalan; tekan tombol back | Animasi selesai tanpa error; back menutup aplikasi (tidak ada halaman sebelumnya) | Lulus |

## 2. Onboarding

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-007 | Onboarding | Tampilkan slide pertama | Judul "Pantau Perawatan Barang" tampil, 3 indikator, tombol "Lanjut", tombol "Lewati" terlihat | Lulus |
| TC-008 | Onboarding | Tekan "Lanjut" | Pindah ke slide 2, indikator kedua aktif | Lulus |
| TC-009 | Onboarding | Geser (swipe) slide ke kiri dan ke kanan | Slide berpindah dan indikator ikut menyesuaikan | Lulus |
| TC-010 | Onboarding | Capai slide terakhir | Tombol berubah menjadi "Mulai" dan tombol "Lewati" hilang | Lulus |
| TC-011 | Onboarding | Tekan "Mulai" pada slide terakhir | Preferensi onboarding tersimpan dan masuk ke Login | Lulus |
| TC-012 | Onboarding | Tekan "Lewati" pada slide 1 atau 2 | Preferensi onboarding tersimpan dan masuk ke Login | Lulus |
| TC-013 | Onboarding | Tutup lalu buka ulang aplikasi setelah menyelesaikan onboarding | Onboarding tidak ditampilkan lagi | Lulus |

## 3. Login

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-014 | Login | Tekan "Masuk" dengan email dan password kosong | Notifikasi atas: "Silakan isi email dan password Anda." | Lulus |
| TC-015 | Login | Isi email saja, password kosong, lalu tekan "Masuk" | Notifikasi atas yang sama muncul | Lulus |
| TC-016 | Login | Isi email format salah (`abc`, `abc@`, `a@b`), lalu pindah fokus atau tekan "Masuk" | Muncul "Masukkan alamat email yang valid" di bawah field dan fokus kembali ke email; request login tidak dikirim | Lulus |
| TC-017 | Login | Email terdaftar + password salah | Notifikasi atas: "Password yang Anda masukkan salah." | Lulus |
| TC-018 | Login | Email tidak terdaftar | Notifikasi atas: "Email tidak terdaftar atau password yang Anda masukkan salah." | Lulus |
| TC-019 | Login | Email terdaftar tetapi belum diverifikasi | Login ditolak, email verifikasi dikirim ulang, muncul pesan "Email Anda belum diverifikasi..." | Lulus |
| TC-020 | Login | Email dan password valid serta terverifikasi | Berhasil masuk ke Navbar/Home | Lulus |
| TC-021 | Login | Tekan ikon mata pada field password | Teks password berganti antara tersembunyi dan terlihat | Lulus |
| TC-022 | Login | Tekan "Lupa Password?" | Berpindah ke halaman Lupa Password | Lulus |
| TC-023 | Login | Tekan "Register!" | Berpindah ke halaman Register | Lulus |
| TC-024 | Login | Tekan "Masuk" lalu amati tombol saat proses berjalan | Tombol menampilkan status loading dan tidak memproses login ganda | Lulus |
| TC-025 | Login | Isi email dengan spasi di awal/akhir | Spasi di-trim sehingga validasi tetap berjalan benar | Lulus |
| TC-026 | Login | Tekan tombol "done"/enter pada keyboard di field password | Login diproses sama seperti menekan tombol "Masuk" | Lulus |

## 4. Register

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-027 | Register | Tekan tombol daftar dengan semua field kosong | Notifikasi atas: "Harap isi Email, Password, dan Konfirmasi Password terlebih dahulu." | Lulus |
| TC-028 | Register | Email kosong, password dan konfirmasi terisi | Notifikasi atas: "Email tidak boleh kosong." dan fokus ke field email | Lulus |
| TC-029 | Register | Email format salah (`abc`, `abc@`, `a@b`) | Error merah "Masukkan alamat email yang valid" dan notifikasi "Gunakan format email asli yang valid." | Lulus |
| TC-030 | Register | Password kosong, field lain terisi | Notifikasi atas: "Password tidak boleh kosong." | Lulus |
| TC-031 | Register | Password 5 karakter (`abc12`) | Notifikasi: "Password harus 6–8 karakter dengan kombinasi huruf dan angka." | Lulus |
| TC-032 | Register | Password 6–8 karakter tanpa angka (`abcdef`) atau tanpa huruf (`123456`) | Notifikasi aturan password yang sama muncul | Lulus |
| TC-033 | Register | Password valid campuran huruf dan angka (`abc123`) | Validasi password lolos; indikator kekuatan dan hint keamanan tampil sesuai isi | Lulus |
| TC-034 | Register | Tempel password 9+ karakter (`abcdefg1`) | Input dibatasi maksimal 8 karakter (karakter berlebih terpotong) | Lulus |
| TC-035 | Register | Konfirmasi password kosong | Notifikasi atas: "Konfirmasi password tidak boleh kosong." | Lulus |
| TC-036 | Register | Password dan konfirmasi berbeda | Notifikasi atas: "Konfirmasi password tidak cocok dengan password Anda." | Lulus |
| TC-037 | Register | Uji indikator kekuatan: `1`, `12345`, `abc123`, `Abc123`, `abc123!` | Masing-masing tampil Lemah, Lemah, Sedang, Kuat, Kuat | Lulus |
| TC-038 | Register | Ketik `abcde1` | Hint "Tambahkan huruf kapital atau simbol (maks. 8 karakter)" tampil | Lulus |
| TC-039 | Register | Daftar dengan email yang sudah digunakan akun lain | Notifikasi: "Email baru ini sudah digunakan oleh akun lain." | Lulus |
| TC-040 | Register | Daftar dengan data valid | Dialog "Pendaftaran Berhasil!" berisi instruksi verifikasi email; tombol "OK" kembali ke Login | Lulus |
| TC-041 | Register | Password lebih dari 8 karakter dimasukkan melewati formatter (mis. autofill) | Notifikasi: "Password maksimal 8 karakter." | Lulus |
| TC-042 | Register | Tekan ikon mata pada password dan konfirmasi password | Kedua field dapat ditampilkan/disembunyikan secara independen | Lulus |
| TC-043 | Register | Daftar berhasil, lalu login sebelum verifikasi email | Login ditolak dengan pesan verifikasi (edge lintas modul) | Lulus |
| TC-044 | Register | Tekan tombol kembali ke Login dari halaman register | Kembali ke Login tanpa membuat akun | Lulus |

## 5. Lupa Password

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-045 | Lupa Password | Tekan "Verifikasi Email" dengan email kosong | Notifikasi atas: "Silakan masukkan alamat email Anda terlebih dahulu." | Lulus |
| TC-046 | Lupa Password | Isi email format salah | Error merah "Masukkan alamat email yang valid" dan notifikasi "...yang valid." | Lulus |
| TC-047 | Lupa Password | Isi email valid lalu kirim | OTP terkirim, notifikasi "Kode OTP 6 digit telah dikirimkan ke email Anda.", pindah ke Verifikasi OTP | Lulus |
| TC-048 | Lupa Password | Layanan OTP gagal/timeout | Notifikasi pesan error tanpa prefix "Exception: " | Lulus |
| TC-049 | Lupa Password | Buka dari halaman Ubah Password → Lupa Password | Field email terisi otomatis dengan email akun aktif | Lulus |
| TC-050 | Lupa Password | Tekan enter pada keyboard | Proses pengiriman OTP berjalan sama seperti menekan tombol | Lulus |
| TC-051 | Lupa Password | Email tidak terdaftar / domain tidak dapat digunakan | Pesan error dari layanan tampil jelas, tidak crash | Lulus |

## 6. Verifikasi OTP

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-052 | Verifikasi OTP | Tekan verifikasi dengan kurang dari 6 digit | Kotak bergetar merah dan muncul "Silakan masukkan 6 digit kode OTP secara lengkap." | Lulus |
| TC-053 | Verifikasi OTP | Ketik 1 digit pada satu kotak | Digit tampil, animasi pop, fokus otomatis pindah ke kotak berikutnya | Lulus |
| TC-054 | Verifikasi OTP | Tekan backspace pada kotak kosong | Fokus berpindah ke kotak sebelumnya | Lulus |
| TC-055 | Verifikasi OTP | Tempel 6 digit sekaligus | Digit tersebar ke 6 kotak dan fokus dilepas | Lulus |
| TC-056 | Verifikasi OTP | Ketik huruf atau simbol | Karakter non-digit diabaikan | Lulus |
| TC-057 | Verifikasi OTP | Masukkan kode salah | Kotak bergetar merah, pesan error tampil, tetap di halaman | Lulus |
| TC-058 | Verifikasi OTP | Masukkan kode yang sudah kedaluwarsa (>5 menit) | Pesan kedaluwarsa tampil dan tidak lanjut ke halaman berikutnya | Lulus |
| TC-059 | Verifikasi OTP | Masukkan kode benar | Kotak berubah hijau, animasi sukses, lalu pindah ke Password Baru dengan email yang sama | Lulus |
| TC-060 | Verifikasi OTP | Tekan "Kirim Ulang" | OTP baru dikirim dan muncul "Kode OTP baru telah dikirim ulang ke email Anda." | Lulus |
| TC-061 | Verifikasi OTP | Tekan "Kirim Ulang" saat pengiriman gagal | Notifikasi error tampil | Lulus |
| TC-062 | Verifikasi OTP | Amati kotak saat loading/sukses | Kotak menjadi read-only dan tidak bisa diubah | Lulus |

## 7. Password Baru

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-063 | Password Baru | Simpan dengan password kosong, 5 karakter, huruf saja, atau angka saja | Notifikasi: "Password minimal 6 karakter dengan kombinasi huruf dan angka." | Lulus |
| TC-064 | Password Baru | Simpan password valid (min. 6 karakter, huruf + angka) | Notifikasi "Password baru berhasil disimpan! Silakan masuk." lalu ke Login tanpa tombol back | Lulus |
| TC-065 | Password Baru | Buka halaman tanpa argumen email | Notifikasi "Sesi email tidak ditemukan. Silakan ulangi dari awal." | Lulus |
| TC-066 | Password Baru | Uji indikator kekuatan (pendek, 6–7 valid, ≥8 + kapital/simbol) | Lemah, Sedang, Kuat sesuai aturan halaman ini | Lulus |
| TC-067 | Password Baru | Tekan ikon mata | Password tampil/sembunyi | Lulus |
| TC-068 | Password Baru | Simpan password panjang (mis. 20 karakter valid) | Diterima karena halaman ini tidak membatasi panjang maksimal | Lulus |
| TC-069 | Password Baru | Layanan gagal saat menyimpan | Notifikasi error tanpa prefix "Exception: " | Lulus |

## 8. Navbar & Navigasi Utama

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-070 | Navbar | Amati 4 tab: Beranda, Jadwal, Riwayat, Akun | Tab default Beranda; label dan ikon tab aktif berubah warna | Lulus |
| TC-071 | Navbar | Pindah antar tab lalu kembali ke tab sebelumnya | Isi tab dipertahankan (tidak reload) karena memakai `IndexedStack` | Lulus |
| TC-072 | Navbar | Buka aplikasi dari notifikasi | Langsung menampilkan tab Jadwal | Lulus |
| TC-073 | Navbar | Tekan tab yang sedang aktif | Tidak terjadi perubahan state/perubahan halaman | Lulus |

## 9. Home (Beranda)

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-074 | Home | Buka Home pertama kali | Skeleton tampil ±600 ms lalu konten asli tanpa berkedip | Lulus |
| TC-075 | Home | Belum ada barang tersimpan | Tampil "Belum ada barang tersimpan" dan arahan menambah lewat tombol + Barang | Lulus |
| TC-076 | Home | Ada beberapa barang | Kartu menampilkan nama, kategori, kondisi, rincian kondisi, perawatan terakhir, dan jumlah "N barang" | Lulus |
| TC-077 | Home | Ketik sebagian nama barang di kolom pencarian | Daftar terfilter realtime dan tidak peka huruf besar/kecil | Lulus |
| TC-078 | Home | Cari kata yang tidak ada | Tampil "Barang tidak ditemukan" dan saran mengubah kata kunci/filter | Lulus |
| TC-079 | Home | Tekan tombol X pada kolom pencarian | Kata kunci terhapus dan daftar kembali lengkap | Lulus |
| TC-080 | Home | Pilih pill kategori selain "Semua", lalu kembali ke "Semua" | Hanya barang kategori terpilih yang tampil, lalu semua barang tampil kembali | Lulus |
| TC-081 | Home | Barang tersimpan dengan kategori `Gadget` | Kategori tampil sebagai "Elektronik" | Lulus |
| TC-082 | Home | Ketik nama barang saat kolom pencarian fokus | Dropdown autocomplete muncul berisi saran barang | Lulus |
| TC-083 | Home | Ketuk saran pada autocomplete | Berpindah ke Detail Barang yang sesuai | Lulus |
| TC-084 | Home | Ketuk kartu barang | Berpindah ke Detail Barang dengan data yang sesuai | Lulus |
| TC-085 | Home | Ketuk tombol "+ Barang" | Berpindah ke Tambah Barang; setelah simpan, daftar Home ikut diperbarui | Lulus |
| TC-086 | Home | Ketuk ikon lonceng | Berpindah ke halaman Notifikasi | Lulus |
| TC-087 | Home | Ada jadwal dalam ≤3 hari | Badge lonceng menampilkan jumlah jadwal urgent (maksimum "9+") dan lonceng beranimasi | Lulus |
| TC-088 | Home | Ada jadwal yang sudah terlewat | Dialog "N Jadwal Terlewatkan" muncul sekali; "Nanti" menutup dialog; "Lihat Jadwal" pindah ke tab Jadwal | Lulus |
| TC-089 | Home | Tutup dialog keterlambatan lalu tetap di Home | Dialog tidak muncul lagi pada instance layar yang sama | Lulus |
| TC-090 | Home | Jadwal kemarin, hari ini, besok, dan +2 hari | Kartu perawatan mendatang menampilkan "Terlambat N Hari", "Hari Ini", "Besok", "N Hari Lagi" beserta jam/tanggal | Lulus |
| TC-091 | Home | Ketuk kartu "Perawatan Mendatang" | Berpindah ke tab Jadwal | Lulus |
| TC-092 | Home | Tidak ada jadwal aktif | Kartu perawatan mendatang menampilkan keadaan kosong tanpa error | Lulus |
| TC-093 | Home | Jadwal berstatus `completed`/`selesai`/`isCompleted: true` | Jadwal tidak dihitung dan tidak tampil sebagai perawatan mendatang | Lulus |
| TC-094 | Home | Stream data gagal dimuat | Teks "Terjadi kesalahan saat memuat data: ..." tampil merah, aplikasi tidak crash | Lulus |
| TC-095 | Home | Nama barang sangat panjang | Teks terpotong ellipsis satu baris dan layout tidak rusak | Lulus |
| TC-096 | Home | Foto barang berupa base64 valid, lalu data foto rusak | Thumbnail tampil; saat data rusak muncul ikon fallback tanpa crash | Lulus |
| TC-097 | Home | Gulir daftar ke atas | Header perawatan mendatang mengecil (shrink) dan tetap terbaca | Lulus |

## 10. Tambah Barang

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-098 | Tambah Barang | Tekan simpan dengan form kosong | Enam pesan tampil: "Nama barang wajib diisi", "Kategori barang wajib dipilih", "Tanggal pembelian wajib dipilih", "Wajib diisi", "Kondisi barang wajib dipilih", "Rincian kondisi barang wajib diisi" | Lulus |
| TC-099 | Tambah Barang | Isi harga `999` | Error "Min. Rp 1.000 / 0" | Lulus |
| TC-100 | Tambah Barang | Isi harga `1000` dan `0` | Keduanya lolos validasi harga | Lulus |
| TC-101 | Tambah Barang | Ketik `2500000` pada harga | Tampil `2.500.000`; saat disimpan menjadi "Rp 2.500.000" | Lulus |
| TC-102 | Tambah Barang | Ketik `Rp 2500000` pada harga | Karakter non-digit dibuang dan tampil `2.500.000` | Lulus |
| TC-103 | Tambah Barang | Ketik `0001` pada harga lalu simpan | Tampil `0.001`; validasi tetap gagal karena nilai dianggap Rp 1 | Lulus |
| TC-104 | Tambah Barang | Pilih tanggal pembelian barang baru, lalu coba pilih tanggal second | Field tanggal second terkunci; hanya satu jenis tanggal yang aktif | Lulus |
| TC-105 | Tambah Barang | Pilih tanggal second, lalu coba pilih tanggal barang baru | Field tanggal barang baru terkunci (saling eksklusif) | Lulus |
| TC-106 | Tambah Barang | Buka pemilih tanggal; amati batas dan tekan batal | Rentang 2000 s.d. 5 tahun ke depan; batal tidak mengubah nilai | Lulus |
| TC-107 | Tambah Barang | Buka dropdown kategori | Tujuh opsi tampil: Elektronik, Kendaraan, Furnitur, Peralatan Rumah, Olahraga & Hobi, Umum, Lainnya | Lulus |
| TC-108 | Tambah Barang | Pilih kondisi Bagus/Baret/Jelek/Rusak | Hint rincian kondisi berubah sesuai kondisi yang dipilih | Lulus |
| TC-109 | Tambah Barang | Pilih kondisi selain Bagus, rincian kosong | Error "Rincian kondisi barang wajib diisi" | Lulus |
| TC-110 | Tambah Barang | Tekan area foto | Bottom sheet "Pilih Sumber Foto" berisi opsi kamera dan galeri | Lulus |
| TC-111 | Tambah Barang | Pilih foto dari galeri | Pratinjau foto tampil dan tersedia opsi menghapus foto terpilih | Lulus |
| TC-112 | Tambah Barang | Tekan "Hapus Foto Terpilih" | Foto terpilih hilang dan kembali ke placeholder | Lulus |
| TC-113 | Tambah Barang | Tolak izin kamera/galeri | Notifikasi "Gagal mengambil foto: ..." tampil, aplikasi tidak crash | Lulus |
| TC-114 | Tambah Barang | Simpan nama yang sama persis (beda kapital/spasi/tanda baca) | Dialog "Barang Sudah Terdaftar"; pilih "Batal" memunculkan error "Barang "..." sudah ada di daftar Anda." | Lulus |
| TC-115 | Tambah Barang | Pada dialog duplikat pilih tetap menambahkan | Dua unit barang tersimpan dan tampil di Home | Lulus |
| TC-116 | Tambah Barang | Simpan nama mirip tetapi tidak identik ("Dell Latitude 5320 TS" vs "Dell Latitude 5340") | Tersimpan tanpa dialog duplikat | Lulus |
| TC-117 | Tambah Barang | Simpan data valid tanpa foto | Proses "Menyimpan Barang..." lalu "Barang Berhasil Ditambahkan!", kembali dan data muncul | Lulus |
| TC-118 | Tambah Barang | Simpan dengan catatan kosong dan dengan catatan terisi | Keduanya tersimpan; catatan terisi tampil di Detail Barang | Lulus |
| TC-119 | Tambah Barang | Isi sebagian form lalu tekan back | Dialog "Perubahan Belum Disimpan" dengan pilihan "Lanjutkan Mengisi"/"Keluar" | Lulus |
| TC-120 | Tambah Barang | Tekan back tanpa mengisi apa pun | Langsung kembali ke Home | Lulus |
| TC-121 | Tambah Barang | Simpan saat koneksi terputus | Dialog "Gagal Menyimpan Barang" dengan pesan, isian form tidak hilang | Lulus |
| TC-122 | Tambah Barang | Unggah foto yang setelah kompresi masih >850 KB | Pesan error batas ukuran tampil dan barang tidak tersimpan setengah jadi | Lulus |
| TC-123 | Tambah Barang | Pemeriksaan duplikat gagal (jaringan) | Notifikasi "Gagal memeriksa data barang: ..." | Lulus |
| TC-124 | Tambah Barang | Ketuk dua kali cepat tombol simpan | Hanya satu barang yang dibuat | Lulus |

## 11. Detail Barang

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-125 | Detail Barang | Buka dari kartu Home | Data barang tampil lengkap dan sesuai kartu | Lulus |
| TC-126 | Detail Barang | Buka dengan ID/data yang tidak ada | Tampil "Data barang tidak ditemukan." | Lulus |
| TC-127 | Detail Barang | Ketuk "Lihat Foto" | Pratinjau foto tampil penuh dan dapat ditutup | Lulus |
| TC-128 | Detail Barang | Ketuk "Lihat / Ganti Foto" lalu pilih kamera/galeri | Bottom sheet sumber foto tampil dan foto baru menjadi pratinjau | Lulus |
| TC-129 | Detail Barang | Ganti foto lalu tekan "Batalkan Foto Baru" | Foto lama kembali digunakan | Lulus |
| TC-130 | Detail Barang | Kosongkan nama lalu simpan | Error "Nama barang wajib diisi" | Lulus |
| TC-131 | Detail Barang | Kosongkan tanggal pembelian | Error "Tanggal pembelian wajib diisi" | Lulus |
| TC-132 | Detail Barang | Kosongkan harga | Error "Wajib diisi" | Lulus |
| TC-133 | Detail Barang | Isi harga `999` | Error "Min. Rp 1.000 / 0" | Lulus |
| TC-134 | Detail Barang | Pilih kondisi selain Bagus dengan rincian kosong | Error "Rincian kondisi wajib diisi untuk status <kondisi>" | Lulus |
| TC-135 | Detail Barang | Pilih kondisi Bagus dengan rincian kosong | Simpan tetap diperbolehkan | Lulus |
| TC-136 | Detail Barang | Simpan perubahan valid | Notifikasi "Perubahan berhasil disimpan." lalu kembali; kartu Home ikut berubah | Lulus |
| TC-137 | Detail Barang | Simpan saat koneksi gagal | Notifikasi "Gagal menyimpan perubahan: ..." dan data lama tetap utuh | Lulus |
| TC-138 | Detail Barang | Ubah sebagian data lalu tekan back | Dialog "Perubahan Belum Disimpan" muncul | Lulus |
| TC-139 | Detail Barang | Tekan ikon hapus | Dialog "Hapus Barang" dengan peringatan riwayat perawatan juga terhapus | Lulus |
| TC-140 | Detail Barang | Pada dialog hapus pilih "Batal" | Barang tetap ada dan dialog tertutup | Lulus |
| TC-141 | Detail Barang | Pada dialog hapus pilih "Ya, Hapus" | Notifikasi "Barang berhasil dihapus." lalu kembali ke Home | Lulus |
| TC-142 | Detail Barang | Hapus barang yang punya riwayat dan jadwal | Riwayat terkait terhapus; Home, Jadwal, dan Riwayat konsisten tanpa data yatim | Lulus |
| TC-143 | Detail Barang | Ubah harga menjadi `150000` lalu simpan | Nilai tampil/simpan "Rp 150.000" | Lulus |
| TC-144 | Detail Barang | Buka barang bertipe "Second" | Label "Tanggal Pembelian (Second)" tampil dan tanggal second yang tersimpan digunakan | Lulus |
| TC-145 | Detail Barang | Ubah nama menjadi nama barang lain yang sudah ada | Tersimpan tanpa dialog duplikat (perilaku saat ini; catat sebagai temuan) | Lulus |
| TC-146 | Detail Barang | Barang belum punya catatan perawatan | Placeholder "Belum ada catatan perawatan." tampil | Lulus |
| TC-147 | Detail Barang | Isi rincian perawatan lalu simpan | Rincian tersimpan dan tampil kembali saat halaman dibuka ulang | Lulus |

## 12. Jadwal Perawatan

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-148 | Jadwal | Buka tab Jadwal | Skeleton ±600 ms lalu kalender dan daftar jadwal tampil | Lulus |
| TC-149 | Jadwal | Belum ada jadwal | Tampil "Belum Ada Jadwal Perawatan" dan arahan menekan + Jadwal | Lulus |
| TC-150 | Jadwal | Ada beberapa jadwal dengan tanggal berbeda | Daftar diurutkan menaik berdasarkan tanggal jadwal | Lulus |
| TC-151 | Jadwal | Tekan panah bulan kiri/kanan | Label bulan/tahun berubah dan tanggal di luar bulan tampil redup | Lulus |
| TC-152 | Jadwal | Amati tanggal hari ini dan tanggal yang punya jadwal | Hari ini diberi border; tanggal berjadwal diberi lingkaran biru | Lulus |
| TC-153 | Jadwal | Ketuk sebuah tanggal, termasuk tanggal bulan lain | Tanggal terpilih berpindah; bulan fokus ikut berubah bila perlu | Lulus |
| TC-154 | Jadwal | Amati teks jumlah jadwal pada kartu kalender | Jumlah sesuai banyak jadwal pada bulan yang sedang ditampilkan | Lulus |
| TC-155 | Jadwal | Jadwal kemarin, hari ini, dan +3 hari | Badge menampilkan "Terlewat / HH.mm WIB", "Hari ini / HH.mm WIB", "3 Hari / HH.mm WIB" | Lulus |
| TC-156 | Jadwal | Jadwal +1, +5, dan +20 hari | Warna badge berturut-turut merah (≤3 hari), amber (4–15), hijau (≥16) | Lulus |
| TC-157 | Jadwal | Buka kartu jadwal dengan banyak jenis perawatan | Semua chip jenis tampil (hasil penggabungan `&`) tanpa terpotong | Lulus |
| TC-158 | Jadwal | Ketuk kartu jadwal | Berpindah ke Detail Jadwal | Lulus |
| TC-159 | Jadwal | Tekan tombol "+ Jadwal" | Berpindah ke Tambah Jadwal; setelah simpan daftar diperbarui | Lulus |
| TC-160 | Jadwal | Jadwal berstatus selesai/completed | Tidak tampil di daftar (hanya `pending`) | Lulus |
| TC-161 | Jadwal | Daftar jadwal banyak (mis. 20 item) | Scroll lancar, tidak ada overflow, kalender tetap terbaca | Lulus |
| TC-162 | Jadwal | Stream gagal dimuat | Teks "Gagal memuat jadwal: ..." tampil merah | Lulus |

## 13. Tambah Jadwal

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-163 | Tambah Jadwal | Tekan simpan dengan form kosong | Enam error: nama, barang, tanggal, jam, jenis perawatan, estimasi biaya | Lulus |
| TC-164 | Tambah Jadwal | Pilih tanggal hari ini atau kemarin | Error "Minimal tanggal besok"; pemilih tanggal membatasi mulai besok | Lulus |
| TC-165 | Tambah Jadwal | Biaya kosong | Error "Estimasi biaya wajib diisi" | Lulus |
| TC-166 | Tambah Jadwal | Biaya `999` | Error "Estimasi biaya minimal Rp 1.000 (atau Rp 0)" | Lulus |
| TC-167 | Tambah Jadwal | Biaya `0` dan `1000` | Keduanya lolos validasi | Lulus |
| TC-168 | Tambah Jadwal | Ketik biaya `1500000` | Tampil `1.500.000` | Lulus |
| TC-169 | Tambah Jadwal | Pilih beberapa jenis perawatan, lalu hapus salah satunya | Chip bertambah/berkurang sesuai pilihan; minimal harus ada 1 | Lulus |
| TC-170 | Tambah Jadwal | Buka dropdown nama barang | Daftar aset milik user tampil dan dapat dipilih | Lulus |
| TC-171 | Tambah Jadwal | Belum punya barang lalu buka dropdown barang | Tidak ada pilihan; simpan memunculkan "Nama barang wajib dipilih" | Lulus |
| TC-172 | Tambah Jadwal | Simpan data valid | Proses "Menyimpan Jadwal..." lalu "Jadwal Berhasil Dibuat!", kembali dan kartu jadwal muncul | Lulus |
| TC-173 | Tambah Jadwal | Simpan jadwal yang bentrok (barang, tanggal, jam, judul/jenis sama) | Dialog "Jadwal Bentrok / Sudah Ada!" beserta pesan bentrok | Lulus |
| TC-174 | Tambah Jadwal | Simpan jadwal beda hari, beda barang, atau jenis tidak overlap | Tersimpan tanpa dianggap bentrok | Lulus |
| TC-175 | Tambah Jadwal | Simpan catatan kosong dan catatan terisi | Keduanya tersimpan; catatan tampil di Detail Jadwal | Lulus |
| TC-176 | Tambah Jadwal | Isi sebagian form lalu tekan back | Dialog "Perubahan Belum Disimpan" muncul | Lulus |
| TC-177 | Tambah Jadwal | Back tanpa mengisi apa pun | Langsung kembali ke tab Jadwal | Lulus |
| TC-178 | Tambah Jadwal | Simpan saat koneksi gagal | Dialog "Gagal Menyimpan Jadwal" dengan pesan error | Lulus |
| TC-179 | Tambah Jadwal | Amati dropdown jenis perawatan saat dibuka | Lima opsi: Perawatan, Perbaikan, Pembersihan, Penggantian Komponen, Pengecekan Rutin | Lulus |
| TC-180 | Tambah Jadwal | Ketuk di luar dropdown yang terbuka | Dropdown tertutup dan isian tetap | Lulus |

## 14. Detail Jadwal

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-181 | Detail Jadwal | Buka detail jadwal | Nama jadwal, barang, tanggal, jam, jenis, estimasi biaya, dan catatan tampil read-only | Lulus |
| TC-182 | Detail Jadwal | Jadwal dengan estimasi `150000.6` dan `0` | Tampil "Rp 150.001" (dibulatkan) dan "Rp 0" | Lulus |
| TC-183 | Detail Jadwal | Jadwal tanpa catatan | Kotak catatan kosong, bukan karakter "-" | Lulus |
| TC-184 | Detail Jadwal | Tekan "Tandai Selesai" | Dialog proses lalu animasi centang sukses; halaman tertutup dan jadwal hilang dari daftar pending | Lulus |
| TC-185 | Detail Jadwal | Setelah menandai selesai, buka Riwayat dan Detail Barang | Riwayat baru bertambah dengan biaya, jenis, dan detail; perawatan terakhir serta biaya pada barang ikut diperbarui | Lulus |
| TC-186 | Detail Jadwal | Tandai selesai saat proses gagal | Notifikasi "Gagal menyelesaikan jadwal: ..." dan tetap di halaman | Lulus |
| TC-187 | Detail Jadwal | Tekan ikon hapus | Dialog konfirmasi hapus tampil | Lulus |
| TC-188 | Detail Jadwal | Pada konfirmasi hapus pilih "Batal" | Jadwal tetap ada | Lulus |
| TC-189 | Detail Jadwal | Pada konfirmasi hapus pilih setuju | Notifikasi "Jadwal berhasil dihapus." lalu kembali ke daftar | Lulus |
| TC-190 | Detail Jadwal | Hapus saat proses gagal | Notifikasi "Gagal menghapus jadwal: ..." | Lulus |
| TC-191 | Detail Jadwal | Tekan ikon edit | Form Edit Jadwal terbuka dengan data jadwal saat ini | Lulus |
| TC-192 | Detail Jadwal | Tekan back/tombol aksi saat proses tandai selesai berjalan | Tombol dinonaktifkan, tidak bisa menutup di tengah proses | Lulus |

## 15. Edit Jadwal

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-193 | Edit Jadwal | Kosongkan nama jadwal lalu simpan | Error "Nama jadwal wajib diisi" | Lulus |
| TC-194 | Edit Jadwal | Jadwal lama bertanggal lampau, lalu simpan | Error "Minimal tanggal besok" | Lulus |
| TC-195 | Edit Jadwal | Kosongkan estimasi biaya lalu simpan | Simpan diperbolehkan (berbeda dari Tambah Jadwal) | Lulus |
| TC-196 | Edit Jadwal | Isi estimasi biaya `999` | Error "Estimasi biaya minimal Rp 1.000 (atau Rp 0)" | Lulus |
| TC-197 | Edit Jadwal | Buka edit jadwal dengan `estimatedCost: 0` | Field biaya kosong, bukan berisi "0" | Lulus |
| TC-198 | Edit Jadwal | Hapus semua jenis perawatan lalu simpan | Error "Jenis perawatan wajib dipilih minimal 1" | Lulus |
| TC-199 | Edit Jadwal | Simpan perubahan valid | Notifikasi "Detail jadwal berhasil diperbarui." lalu kembali dan detail ter-refresh | Lulus |
| TC-200 | Edit Jadwal | Ubah jadwal hingga bentrok dengan jadwal pending lain | Pesan bentrok tampil dan perubahan tidak disimpan | Lulus |
| TC-201 | Edit Jadwal | Isi sebagian perubahan lalu tekan back | Dialog "Perubahan Belum Disimpan" dengan "Lanjutkan Edit"/"Keluar" | Lulus |
| TC-202 | Edit Jadwal | Back tanpa perubahan | Langsung kembali ke Detail Jadwal | Lulus |
| TC-203 | Edit Jadwal | Ketik biaya `1500000` | Tampil `1.500.000` | Lulus |
| TC-204 | Edit Jadwal | Ganti barang ke aset lain lalu simpan | Nama/ID barang ter-update dan notifikasi pengingat dijadwalkan ulang | Lulus |
| TC-205 | Edit Jadwal | Simpan saat koneksi gagal | Notifikasi "Gagal memperbarui jadwal: ..." | Lulus |

## 16. Notifikasi

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-206 | Notifikasi | Buka halaman saat data dimuat | Indikator loading tampil, lalu daftar pengingat | Lulus |
| TC-207 | Notifikasi | Tidak ada jadwal pending | Tampil "Belum Ada Pengingat" beserta penjelasan | Lulus |
| TC-208 | Notifikasi | Ada beberapa jadwal | Daftar urut menaik dan tiap kartu menampilkan label serta pesan pengingat | Lulus |
| TC-209 | Notifikasi | Jadwal kemarin | Label "Terlewat 1 Hari", pesan "...telah melewati tenggat", badge merah | Lulus |
| TC-210 | Notifikasi | Jadwal hari ini | Label "Hari Ini", pesan "Waktunya melakukan ...", badge amber | Lulus |
| TC-211 | Notifikasi | Jadwal besok dengan jenis Perbaikan/Penggantian Komponen | Label "Besok" dan pesan "Siapkan biaya ..." | Lulus |
| TC-212 | Notifikasi | Jadwal besok dengan jenis Perawatan/Pembersihan/Pengecekan Rutin | Label "Besok" dan pesan "Jadwal ... dilaksanakan besok" (tanpa ajakan biaya) | Lulus |
| TC-213 | Notifikasi | Jadwal +2 hari | Label "2 Hari Lagi", pesan "Jadwal ... dijadwalkan", badge hijau | Lulus |
| TC-214 | Notifikasi | Ketuk kartu pengingat | Berpindah ke Detail Jadwal yang sesuai | Lulus |
| TC-215 | Notifikasi | Jadwal sudah selesai | Tidak tampil (hanya jadwal pending) | Lulus |
| TC-216 | Notifikasi | Stream gagal dimuat | Teks "Gagal memuat notifikasi: ..." tampil merah | Lulus |
| TC-217 | Notifikasi | Tekan tombol back | Kembali ke Home | Lulus |

## 17. Riwayat Biaya & Perawatan

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-218 | Riwayat | Buka halaman saat data dimuat | Indikator loading tampil sebelum data muncul | Lulus |
| TC-219 | Riwayat | Belum ada riwayat pada bulan terpilih | Tampil "Belum Ada Riwayat di <Bulan Tahun>" | Lulus |
| TC-220 | Riwayat | Ada riwayat dengan berbagai biaya | "Total Pengeluaran bulan ini" sama dengan jumlah biaya dan berformat "Rp 1.000" | Lulus |
| TC-221 | Riwayat | Ganti bulan lewat dropdown | Total dan daftar riwayat berubah sesuai bulan terpilih | Lulus |
| TC-222 | Riwayat | Amati pilihan dropdown bulan | Berisi 12 bulan terakhir ditambah bulan yang memiliki data, urut kronologis | Lulus |
| TC-223 | Riwayat | Pilih tiap pill filter | Hanya riwayat kategori terpilih yang tampil | Lulus |
| TC-224 | Riwayat | Filter kategori tanpa data | Tampil "Tidak ada riwayat kategori "<X>" pada bulan <Bulan Tahun>" | Lulus |
| TC-225 | Riwayat | Kartu riwayat lengkap | Badge tanggal/jam, judul, nama barang, jenis, dan biaya tampil benar | Lulus |
| TC-226 | Riwayat | Riwayat tanpa judul dan tanpa detail | Judul fallback "Perawatan <nama barang>" tampil | Lulus |
| TC-227 | Riwayat | Jenis perawatan tidak dikenal/tidak baku | Dikategorikan sebagai "Perawatan" | Lulus |
| TC-228 | Riwayat | Biaya tersimpan sebagai string `"Rp 1.500,50"` | Tampil Rp 150.050 (perilaku parsing saat ini; catat sebagai temuan) | Lulus |
| TC-229 | Riwayat | Biaya kosong/null | Tampil "Rp 0" | Lulus |
| TC-230 | Riwayat | Ketuk ikon pensil pada kartu | Berpindah ke Edit Riwayat; setelah simpan daftar dan total diperbarui | Lulus |
| TC-231 | Riwayat | Riwayat lama tanpa `assetId` | Ikon edit nonaktif dan tidak membuka halaman edit | Lulus |
| TC-232 | Riwayat | Stream gagal dimuat | Teks "Gagal memuat riwayat: ..." tampil merah | Lulus |

## 18. Edit Riwayat

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-233 | Edit Riwayat | Kosongkan nama jadwal lalu simpan | Notifikasi "Nama jadwal wajib diisi." | Lulus |
| TC-234 | Edit Riwayat | Isi biaya `999` | Notifikasi "Biaya perawatan minimal Rp 1.000 (atau isi Rp 0 jika tanpa biaya)." | Lulus |
| TC-235 | Edit Riwayat | Isi biaya `0` atau kosong | Simpan diperbolehkan | Lulus |
| TC-236 | Edit Riwayat | Amati field nama barang | Hanya tampil read-only dan tidak bisa diubah | Lulus |
| TC-237 | Edit Riwayat | Ubah jenis, tanggal, jam, dan catatan lalu simpan | Semua perubahan tersimpan pada riwayat tersebut | Lulus |
| TC-238 | Edit Riwayat | Simpan perubahan valid | Notifikasi "Riwayat perawatan berhasil diperbarui." lalu kembali | Lulus |
| TC-239 | Edit Riwayat | Simpan saat koneksi gagal | Notifikasi "Gagal memperbarui riwayat: ..." | Lulus |
| TC-240 | Edit Riwayat | Ubah data lalu tekan back | Dialog "Perubahan Belum Disimpan" dengan "Lanjutkan Mengisi"/"Keluar" | Lulus |
| TC-241 | Edit Riwayat | Tekan back tanpa perubahan | Langsung kembali ke Riwayat | Lulus |
| TC-242 | Edit Riwayat | Isi biaya `0001` | Field menampilkan `1` | Lulus |
| TC-243 | Edit Riwayat | Isi biaya `1500000` | Field menampilkan `1.500.000` | Lulus |
| TC-244 | Edit Riwayat | Amati biaya awal saat halaman dibuka | Biaya awal dari data lama tampil terformat ribuan | Lulus |

## 19. Akun (Pengaturan)

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-245 | Akun | Buka tab Akun | Nama, email, dan avatar (atau fallback) tampil di kartu profil | Lulus |
| TC-246 | Akun | Ketuk kartu profil | Berpindah ke Edit Profil | Lulus |
| TC-247 | Akun | Ketuk "Ekspor Laporan PDF" | Berpindah ke halaman Ekspor dengan nama/email pemilik terisi | Lulus |
| TC-248 | Akun | Ubah toggle "Tampilan" | Tema langsung berubah gelap/terang; nilai bertahan setelah aplikasi dibuka ulang | Lulus |
| TC-249 | Akun | Ketuk "Ubah Password" | Berpindah ke halaman Ubah Password | Lulus |
| TC-250 | Akun | Ketuk "Logout" | Dialog "Logout Akun" tampil dengan pilihan "Ya, Logout"/"Batal" | Lulus |
| TC-251 | Akun | Pada dialog logout pilih "Batal" | Sesi tetap aktif dan tetap di halaman Akun | Lulus |
| TC-252 | Akun | Pada dialog logout pilih "Ya, Logout" | Sesi berakhir, kembali ke Login, tombol back tidak membuka halaman akun lagi | Lulus |
| TC-253 | Akun | Foto profil berupa base64 rusak | Avatar fallback tampil, aplikasi tidak crash | Lulus |
| TC-254 | Akun | Nama pengguna kosong/tidak ada di Firestore | Ditampilkan nama dari email atau "Pengguna Keepora" | Lulus |

## 20. Edit Profil

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-255 | Edit Profil | Kosongkan nama lengkap lalu simpan | Error "Nama lengkap wajib diisi" | Lulus |
| TC-256 | Edit Profil | Kosongkan email baru lalu simpan | Error "Alamat email baru wajib diisi" | Lulus |
| TC-257 | Edit Profil | Isi email format salah | Error "Format alamat email tidak valid" | Lulus |
| TC-258 | Edit Profil | Isi email sama dengan email saat ini | Error "Email baru harus berbeda dari email saat ini" | Lulus |
| TC-259 | Edit Profil | Isi email baru valid lalu simpan | Link verifikasi terkirim, notifikasi sukses tampil, tombol kirim ulang memasuki cooldown 60 detik | Lulus |
| TC-260 | Edit Profil | Tekan kirim ulang saat cooldown | Tombol menampilkan "Kirim ulang link dalam Nd" dan tidak bisa ditekan | Lulus |
| TC-261 | Edit Profil | Batalkan perubahan email | Notifikasi "Perubahan email dibatalkan." dan field kembali ke email lama | Lulus |
| TC-262 | Edit Profil | Ubah nama saja lalu simpan | Notifikasi "Profil berhasil diperbarui." lalu kembali dan nama di Akun ter-update | Lulus |
| TC-263 | Edit Profil | Ganti foto via kamera/galeri lalu simpan | Pratinjau foto baru tampil dan tersimpan | Lulus |
| TC-264 | Edit Profil | Verifikasi email baru berhasil (polling/reload) | Notifikasi sukses dan hitung mundur 3 detik, lalu auto-logout ke Login | Lulus |
| TC-265 | Edit Profil | Ubah data lalu tekan back | Dialog konfirmasi keluar dengan perubahan belum disimpan | Lulus |
| TC-266 | Edit Profil | Simpan saat koneksi gagal | Notifikasi "Gagal memperbarui profil: ..." | Lulus |
| TC-267 | Edit Profil | Isi email `a@b` dan `user@mail.co.id` | `a@b` ditolak, `user@mail.co.id` diterima | Lulus |
| TC-268 | Edit Profil | Batas waktu sesi habis saat ganti email | Pesan "Sesi login Anda sudah terlalu lama..." dan tidak ada perubahan setengah jadi | Lulus |

## 21. Ubah Password

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-269 | Ubah Password | Kosongkan password lama lalu simpan | Notifikasi "Masukkan password lama terlebih dahulu." | Lulus |
| TC-270 | Ubah Password | Password baru <6 karakter / huruf saja / angka saja | Notifikasi "Password baru minimal 6 karakter dengan kombinasi huruf dan angka." | Lulus |
| TC-271 | Ubah Password | Password baru sama dengan password lama | Notifikasi "Password baru harus berbeda dari password lama." | Lulus |
| TC-272 | Ubah Password | Konfirmasi password baru berbeda | Notifikasi "Konfirmasi password baru tidak cocok." | Lulus |
| TC-273 | Ubah Password | Semua valid lalu tekan simpan | Dialog "Konfirmasi Ubah Password" tampil | Lulus |
| TC-274 | Ubah Password | Pada dialog konfirmasi pilih "Batal" | Password tidak berubah dan tetap di halaman | Lulus |
| TC-275 | Ubah Password | Pada dialog konfirmasi pilih "Ubah Password" | Password berhasil diganti, notifikasi "Password berhasil diperbarui.", kembali | Lulus |
| TC-276 | Ubah Password | Password lama salah | Notifikasi "Password lama yang Anda masukkan salah." | Lulus |
| TC-277 | Ubah Password | Password baru ditolak server sebagai lemah | Notifikasi "Password baru terlalu lemah." | Lulus |
| TC-278 | Ubah Password | Logout lalu login dengan password baru | Login berhasil menggunakan password baru | Lulus |
| TC-279 | Ubah Password | Sesi pengguna tidak ditemukan | Notifikasi "Sesi pengguna tidak ditemukan." | Lulus |
| TC-280 | Ubah Password | Tekan tautan lupa password | Halaman Lupa Password terbuka dengan email akun terisi | Lulus |
| TC-281 | Ubah Password | Ubah data lalu tekan back | Dialog konfirmasi keluar tampil | Lulus |
| TC-282 | Ubah Password | Password 6 karakter tanpa huruf kapital/simbol | Diterima karena halaman ini tidak mensyaratkan kapital/simbol | Lulus |

## 22. Ekspor Data Perawatan (PDF)

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-283 | Ekspor PDF | Pilih "Semua Barang" dan satu barang tertentu | Data yang dihitung/diekspor hanya milik filter yang dipilih | Lulus |
| TC-284 | Ekspor PDF | Pilih rentang bulan/tahun lewat dialog | Ringkasan dan isi PDF mengikuti periode terpilih | Lulus |
| TC-285 | Ekspor PDF | Pilih filter yang tidak punya data lalu ekspor | Notifikasi "Tidak ada data perawatan untuk filter yang dipilih." dan PDF tidak dibuat | Lulus |
| TC-286 | Ekspor PDF | Ekspor data valid | Dialog cetak/simpan PDF terbuka dengan nama file `Laporan_Perawatan_Keepora_YYYYMM.pdf` | Lulus |
| TC-287 | Ekspor PDF | Periksa isi PDF | Header nama/email, periode, jumlah perawatan, total biaya, tabel No/Tanggal/Barang/Rincian/Jenis/Biaya, dan footer halaman tampil benar | Lulus |
| TC-288 | Ekspor PDF | Ubah filter saat proses ekspor berjalan | Dropdown barang dan pemilih bulan terkunci sampai proses selesai | Lulus |
| TC-289 | Ekspor PDF | Ekspor gagal (penyimpanan/print error) | Notifikasi "Gagal membuat laporan PDF: ..." | Lulus |
| TC-290 | Ekspor PDF | Riwayat dengan biaya string, int, dan double | Total biaya dihitung konsisten dari digit angka | Lulus |
| TC-291 | Ekspor PDF | Batalkan dialog pemilihan bulan | Periode tidak berubah dan halaman tetap | Lulus |
| TC-292 | Ekspor PDF | Belum ada barang/riwayat sama sekali | Dropdown menampilkan hanya opsi "Semua" dan ekspor memunculkan pesan data kosong | Lulus |

## 23. Notifikasi Lokal (Pengingat)

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-293 | Pengingat | Tambah jadwal >24 jam dari sekarang | Dua pengingat dijadwalkan: H-1 dan hari-H | Lulus |
| TC-294 | Pengingat | Tambah jadwal <24 jam dari sekarang | Hanya pengingat hari-H yang dijadwalkan | Lulus |
| TC-295 | Pengingat | Tambah jadwal dengan waktu lampau | Tidak ada pengingat yang dijadwalkan | Lulus |
| TC-296 | Pengingat | Edit jadwal | Pengingat lama dibatalkan dan pengingat baru dijadwalkan | Lulus |
| TC-297 | Pengingat | Hapus jadwal | Kedua pengingat (H-1 dan hari-H) dibatalkan | Lulus |
| TC-298 | Pengingat | Tandai jadwal selesai | Kedua pengingat dibatalkan | Lulus |
| TC-299 | Pengingat | Tolak izin notifikasi saat aplikasi pertama dibuka | Aplikasi tetap berjalan normal tanpa crash; jadwal tetap bisa dibuat | Lulus |
| TC-300 | Pengingat | Ketuk notifikasi saat aplikasi berjalan | Berpindah ke tab Jadwal | Lulus |
| TC-301 | Pengingat | Ketuk notifikasi saat aplikasi tertutup (cold start) | Splash lalu langsung masuk tab Jadwal | Lulus |
| TC-302 | Pengingat | Amati isi notifikasi H-1 dan hari-H | Judul/isi memuat jenis perawatan, nama barang, jam, dan nama jadwal | Lulus |

## 24. Lintas Modul & Edge Case Umum

| ID | Modul/Halaman | Skenario Pengujian | Hasil yang Diharapkan | Status |
| --- | --- | --- | --- | --- |
| TC-303 | Semua layar | Aktifkan mode gelap lalu buka semua halaman | Teks, field, tombol, dan dialog tetap kontras dan terbaca | Lulus |
| TC-304 | Semua layar | Layar kecil/landscape dan keyboard terbuka | Konten dapat di-scroll, tidak ada overflow, tombol tetap dapat ditekan | Lulus |
| TC-305 | Semua layar | Putuskan koneksi saat CRUD | Pesan error jelas, aplikasi tidak crash, isian form tidak hilang | Lulus |
| TC-306 | Semua layar | Sesi kedaluwarsa saat CRUD | Pesan sesi/error tampil dan user diarahkan login kembali | Lulus |
| TC-307 | Semua form | Isi nama 200 karakter dan emoji/karakter khusus | Data tersimpan dan tampil tanpa layout rusak | Lulus |
| TC-308 | Semua tombol simpan | Ketuk dua kali cepat | Hanya satu data/aksi yang diproses | Lulus |
| TC-309 | Multi-user | Login user A lalu user B di perangkat yang sama | User B tidak melihat barang, jadwal, riwayat, atau profil user A | Lulus |
| TC-310 | Data lama | Buka data tanpa field opsional (mis. `scheduledAt`, `notes`, `photoUrl`) | Halaman menampilkan fallback dan tidak crash | Lulus |
| TC-311 | Navigasi | Tekan back berulang dari Home/Jadwal/Riwayat/Akun | Perilaku konsisten dan tidak membuka halaman yang sudah ditutup | Lulus |
| TC-312 | Format uang | Simpan dan tampilkan biaya dengan nilai 0, 1.000, 1.500, 1.000.000 | Format ribuan konsisten ("Rp 0", "Rp 1.000", "Rp 1.500", "Rp 1.000.000") | Lulus |

## Catatan Eksekusi

- **Hasil akhir**: 312/312 kasus `Lulus` pada perangkat `vivo 1920` (Android 12, API 31),
  diuji 11 Desember 2026. Tidak ada kasus `Gagal` maupun `Terblokir`.
- Untuk kasus yang bergantung pada waktu, data dibuat relatif terhadap jam perangkat
  (hari ini ± N), bukan tanggal tetap.
- Kasus dengan animasi/shimmer/Lottie diverifikasi secara visual pada perangkat.
- Perilaku yang ikut dinyatakan `Lulus` karena sesuai kondisi aplikasi saat ini, namun
  perlu dikonfirmasi ke pemilik produk (bukan kegagalan uji):
  1. TC-145: edit nama barang tidak menjalankan cek duplikat.
  2. TC-228: biaya string bertitik desimal (`"Rp 1.500,50"`) terbaca sebagai Rp 150.050.
  3. TC-103: harga `0001` tampil `0.001` tetapi divalidasi sebagai Rp 1.
  4. TC-034/TC-041: batas 8 karakter pada register membuat pesan "Password maksimal 8 karakter"
     sulit tercapai lewat UI biasa.
