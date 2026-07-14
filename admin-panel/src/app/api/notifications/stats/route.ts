import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

export async function GET() {
  try {
    await requireAdminFromCookies();
    const snap = await adminDb()
      .collection("notification_user_stats")
      .limit(300)
      .get();

    const stats = snap.docs
      .map((d) => serializeDoc(d.id, d.data()))
      .sort((a, b) => {
        const at = String(a.lastSentAt || "");
        const bt = String(b.lastSentAt || "");
        return bt.localeCompare(at);
      });

    return Response.json({ stats });
  } catch (err) {
    return jsonError(err);
  }
}
