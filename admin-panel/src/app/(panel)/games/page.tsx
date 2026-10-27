"use client";

import { useCallback, useEffect, useState } from "react";
import { Card, DangerButton, PageHeader, PrimaryButton, StatCard } from "@/components/ui";

type Room = Record<string, unknown>;
type Row = Record<string, unknown>;

const STATUS: Record<string, string> = {
  lobby: "Lobi",
  playing: "Oyunda",
  roundEnd: "Tur sonu",
  finished: "Bitti",
};

export default function GamesPage() {
  const [rooms, setRooms] = useState<Room[]>([]);
  const [invites, setInvites] = useState<Row[]>([]);
  const [scores, setScores] = useState<Row[]>([]);
  const [month, setMonth] = useState("");
  const [live, setLive] = useState(0);
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState<string | null>(null);

  const load = useCallback(() => {
    fetch("/api/games")
      .then(async (r) => {
        const data = await r.json();
        if (!r.ok) throw new Error(data.error || "Hata");
        setRooms(data.rooms || []);
        setInvites(data.invites || []);
        setScores(data.scores || []);
        setMonth(data.month || "");
        setLive(data.live || 0);
        setError(null);
      })
      .catch((e) => setError(e.message));
  }, []);

  useEffect(() => {
    load();
  }, [load]);

  async function act(action: string, payload: Record<string, string>, label: string) {
    if (!confirm(label)) return;
    setBusy(action + (payload.roomId || payload.inviteId || payload.uid || ""));
    setError(null);
    try {
      const res = await fetch("/api/games", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action, ...payload }),
      });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || "İşlem olmadı");
      load();
    } catch (e) {
      setError(e instanceof Error ? e.message : "İşlem olmadı");
    } finally {
      setBusy(null);
    }
  }

  return (
    <div>
      <PageHeader
        title="Oyunlar"
        subtitle="Çiz ve Tahmin odaları burada kapanır. Hafıza ve sayı bulmacası telefonda kalır, sunucuda odası yoktur."
      />
      {error && (
        <div className="mb-4 rounded-xl border border-red-900/70 bg-red-950/40 px-3 py-2 text-sm text-red-200">
          {error}
        </div>
      )}
      <div className="grid gap-4 sm:grid-cols-3">
        <StatCard label="Açık oda" value={live} />
        <StatCard label="Kayıtlı oda" value={rooms.length} />
        <StatCard label={`${month || "Bu ay"} skor`} value={scores.length} />
      </div>

      <Card className="mt-6">
        <h2 className="mb-3 font-medium">Odalar</h2>
        <p className="mb-4 text-sm text-slate-400">
          Takılı kalan oyunu bitirmek telefonda skor ekranına geçirir. Silmek odayı ve çizimi kaldırır.
        </p>
        <div className="space-y-3">
          {rooms.map((room) => {
            const id = String(room.id || room.roomId || "");
            const status = String(room.status || "");
            return (
              <div
                key={id}
                className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-white/10 px-3 py-3"
              >
                <div>
                  <div className="font-medium text-white">{id}</div>
                  <div className="text-xs text-slate-400">
                    {STATUS[status] || status || "—"} · {String(room.playerCount ?? "—")} oyuncu ·{" "}
                    {String(room.category || "genel")}
                  </div>
                </div>
                <div className="flex gap-2">
                  {status !== "finished" && (
                    <PrimaryButton
                      disabled={busy !== null}
                      onClick={() => act("finish", { roomId: id }, `${id} odası bitirilsin mi?`)}
                    >
                      Bitir
                    </PrimaryButton>
                  )}
                  <DangerButton
                    disabled={busy !== null}
                    onClick={() => act("delete", { roomId: id }, `${id} odası silinsin mi?`)}
                  >
                    Sil
                  </DangerButton>
                </div>
              </div>
            );
          })}
          {!rooms.length && <p className="text-sm text-slate-500">Oda yok.</p>}
        </div>
      </Card>

      <div className="mt-4 grid gap-4 lg:grid-cols-2">
        <Card>
          <h2 className="mb-3 font-medium">Davetler</h2>
          <ul className="space-y-2 text-sm">
            {invites.map((inv) => {
              const id = String(inv.id);
              return (
                <li key={id} className="flex items-center justify-between gap-3">
                  <span className="text-slate-300">
                    Oda {String(inv.roomId || "—")}
                  </span>
                  <DangerButton
                    disabled={busy !== null}
                    onClick={() => act("cancelInvite", { inviteId: id }, "Davet silinsin mi?")}
                  >
                    İptal
                  </DangerButton>
                </li>
              );
            })}
            {!invites.length && <li className="text-slate-500">Davet yok.</li>}
          </ul>
        </Card>
        <Card>
          <h2 className="mb-3 font-medium">Bu ayın skorları</h2>
          <ul className="space-y-2 text-sm">
            {scores.map((row) => {
              const uid = String(row.id);
              return (
                <li key={uid} className="flex items-center justify-between gap-3">
                  <span>
                    {String(row.displayName || uid)}{" "}
                    <span className="text-slate-500">{String(row.score ?? 0)}</span>
                  </span>
                  <DangerButton
                    disabled={busy !== null}
                    onClick={() =>
                      act("clearScore", { uid }, "Bu ayki skor silinsin mi?")
                    }
                  >
                    Sıfırla
                  </DangerButton>
                </li>
              );
            })}
            {!scores.length && <li className="text-slate-500">Skor yok.</li>}
          </ul>
        </Card>
      </div>
    </div>
  );
}
