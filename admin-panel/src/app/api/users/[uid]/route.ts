import { NextRequest } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import {
  adminAuth,
  adminDb,
  adminRtdb,
  adminStorage,
} from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";
import { cascadeDeleteUser } from "@/lib/delete-user";

type Params = { params: Promise<{ uid: string }> };

export async function GET(_req: NextRequest, { params }: Params) {
  try {
    await requireAdminFromCookies();
    const { uid } = await params;
    const db = adminDb();

    const userDoc = await db.collection("users").doc(uid).get();
    if (!userDoc.exists) {
      throw new AuthError("User not found", 404);
    }

    let authUser = null;
    try {
      const rec = await adminAuth().getUser(uid);
      authUser = {
        email: rec.email ?? null,
        displayName: rec.displayName ?? null,
        photoURL: rec.photoURL ?? null,
        disabled: rec.disabled,
        emailVerified: rec.emailVerified,
        creationTime: rec.metadata.creationTime ?? null,
        lastSignInTime: rec.metadata.lastSignInTime ?? null,
        customClaims: rec.customClaims ?? {},
      };
    } catch {
      authUser = null;
    }

    const tokenDoc = await db.collection("fcm_tokens").doc(uid).get();
    const backupDoc = await db.collection("user_backups").doc(uid).get();

    // Kullanıcının üyesi olduğu takımlar
    const teamsSnap = await db.collection("teams").limit(300).get();
    const userTeams: Array<Record<string, unknown>> = [];
    for (const d of teamsSnap.docs) {
      const data = d.data();
      const members = (data.members || {}) as Record<string, { role?: string; displayName?: string }>;
      if (!members[uid]) continue;
      userTeams.push({
        id: d.id,
        name: data.name || "",
        role: members[uid].role || "member",
        active: data.active !== false,
        memberCount: Object.keys(members).length,
      });
    }

    // Klasörler + sohbet özeti (üyesi olduğu takımlarda)
    const foldersByTeam: Array<Record<string, unknown>> = [];
    const conversations: Array<Record<string, unknown>> = [];

    for (const t of userTeams) {
      const teamId = String(t.id);
      const [foldersSnap, chatSnap, dmSnap] = await Promise.all([
        db.collection(`teams/${teamId}/folders`).limit(200).get(),
        db
          .collection(`teams/${teamId}/chat`)
          .orderBy("createdAt", "desc")
          .limit(15)
          .get(),
        db.collection(`teams/${teamId}/dm_conversations`).limit(50).get(),
      ]);

      foldersByTeam.push({
        teamId,
        teamName: t.name,
        folders: foldersSnap.docs.map((f) => serializeDoc(f.id, f.data())),
      });

      conversations.push({
        teamId,
        teamName: t.name,
        kind: "team_chat",
        recent: chatSnap.docs.map((c) => serializeDoc(c.id, c.data())),
      });

      for (const dm of dmSnap.docs) {
        const dmData = dm.data();
        const participants = (dmData.participantIds ||
          dm.id.split("_")) as string[];
        if (!participants.includes(uid) && !dm.id.includes(uid)) continue;
        conversations.push({
          teamId,
          teamName: t.name,
          kind: "dm",
          conversationId: dm.id,
          ...serializeDoc(dm.id, dmData),
        });
      }
    }

    const ticketsSnap = await db
      .collection("support_tickets")
      .where("uid", "==", uid)
      .limit(30)
      .get()
      .catch(() => null);

    const timeline: Array<{ at: string; label: string; detail?: string }> = [];
    if (authUser?.creationTime) {
      timeline.push({
        at: authUser.creationTime,
        label: "Hesap oluşturuldu",
      });
    }
    if (authUser?.lastSignInTime) {
      timeline.push({
        at: authUser.lastSignInTime,
        label: "Son giriş",
      });
    }
    if (backupDoc.exists) {
      const b = backupDoc.data()!;
      timeline.push({
        at: String(b.timestamp || b.updatedAt || ""),
        label: "Son yedek",
        detail: String(b.type || ""),
      });
    }
    if (ticketsSnap) {
      for (const d of ticketsSnap.docs) {
        const t = d.data();
        timeline.push({
          at: String(
            t.createdAt?.toDate?.()?.toISOString?.() || t.createdAt || "",
          ),
          label: "Destek talebi",
          detail: String(t.subject || ""),
        });
      }
    }
    timeline.sort((a, b) => String(b.at).localeCompare(String(a.at)));

    // Kullanıcının kampanya bildirim geçmişi
    const campaignsSnap = await db
      .collection("notification_campaigns")
      .orderBy("createdAt", "desc")
      .limit(40)
      .get()
      .catch(() => null);

    const notifications: Array<Record<string, unknown>> = [];
    if (campaignsSnap) {
      for (const c of campaignsSnap.docs) {
        const recipient = await c.ref.collection("recipients").doc(uid).get();
        if (!recipient.exists) continue;
        const cData = c.data();
        const rData = recipient.data() || {};
        notifications.push({
          campaignId: c.id,
          title: cData.title || "",
          body: cData.body || "",
          target: cData.target || "",
          targetLabel: cData.targetLabel || "",
          campaignCreatedAt:
            cData.createdAt?.toDate?.()?.toISOString?.() || null,
          status: rData.status || "unknown",
          sentAt: rData.sentAt?.toDate?.()?.toISOString?.() || null,
          receivedAt: rData.receivedAt?.toDate?.()?.toISOString?.() || null,
          openedAt: rData.openedAt?.toDate?.()?.toISOString?.() || null,
          openedFrom: rData.openedFrom || null,
          tokenCount: rData.tokenCount ?? null,
          fcmSuccess: rData.fcmSuccess ?? null,
          fcmFailure: rData.fcmFailure ?? null,
        });
      }
    }

    const statsDoc = await db.collection("notification_user_stats").doc(uid).get();

    return Response.json({
      user: serializeDoc(userDoc.id, userDoc.data()!),
      auth: authUser,
      fcmToken: tokenDoc.exists
        ? serializeDoc(tokenDoc.id, tokenDoc.data()!)
        : null,
      backup: backupDoc.exists
        ? serializeDoc(backupDoc.id, backupDoc.data()!)
        : null,
      teams: userTeams,
      foldersByTeam,
      conversations,
      supportTickets: ticketsSnap
        ? ticketsSnap.docs.map((d) => serializeDoc(d.id, d.data()))
        : [],
      timeline: timeline.slice(0, 40),
      notifications,
      notificationStats: statsDoc.exists
        ? serializeDoc(statsDoc.id, statsDoc.data()!)
        : null,
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function PATCH(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { uid } = await params;
    const body = await req.json();
    const db = adminDb();
    const userRef = db.collection("users").doc(uid);
    const snap = await userRef.get();
    if (!snap.exists) throw new AuthError("User not found", 404);

    const current = snap.data()!;
    const updates: Record<string, unknown> = {
      updatedAt: FieldValue.serverTimestamp(),
    };

    if (typeof body.syncFromAuth === "boolean" && body.syncFromAuth) {
      let rec;
      try {
        rec = await adminAuth().getUser(uid);
      } catch {
        throw new AuthError("Auth user not found", 404);
      }

      const googleProvider = rec.providerData.find(
        (p) => p.providerId === "google.com",
      );
      const authName =
        (googleProvider?.displayName || rec.displayName || "").trim();
      const authPhoto = googleProvider?.photoURL || rec.photoURL || null;

      if (authName) {
        updates.displayName = authName;
        updates.displayNameLower = authName.toLowerCase();
      }
      if (authPhoto) {
        updates.photoUrl = authPhoto;
      }

      await userRef.update(updates);
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: "user.syncFromAuth",
        resource: "users",
        resourceId: uid,
        details: {
          displayName: authName || null,
          photoUrl: authPhoto,
          authDisplayName: rec.displayName ?? null,
          providerDisplayName: googleProvider?.displayName ?? null,
        },
      });

      const updated = await userRef.get();
      return Response.json({
        user: serializeDoc(updated.id, updated.data()!),
        auth: {
          displayName: rec.displayName ?? null,
          photoURL: rec.photoURL ?? null,
          disabled: rec.disabled,
        },
        synced: {
          displayName: authName || null,
          photoUrl: authPhoto,
        },
      });
    }

    if (typeof body.displayName === "string") {
      updates.displayName = body.displayName.trim();
      updates.displayNameLower = body.displayName.trim().toLowerCase();
    }

    if (typeof body.adminNotes === "string") {
      updates.adminNotes = body.adminNotes;
    }

    if (typeof body.username === "string") {
      const username = body.username.trim();
      if (username.length < 3 || username.length > 20) {
        throw new AuthError("Username 3-20 karakter olmalı", 400);
      }
      const usernameLower = username.toLowerCase();
      const existing = await db.collection("usernames").doc(usernameLower).get();
      if (existing.exists && existing.data()?.uid !== uid) {
        throw new AuthError("Username alınmış", 409);
      }

      const oldLower = String(current.usernameLower || "").toLowerCase();
      if (oldLower && oldLower !== usernameLower) {
        await db.collection("usernames").doc(oldLower).delete();
      }
      await db.collection("usernames").doc(usernameLower).set({
        uid,
        username,
        updatedAt: FieldValue.serverTimestamp(),
      });
      updates.username = username;
      updates.usernameLower = usernameLower;
    }

    if (typeof body.disabled === "boolean") {
      await adminAuth().updateUser(uid, { disabled: body.disabled });
      // Mevcut oturumları hemen düşür (ID token süresi bitmeden uygulama kullanılmasın)
      if (body.disabled) {
        await adminAuth().revokeRefreshTokens(uid);
      }
      updates.accountDisabled = body.disabled;
      updates.accountDisabledAt = body.disabled
        ? FieldValue.serverTimestamp()
        : FieldValue.delete();

      const emailLower = String(current.email || "")
        .trim()
        .toLowerCase();
      if (emailLower) {
        const lockedRef = db.collection("locked_accounts").doc(emailLower);
        if (body.disabled) {
          await lockedRef.set({
            uid,
            email: current.email || emailLower,
            updatedAt: FieldValue.serverTimestamp(),
          });
        } else {
          await lockedRef.delete().catch(() => undefined);
        }
      }

      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: body.disabled ? "user.disable" : "user.enable",
        resource: "users",
        resourceId: uid,
      });
    }

    const hasProfileFields =
      typeof body.displayName === "string" ||
      typeof body.adminNotes === "string" ||
      typeof body.username === "string" ||
      typeof body.disabled === "boolean";

    if (hasProfileFields) {
      await userRef.update(updates);
      if (typeof body.disabled !== "boolean") {
        await writeAuditLog({
          actorUid: admin.uid,
          actorEmail: admin.email,
          action: "user.update",
          resource: "users",
          resourceId: uid,
          details: { fields: Object.keys(updates) },
        });
      }
    }

    const updated = await userRef.get();
    let authUser = null;
    try {
      const rec = await adminAuth().getUser(uid);
      authUser = { disabled: rec.disabled };
    } catch {
      authUser = null;
    }
    return Response.json({
      user: serializeDoc(updated.id, updated.data()!),
      auth: authUser,
    });
  } catch (err) {
    return jsonError(err);
  }
}

/**
 * Irreversible cascade delete. Body must include confirm = user email or "SİL".
 */
export async function DELETE(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { uid } = await params;

    if (admin.uid === uid) {
      throw new AuthError("Kendi admin hesabınızı silemezsiniz", 400);
    }

    let body: { confirm?: string } = {};
    try {
      body = await req.json();
    } catch {
      body = {};
    }

    const confirm = String(body.confirm || "")
      .trim()
      .normalize("NFC");
    if (!confirm) {
      throw new AuthError(
        'Onay gerekli: e-posta veya "SİL" yazın (confirm)',
        400,
      );
    }

    const db = adminDb();
    const userSnap = await db.collection("users").doc(uid).get();

    let authEmail: string | null = null;
    try {
      const rec = await adminAuth().getUser(uid);
      authEmail = rec.email ?? null;
    } catch {
      authEmail = null;
    }

    const firestoreEmail =
      (userSnap.exists && String(userSnap.data()?.email || "")) || "";
    const expectedEmail = (authEmail || firestoreEmail).trim().toLowerCase();
    const confirmLower = confirm.toLowerCase();
    const confirmOk =
      confirm === "SİL" ||
      confirm === "SIL" ||
      confirmLower === "sil" ||
      confirmLower === "sıl" ||
      (expectedEmail.length > 0 && confirmLower === expectedEmail);

    if (!confirmOk) {
      throw new AuthError(
        expectedEmail
          ? `Onay eşleşmedi. Kullanıcı e-postasını (${expectedEmail}) veya SİL yazın.`
          : 'Onay eşleşmedi. "SİL" yazın.',
        400,
      );
    }

    if (!userSnap.exists && !authEmail) {
      throw new AuthError("Kullanıcı bulunamadı (Firestore + Auth)", 404);
    }

    const bucketName =
      process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET ||
      "superapp-9d985.firebasestorage.app";

    const summary = await cascadeDeleteUser({
      uid,
      db,
      auth: adminAuth(),
      storage: adminStorage(),
      rtdb: adminRtdb(),
      bucketName,
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "user.delete",
      resource: "users",
      resourceId: uid,
      details: {
        email: summary.email,
        username: summary.username,
        authDeleted: summary.authDeleted,
        deleted: summary.deleted,
        notes: summary.notes,
        errors: summary.errors,
        confirmMethod:
          confirm === "SİL" || confirm === "SIL" ? "phrase" : "email",
      },
    });

    return Response.json({
      ok: summary.errors.length === 0,
      summary,
    });
  } catch (err) {
    return jsonError(err);
  }
}
