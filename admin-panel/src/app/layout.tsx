import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Sunshine Admin Panel",
  description: "Sunshine Life Hub yönetim paneli",
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="tr">
      <body className="min-h-screen bg-slate-950 text-slate-100 antialiased">
        {children}
      </body>
    </html>
  );
}
