import { NextRequest } from "next/server";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb, adminMessaging } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

export async function GET() {
  try {
    await requireAdminFromCookies();
    const snap = await adminDb().collection("fcm_tokens").limit(300).get();
    return Response.json({
      tokens: snap.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}

export async function POST(req: NextRequest) {
  try {
    const admin = await requireAdminFromCookies();
    const body = await req.json();
    const uid = String(body.uid || "").trim();
    const title = String(body.title || "Destek").trim();
    const bodyText = String(body.body || "").trim();
    if (!uid || !bodyText) throw new AuthError("uid and body required", 400);

    const tokenDoc = await adminDb().collection("fcm_tokens").doc(uid).get();
    if (!tokenDoc.exists) throw new AuthError("FCM token not found", 404);
    const token = String(tokenDoc.data()?.token || "");
    if (!token) throw new AuthError("Empty FCM token", 404);

    const result = await adminMessaging().send({
      token,
      notification: { title, body: bodyText },
      data: {
        type: "admin_support",
        title,
        body: bodyText,
      },
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "notification.send",
      resource: "fcm_tokens",
      resourceId: uid,
      details: { title, body: bodyText, messageId: result },
    });

    return Response.json({ ok: true, messageId: result });
  } catch (err) {
    return jsonError(err);
  }
}
