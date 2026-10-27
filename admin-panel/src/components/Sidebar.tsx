"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { GlobalSearch } from "@/components/GlobalSearch";

const NAV = [
  { href: "/dashboard", label: "Özet" },
  { href: "/users", label: "Kullanıcılar" },
  { href: "/teams", label: "Takımlar" },
  { href: "/games", label: "Oyunlar" },
  { href: "/shares", label: "Paylaşımlar" },
  { href: "/backups", label: "Yedekler" },
  { href: "/notifications", label: "Bildirimler" },
  { href: "/support", label: "Destek" },
  { href: "/system", label: "Sistem" },
  { href: "/audit", label: "Kayıt" },
];

export function Sidebar() {
  const pathname = usePathname();
  const router = useRouter();

  async function logout() {
    await fetch("/api/auth/session", { method: "DELETE" });
    router.replace("/login");
    router.refresh();
  }

  return (
    <aside className="flex w-60 shrink-0 flex-col border-r border-white/10 bg-black/20 text-slate-100">
      <div className="border-b border-white/10 px-4 py-5">
        <div className="text-[11px] uppercase tracking-[0.22em] text-teal-400">
          Sunward
        </div>
        <div className="mt-1 font-serif text-2xl leading-none">Yönetim</div>
      </div>
      <div className="border-b border-slate-800 p-3">
        <GlobalSearch />
      </div>
      <nav className="flex flex-1 flex-col gap-1 overflow-auto p-3">
        {NAV.map((item) => {
          const active =
            pathname === item.href || pathname.startsWith(`${item.href}/`);
          return (
            <Link
              key={item.href}
              href={item.href}
              className={`rounded-lg px-3 py-2 text-sm transition ${
                active
                  ? "bg-teal-400/15 text-teal-200"
                  : "text-slate-300 hover:bg-white/5 hover:text-white"
              }`}
            >
              {item.label}
            </Link>
          );
        })}
      </nav>
      <div className="border-t border-slate-800 p-3">
        <button
          type="button"
          onClick={logout}
          className="w-full rounded-md border border-slate-700 px-3 py-2 text-left text-sm text-slate-300 hover:bg-slate-900"
        >
          Çıkış
        </button>
      </div>
    </aside>
  );
}
