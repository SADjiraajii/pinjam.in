// routes/auth.js - daftar, masuk, keluar, profil singkat, lupa & reset kata sandi
const express = require('express');
const crypto = require('crypto');
const db = require('../db');
const A = require('../auth');

const router = express.Router();
const EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
const HP = /^(\+62|62|0)8[0-9]{8,12}$/;
const sha256 = (s) => crypto.createHash('sha256').update(s).digest('hex');
const DUMMY = A.hashPassword('kata-sandi-palsu'); // menyamakan waktu respons saat email tidak ada

function normalHp(s) {
  s = String(s).replace(/[\s-]/g, '');
  if (s.startsWith('+62')) return '0' + s.slice(3);
  if (s.startsWith('62')) return '0' + s.slice(2);
  return s;
}

function cekKataSandi(kataSandi, konfirmasi, email) {
  if (kataSandi.length < 8) return { password: 'Kata sandi minimal 8 karakter.' };
  if (!/[A-Za-z]/.test(kataSandi) || !/[0-9]/.test(kataSandi)) return { password: 'Gunakan kombinasi huruf dan angka.' };
  const lokal = String(email || '').split('@')[0].toLowerCase();
  if (lokal.length >= 4 && kataSandi.toLowerCase().includes(lokal)) return { password: 'Jangan memakai bagian dari email sebagai kata sandi.' };
  if (kataSandi !== konfirmasi) return { konfirmasi_password: 'Konfirmasi kata sandi tidak sama.' };
  return {};
}

const dto = (u) => ({
  id: u.id_user, nama: u.nama_lengkap, email: u.email, no_hp: u.no_hp, role: u.role,
  status_verifikasi: u.status_verifikasi, pref_push: u.pref_push, pref_whatsapp: u.pref_whatsapp, pref_promo: u.pref_promo,
});

// ---------- Daftar ----------
router.post('/register', async (req, res) => {
  const b = req.body || {};
  const nama = String(b.nama_lengkap || '').trim();
  const email = String(b.email || '').trim().toLowerCase();
  const hp = String(b.no_hp || '').trim();
  const kataSandi = String(b.password || '');
  const galat = {};

  if (nama.length < 2 || nama.length > 100) galat.nama_lengkap = 'Tulis nama lengkap sesuai identitas.';
  if (!EMAIL.test(email) || email.length > 100) galat.email = 'Alamat email tidak valid.';
  if (!HP.test(hp.replace(/[\s-]/g, ''))) galat.no_hp = 'Nomor WhatsApp tidak valid. Contoh: 081234567890.';
  Object.assign(galat, cekKataSandi(kataSandi, String(b.konfirmasi_password || ''), email));
  if (!b.setuju_syarat) galat.setuju_syarat = 'Setujui syarat penyewaan dan privasi untuk melanjutkan.';
  if (Object.keys(galat).length) return res.status(422).json({ error: 'Periksa kembali isian formulir.', galat });

  const [ada] = await db.query('SELECT id_user FROM users WHERE email = ?', [email]);
  if (ada.length) return res.status(409).json({ error: 'Email ini sudah terdaftar.', galat: { email: 'Email ini sudah terdaftar. Coba masuk.' } });

  const hash = await A.hashPassword(kataSandi);
  const [hasil] = await db.query(
    `INSERT INTO users (nama_lengkap, email, no_hp, password, role, status_verifikasi, status_akun, pref_push, pref_whatsapp, setuju_syarat_at)
     VALUES (?, ?, ?, ?, 'penyewa', 'belum', 'aktif', 1, ?, NOW())`,
    [nama, email, normalHp(hp), hash, b.pref_whatsapp ? 1 : 0]
  );
  await db.query('INSERT INTO keranjang (id_user) VALUES (?)', [hasil.insertId]);

  const [baris] = await db.query('SELECT * FROM users WHERE id_user = ?', [hasil.insertId]);
  A.setSesi(res, baris[0], false);
  res.status(201).json({ pesan: 'Akun berhasil dibuat.', pengguna: dto(baris[0]) });
});

// ---------- Masuk ----------
router.post('/login', async (req, res) => {
  const email = String((req.body || {}).email || '').trim().toLowerCase();
  const kataSandi = String((req.body || {}).password || '');
  if (!email || !kataSandi) {
    return res.status(422).json({ error: 'Isi email dan kata sandi.', galat: { ...(!email && { email: 'Isi alamat email.' }), ...(!kataSandi && { password: 'Isi kata sandi.' }) } });
  }
  const kunci = `login|${req.ip}|${email}`;
  const tunggu = A.sisaTunggu(kunci, 8);
  if (tunggu) return res.status(429).json({ error: `Terlalu banyak percobaan. Coba lagi sekitar ${tunggu} menit.` });

  const [baris] = await db.query('SELECT * FROM users WHERE email = ?', [email]);
  const pengguna = baris[0];
  const cocok = await A.verifyPassword(kataSandi, pengguna ? pengguna.password : await DUMMY);
  if (!pengguna || !cocok) {
    A.catat(kunci, 10 * 60 * 1000);
    return res.status(401).json({ error: 'Email atau kata sandi tidak sesuai.' });
  }
  if (pengguna.status_akun !== 'aktif') return res.status(403).json({ error: 'Akun ini sedang tidak aktif. Hubungi pusat bantuan.' });

  A.lupakan(kunci);
  A.setSesi(res, pengguna, !!(req.body || {}).ingat);
  res.json({ pesan: 'Berhasil masuk.', pengguna: dto(pengguna) });
});

// ---------- Keluar & profil singkat ----------
router.post('/logout', (req, res) => {
  A.hapusSesi(res);
  res.json({ pesan: 'Kamu sudah keluar.' });
});

router.get('/me', async (req, res) => {
  // Tamu mendapat 200 dengan pengguna: null (bukan 401) agar konsol browser tidak penuh galat merah.
  if (!req.sesi) return res.json({ pengguna: null });
  const [baris] = await db.query('SELECT * FROM users WHERE id_user = ?', [req.sesi.u]);
  if (!baris[0] || baris[0].status_akun !== 'aktif') {
    A.hapusSesi(res);
    return res.json({ pengguna: null });
  }
  res.json({ pengguna: dto(baris[0]) });
});

// ---------- Lupa kata sandi ----------
router.post('/lupa', async (req, res) => {
  const email = String((req.body || {}).email || '').trim().toLowerCase();
  if (!EMAIL.test(email)) return res.status(422).json({ error: 'Alamat email tidak valid.', galat: { email: 'Alamat email tidak valid.' } });

  const kunci = `lupa|${req.ip}`;
  if (A.sisaTunggu(kunci, 10)) return res.status(429).json({ error: 'Terlalu banyak permintaan. Coba lagi beberapa menit lagi.' });
  A.catat(kunci, 10 * 60 * 1000);

  let tautanDemo = null;
  const [baris] = await db.query("SELECT id_user FROM users WHERE email = ? AND status_akun = 'aktif'", [email]);
  if (baris.length) {
    const token = crypto.randomBytes(32).toString('hex');
    await db.query('UPDATE reset_password SET used_at = NOW() WHERE id_user = ? AND used_at IS NULL', [baris[0].id_user]);
    await db.query(
      'INSERT INTO reset_password (id_user, token_hash, expired_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 1 HOUR))',
      [baris[0].id_user, sha256(token)]
    );
    const dasar = process.env.BASE_URL || `http://localhost:${process.env.PORT || 3000}`;
    const tautan = `${dasar}/reset-sandi.html?token=${token}`;
    console.log(`\n[DEMO] Tautan reset kata sandi untuk ${email}:\n${tautan}\n`); // pengganti email sungguhan
    if (process.env.MODE_DEMO === 'true') tautanDemo = tautan;
  }
  // Jawaban sama baik email terdaftar maupun tidak, agar email orang lain tidak bisa ditebak.
  res.json({ pesan: 'Jika email terdaftar, petunjuk pengaturan ulang akan dikirim.', demo_link: tautanDemo });
});

router.post('/reset', async (req, res) => {
  const b = req.body || {};
  const token = String(b.token || '');
  const kataSandi = String(b.password || '');
  const galat = cekKataSandi(kataSandi, String(b.konfirmasi_password || ''), '');
  if (Object.keys(galat).length) return res.status(422).json({ error: 'Periksa kembali kata sandi baru.', galat });

  const [baris] = await db.query(
    'SELECT id_reset, id_user FROM reset_password WHERE token_hash = ? AND used_at IS NULL AND expired_at > NOW()',
    [sha256(token)]
  );
  if (!baris.length) return res.status(400).json({ error: 'Tautan tidak valid atau sudah kedaluwarsa. Minta tautan baru.' });

  await db.query('UPDATE users SET password = ? WHERE id_user = ?', [await A.hashPassword(kataSandi), baris[0].id_user]);
  await db.query('UPDATE reset_password SET used_at = NOW() WHERE id_user = ? AND used_at IS NULL', [baris[0].id_user]);
  res.json({ pesan: 'Kata sandi diperbarui. Silakan masuk dengan kata sandi baru.' });
});

module.exports = router;
