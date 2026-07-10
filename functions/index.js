const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

const db = getFirestore();
const messaging = getMessaging();

async function loadTokensForUids(uids) {
  const tokens = [];
  for (const uid of uids) {
    if (!uid) continue;
    const doc = await db.collection("fcm_tokens").doc(uid).get();
    const token = doc.data()?.token;
    if (token) tokens.push(token);
  }
  return [...new Set(tokens)];
}

/**
 * Data-only FCM — Android sistem bildirimi göstermez.
 * Bildirimi yalnızca uygulama (local notification) gösterir → çift bildirim olmaz.
 * Version: data-only-v2
 */
async function sendToTokens(tokens, { title, body, data }) {
  if (!tokens.length) return;

  const stringData = {};
  for (const [key, value] of Object.entries(data || {})) {
    if (value == null) continue;
    stringData[key] = String(value);
  }
  stringData.title = title;
  stringData.body = body;

  await messaging.sendEachForMulticast({
    tokens,
    data: stringData,
    android: {
      priority: "high",
    },
  });
}

function teamMemberUids(teamData, excludeUid) {
  const members = teamData?.members || {};
  return Object.keys(members).filter((uid) => uid !== excludeUid);
}

exports.onTeamChatMessage = onDocumentCreated(
  "teams/{teamId}/chat/{messageId}",
  async (event) => {
    const teamId = event.params.teamId;
    const messageId = event.params.messageId;
    const data = event.data?.data();
    if (!data) return;

    const senderId = data.senderId;
    const teamDoc = await db.collection("teams").doc(teamId).get();
    const recipients = teamMemberUids(teamDoc.data(), senderId);
    const tokens = await loadTokensForUids(recipients);
    const sender = data.senderName || "Takım";
    const text = data.text || "Yeni mesaj";

    await sendToTokens(tokens, {
      title: `${sender} — Takım Sohbeti`,
      body: text,
      data: {
        type: "team_chat",
        teamId,
        messageId,
        payload: JSON.stringify({ type: "team_chat", teamId }),
      },
    });
  },
);

exports.onDmMessage = onDocumentCreated(
  "teams/{teamId}/dm_conversations/{conversationId}/messages/{messageId}",
  async (event) => {
    const { teamId, conversationId, messageId } = event.params;
    const data = event.data?.data();
    if (!data) return;

    const senderId = data.senderId;
    const convDoc = await db
      .collection("teams")
      .doc(teamId)
      .collection("dm_conversations")
      .doc(conversationId)
      .get();
    const participantIds = convDoc.data()?.participantIds || [];
    const recipients = participantIds.filter((uid) => uid !== senderId);
    const tokens = await loadTokensForUids(recipients);
    const sender = data.senderName || "Kişisel";
    const text = data.text || "Yeni mesaj";

    await sendToTokens(tokens, {
      title: `${sender} — Kişisel`,
      body: text,
      data: {
        type: "dm",
        teamId,
        conversationId,
        messageId,
        payload: JSON.stringify({
          type: "dm",
          teamId,
          conversationId,
        }),
      },
    });
  },
);

exports.onProjectShare = onDocumentCreated(
  "shared_projects/{shareId}",
  async (event) => {
    const shareId = event.params.shareId;
    const data = event.data?.data();
    if (!data || data.status !== "pending") return;

    const toUserId = data.toUserId;
    const tokens = await loadTokensForUids([toUserId]);
    const from = data.fromUserName || "Bir kullanıcı";
    const project = data.projectName || "Proje";

    await sendToTokens(tokens, {
      title: "Proje paylaşımı",
      body: `${from} size "${project}" projesini paylaştı`,
      data: {
        type: "share",
        shareId,
        payload: JSON.stringify({ type: "share" }),
      },
    });
  },
);

exports.onDmRequest = onDocumentCreated(
  "teams/{teamId}/dm_requests/{requestId}",
  async (event) => {
    const { teamId, requestId } = event.params;
    const data = event.data?.data();
    if (!data || data.status !== "pending") return;

    const toUserId = data.toUserId;
    const tokens = await loadTokensForUids([toUserId]);
    const from = data.fromDisplayName || "Bir üye";

    await sendToTokens(tokens, {
      title: "Sohbet isteği",
      body: `${from} size mesaj isteği gönderdi`,
      data: {
        type: "dm_request",
        teamId,
        requestId,
        payload: JSON.stringify({ type: "dm_request", teamId }),
      },
    });
  },
);
