import { NextRequest } from "next/server";
import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

export async function GET(req: NextRequest) {
  try {
    await requireAdminFromCookies();
    const q = (req.nextUrl.searchParams.get("q") || "").trim().toLowerCase();
    if (q.length < 2) {
      return Response.json({ results: [] });
    }

    const db = adminDb();
    const [usersSnap, teamsSnap, ticketsSnap] = await Promise.all([
      db.collection("users").limit(200).get(),
      db.collection("teams").limit(200).get(),
      db.collection("support_tickets").limit(100).get(),
    ]);

    const results: Array<{
      type: string;
      id: string;
      title: string;
      subtitle?: string;
      href: string;
    }> = [];

    for (const d of usersSnap.docs) {
      const u = serializeDoc(d.id, d.data());
      const hay = [
        u.id,
        u.email,
        u.emailLower,
        u.username,
        u.usernameLower,
        u.displayName,
        u.displayNameLower,
      ]
        .map((x) => String(x || "").toLowerCase())
        .join(" ");
      if (hay.includes(q)) {
        results.push({
          type: "user",
          id: d.id,
          title: String(u.displayName || u.username || u.email || d.id),
          subtitle: String(u.email || d.id),
          href: `/users/${d.id}`,
        });
      }
    }

    for (const d of teamsSnap.docs) {
      const t = serializeDoc(d.id, d.data());
      const hay = `${d.id} ${t.name}`.toLowerCase();
      if (hay.includes(q)) {
        results.push({
          type: "team",
          id: d.id,
          title: String(t.name || d.id),
          subtitle: t.active === false ? "pasif" : "aktif",
          href: `/teams/${d.id}`,
        });
      }
    }

    for (const d of ticketsSnap.docs) {
      const t = serializeDoc(d.id, d.data());
      const hay = [
        t.id,
        t.uid,
        t.email,
        t.displayName,
        t.subject,
        t.message,
        t.teamName,
      ]
        .map((x) => String(x || "").toLowerCase())
        .join(" ");
      if (hay.includes(q)) {
        results.push({
          type: "ticket",
          id: d.id,
          title: String(t.subject || "Destek"),
          subtitle: String(t.displayName || t.email || t.uid || ""),
          href: `/support?ticket=${d.id}`,
        });
      }
    }

    return Response.json({ results: results.slice(0, 30) });
  } catch (err) {
    return jsonError(err);
  }
}
