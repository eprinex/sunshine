import { NextRequest } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

type Params = { params: Promise<{ teamId: string }> };

export async function GET(req: NextRequest, { params }: Params) {
  try {
    await requireAdminFromCookies();
    const { teamId } = await params;
    const limit = Math.min(
      Number(req.nextUrl.searchParams.get("limit") || 80),
      200,
    );

    const snap = await adminDb()
      .collection(`teams/${teamId}/chat`)
      .orderBy("createdAt", "desc")
      .limit(limit)
      .get();

    return Response.json({
      messages: snap.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function POST(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const body = await req.json();
    const text = String(body.text || "").trim();
    if (!text) throw new AuthError("text required", 400);

    const doc = await adminDb().collection(`teams/${teamId}/chat`).add({
      senderId: admin.uid,
      senderName: "Destek",
      senderPhotoUrl: null,
      text,
      type: "text",
      isAdminSupport: true,
      createdAt: FieldValue.serverTimestamp(),
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "chat.support_message",
      resource: "chat",
      resourceId: doc.id,
      details: { teamId, text },
    });

    const created = await doc.get();
    return Response.json({
      message: serializeDoc(created.id, created.data()!),
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE(req: NextRequest, { params }: Params) {
  try {
    const admin = await requireAdminFromCookies();
    const { teamId } = await params;
    const messageId = req.nextUrl.searchParams.get("messageId");
    if (!messageId) throw new AuthError("messageId required", 400);

    await adminDb()
      .collection(`teams/${teamId}/chat`)
      .doc(messageId)
      .delete();

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "chat.delete",
      resource: "chat",
      resourceId: messageId,
      details: { teamId },
    });

    return Response.json({ ok: true });
  } catch (err) {
    return jsonError(err);
  }
}
