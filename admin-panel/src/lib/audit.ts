import { FieldValue } from "firebase-admin/firestore";
import { adminDb } from "./firebase-admin";

export async function writeAuditLog(params: {
  actorUid: string;
  actorEmail?: string | null;
  action: string;
  resource: string;
  resourceId?: string;
  details?: Record<string, unknown>;
}) {
  await adminDb().collection("audit_logs").add({
    actorUid: params.actorUid,
    actorEmail: params.actorEmail ?? null,
    action: params.action,
    resource: params.resource,
    resourceId: params.resourceId ?? null,
    details: params.details ?? {},
    createdAt: FieldValue.serverTimestamp(),
  });
}
