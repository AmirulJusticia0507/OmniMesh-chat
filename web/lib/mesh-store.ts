import {
  ApiError,
  apiBaseUrl,
  confirmPhoneVerification,
  deleteAccount,
  fetchPending,
  lookupContacts,
  registerUser,
  sendStatus,
  startPhoneVerification,
  syncBatch,
} from './api';
import {
  decodePayload,
  encodePayload,
  generateIdentity,
  identityFromKeyPair,
  newMessageId,
} from './crypto';
import { clearLocalData, openMeshDb } from './db';
import { friendlyError } from './format';
import {
  STATUS_ORDER,
  type ConnectionState,
  type Contact,
  type MeshSnapshot,
  type MessageStatus,
  type Notice,
  type Profile,
  type StoredMessage,
  type WireMessage,
} from './types';

const MESSAGE_TTL_MS = 24 * 60 * 60 * 1000;
const SEND_RATE_LIMIT_PER_MINUTE = 20;

function initialSnapshot(): MeshSnapshot {
  return {
    seq: 0,
    initialized: false,
    profile: null,
    contacts: [],
    messages: {},
    activePeerId: null,
    connection: 'idle',
    syncing: false,
    notice: null,
    online: typeof navigator === 'undefined' ? true : navigator.onLine,
  };
}

function sortContacts(contacts: Contact[]): Contact[] {
  return [...contacts].sort(
    (a, b) => new Date(b.addedAt).getTime() - new Date(a.addedAt).getTime(),
  );
}

function errorText(error: unknown): string {
  if (error instanceof ApiError) {
    if (error.code === 'network_error') {
      return `Backend tidak dapat dijangkau di ${apiBaseUrl()}. Pastikan server berjalan dan CORS origin ini diizinkan.`;
    }
    return friendlyError(error);
  }
  if (error instanceof Error) return error.message;
  return String(error);
}

class MeshStore {
  private snapshot: MeshSnapshot = initialSnapshot();
  private listeners = new Set<() => void>();
  private socket: WebSocket | null = null;
  private socketUserId: string | null = null;
  private reconnectTimer: ReturnType<typeof setTimeout> | null = null;
  private reconnectAttempt = 0;
  private disposed = false;
  private syncPromise: Promise<void> | null = null;
  private noticeSeq = 0;
  private sendTimestamps: number[] = [];
  private bootPromise: Promise<void> | null = null;
  private syncRequested = false;

  getSnapshot = (): MeshSnapshot => this.snapshot;

  subscribe = (listener: () => void): (() => void) => {
    this.listeners.add(listener);
    return () => this.listeners.delete(listener);
  };

  private emit(patch: Partial<MeshSnapshot>): void {
    this.snapshot = { ...this.snapshot, ...patch, seq: this.snapshot.seq + 1 };
    for (const listener of this.listeners) listener();
  }

  private setNotice(kind: Notice['kind'], text: string): void {
    this.emit({
      notice: { id: ++this.noticeSeq, kind, text },
    });
  }

  dismissNotice(): void {
    if (this.snapshot.notice) this.emit({ notice: null });
  }

  async init(): Promise<void> {
    if (this.bootPromise) return this.bootPromise;
    this.bootPromise = this.doInit();
    return this.bootPromise;
  }

  private async doInit(): Promise<void> {
    try {
      const db = await openMeshDb();
      const storedProfile = await db.get('profile', 'current');
      let profile = storedProfile ?? null;
      if (profile) {
        // Backfill the prototype key fingerprint for profiles stored before it
        // was persisted (e.g. records created by an older app build).
        if (!profile.fingerprint) {
          const keyPair = await db.get('vault', 'identity');
          if (keyPair) {
            const identity = await identityFromKeyPair(keyPair);
            profile = {
              ...profile,
              fingerprint: identity.fingerprint,
              publicKeyBundle: profile.publicKeyBundle || identity.publicKeyBundle,
            };
            await db.put('profile', profile, 'current');
          }
        }
      }
      const contacts = await db.getAll('contacts');
      const messagesList = await db.getAll('messages');
      const messages: Record<string, StoredMessage> = {};
      for (const message of messagesList) {
        // Hydrate decoded body if older record lacked it.
        messages[message.id] = {
          ...message,
          body: message.body ?? decodePayload(message.ciphertext),
        };
      }
      this.emit({
        initialized: true,
        profile: profile ?? null,
        contacts: sortContacts(contacts),
        messages,
        activePeerId: profile ? this.snapshot.activePeerId : null,
      });
      if (profile) {
        await this.connect();
        void this.syncAll().catch(() => undefined);
      }
    } catch (error) {
      this.setNotice('error', `Gagal memuat penyimpanan lokal: ${errorText(error)}`);
      this.emit({ initialized: true });
    }
  }

  handleOnline = (): void => {
    this.emit({ online: true });
    if (this.snapshot.profile) {
      this.reconnectAttempt = 0;
      void this.connect();
      void this.syncAll().catch(() => undefined);
    }
  };

  handleOffline = (): void => {
    this.emit({ online: false });
    this.closeSocket();
    this.socketUserId = null;
    if (this.snapshot.profile) {
      this.emit({ connection: 'offline' });
    }
  };

  handleVisibility = (): void => {
    if (document.visibilityState !== 'visible') return;
    if (!this.snapshot.profile) return;
    if (!this.socket || this.socket.readyState > WebSocket.OPEN) {
      this.reconnectAttempt = 0;
      void this.connect();
    }
    void this.syncAll().catch(() => undefined);
  };

  private async persistProfile(profile: Profile | null): Promise<void> {
    const db = await openMeshDb();
    if (profile) await db.put('profile', profile, 'current');
    else await db.delete('profile', 'current');
  }

  private async persistMessage(message: StoredMessage): Promise<void> {
    const db = await openMeshDb();
    await db.put('messages', message);
  }

  async register(input: {
    displayName: string;
    phone: string;
  }): Promise<void> {
    const displayName = input.displayName.trim();
    const phone = input.phone.trim();
    if (!displayName) throw new Error('Nama tampilan wajib diisi.');
    if (displayName.length > 100) throw new Error('Nama tampilan maksimal 100 karakter.');
    if (phone && (!phone.startsWith('+') || phone.length < 8 || phone.length > 20)) {
      throw new Error('Nomor telepon harus format E.164, contoh +628123456789.');
    }
    const db = await openMeshDb();
    let keyPair = await db.get('vault', 'identity');
    let identity = keyPair ? await identityFromKeyPair(keyPair) : null;
    if (!keyPair || !identity) {
      identity = await generateIdentity();
      keyPair = identity.keyPair;
      await db.put('vault', keyPair, 'identity');
    }
    const response = await registerUser(apiBaseUrl(), {
      display_name: displayName,
      ...(phone ? { phone_number: phone } : {}),
      public_key_bundle: JSON.parse(identity.publicKeyBundle),
    });
    const profile: Profile = {
      userId: response.user.user_id,
      displayName: response.user.display_name,
      phone: response.user.phone_number ?? phone,
      phoneVerified: response.user.phone_verified,
      token: response.access_token,
      publicKeyBundle: identity.publicKeyBundle,
      fingerprint: identity.fingerprint,
      createdAt: response.user.created_at,
    };
    await this.persistProfile(profile);
    this.emit({ profile });
    this.setNotice(
      'success',
      'Profil dibuat dan tersimpan di perangkat ini. Menghubungkan ke WebSocket…',
    );
    await this.connect();
    void this.syncAll().catch(() => undefined);
  }

  private wsUrl(token: string): string {
    const base = new URL(apiBaseUrl());
    base.protocol = base.protocol === 'https:' ? 'wss:' : 'ws:';
    base.pathname = '/api/v1/ws';
    base.search = '';
    return base.toString();
  }

  private clearReconnectTimer(): void {
    if (this.reconnectTimer) {
      clearTimeout(this.reconnectTimer);
      this.reconnectTimer = null;
    }
  }

  private closeSocket(): void {
    this.clearReconnectTimer();
    if (this.socket) {
      const socket = this.socket;
      this.socket = null;
      socket.onopen = null;
      socket.onclose = null;
      socket.onerror = null;
      socket.onmessage = null;
      try {
        socket.close();
      } catch {
        // ignore
      }
    }
  }

  async connect(): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) return;
    if (this.disposed) return;
    if (!navigator.onLine) {
      this.emit({ connection: 'offline' });
      return;
    }
    if (
      this.socket &&
      this.socketUserId === profile.userId &&
      (this.socket.readyState === WebSocket.OPEN ||
        this.socket.readyState === WebSocket.CONNECTING)
    ) {
      return;
    }
    this.closeSocket();
    this.socketUserId = profile.userId;
    this.emit({ connection: this.reconnectAttempt > 0 ? 'reconnecting' : 'connecting' });
    const socket = new WebSocket(this.wsUrl(profile.token), [
      `omnimchat.auth.${profile.token}`,
      'omnimchat.v1',
    ]);
    this.socket = socket;
    socket.onopen = () => {
      if (this.socket !== socket) return;
      this.reconnectAttempt = 0;
      this.emit({ connection: 'connected' });
      void this.syncAll().catch(() => undefined);
    };
    socket.onmessage = (event) => {
      if (this.socket !== socket) return;
      void this.handleSocketFrame(String(event.data));
    };
    socket.onerror = () => {
      // onclose follows and schedules the retry.
    };
    socket.onclose = () => {
      if (this.socket !== socket) return;
      this.socket = null;
      if (!this.snapshot.profile) return;
      if (!navigator.onLine) {
        this.emit({ connection: 'offline' });
        return;
      }
      this.emit({ connection: 'reconnecting' });
      this.scheduleReconnect();
    };
  }

  private scheduleReconnect(): void {
    if (this.disposed) return;
    this.clearReconnectTimer();
    const delay = Math.min(30_000, 1000 * 2 ** Math.min(this.reconnectAttempt, 5));
    this.reconnectAttempt += 1;
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = null;
      void this.connect();
    }, delay);
  }

  private async handleSocketFrame(raw: string): Promise<void> {
    let frame: {
      type?: string;
      message?: WireMessage;
      code?: string;
      message_id?: string;
      status?: string;
    };
    try {
      frame = JSON.parse(raw);
    } catch {
      return;
    }
    if (frame.type === 'message.new' && frame.message) {
      try {
        await this.ingestIncoming(frame.message, true);
      } catch {
        // Pending sync recovers.
      }
    } else if (
      frame.type === 'message.status' &&
      frame.message_id &&
      (frame.status === 'DELIVERED' || frame.status === 'READ')
    ) {
      try {
        await this.upsertStatus(frame.message_id, frame.status);
      } catch {
        // Local persistence failures are surfaced by subsequent syncs.
      }
    } else if (frame.type === 'error' && frame.code) {
      this.setNotice('error', `Server menolak frame WebSocket: ${frame.code}`);
    }
  }

  private statusIndex(status: string): number {
    return status in STATUS_ORDER ? STATUS_ORDER[status as MessageStatus] : -1;
  }

  private async upsertStatus(
    id: string,
    status: MessageStatus,
  ): Promise<StoredMessage | null> {
    const existing = this.snapshot.messages[id];
    if (!existing) return null;
    if (this.statusIndex(status) <= this.statusIndex(existing.status)) {
      return existing;
    }
    const profile = this.snapshot.profile;
    // Outgoing status updates (DELIVERED/READ) come from the recipient and are
    // only meaningful for messages this device sent. Incoming messages are
    // already DELIVERED locally; marking them READ is handled by markRead().
    if (!profile || existing.senderId !== profile.userId) {
      return existing;
    }
    const updated: StoredMessage = { ...existing, status, error: null };
    await this.persistMessage(updated);
    this.emit({ messages: { ...this.snapshot.messages, [id]: updated } });
    return updated;
  }

  private async ingestIncoming(
    wire: WireMessage,
    ackDelivery: boolean,
  ): Promise<void> {
    const existing = this.snapshot.messages[wire.id];
    let current = existing;
    if (!current) {
      const message: StoredMessage = {
        id: wire.id,
        senderId: wire.sender_id ?? '',
        recipientId: wire.recipient_id,
        ciphertext: wire.ciphertext,
        cryptoVersion: wire.crypto_version,
        body: decodePayload(wire.ciphertext),
        status: 'DELIVERED',
        transportType: 'server',
        createdAt: wire.created_at,
        expiresAt: wire.expires_at ?? null,
        error: null,
      };
      await this.persistMessage(message);
      this.emit({ messages: { ...this.snapshot.messages, [wire.id]: message } });
      current = message;
    } else if (current.status !== 'READ') {
      current = (await this.upsertStatus(wire.id, 'DELIVERED')) ?? current;
    }
    if (ackDelivery && current.status !== 'READ') {
      await this.ackStatus(wire.id, 'DELIVERED');
    }
  }

  private async ackStatus(
    messageId: string,
    status: 'DELIVERED' | 'READ',
  ): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) return;
    try {
      await sendStatus(apiBaseUrl(), profile.token, messageId, status);
      await this.upsertStatus(messageId, status);
    } catch (error) {
      if (error instanceof ApiError && error.status === 404) return;
      // Keep local state; next sync retries delivery ACK.
    }
  }

  syncAll(): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile || !this.snapshot.online) return Promise.resolve();
    if (this.syncPromise) {
      this.syncRequested = true;
      return this.syncPromise;
    }
    this.syncPromise = (async () => {
      this.emit({ syncing: true });
      try {
        do {
          this.syncRequested = false;
          const current = this.snapshot.profile;
          if (!current || !this.snapshot.online) break;
          await this.syncOutbox(current);
          let cursor: string | undefined;
          let pages = 0;
          do {
            const page = await fetchPending(apiBaseUrl(), current.token, cursor);
            for (const wire of page.messages) {
              await this.ingestIncoming(wire, true);
            }
            cursor = page.next_cursor || undefined;
            pages += 1;
          } while (cursor && pages < 50);
        } while (this.syncRequested && this.snapshot.online);
      } catch (error) {
        this.setNotice('error', `Sinkronisasi gagal: ${errorText(error)}`);
        throw error;
      } finally {
        this.emit({ syncing: false });
        this.syncPromise = null;
      }
    })();
    return this.syncPromise;
  }

  private async syncOutbox(profile: Profile): Promise<void> {
    const pending = Object.values(this.snapshot.messages)
      .filter((m) => m.senderId === profile.userId)
      .filter((m) => m.status === 'QUEUED_LOCAL' || m.status === 'RELAYED_MESH')
      .filter((m) => !m.error)
      .sort(
        (a, b) => new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime(),
      );
    for (let i = 0; i < pending.length; i += 100) {
      const chunk = pending.slice(i, i + 100);
      const wire: WireMessage[] = chunk.map((m) => ({
        id: m.id,
        recipient_id: m.recipientId,
        ciphertext: m.ciphertext,
        crypto_version: m.cryptoVersion,
        created_at: m.createdAt,
        ...(m.expiresAt ? { expires_at: m.expiresAt } : {}),
      }));
      const response = await syncBatch(apiBaseUrl(), profile.token, wire);
      for (const result of response.results) {
        if (result.result === 'accepted' || result.result === 'duplicate') {
          await this.upsertStatus(result.message_id, 'SENT_SERVER');
        } else if (result.result === 'rejected') {
          const existing = this.snapshot.messages[result.message_id];
          if (!existing) continue;
          const updated: StoredMessage = {
            ...existing,
            error: result.code ?? 'rejected',
          };
          await this.persistMessage(updated);
          this.emit({ messages: { ...this.snapshot.messages, [updated.id]: updated } });
        }
      }
    }
  }

  async sendMessage(recipientId: string, text: string): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) throw new Error('Belum ada profil.');
    const body = text.trim();
    if (!body) return;
    if (body.length > 8000) throw new Error('Pesan terlalu panjang (maksimal 8000 karakter).');
    const now = Date.now();
    this.sendTimestamps = this.sendTimestamps.filter((t) => now - t < 60_000);
    if (this.sendTimestamps.length >= SEND_RATE_LIMIT_PER_MINUTE) {
      throw new Error('Terlalu cepat mengirim pesan. Coba lagi sebentar.');
    }
    this.sendTimestamps.push(now);
    const id = newMessageId();
    const message: StoredMessage = {
      id,
      senderId: profile.userId,
      recipientId,
      ciphertext: encodePayload(body),
      cryptoVersion: 1,
      body,
      status: 'QUEUED_LOCAL',
      transportType: 'server',
      createdAt: new Date(now).toISOString(),
      expiresAt: new Date(now + MESSAGE_TTL_MS).toISOString(),
      error: null,
    };
    await this.persistMessage(message);
    this.emit({ messages: { ...this.snapshot.messages, [id]: message } });
    void this.syncAll().catch(() => undefined);
  }

  async retryMessage(id: string): Promise<void> {
    const existing = this.snapshot.messages[id];
    if (!existing) return;
    const updated: StoredMessage = { ...existing, error: null };
    await this.persistMessage(updated);
    this.emit({ messages: { ...this.snapshot.messages, [id]: updated } });
    void this.syncAll().catch(() => undefined);
  }

  async markRead(peerId: string): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) return;
    const unread = Object.values(this.snapshot.messages).filter(
      (m) =>
        m.senderId === peerId &&
        m.recipientId === profile.userId &&
        m.status === 'DELIVERED',
    );
    for (const message of unread) {
      await this.ackStatus(message.id, 'READ');
    }
  }

  async addContact(rawId: string, rawName: string): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) throw new Error('Belum ada profil.');
    const id = rawId.trim().toLowerCase();
    const displayName = rawName.trim();
    if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(id)) {
      throw new Error('Account ID harus UUID yang valid.');
    }
    if (id === profile.userId) throw new Error('Tidak bisa menambahkan akun sendiri.');
    if (!displayName) throw new Error('Nama kontak wajib diisi.');
    const existing = this.snapshot.contacts.find((c) => c.id === id);
    if (existing) {
      this.setNotice('info', 'Kontak sudah ada di daftar.');
      this.emit({ activePeerId: id });
      return;
    }
    const contact: Contact = {
      id,
      displayName: displayName.slice(0, 80),
      addedAt: new Date().toISOString(),
    };
    const db = await openMeshDb();
    await db.put('contacts', contact);
    this.emit({
      contacts: sortContacts([contact, ...this.snapshot.contacts]),
      activePeerId: id,
    });
  }

  async lookupContactsByPhone(phones: string[]): Promise<
    Array<{ userId: string; displayName: string; phone: string }>
  > {
    const profile = this.snapshot.profile;
    if (!profile) throw new Error('Belum ada profil.');
    const unique = Array.from(new Set(phones)).filter(Boolean);
    if (unique.length === 0) return [];
    const matches: Array<{ userId: string; displayName: string; phone: string }> = [];
    for (let i = 0; i < unique.length; i += 50) {
      const response = await lookupContacts(
        apiBaseUrl(),
        profile.token,
        unique.slice(i, i + 50),
      );
      for (const match of response.matches) {
        matches.push({
          userId: match.user_id,
          displayName: match.display_name,
          phone: match.phone_number,
        });
      }
    }
    return matches;
  }

  async addContacts(
    entries: Array<{ id: string; displayName: string }>,
  ): Promise<{ added: number; existing: number }> {
    const profile = this.snapshot.profile;
    if (!profile) throw new Error('Belum ada profil.');
    const db = await openMeshDb();
    const known = new Set(this.snapshot.contacts.map((contact) => contact.id));
    const added: Contact[] = [];
    let existing = 0;
    for (const entry of entries) {
      const id = entry.id.trim().toLowerCase();
      const displayName = entry.displayName.trim().slice(0, 80) || 'Kontak';
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(id)) {
        continue;
      }
      if (id === profile.userId) continue;
      if (known.has(id)) {
        existing += 1;
        continue;
      }
      const contact: Contact = {
        id,
        displayName,
        addedAt: new Date().toISOString(),
      };
      await db.put('contacts', contact);
      known.add(id);
      added.push(contact);
    }
    if (added.length > 0) {
      this.emit({
        contacts: sortContacts([...added, ...this.snapshot.contacts]),
        activePeerId: this.snapshot.activePeerId ?? added[0].id,
      });
    }
    return { added: added.length, existing };
  }

  async removeContact(id: string): Promise<void> {
    const db = await openMeshDb();
    await db.delete('contacts', id);
    this.emit({
      contacts: this.snapshot.contacts.filter((c) => c.id !== id),
      activePeerId: this.snapshot.activePeerId === id ? null : this.snapshot.activePeerId,
    });
  }

  selectPeer(id: string | null): void {
    this.emit({ activePeerId: id });
  }

  async requestPhoneCode(phone: string): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) throw new Error('Belum ada profil.');
    await startPhoneVerification(apiBaseUrl(), profile.token, phone);
  }

  async confirmPhoneCode(phone: string, code: string): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) throw new Error('Belum ada profil.');
    await confirmPhoneVerification(apiBaseUrl(), profile.token, phone, code);
    const updated: Profile = { ...profile, phone, phoneVerified: true };
    await this.persistProfile(updated);
    this.emit({ profile: updated });
  }

  async deleteAccount(): Promise<void> {
    const profile = this.snapshot.profile;
    if (!profile) return;
    await deleteAccount(apiBaseUrl(), profile.token);
    await this.wipeLocal();
  }

  async wipeLocal(): Promise<void> {
    this.closeSocket();
    this.socketUserId = null;
    this.reconnectAttempt = 0;
    await clearLocalData();
    this.emit({
      profile: null,
      contacts: [],
      messages: {},
      activePeerId: null,
      connection: 'idle',
      syncing: false,
    });
    this.setNotice('info', 'Data lokal di perangkat ini sudah dihapus.');
  }

  dispose(): void {
    this.disposed = true;
    this.closeSocket();
  }
}

export const meshStore = new MeshStore();
