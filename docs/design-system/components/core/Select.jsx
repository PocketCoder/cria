import React, { useState, useRef, useEffect } from 'react';
import { Icon } from './Icon.jsx';
export function Select({ value, onValueChange, options = [], placeholder = 'Select…', variant = 'default', style }) {
  const [open, setOpen] = useState(false);
  const ref = useRef(null);
  useEffect(() => {
    if (!open) return;
    const h = (e) => { if (ref.current && !ref.current.contains(e.target)) setOpen(false); };
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, [open]);
  const cur = options.find((o) => o.value === value);
  const ghost = variant === 'ghost';
  return (
    <div ref={ref} style={{ position: 'relative', display: ghost ? 'inline-block' : 'block', ...style }}>
      <button type="button" onClick={() => setOpen(!open)}
        style={{ display: 'flex', width: ghost ? 'auto' : '100%', height: ghost ? 'auto' : 32, alignItems: 'center', justifyContent: 'space-between', gap: 6,
          borderRadius: ghost ? 8 : 6, border: ghost ? 0 : '1px solid var(--color-border)', background: ghost ? 'transparent' : 'var(--color-background)',
          padding: '6px 8px', fontSize: 14, fontWeight: ghost ? 500 : 400, fontFamily: 'inherit', cursor: 'pointer',
          color: cur ? 'var(--color-foreground)' : 'var(--color-muted-foreground)' }}>
        <span style={{ display: 'flex', alignItems: 'center', gap: 8, minWidth: 0 }}>
          {cur && cur.color ? <span style={{ width: 10, height: 10, borderRadius: 9999, background: cur.color, flexShrink: 0 }} /> : null}
          <span style={{ overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>{cur ? cur.label : placeholder}</span>
        </span>
        <Icon name="chevron-down" size={14} color="var(--color-muted-foreground)" />
      </button>
      {open ? (
        <div role="listbox" style={{ position: 'absolute', zIndex: 50, top: 'calc(100% + 4px)', left: 0, minWidth: '100%', width: 'max-content', maxHeight: 256, overflowY: 'auto',
          borderRadius: 6, border: '1px solid var(--color-border)', background: 'var(--color-card)', color: 'var(--color-card-foreground)', boxShadow: 'var(--shadow-md)', padding: 4, boxSizing: 'border-box' }}>
          {options.map((o) => <SelectItem key={o.value} option={o} selected={o.value === value} onPick={() => { onValueChange && onValueChange(o.value); setOpen(false); }} />)}
        </div>
      ) : null}
    </div>
  );
}
function SelectItem({ option, selected, onPick }) {
  const [hov, setHov] = useState(false);
  return (
    <div role="option" aria-selected={selected} onClick={onPick} onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)}
      style={{ position: 'relative', display: 'flex', alignItems: 'center', gap: 8, borderRadius: 4, padding: '6px 8px 6px 32px', fontSize: 14, cursor: 'default',
        background: hov ? 'var(--color-muted)' : 'transparent' }}>
      <span style={{ position: 'absolute', left: 8 }}>{selected ? <Icon name="check" size={14} /> : null}</span>
      {option.color ? <span style={{ width: 10, height: 10, borderRadius: 9999, background: option.color, flexShrink: 0 }} /> : null}
      {option.label}
    </div>
  );
}
