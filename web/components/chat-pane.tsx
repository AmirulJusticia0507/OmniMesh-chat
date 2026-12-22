'use client';

import { useEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react';
import {
  ArrowLeft,
  Check,
  CheckCheck,
  Clock,
  Info,
  Loader2,
  Send,
  ShieldAlert,
  Trash2,
  TriangleAlert,
} from 'lucide-react';
import { avatarInitial, formatTime, friendlyError, shortId, statusLabel } from '@/lib/format';
import { meshStore } from '@/lib/mesh-store';
import type { Contact, MessageStatus, Profile, StoredMessage } from '@/lib/types';
import { toast } from './toast';

const MAX_MESSAGE_LENGTH = 8000;

function StatusIcon({ status }: { status: MessageStatus }) {
  if (status === 'READ') return <CheckCheck size={13} aria-label={statusLabel(status)} />;
  if (status === 'DELIVERED' || status === 'SENT_SERVER') {
    return <CheckCheck size={13} aria-label={statusLabel(status)} />;
  }
  if (status === 'RELAYED_MESH') return <Check size={13} aria-label={statusLabel(status)} />;
  return <Clock size={13} aria-label={statusLabel(status)} />;
}

export function ChatPane({
  profile,
  contact,
  messages,
  onBack,
}: {
  profile: Profile;
  contact: Contact;
  messages: StoredMessage[];
  onBack: () => void;
}) {
  const [text, setText] = useState('');
  const [sending, setSending] = useState(false);
  const [confirmRemove, setConfirmRemove] = useState(false);
  const listRef = useRef<HTMLDivElement | null>(null);
  const textareaRef = useRef<HTMLTextAreaElement | null>(null);

  const ordered = useMemo(
    () =>
      [...messages].sort(
        (a, b) => new Date(a.createdAt).getTime() - new Date(b.createdAt).getTime(),
      ),
    [messages],
  );

  const lastId = ordered.length > 0 ? ordered[ordered.length - 1].id : null;

  useEffect(() => {
    const el = listRef.current;
    if (el) el.scrollTop = el.scrollHeight;
  }, [lastId, contact.id]);

  useEffect(() => {
    setText('');
    setConfirmRemove(false);
    const el = listRef.current;
    if (el) el.scrollTop = el.scrollHeight;
  }, [contact.id]);

  const unreadKey = useMemo(
    () =>
      messages
        .filter((m) => m.senderId === contact.id && m.status !== 'READ')
        .map((m) => m.id)
        .join(','),
    [messages, contact.id],
  );

  useEffect(() => {
    if (!unreadKey) return;
    const timer = setTimeout(() => {
      void meshStore.markRead(contact.id).catch(() => undefined);
    }, 250);
    return () => clearTimeout(timer);
  }, [contact.id, unreadKey]);

  const send = async () => {
    if (sending) return;
    const body = text.trim();
    if (!body) return;
    setSending(true);
    try {
      await meshStore.sendMessage(contact.id, body);
      setText('');
      textareaRef.current?.focus();
    } catch (err) {
      toast({ kind: 'error', text: friendlyError(err) });
    } finally {
      setSending(false);
    }
  };

  const onKeyDown = (event: KeyboardEvent<HTMLTextAreaElement>) => {
    if (event.key === 'Enter' && !event.shiftKey && !event.nativeEvent.isComposing) {
      event.preventDefault();
      void send();
    }
  };

  const removeContact = async () => {
    try {
      await meshStore.removeContact(contact.id);
      toast({ kind: 'info', text: `Kontak ${contact.displayName} dihapus dari daftar.` });
      onBack();
    } catch (err) {
      toast({ kind: 'error', text: friendlyError(err) });
    }
  };

  return (
    <section className="chat-pane" aria-label={`Percakapan dengan ${contact.displayName}`}>
      <header className="chat-head">
        <button
          type="button"
          className="btn btn-ghost btn-sm chat-back"
          onClick={onBack}
          aria-label="Kembali ke daftar kontak"
        >
          <ArrowLeft size={17} aria-hidden />
        </button>
        <span className="avatar" aria-hidden>
          {avatarInitial(contact.displayName)}
        </span>
        <div className="who">
          <strong>{contact.displayName}</strong>
          <span title={contact.id}>{shortId(contact.id)}</span>
        </div>
        {confirmRemove ? (
          <div style={{ display: 'flex', gap: 6, alignItems: 'center' }}>
            <span className="hint">Hapus kontak?</span>
            <button
              type="button"
              className="btn btn-danger btn-sm"
              onClick={() => void removeContact()}
            >
              Ya, hapus
            </button>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() => setConfirmRemove(false)}
            >
              Batal
            </button>
          </div>
        ) : (
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={() => setConfirmRemove(true)}
            aria-label="Hapus kontak dari daftar"
            title="Hapus kontak dari daftar (riwayat pesan lokal tetap ada)"
          >
            <Trash2 size={16} aria-hidden />
          </button>
        )}
      </header>

      <div className="messages" ref={listRef} aria-live="polite">
        {ordered.length === 0 ? (
          <div className="empty-state">
            <ShieldAlert size={34} aria-hidden style={{ opacity: 0.7 }} />
            <h2>Mulai percakapan</h2>
            <p>
              Pesan baru akan diantrekan di perangkat ini saat offline, lalu dikirim otomatis
              setelah koneksi tersedia.
            </p>
            <p className="hint" style={{ marginBottom: 0 }}>
              Pengingat: payload pesan prototipe ini <strong>bukan E2EE</strong> dan dapat
              dibaca oleh server.
            </p>
          </div>
        ) : (
          ordered.map((message) => {
            const outgoing = message.senderId === profile.userId;
            const expired =
              message.expiresAt !== null && new Date(message.expiresAt).getTime() <= Date.now();
            return (
              <div key={message.id} className={`bubble-row ${outgoing ? 'out' : ''}`}>
                <div className="bubble">
                  {message.body !== null ? (
                    <div className="bubble-text">{message.body}</div>
                  ) : (
                    <div className="bubble-text placeholder">
                      [Pesan tidak dapat didekode oleh prototipe web ini]
                    </div>
                  )}
                  <div className="bubble-meta">
                    {expired && (
                      <span title="Masa berlaku 24 jam sudah lewat" style={{ display: 'inline-flex' }}>
                        <TriangleAlert size={12} aria-hidden />
                      </span>
                    )}
                    <span title={new Date(message.createdAt).toLocaleString('id-ID')}>
                      {formatTime(message.createdAt)}
                    </span>
                    {outgoing && (
                      <>
                        <span title={statusLabel(message.status)}>
                          <StatusIcon status={message.status} />
                        </span>
                        <span>{statusLabel(message.status)}</span>
                      </>
                    )}
                  </div>
                  {outgoing && message.error && (
                    <div className="bubble-error">
                      <span>Gagal: {message.error}</span>
                      <button
                        type="button"
                        onClick={() => void meshStore.retryMessage(message.id)}
                      >
                        Coba lagi
                      </button>
                    </div>
                  )}
                </div>
              </div>
            );
          })
        )}
      </div>

      <div className="composer">
        <textarea
          ref={textareaRef}
          value={text}
          onChange={(event) => setText(event.target.value.slice(0, MAX_MESSAGE_LENGTH))}
          onKeyDown={onKeyDown}
          placeholder="Tulis pesan… (Enter untuk kirim, Shift+Enter baris baru)"
          rows={1}
          aria-label="Tulis pesan"
          disabled={sending}
        />
        <button
          type="button"
          className="btn btn-primary"
          onClick={() => void send()}
          disabled={sending || text.trim().length === 0}
        >
          {sending ? (
            <Loader2 size={16} className="spin" aria-hidden />
          ) : (
            <Send size={16} aria-hidden />
          )}
          Kirim
        </button>
      </div>
      <div className="composer-foot">
        <span style={{ display: 'inline-flex', alignItems: 'center', gap: 5 }}>
          <Info size={12} aria-hidden /> Tidak terenkripsi end-to-end pada prototipe web ini.
        </span>
        <span>
          {text.length}/{MAX_MESSAGE_LENGTH}
        </span>
      </div>
    </section>
  );
}
