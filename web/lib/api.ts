import type { WireMessage } from './types';

export class ApiError extends Error {
  status: number;
  code: string;
  constructor(status: number, code: string, message: string) {
    super(message);
    this.name = 'ApiError';
    this.status = status;
    this.code = code;
  }
}

const API_URL_STORAGE_KEY = 'omnimesh.apiBaseUrl';
const FALLBACK_API_URL = 'http://localhost:18081';
const LEGACY_LOCAL_API_URL = 'http://localhost:18080';

export function defaultApiBaseUrl(): string {
  return (process.env.NEXT_PUBLIC_API_URL ?? FALLBACK_API_URL).replace(/\/+$/, '');
}

export function apiBaseUrl(): string {
  if (typeof window !== 'undefined') {
    try {
      const saved = window.localStorage.getItem(API_URL_STORAGE_KEY);
      if (saved) {
        const normalized = saved.replace(/\/+$/, '');
        const configured = defaultApiBaseUrl();
        if (normalized === LEGACY_LOCAL_API_URL && configured !== LEGACY_LOCAL_API_URL) {
          window.localStorage.setItem(API_URL_STORAGE_KEY, configured);
          return configured;
        }
        return normalized;
      }
    } catch {
      // Storage may be unavailable in private/restricted contexts.
    }
  }
  return defaultApiBaseUrl();
}

export function saveApiBaseUrl(raw: string): string {
  let url: URL;
  try {
    url = new URL(raw.trim());
  } catch {
    throw new Error('URL backend tidak valid. Contoh: https://api.contoh.com');
  }
  if (url.protocol !== 'http:' && url.protocol !== 'https:') {
    throw new Error('URL backend harus diawali http:// atau https://.');
  }
  if (url.pathname !== '/' || url.search || url.hash) {
    throw new Error('URL backend hanya boleh berisi origin, contoh https://api.contoh.com.');
  }
  const normalized = url.origin;
  if (typeof window !== 'undefined') {
    try {
      window.localStorage.setItem(API_URL_STORAGE_KEY, normalized);
    } catch {
      throw new Error('Tidak dapat menyimpan URL backend di perangkat ini.');
    }
  }
  return normalized;
}

async function request<T>(
  baseUrl: string,
  path: string,
  options: RequestInit & { token?: string | null } = {},
): Promise<T> {
  const { token, headers, ...init } = options;
  let response: Response;
  try {
    response = await fetch(`${baseUrl}${path}`, {
      ...init,
      headers: {
        'Content-Type': 'application/json',
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
        ...(headers ?? {}),
      },
      signal: AbortSignal.timeout(15000),
    });
  } catch (error) {
    const detail = error instanceof Error ? error.message : String(error);
    throw new ApiError(0, 'network_error', `Tidak dapat terhubung ke server: ${detail}`);
  }
  let body: unknown = null;
  try {
    body = await response.json();
  } catch {
    body = null;
  }
  if (!response.ok) {
    const parsed = body as { error?: { code?: string; message?: string } } | null;
    throw new ApiError(
      response.status,
      parsed?.error?.code ?? 'request_failed',
      parsed?.error?.message ?? `Permintaan gagal (HTTP ${response.status})`,
    );
  }
  return body as T;
}

export interface RegisterResponse {
  access_token: string;
  token_type: string;
  expires_in: number;
  user: {
    user_id: string;
    display_name: string;
    phone_number?: string;
    phone_verified: boolean;
    public_key_bundle: unknown;
    created_at: string;
  };
}

export function registerUser(
  baseUrl: string,
  payload: {
    display_name: string;
    phone_number?: string;
    public_key_bundle: unknown;
  },
): Promise<RegisterResponse> {
  return request<RegisterResponse>(baseUrl, '/api/v1/users', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
}

export interface SyncBatchResult {
  results: Array<{
    message_id: string;
    result: string;
    code?: string;
  }>;
}

export function syncBatch(
  baseUrl: string,
  token: string,
  messages: WireMessage[],
): Promise<SyncBatchResult> {
  return request<SyncBatchResult>(baseUrl, '/api/v1/messages/sync-batch', {
    method: 'POST',
    token,
    body: JSON.stringify({ messages }),
  });
}

export interface PendingResponse {
  messages: WireMessage[];
  next_cursor: string;
}

export function fetchPending(
  baseUrl: string,
  token: string,
  cursor?: string,
): Promise<PendingResponse> {
  const query = new URLSearchParams({ limit: '100' });
  if (cursor) query.set('cursor', cursor);
  return request<PendingResponse>(
    baseUrl,
    `/api/v1/messages/pending?${query.toString()}`,
    { token },
  );
}

export function sendStatus(
  baseUrl: string,
  token: string,
  messageId: string,
  status: 'DELIVERED' | 'READ',
): Promise<{ message_id: string; status: string }> {
  return request(baseUrl, `/api/v1/messages/${messageId}/status`, {
    method: 'POST',
    token,
    body: JSON.stringify({ status }),
  });
}

export interface ContactMatch {
  user_id: string;
  display_name: string;
  phone_number: string;
}

export function lookupContacts(
  baseUrl: string,
  token: string,
  phoneNumbers: string[],
): Promise<{ matches: ContactMatch[] }> {
  return request<{ matches: ContactMatch[] }>(baseUrl, '/api/v1/contacts/lookup', {
    method: 'POST',
    token,
    body: JSON.stringify({ phone_numbers: phoneNumbers }),
  });
}

export function startPhoneVerification(
  baseUrl: string,
  token: string,
  phone: string,
): Promise<{ status: string }> {
  return request(baseUrl, '/api/v1/phone-verifications', {
    method: 'POST',
    token,
    body: JSON.stringify({ phone_number: phone }),
  });
}

export function confirmPhoneVerification(
  baseUrl: string,
  token: string,
  phone: string,
  code: string,
): Promise<{ status: string }> {
  return request(baseUrl, '/api/v1/phone-verifications/current/confirm', {
    method: 'POST',
    token,
    body: JSON.stringify({ phone_number: phone, code }),
  });
}

export function deleteAccount(
  baseUrl: string,
  token: string,
): Promise<{ status: string }> {
  return request(baseUrl, '/api/v1/users/me', { method: 'DELETE', token });
}
