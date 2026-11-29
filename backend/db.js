// db.js - koneksi MySQL (pengaturan dibaca dari backend/.env)
const mysql = require('mysql2/promise');

module.exports = mysql.createPool({
  host: process.env.DB_HOST || 'localhost',
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASS || '',
  database: process.env.DB_NAME || 'pinjam_in',
  waitForConnections: true,
  connectionLimit: 10,
});
