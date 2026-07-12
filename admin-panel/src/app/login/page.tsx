import { Suspense } from "react";
import { LoginForm } from "@/components/LoginForm";

export default function LoginPage() {
  return (
    <main className="flex min-h-screen items-center justify-center px-4">
      <Suspense fallback={<div className="text-slate-400">Yükleniyor...</div>}>
        <LoginForm />
      </Suspense>
    </main>
  );
}
