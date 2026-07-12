#!/usr/bin/env node
/**
 * Assign admin:true custom claim to a Firebase Auth user.
 *
 * Usage:
 *   FIREBASE_SERVICE_ACCOUNT_PATH=./service-account.json node scripts/set-admin-claim.mjs <uid-or-email>
 */
import { readFileSync } from "fs";
import { resolve, dirname } from "path";
import { fileURLToPath } from "url";
import { initializeApp, cert } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";

const __dirname = dirname(fileURLToPath(import.meta.url));
const target = process.argv[2];

if (!target) {
  console.error("Usage: node scripts/set-admin-claim.mjs <uid-or-email>");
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

const app = initializeApp({ credential: cert(loadCred()) });
const auth = getAuth(app);

async function main() {
  let user;
  if (target.includes("@")) {
    user = await auth.getUserByEmail(target);
  } else {
    user = await auth.getUser(target);
  }

  const claims = { ...(user.customClaims || {}), admin: true };
  await auth.setCustomUserClaims(user.uid, claims);
  console.log(`OK: admin=true set for ${user.uid} (${user.email || "no-email"})`);
  console.log("User must sign out and sign in again for the claim to refresh.");
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
