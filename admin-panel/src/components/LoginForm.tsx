"use client";

import { FormEvent, useEffect, useState } from "react";
import { useSearchParams } from "next/navigation";
import {
  GoogleAuthProvider,
  UserCredential,
  getRedirectResult,
  signInWithEmailAndPassword,
  signInWithPopup,
} from "firebase/auth";
import { clientAuth } from "@/lib/firebase-client";

let pendingRedirect: Promise<UserCredential | null> | null = null;

function consumeRedirect() {
  if (!pendingRedirect) {
    pendingRedirect = getRedirectResult(clientAuth()).catch((err) => {
      pendingRedirect = null;
      throw err;
    });
  }
  return pendingRedirect;
}

function authMessage(err: unknown): string {
  const code =
    err && typeof err === "object" && "code" in err
      ? String((err as { code: string }).code)
      : "";
  if (code === "auth/unauthorized-domain") {
    return "Bu adres Firebase'de izinli degil. Paneli http://localhost:3000 uzerinden ac.";
  }
  if (code === "auth/invalid-credential" || code === "auth/wrong-password" || code === "auth/user-not-found") {
    return "E-posta veya sifre yanlis. Bu hesap Google ile acildiysa asagidaki Google dugmesini kullan.";
  }
  return err instanceof Error ? err.message : "Giris basarisiz";
}

export function LoginForm() {
  const search = useSearchParams();
  const next = search.get("next") || "/dashboard";
  const [email, setEmail] = useState("yusufseker.vg@gmail.com");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  useEffect(() => {
    if (window.location.hostname === "127.0.0.1") {
      const url = new URL(window.location.href);
      url.hostname = "localhost";
      window.location.replace(url.toString());
    }
  }, []);

  async function createSession() {
    const user = clientAuth().currentUser;
    if (!user) throw new Error("No user");
    // Force refresh so admin custom claim is on the token
    const idToken = await user.getIdToken(true);
    const res = await fetch("/api/auth/session", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      credentials: "include",
      body: JSON.stringify({ idToken }),
    });
    const data = await res.json();
    if (!res.ok) throw new Error(data.error || "Session failed");
  }

  async function finishLogin() {
    await createSession();
    window.location.assign(next.startsWith("/") ? next : "/dashboard");
  }

  useEffect(() => {
    let alive = true;
    consumeRedirect()
      .then(async (result) => {
        if (!alive || !result) {
          if (alive && sessionStorage.getItem("sunward-google") === "1") {
            sessionStorage.removeItem("sunward-google");
            setError(
              "Google hesabi kabul edildi ama Chrome oturumu panele yazmadi. Asagidaki e-posta ve sifre ile gir.",
            );
          }
          return;
        }
        sessionStorage.removeItem("sunward-google");
        setLoading(true);
        setError(null);
        await finishLogin();
      })
      .catch((err) => {
        if (alive) setError(authMessage(err));
      });
    return () => {
      alive = false;
    };
  }, [next]);

  async function onEmailLogin(e: FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    try {
      await signInWithEmailAndPassword(clientAuth(), email.trim(), password);
      await finishLogin();
    } catch (err) {
      setError(authMessage(err));
    } finally {
      setLoading(false);
    }
  }

  async function onGoogle() {
    const popup = window.open(
      "about:blank",
      "sunward-google",
      "popup,width=520,height=680",
    );
    if (!popup) {
      setError(
        "Tarayici Google penceresini engelledi. Adres cubugundaki pencere simgesinden localhost icin izni ac.",
      );
      return;
    }
    const originalOpen = window.open.bind(window);
    window.open = ((url?: string | URL, target?: string, features?: string) => {
      window.open = originalOpen;
      if (typeof url === "string" && url.includes("__/auth/handler") && !popup.closed) {
        popup.location.replace(url);
        try {
          popup.focus();
        } catch {
          /* pencere odaklanamazsa akis yine de surer */
        }
        return popup;
      }
      return originalOpen(url, target, features);
    }) as typeof window.open;

    setLoading(true);
    setError(null);
    try {
      const provider = new GoogleAuthProvider();
      provider.setCustomParameters({ prompt: "select_account" });
      await signInWithPopup(clientAuth(), provider);
      await finishLogin();
    } catch (err) {
      if (!popup.closed) popup.close();
      setError(authMessage(err));
      setLoading(false);
    } finally {
      window.open = originalOpen;
    }
  }

  return (
    <div className="w-full max-w-md rounded-3xl border border-white/10 bg-black/30 p-8 shadow-2xl">
      <div className="mb-6">
        <div className="text-xs uppercase tracking-[0.2em] text-teal-400">
          Sunshine Life Hub
        </div>
        <h1 className="mt-2 font-serif text-4xl text-white">Yönetim</h1>
        <p className="mt-2 text-sm text-slate-400">
          Sadece admin claim&apos;li hesaplar girebilir.
        </p>
        <p className="mt-2 text-xs text-teal-300/90">
          Google ile giris ayri pencerede acilir. Hesabi secince bu sayfa panele gecer.
        </p>
      </div>

      <form onSubmit={onEmailLogin} className="space-y-4">
        <label className="block text-sm text-slate-300">
          E-posta
          <input
            type="email"
            required
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-white outline-none focus:border-teal-500"
          />
        </label>
        <label className="block text-sm text-slate-300">
          Sifre
          <input
            type="password"
            required
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            className="mt-1 w-full rounded-lg border border-slate-700 bg-slate-900 px-3 py-2 text-white outline-none focus:border-teal-500"
          />
        </label>
        {error && (
          <div className="rounded-lg border border-red-900/60 bg-red-950/40 px-3 py-2 text-sm text-red-300">
            {error}
          </div>
        )}
        <button
          type="submit"
          disabled={loading}
          className="w-full rounded-lg bg-teal-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-teal-500 disabled:opacity-60"
        >
          {loading ? "Giris..." : "E-posta ile giris"}
        </button>
      </form>

      <div className="my-4 text-center text-xs text-slate-500">veya</div>

      <button
        type="button"
        onClick={onGoogle}
        disabled={loading}
        className="w-full rounded-lg border border-slate-700 px-4 py-2.5 text-sm text-slate-200 hover:bg-slate-900 disabled:opacity-60"
      >
        Google ile giris
      </button>
    </div>
  );
}
