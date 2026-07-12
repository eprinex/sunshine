"use client";

import { FormEvent, useState } from "react";
import { useSearchParams } from "next/navigation";
import {
  GoogleAuthProvider,
  signInWithEmailAndPassword,
  signInWithPopup,
} from "firebase/auth";
import { clientAuth } from "@/lib/firebase-client";

export function LoginForm() {
  const search = useSearchParams();
  const next = search.get("next") || "/dashboard";
  const [email, setEmail] = useState("yusufseker.vg@gmail.com");
  const [password, setPassword] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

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

  async function onEmailLogin(e: FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    try {
      await signInWithEmailAndPassword(clientAuth(), email.trim(), password);
      await finishLogin();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Giriş başarısız");
    } finally {
      setLoading(false);
    }
  }

  async function onGoogle() {
    setLoading(true);
    setError(null);
    try {
      // Redirect kullanmiyoruz: Chrome storage partitioning "missing initial state" veriyor.
      await signInWithPopup(clientAuth(), new GoogleAuthProvider());
      await finishLogin();
    } catch (err) {
      const code =
        err && typeof err === "object" && "code" in err
          ? String((err as { code: string }).code)
          : "";
      if (code === "auth/popup-blocked") {
        setError(
          "Popup engellendi. Adres cubugundan localhost popup izni ver veya asagidan e-posta ile gir.",
        );
      } else {
        setError(err instanceof Error ? err.message : "Google girisi basarisiz");
      }
    } finally {
      setLoading(false);
    }
  }

  return (
    <div className="w-full max-w-md rounded-2xl border border-slate-800 bg-slate-950/80 p-8 shadow-2xl">
      <div className="mb-6">
        <div className="text-xs uppercase tracking-[0.2em] text-teal-400">
          Sunshine Life Hub
        </div>
        <h1 className="mt-2 text-2xl font-semibold text-white">Admin Panel</h1>
        <p className="mt-2 text-sm text-slate-400">
          Sadece admin claim&apos;li hesaplar girebilir.
        </p>
        <p className="mt-2 text-xs text-teal-300/90">
          Onerilen: e-posta + sifre ile gir (Google redirect Chrome&apos;da
          bozulabiliyor).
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
        Google ile giris (popup)
      </button>

      <p className="mt-4 text-xs leading-relaxed text-slate-500">
        Firebase redirect sayfasinda takilirsan o sekmeyi kapat,{" "}
        <a className="text-teal-400 hover:underline" href="http://localhost:3000/login">
          localhost:3000/login
        </a>{" "}
        adresine don ve e-posta ile gir.
      </p>
    </div>
  );
}
