"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { DangerButton, PageHeader, Table } from "@/components/ui";

type Backup = {
  id: string;
  timestamp?: string;
  lastBackupAt?: string;
  updatedAt?: string;
  projectCount?: number;
  taskCount?: number;
  type?: string;
  [key: string]: unknown;
};

function formatDate(value: unknown) {
  if (!value) return "—";
  const s = String(value);
  const d = new Date(s);
  if (Number.isNaN(d.getTime())) return s;
  return d.toLocaleString("tr-TR");
}

export default function BackupsPage() {
  const [backups, setBackups] = useState<Backup[]>([]);
  const [error, setError] = useState<string | null>(null);

  async function load() {
    const r = await fetch("/api/backups");
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Hata");
    setBackups(data.backups);
  }

  useEffect(() => {
    load().catch((e) => setError(e.message));
  }, []);

  async function remove(uid: string) {
    if (!confirm(`${uid} yedeği silinsin mi?`)) return;
    const r = await fetch(`/api/backups/${uid}`, { method: "DELETE" });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await load();
  }

  return (
    <div>
      <PageHeader title="Yedekler" subtitle="user_backups metadata" />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      <Table headers={["UID", "Yedek tarihi", "Tür", "Projeler", "Detay", "İşlem"]}>
        {backups.map((b) => (
          <tr key={b.id}>
            <td className="px-3 py-2">
              <Link
                href={`/users/${b.id}`}
                className="font-mono text-xs text-teal-300 hover:underline"
              >
                {b.id}
              </Link>
            </td>
            <td className="px-3 py-2 text-sm text-slate-200">
              {formatDate(b.timestamp || b.updatedAt || b.lastBackupAt)}
            </td>
            <td className="px-3 py-2 text-sm text-slate-400">{b.type || "—"}</td>
            <td className="px-3 py-2 text-sm">{String(b.projectCount ?? "—")}</td>
            <td className="px-3 py-2">
              <details>
                <summary className="cursor-pointer text-sm text-slate-300">JSON</summary>
                <pre className="mt-2 max-h-40 overflow-auto rounded bg-slate-900 p-2 text-xs">
                  {JSON.stringify(b, null, 2)}
                </pre>
              </details>
            </td>
            <td className="px-3 py-2">
              <DangerButton onClick={() => remove(b.id)}>Sil</DangerButton>
            </td>
          </tr>
        ))}
      </Table>
    </div>
  );
}
