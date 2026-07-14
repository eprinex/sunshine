/**
 * Uploads release APK to Firebase Storage while preserving the download token
 * so Remote Config android_apk_url keeps working.
 *
 * Usage: node scripts/upload-release-apk.mjs [path-to-apk]
 */
import { readFileSync, existsSync } from 'fs';
import { resolve, dirname } from 'path';
import { fileURLToPath } from 'url';
import { initializeApp, cert } from 'firebase-admin/app';
import { getStorage } from 'firebase-admin/storage';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = resolve(__dirname, '..');
const saPath = resolve(root, 'admin-panel/service-account.json');
const DOWNLOAD_TOKEN = '250a3164-f8a8-4fcd-a762-ae5434050e3f';
const DESTINATION = 'app-release.apk';
const BUCKET = 'superapp-9d985.firebasestorage.app';

const apkPath = resolve(
  process.argv[2] ||
    resolve(root, 'build/app/outputs/flutter-apk/app-release.apk'),
);

if (!existsSync(saPath)) {
  console.error('Missing admin-panel/service-account.json');
  process.exit(1);
}
if (!existsSync(apkPath)) {
  console.error(`APK not found: ${apkPath}`);
  process.exit(1);
}

initializeApp({
  credential: cert(JSON.parse(readFileSync(saPath, 'utf8'))),
  storageBucket: BUCKET,
});

const bucket = getStorage().bucket();
await bucket.upload(apkPath, {
  destination: DESTINATION,
  metadata: {
    contentType: 'application/vnd.android.package-archive',
    metadata: {
      firebaseStorageDownloadTokens: DOWNLOAD_TOKEN,
    },
    cacheControl: 'public,max-age=60',
  },
});

const url = `https://firebasestorage.googleapis.com/v0/b/${BUCKET}/o/${encodeURIComponent(DESTINATION)}?alt=media&token=${DOWNLOAD_TOKEN}`;
console.log('Uploaded:', DESTINATION);
console.log('URL:', url);
