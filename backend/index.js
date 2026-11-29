// index.js - server pinjam.in: API + halaman web dalam satu alamat (http://localhost:3000)
require('dotenv').config();
const path = require('path');
const express = require('express');

if (!process.env.SESSION_SECRET || process.env.SESSION_SECRET.length < 32) {
  console.error('\nSESSION_SECRET belum diatur di backend/.env.');
  console.error('Buat dengan perintah ini lalu salin hasilnya ke .env sebagai SESSION_SECRET=...:');
  console.error('  node -e "console.log(require(\'crypto\').randomBytes(32).toString(\'hex\'))"\n');
  process.exit(1);
}

const A = require('./auth');
const app = express();
const FRONTEND = path.join(__dirname, '..', 'frontend');

app.disable('x-powered-by');
app.use(express.json({ limit: '100kb' }));
app.use(A.muatSesi);

app.use('/api/auth', require('./routes/auth'));
app.use('/api', require('./routes/produk'));
app.use('/api', (req, res) => res.status(404).json({ error: 'Endpoint tidak ditemukan.' }));

app.use(express.static(FRONTEND, { extensions: ['html'] }));
app.use((req, res) => res.status(404).sendFile(path.join(FRONTEND, '404.html')));

app.use((err, req, res, next) => {
  console.error(err);
  if (res.headersSent) return next(err);
  res.status(500).json({ error: 'Terjadi kesalahan pada server. Coba lagi sebentar.' });
});

module.exports = app;

if (require.main === module) {
  const port = process.env.PORT || 3000;
  app.listen(port, () => console.log(`pinjam.in berjalan di http://localhost:${port}`));
}
