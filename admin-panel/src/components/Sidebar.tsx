"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { GlobalSearch } from "@/components/GlobalSearch";

const NAV = [
  { href: "/dashboard", label: "Dashboard" },
  { href: "/users", label: "Kullanıcılar" },
  { href: "/teams", label: "Takımlar" },
  { href: "/shares", label: "Paylaşımlar" },
  { href: "/backups", label: "Yedekler" },
  { href: "/notifications", label: "Bildirimler" },
  { href: "/support", label: "Destek" },
  { href: "/system", label: "Sistem" },
  { href: "/audit", label: "Audit" },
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
    <aside className="flex w-60 shrink-0 flex-col border-r border-slate-800 bg-slate-950 text-slate-100">
      <div className="border-b border-slate-800 px-4 py-5">
        <div className="text-xs uppercase tracking-[0.2em] text-teal-400">
          Sunshine
        </div>
        <div className="mt-1 text-lg font-semibold">Admin Panel</div>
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
              className={`rounded-md px-3 py-2 text-sm transition ${
                active
                  ? "bg-teal-500/15 text-teal-300"
                  : "text-slate-300 hover:bg-slate-900 hover:text-white"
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
