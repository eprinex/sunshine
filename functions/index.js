const { onDocumentCreated, onDocumentDeleted, onDocumentUpdated, onDocumentWritten } = require("firebase-functions/v2/firestore");
const { getAuth } = require("firebase-admin/auth");
const { onSchedule } = require("firebase-functions/v2/scheduler");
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

function istanbulParts(date = new Date()) {
  const fmt = new Intl.DateTimeFormat("en-CA", {
    timeZone: "Europe/Istanbul",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
    weekday: "short",
  });
  const parts = Object.fromEntries(
    fmt.formatToParts(date).filter((p) => p.type !== "literal").map((p) => [p.type, p.value]),
  );
  return {
    dateKey: `${parts.year}-${parts.month}-${parts.day}`,
    weekday: parts.weekday,
  };
}

function addDaysToDateKey(dateKey, days) {
  const [y, m, d] = dateKey.split("-").map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d));
  dt.setUTCDate(dt.getUTCDate() + days);
  const yy = dt.getUTCFullYear();
  const mm = String(dt.getUTCMonth() + 1).padStart(2, "0");
  const dd = String(dt.getUTCDate()).padStart(2, "0");
  return `${yy}-${mm}-${dd}`;
}

function foodItemsSummary(day) {
  const items = Array.isArray(day?.items) ? day.items : [];
  const names = items
    .map((i) => (i?.name || "").trim())
    .filter(Boolean)
    .filter((n) => {
      const u = n.toUpperCase();
      return !(
        u.includes("HEPSİNDEN") ||
        u.includes("HEPSINDEN") ||
        u.includes("KATILIM")
      );
    });
  return names.join(" · ");
}

function findDay(menu, dateKey) {
  const days = Array.isArray(menu?.days) ? menu.days : [];
  return days.find((d) => d?.dateKey === dateKey) || null;
}

async function loadPublishedMealMenus() {
  const snap = await db
    .collectionGroup("meal_menu")
    .where("published", "==", true)
    .get();
  return snap.docs.filter((d) => d.id === "current");
}

async function notifyTeamMeal({ teamId, title, body, mode, dateKey }) {
  const teamDoc = await db.collection("teams").doc(teamId).get();
  const uids = teamMemberUids(teamDoc.data(), null);
  if (!uids.length) return;
  const tokens = await loadTokensForUids(uids);
  await sendToTokens(tokens, {
    title,
    body,
    data: {
      type: "meal_menu",
      teamId,
      mode,
      dateKey,
      payload: JSON.stringify({ type: "meal_menu", teamId, mode, dateKey }),
    },
  });
}

/** Akşam 17:56 (İstanbul) — yarının menüsü (evden getirme hatırlatması). */
exports.mealEveningReminder = onSchedule(
  {
    schedule: "56 17 * * *",
    timeZone: "Europe/Istanbul",
    region: "europe-west1",
  },
  async () => {
    const { dateKey: todayKey } = istanbulParts();
    const tomorrowKey = addDaysToDateKey(todayKey, 1);
    const docs = await loadPublishedMealMenus();

    for (const doc of docs) {
      const teamId = doc.ref.parent.parent?.id;
      if (!teamId) continue;
      const menu = doc.data() || {};
      if (menu.lastEveningSentKey === tomorrowKey) continue;

      const day = findDay(menu, tomorrowKey);
      if (!day) continue;
      const food = foodItemsSummary(day);
      if (!food) continue;

      await notifyTeamMeal({
        teamId,
        title: "Yarınki yemek menüsü",
        body: `${day.label || tomorrowKey}: ${food} — istemezseniz evden getirmeyi unutmayın.`,
        mode: "evening",
        dateKey: tomorrowKey,
      });
      await doc.ref.set({ lastEveningSentKey: tomorrowKey }, { merge: true });
    }
  },
);

/** Sabah 10:00 (İstanbul) — bugünün menüsü. */
exports.mealMorningReminder = onSchedule(
  {
    schedule: "0 10 * * *",
    timeZone: "Europe/Istanbul",
    region: "europe-west1",
  },
  async () => {
    const { dateKey: todayKey } = istanbulParts();
    const docs = await loadPublishedMealMenus();

    for (const doc of docs) {
      const teamId = doc.ref.parent.parent?.id;
      if (!teamId) continue;
      const menu = doc.data() || {};
      if (menu.lastMorningSentKey === todayKey) continue;

      const day = findDay(menu, todayKey);
      if (!day) continue;
      const food = foodItemsSummary(day);
      if (!food) continue;

      await notifyTeamMeal({
        teamId,
        title: "Öğlen yemek menüsü",
        body: `${day.label || todayKey}: ${food}`,
        mode: "morning",
        dateKey: todayKey,
      });
      await doc.ref.set({ lastMorningSentKey: todayKey }, { merge: true });
    }
  },
);

/** Dışarı yemek talebi — açılınca / sipariş verildiğinde bildirim. */
exports.onExternalFoodOrderUpdated = onDocumentUpdated(
  "teams/{teamId}/external_food_orders/{dateKey}",
  async (event) => {
    const before = event.data?.before?.data() || {};
    const after = event.data?.after?.data() || {};
    const teamId = event.params.teamId;
    const dateKey = event.params.dateKey;
    const organizerUid = after.organizerUid || null;
    const organizerName = after.organizerName || "Organizatör";

    const openedNow =
      before.status !== "open" && after.status === "open";
    const firmOrderedNow =
      before.firmOrdered !== true && after.firmOrdered === true;

    if (openedNow) {
      const teamDoc = await db.collection("teams").doc(teamId).get();
      const uids = teamMemberUids(teamDoc.data(), organizerUid);
      const tokens = await loadTokensForUids(uids);
      await sendToTokens(tokens, {
        title: "Dışarı yemek talebi açıldı",
        body: `${organizerName} ${dateKey} için yemek talebi açtı — siparişini seç.`,
        data: {
          type: "external_food_order",
          teamId,
          dateKey,
          mode: "opened",
          payload: JSON.stringify({
            type: "external_food_order",
            teamId,
            dateKey,
            mode: "opened",
          }),
        },
      });
    }

    if (firmOrderedNow) {
      const iban = (after.iban || "").trim();
      const holder = (after.ibanHolderName || "").trim();
      const teamDoc = await db.collection("teams").doc(teamId).get();
      // Tüm takım üyelerine bildir (organizatör hariç).
      const uids = teamMemberUids(teamDoc.data(), organizerUid);
      const tokens = await loadTokensForUids(uids);
      let body = "Firma siparişi verildi — ödemeni tamamla.";
      if (iban) {
        body = holder
          ? `Sipariş kilitlendi. ${holder} — IBAN: ${iban}`
          : `Sipariş kilitlendi. IBAN: ${iban}`;
      }
      await sendToTokens(tokens, {
        title: "Yemek siparişi kilitlendi",
        body,
        data: {
          type: "external_food_order",
          teamId,
          dateKey,
          mode: "firm_ordered",
          iban,
          ibanHolderName: holder,
          payload: JSON.stringify({
            type: "external_food_order",
            teamId,
            dateKey,
            mode: "firm_ordered",
          }),
        },
      });
    }
  },
);

// ─── TEAM CLAIMS (Storage/RTDB üyelik kanıtı) ────────────────────────────────
// teams/{teamId}.members değişince Auth custom claim `teamIds` güncellenir.
// Storage ve RTDB kuralları bu claim'e bakar; claim token yenilenince geçerli.

async function rebuildUserTeamClaims(uid) {
  const auth = getAuth();
  const snap = await db.collection("teams").get();
  const teamIds = {};
  snap.forEach((doc) => {
    const members = doc.data()?.members || {};
    if (members[uid]) teamIds[doc.id] = true;
  });
  const user = await auth.getUser(uid).catch(() => null);
  if (!user) return;
  const claims = { ...(user.customClaims || {}) };
  if (Object.keys(teamIds).length) {
    claims.teamIds = teamIds;
  } else {
    delete claims.teamIds;
  }
  await auth.setCustomUserClaims(uid, claims);
}

exports.syncTeamClaims = onDocumentWritten("teams/{teamId}", async (event) => {
  const before = event.data?.before?.data() || {};
  const after = event.data?.after?.data() || {};
  const beforeMembers = Object.keys(before.members || {});
  const afterMembers = Object.keys(after.members || {});

  const toRefresh = new Set([...beforeMembers, ...afterMembers]);
  for (const uid of toRefresh) {
    await rebuildUserTeamClaims(uid);
  }
});
