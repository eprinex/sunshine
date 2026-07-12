import { NextRequest } from "next/server";
import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

export async function GET(req: NextRequest) {
  try {
    await requireAdminFromCookies();
    const status = req.nextUrl.searchParams.get("status");
    const snap = await adminDb().collection("shared_projects").limit(200).get();
    let shares: Array<Record<string, unknown>> = snap.docs.map((d) =>
      serializeDoc(d.id, d.data()),
    );
    if (status) {
      shares = shares.filter((s) => s.status === status);
    }
    return Response.json({ shares });
  } catch (err) {
    return jsonError(err);
  }
}
