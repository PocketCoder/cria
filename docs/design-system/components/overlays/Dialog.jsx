import React from 'react';
import { Icon } from '../core/Icon.jsx';
export function Dialog({ open = true, onClose, title, width = 512, glass = true, fixed = false, align = 'top', children, style }) {
  if (!open) return null;
  return (
    <div onClick={onClose} style={{ position: fixed ? 'fixed' : 'absolute', inset: 0, zIndex: 50, display: 'flex', justifyContent: 'center',
      alignItems: align === 'top' ? 'flex-start' : 'center', paddingTop: align === 'top' ? 96 : 16, padding: align === 'top' ? '96px 16px 16px' : 16, background: 'rgba(0,0,0,0.5)', animation: 'cria-fade-in 180ms ease-out' }}>
      <div onClick={(e) => e.stopPropagation()} style={{ width: '100%', maxWidth: width, boxSizing: 'border-box', borderRadius: 8, padding: 16, boxShadow: 'var(--shadow-lg)',
        background: glass ? 'var(--glass-bg)' : 'var(--color-card)', backdropFilter: glass ? 'blur(var(--glass-blur))' : undefined, WebkitBackdropFilter: glass ? 'blur(var(--glass-blur))' : undefined,
        border: '1px solid ' + (glass ? 'var(--glass-border)' : 'var(--color-border)'), animation: 'cria-dialog-in 280ms var(--spring-soft)', ...style }}>
        {title ? (
          <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', marginBottom: 12 }}>
            <h2 style={{ margin: 0, fontSize: 14, fontWeight: 600 }}>{title}</h2>
            <button type="button" aria-label="Close" onClick={onClose} style={{ border: 0, background: 'none', padding: 4, borderRadius: 4, cursor: 'pointer', color: 'var(--color-muted-foreground)', display: 'flex' }}><Icon name="x" size={16} /></button>
          </div>
        ) : null}
        {children}
      </div>
    </div>
  );
}
