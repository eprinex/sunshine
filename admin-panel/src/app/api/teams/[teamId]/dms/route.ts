import { NextRequest } from "next/server";
import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

type Params = { params: Promise<{ teamId: string }> };

export async function GET(req: NextRequest, { params }: Params) {
  try {
    await requireAdminFromCookies();
    const { teamId } = await params;
    const conversationId = req.nextUrl.searchParams.get("conversationId");

    if (conversationId) {
      const messagesSnap = await adminDb()
        .collection(`teams/${teamId}/dm_conversations/${conversationId}/messages`)
        .orderBy("createdAt", "desc")
        .limit(100)
        .get();
      return Response.json({
        conversationId,
        messages: messagesSnap.docs.map((d) => serializeDoc(d.id, d.data())),
      });
    }

    const [convsSnap, requestsSnap] = await Promise.all([
      adminDb().collection(`teams/${teamId}/dm_conversations`).limit(100).get(),
      adminDb().collection(`teams/${teamId}/dm_requests`).limit(100).get(),
    ]);

    return Response.json({
      conversations: convsSnap.docs.map((d) => serializeDoc(d.id, d.data())),
      requests: requestsSnap.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}
