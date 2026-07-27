/**
 * Upload release APK + update Remote Config + FCM broadcast.
 * Usage (from admin-panel):
 *   node ../scripts/publish-update-notify.js <apkPath>
 *
 * Optional env:
 *   UPDATE_TITLE=USTAMMMMM
 *   UPDATE_BODY=
 */
const fs = require("fs");
const path = require("path");
const { randomUUID } = require("crypto");
const { createRequire } = require("module");

// Resolve firebase-admin from admin-panel/node_modules
const requireFromAdmin = createRequire(
  path.join(__dirname, "..", "admin-panel", "package.json"),
);
const { initializeApp, cert, getApps } = requireFromAdmin("firebase-admin/app");
const { getFirestore, FieldValue } = requireFromAdmin("firebase-admin/firestore");
const { getMessaging } = requireFromAdmin("firebase-admin/messaging");
const { getRemoteConfig } = requireFromAdmin("firebase-admin/remote-config");
const { getStorage } = requireFromAdmin("firebase-admin/storage");

const saPath = path.join(__dirname, "..", "admin-panel", "service-account.json");
const sa = JSON.parse(fs.readFileSync(saPath, "utf8"));

if (!getApps().length) {
  initializeApp({
    credential: cert(sa),
    storageBucket: "superapp-9d985.firebasestorage.app",
    projectId: "superapp-9d985",
  });
}

const db = getFirestore();
const messaging = getMessaging();
const remoteConfig = getRemoteConfig();
const bucket = getStorage().bucket();

const PLATFORM_SUFFIX = /_(android|ios|web|windows|macos|linux)$/i;

function resolveUid(docId, data) {
  const fromField = String(data?.uid || "").trim();
  if (fromField) return fromField;
  if (PLATFORM_SUFFIX.test(docId)) return docId.replace(PLATFORM_SUFFIX, "");
  return docId;
}

function appVersion() {
  const pubspecPath = path.join(__dirname, "..", "pubspec.yaml");
  const pubspec = fs.readFileSync(pubspecPath, "utf8");
  const match = pubspec.match(/^version:\s*([^\s+]+)\+(\d+)\s*$/m);
  if (!match) return { versionName: "1.0.4", buildNumber: "7" };
  return { versionName: match[1], buildNumber: match[2] };
}

function setParam(template, name, value, description) {
  const current = template.parameters[name] || {};
  template.parameters[name] = {
    ...current,
    defaultValue: { value: String(value) },
    description: current.description || description,
  };
}

async function uploadApk(apkPath) {
  const { versionName, buildNumber } = appVersion();
  const dest = "app-release.apk";
  const file = bucket.file(dest);

  // Önce mevcut download token'ı koru — her yüklemede yenilenirse RC linkleri 403 verir
  let token;
  try {
    const [existingMeta] = await file.getMetadata();
    token = existingMeta.metadata?.firebaseStorageDownloadTokens;
  } catch (_) {}
  if (!token) token = randomUUID();

  await bucket.upload(apkPath, {
    destination: dest,
    metadata: {
      contentType: "application/vnd.android.package-archive",
      cacheControl: "public,max-age=60",
      metadata: {
        firebaseStorageDownloadTokens: token,
        build: buildNumber,
        version: versionName,
        uploadedAt: new Date().toISOString(),
      },
    },
  });

  // Token'ın metadata'da kaldığından emin ol
  await file.setMetadata({
    metadata: {
      firebaseStorageDownloadTokens: token,
      build: buildNumber,
      version: versionName,
      uploadedAt: new Date().toISOString(),
    },
  });

  const encoded = encodeURIComponent(dest);
  return `https://firebasestorage.googleapis.com/v0/b/${bucket.name}/o/${encoded}?alt=media&token=${token}`;
}

async function publishRemoteConfig({ apkUrl, title, body, forceUpdate }) {
  const { buildNumber } = appVersion();
  const template = await remoteConfig.getTemplate();

  setParam(
    template,
    "android_update_enabled",
    "true",
    "Android uygulama içi güncelleme açık/kapalı",
  );
  setParam(
    template,
    "android_latest_build",
    buildNumber,
    "En son APK build numarası (pubspec.yaml +N kısmı)",
  );
  // Zorunlu güncelleme: mevcut build < minBuild ise kapatılamaz diyalog.
  setParam(
    template,
    "android_min_build",
    forceUpdate ? buildNumber : "1",
    "Zorunlu güncelleme eşiği (forceUpdate)",
  );
  setParam(
    template,
    "android_apk_url",
    apkUrl,
    "Firebase Storage APK indirme linki",
  );
  setParam(template, "update_title", title, "Güncelleme diyalog başlığı");
  setParam(template, "update_message", body, "Güncelleme diyalog mesajı");

  await remoteConfig.publishTemplate(template);
  return { latestBuild: buildNumber, minBuild: forceUpdate ? buildNumber : "1", forceUpdate: !!forceUpdate };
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

async function sendBroadcast({ title, body }) {
  const uids = await allTokenUids();
  const campaignRef = db.collection("notification_campaigns").doc();
  const campaignId = campaignRef.id;

  await campaignRef.set({
    title,
    body,
    target: "all",
    targetLabel: "all",
    actorUid: "script",
    actorEmail: "publish-update-notify.js",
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
  let fcmSuccess = 0;
  let fcmFailure = 0;

  for (const uid of uids) {
    const tokens = await loadTokensForUid(uid);
    tokensTotal += tokens.length;
    if (!tokens.length) {
      await campaignRef.collection("recipients").doc(uid).set({
        uid,
        status: "no_token",
        tokenCount: 0,
        updatedAt: FieldValue.serverTimestamp(),
      });
      continue;
    }

    const notification = body ? { title, body } : { title };
    const result = await messaging.sendEachForMulticast({
      tokens,
      notification,
      data: {
        type: "app_update",
        campaignId,
        recipientUid: uid,
        title,
        body: body || "",
        payload: JSON.stringify({ type: "app_update", campaignId }),
      },
      android: {
        priority: "high",
        notification: {
          channelId: "sundraw_alerts_v1",
          sound: "notification_alert",
        },
      },
    });

    fcmSuccess += result.successCount;
    fcmFailure += result.failureCount;
    await campaignRef.collection("recipients").doc(uid).set({
      uid,
      status: result.successCount > 0 ? "sent" : "failed",
      tokenCount: tokens.length,
      fcmSuccess: result.successCount,
      fcmFailure: result.failureCount,
      sentAt: result.successCount > 0 ? FieldValue.serverTimestamp() : null,
      updatedAt: FieldValue.serverTimestamp(),
    });
  }

  await campaignRef.update({
    "stats.tokens": tokensTotal,
    "stats.fcmSuccess": fcmSuccess,
    "stats.fcmFailure": fcmFailure,
  });

  return { campaignId, uids: uids.length, tokensTotal, fcmSuccess, fcmFailure };
}

async function main() {
  const apkPath = process.argv[2];
  if (!apkPath || !fs.existsSync(apkPath)) {
    console.error("Usage: node ../scripts/publish-update-notify.js <apkPath>");
    process.exit(1);
  }

  const { versionName, buildNumber } = appVersion();
  console.log(`Publishing ${versionName}+${buildNumber}`);
  console.log("Uploading APK...", apkPath);
  const url = await uploadApk(apkPath);
  console.log("APK_URL=" + url);

  const title = process.env.UPDATE_TITLE || "Güncelleme hazır — önce yedek alın";
  const body =
    process.env.UPDATE_BODY ??
    "SunDraw 1.0.4 yayında (PDF düzeltmesi, destek sohbeti, takım paylaşımı). Daha önce hiç yedek almadıysanız önce Ayarlar → Yedek’ten yedek alın, sonra güncelleyin.";
  const forceUpdate =
    process.env.FORCE_UPDATE === "1" ||
    process.env.FORCE_UPDATE === "true";

  console.log("Updating Remote Config...");
  const rc = await publishRemoteConfig({
    apkUrl: url,
    title,
    body,
    forceUpdate,
  });
  console.log("REMOTE_CONFIG=" + JSON.stringify(rc));

  console.log("Sending FCM to all...");
  const result = await sendBroadcast({ title, body });
  console.log(JSON.stringify({ apkUrl: url, ...rc, ...result }, null, 2));
  process.exit(0);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
