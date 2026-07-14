"use client";

import { FormEvent, useEffect, useState } from "react";
import { useParams } from "next/navigation";
import Link from "next/link";
import { Card, DangerButton, PageHeader, PrimaryButton, Table } from "@/components/ui";

type UserDetail = {
  user: {
    id: string;
    displayName?: string;
    username?: string;
    email?: string;
    adminNotes?: string;
  };
  auth: {
    email?: string | null;
    disabled?: boolean;
    creationTime?: string | null;
    lastSignInTime?: string | null;
    customClaims?: Record<string, unknown>;
  } | null;
  fcmToken: { token?: string; platform?: string } | null;
  backup: Record<string, unknown> | null;
  teams: Array<{
    id: string;
    name: string;
    role: string;
    active: boolean;
    memberCount: number;
  }>;
  foldersByTeam: Array<{
    teamId: string;
    teamName: string;
    folders: Array<Record<string, unknown>>;
  }>;
  conversations: Array<Record<string, unknown>>;
  timeline: Array<{ at: string; label: string; detail?: string }>;
  notifications?: Array<{
    campaignId: string;
    title: string;
    body: string;
    target?: string;
    targetLabel?: string;
    campaignCreatedAt?: string | null;
    status: string;
    sentAt?: string | null;
    receivedAt?: string | null;
    openedAt?: string | null;
    openedFrom?: string | null;
  }>;
  notificationStats?: Record<string, unknown> | null;
};

export default function UserDetailPage() {
  const params = useParams<{ uid: string }>();
  const uid = params.uid;
  const [data, setData] = useState<UserDetail | null>(null);
  const [displayName, setDisplayName] = useState("");
  const [username, setUsername] = useState("");
  const [adminNotes, setAdminNotes] = useState("");
  const [addTeamId, setAddTeamId] = useState("");
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [tab, setTab] = useState<
    "profile" | "teams" | "folders" | "chat" | "timeline" | "notifications"
  >("profile");

  async function load() {
    const r = await fetch(`/api/users/${uid}`);
    const json = await r.json();
    if (!r.ok) throw new Error(json.error || "Hata");
    setData(json);
    setDisplayName(json.user.displayName || "");
    setUsername(json.user.username || "");
    setAdminNotes(json.user.adminNotes || "");
  }

  useEffect(() => {
    void load().catch((e) => setError(e.message));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [uid]);

  async function onSave(e: FormEvent) {
    e.preventDefault();
    setMessage(null);
    setError(null);
    const r = await fetch(`/api/users/${uid}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ displayName, username, adminNotes }),
    });
    const json = await r.json();
    if (!r.ok) {
      setError(json.error || "Kayıt başarısız");
      return;
    }
    setMessage("Kaydedildi");
    await load();
  }

  async function toggleDisabled() {
    const next = !data?.auth?.disabled;
    if (!confirm(next ? "Hesabı kilitle?" : "Hesabı aç?")) return;
    const r = await fetch(`/api/users/${uid}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ disabled: next }),
    });
    const json = await r.json();
    if (!r.ok) return setError(json.error);
    setMessage(next ? "Hesap kilitlendi" : "Hesap açıldı");
    await load();
  }

  async function addToTeam(e: FormEvent) {
    e.preventDefault();
    const r = await fetch(`/api/teams/${addTeamId}/members`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        uid,
        displayName: displayName || data?.user.displayName || "Üye",
        role: "member",
      }),
    });
    const json = await r.json();
    if (!r.ok) return setError(json.error);
    setMessage("Takıma eklendi");
    setAddTeamId("");
    await load();
  }

  if (!data && !error) {
    return <div className="text-slate-400">Yükleniyor...</div>;
  }

  const backupTs = data?.backup
    ? String(data.backup.timestamp || data.backup.updatedAt || "—")
    : "yok";

  const tabs = [
    { id: "profile" as const, label: "Profil" },
    { id: "notifications" as const, label: `Bildirimler (${data?.notifications?.length ?? 0})` },
    { id: "timeline" as const, label: "Zaman çizelgesi" },
    { id: "teams" as const, label: `Takımlar (${data?.teams?.length ?? 0})` },
    { id: "folders" as const, label: "Klasörler" },
    { id: "chat" as const, label: "Sohbetler" },
  ];

  return (
    <div>
      <PageHeader
        title={data?.user.displayName || uid}
        subtitle="Kullanıcı 360°"
        actions={
          <Link href="/users" className="text-sm text-teal-300 hover:underline">
            ← Kullanıcılar
          </Link>
        }
      />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      {message && <div className="mb-3 text-sm text-teal-300">{message}</div>}

      <div className="mb-4 flex flex-wrap gap-2">
        {tabs.map((t) => (
          <button
            key={t.id}
            type="button"
            onClick={() => setTab(t.id)}
            className={`rounded-lg px-3 py-2 text-sm ${
              tab === t.id
                ? "bg-teal-600 text-white"
                : "border border-slate-700 text-slate-300 hover:bg-slate-900"
            }`}
          >
            {t.label}
          </button>
        ))}
      </div>

      {tab === "profile" && (
        <div className="grid gap-4 lg:grid-cols-2">
          <Card>
            <h2 className="mb-3 font-medium">Profil düzenle</h2>
            <form onSubmit={onSave} className="space-y-3">
              <label className="block text-sm text-slate-300">
                Display name
                <input
                  className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  value={displayName}
                  onChange={(e) => setDisplayName(e.target.value)}
                />
              </label>
              <label className="block text-sm text-slate-300">
                Username
                <input
                  className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  value={username}
                  onChange={(e) => setUsername(e.target.value)}
                />
              </label>
              <label className="block text-sm text-slate-300">
                Admin notları
                <textarea
                  className="mt-1 min-h-24 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
                  value={adminNotes}
                  onChange={(e) => setAdminNotes(e.target.value)}
                />
              </label>
              <PrimaryButton type="submit">Kaydet</PrimaryButton>
            </form>
          </Card>

          <Card>
            <h2 className="mb-3 font-medium">Auth / durum</h2>
            <dl className="space-y-2 text-sm text-slate-300">
              <div>UID: <span className="font-mono text-xs">{uid}</span></div>
              <div>E-posta: {data?.user.email || data?.auth?.email || "—"}</div>
              <div>
                Disabled:{" "}
                <span className={data?.auth?.disabled ? "text-red-300" : "text-teal-300"}>
                  {String(data?.auth?.disabled ?? "—")}
                </span>
              </div>
              <div>Oluşturma: {data?.auth?.creationTime || "—"}</div>
              <div>Son giriş: {data?.auth?.lastSignInTime || "—"}</div>
              <div>Yedek tarihi: {backupTs}</div>
            </dl>
            <div className="mt-4 flex flex-wrap gap-2">
              <DangerButton onClick={toggleDisabled}>
                {data?.auth?.disabled ? "Hesabı aç" : "Hesabı kilitle"}
              </DangerButton>
              <DangerButton
                onClick={() => {
                  window.location.href = `/notifications?uid=${uid}`;
                }}
              >
                Bildirim gönder
              </DangerButton>
            </div>
            <form onSubmit={addToTeam} className="mt-4 space-y-2 border-t border-slate-800 pt-4">
              <div className="text-sm font-medium">Takıma ekle</div>
              <input
                required
                placeholder="Team ID"
                value={addTeamId}
                onChange={(e) => setAddTeamId(e.target.value)}
                className="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
              />
              <PrimaryButton type="submit">Üye olarak ekle</PrimaryButton>
            </form>
          </Card>
        </div>
      )}

      {tab === "notifications" && (
        <div className="space-y-4">
          <Card>
            <h2 className="mb-2 font-medium">Özet</h2>
            <dl className="grid gap-2 text-sm text-slate-300 sm:grid-cols-3">
              <div>
                Gönderilen (kayıt):{" "}
                <span className="text-white">
                  {data?.notifications?.length ?? 0}
                </span>
              </div>
              <div>
                Alındı (istatistik):{" "}
                <span className="text-sky-300">
                  {String(data?.notificationStats?.totalReceived ?? "—")}
                </span>
              </div>
              <div>
                Okundu (istatistik):{" "}
                <span className="text-teal-300">
                  {String(data?.notificationStats?.totalOpened ?? "—")}
                </span>
              </div>
            </dl>
          </Card>
          <Table
            headers={[
              "Başlık",
              "Durum",
              "Gönderildi",
              "Alındı",
              "Okundu",
              "Kaynak",
            ]}
          >
            {(data?.notifications || []).map((n) => {
              const statusClass =
                n.status === "opened"
                  ? "text-teal-300"
                  : n.status === "received"
                    ? "text-sky-300"
                    : n.status === "sent"
                      ? "text-amber-300"
                      : n.status === "failed" || n.status === "no_token"
                        ? "text-red-300"
                        : "text-slate-400";
              const statusLabel =
                n.status === "opened"
                  ? "okundu"
                  : n.status === "received"
                    ? "alındı"
                    : n.status === "sent"
                      ? "gönderildi"
                      : n.status === "no_token"
                        ? "token yok"
                        : n.status === "failed"
                          ? "hata"
                          : n.status;
              return (
                <tr key={n.campaignId}>
                  <td className="max-w-xs px-3 py-2">
                    <div className="font-medium text-slate-100">{n.title}</div>
                    <div className="truncate text-xs text-slate-500">
                      {n.body}
                    </div>
                  </td>
                  <td className={`px-3 py-2 text-sm ${statusClass}`}>
                    {statusLabel}
                  </td>
                  <td className="px-3 py-2 text-xs text-slate-400">
                    {n.sentAt
                      ? new Date(n.sentAt).toLocaleString("tr-TR")
                      : "—"}
                  </td>
                  <td className="px-3 py-2 text-xs text-slate-400">
                    {n.receivedAt
                      ? new Date(n.receivedAt).toLocaleString("tr-TR")
                      : "—"}
                  </td>
                  <td className="px-3 py-2 text-xs text-slate-400">
                    {n.openedAt
                      ? new Date(n.openedAt).toLocaleString("tr-TR")
                      : "—"}
                  </td>
                  <td className="px-3 py-2 text-xs text-slate-500">
                    {n.openedFrom || "—"}
                  </td>
                </tr>
              );
            })}
          </Table>
          {!data?.notifications?.length && (
            <div className="text-sm text-slate-500">
              Bu kullanıcıya kayıtlı kampanya bildirimi yok.
            </div>
          )}
        </div>
      )}

      {tab === "timeline" && (
        <Card>
          <ul className="space-y-3 text-sm">
            {(data?.timeline || []).map((item, i) => (
              <li key={`${item.at}-${i}`} className="border-b border-slate-800 pb-2">
                <div className="text-xs text-slate-500">
                  {item.at ? new Date(item.at).toLocaleString("tr-TR") : "—"}
                </div>
                <div className="text-teal-300">{item.label}</div>
                {item.detail && <div className="text-slate-400">{item.detail}</div>}
              </li>
            ))}
            {!data?.timeline?.length && (
              <li className="text-slate-500">Kayıt yok</li>
            )}
          </ul>
        </Card>
      )}

      {tab === "teams" && (
        <Table headers={["Takım", "Rol", "Durum", "Üye", "Git"]}>
          {(data?.teams || []).map((t) => (
            <tr key={t.id}>
              <td className="px-3 py-2">{t.name}</td>
              <td className="px-3 py-2">{t.role}</td>
              <td className="px-3 py-2">
                {t.active ? (
                  <span className="text-teal-300">aktif</span>
                ) : (
                  <span className="text-red-300">pasif</span>
                )}
              </td>
              <td className="px-3 py-2">{t.memberCount}</td>
              <td className="px-3 py-2">
                <Link className="text-teal-300 hover:underline" href={`/teams/${t.id}`}>
                  Aç
                </Link>
              </td>
            </tr>
          ))}
        </Table>
      )}

      {tab === "folders" && (
        <div className="space-y-4">
          {(data?.foldersByTeam || []).map((block) => (
            <Card key={block.teamId}>
              <h3 className="mb-2 font-medium">{String(block.teamName)}</h3>
              <ul className="space-y-1 text-sm text-slate-300">
                {block.folders.map((f) => (
                  <li key={String(f.id)}>
                    <span className="text-slate-500">{String(f.type || "item")} · </span>
                    {String(f.name || f.id)}
                  </li>
                ))}
                {!block.folders.length && (
                  <li className="text-slate-500">Klasör yok</li>
                )}
              </ul>
            </Card>
          ))}
        </div>
      )}

      {tab === "chat" && (
        <div className="space-y-4">
          {(data?.conversations || []).map((c, idx) => (
            <Card key={`${c.teamId}-${c.kind}-${c.conversationId || idx}`}>
              <h3 className="mb-2 font-medium">
                {String(c.teamName)} · {String(c.kind)}
              </h3>
              {Array.isArray(c.recent) ? (
                <ul className="max-h-48 space-y-1 overflow-auto text-sm">
                  {(c.recent as Array<Record<string, unknown>>).map((m) => (
                    <li key={String(m.id)} className="text-slate-300">
                      <span className="text-teal-300">{String(m.senderName || "?")}: </span>
                      {String(m.text || "")}
                    </li>
                  ))}
                </ul>
              ) : (
                <pre className="max-h-40 overflow-auto text-xs text-slate-400">
                  {JSON.stringify(c, null, 2)}
                </pre>
              )}
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}
