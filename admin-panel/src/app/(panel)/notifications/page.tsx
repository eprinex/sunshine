"use client";

import { FormEvent, Suspense, useEffect, useState } from "react";
import { useSearchParams } from "next/navigation";
import { Card, PageHeader, PrimaryButton, Table } from "@/components/ui";
import { downloadCsv, useClientPager } from "@/lib/client-utils";

type Token = {
  id: string;
  token?: string;
  platform?: string;
  updatedAt?: string;
};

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
    id: "resolved",
    title: "Sorun çözüldü",
    body: "Bildirdiğiniz konu çözüldü. İyi çalışmalar!",
  },
];

function NotificationsClient() {
  const search = useSearchParams();
  const [tokens, setTokens] = useState<Token[]>([]);
  const [uid, setUid] = useState(search.get("uid") || "");
  const [title, setTitle] = useState("Destek");
  const [body, setBody] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const pager = useClientPager(tokens, 30);

  useEffect(() => {
    fetch("/api/notifications")
      .then(async (r) => {
        const data = await r.json();
        if (!r.ok) throw new Error(data.error || "Hata");
        setTokens(data.tokens);
      })
      .catch((e) => setError(e.message));
  }, []);

  async function send(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setInfo(null);
    const r = await fetch("/api/notifications", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ uid, title, body }),
    });
    const data = await r.json();
    if (!r.ok) {
      setError(data.error || "Gönderilemedi");
      return;
    }
    setInfo(`Gönderildi: ${data.messageId}`);
    setBody("");
  }

  return (
    <div>
      <PageHeader
        title="Bildirimler"
        subtitle="Şablonlar + FCM token sağlığı"
        actions={
          <PrimaryButton
            onClick={() =>
              downloadCsv("fcm-tokens.csv", tokens as Array<Record<string, unknown>>)
            }
          >
            CSV
          </PrimaryButton>
        }
      />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      {info && <div className="mb-3 text-sm text-teal-300">{info}</div>}

      <div className="mb-4 flex flex-wrap gap-2">
        {TEMPLATES.map((t) => (
          <button
            key={t.id}
            type="button"
            onClick={() => {
              setTitle(t.title);
              setBody(t.body);
            }}
            className="rounded-lg border border-slate-700 px-3 py-2 text-xs text-slate-300 hover:bg-slate-900"
          >
            Şablon: {t.id}
          </button>
        ))}
      </div>

      <div className="grid gap-4 lg:grid-cols-[360px_1fr]">
        <Card>
          <h2 className="mb-3 font-medium">Destek bildirimi gönder</h2>
          <form onSubmit={send} className="space-y-3">
            <label className="block text-sm">
              UID
              <input
                required
                value={uid}
                onChange={(e) => setUid(e.target.value)}
                className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
              />
            </label>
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
            <PrimaryButton type="submit">Gönder</PrimaryButton>
          </form>
        </Card>

        <div>
          <Table headers={["UID", "Platform", "Token", "Updated"]}>
            {pager.pageItems.map((t) => (
              <tr key={t.id}>
                <td className="px-3 py-2 font-mono text-xs">
                  <button
                    type="button"
                    className="text-teal-300 hover:underline"
                    onClick={() => setUid(t.id)}
                  >
                    {t.id}
                  </button>
                </td>
                <td className="px-3 py-2">{t.platform || "—"}</td>
                <td className="px-3 py-2 font-mono text-xs text-slate-500">
                  {String(t.token || "").slice(0, 28)}…
                </td>
                <td className="px-3 py-2 text-xs text-slate-400">
                  {t.updatedAt || "—"}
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
