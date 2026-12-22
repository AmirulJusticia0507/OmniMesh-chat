'use client';

import { Check, Copy } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { copyText } from '@/lib/format';
import { toast } from './toast';

export function CopyButton({
  value,
  label,
  className = 'btn btn-secondary btn-sm',
}: {
  value: string;
  label?: string;
  className?: string;
}) {
  const [copied, setCopied] = useState(false);
  const timer = useRef<ReturnType<typeof setTimeout> | null>(null);

  useEffect(() => {
    return () => {
      if (timer.current) clearTimeout(timer.current);
    };
  }, []);

  const onCopy = async () => {
    const ok = await copyText(value);
    if (ok) {
      setCopied(true);
      toast({
        kind: 'success',
        text: label ? `${label} disalin ke clipboard.` : 'Disalin ke clipboard.',
      });
      if (timer.current) clearTimeout(timer.current);
      timer.current = setTimeout(() => setCopied(false), 1800);
    } else {
      toast({ kind: 'error', text: 'Gagal menyalin otomatis. Salin nilainya secara manual.' });
    }
  };

  return (
    <button
      type="button"
      className={className}
      onClick={() => void onCopy()}
      aria-label={label ? `Salin ${label}` : 'Salin'}
    >
      {copied ? <Check size={14} aria-hidden /> : <Copy size={14} aria-hidden />}
      {copied ? 'Disalin' : 'Salin'}
    </button>
  );
}
