import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb, adminStorage } from "@/lib/firebase-admin";
import { writeAuditLog } from "@/lib/audit";

type Params = { params: Promise<{ shareId: string }> };

async function purgeShareStorage(shareId: string) {
  const bucketName =
    process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET ||
    "superapp-9d985.firebasestorage.app";
  try {
    const bucket = adminStorage().bucket(bucketName);
    const [files] = await bucket.getFiles({
      prefix: `shared_projects/${shareId}/`,
    });
    await Promise.all(files.map((f) => f.delete().catch(() => undefined)));
  } catch {
    /* best-effort */
  }
}

export async function PATCH(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { shareId } = await params;
    const body = await req.json();
    const status = String(body.status || "cancelled");
    const ref = adminDb().collection("shared_projects").doc(shareId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Share not found", 404);

    // İptal / red / kabul: ağır payload (Storage + doc) kalmasın
    if (
      status === "cancelled" ||
      status === "rejected" ||
      status === "accepted"
    ) {
      await purgeShareStorage(shareId);
      await ref.delete();
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: "share.purge",
        resource: "shared_projects",
        resourceId: shareId,
        details: { status },
      });
      return Response.json({ ok: true, purged: true });
    }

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

    // Share image is a copy under shared_projects/{shareId}/ — safe to remove
    await purgeShareStorage(shareId);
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
