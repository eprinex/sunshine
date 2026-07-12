"use client";

import { Suspense, useEffect, useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import {
  Card,
  DangerButton,
  PageHeader,
  PrimaryButton,
  Table,
} from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type Share = {
  id: string;
  fromUserId?: string;
  toUserId?: string;
  status?: string;
  projectName?: string;
  createdAt?: string;
};

function SharesClient() {
  const search = useSearchParams();
  const [shares, setShares] = useState<Share[]>([]);
  const [status, setStatus] = useState(search.get("status") || "all");
  const [error, setError] = useState<string | null>(null);

  async function load() {
    const r = await fetch("/api/shares");
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Hata");
    setShares(data.shares);
  }

  useEffect(() => {
    load().catch((e) => setError(e.message));
  }, []);

  const filtered = useMemo(() => {
    if (status === "all") return shares;
    return shares.filter((s) => s.status === status);
  }, [shares, status]);

  const pager = useClientPager(filtered, 30);

  async function setShareStatus(id: string, next: string) {
    const r = await fetch(`/api/shares/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ status: next }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await load();
  }

  async function remove(id: string) {
    if (!confirm("Paylaşım silinsin mi?")) return;
    const r = await fetch(`/api/shares/${id}`, { method: "DELETE" });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await load();
  }

  return (
    <div>
      <PageHeader
        title="Paylaşımlar"
        subtitle="shared_projects"
        actions={
          <div className="flex gap-2">
            <select
              value={status}
              onChange={(e) => setStatus(e.target.value)}
              className="rounded-lg border border-slate-700 bg-slate-900 px-2 py-2 text-sm"
            >
              <option value="all">Tümü</option>
              <option value="pending">pending</option>
              <option value="accepted">accepted</option>
              <option value="rejected">rejected</option>
              <option value="cancelled">cancelled</option>
            </select>
            <PrimaryButton
              onClick={() =>
                downloadCsv(
                  "shares.csv",
                  filtered as Array<Record<string, unknown>>,
                )
              }
            >
              CSV
            </PrimaryButton>
          </div>
        }
      />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      <Table headers={["Proje", "From", "To", "Status", "İşlem"]}>
        {pager.pageItems.map((s) => (
          <tr key={s.id}>
            <td className="px-3 py-2">{s.projectName || s.id}</td>
            <td className="px-3 py-2 font-mono text-xs">{s.fromUserId}</td>
            <td className="px-3 py-2 font-mono text-xs">{s.toUserId}</td>
            <td className="px-3 py-2">{s.status}</td>
            <td className="px-3 py-2">
              <div className="flex flex-wrap gap-2">
                <PrimaryButton onClick={() => setShareStatus(s.id, "cancelled")}>
                  İptal
                </PrimaryButton>
                <DangerButton onClick={() => remove(s.id)}>Sil</DangerButton>
              </div>
            </td>
          </tr>
        ))}
      </Table>
      {!filtered.length && (
        <Card className="mt-4 text-sm text-slate-400">Kayıt yok</Card>
      )}
      <div className="mt-3 flex items-center gap-2 text-sm text-slate-400">
        <button
          type="button"
          disabled={pager.page <= 1}
          onClick={() => pager.setPage(pager.page - 1)}
          className="rounded border border-slate-700 px-2 py-1 disabled:opacity-40"
        >
          Önceki
        </button>
        <span>
          {pager.page}/{pager.totalPages} ({pager.total})
        </span>
        <button
          type="button"
          disabled={pager.page >= pager.totalPages}
          onClick={() => pager.setPage(pager.page + 1)}
          className="rounded border border-slate-700 px-2 py-1 disabled:opacity-40"
        >
          Sonraki
        </button>
      </div>
    </div>
  );
}

export default function SharesPage() {
  return (
    <Suspense fallback={<div className="text-slate-400">Yükleniyor...</div>}>
      <SharesClient />
    </Suspense>
  );
}
