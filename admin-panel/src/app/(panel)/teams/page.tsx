"use client";

import { FormEvent, Suspense, useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import {
  Card,
  DangerButton,
  PageHeader,
  PrimaryButton,
  SearchInput,
  Table,
} from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type TeamRow = {
  id: string;
  name?: string;
  memberCount?: number;
  createdBy?: string;
  active?: boolean;
};

function TeamsClient() {
  const search = useSearchParams();
  const [teams, setTeams] = useState<TeamRow[]>([]);
  const [q, setQ] = useState("");
  const [filter, setFilter] = useState(search.get("filter") || "all");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [newName, setNewName] = useState("");
  const [captainUid, setCaptainUid] = useState("");
  const [captainName, setCaptainName] = useState("");

  async function load() {
    const r = await fetch(`/api/teams?q=${encodeURIComponent(q)}`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Hata");
    setTeams(data.teams);
  }

  useEffect(() => {
    const t = setTimeout(() => {
      load().catch((e) => setError(e.message));
    }, 250);
    return () => clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [q]);

  const filtered = useMemo(() => {
    if (filter === "inactive") return teams.filter((t) => t.active === false);
    if (filter === "active") return teams.filter((t) => t.active !== false);
    return teams;
  }, [teams, filter]);

  const pager = useClientPager(filtered, 25);

  async function createTeam(e: FormEvent) {
    e.preventDefault();
    setError(null);
    const r = await fetch("/api/teams", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        name: newName,
        captainUid,
        captainName: captainName || "Kaptan",
      }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setInfo("Takım oluşturuldu");
    setNewName("");
    setCaptainUid("");
    setCaptainName("");
    await load();
  }

  async function toggleActive(id: string, active: boolean) {
    const r = await fetch(`/api/teams/${id}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ active }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await load();
  }

  async function removeTeam(id: string) {
    if (!confirm("Takım silinsin mi? Bu işlem geri alınamaz.")) return;
    const r = await fetch(`/api/teams/${id}`, { method: "DELETE" });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setInfo("Takım silindi");
    await load();
  }

  return (
    <div>
      <PageHeader
        title="Takımlar"
        subtitle="Oluştur, üye yönet, aktif/pasif, sil, CSV"
        actions={
          <div className="flex flex-wrap gap-2">
            <SearchInput value={q} onChange={setQ} placeholder="takım adı veya id..." />
            <select
              value={filter}
              onChange={(e) => setFilter(e.target.value)}
              className="rounded-lg border border-slate-700 bg-slate-900 px-2 py-2 text-sm"
            >
              <option value="all">Tümü</option>
              <option value="active">Aktif</option>
              <option value="inactive">Pasif</option>
            </select>
            <PrimaryButton
              onClick={() =>
                downloadCsv(
                  "teams.csv",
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
      {info && <div className="mb-3 text-sm text-teal-300">{info}</div>}

      <Card className="mb-4">
        <h2 className="mb-3 font-medium">Yeni takım oluştur</h2>
        <form onSubmit={createTeam} className="flex flex-wrap gap-3">
          <input
            required
            placeholder="Takım adı"
            value={newName}
            onChange={(e) => setNewName(e.target.value)}
            className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
          />
          <input
            required
            placeholder="Kaptan UID"
            value={captainUid}
            onChange={(e) => setCaptainUid(e.target.value)}
            className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
          />
          <input
            placeholder="Kaptan adı"
            value={captainName}
            onChange={(e) => setCaptainName(e.target.value)}
            className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
          />
          <PrimaryButton type="submit">Oluştur</PrimaryButton>
        </form>
      </Card>

      <Table headers={["Ad", "Durum", "Üye", "Oluşturan", "İşlem"]}>
        {pager.pageItems.map((t) => (
          <tr key={t.id} className="hover:bg-slate-900/60">
            <td className="px-3 py-2">
              <Link className="text-teal-300 hover:underline" href={`/teams/${t.id}`}>
                {t.name || "—"}
              </Link>
            </td>
            <td className="px-3 py-2">
              {t.active === false ? (
                <span className="text-red-300">pasif</span>
              ) : (
                <span className="text-teal-300">aktif</span>
              )}
            </td>
            <td className="px-3 py-2">{t.memberCount ?? 0}</td>
            <td className="px-3 py-2 font-mono text-xs text-slate-500">
              {t.createdBy || "—"}
            </td>
            <td className="px-3 py-2">
              <div className="flex flex-wrap gap-2">
                <PrimaryButton
                  onClick={() => toggleActive(t.id, t.active === false)}
                >
                  {t.active === false ? "Aktif et" : "Pasif et"}
                </PrimaryButton>
                <DangerButton onClick={() => removeTeam(t.id)}>Sil</DangerButton>
              </div>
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

export default function TeamsPage() {
  return (
    <Suspense fallback={<div className="text-slate-400">Yükleniyor...</div>}>
      <TeamsClient />
    </Suspense>
  );
}
