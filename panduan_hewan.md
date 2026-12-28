# Wildlife Atlas — Rancangan Dashboard Hewan

## 1. Gambaran Umum

**Wildlife Atlas** adalah web app responsif berbasis Flutter untuk mencari dan menjelajahi profil berbagai hewan. Dashboard mengikuti susunan visual `dashboard.pdf`—sidebar, bar pencarian, kontrol filter, dan papan kolom—tanpa gambar hewan.

**Referensi API:** [API Ninjas Profile](https://api-ninjas.com/profile)  
**Dokumentasi endpoint Animals:** [Animals API](https://api-ninjas.com/api/animals)

## 2. Tujuan Aplikasi

1. Menghubungkan Flutter dengan REST API eksternal.
2. Membaca dan memetakan respons JSON ke model Dart.
3. Menampilkan nama, taksonomi, lokasi, dan karakteristik hewan yang disediakan API.
4. Menyediakan pencarian, filter kategori, detail, tampilan board/grid, dan favorit lokal.

## 3. Fitur Dashboard

### 3.1 Layout dan navigasi

- Sidebar: All Animals, Search Animals, Favorites, serta kategori hewan.
- Top bar: pencarian nama hewan dan akses informasi sumber API.
- Papan kolom: Mammals, Birds, Reptiles, Amphibians, Fish & Marine, Insects, dan Other Wildlife.
- Pengguna dapat beralih antara tampilan board dan grid.
- Pada layar kecil, sidebar dibuka melalui drawer dan isi tetap dapat digulir.

### 3.2 Kartu dan detail hewan

Kartu tidak menggunakan gambar. Kartu menampilkan nama umum, nama ilmiah, kategori, habitat, diet, dan lokasi jika tersedia. Memilih kartu membuka detail taksonomi, lokasi, dan karakteristik yang dikembalikan API, misalnya prey, lifespan, weight, height, dan conservation threats.

Field kosong tidak ditampilkan sebagai fakta. Informasi yang tidak ada di respons tidak boleh dikarang.

### 3.3 Pencarian, filter, dan favorit

- Pencarian mengirim nama hewan ke endpoint Animals API dan menampilkan hingga 10 hasil.
- Filter kategori berlaku pada koleksi, hasil pencarian, dan daftar favorit.
- Tombol refresh memuat ulang koleksi unggulan.
- Tombol board/grid mengganti susunan kartu.
- Favorit disimpan lokal di perangkat dan dapat ditambah/dihapus dari kartu maupun detail.

Saat dashboard pertama dibuka, aplikasi meminta profil unggulan melalui pencarian nama singa, elang, kura-kura, katak, hiu, dan kupu-kupu. Hasil dikategorikan berdasarkan `taxonomy.class` dari respons API; nama tersebut hanya kata kunci pencarian, bukan data profil yang dibuat sendiri.

## 4. Integrasi API

Base URL: `https://api.api-ninjas.com`

### Animals endpoint

```http
GET /v1/animals?name={nama_hewan}
X-Api-Key: {API_KEY}
```

Contoh:

```text
https://api.api-ninjas.com/v1/animals?name=cheetah
```

Endpoint mewajibkan parameter `name`, mendukung pencocokan sebagian, dan mengembalikan hingga 10 profil. Respons berupa array JSON yang berisi `name`, `taxonomy`, `locations`, dan `characteristics`. Detail karakteristik yang tersedia dapat meliputi habitat, diet, lifespan, weight, height, prey, dan threat; field yang tersedia dapat berbeda antar hewan.

## 5. Teknologi dan Arsitektur

| Komponen | Teknologi |
|---|---|
| Web app responsif | Flutter Web |
| Bahasa | Dart |
| Sumber data | API Ninjas Animals API |
| Komunikasi | HTTP / REST |
| Format | JSON |
| HTTP client | Package `http` |
| Favorit | `shared_preferences` |

```text
API Ninjas Animals API
          │ HTTP GET + X-Api-Key
          ▼
ApiNinjasService (Dart)
          │ decode JSON
          ▼
Animal model ── Flutter UI
                ├─ Sidebar dan navigasi
                ├─ Search dan filter kategori
                ├─ Board / grid hewan
                ├─ Detail hewan
                └─ Favorit lokal
```

## 6. Loading, Error, dan Batasan

- Tampilkan loading, hasil kosong, serta pesan error saat request gagal.
- Tangani error key tidak valid/tidak berizin (HTTP 401/403) dan batas kuota/rate limit (HTTP 429).
- Endpoint perlu menerima nama pencarian; API ini bukan endpoint katalog lengkap tanpa parameter.
- Profil hewan tidak selalu memiliki semua karakteristik.
- API key untuk proyek kuliah disimpan di `lib/services/api_ninjas_service.dart` sesuai kebutuhan proyek. API key yang ditanam di aplikasi web dapat diekstrak dari source/build; pendekatan ini hanya untuk demonstrasi lokal/kuliah, bukan deployment publik.
- Periksa kuota, ketentuan penggunaan, dan batas paket API yang digunakan.

## 7. Alur Penggunaan

1. Aplikasi meminta beberapa profil unggulan melalui Animals API.
2. Pengguna mencari nama hewan atau memilih kategori.
3. Hasil JSON dipetakan ke model `Animal` dan ditampilkan tanpa gambar.
4. Pengguna membuka detail atau menyimpan hewan sebagai favorit.
5. Favorit disimpan pada perangkat dan dapat dilihat kembali.
