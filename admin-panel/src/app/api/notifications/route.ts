import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";
import {
  allTokenUids,
  resolveUidFromTokenDoc,
  teamMemberUids,
} from "@/lib/fcm-send";
import { createAndSendCampaign } from "@/lib/notification-tracking";

export async function GET() {
  try {
    await requireAdminFromCookies();
    const [tokenSnap, userSnap, statsSnap] = await Promise.all([
      adminDb().collection("fcm_tokens").limit(500).get(),
      adminDb().collection("users").limit(300).get(),
      adminDb().collection("notification_user_stats").limit(300).get(),
    ]);

    const usersById = new Map(
      userSnap.docs.map((d) => [d.id, serializeDoc(d.id, d.data())]),
    );
    const statsById = new Map(
      statsSnap.docs.map((d) => [d.id, serializeDoc(d.id, d.data())]),
    );

    type Device = {
      docId: string;
      token?: string;
      platform?: string;
      updatedAt?: string;
    };

    const byUid = new Map<
      string,
      {
        uid: string;
        displayName?: string;
        email?: string;
        username?: string;
        devices: Device[];
        hasToken: boolean;
        totalSent?: number;
        totalOpened?: number;
        lastTitle?: string;
        lastSentAt?: string;
        lastOpenedAt?: string;
        lastStatus?: string;
      }
    >();

    for (const d of tokenSnap.docs) {
      const data = d.data();
      const uid = resolveUidFromTokenDoc(d.id, data);
      const user = usersById.get(uid);
      const stats = statsById.get(uid);
      const existing = byUid.get(uid) || {
        uid,
        displayName: user?.displayName as string | undefined,
        email: user?.email as string | undefined,
        username: user?.username as string | undefined,
        devices: [] as Device[],
        hasToken: false,
        totalSent: Number(stats?.totalSent || 0),
        totalOpened: Number(stats?.totalOpened || 0),
        lastTitle: stats?.lastTitle as string | undefined,
        lastSentAt: stats?.lastSentAt as string | undefined,
        lastOpenedAt: stats?.lastOpenedAt as string | undefined,
        lastStatus: stats?.lastStatus as string | undefined,
      };
      if (!existing.displayName && user?.displayName) {
        existing.displayName = user.displayName as string;
      }
      if (!existing.email && user?.email) {
        existing.email = user.email as string;
      }
      if (!existing.username && user?.username) {
        existing.username = user.username as string;
      }
      const token = String(data.token || "");
      existing.devices.push({
        docId: d.id,
        token: token || undefined,
        platform: data.platform ? String(data.platform) : undefined,
        updatedAt:
          data.updatedAt?.toDate?.()?.toISOString?.() ||
          (typeof data.updatedAt === "string" ? data.updatedAt : undefined),
      });
      if (token) existing.hasToken = true;
      byUid.set(uid, existing);
    }

    for (const [id, user] of usersById) {
      if (byUid.has(id)) continue;
      const stats = statsById.get(id);
      byUid.set(id, {
        uid: id,
        displayName: user.displayName as string | undefined,
        email: user.email as string | undefined,
        username: user.username as string | undefined,
        devices: [],
        hasToken: false,
        totalSent: Number(stats?.totalSent || 0),
        totalOpened: Number(stats?.totalOpened || 0),
        lastTitle: stats?.lastTitle as string | undefined,
        lastSentAt: stats?.lastSentAt as string | undefined,
        lastOpenedAt: stats?.lastOpenedAt as string | undefined,
        lastStatus: stats?.lastStatus as string | undefined,
      });
    }

    const recipients = [...byUid.values()].sort((a, b) => {
      const an = (a.displayName || a.email || a.uid).toLowerCase();
      const bn = (b.displayName || b.email || b.uid).toLowerCase();
      return an.localeCompare(bn, "tr");
    });

    return Response.json({
      recipients,
      tokens: tokenSnap.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function POST(req: NextRequest) {
  try {
    const admin = await requireAdminFromCookies();
    const body = await req.json();
    const title = String(body.title || "Sunshine").trim() || "Sunshine";
    const bodyText = String(body.body || "").trim();
    if (!bodyText) throw new AuthError("body required", 400);

    const target = String(body.target || "user").trim() as
      | "user"
      | "users"
      | "team"
      | "all";
    let uids: string[] = [];
    let targetLabel: string = target;

    if (target === "user" || (!body.target && body.uid)) {
      const uid = String(body.uid || "").trim();
      if (!uid) throw new AuthError("uid required", 400);
      uids = [uid];
      targetLabel = `user:${uid}`;
    } else if (target === "users") {
      const raw = Array.isArray(body.uids) ? body.uids : [];
      uids = raw
        .map((u: unknown) => resolveUidFromTokenDoc(String(u || "").trim()))
        .filter(Boolean);
      if (!uids.length) throw new AuthError("uids required", 400);
      targetLabel = `users:${uids.length}`;
    } else if (target === "team") {
      const teamId = String(body.teamId || "").trim();
      if (!teamId) throw new AuthError("teamId required", 400);
      uids = await teamMemberUids(teamId);
      if (!uids.length) throw new AuthError("Takımda üye yok", 404);
      const teamDoc = await adminDb().collection("teams").doc(teamId).get();
      targetLabel = `team:${teamDoc.data()?.name || teamId}`;
    } else if (target === "all") {
      uids = await allTokenUids();
      if (!uids.length) throw new AuthError("Kayıtlı cihaz yok", 404);
      targetLabel = "all";
    } else {
      throw new AuthError("target geçersiz (user|users|team|all)", 400);
    }

    const result = await createAndSendCampaign({
      actorUid: admin.uid,
      actorEmail: admin.email,
      title,
      body: bodyText,
      target,
      targetLabel,
      uids,
      type: body.type ? String(body.type).trim() : undefined,
      imageUrl: body.imageUrl ? String(body.imageUrl).trim() : undefined,
    });

    if (!result.tokens) {
      throw new AuthError("Seçilen kullanıcıların FCM tokenı yok", 404);
    }

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "notification.send",
      resource: "notification_campaigns",
      resourceId: result.campaignId,
      details: {
        title,
        body: bodyText,
        target,
        targetLabel,
        ...result,
      },
    });

    return Response.json({
      ok: true,
      target,
      ...result,
    });
  } catch (err) {
    return jsonError(err);
  }
}
