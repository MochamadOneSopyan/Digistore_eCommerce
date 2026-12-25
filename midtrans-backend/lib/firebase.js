const admin = require('firebase-admin');

const PROJECT_ID = process.env.FIREBASE_PROJECT_ID || 'digistore-app-6145f';

/** True jika backend boleh membaca/menulis Firestore. */
function hasFirestore() {
  return Boolean(
    (process.env.FIREBASE_SERVICE_ACCOUNT || '').trim() ||
      process.env.FIRESTORE_EMULATOR_HOST
  );
}

function getAdmin() {
  if (admin.apps.length > 0) return admin;

  const raw = (process.env.FIREBASE_SERVICE_ACCOUNT || '').trim();
  if (!raw) {
    // Cukup untuk memverifikasi ID token, tetapi tidak untuk Firestore.
    admin.initializeApp({ projectId: PROJECT_ID });
    return admin;
  }

  let serviceAccount;
  try {
    serviceAccount = JSON.parse(raw);
  } catch {
    throw new Error('Format JSON FIREBASE_SERVICE_ACCOUNT tidak valid.');
  }
  admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
  return admin;
}

/** Mengembalikan isi ID token Firebase dari header Authorization, atau null. */
async function verifyUser(req) {
  const match = /^Bearer (.+)$/.exec(String(req.headers?.authorization || ''));
  if (!match) return null;
  try {
    return await getAdmin().auth().verifyIdToken(match[1]);
  } catch {
    return null;
  }
}

async function isAdminUser(uid) {
  if (!hasFirestore()) return false;
  const snap = await getAdmin().firestore().collection('users').doc(uid).get();
  return snap.exists && snap.data().role === 'admin';
}

module.exports = { getAdmin, hasFirestore, verifyUser, isAdminUser };
