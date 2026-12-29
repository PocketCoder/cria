import React, { useState } from 'react';
import { Icon } from '../core/Icon.jsx';
export function NavItem({ icon, color, label, count, selected, onClick, depth = 0, touch = false, style }) {
  const [hov, setHov] = useState(false);
  return (
    <button type="button" onClick={onClick} onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)}
      style={{ display: 'flex', width: '100%', alignItems: 'center', gap: touch ? 12 : 8, borderRadius: touch ? 8 : 6, padding: touch ? '10px 8px' : '6px 8px', paddingLeft: 8 + depth * 14,
        border: 0, textAlign: 'left', fontSize: 14, fontFamily: 'inherit', cursor: 'pointer', color: 'var(--color-foreground)', fontWeight: selected ? 500 : 400,
        background: selected || hov ? (touch ? 'color-mix(in oklch, var(--color-accent) 10%, transparent)' : 'var(--color-muted)') : 'transparent', ...style }}>
      {icon ? <Icon name={icon} size={touch ? 16 : 14} color={touch && icon === 'star' ? 'var(--color-primary)' : 'var(--color-muted-foreground)'} />
        : <span aria-hidden="true" style={{ width: touch ? 12 : 8, height: touch ? 12 : 8, flexShrink: 0, borderRadius: 9999, background: color || 'var(--color-muted-foreground)', border: touch ? '1px solid var(--color-border)' : 0, boxSizing: 'border-box' }} />}
      <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>{label}</span>
      {count ? <span style={{ fontSize: touch ? 11 : 10, color: 'var(--color-muted-foreground)', fontVariantNumeric: 'tabular-nums' }}>{count}</span> : null}
    </button>
  );
}
