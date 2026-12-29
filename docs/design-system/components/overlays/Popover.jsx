import React, { useState, useRef, useEffect } from 'react';
export function Popover({ trigger, children, open: openProp, onOpenChange, align = 'start', width, style }) {
  const [inner, setInner] = useState(false);
  const open = openProp !== undefined ? openProp : inner;
  const set = (v) => { setInner(v); onOpenChange && onOpenChange(v); };
  const ref = useRef(null);
  useEffect(() => {
    if (!open) return;
    const h = (e) => { if (ref.current && !ref.current.contains(e.target)) set(false); };
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, [open]);
  return (
    <div ref={ref} style={{ position: 'relative', display: 'inline-block' }}>
      <span onClick={() => set(!open)} style={{ display: 'inline-flex' }}>{trigger}</span>
      {open ? (
        <div style={{ position: 'absolute', zIndex: 50, top: 'calc(100% + 6px)', [align === 'end' ? 'right' : 'left']: 0, width,
          borderRadius: 6, border: '1px solid var(--color-border)', background: 'var(--glass-bg)', backdropFilter: 'blur(var(--glass-blur))', WebkitBackdropFilter: 'blur(var(--glass-blur))',
          color: 'var(--color-card-foreground)', boxShadow: 'var(--shadow-md)', padding: 8, boxSizing: 'border-box', transformOrigin: align === 'end' ? 'top right' : 'top left', animation: 'cria-pop-in 220ms var(--spring-soft)', ...style }}>
          {typeof children === 'function' ? children(() => set(false)) : children}
        </div>
      ) : null}
    </div>
  );
}
export function PopoverItem({ icon, selected, children, onClick }) {
  const [hov, setHov] = useState(false);
  return (
    <button type="button" onClick={onClick} onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)}
      style={{ display: 'flex', width: '100%', alignItems: 'center', gap: 8, borderRadius: 6, padding: '6px 8px', border: 0, textAlign: 'left', fontSize: 14,
        fontFamily: 'inherit', color: 'var(--color-foreground)', cursor: 'pointer', background: hov || selected ? 'var(--color-muted)' : 'transparent', transition: 'background-color 120ms ease' }}>
      {icon}<span style={{ flex: 1 }}>{children}</span>{selected ? <span style={{ color: 'var(--color-primary)' }}>✓</span> : null}
    </button>
  );
}
