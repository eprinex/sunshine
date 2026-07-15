"use client";

import {
  FormEvent,
  Suspense,
  useEffect,
  useMemo,
  useRef,
  useState,
} from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { Card, PageHeader, PrimaryButton, Table } from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

const POLL_MS = 4000;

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
  updatedAt?: string;
  status?: string;
  priority?: string;
  adminReply?: string;
  source?: string;
};

type TicketMessage = {
  id: string;
  senderId?: string;
  senderRole?: string;
  senderName?: string;
  text?: string;
  createdAt?: string;
};

function formatTime(iso?: string) {
  if (!iso) return "";
  try {
    return new Date(iso).toLocaleString("tr-TR", {
      day: "2-digit",
      month: "2-digit",
      hour: "2-digit",
      minute: "2-digit",
    });
  } catch {
    return iso;
  }
}

function SupportClient() {
  const search = useSearchParams();
  const [tickets, setTickets] = useState<Ticket[]>([]);
  const [messages, setMessages] = useState<TicketMessage[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [statusFilter, setStatusFilter] = useState(
    search.get("status") || "open",
  );
  const [selectedId, setSelectedId] = useState(search.get("ticket") || "");
  const [reply, setReply] = useState("");
  const [priority, setPriority] = useState("normal");
  const [live, setLive] = useState(true);
  const [lastPollAt, setLastPollAt] = useState<string | null>(null);
  const threadRef = useRef<HTMLDivElement>(null);
  const selectedIdRef = useRef(selectedId);
  const statusFilterRef = useRef(statusFilter);
  const prevMsgSigRef = useRef("");

  selectedIdRef.current = selectedId;
  statusFilterRef.current = statusFilter;

  async function load(opts?: {
    ticketIdForMessages?: string;
    silent?: boolean;
  }) {
    const msgId = opts?.ticketIdForMessages ?? selectedIdRef.current;
    const filter = statusFilterRef.current;
    const params = new URLSearchParams();
    if (filter !== "all") params.set("status", filter);
    if (msgId) params.set("ticketId", msgId);
    const r = await fetch(`/api/support?${params.toString()}`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Hata");
    setTickets(data.tickets);
    if (Array.isArray(data.messages)) setMessages(data.messages);
    else if (!msgId) setMessages([]);
    setLastPollAt(new Date().toISOString());
    if (search.get("ticket") && !selectedIdRef.current) {
      setSelectedId(search.get("ticket")!);
    }
    if (!opts?.silent) setError(null);
  }

  useEffect(() => {
    load().catch((e) => setError(e.message));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [statusFilter]);

  useEffect(() => {
    if (!selectedId) {
      setMessages([]);
      prevMsgSigRef.current = "";
      return;
    }
    load({ ticketIdForMessages: selectedId }).catch((e) => setError(e.message));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [selectedId]);

  // Live poll: ticket list + selected thread
  useEffect(() => {
    if (!live) return;
    const id = window.setInterval(() => {
      load({ silent: true }).catch(() => {
        /* keep last good state while polling */
      });
    }, POLL_MS);
    return () => window.clearInterval(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [live, statusFilter, selectedId]);

  const selected = useMemo(
    () => tickets.find((t) => t.id === selectedId) || null,
    [tickets, selectedId],
  );
  const pager = useClientPager(tickets, 20);

  // Auto-scroll when new messages arrive
  useEffect(() => {
    const sig = messages.map((m) => m.id).join("|");
    if (sig && sig !== prevMsgSigRef.current) {
      const el = threadRef.current;
      if (el) {
        requestAnimationFrame(() => {
          el.scrollTop = el.scrollHeight;
        });
      }
    }
    prevMsgSigRef.current = sig;
  }, [messages]);

  useEffect(() => {
    if (selected?.priority) setPriority(selected.priority);
  }, [selected?.priority, selectedId]);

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
    // Reopen moves ticket to open filter; switch so it stays visible
    if (payload.status === "open" && statusFilter === "closed") {
      setStatusFilter("open");
      return;
    }
    await load({ ticketIdForMessages: selectedId });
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
          <div className="flex flex-wrap items-center gap-2">
            <select
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
            >
              <option value="open">Açık / yanıtlı</option>
              <option value="closed">Kapalı</option>
              <option value="all">Tümü</option>
            </select>
            <button
              type="button"
              onClick={() => setLive((v) => !v)}
              className={`rounded-lg border px-3 py-2 text-xs ${
                live
                  ? "border-teal-800 bg-teal-950/40 text-teal-300"
                  : "border-slate-700 text-slate-400"
              }`}
              title={`Her ${POLL_MS / 1000} sn yenile`}
            >
              {live ? "● Canlı" : "○ Canlı kapalı"}
            </button>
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
      {live && lastPollAt && (
        <div className="mb-2 text-[11px] text-slate-500">
          Son güncelleme: {formatTime(lastPollAt)} · seçili talep ve liste her{" "}
          {POLL_MS / 1000} sn yenilenir
        </div>
      )}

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
                <td className="px-3 py-2 text-xs">
                  <span
                    className={
                      t.status === "closed"
                        ? "text-slate-500"
                        : t.status === "replied"
                          ? "text-sky-300"
                          : "text-teal-300"
                    }
                  >
                    {t.status || "open"}
                  </span>
                </td>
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
            <div className="flex h-full min-h-[28rem] flex-col space-y-3 text-sm">
              <div className="flex flex-wrap items-start justify-between gap-2 border-b border-slate-800 pb-3">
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
                  <div className="mt-1 text-xs text-slate-500">
                    {selected.subject || "Destek talebi"} ·{" "}
                    <span className="text-slate-400">
                      {selected.status || "open"}
                    </span>
                    {selected.priority ? ` · ${selected.priority}` : ""}
                  </div>
                </div>
              </div>

              {(selected.appEmail || selected.email) && (
                <div className="text-xs text-slate-400">
                  Uygulama:{" "}
                  <a
                    href={`mailto:${selected.appEmail || selected.email}`}
                    className="text-teal-300 hover:underline"
                  >
                    {selected.appEmail || selected.email}
                  </a>
                  {selected.contactEmail && (
                    <>
                      {" · "}İletişim:{" "}
                      <a
                        href={`mailto:${selected.contactEmail}`}
                        className="text-teal-300 hover:underline"
                      >
                        {selected.contactEmail}
                      </a>
                    </>
                  )}
                </div>
              )}

              <div className="flex min-h-0 flex-1 flex-col">
                <div className="mb-1 flex items-center justify-between text-xs text-slate-500">
                  <span>Sohbet</span>
                  <span>{messages.length} mesaj</span>
                </div>
                {messages.length === 0 ? (
                  <div className="max-h-72 space-y-2 overflow-y-auto rounded-lg border border-slate-800 bg-slate-950/50 p-3">
                    <div className="rounded-lg border border-slate-800 bg-slate-900/60 px-3 py-2">
                      <div className="mb-1 text-[11px] text-slate-500">
                        Kullanıcı · {formatTime(selected.createdAt)}
                      </div>
                      <p className="whitespace-pre-wrap text-slate-200">
                        {selected.message || "—"}
                      </p>
                    </div>
                    {selected.adminReply && (
                      <div className="ml-6 rounded-lg border border-teal-900/50 bg-teal-950/30 px-3 py-2">
                        <div className="mb-1 text-[11px] text-teal-500">
                          Destek
                        </div>
                        <p className="whitespace-pre-wrap">{selected.adminReply}</p>
                      </div>
                    )}
                  </div>
                ) : (
                  <div
                    ref={threadRef}
                    className="max-h-72 flex-1 space-y-2 overflow-y-auto rounded-lg border border-slate-800 bg-slate-950/50 p-3"
                  >
                    {messages.map((m) => {
                      const isSupport = m.senderRole === "support";
                      return (
                        <div
                          key={m.id}
                          className={`flex ${isSupport ? "justify-end" : "justify-start"}`}
                        >
                          <div
                            className={`max-w-[85%] rounded-2xl px-3 py-2 text-sm ${
                              isSupport
                                ? "rounded-br-md border border-teal-900/50 bg-teal-950/40"
                                : "rounded-bl-md border border-slate-800 bg-slate-900/70"
                            }`}
                          >
                            <div
                              className={`mb-0.5 flex items-center gap-2 text-[11px] ${
                                isSupport
                                  ? "justify-end text-teal-500/80"
                                  : "text-slate-500"
                              }`}
                            >
                              <span>
                                {isSupport
                                  ? m.senderName || "Destek"
                                  : m.senderName || "Kullanıcı"}
                              </span>
                              {m.createdAt && (
                                <span className="tabular-nums opacity-80">
                                  {formatTime(m.createdAt)}
                                </span>
                              )}
                            </div>
                            <p className="whitespace-pre-wrap text-slate-200">
                              {m.text}
                            </p>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>

              <form onSubmit={onReply} className="space-y-2 border-t border-slate-800 pt-3">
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
                  className="min-h-24 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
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
