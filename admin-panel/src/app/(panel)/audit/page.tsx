"use client";

import { useEffect, useState } from "react";
import { PageHeader, PrimaryButton, Table } from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type Log = {
  id: string;
  actorUid?: string;
  actorEmail?: string | null;
  action?: string;
  resource?: string;
  resourceId?: string | null;
  createdAt?: string;
  details?: Record<string, unknown>;
};

export default function AuditPage() {
  const [logs, setLogs] = useState<Log[]>([]);
  const [error, setError] = useState<string | null>(null);
  const pager = useClientPager(logs, 40);

  useEffect(() => {
    fetch("/api/audit?limit=300")
      .then(async (r) => {
        const data = await r.json();
        if (!r.ok) throw new Error(data.error || "Hata");
        setLogs(data.logs);
      })
      .catch((e) => setError(e.message));
  }, []);

  return (
    <div>
      <PageHeader
        title="Audit Log"
        subtitle="Yönetici işlem geçmişi"
        actions={
          <PrimaryButton
            onClick={() =>
              downloadCsv(
                "audit-logs.csv",
                logs.map((l) => ({
                  ...l,
                  details: JSON.stringify(l.details || {}),
                })),
              )
            }
          >
            CSV
          </PrimaryButton>
        }
      />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      <Table headers={["Zaman", "Actor", "Action", "Resource", "Detay"]}>
        {pager.pageItems.map((l) => (
          <tr key={l.id}>
            <td className="px-3 py-2 text-xs text-slate-400">
              {l.createdAt ? new Date(l.createdAt).toLocaleString() : "—"}
            </td>
            <td className="px-3 py-2 text-xs">
              {l.actorEmail || l.actorUid}
            </td>
            <td className="px-3 py-2 text-teal-300">{l.action}</td>
            <td className="px-3 py-2 text-xs">
              {l.resource}
              {l.resourceId ? ` / ${l.resourceId}` : ""}
            </td>
            <td className="px-3 py-2">
              <code className="text-xs text-slate-500">
                {JSON.stringify(l.details || {})}
              </code>
            </td>
          </tr>
        ))}
      </Table>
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
