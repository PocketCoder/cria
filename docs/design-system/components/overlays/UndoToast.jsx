import React, { useEffect, useState } from 'react';
import { Icon } from '../core/Icon.jsx';
export function UndoToast({ message, onUndo, duration = 5000, style }) {
  const [p, setP] = useState(1);
  useEffect(() => {
    const start = Date.now(); let raf;
    const tick = () => { const v = Math.max(0, 1 - (Date.now() - start) / duration); setP(v); if (v > 0) raf = requestAnimationFrame(tick); };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [duration, message]);
  return (
    <div role="status" style={{ display: 'flex', flexDirection: 'column', borderRadius: 6, border: '1px solid var(--color-border)', background: 'var(--color-card)', boxShadow: 'var(--shadow-lg)', overflow: 'hidden', animation: 'cria-toast-up 340ms var(--spring-soft)', ...style }}>
      <div style={{ display: 'flex', alignItems: 'center', gap: 12, padding: '8px 12px', fontSize: 12 }}>
        <span style={{ maxWidth: 256, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', color: 'var(--color-foreground)' }}>{message}</span>
        <button type="button" onClick={onUndo} style={{ display: 'flex', alignItems: 'center', gap: 4, flexShrink: 0, border: 0, background: 'none', padding: 0, fontFamily: 'inherit', fontSize: 12, fontWeight: 500, color: 'var(--color-primary)', cursor: 'pointer' }}>
          <Icon name="undo-2" size={14} />Undo
        </button>
      </div>
      <div style={{ height: 2, background: 'var(--color-border)' }}><div style={{ height: '100%', width: (p * 100) + '%', background: 'var(--color-primary)' }} /></div>
    </div>
  );
}
