"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Card, PageHeader, StatCard } from "@/components/ui";

type Stats = {
  users: number;
  teams: number;
  shares: number;
  fcmTokens: number;
  backups: number;
  openTickets: number;
  tickets7d: number;
  inactiveTeams: number;
  usersWithoutFcm: number;
  backups7d: number;
  pendingShares: number;
  inactiveTeamList: Array<{ id: string; name: string }>;
  openTicketList: Array<Record<string, unknown>>;
  recentAudit: Array<Record<string, unknown>>;
  alerts: Array<{ type: string; text: string; href: string }>;
};

export default function DashboardPage() {
  const [stats, setStats] = useState<Stats | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    fetch("/api/stats")
      .then(async (r) => {
        const data = await r.json();
        if (!r.ok) throw new Error(data.error || "Hata");
        setStats(data);
      })
      .catch((e) => setError(e.message));
  }, []);

  return (
    <div>
      <PageHeader
        title="Dashboard"
        subtitle="Operasyon merkezi — canlı özet"
        actions={
          <div className="flex flex-wrap gap-2 text-sm">
            <Link href="/support?status=open" className="rounded-lg border border-slate-700 px-3 py-2 hover:bg-slate-900">
              Açık destek
            </Link>
            <Link href="/teams?filter=inactive" className="rounded-lg border border-slate-700 px-3 py-2 hover:bg-slate-900">
              Pasif takımlar
            </Link>
            <Link href="/notifications" className="rounded-lg border border-slate-700 px-3 py-2 hover:bg-slate-900">
              Bildirim gönder
            </Link>
          </div>
        }
      />
      {error && (
        <div className="mb-4 rounded-lg border border-red-900 bg-red-950/40 px-3 py-2 text-sm text-red-300">
          {error}
        </div>
      )}

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
        <StatCard label="Kullanıcılar" value={stats?.users ?? "—"} />
        <StatCard label="Takımlar" value={stats?.teams ?? "—"} />
        <StatCard label="Açık destek" value={stats?.openTickets ?? "—"} />
        <StatCard label="Pasif takım" value={stats?.inactiveTeams ?? "—"} />
        <StatCard label="7g yedek" value={stats?.backups7d ?? "—"} />
      </div>

      <div className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <StatCard label="Paylaşımlar" value={stats?.shares ?? "—"} />
        <StatCard label="Bekleyen paylaşım" value={stats?.pendingShares ?? "—"} />
        <StatCard label="FCM token" value={stats?.fcmTokens ?? "—"} />
        <StatCard label="7g ticket" value={stats?.tickets7d ?? "—"} />
      </div>

      {!!stats?.alerts?.length && (
        <div className="mt-6 grid gap-2 sm:grid-cols-2">
          {stats.alerts.map((a) => (
            <Link
              key={a.text}
              href={a.href}
              className={`rounded-lg border px-3 py-2 text-sm ${
                a.type === "warn"
                  ? "border-amber-800/60 bg-amber-950/30 text-amber-200"
                  : "border-teal-800/60 bg-teal-950/30 text-teal-200"
              }`}
            >
              {a.text}
            </Link>
          ))}
        </div>
      )}

      <div className="mt-6 grid gap-4 lg:grid-cols-3">
        <Card>
          <h2 className="mb-3 font-medium">Açık destek</h2>
          <ul className="space-y-2 text-sm">
            {(stats?.openTicketList || []).map((t) => (
              <li key={String(t.id)}>
                <Link href={`/support?ticket=${t.id}`} className="text-teal-300 hover:underline">
                  {String(t.subject || "Destek")}
                </Link>
                <div className="text-xs text-slate-500">
                  {String(t.displayName || t.email || t.uid || "")}
                </div>
              </li>
            ))}
            {!stats?.openTicketList?.length && (
              <li className="text-slate-500">Açık talep yok</li>
            )}
          </ul>
        </Card>

        <Card>
          <h2 className="mb-3 font-medium">Pasif takımlar</h2>
          <ul className="space-y-2 text-sm">
            {(stats?.inactiveTeamList || []).map((t) => (
              <li key={t.id}>
                <Link href={`/teams/${t.id}`} className="text-teal-300 hover:underline">
                  {t.name}
                </Link>
              </li>
            ))}
            {!stats?.inactiveTeamList?.length && (
              <li className="text-slate-500">Pasif takım yok</li>
            )}
          </ul>
        </Card>

        <Card>
          <h2 className="mb-3 font-medium">Son audit</h2>
          <ul className="max-h-64 space-y-2 overflow-auto text-xs text-slate-400">
            {(stats?.recentAudit || []).map((a) => (
              <li key={String(a.id)}>
                <span className="text-teal-300">{String(a.action)}</span> ·{" "}
                {String(a.resource)}/{String(a.resourceId || "—")}
                <div>{String(a.actorEmail || a.actorUid || "")}</div>
              </li>
            ))}
            {!stats?.recentAudit?.length && (
              <li className="text-slate-500">Kayıt yok</li>
            )}
          </ul>
          <Link href="/audit" className="mt-3 inline-block text-sm text-teal-300 hover:underline">
            Tüm audit →
          </Link>
        </Card>
      </div>
    </div>
  );
}
