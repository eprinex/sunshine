import { NextRequest } from "next/server";
import { FieldValue } from "firebase-admin/firestore";
import {
  requireAdminFromCookies,
  jsonError,
  AuthError,
} from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";
import { writeAuditLog } from "@/lib/audit";

export async function GET(req: NextRequest) {
  try {
    await requireAdminFromCookies();
    const q = (req.nextUrl.searchParams.get("q") || "").trim().toLowerCase();
    const snap = await adminDb().collection("teams").limit(200).get();
    let teams: Array<Record<string, unknown>> = snap.docs.map((d) => {
      const data = d.data();
      const members = (data.members || {}) as Record<string, unknown>;
      return {
        ...serializeDoc(d.id, data),
        memberCount: Object.keys(members).length,
        active: data.active !== false,
      };
    });

    if (q) {
      teams = teams.filter((t) => {
        const name = String(t.name || "").toLowerCase();
        const id = String(t.id || "").toLowerCase();
        return name.includes(q) || id.includes(q);
      });
    }

    return Response.json({ teams });
  } catch (err) {
    return jsonError(err);
  }
}

export async function POST(req: NextRequest) {
  try {
    const admin = await requireAdminFromCookies();
    const body = await req.json();
    const name = String(body.name || "").trim();
    const captainUid = String(body.captainUid || "").trim();
    const captainName = String(body.captainName || "Kaptan").trim();

    if (!name) throw new AuthError("name required", 400);
    if (!captainUid) throw new AuthError("captainUid required", 400);

    const ref = adminDb().collection("teams").doc();
    await ref.set({
      name,
      createdBy: captainUid,
      createdAt: FieldValue.serverTimestamp(),
      active: true,
      members: {
        [captainUid]: {
          displayName: captainName,
          photoUrl: body.captainPhotoUrl ?? null,
          role: "captain",
        },
      },
    });

    await writeAuditLog({
      actorUid: admin.uid,
      actorEmail: admin.email,
      action: "team.create",
      resource: "teams",
      resourceId: ref.id,
      details: { name, captainUid },
    });

    const created = await ref.get();
    return Response.json({ team: serializeDoc(created.id, created.data()!) });
  } catch (err) {
    return jsonError(err);
  }
}
