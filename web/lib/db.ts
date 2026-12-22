import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { Contact, Profile, StoredMessage } from './types';

interface OmniMeshDB extends DBSchema {
  profile: { key: string; value: Profile };
  vault: { key: string; value: CryptoKeyPair };
  contacts: { key: string; value: Contact };
  messages: {
    key: string;
    value: StoredMessage;
    indexes: { 'by-recipient': string; 'by-sender': string };
  };
}

let dbPromise: Promise<IDBPDatabase<OmniMeshDB>> | null = null;

export function openMeshDb(): Promise<IDBPDatabase<OmniMeshDB>> {
  if (!dbPromise) {
    dbPromise = openDB<OmniMeshDB>('omnimesh-web', 1, {
      upgrade(db) {
        db.createObjectStore('profile');
        db.createObjectStore('vault');
        db.createObjectStore('contacts', { keyPath: 'id' });
        const messages = db.createObjectStore('messages', { keyPath: 'id' });
        messages.createIndex('by-recipient', 'recipientId');
        messages.createIndex('by-sender', 'senderId');
      },
    });
  }
  return dbPromise;
}

export async function clearLocalData(): Promise<void> {
  const db = await openMeshDb();
  await Promise.all([
    db.clear('profile'),
    db.clear('vault'),
    db.clear('contacts'),
    db.clear('messages'),
  ]);
}
