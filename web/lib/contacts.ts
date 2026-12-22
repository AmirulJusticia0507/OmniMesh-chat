export interface PickedPhoneContact {
  name: string;
  phones: string[];
}

interface ContactsManager {
  select(properties: string[], options?: { multiple?: boolean }): Promise<
    Array<{ name?: string[]; tel?: string[] }>
  >;
}

function contactsManager(): ContactsManager | null {
  if (typeof navigator === 'undefined') return null;
  const manager = (navigator as Navigator & { contacts?: ContactsManager }).contacts;
  if (!manager || typeof manager.select !== 'function') return null;
  return manager;
}

export function contactsPickerSupported(): boolean {
  return typeof window !== 'undefined' && window.isSecureContext && contactsManager() !== null;
}

export function contactsPickerUnavailableReason(): string {
  if (typeof window !== 'undefined' && !window.isSecureContext) {
    return 'Ambil kontak HP membutuhkan HTTPS (atau localhost).';
  }
  return 'Browser ini belum mendukung Contact Picker API. Buka di Chrome Android untuk mengambil kontak HP, atau isi nama dan Account ID secara manual.';
}

export async function pickPhoneContacts(): Promise<PickedPhoneContact[]> {
  const manager = contactsManager();
  if (!manager) throw new Error(contactsPickerUnavailableReason());
  // Call select() immediately so the browser still sees the click gesture.
  const picked = await manager.select(['name', 'tel'], { multiple: true });
  const contacts: PickedPhoneContact[] = [];
  for (const entry of picked) {
    const name = (entry.name ?? []).find((value) => value.trim())?.trim() ?? '';
    const phones = (entry.tel ?? [])
      .map((value) => normalizePhone(value))
      .filter((value): value is string => value !== null);
    if (phones.length > 0) {
      contacts.push({ name, phones: Array.from(new Set(phones)) });
    }
  }
  return contacts;
}

/**
 * Converts a phone number from the device address book into E.164 digits.
 * The address book often stores local numbers (e.g. 0812...), so Indonesian
 * numbers are normalized to +62 when the default region is Indonesia or when
 * no explicit country code is present. Other local numbers are skipped because
 * guessing the country code would be unreliable.
 */
export function normalizePhone(raw: string): string | null {
  let value = raw.trim();
  if (!value) return null;
  const hasPlus = value.startsWith('+');
  if (value.startsWith('00')) {
    value = `+${value.slice(2)}`;
  }
  const digits = value.replace(/\D/g, '');
  if (!digits) return null;
  if (hasPlus || value.startsWith('+')) {
    return digits.length >= 8 && digits.length <= 15 ? `+${digits}` : null;
  }
  if (digits.startsWith('0') || digits.startsWith('8')) {
    const national = digits.startsWith('0') ? digits.replace(/^0+/, '') : digits;
    const normalized = `+62${national}`;
    return national.length >= 8 && normalized.length <= 16 ? normalized : null;
  }
  if (digits.startsWith('62')) {
    const normalized = `+${digits}`;
    return normalized.length >= 10 && normalized.length <= 16 ? normalized : null;
  }
  if (digits.length >= 8 && digits.length <= 15) {
    return `+${digits}`;
  }
  return null;
}
