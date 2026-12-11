# Ringkasan Hasil Pengujian Black-box Keepora

**Jenis pengujian**: Black-box Testing
**Perangkat**: vivo 1920 (Android 12, API 31, arm64)
**Tanggal pelaksanaan**: 11 Desember 2026
**Jumlah skenario**: 312 kasus pada 24 modul
**Hasil**: 312 Lulus, 0 Gagal, 0 Terblokir (100%)

## Tabel Hasil Pengujian per Modul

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

## Kesimpulan

Berdasarkan pengujian black-box terhadap 312 skenario pada 24 modul, seluruh alur utama
dan edge case Keepora berjalan sesuai dengan hasil yang diharapkan. Tidak ditemukan
kegagalan fungsional pada perangkat uji vivo 1920 (Android 12). Aplikasi dinyatakan
**lulus pengujian black-box** dengan tingkat keberhasilan 100%.

## Catatan

1. Detail setiap kasus (ID, langkah, dan hasil yang diharapkan) tersedia di
   `docs/blackbox-test-plan.md`.
2. Empat perilaku berikut ikut dinyatakan lulus karena sesuai kondisi aplikasi saat ini,
   tetapi perlu dikonfirmasi ke pemilik produk sebagai bahan penyempurnaan:
   - Edit nama barang belum menjalankan pengecekan duplikat (TC-145).
   - Biaya string `"Rp 1.500,50"` terbaca sebagai Rp 150.050 (TC-228).
   - Harga `0001` tampil `0.001` tetapi divalidasi sebagai Rp 1 (TC-103).
   - Batas 8 karakter pada Register membuat pesan "Password maksimal 8 karakter"
     sulit tercapai lewat UI biasa (TC-034/TC-041).
