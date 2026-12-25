const crypto = require('crypto');
const { getAdmin } = require('./firebase');

const MINUTE = 60 * 1000;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

const LIMITS = {
  otpSend: [{ max: 5, windowMs: HOUR }, { max: 10, windowMs: DAY }],
  otpSendIp: [{ max: 30, windowMs: HOUR }],
  otpVerify: [{ max: 5, windowMs: 15 * MINUTE }, { max: 15, windowMs: DAY }],
  email: [{ max: 30, windowMs: HOUR }],
};

function hashKey(value) {
  return crypto.createHash('sha256').update(value).digest('hex');
}

/**
 * Mencatat satu percobaan secara atomik.
 * Mengembalikan false jika batas pada salah satu jendela waktu sudah tercapai.
 */
async function consume(limitName, subject, now = Date.now()) {
  const limits = LIMITS[limitName];
  const firestore = getAdmin().firestore();
  const ref = firestore
    .collection('rate_limits')
    .doc(hashKey(`${limitName}|${subject}`));

  return firestore.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const longest = Math.max(...limits.map((l) => l.windowMs));
    const hits = (snap.exists ? snap.data().hits : []).filter(
      (t) => t > now - longest
    );
    const blocked = limits.some(
      (l) => hits.filter((t) => t > now - l.windowMs).length >= l.max
    );
    if (blocked) return false;
    tx.set(ref, { hits: [...hits, now] });
    return true;
  });
}

/** Menandai token sudah dipakai. False jika sebelumnya pernah dipakai. */
async function markUsedOnce(token) {
  const ref = getAdmin().firestore().collection('used_tokens').doc(hashKey(token));
  try {
    await ref.create({ usedAt: Date.now() });
    return true;
  } catch (err) {
    if (err.code === 6) return false; // ALREADY_EXISTS
    throw err;
  }
}

function clientIp(req) {
  return String(req.headers?.['x-forwarded-for'] || 'unknown').split(',')[0].trim();
}

module.exports = { consume, markUsedOnce, clientIp };
