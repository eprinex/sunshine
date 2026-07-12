import { DocumentData, Timestamp } from "firebase-admin/firestore";

export function serializeValue(value: unknown): unknown {
  if (value == null) return value;
  if (value instanceof Timestamp) {
    return value.toDate().toISOString();
  }
  if (Array.isArray(value)) {
    return value.map(serializeValue);
  }
  if (typeof value === "object") {
    const obj = value as Record<string, unknown>;
    // Firestore Timestamp-like
    if (
      typeof obj._seconds === "number" &&
      typeof obj._nanoseconds === "number"
    ) {
      return new Date(obj._seconds * 1000).toISOString();
    }
    if (typeof (obj as { toDate?: () => Date }).toDate === "function") {
      return (obj as { toDate: () => Date }).toDate().toISOString();
    }
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(obj)) {
      out[k] = serializeValue(v);
    }
    return out;
  }
  return value;
}

export function serializeDoc(
  id: string,
  data: DocumentData,
): Record<string, unknown> {
  return {
    id,
    ...(serializeValue(data) as Record<string, unknown>),
  };
}
