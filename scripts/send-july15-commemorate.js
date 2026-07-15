/**
 * Send 15 Temmuz commemorative FCM to all token holders.
 * Opens in-app `/commemorate` screen when tapped (type: commemorate).
 *
 * Usage (from repo root, with admin-panel/service-account.json present):
 *   node scripts/send-july15-commemorate.js
 *   node scripts/send-july15-commemorate.js --dry-run
 */
const fs = require("fs");
const path = require("path");
const { createRequire } = require("module");

const requireFromAdmin = createRequire(
  path.join(__dirname, "..", "admin-panel", "package.json"),
);
const { initializeApp, cert, getApps } = requireFromAdmin("firebase-admin/app");
const { getFirestore, FieldValue } = requireFromAdmin("firebase-admin/firestore");
const { getMessaging } = requireFromAdmin("firebase-admin/messaging");

const saPath = path.join(__dirname, "..", "admin-panel", "service-account.json");
const sa = JSON.parse(fs.readFileSync(saPath, "utf8"));

if (!getApps().length) {
  initializeApp({
    credential: cert(sa),
    projectId: "superapp-9d985",
  });
}

const db = getFirestore();
const messaging = getMessaging();

const PLATFORM_SUFFIX = /_(android|ios|web|windows|macos|linux)$/i;

const TITLE = "15 Temmuz Demokrasi ve Millî Birlik Günü";
const BODY =
  "Bugün, demokrasimiz için canlarını feda eden şehitlerimizi saygı ve rahmetle anıyoruz. Milletçe birliğimizi koruyor, demokrasi zaferimizi hatırlıyoruz.";

function resolveUid(docId, data) {
  const fromField = String(data?.uid || "").trim();
  if (fromField) return fromField;
  if (PLATFORM_SUFFIX.test(docId)) return docId.replace(PLATFORM_SUFFIX, "");
  return docId;
}

async function allTokenUids() {
  const snap = await db.collection("fcm_tokens").limit(500).get();
  return [
    ...new Set(
      snap.docs.map((d) => resolveUid(d.id, d.data())).filter(Boolean),
    ),
  ];
}

async function loadTokensForUid(uid) {
  const tokens = [];
  for (const id of [uid, `${uid}_android`, `${uid}_ios`, `${uid}_web`]) {
    const doc = await db.collection("fcm_tokens").doc(id).get();
    const t = doc.data()?.token;
    if (typeof t === "string" && t.trim()) tokens.push(t.trim());
  }
  return [...new Set(tokens)];
}

async function main() {
  const dryRun = process.argv.includes("--dry-run");
  const uids = await allTokenUids();
  console.log(`Recipients (uids with tokens): ${uids.length}`);
  if (dryRun) {
    console.log("[dry-run] Would send commemorate FCM. Exiting.");
    return;
  }

  const campaignRef = db.collection("notification_campaigns").doc();
  const campaignId = campaignRef.id;
  await campaignRef.set({
    title: TITLE,
    body: BODY,
    target: "all",
    targetLabel: "all",
    type: "commemorate",
    actorUid: "script",
    actorEmail: "send-july15-commemorate.js",
    createdAt: FieldValue.serverTimestamp(),
    stats: {
      requested: uids.length,
      tokens: 0,
      fcmSuccess: 0,
      fcmFailure: 0,
      received: 0,
      opened: 0,
    },
  });

  let tokensTotal = 0;
  let success = 0;
  let failure = 0;
  let sentUsers = 0;

  for (const uid of uids) {
    const tokens = await loadTokensForUid(uid);
    tokensTotal += tokens.length;
    if (!tokens.length) continue;

    const payloadObj = {
      type: "commemorate",
      campaignId,
      title: TITLE,
      body: BODY,
    };

    const result = await messaging.sendEachForMulticast({
      tokens,
      notification: { title: TITLE, body: BODY },
      data: {
        type: "commemorate",
        campaignId,
        recipientUid: uid,
        title: TITLE,
        body: BODY,
        payload: JSON.stringify(payloadObj),
      },
      android: {
        priority: "high",
        notification: {
          channelId: "sundraw_alerts_v1",
          sound: "notification_alert",
        },
      },
    });
    success += result.successCount;
    failure += result.failureCount;
    if (result.successCount > 0) sentUsers += 1;
  }

  await campaignRef.update({
    "stats.tokens": tokensTotal,
    "stats.fcmSuccess": success,
    "stats.fcmFailure": failure,
    "stats.sentUsers": sentUsers,
  });

  console.log(
    `Done. campaignId=${campaignId} tokens=${tokensTotal} ok=${success} fail=${failure} users=${sentUsers}`,
  );
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
