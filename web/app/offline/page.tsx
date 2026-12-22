import type { Metadata } from 'next';
import Link from 'next/link';

export const metadata: Metadata = {
  title: 'Offline — OmniMesh Chat',
};

export default function OfflinePage() {
  return (
    <main className="auth-wrap">
      <div className="auth-card" style={{ textAlign: 'center' }}>
        <div className="brand-row" style={{ justifyContent: 'center' }}>
          <span className="brand-mark">M</span>
        </div>
        <h1>Sedang offline</h1>
        <p className="lead">
          Halaman ini belum tersimpan di cache. Buka OmniMesh sekali saat online agar
          aplikasi dan riwayat lokal tersedia untuk mode offline.
        </p>
        <Link href="/" className="btn btn-primary btn-block">
          Coba buka OmniMesh
        </Link>
      </div>
    </main>
  );
}
