const { onDocumentCreated, onDocumentDeleted } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");
const { getStorage } = require("firebase-admin/storage");

initializeApp();

const db = getFirestore();
const messaging = getMessaging();
const storage = getStorage();

async function loadTokensForUids(uids) {
  const tokens = [];
  for (const uid of uids) {
    if (!uid) continue;
    const docs = await Promise.all([
      db.collection("fcm_tokens").doc(uid).get(),
      db.collection("fcm_tokens").doc(`${uid}_android`).get(),
    ]);
    for (const doc of docs) {
      const token = doc.data()?.token;
      if (token) tokens.push(token);
    }
  }
  return [...new Set(tokens)];
}

/**
 * Data-only FCM — Android sistem bildirimi göstermez.
 * Bildirimi yalnızca uygulama (local notification) gösterir → çift bildirim olmaz.
 * Version: data-only-v3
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

function resolveMentionUids(teamData, mentions, excludeUid) {
  const members = teamData?.members || {};
  const set = new Set();
  for (const m of mentions || []) {
    const type = m?.type;
    if (type === "everyone") {
      Object.keys(members).forEach((uid) => set.add(uid));
    } else if (type === "captains") {
      Object.entries(members).forEach(([uid, mem]) => {
        if (mem?.role === "captain") set.add(uid);
      });
    } else if (type === "seniors") {
      Object.entries(members).forEach(([uid, mem]) => {
        if (mem?.role === "senior") set.add(uid);
      });
    } else if (type === "user" && m.uid) {
      set.add(m.uid);
    }
  }
  set.delete(excludeUid);
  return [...set];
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
    const teamData = teamDoc.data();
    const mentions = Array.isArray(data.mentions) ? data.mentions : [];
    const mentionUids = resolveMentionUids(teamData, mentions, senderId);
    const allRecipients = teamMemberUids(teamData, senderId);
    const mentionSet = new Set(mentionUids);
    const broadcastRecipients = allRecipients.filter((uid) => !mentionSet.has(uid));

    const sender = data.senderName || "Takım";
    const text = data.text || "Yeni mesaj";

    // Etiketlenenlere özel mention bildirimi
    if (mentionUids.length) {
      const mentionTokens = await loadTokensForUids(mentionUids);
      await sendToTokens(mentionTokens, {
        title: `${sender} sizi etiketledi`,
        body: text,
        data: {
          type: "team_chat_mention",
          teamId,
          messageId,
          payload: JSON.stringify({ type: "team_chat_mention", teamId }),
        },
      });
    }

    // Diğer üyelere (ve etiket yoksa herkese) normal sohbet bildirimi
    const broadcastUids = mentionUids.length ? broadcastRecipients : allRecipients;
    if (broadcastUids.length) {
      const tokens = await loadTokensForUids(broadcastUids);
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
    }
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
    const project =
      (data.project && data.project.name) ||
      data.projectName ||
      "Proje";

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

/** Doc silindikten sonra Storage kopyasını temizle (client purge kaçırırsa). */
exports.onSharedProjectDeleted = onDocumentDeleted(
  "shared_projects/{shareId}",
  async (event) => {
    const shareId = event.params.shareId;
    try {
      const bucket = storage.bucket();
      await bucket.deleteFiles({ prefix: `shared_projects/${shareId}/` });
    } catch (e) {
      console.warn("onSharedProjectDeleted storage purge failed", shareId, e);
    }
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

/** Global arkadaşlık isteği. */
exports.onFriendRequest = onDocumentCreated(
  "friend_requests/{requestId}",
  async (event) => {
    const requestId = event.params.requestId;
    const data = event.data?.data();
    if (!data || data.status !== "pending") return;

    const toUserId = data.toUid;
    const tokens = await loadTokensForUids([toUserId]);
    const from = data.fromDisplayName || data.fromUsername || "Birisi";

    await sendToTokens(tokens, {
      title: "Arkadaşlık isteği",
      body: `${from} sizi arkadaş olarak eklemek istiyor`,
      data: {
        type: "friend_request",
        requestId,
        payload: JSON.stringify({ type: "friend_request", requestId }),
      },
    });
  },
);

/** Çiz & Tahmin oda daveti. */
exports.onGameInvite = onDocumentCreated(
  "game_invites/{inviteId}",
  async (event) => {
    const inviteId = event.params.inviteId;
    const data = event.data?.data();
    if (!data || data.status !== "pending") return;

    const toUserId = data.toUid;
    const roomId = data.roomId;
    if (!toUserId || !roomId) return;

    const tokens = await loadTokensForUids([toUserId]);
    const from = data.fromDisplayName || "Birisi";

    await sendToTokens(tokens, {
      title: "Oyun daveti",
      body: `${from} sizi Çiz & Tahmin odasına davet etti (${roomId})`,
      data: {
        type: "draw_guess_invite",
        roomId,
        inviteId,
        payload: JSON.stringify({
          type: "draw_guess_invite",
          roomId,
          inviteId,
        }),
      },
    });
  },
);

/** Takım klasörüne yeni dosya / proje eklendiğinde üyeleri bilgilendir. */
exports.onTeamFolderItemCreated = onDocumentCreated(
  "teams/{teamId}/folders/{itemId}",
  async (event) => {
    const teamId = event.params.teamId;
    const itemId = event.params.itemId;
    const data = event.data?.data();
    if (!data) return;

    // Yalnızca proje öğeleri (klasör oluşturma spam olmasın)
    const type = data.type;
    if (!type || type === "folder") return;

    const createdBy = data.createdBy;
    const teamDoc = await db.collection("teams").doc(teamId).get();
    const recipients = teamMemberUids(teamDoc.data(), createdBy);
    if (!recipients.length) return;

    const tokens = await loadTokensForUids(recipients);
    const name = data.name || "Dosya";
    const typeLabel =
      type === "pdf"
        ? "PDF"
        : type === "canvas"
          ? "Kanvas"
          : type === "canvas3d"
            ? "3D kanvas"
            : "Dosya";

    await sendToTokens(tokens, {
      title: "Takıma dosya eklendi",
      body: `"${name}" (${typeLabel}) eklendi`,
      data: {
        type: "team_file",
        teamId,
        itemId,
        payload: JSON.stringify({ type: "team_file", teamId }),
      },
    });
  },
);
