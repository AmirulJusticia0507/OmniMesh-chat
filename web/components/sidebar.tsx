'use client';

import { useMemo, useState, type FormEvent } from 'react';
import {
  Loader2,
  MessageSquare,
  RefreshCw,
  Settings,
  UserPlus,
  X,
} from 'lucide-react';
import { apiHost, avatarInitial, connectionLabel, friendlyError, shortId } from '@/lib/format';
import { meshStore } from '@/lib/mesh-store';
import type { MeshSnapshot, Profile, StoredMessage } from '@/lib/types';

export function Sidebar({
  snapshot,
  profile,
  activePeerId,
  onOpenSettings,
}: {
  snapshot: MeshSnapshot;
  profile: Profile;
  activePeerId: string | null;
  onOpenSettings: () => void;
}) {
  const [showAdd, setShowAdd] = useState(false);
  const [contactId, setContactId] = useState('');
  const [contactName, setContactName] = useState('');
  const [addBusy, setAddBusy] = useState(false);
  const [addError, setAddError] = useState<string | null>(null);

  const unreadByPeer = useMemo(() => {
    const counts: Record<string, number> = {};
    for (const message of Object.values(snapshot.messages)) {
      if (
        message.recipientId === profile.userId &&
        message.senderId !== profile.userId &&
        message.status !== 'READ'
      ) {
        counts[message.senderId] = (counts[message.senderId] ?? 0) + 1;
      }
    }
    return counts;
  }, [snapshot.messages, profile.userId]);

  const lastByPeer = useMemo(() => {
    const latest: Record<string, StoredMessage> = {};
    for (const message of Object.values(snapshot.messages)) {
      const peerId =
        message.senderId === profile.userId ? message.recipientId : message.senderId;
      if (!peerId || peerId === profile.userId) continue;
      const existing = latest[peerId];
      if (
        !existing ||
        new Date(message.createdAt).getTime() >= new Date(existing.createdAt).getTime()
      ) {
        latest[peerId] = message;
      }
    }
    return latest;
  }, [snapshot.messages, profile.userId]);

  const submitAdd = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (addBusy) return;
    setAddError(null);
    setAddBusy(true);
    try {
      await meshStore.addContact(contactId, contactName);
      setContactId('');
      setContactName('');
      setShowAdd(false);
    } catch (err) {
      setAddError(friendlyError(err));
    } finally {
      setAddBusy(false);
    }
  };

  const connection = snapshot.online ? snapshot.connection : 'offline';
  const phoneVerified = profile.phoneVerified && Boolean(profile.phone);

  return (
    <aside className="sidebar" aria-label="Daftar kontak">
      <div className="sidebar-head">
        <div className="brand-row" style={{ justifyContent: 'space-between' }}>
          <div className="brand-row" style={{ gap: 10 }}>
            <span
              className="brand-mark"
              style={{ width: 36, height: 36, borderRadius: 10 }}
              aria-hidden
            >
              <MessageSquare size={19} />
            </span>
            <div>
              <strong style={{ display: 'block', lineHeight: 1.2 }}>OmniMesh</strong>
              <span className="hint">Prototipe web</span>
            </div>
          </div>
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={onOpenSettings}
            aria-label="Buka pengaturan"
            title="Pengaturan"
          >
            <Settings size={18} aria-hidden />
          </button>
        </div>

        <div className="profile-chip">
          <div className="avatar" aria-hidden>
            {avatarInitial(profile.displayName)}
          </div>
          <div className="who">
            <strong>{profile.displayName}</strong>
            <div className="status-row">
              <span className={`dot ${connection}`} aria-hidden />
              <span>
                {connectionLabel(connection)}
                {snapshot.syncing ? ' · menyinkronkan…' : ''}
              </span>
              {phoneVerified && <span className="pill pill-success">terverifikasi</span>}
            </div>
          </div>
        </div>

        <div className="sidebar-actions">
          <button
            type="button"
            className="btn btn-primary btn-sm"
            style={{ flex: 1 }}
            onClick={() => {
              setShowAdd((value) => !value);
              setAddError(null);
            }}
            aria-expanded={showAdd}
          >
            {showAdd ? <X size={15} aria-hidden /> : <UserPlus size={15} aria-hidden />}
            {showAdd ? 'Tutup form' : 'Tambah kontak'}
          </button>
          <button
            type="button"
            className="btn btn-secondary btn-sm"
            onClick={() => void meshStore.syncAll().catch(() => undefined)}
            disabled={snapshot.syncing || !snapshot.online}
            aria-label="Sinkronkan sekarang"
            title="Sinkronkan sekarang"
          >
            <RefreshCw size={15} className={snapshot.syncing ? 'spin' : ''} aria-hidden />
          </button>
        </div>
      </div>

      <div className="sidebar-scroll">
        {showAdd && (
          <form className="add-contact-form" onSubmit={(event) => void submitAdd(event)}>
            {addError && (
              <div className="alert alert-error" role="alert" style={{ marginBottom: 0 }}>
                {addError}
              </div>
            )}
            <div className="field" style={{ marginBottom: 0 }}>
              <label htmlFor="contact-name">Nama kontak</label>
              <input
                id="contact-name"
                className="input"
                value={contactName}
                onChange={(event) => setContactName(event.target.value)}
                placeholder="Contoh: Siti"
                maxLength={80}
                disabled={addBusy}
              />
            </div>
            <div className="field" style={{ marginBottom: 0 }}>
              <label htmlFor="contact-id">Account ID (UUID)</label>
              <input
                id="contact-id"
                className="input"
                value={contactId}
                onChange={(event) => setContactId(event.target.value)}
                placeholder="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
                autoCapitalize="none"
                autoCorrect="off"
                spellCheck={false}
                style={{ fontFamily: 'var(--mono)', fontSize: 12.5 }}
                disabled={addBusy}
              />
              <span className="hint">Minta Account ID dari Pengaturan di perangkat kontak Anda.</span>
            </div>
            <div className="row">
              <button className="btn btn-primary btn-sm" type="submit" disabled={addBusy}>
                {addBusy && <Loader2 size={14} className="spin" aria-hidden />}
                Simpan kontak
              </button>
            </div>
          </form>
        )}

        <div className="section-label">
          <span>Kontak</span>
          <span>{snapshot.contacts.length}</span>
        </div>

        {snapshot.contacts.length === 0 ? (
          <div className="hint" style={{ padding: '8px 10px' }}>
            Belum ada kontak. Buka <strong>Tambah kontak</strong> lalu masukkan Account ID
            perangkat lain untuk mulai berkirim pesan.
          </div>
        ) : (
          <div className="contact-list">
            {snapshot.contacts.map((contact) => {
              const last = lastByPeer[contact.id];
              const unread = unreadByPeer[contact.id] ?? 0;
              const preview = last
                ? `${last.senderId === profile.userId ? 'Anda: ' : ''}${last.body ?? 'Pesan tidak terbaca'}`
                : shortId(contact.id);
              return (
                <button
                  key={contact.id}
                  type="button"
                  className={`contact-item ${activePeerId === contact.id ? 'active' : ''}`}
                  onClick={() => meshStore.selectPeer(contact.id)}
                  aria-pressed={activePeerId === contact.id}
                >
                  <span className="avatar" style={{ width: 34, height: 34, fontSize: 13 }} aria-hidden>
                    {avatarInitial(contact.displayName)}
                  </span>
                  <span className="meta">
                    <strong>{contact.displayName}</strong>
                    <span>{preview}</span>
                  </span>
                  {unread > 0 && (
                    <span className="badge" aria-label={`${unread} pesan belum dibaca`}>
                      {unread}
                    </span>
                  )}
                </button>
              );
            })}
          </div>
        )}
      </div>

      <div className="sidebar-foot">
        <span title={`Backend: ${apiHost()}`}>Backend: {apiHost()}</span>
        <span>v0.1</span>
      </div>
    </aside>
  );
}
