#!/usr/bin/env node
/**
 * Sync Firestore users/{uid} displayName/photoUrl from Firebase Auth.
 *
 * Usage:
 *   FIREBASE_SERVICE_ACCOUNT_PATH=./service-account.json node scripts/sync-user-from-auth.mjs <uid-or-email>
 */
import { readFileSync } from "fs";
import { resolve, dirname } from "path";
import { fileURLToPath } from "url";
import { initializeApp, cert } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";

const __dirname = dirname(fileURLToPath(import.meta.url));
const target = process.argv[2];

if (!target) {
  console.error("Usage: node scripts/sync-user-from-auth.mjs <uid-or-email>");
  process.exit(1);
}

function loadCred() {
  if (process.env.FIREBASE_SERVICE_ACCOUNT) {
    return JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT);
  }
  const path =
    process.env.FIREBASE_SERVICE_ACCOUNT_PATH ||
    resolve(__dirname, "../service-account.json");
  return JSON.parse(readFileSync(path, "utf8"));
}

const app = initializeApp({
  credential: cert(loadCred()),
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID || "superapp-9d985",
});
const auth = getAuth(app);
const db = getFirestore(app);

async function main() {
  const user = target.includes("@")
    ? await auth.getUserByEmail(target)
    : await auth.getUser(target);

  const google = user.providerData.find((p) => p.providerId === "google.com");
  const authName = (google?.displayName || user.displayName || "").trim();
  const authPhoto = google?.photoURL || user.photoURL || null;

  const ref = db.collection("users").doc(user.uid);
  const snap = await ref.get();
  const before = snap.exists ? snap.data() : null;

  console.log("UID:", user.uid);
  console.log("Email:", user.email);
  console.log("Auth displayName:", user.displayName);
  console.log("Google provider displayName:", google?.displayName ?? "(none)");
  console.log("Firestore displayName:", before?.displayName ?? "(missing doc)");
  console.log("Chosen sync name:", authName || "(empty)");

  if (!authName && !authPhoto) {
    console.log("Nothing to sync — Auth has no displayName/photoURL.");
    process.exit(0);
  }

  const updates = {
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (authName) {
    updates.displayName = authName;
    updates.displayNameLower = authName.toLowerCase();
  }
  if (authPhoto) updates.photoUrl = authPhoto;

  if (snap.exists) {
    await ref.update(updates);
  } else {
    await ref.set(
      {
        uid: user.uid,
        email: user.email || "",
        emailLower: (user.email || "").toLowerCase(),
        ...updates,
      },
      { merge: true },
    );
  }

  console.log("OK: Firestore users/" + user.uid + " updated from Auth.");
  if (
    before?.displayName &&
    authName &&
    before.displayName === authName
  ) {
    console.log(
      "NOTE: Firestore already matched Auth. If Google account name changed but Auth is still old, user must open the updated app (Google silent sign-in sync) or re-login.",
    );
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
