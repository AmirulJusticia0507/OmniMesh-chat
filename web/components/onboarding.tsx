'use client';

import { useState, type FormEvent } from 'react';
import { Loader2, ShieldAlert, Waypoints } from 'lucide-react';
import { apiBaseUrl, saveApiBaseUrl } from '@/lib/api';
import { friendlyError } from '@/lib/format';

export function Onboarding({
  onRegister,
}: {
  onRegister: (input: { displayName: string; phone: string }) => Promise<void>;
}) {
  const [displayName, setDisplayName] = useState('');
  const [phone, setPhone] = useState('');
  const [apiUrl, setApiUrl] = useState(() => apiBaseUrl());
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const submit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (busy) return;
    setError(null);
    setBusy(true);
    try {
      saveApiBaseUrl(apiUrl);
      await onRegister({ displayName, phone });
    } catch (err) {
      setError(friendlyError(err));
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="auth-wrap">
      <div className="auth-card">
        <div className="brand-row">
          <span className="brand-mark" aria-hidden>
            <Waypoints size={24} />
          </span>
          <div>
            <strong style={{ display: 'block', fontSize: 17 }}>OmniMesh Chat</strong>
            <span className="hint">Prototipe web · PWA</span>
          </div>
        </div>

        <h1>Buat akun prototipe</h1>
        <p className="lead">
          Profil dan pesan disimpan di perangkat ini (IndexedDB), lalu disinkronkan ke
          backend saat online.
        </p>

        <div className="alert alert-info" role="note">
          <strong style={{ display: 'flex', alignItems: 'center', gap: 6, marginBottom: 4 }}>
            <ShieldAlert size={15} aria-hidden /> Bukan E2EE
          </strong>
          Identitas web memakai kunci ECDH P-256 prototipe untuk sidik jari akun. Isi pesan
          dikirim sebagai payload base64url yang bisa dibaca server — jangan kirim data sensitif.
        </div>

        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}

        <form onSubmit={(event) => void submit(event)} noValidate>
          <div className="field">
            <label htmlFor="display-name">Nama tampilan</label>
            <input
              id="display-name"
              className="input"
              value={displayName}
              onChange={(event) => setDisplayName(event.target.value)}
              placeholder="Contoh: Budi"
              maxLength={100}
              autoComplete="nickname"
              required
              disabled={busy}
            />
          </div>

          <div className="field">
            <label htmlFor="phone-number">Nomor telepon (opsional)</label>
            <input
              id="phone-number"
              className="input"
              value={phone}
              onChange={(event) => setPhone(event.target.value)}
              placeholder="+628123456789"
              inputMode="tel"
              maxLength={20}
              autoComplete="tel"
              disabled={busy}
            />
            <span className="hint">
              Format E.164. Nomor baru terverifikasi setelah alur OTP di Pengaturan berhasil.
            </span>
          </div>

          <div className="field">
            <label htmlFor="api-url">URL backend</label>
            <input
              id="api-url"
              className="input"
              value={apiUrl}
              onChange={(event) => setApiUrl(event.target.value)}
              placeholder="https://api.contoh.com"
              inputMode="url"
              autoCapitalize="none"
              autoCorrect="off"
              spellCheck={false}
              disabled={busy}
            />
            <span className="hint">
              Origin backend Go (HTTP/HTTPS). Untuk deployment Vercel, isi URL backend publik
              yang mengizinkan origin ini di <code>ALLOWED_ORIGINS</code> (WebSocket otomatis
              memakai WSS untuk URL HTTPS).
            </span>
          </div>

          <button className="btn btn-primary btn-block" type="submit" disabled={busy}>
            {busy ? <Loader2 size={16} className="spin" aria-hidden /> : null}
            {busy ? 'Membuat akun…' : 'Buat akun di perangkat ini'}
          </button>
        </form>

        <p className="hint" style={{ marginTop: 16, marginBottom: 0 }}>
          Akun prototipe tersimpan lokal dan belum punya alur login ulang; menghapus data
          situs akan menghilangkan akses ke akun ini.
        </p>
      </div>
    </main>
  );
}
