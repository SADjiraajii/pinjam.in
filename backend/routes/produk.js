// routes/produk.js - daftar barang (publik). Diperluas di Tahap 2.
const express = require('express');
const db = require('../db');
const router = express.Router();

router.get('/products', async (req, res) => {
  const [baris] = await db.query(
    `SELECT p.id_produk, p.nama_produk, p.deskripsi, p.harga_per_hari, p.harga_per_jam,
            p.stok_total, p.foto_produk, p.rating, p.terlaris, k.nama_kategori
       FROM produk p JOIN kategori k ON k.id_kategori = p.id_kategori
      WHERE p.status_produk = 'aktif'
      ORDER BY p.id_kategori, p.id_produk`
  );
  res.json(baris);
});

module.exports = router;
