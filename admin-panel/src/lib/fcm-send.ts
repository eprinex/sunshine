import { adminDb, adminMessaging } from "@/lib/firebase-admin";

const PLATFORM_SUFFIX = /_(android|ios|web|windows|macos|linux)$/i;

/** Doc id veya alanından gerçek Auth uid çıkarır. */
export function resolveUidFromTokenDoc(
  docId: string,
  data?: Record<string, unknown> | null,
): string {
  const fromField = String(data?.uid || "").trim();
  if (fromField) return fromField;
  if (PLATFORM_SUFFIX.test(docId)) {
    return docId.replace(PLATFORM_SUFFIX, "");
  }
  return docId;
}

export async function loadTokensForUids(uids: string[]): Promise<string[]> {
  const tokens: string[] = [];
  const unique = [...new Set(uids.map((u) => u.trim()).filter(Boolean))];

  for (const uid of unique) {
    const candidates = [
      uid,
      `${uid}_android`,
      `${uid}_ios`,
      `${uid}_web`,
    ];
    for (const id of candidates) {
      const doc = await adminDb().collection("fcm_tokens").doc(id).get();
      const token = doc.data()?.token;
      if (typeof token === "string" && token.trim()) {
        tokens.push(token.trim());
      }
    }
  }

  // Eski dağınık kayıtlar: uid alanı eşleşen ek doc'lar
  if (unique.length === 1) {
    const snap = await adminDb()
      .collection("fcm_tokens")
      .where("uid", "==", unique[0])
      .limit(10)
      .get()
      .catch(() => null);
    if (snap) {
      for (const d of snap.docs) {
        const token = d.data()?.token;
        if (typeof token === "string" && token.trim()) {
          tokens.push(token.trim());
        }
      }
    }
  }

  return [...new Set(tokens)];
}

export async function teamMemberUids(teamId: string): Promise<string[]> {
  const doc = await adminDb().collection("teams").doc(teamId).get();
  if (!doc.exists) return [];
  const members = (doc.data()?.members || {}) as Record<string, unknown>;
  return Object.keys(members);
}

export async function allTokenUids(): Promise<string[]> {
  const snap = await adminDb().collection("fcm_tokens").limit(500).get();
  const uids = snap.docs.map((d) => resolveUidFromTokenDoc(d.id, d.data()));
  return [...new Set(uids.filter(Boolean))];
}

/**
 * Admin / destek bildirimleri:
 * - `notification` → eski sürümler + kapalı uygulama (sistem tepsisi)
 * - `data` → yeni sürümler (title/body + type)
 */
export async function sendToTokens(
  tokens: string[],
  opts: {
    title: string;
    body: string;
    data?: Record<string, string>;
  },
): Promise<{ successCount: number; failureCount: number }> {
  if (!tokens.length) {
    return { successCount: 0, failureCount: 0 };
  }

  const stringData: Record<string, string> = {
    ...(opts.data || {}),
    title: opts.title,
    body: opts.body,
  };

  let successCount = 0;
  let failureCount = 0;

  for (let i = 0; i < tokens.length; i += 500) {
    const chunk = tokens.slice(i, i + 500);
    const result = await adminMessaging().sendEachForMulticast({
      tokens: chunk,
      notification: {
        title: opts.title,
        body: opts.body,
      },
      data: stringData,
      android: {
        priority: "high",
        notification: {
          channelId: "sundraw_alerts_v1",
          sound: "notification_alert",
        },
      },
    });
    successCount += result.successCount;
    failureCount += result.failureCount;
  }

  return { successCount, failureCount };
}
