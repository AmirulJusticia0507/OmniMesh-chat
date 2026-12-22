'use client';

import { useEffect, useMemo, useState, type FormEvent } from 'react';
import {
  Loader2,
  MessageSquare,
  RefreshCw,
  Search,
  Settings,
  UserPlus,
  Users,
  X,
} from 'lucide-react';
import {
  contactsPickerSupported,
  contactsPickerUnavailableReason,
  normalizePhone,
  pickPhoneContacts,
} from '@/lib/contacts';
import { apiHost, avatarInitial, connectionLabel, friendlyError, shortId } from '@/lib/format';
import { meshStore } from '@/lib/mesh-store';
import type { MeshSnapshot, Profile, StoredMessage } from '@/lib/types';
import { toast } from './toast';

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
  const [addInfo, setAddInfo] = useState<string | null>(null);
  const [pickerBusy, setPickerBusy] = useState(false);
  const [pickerSupported, setPickerSupported] = useState<boolean | null>(null);
  const [lookupPhone, setLookupPhone] = useState('');
  const [lookupBusy, setLookupBusy] = useState(false);
  const busy = addBusy || pickerBusy || lookupBusy;

  useEffect(() => {
    setPickerSupported(contactsPickerSupported());
  }, []);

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
    if (busy) return;
    setAddError(null);
    setAddInfo(null);
    setAddBusy(true);
    try {
      await meshStore.addContact(contactId, contactName);
      setContactId('');
      setContactName('');
      setLookupPhone('');
      setShowAdd(false);
    } catch (err) {
      setAddError(friendlyError(err));
    } finally {
      setAddBusy(false);
    }
  };

  const pickFromPhone = async () => {
    if (busy) return;
    setAddError(null);
    setAddInfo(null);
    if (!contactsPickerSupported()) {
      setAddError(contactsPickerUnavailableReason());
      return;
    }
    setPickerBusy(true);
    try {
      const picked = await pickPhoneContacts();
      if (picked.length === 0) {
        setAddInfo('Tidak ada kontak yang dipilih.');
        return;
      }
      const numbers = Array.from(new Set(picked.flatMap((contact) => contact.phones)));
      if (numbers.length === 0) {
        setAddError('Kontak yang dipilih tidak memiliki nomor telepon yang valid.');
        return;
      }
      if (numbers.length > 100) {
        setAddError('Maksimal 100 nomor per pengambilan. Pilih kontak lebih sedikit.');
        return;
      }
      const nameByPhone = new Map<string, string>();
      for (const contact of picked) {
        for (const phone of contact.phones) {
          if (contact.name && !nameByPhone.has(phone)) nameByPhone.set(phone, contact.name);
        }
      }
      const matches = await meshStore.lookupContactsByPhone(numbers);
      const matchByPhone = new Map(matches.map((match) => [match.phone, match]));
      const entries: Array<{ id: string; displayName: string }> = [];
      const seenIds = new Set<string>();
      const unmatched: string[] = [];
      for (const phone of numbers) {
        const match = matchByPhone.get(phone);
        if (!match) {
          unmatched.push(nameByPhone.get(phone) ?? phone);
          continue;
        }
        if (seenIds.has(match.userId)) continue;
        seenIds.add(match.userId);
        entries.push({
          id: match.userId,
          displayName: nameByPhone.get(phone) ?? match.displayName,
        });
      }
      const { added, existing } = await meshStore.addContacts(entries);
      const summaryParts: string[] = [];
      if (added > 0) summaryParts.push(`${added} kontak ditambahkan`);
      if (existing > 0) summaryParts.push(`${existing} sudah ada`);
      if (unmatched.length > 0) {
        summaryParts.push(`${unmatched.length} nomor belum terdaftar/terverifikasi`);
      }
      const summary = summaryParts.join(', ') || 'Tidak ada kontak yang bisa ditambahkan.';
      toast({ kind: added > 0 ? 'success' : 'info', text: summary });
      if (unmatched.length > 0) {
        const examples = Array.from(new Set(unmatched)).slice(0, 3).join(', ');
        setAddInfo(
          `${summary}. Belum terdaftar: ${examples}${unmatched.length > 3 ? ', dan lainnya' : ''}.`,
        );
      } else if (added > 0) {
        setShowAdd(false);
      } else {
        setAddInfo(`${summary}.`);
      }
    } catch (err) {
      if (err instanceof Error && err.name === 'AbortError') return;
      if (err instanceof Error && err.name === 'NotAllowedError') {
        setAddError('Izin membaca kontak ditolak. Izinkan akses kontak di browser lalu coba lagi.');
        return;
      }
      setAddError(friendlyError(err));
    } finally {
      setPickerBusy(false);
    }
  };

  const lookupByPhone = async () => {
    if (busy) return;
    setAddError(null);
    setAddInfo(null);
    const phone = normalizePhone(lookupPhone);
    if (!phone) {
      setAddError(
        'Nomor telepon tidak valid. Gunakan nomor Indonesia (08xx/628xx) atau format internasional +62…/+1….',
      );
      return;
    }
    setLookupBusy(true);
    try {
      const matches = await meshStore.lookupContactsByPhone([phone]);
      const match = matches[0];
      if (!match) {
        setAddError(
          'Nomor ini belum terdaftar di OmniMesh atau pemiliknya belum memverifikasi nomor.',
        );
        return;
      }
      setContactId(match.userId);
      if (!contactName.trim()) setContactName(match.displayName);
      setAddInfo(
        `Nomor terverifikasi milik ${match.displayName}. Tekan "Simpan kontak" untuk menambahkan.`,
      );
    } catch (err) {
      setAddError(friendlyError(err));
    } finally {
      setLookupBusy(false);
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
              setAddInfo(null);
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
            {addInfo && (
              <div className="alert alert-info" role="status" style={{ marginBottom: 0 }}>
                {addInfo}
              </div>
            )}
            <button
              type="button"
              className="btn btn-secondary btn-sm btn-block"
              onClick={() => void pickFromPhone()}
              disabled={busy}
            >
              {pickerBusy ? (
                <Loader2 size={14} className="spin" aria-hidden />
              ) : (
                <Users size={15} aria-hidden />
              )}
              {pickerBusy ? 'Mencari di kontak HP…' : 'Ambil dari kontak HP'}
            </button>
            <span className="hint">
              {pickerSupported === false
                ? 'Contact Picker hanya tersedia di Chrome Android via HTTPS. Gunakan kolom nomor/Account ID di bawah.'
                : 'Pilih kontak dari buku alamat HP; nomor yang sudah terverifikasi akan ditambahkan otomatis.'}
            </span>
            <div className="field" style={{ marginBottom: 0 }}>
              <label htmlFor="contact-name">Nama kontak</label>
              <input
                id="contact-name"
                className="input"
                value={contactName}
                onChange={(event) => setContactName(event.target.value)}
                placeholder="Contoh: Siti"
                maxLength={80}
                disabled={busy}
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
                disabled={busy}
              />
              <span className="hint">Minta Account ID dari Pengaturan di perangkat kontak Anda.</span>
            </div>
            <div className="field" style={{ marginBottom: 0 }}>
              <label htmlFor="contact-phone">Atau cari lewat nomor telepon</label>
              <div className="row">
                <input
                  id="contact-phone"
                  className="input"
                  value={lookupPhone}
                  onChange={(event) => setLookupPhone(event.target.value)}
                  placeholder="08123456789 / +628123456789"
                  autoCapitalize="none"
                  autoCorrect="off"
                  inputMode="tel"
                  style={{ flex: 1, minWidth: 0 }}
                  disabled={busy}
                />
                <button
                  type="button"
                  className="btn btn-secondary btn-sm"
                  onClick={() => void lookupByPhone()}
                  disabled={busy || !lookupPhone.trim()}
                >
                  {lookupBusy ? (
                    <Loader2 size={14} className="spin" aria-hidden />
                  ) : (
                    <Search size={14} aria-hidden />
                  )}
                  Cari
                </button>
              </div>
              <span className="hint">
                Nomor lokal 08xx dinormalisasi ke +62; hanya nomor terverifikasi yang ditemukan.
              </span>
            </div>
            <div className="row">
              <button className="btn btn-primary btn-sm" type="submit" disabled={busy}>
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
            Belum ada kontak. Buka <strong>Tambah kontak</strong> untuk mengambil dari kontak HP
            atau memasukkan Account ID perangkat lain.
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
