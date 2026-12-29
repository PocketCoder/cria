import React, { useState } from 'react';
import { Icon } from '../core/Icon.jsx';
export function Fab({ icon = 'plus', size = 'lg', disabled, style, ...rest }) {
  const [hov, setHov] = useState(false);
  const [down, setDown] = useState(false);
  const px = size === 'lg' ? 56 : 44;
  return (
    <button type="button" aria-label="Add task" disabled={disabled} onMouseEnter={() => setHov(true)} onMouseLeave={() => { setHov(false); setDown(false); }}
      onMouseDown={() => setDown(true)} onMouseUp={() => setDown(false)}
      style={{ width: px, height: px, display: 'flex', alignItems: 'center', justifyContent: 'center', border: 0, borderRadius: 9999, cursor: 'pointer',
        background: 'var(--color-primary)', color: 'var(--color-primary-foreground)', boxShadow: disabled ? 'none' : hov ? 'var(--shadow-fab-hover)' : 'var(--shadow-fab)',
        filter: hov ? 'brightness(1.06)' : 'none', transform: down ? 'scale(0.94)' : 'scale(1)', opacity: disabled ? 0.4 : 1,
        transition: 'transform 220ms var(--spring-bouncy), box-shadow 140ms ease, filter 140ms ease', ...style }} {...rest}>
      <Icon name={icon} size={size === 'lg' ? 28 : 24} strokeWidth={2.5} style={{ transform: hov ? 'rotate(90deg)' : 'none', transition: 'transform 320ms var(--spring-bouncy)' }} />
    </button>
  );
}
