import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

type Params = { params: Promise<{ teamId: string }> };

export async function GET(_req: NextRequest, { params }: Params) {
  try {
    await requireAdminFromCookies();
    const { teamId } = await params;
    const doc = await adminDb().collection("teams").doc(teamId).get();
    if (!doc.exists) throw new AuthError("Team not found", 404);
    return Response.json({ team: serializeDoc(doc.id, doc.data()!) });
  } catch (err) {
    return jsonError(err);
  }
}

export async function PATCH(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const body = await req.json();
    const ref = adminDb().collection("teams").doc(teamId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Team not found", 404);

    const updates: Record<string, unknown> = {};
    if (typeof body.name === "string" && body.name.trim()) {
      updates.name = body.name.trim();
    }
    if (typeof body.active === "boolean") {
      updates.active = body.active;
    }
    if (typeof body.maintenanceNote === "string") {
      updates.maintenanceNote = body.maintenanceNote;
    }
    if (!Object.keys(updates).length) {
      throw new AuthError("No updates", 400);
    }

    await ref.update(updates);
    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "team.update",
      resource: "teams",
      resourceId: teamId,
      details: updates,
    });

    const updated = await ref.get();
    return Response.json({ team: serializeDoc(updated.id, updated.data()!) });
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE(_req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const db = adminDb();
    const teamRef = db.collection("teams").doc(teamId);
    const snap = await teamRef.get();
    if (!snap.exists) throw new AuthError("Team not found", 404);

    // Delete known subcollections (best-effort batch)
    const subcols = ["folders", "projects", "chat", "dm_requests"];
    for (const sub of subcols) {
      const docs = await teamRef.collection(sub).limit(400).get();
      const batch = db.batch();
      docs.docs.forEach((d) => batch.delete(d.ref));
      if (!docs.empty) await batch.commit();
    }

    await teamRef.delete();
    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "team.delete",
      resource: "teams",
      resourceId: teamId,
    });

    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}
