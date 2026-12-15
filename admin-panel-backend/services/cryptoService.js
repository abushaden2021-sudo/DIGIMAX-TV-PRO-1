const crypto = require('crypto');

const RAW_KEY = (process.env.AES_SECRET_KEY || 'DIGIMAX_TV_PRO_SECRET_KEY_32BYTE').padEnd(32, '0').slice(0, 32);
const KEY_BUFFER = Buffer.from(RAW_KEY, 'utf8');

/**
 * تشفير البيانات بخوارزمية AES-256-CBC لحماية روابط الهوستات وبيانات الاشتراك
 */
function encryptPayload(dataObj) {
  const iv = crypto.randomBytes(16);
  const cipher = crypto.createCipheriv('aes-256-cbc', KEY_BUFFER, iv);
  const jsonText = JSON.stringify(dataObj);
  let encrypted = cipher.update(jsonText, 'utf8', 'base64');
  encrypted += cipher.final('base64');
  return {
    iv: iv.toString('base64'),
    payload: encrypted
  };
}

/**
 * فك تشفير البيانات
 */
function decryptPayload(ivBase64, encryptedBase64) {
  const iv = Buffer.from(ivBase64, 'base64');
  const decipher = crypto.createDecipheriv('aes-256-cbc', KEY_BUFFER, iv);
  let decrypted = decipher.update(encryptedBase64, 'base64', 'utf8');
  decrypted += decipher.final('utf8');
  return JSON.parse(decrypted);
}

/**
 * توليد كود أكتف عشوائي احترافي
 */
function generateActiveCode(prefix = 'DIGI') {
  const part1 = crypto.randomBytes(2).toString('hex').toUpperCase();
  const part2 = crypto.randomBytes(2).toString('hex').toUpperCase();
  const part3 = crypto.randomBytes(2).toString('hex').toUpperCase();
  return `${prefix}-${part1}-${part2}-${part3}`;
}

module.exports = {
  encryptPayload,
  decryptPayload,
  generateActiveCode
};
