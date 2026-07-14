import { NextRequest } from "next/server";
import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

export async function GET(req: NextRequest) {
  try {
    await requireAdminFromCookies();
    const limit = Math.min(
      Number(req.nextUrl.searchParams.get("limit") || 40),
      100,
    );
    const snap = await adminDb()
      .collection("notification_campaigns")
      .orderBy("createdAt", "desc")
      .limit(limit)
      .get();

    return Response.json({
      campaigns: snap.docs.map((d) => serializeDoc(d.id, d.data())),
    });
  } catch (err) {
    return jsonError(err);
  }
}
