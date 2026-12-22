'use client';

import { useCallback, useEffect, useMemo, useState, useSyncExternalStore } from 'react';
import { Loader2, MessageSquare, ShieldAlert, WifiOff } from 'lucide-react';
import { meshStore } from '@/lib/mesh-store';
import type { StoredMessage } from '@/lib/types';
import { ChatPane } from './chat-pane';
import { Onboarding } from './onboarding';
import { PwaManager } from './pwa-manager';
import { SettingsModal } from './settings-modal';
import { Sidebar } from './sidebar';
import { ToastHost, toast } from './toast';

function LoadingScreen() {
  return (
    <main className="auth-wrap">
      <div className="auth-card" style={{ textAlign: 'center' }}>
        <div className="brand-row" style={{ justifyContent: 'center' }}>
          <span className="brand-mark" aria-hidden>
            <MessageSquare size={24} />
          </span>
        </div>
        <h1>Memuat OmniMesh…</h1>
        <p className="lead" style={{ marginBottom: 0 }}>
          Membaca profil dan riwayat lokal dari perangkat ini.
        </p>
        <Loader2
          size={22}
          className="spin"
          aria-hidden
          style={{ marginTop: 18, color: 'var(--accent)' }}
        />
      </div>
    </main>
  );
}

export default function OmniMeshApp() {
  const snapshot = useSyncExternalStore(
    meshStore.subscribe,
    meshStore.getSnapshot,
    meshStore.getSnapshot,
  );
  const [settingsOpen, setSettingsOpen] = useState(false);

  useEffect(() => {
    void meshStore.init();
    window.addEventListener('online', meshStore.handleOnline);
    window.addEventListener('offline', meshStore.handleOffline);
    document.addEventListener('visibilitychange', meshStore.handleVisibility);
    return () => {
      window.removeEventListener('online', meshStore.handleOnline);
      window.removeEventListener('offline', meshStore.handleOffline);
      document.removeEventListener('visibilitychange', meshStore.handleVisibility);
    };
  }, []);

  useEffect(() => {
    const notice = snapshot.notice;
    if (!notice) return;
    toast({ kind: notice.kind, text: notice.text });
    meshStore.dismissNotice();
  }, [snapshot.notice]);

  const closeSettings = useCallback(() => setSettingsOpen(false), []);

  const profile = snapshot.profile;
  const activeContact = useMemo(
    () => snapshot.contacts.find((contact) => contact.id === snapshot.activePeerId) ?? null,
    [snapshot.contacts, snapshot.activePeerId],
  );

  const activeMessages = useMemo<StoredMessage[]>(() => {
    if (!profile || !activeContact) return [];
    return Object.values(snapshot.messages).filter(
      (message) =>
        (message.senderId === profile.userId && message.recipientId === activeContact.id) ||
        (message.senderId === activeContact.id && message.recipientId === profile.userId),
    );
  }, [snapshot.messages, profile, activeContact]);

  if (!snapshot.initialized) {
    return (
      <>
        <LoadingScreen />
        <ToastHost />
      </>
    );
  }

  if (!profile) {
    return (
      <>
        <Onboarding
          onRegister={async (input) => {
            await meshStore.register(input);
          }}
        />
        <ToastHost />
        <PwaManager />
      </>
    );
  }

  return (
    <>
      <div className={`app-shell ${activeContact ? 'chat-open' : ''}`}>
        <Sidebar
          snapshot={snapshot}
          profile={profile}
          activePeerId={activeContact?.id ?? null}
          onOpenSettings={() => setSettingsOpen(true)}
        />

        <div className="chat-column">
          {!snapshot.online && (
            <div className="offline-banner" role="status">
              <WifiOff size={13} aria-hidden style={{ verticalAlign: '-2px', marginRight: 6 }} />
              Offline — pesan baru masuk antrean lokal dan dikirim otomatis saat koneksi kembali.
            </div>
          )}

          {activeContact ? (
            <ChatPane
              profile={profile}
              contact={activeContact}
              messages={activeMessages}
              onBack={() => meshStore.selectPeer(null)}
            />
          ) : (
            <section className="chat-pane" aria-label="Pilih percakapan">
              <div className="empty-state">
                <MessageSquare size={38} aria-hidden style={{ opacity: 0.65 }} />
                <h2>Pilih kontak untuk mulai chat</h2>
                <p>
                  Tambahkan kontak memakai Account ID dari perangkat lain, lalu kirim pesan.
                  Semua pesan disimpan lokal terlebih dahulu.
                </p>
                <div
                  className="alert alert-info"
                  style={{ textAlign: 'left', marginTop: 16, display: 'flex', gap: 8 }}
                >
                  <ShieldAlert size={16} aria-hidden style={{ flex: 'none', marginTop: 2 }} />
                  <span>
                    Prototipe web ini <strong>bukan E2EE</strong>. Isi pesan dikirim sebagai
                    base64url payload yang dapat dibaca server. Fitur nearby/BLE mesh hanya
                    tersedia di aplikasi Flutter native.
                  </span>
                </div>
              </div>
            </section>
          )}
        </div>
      </div>

      {settingsOpen && (
        <SettingsModal
          profile={profile}
          online={snapshot.online}
          syncing={snapshot.syncing}
          onClose={closeSettings}
        />
      )}
      <ToastHost />
      <PwaManager />
    </>
  );
}
