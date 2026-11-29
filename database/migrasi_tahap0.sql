-- =====================================================================
-- pinjam.in - MIGRASI TAHAP 0
-- Menyesuaikan database dengan 30 layar desain Figma.
--   * Menambah kolom dan tabel (kolom lama TIDAK dihapus, kode milestone di branch main tetap jalan)
--   * Mengganti data contoh dengan 20 barang dari desain
-- JALANKAN SEKALI di phpMyAdmin (tab Impor). Ekspor database dulu sebagai cadangan.
-- Target: MariaDB (XAMPP). Bagian "ADD COLUMN IF NOT EXISTS" aman diulang.
-- =====================================================================
SET NAMES utf8mb4;
USE `pinjam_in`;
SET FOREIGN_KEY_CHECKS = 0;

-- ---------------------------------------------------------------------
-- A. PERUBAHAN TABEL YANG SUDAH ADA
-- ---------------------------------------------------------------------

-- users: status "perlu_perbaikan", preferensi notifikasi, waktu setuju syarat (layar 04, 20, 27)
ALTER TABLE `users`
  MODIFY `status_verifikasi` enum('belum','menunggu','perlu_perbaikan','disetujui','ditolak') NOT NULL DEFAULT 'belum',
  ADD COLUMN IF NOT EXISTS `pref_push` tinyint(4) NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS `pref_whatsapp` tinyint(4) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS `pref_promo` tinyint(4) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS `setuju_syarat_at` datetime DEFAULT NULL;

-- verifikasi_identitas: nama pada dokumen; nomor identitas tidak diminta formulir (layar 11, 27)
ALTER TABLE `verifikasi_identitas`
  MODIFY `nomor_identitas` varchar(50) DEFAULT NULL,
  MODIFY `status` enum('menunggu','perlu_perbaikan','disetujui','ditolak') NOT NULL DEFAULT 'menunggu',
  ADD COLUMN IF NOT EXISTS `nama_sesuai_dokumen` varchar(100) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `setuju_privasi_at` datetime DEFAULT NULL;

-- produk: harga boleh kosong ("Lihat tarif"), stok total, mitra pemilik, spesifikasi (layar 07, 08, 25)
ALTER TABLE `produk`
  MODIFY `harga_per_hari` decimal(12,2) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `stok_total` int(11) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS `id_mitra` int(11) DEFAULT NULL COMMENT 'NULL = milik pusat layanan',
  ADD COLUMN IF NOT EXISTS `spesifikasi` text DEFAULT NULL COMMENT 'JSON: [[label, nilai], ...]';

-- detail_keranjang: tanggal + jam, tipe tarif, centang "pilih" (layar 08, 10)
ALTER TABLE `detail_keranjang`
  MODIFY `tanggal_mulai` datetime NOT NULL,
  MODIFY `tanggal_selesai` datetime NOT NULL,
  ADD COLUMN IF NOT EXISTS `tipe_tarif` enum('per_jam','per_hari','paket') NOT NULL DEFAULT 'per_hari',
  ADD COLUMN IF NOT EXISTS `dipilih` tinyint(4) NOT NULL DEFAULT 1;

-- pesanan: data penerima, salinan alamat, persetujuan, tahap "diantar_diambil" (layar 13, 16, 17)
ALTER TABLE `pesanan`
  MODIFY `status_pesanan` enum('menunggu_pembayaran','dibayar','disiapkan','diantar_diambil','berlangsung','terlambat','dikembalikan','selesai','dibatalkan') NOT NULL DEFAULT 'menunggu_pembayaran',
  ADD COLUMN IF NOT EXISTS `nama_penerima` varchar(100) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `no_whatsapp` varchar(20) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `email_konfirmasi` varchar(100) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `alamat_pengiriman` text DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `catatan_petugas` text DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `setuju_ketentuan_at` datetime DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `pengingat_aktif` tinyint(4) NOT NULL DEFAULT 1;

-- detail_pesanan: tipe tarif (layar 08, 17)
ALTER TABLE `detail_pesanan`
  ADD COLUMN IF NOT EXISTS `tipe_tarif` enum('per_jam','per_hari','paket') NOT NULL DEFAULT 'per_hari';

-- pembayaran: kolom untuk Midtrans Sandbox (layar 14, 15)
ALTER TABLE `pembayaran`
  MODIFY `status_pembayaran` enum('menunggu','berhasil','gagal','kedaluwarsa','dibatalkan') NOT NULL DEFAULT 'menunggu',
  ADD COLUMN IF NOT EXISTS `order_id_midtrans` varchar(60) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `snap_token` varchar(100) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `payment_type` varchar(40) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `status_midtrans` varchar(20) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `kedaluwarsa_at` datetime DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `respon_midtrans` text DEFAULT NULL,
  ADD UNIQUE KEY IF NOT EXISTS `uq_order_midtrans` (`order_id_midtrans`);

-- pengembalian: jadwal pengembalian oleh penyewa (layar 18, 28)
ALTER TABLE `pengembalian`
  ADD COLUMN IF NOT EXISTS `metode_pengembalian` enum('antar_pusat','penjemputan') DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `id_alamat` int(11) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `jarak_km` decimal(6,2) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `biaya_jemput` decimal(12,2) NOT NULL DEFAULT 0.00,
  ADD COLUMN IF NOT EXISTS `tanggal_rencana` date DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `waktu_rencana` time DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `status` enum('dijadwalkan','diterima','diperiksa','selesai') NOT NULL DEFAULT 'dijadwalkan';

-- ulasan: judul dan pilihan tampil nama depan (layar 19)
ALTER TABLE `ulasan`
  ADD COLUMN IF NOT EXISTS `judul` varchar(150) DEFAULT NULL,
  ADD COLUMN IF NOT EXISTS `tampilkan_nama` tinyint(4) NOT NULL DEFAULT 1;

-- notifikasi: kategori untuk tab filter dan tautan tujuan (layar 21)
ALTER TABLE `notifikasi`
  ADD COLUMN IF NOT EXISTS `kategori` enum('pesanan','akun') NOT NULL DEFAULT 'pesanan',
  ADD COLUMN IF NOT EXISTS `tautan` varchar(200) DEFAULT NULL;

-- ---------------------------------------------------------------------
-- B. TABEL BARU (10 tabel)
-- ---------------------------------------------------------------------

CREATE TABLE IF NOT EXISTS `mitra` (
  `id_mitra` int(11) NOT NULL AUTO_INCREMENT,
  `id_user` int(11) DEFAULT NULL,
  `nama_mitra` varchar(100) NOT NULL,
  `kontak` varchar(100) DEFAULT NULL,
  `bagi_hasil_persen` decimal(5,2) DEFAULT NULL COMMENT 'NULL = belum dikonfigurasi',
  `status` enum('aktif','nonaktif') NOT NULL DEFAULT 'aktif',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_mitra`),
  KEY `idx_mitra_user` (`id_user`),
  CONSTRAINT `fk_mitra_user` FOREIGN KEY (`id_user`) REFERENCES `users` (`id_user`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `produk_foto` (
  `id_foto` int(11) NOT NULL AUTO_INCREMENT,
  `id_produk` int(11) NOT NULL,
  `url_foto` varchar(200) NOT NULL,
  `urutan` int(11) NOT NULL DEFAULT 1,
  `is_utama` tinyint(4) NOT NULL DEFAULT 0,
  PRIMARY KEY (`id_foto`),
  KEY `idx_pfoto_produk` (`id_produk`),
  CONSTRAINT `fk_pfoto_produk` FOREIGN KEY (`id_produk`) REFERENCES `produk` (`id_produk`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `produk_kelengkapan` (
  `id_kelengkapan` int(11) NOT NULL AUTO_INCREMENT,
  `id_produk` int(11) NOT NULL,
  `nama_item` varchar(100) NOT NULL,
  `jumlah` int(11) NOT NULL DEFAULT 1,
  PRIMARY KEY (`id_kelengkapan`),
  KEY `idx_pkel_produk` (`id_produk`),
  CONSTRAINT `fk_pkel_produk` FOREIGN KEY (`id_produk`) REFERENCES `produk` (`id_produk`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `riwayat_status_pesanan` (
  `id_riwayat` int(11) NOT NULL AUTO_INCREMENT,
  `id_pesanan` int(11) NOT NULL,
  `status` varchar(30) NOT NULL,
  `catatan` varchar(255) DEFAULT NULL,
  `id_pelaku` int(11) DEFAULT NULL COMMENT 'NULL = sistem',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_riwayat`),
  KEY `idx_riwayat_pesanan` (`id_pesanan`),
  KEY `idx_riwayat_pelaku` (`id_pelaku`),
  CONSTRAINT `fk_riwayat_pesanan` FOREIGN KEY (`id_pesanan`) REFERENCES `pesanan` (`id_pesanan`) ON DELETE CASCADE,
  CONSTRAINT `fk_riwayat_pelaku` FOREIGN KEY (`id_pelaku`) REFERENCES `users` (`id_user`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `inspeksi` (
  `id_inspeksi` int(11) NOT NULL AUTO_INCREMENT,
  `id_pesanan` int(11) NOT NULL,
  `tahap` enum('keluar','kembali') NOT NULL,
  `id_petugas` int(11) DEFAULT NULL,
  `waktu_periksa` datetime DEFAULT NULL,
  `hasil_pemeriksaan` text DEFAULT NULL,
  `catatan_kerusakan` text DEFAULT NULL,
  `checklist` text DEFAULT NULL COMMENT 'JSON: [{item, kondisi}, ...]',
  `penyewa_mengetahui` tinyint(4) NOT NULL DEFAULT 0,
  `dikonfirmasi` tinyint(4) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_inspeksi`),
  UNIQUE KEY `uq_inspeksi_tahap` (`id_pesanan`,`tahap`),
  KEY `idx_inspeksi_petugas` (`id_petugas`),
  CONSTRAINT `fk_inspeksi_pesanan` FOREIGN KEY (`id_pesanan`) REFERENCES `pesanan` (`id_pesanan`) ON DELETE CASCADE,
  CONSTRAINT `fk_inspeksi_petugas` FOREIGN KEY (`id_petugas`) REFERENCES `users` (`id_user`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `inspeksi_foto` (
  `id_foto` int(11) NOT NULL AUTO_INCREMENT,
  `id_inspeksi` int(11) NOT NULL,
  `url_foto` varchar(200) NOT NULL,
  `keterangan` varchar(150) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_foto`),
  KEY `idx_ifoto_inspeksi` (`id_inspeksi`),
  CONSTRAINT `fk_ifoto_inspeksi` FOREIGN KEY (`id_inspeksi`) REFERENCES `inspeksi` (`id_inspeksi`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `biaya_tambahan` (
  `id_biaya` int(11) NOT NULL AUTO_INCREMENT,
  `id_pesanan` int(11) NOT NULL,
  `id_inspeksi` int(11) DEFAULT NULL,
  `jenis` enum('keterlambatan','kerusakan','kehilangan','lainnya') NOT NULL,
  `dasar` text DEFAULT NULL COMMENT 'dasar perhitungan / bukti pemeriksaan',
  `jumlah_satuan` varchar(50) DEFAULT NULL COMMENT 'durasi atau jumlah, mis. 2 hari',
  `tarif` decimal(12,2) DEFAULT NULL,
  `nominal` decimal(12,2) DEFAULT NULL,
  `status` enum('draft','menunggu_rincian','diinformasikan','disepakati','lunas','dibebaskan') NOT NULL DEFAULT 'draft',
  `bukti` varchar(200) DEFAULT NULL,
  `diinformasikan_at` datetime DEFAULT NULL,
  `id_admin` int(11) DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_biaya`),
  KEY `idx_biaya_pesanan` (`id_pesanan`),
  KEY `idx_biaya_inspeksi` (`id_inspeksi`),
  KEY `idx_biaya_admin` (`id_admin`),
  CONSTRAINT `fk_biaya_pesanan` FOREIGN KEY (`id_pesanan`) REFERENCES `pesanan` (`id_pesanan`) ON DELETE CASCADE,
  CONSTRAINT `fk_biaya_inspeksi` FOREIGN KEY (`id_inspeksi`) REFERENCES `inspeksi` (`id_inspeksi`) ON DELETE SET NULL,
  CONSTRAINT `fk_biaya_admin` FOREIGN KEY (`id_admin`) REFERENCES `users` (`id_user`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `deposit` (
  `id_deposit` int(11) NOT NULL AUTO_INCREMENT,
  `id_pesanan` int(11) NOT NULL,
  `jumlah_diterima` decimal(12,2) NOT NULL DEFAULT 0.00,
  `potongan` decimal(12,2) NOT NULL DEFAULT 0.00,
  `dikembalikan` decimal(12,2) NOT NULL DEFAULT 0.00,
  `status` enum('tidak_ada','ditahan','menunggu_pemeriksaan','dipotong_sebagian','dikembalikan') NOT NULL DEFAULT 'tidak_ada',
  `dicatat_at` datetime DEFAULT NULL,
  `catatan` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id_deposit`),
  UNIQUE KEY `uq_deposit_pesanan` (`id_pesanan`),
  CONSTRAINT `fk_deposit_pesanan` FOREIGN KEY (`id_pesanan`) REFERENCES `pesanan` (`id_pesanan`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `reset_password` (
  `id_reset` int(11) NOT NULL AUTO_INCREMENT,
  `id_user` int(11) NOT NULL,
  `token_hash` char(64) NOT NULL COMMENT 'SHA-256 dari token; token asli hanya ada di tautan',
  `expired_at` datetime NOT NULL,
  `used_at` datetime DEFAULT NULL,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_reset`),
  UNIQUE KEY `uq_reset_token` (`token_hash`),
  KEY `idx_reset_user` (`id_user`),
  CONSTRAINT `fk_reset_user` FOREIGN KEY (`id_user`) REFERENCES `users` (`id_user`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

CREATE TABLE IF NOT EXISTS `pesan_bantuan` (
  `id_pesan` int(11) NOT NULL AUTO_INCREMENT,
  `id_user` int(11) NOT NULL COMMENT 'pemilik percakapan (penyewa)',
  `id_pengirim` int(11) DEFAULT NULL,
  `dari` enum('penyewa','petugas') NOT NULL,
  `id_pesanan` int(11) DEFAULT NULL,
  `isi` text NOT NULL,
  `lampiran` varchar(200) DEFAULT NULL,
  `dibaca` tinyint(4) NOT NULL DEFAULT 0,
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id_pesan`),
  KEY `idx_bantuan_user` (`id_user`),
  KEY `idx_bantuan_pengirim` (`id_pengirim`),
  KEY `idx_bantuan_pesanan` (`id_pesanan`),
  CONSTRAINT `fk_bantuan_user` FOREIGN KEY (`id_user`) REFERENCES `users` (`id_user`) ON DELETE CASCADE,
  CONSTRAINT `fk_bantuan_pengirim` FOREIGN KEY (`id_pengirim`) REFERENCES `users` (`id_user`) ON DELETE SET NULL,
  CONSTRAINT `fk_bantuan_pesanan` FOREIGN KEY (`id_pesanan`) REFERENCES `pesanan` (`id_pesanan`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- ---------------------------------------------------------------------
-- C. DATA AWAL (mengganti data contoh milestone)
-- ---------------------------------------------------------------------

-- Hapus data uji milestone
DELETE FROM `detail_keranjang`;
DELETE FROM `wishlist`;
DELETE FROM `produk_foto`;
DELETE FROM `produk_kelengkapan`;
DELETE FROM `produk`;
ALTER TABLE `produk` AUTO_INCREMENT = 1;
DELETE FROM `users` WHERE `email` = 'budi@mail.com';

-- Mitra pemilik aset (layar 25 dan 30)
INSERT INTO `mitra` (`nama_mitra`, `kontak`)
SELECT * FROM (SELECT 'Mitra Kampus A' AS n, 'kampus.a@contoh.id' AS k UNION ALL
               SELECT 'Mitra Studio B', 'studio.b@contoh.id' UNION ALL
               SELECT 'Mitra Alam C', 'alam.c@contoh.id') m
WHERE NOT EXISTS (SELECT 1 FROM `mitra`);

-- 20 barang dari desain. HARGA SELAIN 4 BARANG PERTAMA ADALAH CONTOH (ubah lewat admin).
-- Empat harga dari desain: Proyektor 50.000, Kamera 120.000, Speaker 40.000, Tenda camping 60.000.
INSERT INTO `produk`
  (`id_kategori`, `id_mitra`, `nama_produk`, `deskripsi`, `harga_per_hari`, `harga_per_jam`, `nilai_deposit`, `stok`, `stok_total`, `foto_produk`, `rating`, `terlaris`, `status_produk`, `spesifikasi`)
VALUES
-- 1. Elektronik & Presentasi
(1, NULL, 'Proyektor Full HD', 'Proyektor Full HD untuk presentasi kelas, rapat komunitas, atau pemutaran materi acara. Barang dikelola melalui pusat layanan dan diperiksa sebelum diserahkan.', 50000, NULL, 0, 4, 4, 'img/produk/proyektor.jpg', 4.8, 1, 'aktif', '[["Resolusi","Full HD"],["Kegunaan","Presentasi dan pemutaran materi"],["Kelengkapan","Kabel daya, kabel HDMI, tas penyimpanan"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(1, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Kampus A'), 'Layar proyektor', 'Layar proyektor tripod untuk presentasi di ruang kelas atau aula.', 30000, NULL, 0, 2, 2, 'img/produk/layar-proyektor.jpg', 0, 0, 'aktif', '[["Jenis","Layar dengan tripod"],["Kelengkapan","Tripod layar, tas pembawa"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(1, NULL, 'Laptop', 'Laptop ringan untuk presentasi, kerja ringan, dan kegiatan acara.', 80000, NULL, 0, 3, 3, 'img/produk/laptop.jpg', 0, 0, 'aktif', '[["Kegunaan","Presentasi dan pekerjaan ringan"],["Kelengkapan","Charger, tas laptop"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(1, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Kampus A'), 'Pointer / clicker', 'Pointer nirkabel untuk mengganti slide dari jarak jauh.', 15000, NULL, 0, 4, 4, 'img/produk/pointer.jpg', 0, 0, 'aktif', '[["Jenis","Presenter nirkabel dengan receiver USB"],["Kelengkapan","Receiver USB, baterai"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
-- 2. Fotografi & Videografi
(2, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Studio B'), 'Kamera', 'Kamera mirrorless untuk dokumentasi acara, kegiatan kampus, dan konten.', 120000, NULL, 0, 2, 2, 'img/produk/kamera.jpg', 4.7, 1, 'aktif', '[["Jenis","Kamera mirrorless"],["Kegunaan","Foto dan video dokumentasi"],["Kelengkapan","Baterai, charger, tali kamera, kartu memori"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(2, NULL, 'Tripod', 'Tripod video yang stabil untuk kamera dan perekaman acara.', 25000, NULL, 0, 4, 4, 'img/produk/tripod.jpg', 0, 0, 'aktif', '[["Jenis","Tripod video"],["Kelengkapan","Tas tripod"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(2, NULL, 'Lighting', 'Lampu LED panel dengan tripod untuk pencahayaan foto dan video.', 45000, NULL, 0, 3, 3, 'img/produk/lighting.jpg', 0, 0, 'aktif', '[["Jenis","Lampu LED panel"],["Kelengkapan","Tripod lighting, kabel daya"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(2, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Studio B'), 'Gimbal', 'Gimbal penstabil kamera untuk hasil video yang halus.', 100000, NULL, 0, 2, 2, 'img/produk/gimbal.jpg', 0, 0, 'aktif', '[["Jenis","Gimbal penstabil kamera"],["Kelengkapan","Baterai, kabel pengisi, tas pembawa"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
-- 3. Audio
(3, NULL, 'Speaker', 'Speaker portabel untuk acara kecil, presentasi, dan kegiatan komunitas.', 40000, NULL, 0, 4, 4, 'img/produk/speaker.jpg', 4.5, 1, 'aktif', '[["Jenis","Speaker portabel"],["Kelengkapan","Kabel audio, kabel daya"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(3, NULL, 'Sound system', 'Paket sound system dua speaker dengan mixer untuk acara menengah.', 150000, NULL, 0, 2, 2, 'img/produk/sound-system.jpg', 0, 0, 'aktif', '[["Jenis","Dua speaker aktif dengan stand dan mixer"],["Kelengkapan","Speaker, stand speaker, kabel XLR"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(3, NULL, 'Mikrofon', 'Mikrofon nirkabel untuk pembawa acara, seminar, dan presentasi.', 30000, NULL, 0, 5, 5, 'img/produk/mikrofon.jpg', 0, 0, 'aktif', '[["Jenis","Mikrofon genggam nirkabel"],["Kelengkapan","Receiver, kabel audio, baterai"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(3, NULL, 'Mixer', 'Mixer audio multi-kanal untuk mengatur suara beberapa sumber sekaligus.', 70000, NULL, 0, 2, 2, 'img/produk/mixer.jpg', 0, 0, 'aktif', '[["Jenis","Mixer audio multi-kanal"],["Kelengkapan","Kabel daya, kabel audio"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
-- 4. Outdoor & Camping
(4, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Alam C'), 'Tenda camping', 'Tenda dome untuk berkemah dan kegiatan alam. Mudah dipasang dan cukup untuk beberapa orang.', 60000, NULL, 0, 3, 3, 'img/produk/tenda-camping.jpg', 4.6, 1, 'aktif', '[["Jenis","Tenda dome"],["Kelengkapan","Flysheet, rangka tenda, pasak, tas tenda"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(4, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Alam C'), 'Sleeping bag', 'Sleeping bag hangat untuk perjalanan dan camping.', 20000, NULL, 0, 6, 6, 'img/produk/sleeping-bag.jpg', 0, 0, 'aktif', '[["Jenis","Sleeping bag"],["Kelengkapan","Tas simpan"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(4, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Alam C'), 'Kompor portable', 'Kompor portabel praktis untuk memasak saat berkemah.', 15000, NULL, 0, 4, 4, 'img/produk/kompor.jpg', 0, 0, 'aktif', '[["Jenis","Kompor portabel"],["Kelengkapan","Tas pembawa"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(4, (SELECT id_mitra FROM mitra WHERE nama_mitra = 'Mitra Alam C'), 'Carrier / tas gunung', 'Tas gunung berkapasitas besar untuk pendakian dan perjalanan.', 40000, NULL, 0, 3, 3, 'img/produk/carrier.jpg', 0, 0, 'aktif', '[["Jenis","Carrier / tas gunung"],["Kelengkapan","Rain cover"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
-- 5. Perlengkapan Acara
(5, NULL, 'Meja', 'Meja lipat untuk registrasi, pameran, dan kegiatan komunitas.', 10000, NULL, 0, 10, 10, 'img/produk/meja.jpg', 0, 0, 'aktif', '[["Jenis","Meja lipat"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(5, NULL, 'Kursi', 'Kursi lipat untuk acara, rapat, dan pertemuan.', 3000, NULL, 0, 20, 20, 'img/produk/kursi.jpg', 0, 0, 'aktif', '[["Jenis","Kursi lipat"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(5, NULL, 'Tenda acara', 'Tenda acara berkerangka untuk kegiatan di luar ruangan.', 200000, NULL, 0, 2, 2, 'img/produk/tenda-acara.jpg', 0, 0, 'aktif', '[["Jenis","Tenda acara berkerangka"],["Kelengkapan","Rangka, kain tenda, pasak"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]'),
(5, NULL, 'Backdrop & dekorasi', 'Backdrop dan dekorasi untuk foto, panggung kecil, atau sudut acara.', 120000, NULL, 0, 2, 2, 'img/produk/backdrop.jpg', 0, 0, 'aktif', '[["Jenis","Backdrop dengan rangka dan dekorasi"],["Kelengkapan","Rangka, kain"],["Pemeriksaan","Kondisi dicatat saat serah terima"]]');

-- Foto utama tiap barang
INSERT INTO `produk_foto` (`id_produk`, `url_foto`, `urutan`, `is_utama`)
SELECT `id_produk`, `foto_produk`, 1, 1 FROM `produk`;

-- Kelengkapan barang (dipakai checklist pengembalian dan serah terima)
INSERT INTO `produk_kelengkapan` (`id_produk`, `nama_item`, `jumlah`)
SELECT p.id_produk, k.item, k.jml FROM `produk` p JOIN (
  SELECT 'Proyektor Full HD' AS nama, 'Kabel daya' AS item, 1 AS jml UNION ALL
  SELECT 'Proyektor Full HD', 'Kabel HDMI', 1 UNION ALL
  SELECT 'Proyektor Full HD', 'Tas penyimpanan', 1 UNION ALL
  SELECT 'Layar proyektor', 'Tripod layar', 1 UNION ALL
  SELECT 'Layar proyektor', 'Tas pembawa', 1 UNION ALL
  SELECT 'Laptop', 'Charger', 1 UNION ALL
  SELECT 'Laptop', 'Tas laptop', 1 UNION ALL
  SELECT 'Pointer / clicker', 'Receiver USB', 1 UNION ALL
  SELECT 'Pointer / clicker', 'Baterai', 1 UNION ALL
  SELECT 'Kamera', 'Baterai', 1 UNION ALL
  SELECT 'Kamera', 'Charger', 1 UNION ALL
  SELECT 'Kamera', 'Tali kamera', 1 UNION ALL
  SELECT 'Kamera', 'Kartu memori', 1 UNION ALL
  SELECT 'Tripod', 'Tas tripod', 1 UNION ALL
  SELECT 'Lighting', 'Tripod lighting', 1 UNION ALL
  SELECT 'Lighting', 'Kabel daya', 1 UNION ALL
  SELECT 'Gimbal', 'Baterai', 1 UNION ALL
  SELECT 'Gimbal', 'Kabel pengisi', 1 UNION ALL
  SELECT 'Gimbal', 'Tas pembawa', 1 UNION ALL
  SELECT 'Speaker', 'Kabel audio', 1 UNION ALL
  SELECT 'Speaker', 'Kabel daya', 1 UNION ALL
  SELECT 'Sound system', 'Speaker', 2 UNION ALL
  SELECT 'Sound system', 'Stand speaker', 2 UNION ALL
  SELECT 'Sound system', 'Kabel XLR', 2 UNION ALL
  SELECT 'Mikrofon', 'Receiver', 1 UNION ALL
  SELECT 'Mikrofon', 'Kabel audio', 1 UNION ALL
  SELECT 'Mikrofon', 'Baterai', 2 UNION ALL
  SELECT 'Mixer', 'Kabel daya', 1 UNION ALL
  SELECT 'Mixer', 'Kabel audio', 2 UNION ALL
  SELECT 'Tenda camping', 'Flysheet', 1 UNION ALL
  SELECT 'Tenda camping', 'Rangka tenda', 1 UNION ALL
  SELECT 'Tenda camping', 'Pasak', 1 UNION ALL
  SELECT 'Tenda camping', 'Tas tenda', 1 UNION ALL
  SELECT 'Sleeping bag', 'Tas simpan', 1 UNION ALL
  SELECT 'Kompor portable', 'Tas pembawa', 1 UNION ALL
  SELECT 'Carrier / tas gunung', 'Rain cover', 1 UNION ALL
  SELECT 'Tenda acara', 'Rangka', 1 UNION ALL
  SELECT 'Tenda acara', 'Kain tenda', 1 UNION ALL
  SELECT 'Tenda acara', 'Pasak', 1 UNION ALL
  SELECT 'Backdrop & dekorasi', 'Rangka', 1 UNION ALL
  SELECT 'Backdrop & dekorasi', 'Kain', 1
) k ON k.nama = p.nama_produk;

-- Pengaturan tambahan. Tarif ongkir dan denda adalah NILAI CONTOH (desain tidak menetapkan angka).
INSERT IGNORE INTO `pengaturan` (`nama_pengaturan`, `nilai`, `keterangan`) VALUES
('pusat_nama', 'Pusat layanan pinjam.in', 'Nama pusat layanan (contoh)'),
('pusat_alamat', 'Jl. Pusat Kegiatan No. 1 (alamat contoh)', 'Alamat pusat layanan (contoh)'),
('pusat_jam', 'Senin - Sabtu, 08.00 - 17.00 (contoh)', 'Jam operasional (contoh)'),
('tarif_adalah_contoh', '1', '1 = ongkir dan denda masih nilai contoh yang perlu disepakati');

-- Akun admin demo (kata sandi: Admin12345). GANTI sebelum dipakai di luar demo.
INSERT INTO `users` (`nama_lengkap`, `email`, `no_hp`, `password`, `role`, `status_verifikasi`, `status_akun`, `setuju_syarat_at`)
SELECT 'Admin pusat', 'admin@pinjam.in', '081200000000', 'scrypt$16384$8$1$Fm/u5mIGG7YpiCOhzxJ1Gw==$Z10uEJ0AKBS4jeWAa51/ilcZlEkSoqQpuaXU0elOjtNXWsrST795MkPmbJaHip/nD7EBHfSaQZ9Gk+0qQ8MweA==', 'admin', 'disetujui', 'aktif', NOW()
FROM DUAL WHERE NOT EXISTS (SELECT 1 FROM `users` WHERE `email` = 'admin@pinjam.in');

-- Relasi produk -> mitra (dipasang terakhir; jika dijalankan ulang, baris ini boleh error)
ALTER TABLE `produk` ADD CONSTRAINT `fk_produk_mitra` FOREIGN KEY (`id_mitra`) REFERENCES `mitra` (`id_mitra`) ON DELETE SET NULL;

SET FOREIGN_KEY_CHECKS = 1;
