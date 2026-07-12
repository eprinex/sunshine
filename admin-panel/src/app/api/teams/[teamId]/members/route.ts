import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { writeAuditLog } from "@/lib/audit";

type Params = { params: Promise<{ teamId: string }> };

const ROLES = new Set(["captain", "senior", "member", "support"]);

export async function POST(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const body = await req.json();
    const uid = String(body.uid || "").trim();
    const role = String(body.role || "member");
    const displayName = String(body.displayName || "Üye").trim();
    const photoUrl = body.photoUrl ?? null;

    if (!uid) throw new AuthError("uid required", 400);
    if (!ROLES.has(role)) throw new AuthError("invalid role", 400);

    const ref = adminDb().collection("teams").doc(teamId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Team not found", 404);

    await ref.update({
      [`members.${uid}`]: {
        displayName,
        photoUrl,
        role,
      },
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "team.member.add",
      resource: "teams",
      resourceId: teamId,
      details: { uid, role, displayName },
    });

    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}

export async function PATCH(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const body = await req.json();
    const uid = String(body.uid || "").trim();
    const role = String(body.role || "");

    if (!uid) throw new AuthError("uid required", 400);
    if (!ROLES.has(role)) throw new AuthError("invalid role", 400);

    const ref = adminDb().collection("teams").doc(teamId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Team not found", 404);
    const members = (snap.data()?.members || {}) as Record<string, unknown>;
    if (!members[uid]) throw new AuthError("Member not found", 404);

    await ref.update({
      [`members.${uid}.role`]: role,
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "team.member.role",
      resource: "teams",
      resourceId: teamId,
      details: { uid, role },
    });

    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const uid = req.nextUrl.searchParams.get("uid");
    if (!uid) throw new AuthError("uid required", 400);

    const { FieldValue } = await import("firebase-admin/firestore");
    const ref = adminDb().collection("teams").doc(teamId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Team not found", 404);

    await ref.update({
      [`members.${uid}`]: FieldValue.delete(),
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "team.member.remove",
      resource: "teams",
      resourceId: teamId,
      details: { uid },
    });

    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}
