export type MessageStatus =
  | 'QUEUED_LOCAL'
  | 'RELAYED_MESH'
  | 'SENT_SERVER'
  | 'DELIVERED'
  | 'READ';

export const STATUS_ORDER: Record<MessageStatus, number> = {
  QUEUED_LOCAL: 0,
  RELAYED_MESH: 1,
  SENT_SERVER: 2,
  DELIVERED: 3,
  READ: 4,
};

export interface Profile {
  userId: string;
  displayName: string;
  phone: string;
  phoneVerified: boolean;
  token: string;
  publicKeyBundle: string;
  fingerprint: string;
  createdAt: string;
}

export interface Contact {
  id: string;
  displayName: string;
  fingerprint?: string;
  addedAt: string;
}

export interface StoredMessage {
  id: string;
  senderId: string;
  recipientId: string;
  ciphertext: string;
  cryptoVersion: number;
  /** Decoded prototype payload for local display only. Not E2EE. */
  body: string | null;
  status: MessageStatus;
  transportType: string | null;
  createdAt: string;
  expiresAt: string | null;
  error: string | null;
}

export interface WireMessage {
  id: string;
  sender_id?: string;
  recipient_id: string;
  ciphertext: string;
  crypto_version: number;
  created_at: string;
  expires_at?: string | null;
}

export type ConnectionState =
  | 'idle'
  | 'connecting'
  | 'connected'
  | 'reconnecting'
  | 'offline'
  | 'error';

export interface Notice {
  id: number;
  kind: 'info' | 'success' | 'error';
  text: string;
}

export interface MeshSnapshot {
  seq: number;
  initialized: boolean;
  profile: Profile | null;
  contacts: Contact[];
  messages: Record<string, StoredMessage>;
  activePeerId: string | null;
  connection: ConnectionState;
  syncing: boolean;
  notice: Notice | null;
  online: boolean;
}

export const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
