import React, { useState } from 'react';
export function Input({ style, icon, size = 'default', ...rest }) {
  const [focus, setFocus] = useState(false);
  const h = size === 'sm' ? 32 : 40;
  const field = (
    <input {...rest} onFocus={(e) => { setFocus(true); rest.onFocus && rest.onFocus(e); }} onBlur={(e) => { setFocus(false); rest.onBlur && rest.onBlur(e); }}
      style={{ display: 'flex', height: h, width: '100%', boxSizing: 'border-box', borderRadius: 6, border: '1px solid var(--color-border)',
        background: 'var(--color-input)', color: 'var(--color-foreground)', padding: icon ? '8px 12px 8px 36px' : '8px 12px', fontSize: 14,
        fontFamily: 'inherit', letterSpacing: 'inherit', outline: 'none',
        boxShadow: focus ? '0 0 0 2px var(--color-background), 0 0 0 4px var(--color-ring)' : 'none', ...(rest.disabled ? { opacity: 0.5, cursor: 'not-allowed' } : null), ...style }} />
  );
  if (!icon) return field;
  return (
    <div style={{ position: 'relative', width: '100%' }}>
      <span style={{ position: 'absolute', left: 12, top: '50%', transform: 'translateY(-50%)', color: 'var(--color-muted-foreground)', display: 'flex', pointerEvents: 'none' }}>{icon}</span>
      {field}
    </div>
  );
}
