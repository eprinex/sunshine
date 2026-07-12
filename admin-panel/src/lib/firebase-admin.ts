import { App, cert, getApps, initializeApp, ServiceAccount } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { getDatabase } from "firebase-admin/database";
import { getMessaging } from "firebase-admin/messaging";
import { getStorage } from "firebase-admin/storage";
import { readFileSync } from "fs";
import { resolve } from "path";

function loadServiceAccount(): ServiceAccount {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (raw) {
    return JSON.parse(raw) as ServiceAccount;
  }
  const pathEnv = process.env.FIREBASE_SERVICE_ACCOUNT_PATH;
  if (pathEnv) {
    const full = resolve(process.cwd(), pathEnv);
    return JSON.parse(readFileSync(full, "utf8")) as ServiceAccount;
  }
  throw new Error(
    "FIREBASE_SERVICE_ACCOUNT or FIREBASE_SERVICE_ACCOUNT_PATH is required",
  );
}

function getAdminApp(): App {
  if (getApps().length) {
    return getApps()[0]!;
  }
  const serviceAccount = loadServiceAccount();
  return initializeApp({
    credential: cert(serviceAccount),
    projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID || "superapp-9d985",
    databaseURL:
      process.env.NEXT_PUBLIC_FIREBASE_DATABASE_URL ||
      "https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app",
    storageBucket:
      process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET ||
      "superapp-9d985.firebasestorage.app",
  });
}

export function adminAuth() {
  return getAuth(getAdminApp());
}

export function adminDb() {
  return getFirestore(getAdminApp());
}

export function adminRtdb() {
  return getDatabase(getAdminApp());
}

export function adminMessaging() {
  return getMessaging(getAdminApp());
}

export function adminStorage() {
  return getStorage(getAdminApp());
}
