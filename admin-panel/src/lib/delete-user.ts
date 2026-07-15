import {
  FieldValue,
  type DocumentReference,
  type Firestore,
  type QueryDocumentSnapshot,
} from "firebase-admin/firestore";
import type { Auth } from "firebase-admin/auth";
import type { Storage } from "firebase-admin/storage";
import type { Database } from "firebase-admin/database";

export type DeleteUserSummary = {
  uid: string;
  email: string | null;
  username: string | null;
  authDeleted: boolean;
  deleted: Record<string, number | boolean | string[]>;
  notes: string[];
  errors: string[];
};

async function deleteQueryInBatches(
  db: Firestore,
  refs: DocumentReference[],
): Promise<number> {
  let deleted = 0;
  for (let i = 0; i < refs.length; i += 400) {
    const chunk = refs.slice(i, i + 400);
    const batch = db.batch();
    chunk.forEach((ref) => batch.delete(ref));
    await batch.commit();
    deleted += chunk.length;
  }
  return deleted;
}

/** Best-effort recursive delete of a document and known shallow subcollections. */
async function deleteDocTree(
  docRef: DocumentReference,
  subcollections: string[],
  nested?: Record<string, string[]>,
): Promise<number> {
  let count = 0;
  for (const sub of subcollections) {
    let page = await docRef.collection(sub).limit(400).get();
    while (!page.empty) {
      for (const d of page.docs) {
        const nestedSubs = nested?.[sub];
        if (nestedSubs?.length) {
          count += await deleteDocTree(d.ref, nestedSubs);
        } else {
          await d.ref.delete();
          count += 1;
        }
      }
      if (page.size < 400) break;
      const last = page.docs[page.docs.length - 1];
      page = await docRef.collection(sub).startAfter(last).limit(400).get();
    }
  }
  const exists = (await docRef.get()).exists;
  if (exists) {
    await docRef.delete();
    count += 1;
  }
  return count;
}

async function deleteStoragePrefix(
  storage: Storage,
  bucketName: string,
  prefix: string,
): Promise<number> {
  try {
    const bucket = storage.bucket(bucketName);
    const [files] = await bucket.getFiles({ prefix });
    if (!files.length) return 0;
    await Promise.all(files.map((f) => f.delete().catch(() => undefined)));
    return files.length;
  } catch {
    return 0;
  }
}

async function deleteTeamContents(
  db: Firestore,
  storage: Storage,
  bucketName: string,
  teamId: string,
): Promise<number> {
  const teamRef = db.collection("teams").doc(teamId);
  let count = 0;

  // DM conversations have messages subcollection
  const dmSnap = await teamRef.collection("dm_conversations").limit(500).get();
  for (const dm of dmSnap.docs) {
    count += await deleteDocTree(dm.ref, ["messages"]);
  }

  for (const sub of ["folders", "projects", "chat", "dm_requests"]) {
    const snap = await teamRef.collection(sub).limit(500).get();
    count += await deleteQueryInBatches(
      db,
      snap.docs.map((d) => d.ref),
    );
  }

  await teamRef.delete();
  count += 1;
  count += await deleteStoragePrefix(storage, bucketName, `teams/${teamId}/`);
  return count;
}

/**
 * Cascade-delete a user across Auth, Firestore, Storage, and RTDB
 * for collections this app actually uses.
 */
export async function cascadeDeleteUser(params: {
  uid: string;
  db: Firestore;
  auth: Auth;
  storage: Storage;
  rtdb: Database;
  bucketName: string;
}): Promise<DeleteUserSummary> {
  const { uid, db, auth, storage, rtdb, bucketName } = params;
  const notes: string[] = [];
  const errors: string[] = [];
  const deleted: Record<string, number | boolean | string[]> = {};

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();
  const userData = userSnap.exists ? userSnap.data() || {} : {};
  const email =
    (typeof userData.email === "string" && userData.email) ||
    null;
  const emailLower = email?.trim().toLowerCase() || null;
  const usernameLower =
    (typeof userData.usernameLower === "string" && userData.usernameLower) ||
    (typeof userData.username === "string" &&
      userData.username.toLowerCase()) ||
    null;

  // ── teams: remove membership / sole-owner cleanup / DM cleanup ──
  const teamsSnap = await db.collection("teams").limit(500).get();
  const teamsRemovedFrom: string[] = [];
  const teamsDeleted: string[] = [];
  const teamsCaptainTransferred: string[] = [];
  let dmDocsDeleted = 0;
  let dmRequestsDeleted = 0;

  for (const teamDoc of teamsSnap.docs) {
    const data = teamDoc.data();
    const members = (data.members || {}) as Record<
      string,
      { role?: string; displayName?: string }
    >;
    if (!members[uid]) continue;

    const teamId = teamDoc.id;
    const otherUids = Object.keys(members).filter((id) => id !== uid);
    const role = members[uid]?.role || "member";
    const captains = Object.entries(members).filter(
      ([, m]) => m?.role === "captain",
    );

    try {
      // Clean DMs / requests involving this user (whether or not team is deleted)
      const [dmSnap, reqFrom, reqTo] = await Promise.all([
        teamDoc.ref.collection("dm_conversations").limit(200).get(),
        teamDoc.ref
          .collection("dm_requests")
          .where("fromUserId", "==", uid)
          .limit(100)
          .get()
          .catch(() => null),
        teamDoc.ref
          .collection("dm_requests")
          .where("toUserId", "==", uid)
          .limit(100)
          .get()
          .catch(() => null),
      ]);

      for (const dm of dmSnap.docs) {
        const dmData = dm.data();
        const participants = (dmData.participantIds || []) as string[];
        const involves =
          participants.includes(uid) ||
          dm.id.includes(uid) ||
          dmData.userA === uid ||
          dmData.userB === uid;
        if (!involves) continue;
        dmDocsDeleted += await deleteDocTree(dm.ref, ["messages"]);
      }

      const reqRefs = [
        ...(reqFrom?.docs || []),
        ...(reqTo?.docs || []),
      ].map((d) => d.ref);
      // Deduplicate
      const seen = new Set<string>();
      const uniqueReq = reqRefs.filter((r) => {
        if (seen.has(r.path)) return false;
        seen.add(r.path);
        return true;
      });
      dmRequestsDeleted += await deleteQueryInBatches(db, uniqueReq);

      if (otherUids.length === 0) {
        // Sole member → delete whole team (incl. storage under teams/{id}/)
        await deleteTeamContents(db, storage, bucketName, teamId);
        teamsDeleted.push(teamId);
        notes.push(
          `Takım ${teamId} tek üye olduğu için silindi (klasör/sohbet/depolama dahil).`,
        );
        continue;
      }

      // Transfer captaincy if this user is the only captain
      if (
        role === "captain" &&
        captains.length === 1 &&
        captains[0]?.[0] === uid
      ) {
        const nextCaptain = otherUids[0]!;
        await teamDoc.ref.update({
          [`members.${nextCaptain}.role`]: "captain",
          [`members.${uid}`]: FieldValue.delete(),
        });
        teamsCaptainTransferred.push(`${teamId}→${nextCaptain}`);
        notes.push(
          `Takım ${teamId}: kaptanlık ${nextCaptain} kullanıcısına aktarıldı, üyelik kaldırıldı.`,
        );
      } else {
        await teamDoc.ref.update({
          [`members.${uid}`]: FieldValue.delete(),
        });
      }
      teamsRemovedFrom.push(teamId);
    } catch (e) {
      errors.push(
        `team ${teamId}: ${e instanceof Error ? e.message : String(e)}`,
      );
    }
  }

  deleted.teamsRemovedFrom = teamsRemovedFrom;
  deleted.teamsDeleted = teamsDeleted;
  deleted.teamsCaptainTransferred = teamsCaptainTransferred;
  deleted.dmConversations = dmDocsDeleted;
  deleted.dmRequests = dmRequestsDeleted;

  // ── shared_projects (copy model: delete docs + Storage under shareId) ──
  let sharesDeleted = 0;
  let shareStorageFiles = 0;
  try {
    const [fromSnap, toSnap] = await Promise.all([
      db
        .collection("shared_projects")
        .where("fromUserId", "==", uid)
        .limit(200)
        .get(),
      db
        .collection("shared_projects")
        .where("toUserId", "==", uid)
        .limit(200)
        .get(),
    ]);
    const shareDocs = new Map<string, QueryDocumentSnapshot>();
    for (const d of [...fromSnap.docs, ...toSnap.docs]) {
      shareDocs.set(d.id, d);
    }
    for (const d of shareDocs.values()) {
      shareStorageFiles += await deleteStoragePrefix(
        storage,
        bucketName,
        `shared_projects/${d.id}/`,
      );
      await d.ref.delete();
      sharesDeleted += 1;
    }
    notes.push(
      "Paylaşımlar kopya modelidir: shared_projects dokümanı + Storage kopyası silindi. Alıcının yerel kopyası / takım dosyaları etkilenmez.",
    );
  } catch (e) {
    errors.push(`shares: ${e instanceof Error ? e.message : String(e)}`);
  }
  deleted.sharedProjects = sharesDeleted;
  deleted.shareStorageFiles = shareStorageFiles;

  // ── support tickets ──
  let ticketsDeleted = 0;
  try {
    const ticketsSnap = await db
      .collection("support_tickets")
      .where("uid", "==", uid)
      .limit(100)
      .get();
    for (const t of ticketsSnap.docs) {
      ticketsDeleted += await deleteDocTree(t.ref, ["messages"]);
    }
  } catch (e) {
    errors.push(`support: ${e instanceof Error ? e.message : String(e)}`);
  }
  deleted.supportTickets = ticketsDeleted;

  // ── user_backups (+ nested annotations) ──
  let backupsDeleted = 0;
  try {
    const backupRef = db.collection("user_backups").doc(uid);
    if ((await backupRef.get()).exists) {
      backupsDeleted = await deleteDocTree(
        backupRef,
        ["projects", "tasks", "preferences"],
        { projects: ["annotations"] },
      );
    }
  } catch (e) {
    errors.push(`user_backups: ${e instanceof Error ? e.message : String(e)}`);
  }
  deleted.userBackups = backupsDeleted;

  // ── Storage: users/{uid}/… (owner blobs only) ──
  let userStorageFiles = 0;
  try {
    userStorageFiles = await deleteStoragePrefix(
      storage,
      bucketName,
      `users/${uid}/`,
    );
  } catch (e) {
    errors.push(`storage: ${e instanceof Error ? e.message : String(e)}`);
  }
  deleted.userStorageFiles = userStorageFiles;

  // ── FCM tokens ──
  let fcmDeleted = 0;
  for (const tokenId of [uid, `${uid}_android`, `${uid}_ios`]) {
    try {
      const ref = db.collection("fcm_tokens").doc(tokenId);
      if ((await ref.get()).exists) {
        await ref.delete();
        fcmDeleted += 1;
      }
    } catch {
      /* ignore */
    }
  }
  deleted.fcmTokens = fcmDeleted;

  // ── usernames ──
  let usernameDeleted = false;
  if (usernameLower) {
    try {
      const unameRef = db.collection("usernames").doc(usernameLower);
      const unameSnap = await unameRef.get();
      if (unameSnap.exists && unameSnap.data()?.uid === uid) {
        await unameRef.delete();
        usernameDeleted = true;
      }
    } catch (e) {
      errors.push(`usernames: ${e instanceof Error ? e.message : String(e)}`);
    }
  }
  deleted.username = usernameDeleted;

  // ── locked_accounts ──
  let lockedDeleted = false;
  if (emailLower) {
    try {
      const lockedRef = db.collection("locked_accounts").doc(emailLower);
      if ((await lockedRef.get()).exists) {
        await lockedRef.delete();
        lockedDeleted = true;
      }
    } catch (e) {
      errors.push(
        `locked_accounts: ${e instanceof Error ? e.message : String(e)}`,
      );
    }
  }
  deleted.lockedAccount = lockedDeleted;

  // ── notification_user_stats ──
  let notifStatsDeleted = false;
  try {
    const statsRef = db.collection("notification_user_stats").doc(uid);
    if ((await statsRef.get()).exists) {
      await statsRef.delete();
      notifStatsDeleted = true;
    }
  } catch {
    /* ignore */
  }
  deleted.notificationUserStats = notifStatsDeleted;

  // ── campaign recipients (recent campaigns only, best-effort) ──
  let recipientsDeleted = 0;
  try {
    const campaignsSnap = await db
      .collection("notification_campaigns")
      .orderBy("createdAt", "desc")
      .limit(80)
      .get()
      .catch(() => null);
    if (campaignsSnap) {
      for (const c of campaignsSnap.docs) {
        const recipient = c.ref.collection("recipients").doc(uid);
        if ((await recipient.get()).exists) {
          await recipient.delete();
          recipientsDeleted += 1;
        }
      }
    }
  } catch (e) {
    errors.push(
      `notification recipients: ${e instanceof Error ? e.message : String(e)}`,
    );
  }
  deleted.notificationRecipients = recipientsDeleted;

  // ── optional uid-keyed docs from rules (may be unused) ──
  let optionalDocs = 0;
  for (const col of [
    "notification_settings",
    "user_settings",
    "user_claims",
    "user_notifications",
  ]) {
    try {
      const ref = db.collection(col).doc(uid);
      if ((await ref.get()).exists) {
        if (col === "user_notifications") {
          optionalDocs += await deleteDocTree(ref, ["notifications"]);
        } else {
          await ref.delete();
          optionalDocs += 1;
        }
      }
    } catch {
      /* ignore */
    }
  }
  deleted.optionalUidDocs = optionalDocs;

  // ── users/{uid} (+ any subcollections) ──
  let userDocDeleted = 0;
  try {
    if (userSnap.exists) {
      // Discover subcollections if any
      const subs = await userRef.listCollections();
      for (const sub of subs) {
        const snap = await sub.limit(500).get();
        userDocDeleted += await deleteQueryInBatches(
          db,
          snap.docs.map((d) => d.ref),
        );
      }
      await userRef.delete();
      userDocDeleted += 1;
    }
  } catch (e) {
    errors.push(`users doc: ${e instanceof Error ? e.message : String(e)}`);
  }
  deleted.userDocument = userDocDeleted;

  // ── RTDB incoming_calls ──
  let rtdbCleared = false;
  try {
    await rtdb.ref(`incoming_calls/${uid}`).remove();
    rtdbCleared = true;
  } catch {
    /* ignore */
  }
  deleted.rtdbIncomingCalls = rtdbCleared;

  // ── Auth last ──
  let authDeleted = false;
  try {
    await auth.deleteUser(uid);
    authDeleted = true;
  } catch (e) {
    const msg = e instanceof Error ? e.message : String(e);
    if (msg.includes("no user") || msg.includes("user-not-found")) {
      notes.push("Auth kullanıcısı zaten yoktu.");
      authDeleted = false;
    } else {
      errors.push(`auth.deleteUser: ${msg}`);
    }
  }

  notes.push(
    "Takım sohbet mesajları (teams/*/chat) tarihsel kayıt olarak bırakıldı.",
  );
  notes.push(
    "Takıma daha önce kopyalanmış dosyalar (teams/{teamId}/…) takım mülkiyetinde kaldı.",
  );

  return {
    uid,
    email,
    username: usernameLower,
    authDeleted,
    deleted,
    notes,
    errors,
  };
}
