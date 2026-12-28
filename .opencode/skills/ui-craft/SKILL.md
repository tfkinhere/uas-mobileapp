---
name: UI Craft
description: Rancang dan implementasikan UI yang khas, hidup, dan kontekstual—hindari pola visual generik atau “AI slop” saat membuat atau memperbaiki antarmuka.
---

# UI Craft

Saat membuat atau mengubah UI, hasilnya harus terasa dirancang untuk produk dan penggunanya, bukan dirakit dari template generik. Terapkan panduan ini pada aplikasi web, mobile, maupun Flutter.

## Alur kerja

1. **Pahami konteks sebelum mendesain.** Baca struktur proyek, layar terkait, aset, dependensi, dan pola UI yang sudah ada. Cari tahu tujuan layar, pengguna, konten utama, serta aksi terpenting. Jangan mengganti identitas visual yang sudah baik tanpa alasan.
2. **Tentukan arah visual yang spesifik.** Pilih satu konsep yang cocok dengan produk (misalnya editorial, utilitarian, playful, atau natural), lalu terapkan konsisten lewat warna, tipografi, bentuk, ikon, dan komposisi. Hindari menambahkan ornamen yang tidak membantu hierarki atau makna.
3. **Bangun hierarki yang jelas.** Utamakan konten dan aksi utama; variasikan ukuran, bobot, jarak, alignment, dan kontras secara terencana. Jangan membuat semua elemen menjadi kartu dengan bobot yang sama. Gunakan whitespace sebagai bagian dari layout.
4. **Implementasikan dalam pola proyek.** Gunakan komponen, tema, aset, dan konvensi yang tersedia. Buat atau ubah komponen hanya bila membantu konsistensi atau penggunaan ulang; hindari abstraksi berlebihan.
5. **Periksa kondisi nyata.** Pastikan tampilan tetap nyaman di ukuran layar berbeda, teks panjang, data kosong, loading, error, dan interaksi utama. Jaga aksesibilitas: kontras cukup, target sentuh layak, label semantik, serta state fokus/aktif yang terlihat.
6. **Validasi hasil.** Jalankan formatter, analyzer, test, atau pemeriksaan yang relevan dan tersedia. Bila dapat melihat UI, tinjau hasilnya pada ukuran layar yang sesuai dan benahi masalah layout yang terlihat.

## Hindari tampilan generik

- Jangan otomatis memakai hero besar dengan gradient, glassmorphism, glow, blur, atau bayangan dekoratif.
- Hindari susunan berulang “judul + subjudul + deretan kartu putih membulat + ikon berwarna” jika tidak sesuai dengan konten.
- Jangan menggunakan emoji sebagai ikon UI. Gunakan ikon dari pustaka yang sudah ada atau aset proyek, dengan ukuran dan gaya yang konsisten.
- Jangan menambahkan badge, label, statistik, dekorasi, atau teks pemasaran yang tidak punya fungsi atau dasar dari kebutuhan produk.
- Hindari terlalu banyak warna aksen, radius, gaya font, dan efek sekaligus. Setiap variasi harus memperkuat hirarki.
- Jangan menyamarkan fungsi kontrol sebagai teks biasa; tombol, tab, input, dan tautan harus jelas serta punya state interaksi.

## Standar implementasi

- Gunakan data dan istilah domain proyek; jangan mengarang konten penting hanya untuk mengisi ruang.
- Pilih palet dan tipografi yang punya alasan, lalu gunakan konsisten. Jangan mengandalkan warna saja untuk menyampaikan status.
- Prioritaskan layout yang adaptif daripada ukuran tetap yang mudah overflow.
- Pertahankan navigasi dan perilaku yang sudah bekerja kecuali tugas memang meminta perubahan.
- Jangan menambahkan dependensi atau aset baru jika solusi sederhana bisa dibuat dengan yang sudah tersedia.
- Jika arahan visual atau kebutuhan produk belum jelas, buat keputusan yang masuk akal dari konteks proyek dan sebutkan asumsi penting secara singkat; jangan berhenti hanya untuk meminta preferensi kosmetik.

Sebelum selesai, tanyakan pada diri sendiri: **apakah desain ini terasa spesifik untuk produk ini, mudah dipahami, dan tetap bagus tanpa efek dekoratif?** Jika tidak, sederhanakan dan perbaiki hierarkinya.
