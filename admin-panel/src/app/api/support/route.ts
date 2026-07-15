import { NextRequest } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb, adminMessaging } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

export async function GET(req: NextRequest) {
  try {
    await requireAdminFromCookies();
    const status = req.nextUrl.searchParams.get("status");
    const ticketId = req.nextUrl.searchParams.get("ticketId");
    const snap = await adminDb().collection("support_tickets").limit(200).get();
    let tickets = snap.docs.map((d) => serializeDoc(d.id, d.data()));
    tickets.sort((a, b) =>
      String(b.createdAt || "").localeCompare(String(a.createdAt || "")),
    );
    if (status === "open") {
      tickets = tickets.filter(
        (t) => !t.status || t.status === "open" || t.status === "replied",
      );
    } else if (status) {
      tickets = tickets.filter((t) => t.status === status);
    }

    let messages: ReturnType<typeof serializeDoc>[] | undefined;
    if (ticketId) {
      const msgSnap = await adminDb()
        .collection("support_tickets")
        .doc(ticketId)
        .collection("messages")
        .orderBy("createdAt", "asc")
        .limit(200)
        .get();
      messages = msgSnap.docs.map((d) => serializeDoc(d.id, d.data()));
    }

    return Response.json({ tickets, ...(messages ? { messages } : {}) });
  } catch (err) {
    return jsonError(err);
  }
}

export async function PATCH(req: NextRequest) {
  try {
    const admin = await requireAdminFromCookies();
    const body = await req.json();
    const ticketId = String(body.ticketId || "").trim();
    if (!ticketId) throw new AuthError("ticketId required", 400);

    const ref = adminDb().collection("support_tickets").doc(ticketId);
    const snap = await ref.get();
    if (!snap.exists) throw new AuthError("Ticket not found", 404);
    const ticket = snap.data()!;

    const updates: Record<string, unknown> = {
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: admin.uid,
    };
    // Plain values only — FieldValue.delete() cannot be nested in audit .add()
    const auditDetails: Record<string, unknown> = {
      updatedBy: admin.uid,
    };

    if (typeof body.status === "string") {
      updates.status = body.status;
      auditDetails.status = body.status;
      if (body.status === "closed") {
        updates.closedAt = FieldValue.serverTimestamp();
        updates.closedBy = admin.uid;
        auditDetails.closedBy = admin.uid;
      }
      if (body.status === "open") {
        updates.closedAt = FieldValue.delete();
        updates.closedBy = FieldValue.delete();
        auditDetails.closedAt = null;
        auditDetails.closedBy = null;
      }
    }

    if (typeof body.priority === "string") {
      updates.priority = body.priority;
      auditDetails.priority = body.priority;
    }

    if (typeof body.adminReply === "string" && body.adminReply.trim()) {
      const replyText = body.adminReply.trim();
      updates.adminReply = replyText;
      updates.repliedAt = FieldValue.serverTimestamp();
      updates.status = body.status || "replied";
      auditDetails.adminReply = replyText;
      auditDetails.status = body.status || "replied";

      await ref.collection("messages").add({
        senderId: admin.uid,
        senderRole: "support",
        senderName: "Destek",
        text: replyText,
        createdAt: FieldValue.serverTimestamp(),
      });

      const uid = String(ticket.uid || "");
      if (uid && body.notify !== false) {
        const tokenDoc = await adminDb().collection("fcm_tokens").doc(uid).get();
        const token = tokenDoc.data()?.token;
        if (token) {
          await adminMessaging().send({
            token: String(token),
            notification: {
              title: "Destek yanıtı",
              body: replyText.slice(0, 120),
            },
            data: {
              type: "support_reply",
              ticketId,
              title: "Destek yanıtı",
              body: replyText.slice(0, 120),
              payload: JSON.stringify({ type: "support_reply", ticketId }),
            },
          }).catch(() => null);
        }
      }
    }

    await ref.update(updates);
    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "support.update",
      resource: "support_tickets",
      resourceId: ticketId,
      details: auditDetails,
    });

    const updated = await ref.get();
    return Response.json({ ticket: serializeDoc(updated.id, updated.data()!) });
  } catch (err) {
    return jsonError(err);
  }
}
