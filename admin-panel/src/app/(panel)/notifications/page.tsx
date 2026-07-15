"use client";

import { FormEvent, Suspense, useCallback, useEffect, useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import { Card, PageHeader, PrimaryButton, Table } from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type Recipient = {
  uid: string;
  displayName?: string;
  email?: string;
  username?: string;
  hasToken: boolean;
  devices: Array<{
    docId: string;
    token?: string;
    platform?: string;
    updatedAt?: string;
  }>;
  totalSent?: number;
  totalOpened?: number;
  lastTitle?: string;
  lastSentAt?: string;
  lastOpenedAt?: string;
  lastStatus?: string;
};

type Team = {
  id: string;
  name?: string;
  memberCount?: number;
  active?: boolean;
};

type Campaign = {
  id: string;
  title?: string;
  body?: string;
  target?: string;
  targetLabel?: string;
  createdAt?: string;
  actorEmail?: string;
  stats?: {
    requested?: number;
    tokens?: number;
    fcmSuccess?: number;
    fcmFailure?: number;
    sentUsers?: number;
  };
};

type CampaignRecipient = {
  id: string;
  uid?: string;
  displayName?: string;
  email?: string;
  status?: string;
  sentAt?: string;
  receivedAt?: string;
  openedAt?: string;
  tokenCount?: number;
};

type TargetMode = "user" | "users" | "team" | "all";
type Tab = "send" | "campaigns";

const TEMPLATES = [
  {
    id: "welcome",
    title: "Sunshine Destek",
    body: "Merhaba! Size nasıl yardımcı olabiliriz?",
  },
  {
    id: "maintenance",
    title: "Bakım bildirimi",
    body: "Takımınız geçici olarak bakıma alındı. Detay için uygulamadan destek yazabilirsiniz.",
  },
  {
    id: "backup",
    title: "Yedekleme hatırlatması",
    body: "Verilerinizi güvende tutmak için uygulamadan yedek almayı unutmayın.",
  },
  {
    id: "resolved",
    title: "Sorun çözüldü",
    body: "Bildirdiğiniz konu çözüldü. İyi çalışmalar!",
  },
  {
    id: "july15",
    title: "15 Temmuz Demokrasi ve Millî Birlik Günü",
    body:
      "Bugün, demokrasimiz için canlarını feda eden şehitlerimizi saygı ve rahmetle anıyoruz. Milletçe birliğimizi koruyor, demokrasi zaferimizi hatırlıyoruz.",
    type: "commemorate" as const,
  },
];

function recipientLabel(r: Recipient) {
  return r.displayName || r.username || r.email || r.uid;
}

function fmtTime(iso?: string) {
  if (!iso) return "—";
  return iso.slice(0, 19).replace("T", " ");
}

function statusBadge(status?: string) {
  const map: Record<string, string> = {
    opened: "bg-teal-950/60 text-teal-300",
    received: "bg-sky-950/60 text-sky-300",
    sent: "bg-amber-950/50 text-amber-200",
    failed: "bg-red-950/50 text-red-300",
    no_token: "bg-slate-900 text-slate-500",
  };
  const label: Record<string, string> = {
    opened: "okundu",
    received: "alındı",
    sent: "gönderildi",
    failed: "hata",
    no_token: "token yok",
  };
  const s = status || "—";
  return (
    <span className={`rounded px-2 py-0.5 text-xs ${map[s] || "bg-slate-900 text-slate-400"}`}>
      {label[s] || s}
    </span>
  );
}

function NotificationsClient() {
  const search = useSearchParams();
  const [tab, setTab] = useState<Tab>("send");
  const [recipients, setRecipients] = useState<Recipient[]>([]);
  const [teams, setTeams] = useState<Team[]>([]);
  const [campaigns, setCampaigns] = useState<Campaign[]>([]);
  const [selectedCampaignId, setSelectedCampaignId] = useState("");
  const [campaignDetail, setCampaignDetail] = useState<{
    campaign: Campaign;
    recipients: CampaignRecipient[];
    summary: {
      sent: number;
      received: number;
      opened: number;
      failed: number;
      noToken: number;
      total: number;
    };
  } | null>(null);
  const [mode, setMode] = useState<TargetMode>(
    search.get("uid") ? "user" : "users",
  );
  const [uid, setUid] = useState(search.get("uid") || "");
  const [selected, setSelected] = useState<Set<string>>(
    () => new Set(search.get("uid") ? [search.get("uid")!] : []),
  );
  const [teamId, setTeamId] = useState("");
  const [title, setTitle] = useState("Sunshine");
  const [body, setBody] = useState("");
  const [dataType, setDataType] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [sending, setSending] = useState(false);
  const [onlyWithToken, setOnlyWithToken] = useState(false);

  const filtered = useMemo(() => {
    if (!onlyWithToken) return recipients;
    return recipients.filter((r) => r.hasToken);
  }, [recipients, onlyWithToken]);

  const pager = useClientPager(filtered, 30);

  const loadRecipients = useCallback(async () => {
    const r = await fetch("/api/notifications");
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Liste hatası");
    setRecipients(data.recipients || []);
  }, []);

  const loadCampaigns = useCallback(async () => {
    const r = await fetch("/api/notifications/campaigns");
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Kampanya hatası");
    setCampaigns(data.campaigns || []);
  }, []);

  const loadCampaignDetail = useCallback(async (id: string) => {
    const r = await fetch(`/api/notifications/campaigns/${id}`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Detay hatası");
    setCampaignDetail(data);
  }, []);

  useEffect(() => {
    Promise.all([
      loadRecipients(),
      fetch("/api/teams").then(async (r) => {
        const data = await r.json();
        if (!r.ok) throw new Error(data.error || "Takım hatası");
        setTeams(data.teams || []);
      }),
      loadCampaigns(),
    ]).catch((e) => setError(e.message));
  }, [loadRecipients, loadCampaigns]);

  useEffect(() => {
    if (!selectedCampaignId) {
      setCampaignDetail(null);
      return;
    }
    loadCampaignDetail(selectedCampaignId).catch((e) => setError(e.message));
  }, [selectedCampaignId, loadCampaignDetail]);

  function toggleUid(id: string) {
    setSelected((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }

  function selectPage() {
    setSelected((prev) => {
      const next = new Set(prev);
      for (const r of pager.pageItems) {
        if (r.hasToken) next.add(r.uid);
      }
      return next;
    });
  }

  async function send(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setInfo(null);
    setSending(true);

    const payload: Record<string, unknown> = { title, body, target: mode };
    if (mode === "user") payload.uid = uid.trim();
    if (mode === "users") payload.uids = [...selected];
    if (mode === "team") payload.teamId = teamId;
    if (dataType.trim()) payload.type = dataType.trim();

    try {
      const r = await fetch("/api/notifications", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      const data = await r.json();
      if (!r.ok) {
        setError(data.error || "Gönderilemedi");
        return;
      }
      setInfo(
        `Kampanya ${data.campaignId?.slice(0, 8)}… → ${data.sentUsers}/${data.requestedUsers} kişi, token ${data.tokens}, FCM OK ${data.successCount}, hata ${data.failureCount}`,
      );
      setBody("");
      setDataType("");
      await Promise.all([loadRecipients(), loadCampaigns()]);
      if (data.campaignId) {
        setTab("campaigns");
        setSelectedCampaignId(data.campaignId);
      }
    } finally {
      setSending(false);
    }
  }

  return (
    <div>
      <PageHeader
        title="Bildirimler"
        subtitle="Gönder · teslim · okundu analitikleri"
        actions={
          <PrimaryButton
            onClick={() =>
              downloadCsv(
                "notification-recipients.csv",
                recipients.map((r) => ({
                  uid: r.uid,
                  displayName: r.displayName,
                  email: r.email,
                  hasToken: r.hasToken,
                  totalSent: r.totalSent || 0,
                  totalOpened: r.totalOpened || 0,
                  lastTitle: r.lastTitle,
                  lastSentAt: r.lastSentAt,
                  lastOpenedAt: r.lastOpenedAt,
                  lastStatus: r.lastStatus,
                })),
              )
            }
          >
            CSV
          </PrimaryButton>
        }
      />

      <div className="mb-4 flex gap-2">
        {(
          [
            ["send", "Gönder & kişiler"],
            ["campaigns", "Kampanyalar & okundu"],
          ] as const
        ).map(([id, label]) => (
          <button
            key={id}
            type="button"
            onClick={() => setTab(id)}
            className={`rounded-lg px-3 py-2 text-sm ${
              tab === id
                ? "bg-teal-700 text-white"
                : "border border-slate-700 text-slate-300 hover:bg-slate-900"
            }`}
          >
            {label}
          </button>
        ))}
      </div>

      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      {info && <div className="mb-3 text-sm text-teal-300">{info}</div>}

      {tab === "send" && (
        <>
          <div className="mb-4 flex flex-wrap gap-2">
            {TEMPLATES.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => {
                  setTitle(t.title);
                  setBody(t.body);
                  setDataType("type" in t && t.type ? t.type : "");
                  if (t.id === "july15") setMode("all");
                }}
                className={`rounded-lg border px-3 py-2 text-xs hover:bg-slate-900 ${
                  t.id === "july15"
                    ? "border-red-900/60 text-red-200/90"
                    : "border-slate-700 text-slate-300"
                }`}
              >
                {t.id === "july15" ? "15 Temmuz anma" : `Şablon: ${t.id}`}
              </button>
            ))}
          </div>

          <div className="grid gap-4 lg:grid-cols-[380px_1fr]">
            <Card>
              <h2 className="mb-3 font-medium">Toplu bildirim gönder</h2>
              <form onSubmit={send} className="space-y-3">
                <label className="block text-sm">
                  Hedef
                  <select
                    value={mode}
                    onChange={(e) => setMode(e.target.value as TargetMode)}
                    className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  >
                    <option value="user">Tek kullanıcı (UID)</option>
                    <option value="users">Seçili kişiler</option>
                    <option value="team">Takım</option>
                    <option value="all">Tokenı olan tüm kullanıcılar</option>
                  </select>
                </label>

                {mode === "user" && (
                  <label className="block text-sm">
                    UID
                    <input
                      required
                      value={uid}
                      onChange={(e) => setUid(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 font-mono text-xs"
                    />
                  </label>
                )}

                {mode === "users" && (
                  <div className="rounded-lg border border-slate-700 bg-slate-950/40 p-3 text-sm">
                    <div className="mb-2 flex items-center justify-between gap-2">
                      <span className="text-slate-300">
                        Seçili: <strong>{selected.size}</strong>
                      </span>
                      <div className="flex gap-2">
                        <button
                          type="button"
                          onClick={selectPage}
                          className="text-xs text-teal-300 hover:underline"
                        >
                          Sayfadaki tokenlıları seç
                        </button>
                        <button
                          type="button"
                          onClick={() => setSelected(new Set())}
                          className="text-xs text-slate-400 hover:underline"
                        >
                          Temizle
                        </button>
                      </div>
                    </div>
                  </div>
                )}

                {mode === "team" && (
                  <label className="block text-sm">
                    Takım
                    <select
                      required
                      value={teamId}
                      onChange={(e) => setTeamId(e.target.value)}
                      className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                    >
                      <option value="">Takım seçin…</option>
                      {teams.map((t) => (
                        <option key={t.id} value={t.id}>
                          {t.name || t.id} ({t.memberCount ?? 0} üye)
                        </option>
                      ))}
                    </select>
                  </label>
                )}

                <label className="block text-sm">
                  Başlık
                  <input
                    value={title}
                    onChange={(e) => setTitle(e.target.value)}
                    className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  />
                </label>
                <label className="block text-sm">
                  Mesaj
                  <textarea
                    required
                    value={body}
                    onChange={(e) => setBody(e.target.value)}
                    className="mt-1 min-h-24 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  />
                </label>
                {dataType === "commemorate" && (
                  <p className="rounded-lg border border-red-900/40 bg-red-950/30 px-3 py-2 text-xs text-red-200/90">
                    FCM type: <code className="font-mono">commemorate</code> —
                    tıklanınca uygulama anma ekranını açar.
                  </p>
                )}
                <PrimaryButton type="submit" disabled={sending}>
                  {sending ? "Gönderiliyor…" : "Gönder + takip başlat"}
                </PrimaryButton>
              </form>
            </Card>

            <div>
              <div className="mb-2 flex items-center justify-between gap-2">
                <p className="text-sm text-slate-400">
                  {filtered.length} kullanıcı
                </p>
                <label className="flex items-center gap-2 text-xs text-slate-400">
                  <input
                    type="checkbox"
                    checked={onlyWithToken}
                    onChange={(e) => {
                      setOnlyWithToken(e.target.checked);
                      pager.setPage(1);
                    }}
                  />
                  Sadece tokenı olanlar
                </label>
              </div>
              <Table
                headers={[
                  "",
                  "İsim",
                  "Token",
                  "Gönderilen",
                  "Okunan",
                  "Son bildirim",
                  "Durum",
                ]}
              >
                {pager.pageItems.map((r) => {
                  const unopened =
                    (r.totalSent || 0) > 0 &&
                    !r.lastOpenedAt &&
                    r.lastStatus === "sent";
                  return (
                    <tr key={r.uid} className="hover:bg-slate-900/40">
                      <td className="px-3 py-2">
                        <input
                          type="checkbox"
                          checked={selected.has(r.uid)}
                          disabled={!r.hasToken}
                          onChange={() => toggleUid(r.uid)}
                        />
                      </td>
                      <td className="px-3 py-2">
                        <div className="text-sm font-medium text-teal-300">
                          {recipientLabel(r)}
                        </div>
                        <div className="text-xs text-slate-500">
                          {r.email || r.uid.slice(0, 12)}
                        </div>
                      </td>
                      <td className="px-3 py-2">
                        {r.hasToken ? (
                          <span className="rounded bg-teal-950/50 px-2 py-0.5 text-xs text-teal-300">
                            var · {r.devices.length}
                          </span>
                        ) : (
                          <span className="rounded bg-slate-900 px-2 py-0.5 text-xs text-slate-500">
                            yok
                          </span>
                        )}
                      </td>
                      <td className="px-3 py-2 text-sm">{r.totalSent || 0}</td>
                      <td className="px-3 py-2 text-sm">{r.totalOpened || 0}</td>
                      <td className="px-3 py-2 text-xs text-slate-400">
                        <div className="max-w-[180px] truncate text-slate-200">
                          {r.lastTitle || "—"}
                        </div>
                        <div>{fmtTime(r.lastSentAt)}</div>
                      </td>
                      <td className="px-3 py-2 text-xs">
                        {unopened ? (
                          <span className="rounded bg-amber-950/50 px-2 py-0.5 text-amber-200">
                            gönderildi · tıklamadı
                          </span>
                        ) : (
                          statusBadge(r.lastStatus)
                        )}
                      </td>
                    </tr>
                  );
                })}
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
                  {pager.page}/{pager.totalPages}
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
          </div>
        </>
      )}

      {tab === "campaigns" && (
        <div className="grid gap-4 lg:grid-cols-[1fr_1.1fr]">
          <Card>
            <div className="mb-3 flex items-center justify-between">
              <h2 className="font-medium">Son kampanyalar</h2>
              <button
                type="button"
                onClick={() => loadCampaigns().catch((e) => setError(e.message))}
                className="text-xs text-teal-300 hover:underline"
              >
                Yenile
              </button>
            </div>
            <Table headers={["Zaman", "Başlık", "Hedef", "FCM"]}>
              {campaigns.map((c) => (
                <tr
                  key={c.id}
                  className={`cursor-pointer hover:bg-slate-900/60 ${
                    selectedCampaignId === c.id ? "bg-teal-950/30" : ""
                  }`}
                  onClick={() => setSelectedCampaignId(c.id)}
                >
                  <td className="px-3 py-2 text-xs text-slate-400">
                    {fmtTime(c.createdAt)}
                  </td>
                  <td className="px-3 py-2 text-sm">
                    <div className="font-medium text-slate-100">{c.title}</div>
                    <div className="max-w-[220px] truncate text-xs text-slate-500">
                      {c.body}
                    </div>
                  </td>
                  <td className="px-3 py-2 text-xs text-slate-400">
                    {c.targetLabel || c.target}
                  </td>
                  <td className="px-3 py-2 text-xs">
                    OK {c.stats?.fcmSuccess ?? 0} / hata {c.stats?.fcmFailure ?? 0}
                  </td>
                </tr>
              ))}
            </Table>
          </Card>

          <Card>
            {!campaignDetail && (
              <div className="text-sm text-slate-500">
                Soldan bir kampanya seçin — kime gitti, kim okudu görünür.
              </div>
            )}
            {campaignDetail && (
              <div className="space-y-4">
                <div>
                  <h2 className="text-lg font-semibold text-slate-100">
                    {campaignDetail.campaign.title}
                  </h2>
                  <p className="mt-1 whitespace-pre-wrap text-sm text-slate-300">
                    {campaignDetail.campaign.body}
                  </p>
                  <p className="mt-2 text-xs text-slate-500">
                    {fmtTime(campaignDetail.campaign.createdAt)} ·{" "}
                    {campaignDetail.campaign.actorEmail || "admin"}
                  </p>
                </div>

                <div className="grid grid-cols-2 gap-2 sm:grid-cols-5">
                  {(
                    [
                      ["Toplam", campaignDetail.summary.total],
                      ["Gönderildi", campaignDetail.summary.sent],
                      ["Alındı", campaignDetail.summary.received],
                      ["Okundu", campaignDetail.summary.opened],
                      ["Token yok", campaignDetail.summary.noToken],
                    ] as const
                  ).map(([label, value]) => (
                    <div
                      key={label}
                      className="rounded-lg border border-slate-800 bg-slate-950/50 px-3 py-2"
                    >
                      <div className="text-[10px] uppercase tracking-wide text-slate-500">
                        {label}
                      </div>
                      <div className="text-xl font-semibold text-teal-300">
                        {value}
                      </div>
                    </div>
                  ))}
                </div>

                <Table headers={["Kullanıcı", "Durum", "Gönderildi", "Alındı", "Okundu"]}>
                  {campaignDetail.recipients.map((r) => (
                    <tr key={r.id}>
                      <td className="px-3 py-2 text-sm">
                        <div className="text-slate-100">
                          {r.displayName || r.email || r.uid}
                        </div>
                        <div className="text-xs text-slate-500">{r.email}</div>
                      </td>
                      <td className="px-3 py-2">{statusBadge(r.status)}</td>
                      <td className="px-3 py-2 text-xs text-slate-400">
                        {fmtTime(r.sentAt)}
                      </td>
                      <td className="px-3 py-2 text-xs text-slate-400">
                        {fmtTime(r.receivedAt)}
                      </td>
                      <td className="px-3 py-2 text-xs text-slate-400">
                        {fmtTime(r.openedAt)}
                      </td>
                    </tr>
                  ))}
                </Table>
              </div>
            )}
          </Card>
        </div>
      )}
    </div>
  );
}

export default function NotificationsPage() {
  return (
    <Suspense fallback={<div className="text-slate-400">Yükleniyor...</div>}>
      <NotificationsClient />
    </Suspense>
  );
}
