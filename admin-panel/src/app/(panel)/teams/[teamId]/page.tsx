"use client";

import { FormEvent, useCallback, useEffect, useMemo, useState } from "react";
import Link from "next/link";
import { useParams } from "next/navigation";
import {
  Card,
  DangerButton,
  PageHeader,
  PrimaryButton,
  Table,
} from "@/components/ui";

type Member = {
  uid: string;
  displayName?: string;
  photoUrl?: string;
  role?: string;
};

type Folder = {
  id: string;
  name?: string;
  type?: string;
  parentId?: string | null;
  note?: string;
};

type Project = {
  id: string;
  name?: string;
  type?: string;
  annotationsCount?: number;
};

type Message = {
  id: string;
  senderName?: string;
  text?: string;
  type?: string;
  isAdminSupport?: boolean;
  createdAt?: string;
};

export default function TeamDetailPage() {
  const params = useParams<{ teamId: string }>();
  const teamId = params.teamId;

  const [teamName, setTeamName] = useState("");
  const [editName, setEditName] = useState("");
  const [teamActive, setTeamActive] = useState(true);
  const [maintenanceNote, setMaintenanceNote] = useState("");
  const [members, setMembers] = useState<Member[]>([]);
  const [folders, setFolders] = useState<Folder[]>([]);
  const [projects, setProjects] = useState<Project[]>([]);
  const [messages, setMessages] = useState<Message[]>([]);
  const [dms, setDms] = useState<{ conversations: unknown[]; requests: unknown[] }>({
    conversations: [],
    requests: [],
  });
  const [chatText, setChatText] = useState("");
  const [newMemberUid, setNewMemberUid] = useState("");
  const [newMemberName, setNewMemberName] = useState("");
  const [newMemberRole, setNewMemberRole] = useState("member");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(null);
  const [tab, setTab] = useState<"members" | "folders" | "chat" | "dms">("members");

  const loadTeam = useCallback(async () => {
    const r = await fetch(`/api/teams/${teamId}`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Takım yüklenemedi");
    const membersMap = (data.team.members || {}) as Record<string, Member>;
    setTeamName(data.team.name || "");
    setEditName(data.team.name || "");
    setTeamActive(data.team.active !== false);
    setMaintenanceNote(data.team.maintenanceNote || "");
    setMembers(
      Object.entries(membersMap).map(([uid, m]) => ({
        uid,
        displayName: m.displayName,
        photoUrl: m.photoUrl,
        role: m.role,
      })),
    );
  }, [teamId]);

  const loadFolders = useCallback(async () => {
    const r = await fetch(`/api/teams/${teamId}/folders`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Klasörler yüklenemedi");
    setFolders(data.folders);
    setProjects(data.projects);
  }, [teamId]);

  const loadChat = useCallback(async () => {
    const r = await fetch(`/api/teams/${teamId}/chat`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "Sohbet yüklenemedi");
    setMessages(data.messages);
  }, [teamId]);

  const loadDms = useCallback(async () => {
    const r = await fetch(`/api/teams/${teamId}/dms`);
    const data = await r.json();
    if (!r.ok) throw new Error(data.error || "DM yüklenemedi");
    setDms({ conversations: data.conversations, requests: data.requests });
  }, [teamId]);

  useEffect(() => {
    Promise.all([loadTeam(), loadFolders(), loadChat(), loadDms()]).catch((e) =>
      setError(e.message),
    );
    const id = setInterval(() => {
      if (tab === "chat") loadChat().catch(() => undefined);
    }, 5000);
    return () => clearInterval(id);
  }, [loadTeam, loadFolders, loadChat, loadDms, tab]);

  const folderTree = useMemo(() => {
    const byParent = new Map<string | null, Folder[]>();
    for (const f of folders) {
      const key = (f.parentId as string | null) ?? null;
      const list = byParent.get(key) || [];
      list.push(f);
      byParent.set(key, list);
    }
    function render(parentId: string | null, depth: number): { folder: Folder; depth: number }[] {
      const list = byParent.get(parentId) || [];
      const out: { folder: Folder; depth: number }[] = [];
      for (const f of list) {
        out.push({ folder: f, depth });
        out.push(...render(f.id, depth + 1));
      }
      return out;
    }
    return render(null, 0);
  }, [folders]);

  async function saveTeamName(e: FormEvent) {
    e.preventDefault();
    const r = await fetch(`/api/teams/${teamId}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ name: editName }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setTeamName(data.team.name);
    setInfo("Takım adı güncellendi");
  }

  async function toggleActive() {
    const next = !teamActive;
    const r = await fetch(`/api/teams/${teamId}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ active: next }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setTeamActive(next);
    setInfo(next ? "Takım aktif" : "Takım pasif — üyeler erişemez");
  }

  async function deleteTeam() {
    if (!confirm("Takım silinsin mi?")) return;
    const r = await fetch(`/api/teams/${teamId}`, { method: "DELETE" });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    window.location.href = "/teams";
  }

  async function saveMaintenanceNote(e: FormEvent) {
    e.preventDefault();
    const r = await fetch(`/api/teams/${teamId}`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ maintenanceNote }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setInfo("Bakım notu kaydedildi");
  }

  async function deleteChatMessage(messageId: string) {
    if (!confirm("Mesaj silinsin mi?")) return;
    const r = await fetch(
      `/api/teams/${teamId}/chat?messageId=${encodeURIComponent(messageId)}`,
      { method: "DELETE" },
    );
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await loadChat();
  }

  async function addMember(e: FormEvent) {
    e.preventDefault();
    const r = await fetch(`/api/teams/${teamId}/members`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        uid: newMemberUid,
        displayName: newMemberName || "Üye",
        role: newMemberRole,
      }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setNewMemberUid("");
    setNewMemberName("");
    setInfo("Üye eklendi");
    await loadTeam();
  }

  async function changeRole(uid: string, role: string) {
    const r = await fetch(`/api/teams/${teamId}/members`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ uid, role }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await loadTeam();
  }

  async function removeMember(uid: string) {
    if (!confirm("Üyeyi çıkar?")) return;
    const r = await fetch(`/api/teams/${teamId}/members?uid=${uid}`, {
      method: "DELETE",
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await loadTeam();
  }

  async function renameFolder(folderId: string, name: string) {
    const r = await fetch(`/api/teams/${teamId}/folders`, {
      method: "PATCH",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ folderId, name }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await loadFolders();
  }

  async function deleteFolder(folderId: string) {
    if (!confirm("Klasör/öğe silinsin mi?")) return;
    const r = await fetch(
      `/api/teams/${teamId}/folders?folderId=${folderId}`,
      { method: "DELETE" },
    );
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await loadFolders();
  }

  async function deleteProject(projectId: string) {
    if (!confirm("Proje silinsin mi?")) return;
    const r = await fetch(
      `/api/teams/${teamId}/folders?projectId=${projectId}`,
      { method: "DELETE" },
    );
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    await loadFolders();
  }

  async function sendSupport(e: FormEvent) {
    e.preventDefault();
    const r = await fetch(`/api/teams/${teamId}/chat`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ text: chatText }),
    });
    const data = await r.json();
    if (!r.ok) return setError(data.error);
    setChatText("");
    await loadChat();
  }

  const tabs = [
    { id: "members" as const, label: "Üyeler" },
    { id: "folders" as const, label: "Klasörler / Projeler" },
    { id: "chat" as const, label: "Destek Sohbeti" },
    { id: "dms" as const, label: "DM" },
  ];

  return (
    <div>
      <PageHeader
        title={teamName || teamId}
        subtitle={`Takım ID: ${teamId}`}
        actions={
          <Link href="/teams" className="text-sm text-teal-300 hover:underline">
            ← Takımlar
          </Link>
        }
      />
      {error && <div className="mb-3 text-sm text-red-300">{error}</div>}
      {info && <div className="mb-3 text-sm text-teal-300">{info}</div>}

      <Card className="mb-4">
        <form onSubmit={saveTeamName} className="flex flex-wrap items-end gap-3">
          <label className="text-sm text-slate-300">
            Takım adı
            <input
              className="mt-1 block w-72 rounded-lg border border-slate-700 bg-slate-900 px-3 py-2"
              value={editName}
              onChange={(e) => setEditName(e.target.value)}
            />
          </label>
          <PrimaryButton type="submit">Kaydet</PrimaryButton>
          <PrimaryButton onClick={toggleActive}>
            {teamActive ? "Pasif et" : "Aktif et"}
          </PrimaryButton>
          <DangerButton onClick={deleteTeam}>Takımı sil</DangerButton>
          <span className="text-sm text-slate-400">
            Durum:{" "}
            {teamActive ? (
              <span className="text-teal-300">aktif</span>
            ) : (
              <span className="text-red-300">pasif</span>
            )}
          </span>
        </form>
        <form onSubmit={saveMaintenanceNote} className="mt-4 space-y-2 border-t border-slate-800 pt-4">
          <label className="block text-sm text-slate-300">
            Bakım / pasif notu (üyeye gösterilir)
            <textarea
              value={maintenanceNote}
              onChange={(e) => setMaintenanceNote(e.target.value)}
              className="mt-1 min-h-20 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
              placeholder="Örn: Bu takım bakımda. Destek için yazın."
            />
          </label>
          <PrimaryButton type="submit">Notu kaydet</PrimaryButton>
        </form>
      </Card>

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

      {tab === "members" && (
        <div className="space-y-4">
          <Card>
            <h2 className="mb-3 font-medium">Üye ekle</h2>
            <form onSubmit={addMember} className="flex flex-wrap gap-3">
              <input
                placeholder="UID"
                required
                value={newMemberUid}
                onChange={(e) => setNewMemberUid(e.target.value)}
                className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
              />
              <input
                placeholder="Display name"
                value={newMemberName}
                onChange={(e) => setNewMemberName(e.target.value)}
                className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
              />
              <select
                value={newMemberRole}
                onChange={(e) => setNewMemberRole(e.target.value)}
                className="rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
              >
                <option value="captain">captain</option>
                <option value="senior">senior</option>
                <option value="member">member</option>
                <option value="support">support</option>
              </select>
              <PrimaryButton type="submit">Ekle</PrimaryButton>
            </form>
          </Card>
          <Table headers={["İsim", "UID", "Rol", "İşlem"]}>
            {members.map((m) => (
              <tr key={m.uid}>
                <td className="px-3 py-2">{m.displayName || "—"}</td>
                <td className="px-3 py-2 font-mono text-xs text-slate-500">
                  {m.uid}
                </td>
                <td className="px-3 py-2">
                  <select
                    value={m.role || "member"}
                    onChange={(e) => changeRole(m.uid, e.target.value)}
                    className="rounded border border-slate-700 bg-slate-900 px-2 py-1 text-sm"
                  >
                    <option value="captain">captain</option>
                    <option value="senior">senior</option>
                    <option value="member">member</option>
                    <option value="support">support</option>
                  </select>
                </td>
                <td className="px-3 py-2">
                  <DangerButton onClick={() => removeMember(m.uid)}>Çıkar</DangerButton>
                </td>
              </tr>
            ))}
          </Table>
        </div>
      )}

      {tab === "folders" && (
        <div className="grid gap-4 lg:grid-cols-2">
          <Card>
            <h2 className="mb-3 font-medium">Klasör ağacı</h2>
            <ul className="space-y-2 text-sm">
              {folderTree.map(({ folder, depth }) => (
                <li
                  key={folder.id}
                  className="flex items-center justify-between gap-2"
                  style={{ paddingLeft: depth * 16 }}
                >
                  <div>
                    <span className="text-slate-500">{folder.type || "item"} · </span>
                    <button
                      type="button"
                      className="text-teal-300 hover:underline"
                      onClick={() => {
                        const name = prompt("Yeni ad", folder.name || "");
                        if (name) renameFolder(folder.id, name);
                      }}
                    >
                      {folder.name || folder.id}
                    </button>
                  </div>
                  <DangerButton onClick={() => deleteFolder(folder.id)}>Sil</DangerButton>
                </li>
              ))}
              {!folderTree.length && (
                <li className="text-slate-500">Klasör yok</li>
              )}
            </ul>
          </Card>
          <Card>
            <h2 className="mb-3 font-medium">Projeler</h2>
            <Table headers={["ID", "Annot.", "İşlem"]}>
              {projects.map((p) => (
                <tr key={p.id}>
                  <td className="px-3 py-2 font-mono text-xs">{p.id}</td>
                  <td className="px-3 py-2">{p.annotationsCount ?? 0}</td>
                  <td className="px-3 py-2">
                    <DangerButton onClick={() => deleteProject(p.id)}>Sil</DangerButton>
                  </td>
                </tr>
              ))}
            </Table>
          </Card>
        </div>
      )}

      {tab === "chat" && (
        <div className="grid gap-4 lg:grid-cols-[1fr_320px]">
          <Card className="flex max-h-[70vh] flex-col">
            <h2 className="mb-3 font-medium">Takım sohbeti</h2>
            <div className="flex-1 space-y-2 overflow-y-auto pr-2">
              {[...messages].reverse().map((m) => (
                <div
                  key={m.id}
                  className={`rounded-lg px-3 py-2 text-sm ${
                    m.isAdminSupport
                      ? "border border-teal-800 bg-teal-950/40"
                      : "bg-slate-900"
                  }`}
                >
                  <div className="mb-1 flex items-center gap-2 text-xs text-slate-400">
                    <span className="font-medium text-teal-300">
                      {m.senderName || "?"}
                    </span>
                    {m.isAdminSupport && (
                      <span className="rounded bg-teal-700/40 px-1.5 py-0.5 text-[10px] uppercase tracking-wide text-teal-200">
                        Destek
                      </span>
                    )}
                    <span>{m.createdAt ? new Date(m.createdAt).toLocaleString() : ""}</span>
                  </div>
                  <div>{m.text || (m.type === "image" ? "[resim]" : "")}</div>
                  <div className="mt-2">
                    <DangerButton onClick={() => deleteChatMessage(m.id)}>
                      Mesajı sil
                    </DangerButton>
                  </div>
                </div>
              ))}
            </div>
          </Card>
          <Card>
            <h2 className="mb-3 font-medium">Destek mesajı</h2>
            <form onSubmit={sendSupport} className="space-y-3">
              <textarea
                required
                value={chatText}
                onChange={(e) => setChatText(e.target.value)}
                className="min-h-32 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm"
                placeholder="Takıma destek mesajı yaz..."
              />
              <PrimaryButton type="submit">Gönder (Destek)</PrimaryButton>
            </form>
            <p className="mt-3 text-xs text-slate-500">
              Mesajlar `isAdminSupport: true` ve senderName &quot;Destek&quot; ile yazılır.
              Üye olmana gerek yok.
            </p>
          </Card>
        </div>
      )}

      {tab === "dms" && (
        <div className="grid gap-4 lg:grid-cols-2">
          <Card>
            <h2 className="mb-3 font-medium">DM konuşmaları</h2>
            <pre className="max-h-96 overflow-auto rounded bg-slate-900 p-3 text-xs text-slate-300">
              {JSON.stringify(dms.conversations, null, 2)}
            </pre>
          </Card>
          <Card>
            <h2 className="mb-3 font-medium">DM istekleri</h2>
            <pre className="max-h-96 overflow-auto rounded bg-slate-900 p-3 text-xs text-slate-300">
              {JSON.stringify(dms.requests, null, 2)}
            </pre>
          </Card>
        </div>
      )}
    </div>
  );
}
