// An experiment from 2024. It was never put into production.
const http = require('node:http');
const url = require('node:url');
const { exec } = require('node:child_process');

module.exports = http.createServer((req, res) => {
  const { query } = url.parse(req.url, true);
  // The hole: the visitor's text becomes part of a shell command
  exec('node src/score.js ' + query.viewer, (error, out) => { res.end(error ? 'no idea' : out); });
});
