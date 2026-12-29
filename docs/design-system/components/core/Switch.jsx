import React from 'react';
export function Switch({ checked = false, onCheckedChange, disabled, style, ...rest }) {
  return (
    <button type="button" role="switch" aria-checked={checked} disabled={disabled} onClick={() => onCheckedChange && onCheckedChange(!checked)}
      style={{ display: 'inline-flex', alignItems: 'center', flexShrink: 0, width: 38, height: 22, borderRadius: 9999, border: 0, padding: 0,
        background: checked ? 'var(--color-primary)' : 'var(--color-muted-foreground)', cursor: disabled ? 'not-allowed' : 'pointer',
        opacity: disabled ? 0.5 : 1, transition: 'background-color 200ms ease', ...style }} {...rest}>
      <span style={{ display: 'block', width: 18, height: 18, borderRadius: 9999, background: '#fff', boxShadow: '0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)',
        transform: checked ? 'translateX(18px)' : 'translateX(2px)', transition: 'transform 280ms var(--spring-bouncy)' }} />
    </button>
  );
}
