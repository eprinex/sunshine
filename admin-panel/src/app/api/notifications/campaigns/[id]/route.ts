import { requireAdminFromCookies, jsonError, AuthError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

type Params = { params: Promise<{ id: string }> };

export async function GET(_req: Request, { params }: Params) {
  try {
    await requireAdminFromCookies();
    const { id } = await params;
    const ref = adminDb().collection("notification_campaigns").doc(id);
    const doc = await ref.get();
    if (!doc.exists) throw new AuthError("Kampanya bulunamadı", 404);

    const recipientsSnap = await ref.collection("recipients").limit(500).get();
    const recipients = recipientsSnap.docs.map((d) =>
      serializeDoc(d.id, d.data()),
    );

    const opened = recipients.filter((r) => r.status === "opened").length;
    const received = recipients.filter(
      (r) => r.status === "received" || r.status === "opened",
    ).length;
    const sent = recipients.filter(
      (r) =>
        r.status === "sent" ||
        r.status === "received" ||
        r.status === "opened",
    ).length;
    const failed = recipients.filter((r) => r.status === "failed").length;
    const noToken = recipients.filter((r) => r.status === "no_token").length;

    return Response.json({
      campaign: serializeDoc(doc.id, doc.data()!),
      recipients,
      summary: { sent, received, opened, failed, noToken, total: recipients.length },
    });
  } catch (err) {
    return jsonError(err);
  }
}
