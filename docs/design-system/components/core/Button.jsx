import React, { useState } from 'react';
const SIZES = {
  default: { height: 40, padding: '8px 16px', fontSize: 14 },
  sm: { height: 32, padding: '0 12px', fontSize: 12 },
  lg: { height: 44, padding: '0 24px', fontSize: 14 },
  icon: { height: 40, width: 40, padding: 0, fontSize: 14 },
};
export function Button({ variant = 'default', size = 'default', disabled, style, children, ...rest }) {
  const [hov, setHov] = useState(false);
  const [down, setDown] = useState(false);
  const V = {
    default: { background: 'var(--color-primary)', color: 'var(--color-primary-foreground)', border: '1px solid transparent', opacity: hov ? 0.9 : 1 },
    outline: { background: hov ? 'var(--color-muted)' : 'transparent', color: 'var(--color-foreground)', border: '1px solid var(--color-border)' },
    ghost: { background: hov ? 'var(--color-muted)' : 'transparent', color: 'var(--color-foreground)', border: '1px solid transparent' },
    glass: { background: 'var(--glass-bg)', backdropFilter: 'blur(var(--glass-blur))', WebkitBackdropFilter: 'blur(var(--glass-blur))', color: 'var(--color-foreground)', border: '1px solid var(--glass-border)', opacity: hov ? 0.9 : 1 },
    destructive: { background: 'var(--color-destructive)', color: 'var(--color-destructive-foreground)', border: '1px solid transparent', opacity: hov ? 0.9 : 1 },
  }[variant];
  return (
    <button type="button" disabled={disabled} onMouseEnter={() => setHov(true)} onMouseLeave={() => { setHov(false); setDown(false); }} onMouseDown={() => setDown(true)} onMouseUp={() => setDown(false)}
      style={{ display: 'inline-flex', alignItems: 'center', justifyContent: 'center', gap: 8, whiteSpace: 'nowrap', borderRadius: 6,
        fontFamily: 'inherit', fontWeight: 500, letterSpacing: 'inherit', cursor: disabled ? 'default' : 'pointer', transition: 'background-color 150ms, opacity 150ms, transform 180ms var(--spring-bouncy)', transform: down && !disabled ? 'scale(var(--press-scale-subtle))' : 'scale(1)',
        ...SIZES[size], ...V, ...(disabled ? { opacity: 0.5, pointerEvents: 'none' } : null), ...style }} {...rest}>
      {children}
    </button>
  );
}
