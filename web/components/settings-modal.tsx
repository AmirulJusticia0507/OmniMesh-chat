'use client';

import { useEffect, useState, type FormEvent } from 'react';
import {
  BadgeCheck,
  Database,
  KeyRound,
  Loader2,
  LogOut,
  Phone,
  RefreshCw,
  ShieldAlert,
  Trash2,
  X,
} from 'lucide-react';
import { apiBaseUrl } from '@/lib/api';
import { formatTime, friendlyError } from '@/lib/format';
import { meshStore } from '@/lib/mesh-store';
import type { Profile } from '@/lib/types';
import { CopyButton } from './copy-button';
import { toast } from './toast';

export function SettingsModal({
  profile,
  online,
  syncing,
  onClose,
}: {
  profile: Profile;
  online: boolean;
  syncing: boolean;
  onClose: () => void;
}) {
  const [phone, setPhone] = useState(profile.phone ?? '');
  const [code, setCode] = useState('');
  const [phoneBusy, setPhoneBusy] = useState<'request' | 'confirm' | null>(null);
  const [phoneError, setPhoneError] = useState<string | null>(null);
  const [phoneMessage, setPhoneMessage] = useState<string | null>(null);
  const [wipeConfirm, setWipeConfirm] = useState(false);
  const [deleteConfirm, setDeleteConfirm] = useState('');
  const [deleteBusy, setDeleteBusy] = useState(false);
  const [deleteError, setDeleteError] = useState<string | null>(null);

  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  const requestCode = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (phoneBusy) return;
    setPhoneError(null);
    setPhoneMessage(null);
    setPhoneBusy('request');
    try {
      await meshStore.requestPhoneCode(phone.trim());
      setPhoneMessage('Permintaan kode diterima. Masukkan kode OTP yang dikirim provider SMS.');
    } catch (err) {
      setPhoneError(friendlyError(err));
    } finally {
      setPhoneBusy(null);
    }
  };

  const confirmCode = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (phoneBusy) return;
    setPhoneError(null);
    setPhoneMessage(null);
    setPhoneBusy('confirm');
    try {
      await meshStore.confirmPhoneCode(phone.trim(), code.trim());
      setCode('');
      toast({ kind: 'success', text: 'Nomor telepon berhasil diverifikasi.' });
      setPhoneMessage('Nomor berhasil diverifikasi dan tersimpan di profil.');
    } catch (err) {
      setPhoneError(friendlyError(err));
    } finally {
      setPhoneBusy(null);
    }
  };

  const wipe = async () => {
    try {
      await meshStore.wipeLocal();
      onClose();
    } catch (err) {
      toast({ kind: 'error', text: friendlyError(err) });
    }
  };

  const removeAccount = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (deleteBusy) return;
    if (deleteConfirm.trim().toLowerCase() !== 'hapus') {
      setDeleteError('Ketik HAPUS untuk mengonfirmasi.');
      return;
    }
    setDeleteError(null);
    setDeleteBusy(true);
    try {
      await meshStore.deleteAccount();
      toast({ kind: 'info', text: 'Akun dan data lokal sudah dihapus.' });
      onClose();
    } catch (err) {
      setDeleteError(friendlyError(err));
    } finally {
      setDeleteBusy(false);
    }
  };

  const verified = profile.phoneVerified && Boolean(profile.phone);

  return (
    <div
      className="modal-backdrop"
      role="presentation"
      onMouseDown={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
    >
      <div className="modal" role="dialog" aria-modal="true" aria-labelledby="settings-title">
        <div style={{ display: 'flex', alignItems: 'flex-start', gap: 12 }}>
          <div style={{ flex: 1 }}>
            <h2 id="settings-title">Pengaturan</h2>
            <p className="sub">Identitas prototipe, verifikasi nomor, sinkronisasi, dan data lokal.</p>
          </div>
          <button
            type="button"
            className="btn btn-ghost btn-sm"
            onClick={onClose}
            aria-label="Tutup pengaturan"
          >
            <X size={18} aria-hidden />
          </button>
        </div>

        <h3 className="settings-h">
          <KeyRound size={15} aria-hidden /> Identitas perangkat
        </h3>
        <dl className="kv">
          <dt>Nama tampilan</dt>
          <dd style={{ fontFamily: 'inherit' }}>{profile.displayName}</dd>
          <dt>Account ID</dt>
          <dd>
            {profile.userId}
            <div style={{ marginTop: 6 }}>
              <CopyButton value={profile.userId} label="Account ID" />
            </div>
          </dd>
          <dt>Sidik jari kunci</dt>
          <dd>
            {profile.fingerprint}
            <div style={{ marginTop: 6 }}>
              <CopyButton value={profile.fingerprint} label="Sidik jari" />
            </div>
          </dd>
          <dt>Dibuat</dt>
          <dd>{new Date(profile.createdAt).toLocaleString('id-ID')}</dd>
          <dt>Backend</dt>
          <dd>
            {apiBaseUrl()}
            <div style={{ marginTop: 6 }}>
              <CopyButton value={apiBaseUrl()} label="URL backend" />
            </div>
          </dd>
        </dl>
        <p className="hint" style={{ marginTop: -6 }}>
          Untuk mengganti URL backend, hapus data lokal lalu atur ulang saat onboarding.
        </p>
        <div className="alert alert-info" role="note" style={{ display: 'flex', gap: 8 }}>
          <ShieldAlert size={16} aria-hidden style={{ flex: 'none', marginTop: 2 }} />
          <span>
            Kunci ECDH P-256 ini hanya identitas prototipe (<code>webcrypto-p256-prototype</code>).
            Belum ada enkripsi end-to-end; isi pesan tidak dienkripsi ke kunci kontak.
          </span>
        </div>

        <div className="divider" />

        <h3 className="settings-h">
          <Phone size={15} aria-hidden /> Verifikasi nomor telepon
        </h3>
        {verified ? (
          <div className="alert alert-success" style={{ display: 'flex', gap: 8 }}>
            <BadgeCheck size={17} aria-hidden style={{ flex: 'none', marginTop: 1 }} />
            <span>
              Nomor <strong>{profile.phone}</strong> sudah terverifikasi.
            </span>
          </div>
        ) : (
          <>
            {phoneError && (
              <div className="alert alert-error" role="alert">
                {phoneError}
              </div>
            )}
            {phoneMessage && (
              <div className="alert alert-success" role="status">
                {phoneMessage}
              </div>
            )}
            <form onSubmit={(event) => void requestCode(event)}>
              <div className="field">
                <label htmlFor="settings-phone">Nomor telepon (E.164)</label>
                <div style={{ display: 'flex', gap: 8 }}>
                  <input
                    id="settings-phone"
                    className="input"
                    value={phone}
                    onChange={(event) => setPhone(event.target.value)}
                    placeholder="+628123456789"
                    inputMode="tel"
                    maxLength={20}
                    disabled={phoneBusy !== null}
                  />
                  <button
                    type="submit"
                    className="btn btn-secondary"
                    disabled={phoneBusy !== null || !online || phone.trim().length === 0}
                  >
                    {phoneBusy === 'request' && (
                      <Loader2 size={15} className="spin" aria-hidden />
                    )}
                    Minta kode
                  </button>
                </div>
                <span className="hint">
                  Memerlukan provider OTP yang dikonfigurasi di backend. Nomor harus sama dengan
                  nomor yang didaftarkan pada akun ini.
                </span>
              </div>
            </form>
            <form onSubmit={(event) => void confirmCode(event)}>
              <div className="field">
                <label htmlFor="settings-code">Kode verifikasi</label>
                <div style={{ display: 'flex', gap: 8 }}>
                  <input
                    id="settings-code"
                    className="input"
                    value={code}
                    onChange={(event) => setCode(event.target.value)}
                    placeholder="123456"
                    inputMode="numeric"
                    autoComplete="one-time-code"
                    maxLength={10}
                    disabled={phoneBusy !== null}
                  />
                  <button
                    type="submit"
                    className="btn btn-primary"
                    disabled={
                      phoneBusy !== null || !online || code.trim().length < 4 || phone.trim().length === 0
                    }
                  >
                    {phoneBusy === 'confirm' && (
                      <Loader2 size={15} className="spin" aria-hidden />
                    )}
                    Verifikasi
                  </button>
                </div>
              </div>
            </form>
          </>
        )}

        <div className="divider" />

        <h3 className="settings-h">
          <Database size={15} aria-hidden /> Data & sinkronisasi
        </h3>
        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap', alignItems: 'center' }}>
          <button
            type="button"
            className="btn btn-secondary"
            disabled={syncing || !online}
            onClick={() => void meshStore.syncAll().catch(() => undefined)}
          >
            <RefreshCw size={15} className={syncing ? 'spin' : ''} aria-hidden />
            {syncing ? 'Menyinkronkan…' : 'Sinkronkan sekarang'}
          </button>
          <span className="hint">Terakhir dibuat: {formatTime(profile.createdAt)}</span>
        </div>
        <p className="hint" style={{ marginTop: 10 }}>
          Pesan disimpan di IndexedDB perangkat ini dan dikirim lewat antrean keluar saat
          koneksi tersedia. Cache aplikasi (service worker) hanya menyimpan shell PWA.
        </p>

        {wipeConfirm ? (
          <div className="alert alert-error" style={{ marginTop: 12 }}>
            Keluar akan menghapus profil, kunci identitas, kontak, dan pesan lokal dari perangkat
            ini. Akun di server tetap ada, tetapi prototipe belum mendukung login kembali.
            <div className="modal-actions">
              <button
                type="button"
                className="btn btn-secondary btn-sm"
                onClick={() => setWipeConfirm(false)}
              >
                Batal
              </button>
              <button
                type="button"
                className="btn btn-danger btn-sm"
                onClick={() => void wipe()}
              >
                Keluar dan hapus data lokal
              </button>
            </div>
          </div>
        ) : (
          <div style={{ marginTop: 12 }}>
            <button
              type="button"
              className="btn btn-secondary btn-sm"
              onClick={() => setWipeConfirm(true)}
            >
              <LogOut size={14} aria-hidden /> Keluar dari perangkat
            </button>
          </div>
        )}

        <div className="divider" />

        <div className="danger-zone">
          <h3>
            <Trash2 size={14} aria-hidden style={{ verticalAlign: '-2px', marginRight: 5 }} />
            Hapus akun
          </h3>
          <p>
            Menghapus akun di server (termasuk pesan terkirim/diterima) lalu membersihkan data
            lokal. Tindakan ini tidak dapat dibatalkan.
          </p>
          {deleteError && (
            <div className="alert alert-error" role="alert">
              {deleteError}
            </div>
          )}
          <form onSubmit={(event) => void removeAccount(event)}>
            <div className="field" style={{ marginBottom: 10 }}>
              <label htmlFor="delete-confirm">Ketik HAPUS untuk mengonfirmasi</label>
              <input
                id="delete-confirm"
                className="input"
                value={deleteConfirm}
                onChange={(event) => setDeleteConfirm(event.target.value)}
                autoComplete="off"
                disabled={deleteBusy || !online}
              />
            </div>
            <button
              type="submit"
              className="btn btn-danger"
              disabled={deleteBusy || !online || deleteConfirm.trim().length === 0}
            >
              {deleteBusy && <Loader2 size={15} className="spin" aria-hidden />}
              Hapus akun & data lokal
            </button>
          </form>
        </div>

        <div className="modal-actions">
          <button type="button" className="btn btn-primary" onClick={onClose}>
            Selesai
          </button>
        </div>
      </div>
    </div>
  );
}
