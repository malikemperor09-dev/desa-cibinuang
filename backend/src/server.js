'use strict';

const http = require('node:http');
const config = require('./config');
const { getDb } = require('./db');
const { seedDatabase } = require('./seed');
const { handleRequest } = require('./routes');
const { sendError } = require('./utils');

function createServer() {
  const db = getDb();
  seedDatabase(db);

  return http.createServer(async (req, res) => {
    try {
      await handleRequest(req, res);
    } catch (err) {
      const status = err && err.statusCode ? err.statusCode : 500;
      const message =
        status >= 500
          ? 'Terjadi kesalahan internal pada server.'
          : err.message || 'Permintaan tidak dapat diproses.';
      if (status >= 500 && process.env.NODE_ENV !== 'test') {
        console.error('[ERROR]', req.method, req.url, err);
      }
      if (!res.headersSent) {
        sendError(res, status, message);
      }
    }
  });
}

if (require.main === module) {
  const server = createServer();
  server.listen(config.port, config.host, () => {
    console.log(`Server Backend Desa Cibinuang berjalan di http://${config.host}:${config.port}`);
    console.log(`Database SQLite : ${config.dbPath}`);
    console.log(`Uploads Folder  : ${config.uploadDir}`);
    console.log(`Balai Desa GPS  : ${config.office.lat}, ${config.office.lng} (radius ${config.office.radiusMeters}m)`);
  });
}

module.exports = { createServer };
