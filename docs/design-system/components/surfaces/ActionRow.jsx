import React, { useState } from 'react';
import { Icon } from '../core/Icon.jsx';
export function ActionRow({ icon, label, onClick, chevron, destructive, checked, trailing, style }) {
  const [down, setDown] = useState(false);
  return (
    <button type="button" onClick={onClick} onMouseDown={() => setDown(true)} onMouseUp={() => setDown(false)} onMouseLeave={() => setDown(false)}
      style={{ display: 'flex', width: '100%', alignItems: 'center', gap: 12, padding: '12px 16px', border: 0, textAlign: 'left', fontSize: 16, fontFamily: 'inherit', cursor: 'pointer',
        background: down ? 'var(--color-muted)' : 'transparent', color: destructive ? 'var(--color-destructive)' : 'var(--color-foreground)', ...style }}>
      {icon ? <Icon name={icon} size={20} color={destructive ? 'currentColor' : 'var(--color-muted-foreground)'} /> : null}
      <span style={{ flex: 1 }}>{label}</span>
      {trailing}
      {checked ? <span style={{ color: 'var(--color-primary)' }}>✓</span> : null}
      {chevron ? <Icon name="chevron-right" size={16} color="var(--color-muted-foreground)" /> : null}
    </button>
  );
}
