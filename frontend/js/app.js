// app.js - fungsi bersama semua halaman pinjam.in
const SETELAH_LOGIN = '/index.html'; // diganti ke /beranda.html saat Beranda selesai (Tahap 2)

// ---------- Ikon (garis sederhana) ----------
const IKON = {
  email: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m3 7 9 6 9-6"/>',
  mata: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
  mataCoret: '<path d="M3 3l18 18"/><path d="M10.6 6.1A10.9 10.9 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.2 4.2M6.6 6.6C3.7 8.4 2 12 2 12s3.5 7 10 7c1.6 0 3-.4 4.3-1"/>',
  panah: '<path d="M5 12h14M13 6l6 6-6 6"/>',
  panahKiri: '<path d="M19 12H5M11 6l-6 6 6 6"/>',
  perisai: '<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6l8-3z"/><path d="m9 12 2 2 4-4"/>',
  kunci: '<circle cx="8" cy="15" r="4"/><path d="M11 12l9-9M16 7l3 3"/>',
  gembok: '<rect x="5" y="11" width="14" height="9" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
  hati: '<path d="M12 20s-7-4.5-9-9a5 5 0 0 1 9-3 5 5 0 0 1 9 3c-2 4.5-9 9-9 9z"/>',
  kalender: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  kirim: '<path d="M22 2 11 13M22 2l-7 20-4-9-9-4 20-7z"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/>',
  suratCentang: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m3 7 9 6 9-6"/><path d="m15 17 2 2 4-4"/>',
};
function ikon(nama, ukuran = 16) {
  return `<svg width="${ukuran}" height="${ukuran}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${IKON[nama] || ''}</svg>`;
}

// ---------- Utilitas ----------
function esc(teks) { // cegah XSS: selalu bungkus teks dari pengguna/database sebelum masuk innerHTML
  return String(teks ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

async function api(url, opsi = {}) {
  const res = await fetch(url, {
    method: opsi.method || 'GET',
    headers: opsi.body ? { 'Content-Type': 'application/json' } : {},
    body: opsi.body ? JSON.stringify(opsi.body) : undefined,
    credentials: 'same-origin',
  });
  let data = null;
  try { data = await res.json(); } catch { /* respons bukan JSON */ }
  if (!res.ok) {
    const err = new Error((data && data.error) || 'Terjadi kesalahan. Coba lagi.');
    err.status = res.status;
    err.galat = (data && data.galat) || {};
    throw err;
  }
  return data;
}

async function penggunaSaatIni() {
  try { return (await api('/api/auth/me')).pengguna; } catch { return null; }
}

function toast(pesan) {
  const el = document.createElement('div');
  el.className = 'toast';
  el.setAttribute('role', 'status');
  el.textContent = pesan;
  document.body.appendChild(el);
  setTimeout(() => el.remove(), 3200);
}

// ---------- Header & footer ----------
function renderHeader(p, aktif = '') {
  if (!p) {
    return `<header class="header"><div class="wadah header-isi">
      <div class="header-kiri"><a class="logo" href="/index.html">pinjam.in</a><span class="tagline">Barang untuk setiap rencana.</span></div>
      <div class="header-kanan">
        <a href="/index.html#cara-sewa">Cara sewa</a><a href="/mitra.html">Jadi mitra</a>
        <a class="btn" href="/masuk.html">Masuk</a><a class="btn btn-utama" href="/daftar.html">Daftar akun</a>
      </div></div></header>`;
  }
  const menu = [['beranda', '/beranda.html', 'Beranda'], ['katalog', '/katalog.html', 'Katalog barang'], ['wishlist', '/wishlist.html', 'Wishlist'],
    ['pesanan', '/pesanan.html', 'Pesanan saya'], ['bantuan', '/bantuan.html', 'Pusat bantuan']]
    .map(([k, href, teks]) => `<a href="${href}" class="${k === aktif ? 'aktif' : ''}">${teks}</a>`).join('');
  return `<header class="header"><div class="wadah header-isi">
    <div class="header-kiri"><a class="logo" href="/index.html">pinjam.in</a><nav class="nav">${menu}</nav></div>
    <div class="header-kanan">
      <a href="/notifikasi.html">Notifikasi</a><a href="/keranjang.html">Keranjang</a>
      <span class="nama-pengguna">${esc(p.nama.split(' ')[0])}</span>
      <button class="btn" type="button" id="tombol-keluar">Keluar</button>
    </div></div></header>`;
}

function renderFooter() {
  return `<footer class="footer"><div class="wadah footer-isi">
    <span>pinjam.in &middot; Barang untuk setiap rencana.</span>
    <span><a href="/syarat.html">Syarat &amp; privasi</a> &middot; <a href="/bantuan.html">Bantuan</a></span>
  </div></footer>`;
}

// Dipanggil di awal tiap halaman. redirectJikaLogin: halaman tamu (masuk/daftar) dialihkan bila sudah masuk.
async function mulaiHalaman({ redirectJikaLogin = false, aktif = '' } = {}) {
  const p = await penggunaSaatIni();
  if (p && redirectJikaLogin) { location.replace(SETELAH_LOGIN); return p; }
  document.getElementById('header').innerHTML = renderHeader(p, aktif);
  document.getElementById('footer').innerHTML = renderFooter();
  const keluar = document.getElementById('tombol-keluar');
  if (keluar) keluar.addEventListener('click', async () => { await api('/api/auth/logout', { method: 'POST' }); location.href = '/masuk.html'; });
  pasangTombolSandi();
  return p;
}

// ---------- Formulir ----------
function pasangTombolSandi() {
  document.querySelectorAll('[data-toggle-sandi]').forEach((tombol) => {
    tombol.innerHTML = ikon('mata');
    tombol.setAttribute('aria-label', 'Tampilkan kata sandi');
    tombol.addEventListener('click', () => {
      const input = tombol.closest('.field').querySelector('input');
      const tampil = input.type === 'password';
      input.type = tampil ? 'text' : 'password';
      tombol.innerHTML = ikon(tampil ? 'mataCoret' : 'mata');
      tombol.setAttribute('aria-label', tampil ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi');
    });
  });
  document.querySelectorAll('[data-ikon]').forEach((el) => { el.innerHTML = ikon(el.dataset.ikon, +el.dataset.ukuran || 16); });
}

function bersihkanGalat(form) {
  form.querySelectorAll('.galat').forEach((el) => el.classList.remove('galat'));
  form.querySelectorAll('.pesan-galat').forEach((el) => el.remove());
  const kotak = form.querySelector('.kotak-galat');
  if (kotak) { kotak.hidden = true; kotak.textContent = ''; }
}

function tampilkanGalat(form, err) {
  const kotak = form.querySelector('.kotak-galat');
  const perField = err.galat || {};
  Object.keys(perField).forEach((nama) => {
    const input = form.elements[nama];
    const wadah = input && input.closest('.field, .cek');
    if (!wadah) return;
    wadah.classList.add('galat');
    const p = document.createElement('p');
    p.className = 'pesan-galat';
    p.textContent = perField[nama];
    wadah.insertAdjacentElement('afterend', p);
    input.setAttribute('aria-invalid', 'true');
  });
  if (kotak && !Object.keys(perField).length) { kotak.textContent = err.message; kotak.hidden = false; }
  else if (kotak && err.status !== 422 && err.status !== 409) { kotak.textContent = err.message; kotak.hidden = false; }
  const pertama = form.querySelector('.galat input');
  if (pertama) pertama.focus();
}

// Membungkus pengiriman formulir: nonaktifkan tombol, jalankan aksi, tampilkan galat.
function kirimForm(form, aksi) {
  form.addEventListener('submit', async (e) => {
    e.preventDefault();
    bersihkanGalat(form);
    const tombol = form.querySelector('button[type="submit"]');
    const teksAwal = tombol.innerHTML;
    tombol.disabled = true;
    try { await aksi(); } catch (err) { tampilkanGalat(form, err); }
    finally { tombol.disabled = false; tombol.innerHTML = teksAwal; }
  });
}
