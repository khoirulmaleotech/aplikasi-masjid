// Penyimpanan file upload: mendukung DigitalOcean Spaces (S3-compatible)
// dengan fallback ke folder lokal backend/data/uploads bila kredensial belum disetel.
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { uid } = require('./util');

const UPLOAD_DIR = path.join(path.dirname(process.env.DB_FILE || path.join(__dirname, '..', 'data', 'db.json')), 'uploads');

function isSpacesConfigured() {
  return Boolean(process.env.DO_SPACES_KEY && process.env.DO_SPACES_SECRET);
}

const sha256Hex = (data) => crypto.createHash('sha256').update(data).digest('hex');
const hmac = (key, data) => crypto.createHmac('sha256', key).update(data).digest();

async function uploadToSpaces(key, buf, contentType) {
  const accessKey = process.env.DO_SPACES_KEY;
  const secretKey = process.env.DO_SPACES_SECRET;
  const bucket = process.env.DO_SPACES_BUCKET || 'masjid-saifillah';
  const region = process.env.DO_SPACES_REGION || 'sgp1';
  const endpoint = (process.env.DO_SPACES_ENDPOINT || `https://${region}.digitaloceanspaces.com`).replace(/\/+$/, '');
  const cdnUrl = (process.env.DO_SPACES_CDN_URL || `https://${bucket}.${region}.cdn.digitaloceanspaces.com`).replace(/\/+$/, '');

  const url = new URL(`${endpoint}/${bucket}/${key}`);
  const now = new Date();
  const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, '');
  const dateStamp = amzDate.slice(0, 8);
  const payloadHash = sha256Hex(buf);

  const headers = {
    host: url.host,
    'x-amz-acl': 'public-read',
    'x-amz-content-sha256': payloadHash,
    'x-amz-date': amzDate,
  };
  const signedHeaders = Object.keys(headers).sort().join(';');
  const canonicalHeaders = Object.keys(headers).sort().map((k) => `${k}:${headers[k]}\n`).join('');
  const canonicalRequest = ['PUT', url.pathname, '', canonicalHeaders, signedHeaders, payloadHash].join('\n');

  const scope = `${dateStamp}/${region}/s3/aws4_request`;
  const stringToSign = ['AWS4-HMAC-SHA256', amzDate, scope, sha256Hex(canonicalRequest)].join('\n');
  const kDate = hmac('AWS4' + secretKey, dateStamp);
  const kRegion = hmac(kDate, region);
  const kService = hmac(kRegion, 's3');
  const kSigning = hmac(kService, 'aws4_request');
  const signature = crypto.createHmac('sha256', kSigning).update(stringToSign).digest('hex');

  const res = await fetch(url.toString(), {
    method: 'PUT',
    headers: {
      ...headers,
      'Content-Type': contentType,
      Authorization: `AWS4-HMAC-SHA256 Credential=${accessKey}/${scope}, SignedHeaders=${signedHeaders}, Signature=${signature}`,
    },
    body: buf,
  });

  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`Upload DigitalOcean Spaces gagal (${res.status}): ${text.slice(0, 200)}`);
  }
  return `${cdnUrl}/${key}`;
}

async function saveUploadedImage(buf, ext, contentType, folder = 'products') {
  const name = uid() + '.' + ext;
  if (isSpacesConfigured()) {
    return uploadToSpaces(`${folder}/${name}`, buf, contentType);
  }
  fs.mkdirSync(UPLOAD_DIR, { recursive: true });
  fs.writeFileSync(path.join(UPLOAD_DIR, name), buf);
  return '/uploads/' + name;
}

module.exports = { isSpacesConfigured, saveUploadedImage };
