import { NextRequest } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import { requireAdminFromCookies, jsonError, AuthError } from "@/lib/auth";
import { adminDb, adminRtdb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

const ROOM_ID = /^[A-Za-z0-9_-]{4,32}$/;

function monthKey() {
  const d = new Date();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  return `${d.getFullYear()}-${m}`;
}

export async function GET() {
  try {
    await requireAdminFromCookies();
    const db = adminDb();
    const month = monthKey();
    const [roomsSnap, invitesSnap, scoresSnap] = await Promise.all([
      db.collection("game_rooms").limit(100).get(),
      db.collection("game_invites").limit(80).get(),
      db
        .collection("game_scores")
        .doc("draw_guess")
        .collection("months")
        .doc(month)
        .collection("entries")
        .limit(30)
        .get(),
    ]);

    const rooms = roomsSnap.docs
      .map((d) => serializeDoc(d.id, d.data()))
      .sort((a, b) => String(b.updatedAt || "").localeCompare(String(a.updatedAt || "")));
    const invites = invitesSnap.docs.map((d) => serializeDoc(d.id, d.data()));
    const scores = scoresSnap.docs
      .map((d) => serializeDoc(d.id, d.data()))
      .sort((a, b) => Number(b.score || 0) - Number(a.score || 0));

    const live = rooms.filter((r) => r.status === "lobby" || r.status === "playing" || r.status === "roundEnd");

    return Response.json({ month, rooms, invites, scores, live: live.length });
  } catch (err) {
    return jsonError(err);
  }
}

export async function POST(req: NextRequest) {
  try {
    const admin = await requireAdminFromCookies();
    const body = await req.json();
    const action = String(body.action || "");
    const db = adminDb();

    if (action === "finish" || action === "delete") {
      const roomId = String(body.roomId || "");
      if (!ROOM_ID.test(roomId)) throw new AuthError("Oda kodu geçersiz", 400);
      const roomRef = adminRtdb().ref(`gameRooms/${roomId}`);
      if (action === "finish") {
        await roomRef.child("meta/status").set("finished");
        await db.collection("game_rooms").doc(roomId).set(
          { status: "finished", updatedAt: FieldValue.serverTimestamp() },
          { merge: true },
        );
      } else {
        await roomRef.remove();
        await db.collection("game_rooms").doc(roomId).delete();
      }
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: action === "finish" ? "game.finish" : "game.delete",
        resource: "game_rooms",
        resourceId: roomId,
      });
      return Response.json({ ok: true });
    }

    if (action === "cancelInvite") {
      const inviteId = String(body.inviteId || "");
      if (!ROOM_ID.test(inviteId) && !/^[A-Za-z0-9]{10,40}$/.test(inviteId)) {
        throw new AuthError("Davet kimliği geçersiz", 400);
      }
      await db.collection("game_invites").doc(inviteId).delete();
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: "game.cancelInvite",
        resource: "game_invites",
        resourceId: inviteId,
      });
      return Response.json({ ok: true });
    }

    if (action === "clearScore") {
      const uid = String(body.uid || "");
      if (!/^[A-Za-z0-9]{10,40}$/.test(uid)) throw new AuthError("Kullanıcı kimliği geçersiz", 400);
      const month = monthKey();
      await db
        .collection("game_scores")
        .doc("draw_guess")
        .collection("months")
        .doc(month)
        .collection("entries")
        .doc(uid)
        .delete();
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: "game.clearScore",
        resource: "game_scores",
        resourceId: uid,
        details: { month },
      });
      return Response.json({ ok: true });
    }

    throw new AuthError("Bilinmeyen işlem", 400);
  } catch (err) {
    return jsonError(err);
  }
}
