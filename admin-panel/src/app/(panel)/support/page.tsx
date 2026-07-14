"use client";

import { FormEvent, Suspense, useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Card, PageHeader, PrimaryButton, Table } from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type Ticket = {
  id: string;
  uid?: string;
  email?: string;
  appEmail?: string;
  contactEmail?: string;
  displayName?: string;
  teamId?: string;
  teamName?: string;
  subject?: string;
  message?: string;
  createdAt?: string;
  status?: string;
  priority?: string;
  adminReply?: string;
  source?: string;
};

function SupportClient() {
  const search = useSearchParams();
  const [tickets, setTickets] = useState<Ticket[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [statusFilter, setStatusFilter] = useState(
    search.get("status") || "open",
  );
  const [selectedId, setSelectedId] = useState(search.get("ticket") || "");
  const [reply, setReply] = useState("");
  const [priority, setPriority] = useState("normal");

  async function load() {
    const r = await fetch(
      `/api/support?status=${encodeURIComponent(statusFilter === "all" ? "" : statusFilter)}`,
    );
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Hata");
    setTickets(data.tickets);
    if (search.get("ticket")) setSelectedId(search.get("ticket")!);
  }

  useEffect(() => {
    load().catch((e) => setError(e.message));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [statusFilter]);

  const selected = useMemo(
    () => tickets.find((t) => t.id === selectedId) || null,
    [tickets, selectedId],
  );
  const pager = useClientPager(tickets, 20);

  async function updateTicket(payload: Record<string, unknown>) {
    setError(null);
    setInfo(null);
    const r = await fetch("/api/support", {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ ticketId: selectedId, ...payload }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setInfo("Güncellendi");
    setReply("");
    await load();
  }

  async function onReply(e: FormEvent) {
    e.preventDefault();
    await updateTicket({ adminReply: reply, priority, notify: true });
  }

  return (
    <div>
      <PageHeader
        title="Destek masası"
        subtitle="Ticket durumları, cevap ve FCM bildirimi"
        actions={
          <div className="flex flex-wrap gap-2">
            <select
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
            >
              <option value="open">Açık / yanıtlı</option>
              <option value="closed">Kapalı</option>
              <option value="all">Tümü</option>
            </select>
            <PrimaryButton
              onClick={() =>
                downloadCsv(
                  "support-tickets.csv",
                  tickets as Array<Record<string, unknown>>,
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

      <div className="grid gap-4 lg:grid-cols-[1.2fr_1fr]">
        <div>
          <Table headers={["Durum", "Kullanıcı", "Konu", "Takım"]}>
            {pager.pageItems.map((t) => (
              <tr
                key={t.id}
                className={`cursor-pointer hover:bg-slate-900/60 ${
                  selectedId === t.id ? "bg-teal-950/30" : ""
                }`}
                onClick={() => setSelectedId(t.id)}
              >
                <td className="px-3 py-2 text-xs">{t.status || "open"}</td>
                <td className="px-3 py-2 text-sm">
                  {t.displayName || t.email || t.uid}
                </td>
                <td className="px-3 py-2 text-sm">{t.subject || "—"}</td>
                <td className="px-3 py-2 text-sm text-slate-400">
                  {t.teamName || "—"}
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

        <Card>
          {!selected && (
            <div className="text-sm text-slate-500">Soldan bir talep seçin</div>
          )}
          {selected && (
            <div className="space-y-3 text-sm">
              <div>
                <div className="text-xs text-slate-500">Kullanıcı</div>
                {selected.uid ? (
                  <Link
                    href={`/users/${selected.uid}`}
                    className="text-teal-300 hover:underline"
                  >
                    {selected.displayName || selected.email || selected.uid}
                  </Link>
                ) : (
                  <div className="text-slate-200">
                    {selected.displayName || selected.email || "—"}
                  </div>
                )}
              </div>
              {(selected.appEmail || selected.email) && (
                <div>
                  <div className="text-xs text-slate-500">Uygulama e-postası</div>
                  <a
                    href={`mailto:${selected.appEmail || selected.email}`}
                    className="text-teal-300 hover:underline"
                  >
                    {selected.appEmail || selected.email}
                  </a>
                </div>
              )}
              {selected.contactEmail && (
                <div>
                  <div className="text-xs text-slate-500">İletişim e-postası</div>
                  <a
                    href={`mailto:${selected.contactEmail}`}
                    className="text-teal-300 hover:underline"
                  >
                    {selected.contactEmail}
                  </a>
                </div>
              )}
              <div>
                <div className="text-xs text-slate-500">Mesaj</div>
                <p className="whitespace-pre-wrap text-slate-200">
                  {selected.message}
                </p>
              </div>
              {selected.adminReply && (
                <div className="rounded-lg border border-teal-900/50 bg-teal-950/20 p-2">
                  <div className="text-xs text-teal-400">Önceki yanıt</div>
                  <p className="whitespace-pre-wrap">{selected.adminReply}</p>
                </div>
              )}
              <form onSubmit={onReply} className="space-y-2">
                <label className="block text-xs text-slate-400">
                  Öncelik
                  <select
                    value={priority}
                    onChange={(e) => setPriority(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  >
                    <option value="low">low</option>
                    <option value="normal">normal</option>
                    <option value="high">high</option>
                  </select>
                </label>
                <textarea
                  required
                  value={reply}
                  onChange={(e) => setReply(e.target.value)}
                  className="min-h-28 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  placeholder="Kullanıcıya yanıt (sohbete eklenir)..."
                  disabled={selected.status === "closed"}
                />
                <div className="flex flex-wrap gap-2">
                  <PrimaryButton
                    type="submit"
                    disabled={selected.status === "closed"}
                  >
                    Yanıtla + FCM
                  </PrimaryButton>
                  <PrimaryButton
                    onClick={() => updateTicket({ status: "closed" })}
                  >
                    Kapat
                  </PrimaryButton>
                  <PrimaryButton
                    onClick={() => updateTicket({ status: "open" })}
                  >
                    Yeniden aç
                  </PrimaryButton>
                </div>
                {selected.status === "closed" && (
                  <p className="text-xs text-orange-300">
                    Talep kapalı — kullanıcı uygulamada yazamaz. Yeniden açarak
                    sohbeti devam ettirebilirsiniz.
                  </p>
                )}
              </form>
            </div>
          )}
        </Card>
      </div>
    </div>
  );
}

export default function SupportPage() {
  return (
    <Suspense fallback={<div className="text-slate-400">Yükleniyor...</div>}>
      <SupportClient />
    </Suspense>
  );
}
