import { requireAdminFromCookies, jsonError } from "@/lib/auth";
import { adminDb } from "@/lib/firebase-admin";
import { serializeDoc } from "@/lib/serialize";

function daysAgo(n: number) {
  const d = new Date();
  d.setDate(d.getDate() - n);
  return d;
}

function asDate(value: unknown): Date | null {
  if (!value) return null;
  if (typeof value === "string") {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === "object" && value !== null && "toDate" in value) {
    try {
      return (value as { toDate: () => Date }).toDate();
    } catch {
      return null;
    }
  }
  return null;
}

export async function GET() {
  try {
    await requireAdminFromCookies();
    const db = adminDb();
    const since7 = daysAgo(7);

    const [
      usersCount,
      teamsCount,
      sharesCount,
      tokensCount,
      backupsCount,
      ticketsSnap,
      teamsSnap,
      auditSnap,
      usersSnap,
      sharesSnap,
    ] = await Promise.all([
      db.collection("users").count().get(),
      db.collection("teams").count().get(),
      db.collection("shared_projects").count().get(),
      db.collection("fcm_tokens").count().get(),
      db.collection("user_backups").count().get(),
      db.collection("support_tickets").limit(200).get(),
      db.collection("teams").limit(300).get(),
      db.collection("audit_logs").orderBy("createdAt", "desc").limit(12).get().catch(async () => {
        return db.collection("audit_logs").limit(12).get();
      }),
      db.collection("users").limit(200).get(),
      db.collection("shared_projects").limit(200).get(),
    ]);

    const tickets = ticketsSnap.docs.map((d) => serializeDoc(d.id, d.data()));
    const openTickets = tickets.filter(
      (t) => !t.status || t.status === "open" || t.status === "replied",
    );
    const tickets7d = tickets.filter((t) => {
      const d = asDate(t.createdAt);
      return d && d >= since7;
    }).length;

    let inactiveTeams = 0;
    const inactiveTeamList: Array<{ id: string; name: string }> = [];
    for (const doc of teamsSnap.docs) {
      const data = doc.data();
      if (data.active === false) {
        inactiveTeams += 1;
        inactiveTeamList.push({ id: doc.id, name: data.name || doc.id });
      }
    }

    const users = usersSnap.docs.map((d) => serializeDoc(d.id, d.data()));
    // FCM'siz yaklaşık: users listesinde token yoksa
    const tokenIds = new Set(
      (await db.collection("fcm_tokens").limit(500).get()).docs.map((d) => d.id),
    );
    const usersWithoutFcm = users.filter((u) => !tokenIds.has(String(u.id))).length;

    const backupsSnapDocs = await db.collection("user_backups").limit(200).get();
    const backups7d = backupsSnapDocs.docs.filter((d) => {
      const data = d.data();
      const ts = asDate(data.timestamp) || asDate(data.updatedAt);
      return ts && ts >= since7;
    }).length;

    const pendingShares = sharesSnap.docs.filter(
      (d) => d.data().status === "pending",
    ).length;

    return Response.json({
      users: usersCount.data().count,
      teams: teamsCount.data().count,
      shares: sharesCount.data().count,
      fcmTokens: tokensCount.data().count,
      backups: backupsCount.data().count,
      openTickets: openTickets.length,
      tickets7d,
      inactiveTeams,
      usersWithoutFcm,
      backups7d,
      pendingShares,
      inactiveTeamList: inactiveTeamList.slice(0, 8),
      openTicketList: openTickets.slice(0, 8),
      recentAudit: auditSnap.docs.map((d) => serializeDoc(d.id, d.data())),
      alerts: [
        ...(inactiveTeams
          ? [{ type: "warn", text: `${inactiveTeams} pasif takım`, href: "/teams?filter=inactive" }]
          : []),
        ...(openTickets.length
          ? [{ type: "info", text: `${openTickets.length} açık destek`, href: "/support?status=open" }]
          : []),
        ...(pendingShares
          ? [{ type: "info", text: `${pendingShares} bekleyen paylaşım`, href: "/shares?status=pending" }]
          : []),
        ...(usersWithoutFcm
          ? [{ type: "warn", text: `${usersWithoutFcm}+ FCM'siz kullanıcı (örneklem)`, href: "/notifications" }]
          : []),
      ],
    });
  } catch (err) {
    return jsonError(err);
  }
}
