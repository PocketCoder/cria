import React, { useState, useRef } from 'react';
const SPARKS = [0, 60, 120, 180, 240, 300];
export function TaskCheck({ checked = false, onChange, size = 18, celebrate = true, style, ...rest }) {
  const [hov, setHov] = useState(false);
  const [down, setDown] = useState(false);
  const [burst, setBurst] = useState(0);
  const prev = useRef(checked);
  if (prev.current !== checked) { if (checked && celebrate) setBurst((b) => b + 1); prev.current = checked; }
  return (
    <button type="button" role="checkbox" aria-checked={checked} onMouseEnter={() => setHov(true)} onMouseLeave={() => { setHov(false); setDown(false); }}
      onMouseDown={() => setDown(true)} onMouseUp={() => setDown(false)}
      onClick={(e) => { e.stopPropagation(); onChange && onChange(!checked); }}
      style={{ position: 'relative', width: size, height: size, flex: 'none', padding: 0, border: 0, background: 'none', cursor: 'pointer', overflow: 'visible', ...style }} {...rest}>
      {burst ? <span key={'r' + burst} aria-hidden="true" style={{ position: 'absolute', inset: 0, borderRadius: 9999, border: '2px solid var(--color-primary)', animation: 'cria-ring-burst var(--duration-celebrate) var(--spring-smooth) forwards', pointerEvents: 'none' }} /> : null}
      {burst ? SPARKS.map((a, i) => <span key={'s' + burst + i} aria-hidden="true" style={{ '--a': a + 'deg', position: 'absolute', left: '50%', top: '50%', width: 3, height: 3, margin: -1.5, borderRadius: 9999, background: i % 2 ? 'var(--priority-3)' : 'var(--color-primary)', opacity: 0, animation: 'cria-spark var(--duration-celebrate) var(--spring-smooth) 60ms forwards', pointerEvents: 'none' }} />) : null}
      <span key={'c' + burst} style={{ position: 'absolute', inset: 0, borderRadius: 9999, boxSizing: 'border-box', display: 'flex', alignItems: 'center', justifyContent: 'center',
        border: '1.5px solid ' + (checked || hov ? 'var(--color-primary)' : 'var(--color-muted-foreground)'),
        opacity: checked || hov ? 1 : 0.55, backgroundColor: checked ? 'var(--color-primary)' : hov ? 'color-mix(in oklch, var(--color-primary) 12%, transparent)' : 'transparent',
        transform: down ? 'scale(0.85)' : hov && !checked ? 'scale(1.08)' : 'scale(1)',
        animation: burst ? 'cria-check-pop var(--duration-pop) var(--spring-smooth)' : 'none',
        transition: 'background-color 160ms ease, border-color 160ms ease, opacity 160ms ease, transform 200ms var(--spring-bouncy)' }}>
        {checked || hov ? (
          <svg viewBox="0 0 24 24" width={size * 0.62} height={size * 0.62} fill="none" stroke={checked ? 'var(--color-primary-foreground)' : 'var(--color-primary)'} strokeWidth="3.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"
            style={{ opacity: checked ? 1 : 0.6 }}><path d="M5 13l4 4L19 7" strokeDasharray="24" style={{ animation: burst && checked ? 'cria-tick-draw 280ms var(--spring-smooth) 80ms backwards' : 'none' }} /></svg>
        ) : null}
      </span>
    </button>
  );
}
