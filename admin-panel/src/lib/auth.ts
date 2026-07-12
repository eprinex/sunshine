import { SignJWT, jwtVerify } from "jose";
import { cookies } from "next/headers";
import { NextRequest } from "next/server";

export const SESSION_COOKIE_NAME =
  process.env.SESSION_COOKIE_NAME || "admin_session";

export type AdminSession = {
  uid: string;
  email: string | null;
  admin: true;
};

function sessionSecret() {
  const secret =
    process.env.SESSION_SECRET ||
    process.env.FIREBASE_SERVICE_ACCOUNT ||
    "dev-only-change-me-sunshine-admin";
  return new TextEncoder().encode(secret.slice(0, 64));
}

export function sessionExpiresMs() {
  const days = Number(process.env.SESSION_EXPIRES_DAYS || 5);
  return days * 24 * 60 * 60 * 1000;
}

export async function createAdminSessionCookie(payload: AdminSession) {
  const expiresIn = sessionExpiresMs();
  const token = await new SignJWT({
    uid: payload.uid,
    email: payload.email,
    admin: true,
  })
    .setProtectedHeader({ alg: "HS256" })
    .setIssuedAt()
    .setExpirationTime(`${Math.floor(expiresIn / 1000)}s`)
    .sign(sessionSecret());
  return { token, expiresIn };
}

export async function verifySessionCookie(
  session?: string | null,
): Promise<AdminSession | null> {
  if (!session) return null;
  try {
    const { payload } = await jwtVerify(session, sessionSecret());
    if (payload.admin !== true || typeof payload.uid !== "string") {
      return null;
    }
    return {
      uid: payload.uid,
      email: typeof payload.email === "string" ? payload.email : null,
      admin: true,
    };
  } catch {
    return null;
  }
}

export async function requireAdminFromCookies(): Promise<AdminSession> {
  const jar = await cookies();
  const session = jar.get(SESSION_COOKIE_NAME)?.value;
  const decoded = await verifySessionCookie(session);
  if (!decoded) {
    throw new AuthError("Unauthorized", 401);
  }
  return decoded;
}

export async function requireAdminFromRequest(
  req: NextRequest,
): Promise<AdminSession> {
  const session = req.cookies.get(SESSION_COOKIE_NAME)?.value;
  const decoded = await verifySessionCookie(session);
  if (!decoded) {
    throw new AuthError("Unauthorized", 401);
  }
  return decoded;
}

export class AuthError extends Error {
  status: number;
  constructor(message: string, status = 401) {
    super(message);
    this.status = status;
  }
}

export function jsonError(err: unknown) {
  if (err instanceof AuthError) {
    return Response.json({ error: err.message }, { status: err.status });
  }
  const message = err instanceof Error ? err.message : "Internal error";
  console.error(err);
  return Response.json({ error: message }, { status: 500 });
}
