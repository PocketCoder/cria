import React from 'react';
export function Sheet({ open = true, onClose, title, background = 'card', fixed = false, maxHeight = '88%', children, style }) {
  if (!open) return null;
  const pos = fixed ? 'fixed' : 'absolute';
  return (
    <div role="dialog" aria-modal="true" style={{ position: pos, inset: 0, zIndex: 40, display: 'flex', flexDirection: 'column', justifyContent: 'flex-end' }}>
      <div onClick={onClose} style={{ position: 'absolute', inset: 0, background: 'var(--overlay-backdrop)', backdropFilter: 'blur(4px)', WebkitBackdropFilter: 'blur(4px)', animation: 'cria-fade-in 200ms ease-out' }} />
      <div style={{ position: 'relative', zIndex: 1, display: 'flex', flexDirection: 'column', maxHeight, borderRadius: '16px 16px 0 0', paddingTop: 8,
        background: background === 'card' ? 'var(--sheet-bg)' : 'var(--sheet-bg-grouped)', boxShadow: 'var(--shadow-sheet)', borderTop: '1px solid var(--sheet-border)',
        animation: 'cria-sheet-up 350ms var(--spring-snappy)', ...style }}>
        <div style={{ margin: '0 auto 8px', width: 36, height: 4, flexShrink: 0, borderRadius: 9999, background: 'color-mix(in oklch, var(--color-muted-foreground) 30%, transparent)' }} />
        {title ? <div style={{ padding: '2px 12px 10px', textAlign: 'center', fontSize: 14, fontWeight: 600, color: 'var(--color-muted-foreground)', overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>{title}</div> : null}
        <div style={{ minHeight: 0, overflowY: 'auto' }}>{children}</div>
      </div>
    </div>
  );
}
