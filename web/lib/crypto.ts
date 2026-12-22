import { base64UrlEncode, bytesToHex } from './base64';

export interface WebIdentity {
  keyPair: CryptoKeyPair;
  publicKeyBundle: string;
  fingerprint: string;
}

/**
 * Prototype-only identity key. This is NOT Signal Protocol / E2EE session
 * establishment; it only gives the account a real asymmetric key pair and a
 * comparable public-key fingerprint.
 */
export async function generateIdentity(): Promise<WebIdentity> {
  const keyPair = await crypto.subtle.generateKey(
    { name: 'ECDH', namedCurve: 'P-256' },
    true,
    ['deriveBits'],
  );
  return identityFromKeyPair(keyPair);
}

export async function identityFromKeyPair(
  keyPair: CryptoKeyPair,
): Promise<WebIdentity> {
  const spki = new Uint8Array(
    await crypto.subtle.exportKey('spki', keyPair.publicKey),
  );
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', spki));
  const identityKey = base64UrlEncode(spki);
  return {
    keyPair,
    publicKeyBundle: JSON.stringify({
      version: 1,
      protocol: 'webcrypto-p256-prototype',
      identity_key: identityKey,
    }),
    fingerprint: formatFingerprint(bytesToHex(digest)),
  };
}

export function formatFingerprint(hex: string): string {
  return (hex.match(/.{1,4}/g) ?? [hex]).join(' ');
}

export function shortFingerprint(fingerprint: string): string {
  const parts = fingerprint.split(' ');
  if (parts.length <= 6) return fingerprint;
  return `${parts.slice(0, 3).join(' ')} … ${parts.slice(-3).join(' ')}`;
}

export function encodePayload(body: string): string {
  const bytes = new TextEncoder().encode(JSON.stringify({ v: 1, kind: 'text', body }));
  return base64UrlEncode(bytes);
}

export function decodePayload(ciphertext: string): string | null {
  try {
    const normalized = ciphertext.replace(/-/g, '+').replace(/_/g, '/');
    const padded = normalized + '='.repeat((4 - (normalized.length % 4)) % 4);
    const binary = atob(padded);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i += 1) bytes[i] = binary.charCodeAt(i);
    const parsed = JSON.parse(new TextDecoder().decode(bytes)) as {
      v?: number;
      kind?: string;
      body?: unknown;
    };
    if (parsed.v === 1 && parsed.kind === 'text' && typeof parsed.body === 'string') {
      return parsed.body;
    }
    return null;
  } catch {
    return null;
  }
}

export function newMessageId(): string {
  return crypto.randomUUID();
}

export function isValidExpiresAt(value: string | null): boolean {
  return value !== null && new Date(value).getTime() > Date.now();
}
