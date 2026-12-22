'use client';

import { CircleAlert, CircleCheck, Info, X } from 'lucide-react';
import { useEffect, useState } from 'react';

export type ToastKind = 'info' | 'success' | 'error';
export interface ToastPayload {
  kind: ToastKind;
  text: string;
}

type Listener = (payload: ToastPayload) => void;
const listeners = new Set<Listener>();

export function toast(payload: ToastPayload) {
  for (const listener of listeners) listener(payload);
}

export function ToastHost() {
  const [current, setCurrent] = useState<(ToastPayload & { id: number }) | null>(null);

  useEffect(() => {
    let seq = 0;
    let timer: ReturnType<typeof setTimeout> | undefined;
    const listener: Listener = (payload) => {
      setCurrent({ ...payload, id: ++seq });
      if (timer) clearTimeout(timer);
      timer = setTimeout(() => setCurrent(null), 5000);
    };
    listeners.add(listener);
    return () => {
      listeners.delete(listener);
      if (timer) clearTimeout(timer);
    };
  }, []);

  if (!current) return null;
  return (
    <div className={`toast ${current.kind}`} role="status" aria-live="polite">
      {current.kind === 'success' && <CircleCheck size={17} aria-hidden />}
      {current.kind === 'error' && <CircleAlert size={17} aria-hidden />}
      {current.kind === 'info' && <Info size={17} aria-hidden />}
      <span style={{ flex: 1 }}>{current.text}</span>
      <button aria-label="Tutup notifikasi" onClick={() => setCurrent(null)}>
        <X size={16} />
      </button>
    </div>
  );
}
