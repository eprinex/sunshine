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
    const [foldersSnap, projectsSnap] = await Promise.all([
      adminDb().collection(`teams/${teamId}/folders`).get(),
      adminDb().collection(`teams/${teamId}/projects`).limit(200).get(),
    ]);

    return Response.json({
      folders: foldersSnap.docs.map((d) => serializeDoc(d.id, d.data())),
      projects: projectsSnap.docs.map((d) => {
        const data = d.data();
        const annotations = Array.isArray(data.annotations)
          ? data.annotations
          : [];
        return {
          ...serializeDoc(d.id, {
            ...data,
            annotationsCount: annotations.length,
            annotationsPreview: annotations.slice(0, 5),
          }),
        };
      }),
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function PATCH(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const body = await req.json();
    const folderId = String(body.folderId || "");
    if (!folderId) throw new AuthError("folderId required", 400);

    const ref = adminDb().collection(`teams/${teamId}/folders`).doc(folderId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Folder not found", 404);

    const updates: Record<string, unknown> = {};
    if (typeof body.name === "string" && body.name.trim()) {
      updates.name = body.name.trim();
    }
    if (body.parentId === null || typeof body.parentId === "string") {
      updates.parentId = body.parentId;
    }
    if (typeof body.note === "string") {
      updates.note = body.note;
    }
    if (!Object.keys(updates).length) {
      throw new AuthError("No updates", 400);
    }

    await ref.update(updates);
    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "folder.update",
      resource: "folders",
      resourceId: folderId,
      details: { teamId, ...updates },
    });

    const updated = await ref.get();
    return Response.json({ folder: serializeDoc(updated.id, updated.data()!) });
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const folderId = req.nextUrl.searchParams.get("folderId");
    const projectId = req.nextUrl.searchParams.get("projectId");

    if (folderId) {
      await adminDb()
        .collection(`teams/${teamId}/folders`)
        .doc(folderId)
        .delete();
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: "folder.delete",
        resource: "folders",
        resourceId: folderId,
        details: { teamId },
      });
      return Response.json({ ok: true });
    }

    if (projectId) {
      await adminDb()
        .collection(`teams/${teamId}/projects`)
        .doc(projectId)
        .delete();
      await writeAuditLog({
        actorUid: admin.uid,
        actorEmail: admin.email,
        action: "project.delete",
        resource: "projects",
        resourceId: projectId,
        details: { teamId },
      });
      return Response.json({ ok: true });
    }

    throw new AuthError("folderId or projectId required", 400);
  } catch (err) {
    return jsonError(err);
  }
}
