import React, { useState } from 'react';
import { Icon } from '../core/Icon.jsx';
import { Popover } from '../overlays/Popover.jsx';
export function PickerPill({ icon, label, value, iconColor, onClick, children, popoverWidth = 240, style }) {
  const [hov, setHov] = useState(false);
  const set = value != null && value !== '';
  const btn = (
    <button type="button" onClick={onClick} onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)}
      style={{ display: 'inline-flex', alignItems: 'center', gap: 6, flexShrink: 0, borderRadius: 9999, border: '1px solid var(--color-border)', padding: '6px 12px', fontSize: 12, fontFamily: 'inherit', cursor: 'pointer', whiteSpace: 'nowrap',
        background: set || hov ? 'var(--color-muted)' : 'transparent', color: set ? 'var(--color-foreground)' : 'var(--color-muted-foreground)', transition: 'background-color 150ms', ...style }}>
      {icon ? <Icon name={icon} size={14} color={set && iconColor ? iconColor : 'currentColor'} /> : null}
      <span>{set ? value : label}</span>
    </button>
  );
  if (!children) return btn;
  return <Popover trigger={btn} width={popoverWidth}>{children}</Popover>;
}
