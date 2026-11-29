// auth.js - keamanan akun: hash kata sandi, cookie sesi bertanda tangan, pembatas percobaan.
// Hanya memakai modul bawaan Node.js (crypto), jadi tidak perlu npm install tambahan.
const crypto = require('crypto');
const { promisify } = require('util');
const scrypt = promisify(crypto.scrypt);

const NAMA_COOKIE = 'pinjam_sesi';

// ---------- Kata sandi (scrypt + salt acak) ----------
async function hashPassword(kataSandi) {
  const salt = crypto.randomBytes(16);
  const N = 16384, r = 8, p = 1;
  const kunci = await scrypt(kataSandi, salt, 64, { N, r, p });
  return `scrypt$${N}$${r}$${p}$${salt.toString('base64')}$${kunci.toString('base64')}`;
}

async function verifyPassword(kataSandi, tersimpan) {
  try {
    const [alg, N, r, p, salt, hash] = String(tersimpan).split('$');
    if (alg !== 'scrypt') return false;
    const harapan = Buffer.from(hash, 'base64');
    const kunci = await scrypt(kataSandi, Buffer.from(salt, 'base64'), harapan.length, { N: +N, r: +r, p: +p });
    return kunci.length === harapan.length && crypto.timingSafeEqual(kunci, harapan);
  } catch {
    return false;
  }
}

// ---------- Sesi: token = isi.tandatangan (HMAC-SHA256) ----------
function rahasia() {
  const s = process.env.SESSION_SECRET;
  if (!s || s.length < 32) throw new Error('SESSION_SECRET belum diatur di backend/.env (minimal 32 karakter).');
  return s;
}
const tandai = (isi) => crypto.createHmac('sha256', rahasia()).update(isi).digest('base64url');

function buatToken(pengguna, detik) {
  const isi = Buffer.from(JSON.stringify({
    u: pengguna.id_user,
    r: pengguna.role,
    e: Math.floor(Date.now() / 1000) + detik,
  })).toString('base64url');
  return `${isi}.${tandai(isi)}`;
}

function bacaToken(token) {
  if (!token || !token.includes('.')) return null;
  const [isi, tanda] = token.split('.');
  const a = Buffer.from(tanda || ''), b = Buffer.from(tandai(isi));
  if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) return null;
  try {
    const data = JSON.parse(Buffer.from(isi, 'base64url').toString());
    return data.e > Date.now() / 1000 ? data : null; // u = id_user, r = role
  } catch {
    return null;
  }
}

function bacaCookie(header) {
  const hasil = {};
  String(header || '').split(';').forEach((bagian) => {
    const i = bagian.indexOf('=');
    if (i > 0) {
      try { hasil[bagian.slice(0, i).trim()] = decodeURIComponent(bagian.slice(i + 1).trim()); } catch { /* abaikan */ }
    }
  });
  return hasil;
}

function setSesi(res, pengguna, ingat) {
  const detik = ingat ? 30 * 24 * 3600 : 12 * 3600;
  let cookie = `${NAMA_COOKIE}=${buatToken(pengguna, detik)}; HttpOnly; SameSite=Lax; Path=/`;
  if (ingat) cookie += `; Max-Age=${detik}`; // tanpa "ingat saya": cookie hilang saat browser ditutup
  res.setHeader('Set-Cookie', cookie);
}

function hapusSesi(res) {
  res.setHeader('Set-Cookie', `${NAMA_COOKIE}=; HttpOnly; SameSite=Lax; Path=/; Max-Age=0`);
}

// ---------- Middleware ----------
function muatSesi(req, res, next) {
  req.sesi = bacaToken(bacaCookie(req.headers.cookie)[NAMA_COOKIE]); // {u, r, e} atau null
  next();
}

function wajibLogin(req, res, next) {
  if (!req.sesi) return res.status(401).json({ error: 'Silakan masuk terlebih dahulu.' });
  next();
}

function wajibPeran(...peran) {
  return (req, res, next) => {
    if (!req.sesi) return res.status(401).json({ error: 'Silakan masuk terlebih dahulu.' });
    if (!peran.includes(req.sesi.r)) return res.status(403).json({ error: 'Kamu tidak punya akses ke bagian ini.' });
    next();
  };
}

// ---------- Pembatas percobaan (melawan tebak-tebakan kata sandi) ----------
const catatan = new Map();
function catat(kunci, jendelaMs) {
  const kini = Date.now();
  let d = catatan.get(kunci);
  if (!d || d.sampai < kini) d = { n: 0, sampai: kini + jendelaMs };
  d.n += 1;
  catatan.set(kunci, d);
  return d.n;
}
// Mengembalikan sisa menit jika sudah melewati batas, selain itu 0.
function sisaTunggu(kunci, maks) {
  const d = catatan.get(kunci);
  if (d && d.sampai > Date.now() && d.n >= maks) return Math.max(1, Math.ceil((d.sampai - Date.now()) / 60000));
  return 0;
}
const lupakan = (kunci) => catatan.delete(kunci);

module.exports = {
  hashPassword, verifyPassword, setSesi, hapusSesi, muatSesi, wajibLogin, wajibPeran,
  catat, sisaTunggu, lupakan, bacaToken, buatToken,
};
