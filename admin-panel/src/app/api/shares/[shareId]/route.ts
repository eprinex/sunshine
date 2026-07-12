import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { writeAuditLog } from "@/lib/audit";

type Params = { params: Promise<{ shareId: string }> };

export async function PATCH(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { shareId } = await params;
    const body = await req.json();
    const status = String(body.status || "cancelled");
    const ref = adminDb().collection("shared_projects").doc(shareId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Share not found", 404);

    await ref.update({ status });
    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "share.update",
      resource: "shared_projects",
      resourceId: shareId,
      details: { status },
    });
    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE(_req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { shareId } = await params;
    const ref = adminDb().collection("shared_projects").doc(shareId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Share not found", 404);
    await ref.delete();
    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "share.delete",
      resource: "shared_projects",
      resourceId: shareId,
    });
    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}
