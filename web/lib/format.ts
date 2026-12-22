import { ApiError, apiBaseUrl } from './api';
import type { ConnectionState, MessageStatus } from './types';

const ERROR_CODE_LABELS: Record<string, string> = {
  invalid_request: 'Permintaan tidak valid.',
  invalid_phone: 'Nomor harus format E.164, contoh +628123456789.',
  registration_failed: 'Akun tidak dapat dibuat oleh server.',
  unauthorized: 'Sesi tidak valid atau sudah kedaluwarsa. Akun prototipe ini terikat ke perangkat dan belum ada alur login ulang.',
  rate_limited: 'Terlalu banyak percobaan. Coba lagi sebentar lagi.',
  verification_provider_unconfigured:
    'Verifikasi nomor belum tersedia karena provider OTP belum dikonfigurasi di backend.',
  verification_provider_error: 'Provider verifikasi gagal memproses permintaan.',
  invalid_code: 'Kode verifikasi salah atau belum disetujui.',
  phone_mismatch: 'Nomor telepon tidak cocok dengan akun ini.',
  invalid_status: 'Status pesan tidak valid.',
  message_not_found: 'Pesan tidak ditemukan di server atau transisi status ditolak.',
  batch_too_large: 'Batch pesan melebihi batas server.',
  unknown_recipient: 'Penerima tidak ditemukan di server. Periksa Account ID kontak.',
  id_conflict: 'ID pesan bentrok dengan pesan lain di server.',
  invalid_message: 'Format pesan ditolak oleh server.',
  invalid_limit: 'Parameter limit tidak valid.',
  invalid_cursor: 'Cursor sinkronisasi tidak valid.',
  server_error: 'Terjadi kesalahan pada server. Coba lagi.',
  network_error: 'Tidak dapat terhubung ke backend.',
};

export function describeErrorCode(code: string): string {
  return ERROR_CODE_LABELS[code] ?? `Kesalahan server: ${code}`;
}

export function friendlyError(error: unknown): string {
  if (error instanceof ApiError) {
    const mapped = ERROR_CODE_LABELS[error.code];
    if (mapped) return mapped;
    if (error.status === 401) return ERROR_CODE_LABELS.unauthorized;
    return error.message || `Permintaan gagal (HTTP ${error.status}).`;
  }
  if (error instanceof Error) return error.message;
  return String(error);
}

export function connectionLabel(state: ConnectionState): string {
  switch (state) {
    case 'connected':
      return 'Terhubung ke server';
    case 'connecting':
      return 'Menghubungkan…';
    case 'reconnecting':
      return 'Menyambung ulang…';
    case 'offline':
      return 'Offline';
    case 'error':
      return 'Gangguan koneksi';
    default:
      return 'Belum terhubung';
  }
}

export function statusLabel(status: MessageStatus): string {
  switch (status) {
    case 'QUEUED_LOCAL':
      return 'Diantrekan di perangkat';
    case 'RELAYED_MESH':
      return 'Diteruskan lewat mesh';
    case 'SENT_SERVER':
      return 'Terkirim ke server';
    case 'DELIVERED':
      return 'Diterima perangkat tujuan';
    case 'READ':
      return 'Sudah dibaca';
  }
}

export function formatTime(iso: string): string {
  const date = new Date(iso);
  if (Number.isNaN(date.getTime())) return '';
  return new Intl.DateTimeFormat('id-ID', {
    hour: '2-digit',
    minute: '2-digit',
  }).format(date);
}

export function shortId(id: string): string {
  return id.length > 13 ? `${id.slice(0, 8)}…${id.slice(-4)}` : id;
}

export function avatarInitial(name: string): string {
  const trimmed = name.trim();
  if (!trimmed) return '?';
  return trimmed.charAt(0).toUpperCase();
}

export function apiHost(): string {
  try {
    return new URL(apiBaseUrl()).host;
  } catch {
    return apiBaseUrl();
  }
}

export async function copyText(text: string): Promise<boolean> {
  try {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      return true;
    }
  } catch {
    // Fall back to the legacy selection-based copy below.
  }
  try {
    const area = document.createElement('textarea');
    area.value = text;
    area.setAttribute('readonly', '');
    area.style.position = 'fixed';
    area.style.opacity = '0';
    document.body.appendChild(area);
    area.select();
    const ok = document.execCommand('copy');
    document.body.removeChild(area);
    return ok;
  } catch {
    return false;
  }
}
