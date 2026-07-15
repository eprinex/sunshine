import { FieldValue } from "firebase-admin/firestore";
import { adminDb } from "@/lib/firebase-admin";
import { loadTokensForUids, sendToTokens } from "@/lib/fcm-send";

export type CampaignTarget = "user" | "users" | "team" | "all";

export async function createAndSendCampaign(params: {
  actorUid: string;
  actorEmail?: string | null;
  title: string;
  body: string;
  target: CampaignTarget;
  targetLabel?: string;
  uids: string[];
  /** FCM data `type` — default `admin_broadcast`. Use `commemorate` for anma ekranı. */
  type?: string;
  /** Optional network image for commemorate / announcement screens */
  imageUrl?: string;
}) {
  const db = adminDb();
  const campaignRef = db.collection("notification_campaigns").doc();
  const campaignId = campaignRef.id;
  const dataType = (params.type || "admin_broadcast").trim() || "admin_broadcast";
  const imageUrl = (params.imageUrl || "").trim();

  const userSnaps = await Promise.all(
    params.uids.map((uid) => db.collection("users").doc(uid).get()),
  );

  await campaignRef.set({
    title: params.title,
    body: params.body,
    target: params.target,
    targetLabel: params.targetLabel || params.target,
    type: dataType,
    imageUrl: imageUrl || null,
    actorUid: params.actorUid,
    actorEmail: params.actorEmail ?? null,
    createdAt: FieldValue.serverTimestamp(),
    stats: {
      requested: params.uids.length,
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
  let sentUsers = 0;

  for (let i = 0; i < params.uids.length; i++) {
    const uid = params.uids[i]!;
    const user = userSnaps[i]?.data() || {};
    const tokens = await loadTokensForUids([uid]);
    tokensTotal += tokens.length;

    const recipientRef = campaignRef.collection("recipients").doc(uid);
    const base = {
      uid,
      displayName: user.displayName || null,
      email: user.email || null,
      username: user.username || null,
      tokenCount: tokens.length,
    };
    const updatedAt = FieldValue.serverTimestamp();

    if (!tokens.length) {
      await recipientRef.set({
        ...base,
        status: "no_token",
        fcmSuccess: 0,
        fcmFailure: 0,
        sentAt: null,
        receivedAt: null,
        openedAt: null,
        updatedAt,
      });
      continue;
    }

    const payloadObj: Record<string, string> = {
      type: dataType,
      campaignId,
      title: params.title,
      body: params.body,
    };
    if (imageUrl) payloadObj.imageUrl = imageUrl;

    const result = await sendToTokens(tokens, {
      title: params.title,
      body: params.body,
      data: {
        type: dataType,
        campaignId,
        recipientUid: uid,
        ...(imageUrl ? { imageUrl } : {}),
        payload: JSON.stringify(payloadObj),
      },
    });

    fcmSuccess += result.successCount;
    fcmFailure += result.failureCount;
    const ok = result.successCount > 0;
    if (ok) sentUsers += 1;

    await recipientRef.set({
      ...base,
      status: ok ? "sent" : "failed",
      fcmSuccess: result.successCount,
      fcmFailure: result.failureCount,
      sentAt: ok ? FieldValue.serverTimestamp() : null,
      receivedAt: null,
      openedAt: null,
      updatedAt,
    });

    if (ok) {
      await db
        .collection("notification_user_stats")
        .doc(uid)
        .set(
          {
            uid,
            displayName: user.displayName || null,
            email: user.email || null,
            username: user.username || null,
            totalSent: FieldValue.increment(1),
            totalOpened: FieldValue.increment(0),
            lastCampaignId: campaignId,
            lastTitle: params.title,
            lastBody: params.body,
            lastSentAt: FieldValue.serverTimestamp(),
            lastStatus: "sent",
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true },
        );
    }
  }

  await campaignRef.update({
    "stats.tokens": tokensTotal,
    "stats.fcmSuccess": fcmSuccess,
    "stats.fcmFailure": fcmFailure,
    "stats.sentUsers": sentUsers,
  });

  return {
    campaignId,
    requestedUsers: params.uids.length,
    tokens: tokensTotal,
    successCount: fcmSuccess,
    failureCount: fcmFailure,
    sentUsers,
    type: dataType,
  };
}
