"use client";

import { useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { PageHeader, PrimaryButton, SearchInput, Table } from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type UserRow = {
  id: string;
  email?: string;
  username?: string;
  displayName?: string;
  adminNotes?: string;
};

export default function UsersPage() {
  const [users, setUsers] = useState<UserRow[]>([]);
  const [q, setQ] = useState("");
  const [sortKey, setSortKey] = useState<"displayName" | "email" | "username">(
    "displayName",
  );
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    const t = setTimeout(() => {
      fetch(`/api/users?q=${encodeURIComponent(q)}`)
        .then(async (r) => {
          const data = await r.json();
          if (!r.ok) throw new Error(data.error || "Hata");
          setUsers(data.users);
          setError(null);
        })
        .catch((e) => setError(e.message));
    }, 250);
    return () => clearTimeout(t);
  }, [q]);

  const sorted = useMemo(() => {
    return [...users].sort((a, b) =>
      String(a[sortKey] || "").localeCompare(String(b[sortKey] || ""), "tr"),
    );
  }, [users, sortKey]);

  const pager = useClientPager(sorted, 30);

  return (
    <div>
      <PageHeader
        title="Kullanıcılar"
        subtitle="Arama, sıralama, CSV export"
        actions={
          <div className="flex flex-wrap items-center gap-2">
            <SearchInput value={q} onChange={setQ} placeholder="email, username, isim..." />
            <select
              value={sortKey}
              onChange={(e) =>
                setSortKey(e.target.value as "displayName" | "email" | "username")
              }
              className="rounded-lg border border-slate-700 bg-slate-900 px-2 py-2 text-sm"
            >
              <option value="displayName">Ada göre</option>
              <option value="email">E-posta</option>
              <option value="username">Username</option>
            </select>
            <PrimaryButton
              onClick={() =>
                downloadCsv("users.csv", sorted as Array<Record<string, unknown>>)
              }
            >
              CSV
            </PrimaryButton>
          </div>
        }
      />
      {error && <div className="mb-4 text-sm text-red-300">{error}</div>}
      <Table headers={["İsim", "Username", "E-posta", "UID", "Not"]}>
        {pager.pageItems.map((u) => (
          <tr key={u.id} className="hover:bg-slate-900/60">
            <td className="px-3 py-2">
              <Link className="text-teal-300 hover:underline" href={`/users/${u.id}`}>
                {u.displayName || "—"}
              </Link>
            </td>
            <td className="px-3 py-2 text-slate-300">{u.username || "—"}</td>
            <td className="px-3 py-2 text-slate-300">{u.email || "—"}</td>
            <td className="px-3 py-2 font-mono text-xs text-slate-500">{u.id}</td>
            <td className="px-3 py-2 text-slate-400">
              {u.adminNotes ? String(u.adminNotes).slice(0, 40) : "—"}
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
