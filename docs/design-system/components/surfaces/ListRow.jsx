import React, { useState } from 'react';
import { Icon } from '../core/Icon.jsx';
export function ListRow({ icon, iconColor, color, label, detail, chevron, divider, onClick, children, style }) {
  const [hov, setHov] = useState(false);
  return (
    <div role={onClick ? 'button' : undefined} onClick={onClick} onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)}
      style={{ display: 'flex', alignItems: 'center', gap: 12, padding: '12px 16px', fontSize: 14, cursor: onClick ? 'pointer' : 'default', color: 'var(--color-foreground)',
        background: hov && onClick ? 'var(--color-muted)' : 'transparent', borderBottom: divider ? '1px solid var(--color-border)' : 0, transition: 'background-color 120ms ease', ...style }}>
      {icon ? <Icon name={icon} size={18} color={iconColor || 'var(--color-primary)'} /> : color ? <span style={{ width: 10, height: 10, borderRadius: 9999, background: color, flexShrink: 0 }} /> : null}
      <span style={{ flex: 1, minWidth: 0 }}>{children || label}</span>
      {detail != null ? <span style={{ fontSize: 12, color: 'var(--color-muted-foreground)', fontVariantNumeric: 'tabular-nums' }}>{detail}</span> : null}
      {chevron ? <Icon name="chevron-right" size={16} color="var(--color-muted-foreground)" /> : null}
    </div>
  );
}
