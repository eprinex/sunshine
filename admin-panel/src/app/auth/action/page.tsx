"use client";

import { FormEvent, Suspense, useEffect, useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import {
  confirmPasswordReset,
  verifyPasswordResetCode,
  applyActionCode,
  checkActionCode,
} from "firebase/auth";
import { clientAuth } from "@/lib/firebase-client";

type Mode = "resetPassword" | "verifyEmail" | "recoverEmail" | "unknown";

function AuthActionInner() {
  const search = useSearchParams();
  const mode = (search.get("mode") || "unknown") as Mode;
  const oobCode = search.get("oobCode") || "";
  const continueUrl = search.get("continueUrl") || "";
  const lang = search.get("lang") || "tr";

  const [email, setEmail] = useState<string | null>(null);
  const [password, setPassword] = useState("");
  const [password2, setPassword2] = useState("");
  const [status, setStatus] = useState<
    "loading" | "ready" | "success" | "error"
  >("loading");
  const [message, setMessage] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  const title = useMemo(() => {
    if (mode === "resetPassword") return "Şifreni yenile";
    if (mode === "verifyEmail") return "E-posta doğrulama";
    if (mode === "recoverEmail") return "E-posta geri alma";
    return "Hesap işlemi";
  }, [mode]);

  useEffect(() => {
    let cancelled = false;
    async function init() {
      if (!oobCode) {
        setStatus("error");
        setMessage("Geçersiz veya eksik bağlantı. E-postadaki linki tekrar açın.");
        return;
      }
      try {
        if (mode === "resetPassword") {
          const mail = await verifyPasswordResetCode(clientAuth(), oobCode);
          if (!cancelled) {
            setEmail(mail);
            setStatus("ready");
          }
          return;
        }
        if (mode === "verifyEmail" || mode === "recoverEmail") {
          await checkActionCode(clientAuth(), oobCode);
          await applyActionCode(clientAuth(), oobCode);
          if (!cancelled) {
            setStatus("success");
            setMessage(
              mode === "verifyEmail"
                ? "E-posta adresiniz doğrulandı. Uygulamaya dönebilirsiniz."
                : "E-posta adresi geri alındı. Uygulamaya dönebilirsiniz.",
            );
          }
          return;
        }
        if (!cancelled) {
          setStatus("error");
          setMessage("Bu işlem desteklenmiyor. Uygulama üzerinden tekrar deneyin.");
        }
      } catch {
        if (!cancelled) {
          setStatus("error");
          setMessage(
            "Bağlantı geçersiz veya süresi dolmuş. Yeni bir şifre sıfırlama e-postası isteyin.",
          );
        }
      }
    }
    void init();
    return () => {
      cancelled = true;
    };
  }, [mode, oobCode]);

  async function onSubmit(e: FormEvent) {
    e.preventDefault();
    if (password.length < 6) {
      setMessage("Şifre en az 6 karakter olmalı.");
      return;
    }
    if (password !== password2) {
      setMessage("Şifreler eşleşmiyor.");
      return;
    }
    setSubmitting(true);
    setMessage(null);
    try {
      await confirmPasswordReset(clientAuth(), oobCode, password);
      setStatus("success");
      setMessage("Şifreniz güncellendi. Artık uygulamaya giriş yapabilirsiniz.");
    } catch {
      setMessage(
        "Şifre güncellenemedi. Bağlantının süresi dolmuş olabilir; yeni e-posta isteyin.",
      );
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <main className="relative flex min-h-screen items-center justify-center overflow-hidden px-4 py-10">
      <div
        aria-hidden
        className="pointer-events-none absolute inset-0"
        style={{
          background:
            "radial-gradient(900px 480px at 15% 0%, rgba(20,184,166,0.22), transparent 60%), radial-gradient(700px 420px at 90% 20%, rgba(251,191,36,0.12), transparent 55%), linear-gradient(165deg, #020617 0%, #0f172a 55%, #020617 100%)",
        }}
      />
      <div className="relative w-full max-w-md">
        <div className="mb-8 text-center">
          <div className="mx-auto mb-3 flex h-14 w-14 items-center justify-center rounded-2xl bg-gradient-to-br from-amber-300 via-orange-400 to-teal-500 shadow-lg shadow-teal-950/40">
            <span className="text-2xl font-semibold text-slate-950">S</span>
          </div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-50">
            Sunshine
          </h1>
          <p className="mt-1 text-sm text-slate-400">SunDraw · Life Hub</p>
        </div>

        <div className="rounded-2xl border border-slate-800/80 bg-slate-950/70 p-6 shadow-2xl shadow-black/40 backdrop-blur">
          <h2 className="text-lg font-medium text-slate-100">{title}</h2>
          {email && (
            <p className="mt-1 text-sm text-slate-400">
              Hesap: <span className="text-teal-300">{email}</span>
            </p>
          )}

          {status === "loading" && (
            <p className="mt-6 text-sm text-slate-400">Doğrulanıyor…</p>
          )}

          {status === "error" && (
            <p className="mt-6 rounded-lg border border-red-900/50 bg-red-950/30 px-3 py-2 text-sm text-red-200">
              {message}
            </p>
          )}

          {status === "success" && (
            <div className="mt-6 space-y-4">
              <p className="rounded-lg border border-teal-900/50 bg-teal-950/30 px-3 py-2 text-sm text-teal-100">
                {message}
              </p>
              {continueUrl ? (
                <a
                  href={continueUrl}
                  className="inline-flex rounded-lg bg-teal-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-teal-500"
                >
                  Uygulamaya dön
                </a>
              ) : (
                <p className="text-xs text-slate-500">
                  Bu pencereyi kapatıp Sunshine uygulamasına giriş yapabilirsiniz.
                </p>
              )}
            </div>
          )}

          {status === "ready" && mode === "resetPassword" && (
            <form onSubmit={onSubmit} className="mt-6 space-y-3" lang={lang}>
              <label className="block text-sm text-slate-300">
                Yeni şifre
                <input
                  type="password"
                  required
                  minLength={6}
                  autoComplete="new-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2.5 text-slate-100 outline-none ring-teal-500/40 focus:ring-2"
                  placeholder="En az 6 karakter"
                />
              </label>
              <label className="block text-sm text-slate-300">
                Yeni şifre (tekrar)
                <input
                  type="password"
                  required
                  minLength={6}
                  autoComplete="new-password"
                  value={password2}
                  onChange={(e) => setPassword2(e.target.value)}
                  className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2.5 text-slate-100 outline-none ring-teal-500/40 focus:ring-2"
                />
              </label>
              {message && (
                <p className="text-sm text-amber-200">{message}</p>
              )}
              <button
                type="submit"
                disabled={submitting}
                className="mt-2 w-full rounded-lg bg-teal-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-teal-500 disabled:opacity-60"
              >
                {submitting ? "Kaydediliyor…" : "Şifreyi güncelle"}
              </button>
            </form>
          )}
        </div>

        <p className="mt-6 text-center text-xs text-slate-600">
          Sunshine / SunDraw · Güvenli hesap işlemi
        </p>
      </div>
    </main>
  );
}

export default function AuthActionPage() {
  return (
    <Suspense
      fallback={
        <main className="flex min-h-screen items-center justify-center text-slate-400">
          Yükleniyor…
        </main>
      }
    >
      <AuthActionInner />
    </Suspense>
  );
}
