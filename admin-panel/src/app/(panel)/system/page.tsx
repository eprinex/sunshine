"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { Card, PageHeader, StatCard } from "@/components/ui";

type Stats = {
  users: number;
  teams: number;
  openTickets: number;
  inactiveTeams: number;
  fcmTokens: number;
  backups: number;
  pendingShares: number;
};

export default function SystemPage() {
  const [stats, setStats] = useState<Stats | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [me, setMe] = useState<{ email?: string; uid?: string } | null>(null);

  useEffect(() => {
    Promise.all([
      fetch("/api/stats").then((r) => r.json()),
      fetch("/api/auth/session").then((r) => r.json()),
    ])
      .then(([s, session]) => {
        if (s.error) throw new Error(s.error);
        setStats(s);
        if (session.authenticated) setMe({ email: session.email, uid: session.uid });
      })
      .catch((e) => setError(e.message));
  }, []);

  return (
    <div>
      <PageHeader
        title="Sistem sağlığı"
        subtitle="Panel durumu, Firebase bağlantısı, hızlı kontroller"
      />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <StatCard label="Kullanıcılar" value={stats?.users ?? "—"} />
        <StatCard label="Takımlar" value={stats?.teams ?? "—"} />
        <StatCard label="Açık destek" value={stats?.openTickets ?? "—"} />
        <StatCard label="FCM" value={stats?.fcmTokens ?? "—"} />
      </div>

      <div className="mt-6 grid gap-4 lg:grid-cols-2">
        <Card>
          <h2 className="mb-3 font-medium">Oturum</h2>
          <dl className="space-y-2 text-sm text-slate-300">
            <div>Admin: {me?.email || "—"}</div>
            <div className="font-mono text-xs">UID: {me?.uid || "—"}</div>
            <div>Panel: PC web (mobil uygulamadan bağımsız)</div>
            <div>Veri kaynağı: Firebase Admin SDK</div>
          </dl>
        </Card>
        <Card>
          <h2 className="mb-3 font-medium">Kontrol listesi</h2>
          <ul className="space-y-2 text-sm text-slate-300">
            <li>
              <Link className="text-teal-300 hover:underline" href="/support?status=open">
                Açık destek talepleri
              </Link>
            </li>
            <li>
              <Link className="text-teal-300 hover:underline" href="/teams?filter=inactive">
                Pasif takımlar
              </Link>
            </li>
            <li>
              <Link className="text-teal-300 hover:underline" href="/shares?status=pending">
                Bekleyen paylaşımlar
              </Link>
            </li>
            <li>
              <Link className="text-teal-300 hover:underline" href="/audit">
                Audit log
              </Link>
            </li>
            <li>
              <Link className="text-teal-300 hover:underline" href="/backups">
                Yedek tarihleri
              </Link>
            </li>
          </ul>
        </Card>
      </div>

      <Card className="mt-4 text-sm text-slate-400">
        Not: Uygulama her zaman Firebase üzerinden çalışır. Bu admin paneli
        kapalı olsa bile mobil/desktop uygulama etkilenmez.
      </Card>
    </div>
  );
}
