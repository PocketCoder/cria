import React, { useState, useRef, useLayoutEffect } from 'react';
function useIndicator(ref, index, deps) {
  const [box, setBox] = useState(null);
  useLayoutEffect(() => {
    const el = ref.current && ref.current.querySelectorAll('[data-seg]')[index];
    if (!el) { setBox(null); return; }
    const m = () => setBox({ x: el.offsetLeft, y: el.offsetTop, w: el.offsetWidth, h: el.offsetHeight });
    m();
    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(m) : null;
    ro && ro.observe(ref.current);
    return () => ro && ro.disconnect();
  }, [index, ...deps]);
  return box;
}
export function SegmentedControl({ options = [], value, onChange, variant = 'subtle', fill = false, style }) {
  const primary = variant === 'primary';
  const ref = useRef(null);
  const idx = options.findIndex((o) => (typeof o === 'string' ? o : o.value) === value);
  const box = useIndicator(ref, idx, [options.length, fill, variant]);
  const [moved, setMoved] = useState(false);
  return (
    <div ref={ref} style={{ position: 'relative', display: 'flex', alignItems: 'stretch', gap: primary ? 0 : 2, borderRadius: 8, padding: primary ? 0 : 2, overflow: 'hidden', width: fill ? '100%' : 'auto', boxSizing: 'border-box',
      background: primary ? 'transparent' : 'color-mix(in oklch, var(--color-muted) 40%, transparent)', border: primary ? '1px solid var(--color-border)' : '0', ...style }}>
      {box ? <span aria-hidden="true" style={{ position: 'absolute', left: 0, top: box.y, width: box.w, height: box.h, transform: 'translateX(' + box.x + 'px)', borderRadius: primary ? 7 : 6,
        background: primary ? 'var(--color-primary)' : 'var(--color-background)', boxShadow: primary ? 'none' : 'var(--shadow-sm)',
        transition: moved ? 'transform var(--duration-slide) var(--spring-soft), width var(--duration-slide) var(--spring-soft)' : 'none' }} /> : null}
      {options.map((o, i) => {
        const v = typeof o === 'string' ? o : o.value; const l = typeof o === 'string' ? o : o.label; const on = v === value;
        return (
          <button key={v} data-seg="" type="button" onClick={() => { setMoved(true); onChange && onChange(v); }}
            style={{ position: 'relative', zIndex: 1, flex: fill ? 1 : 'none', margin: 0, WebkitAppearance: 'none', appearance: 'none', lineHeight: 1.25, borderRadius: primary ? 7 : 6, border: 0, cursor: 'pointer', fontFamily: 'inherit', fontWeight: 500, transition: 'color 200ms ease',
              padding: primary ? '8px 12px' : '4px 10px', fontSize: primary ? 14 : 12, background: 'transparent',
              color: on ? (primary ? 'var(--color-primary-foreground)' : 'var(--color-foreground)') : 'var(--color-muted-foreground)' }}>{l}</button>);
      })}
    </div>
  );
}
