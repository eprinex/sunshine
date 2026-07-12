import { NextRequest } from "next/server";
import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

export async function GET(req: NextRequest) {
  try {
    await requireAdminFromCookies();
    const q = (req.nextUrl.searchParams.get("q") || "").trim().toLowerCase();
    const limit = Math.min(
      Number(req.nextUrl.searchParams.get("limit") || 100),
      300,
    );

    const snap = await adminDb().collection("users").limit(limit).get();
    let users: Array<Record<string, unknown>> = snap.docs.map((d) =>
      serializeDoc(d.id, d.data()),
    );

    if (q) {
      users = users.filter((u) => {
        const email = String(u.email || u.emailLower || "").toLowerCase();
        const username = String(
          u.username || u.usernameLower || "",
        ).toLowerCase();
        const displayName = String(
          u.displayName || u.displayNameLower || "",
        ).toLowerCase();
        const uid = String(u.id || "").toLowerCase();
        return (
          email.includes(q) ||
          username.includes(q) ||
          displayName.includes(q) ||
          uid.includes(q)
        );
      });
    }

    return Response.json({ users });
  } catch (err) {
    return jsonError(err);
  }
}
