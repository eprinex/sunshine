"use client";

import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";

type Result = {
  type: string;
  id: string;
  title: string;
  subtitle?: string;
  href: string;
};

export function GlobalSearch() {
  const router = useRouter();
  const [q, setQ] = useState("");
  const [results, setResults] = useState<Result[]>([]);
  const [open, setOpen] = useState(false);
  const [loading, setLoading] = useState(false);
  const boxRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    function onDoc(e: MouseEvent) {
      if (!boxRef.current?.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener("mousedown", onDoc);
    return () => document.removeEventListener("mousedown", onDoc);
  }, []);

  useEffect(() => {
    if (q.trim().length < 2) {
      setResults([]);
      return;
    }
    const t = setTimeout(() => {
      setLoading(true);
      fetch(`/api/search?q=${encodeURIComponent(q.trim())}`)
        .then(async (r) => {
          const data = await r.json();
          if (r.ok) setResults(data.results || []);
        })
        .finally(() => setLoading(false));
    }, 220);
    return () => clearTimeout(t);
  }, [q]);

  return (
    <div ref={boxRef} className="relative w-full max-w-xl">
      <input
        value={q}
        onChange={(e) => {
          setQ(e.target.value);
          setOpen(true);
        }}
        onFocus={() => setOpen(true)}
        placeholder="Global ara: kullanıcı, takım, destek, UID..."
        className="w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-sm text-white outline-none focus:border-teal-500"
      />
      {open && (q.trim().length >= 2 || loading) && (
        <div className="absolute z-50 mt-1 max-h-80 w-full overflow-auto rounded-lg border border-slate-700 bg-slate-950 shadow-xl">
          {loading && (
            <div className="px-3 py-2 text-xs text-slate-500">Aranıyor...</div>
          )}
          {!loading && !results.length && (
            <div className="px-3 py-2 text-xs text-slate-500">Sonuç yok</div>
          )}
          {results.map((r) => (
            <button
              key={`${r.type}-${r.id}`}
              type="button"
              className="flex w-full flex-col items-start gap-0.5 border-b border-slate-900 px-3 py-2 text-left hover:bg-slate-900"
              onClick={() => {
                setOpen(false);
                setQ("");
                router.push(r.href);
              }}
            >
              <span className="text-[10px] uppercase tracking-wide text-teal-500">
                {r.type}
              </span>
              <span className="text-sm text-white">{r.title}</span>
              {r.subtitle && (
                <span className="text-xs text-slate-500">{r.subtitle}</span>
              )}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
