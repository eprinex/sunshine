import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

type Params = { params: Promise<{ uid: string }> };

export async function GET(_req: NextRequest, { params }: Params) {
  try {
    await requireAdminFromCookies();
    const { uid } = await params;
    const ref = adminDb().collection("user_backups").doc(uid);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Backup not found", 404);

    const [projects, tasks] = await Promise.all([
      ref.collection("projects").limit(50).get(),
      ref.collection("tasks").limit(50).get(),
    ]);

    return Response.json({
      backup: serializeDoc(snap.id, snap.data()!),
      projects: projects.docs.map((d) => serializeDoc(d.id, d.data())),
      tasks: tasks.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE(_req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { uid } = await params;
    const ref = adminDb().collection("user_backups").doc(uid);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Backup not found", 404);

    const subcols = ["projects", "tasks", "preferences"];
    for (const sub of subcols) {
      const docs = await ref.collection(sub).limit(400).get();
      const batch = adminDb().batch();
      docs.docs.forEach((d) => batch.delete(d.ref));
      if (!docs.empty) await batch.commit();
    }
    await ref.delete();

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "backup.delete",
      resource: "user_backups",
      resourceId: uid,
    });

    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}
