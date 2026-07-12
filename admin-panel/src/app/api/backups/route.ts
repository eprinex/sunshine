import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

export async function GET() {
  try {
    await requireAdminFromCookies();
    const snap = await adminDb().collection("user_backups").limit(200).get();
    return Response.json({
      backups: snap.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}
