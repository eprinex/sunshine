import { NextRequest, NextResponse } from "next/server";
import { adminAuth } from "@/lib/firebase-admin";
import {
  SESSION_COOKIE_NAME,
  createAdminSessionCookie,
  jsonError,
  verifySessionCookie,
} from "@/lib/auth";

export async function POST(req: NextRequest) {
  try {
    const body = await req.json();
    const idToken = body.idToken as string | undefined;
    if (!idToken) {
      return NextResponse.json({ error: "idToken required" }, { status: 400 });
    }

    const decoded = await adminAuth().verifyIdToken(idToken);
    if (!decoded.admin) {
      return NextResponse.json(
        { error: "Bu hesap admin değil. Claim atanmamış." },
        { status: 403 },
      );
    }

    const { token, expiresIn } = await createAdminSessionCookie({
      uid: decoded.uid,
      email: decoded.email ?? null,
      admin: true,
    });

    const res = NextResponse.json({
      ok: true,
      uid: decoded.uid,
      email: decoded.email ?? null,
    });
    res.cookies.set(SESSION_COOKIE_NAME, token, {
      httpOnly: true,
      secure: process.env.NODE_ENV === "production",
      sameSite: "lax",
      maxAge: expiresIn / 1000,
      path: "/",
    });
    return res;
  } catch (err) {
    return jsonError(err);
  }
}

export async function DELETE() {
  const res = NextResponse.json({ ok: true });
  res.cookies.set(SESSION_COOKIE_NAME, "", {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    maxAge: 0,
    path: "/",
  });
  // clear old oversized cookie name too
  res.cookies.set("__session", "", {
    httpOnly: true,
    sameSite: "lax",
    maxAge: 0,
    path: "/",
  });
  return res;
}

export async function GET(req: NextRequest) {
  try {
    const session = req.cookies.get(SESSION_COOKIE_NAME)?.value;
    const decoded = await verifySessionCookie(session);
    if (!decoded) {
      return NextResponse.json({ authenticated: false }, { status: 401 });
    }
    return NextResponse.json({
      authenticated: true,
      uid: decoded.uid,
      email: decoded.email,
    });
  } catch {
    return NextResponse.json({ authenticated: false }, { status: 401 });
  }
}
