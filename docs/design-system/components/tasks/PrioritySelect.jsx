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

import { Icon } from '../core/Icon.jsx';
import { Popover, PopoverItem } from '../overlays/Popover.jsx';
export const PRIORITY_META = [
  { value: 0, label: 'None', color: 'var(--color-muted-foreground)' },
  { value: 1, label: 'Low', color: 'var(--priority-1)' },
  { value: 2, label: 'Medium', color: 'var(--priority-2)' },
  { value: 3, label: 'High', color: 'var(--priority-3)' },
  { value: 4, label: 'Urgent', color: 'var(--priority-4)' },
  { value: 5, label: 'Critical', color: 'var(--priority-5)' },
];
export function PrioritySelect({ value = 0, onChange, variant = 'segmented', compact = false, style }) {
  if (variant === 'pill') {
    const m = PRIORITY_META[value] || PRIORITY_META[0];
    const set = value > 0;
    return (
      <Popover width={160} style={{ padding: 4 }} trigger={
        <button type="button" style={{ display: 'inline-flex', alignItems: 'center', gap: 6, borderRadius: 9999, border: '1px solid var(--color-border)', padding: '6px 12px', fontSize: 12, fontFamily: 'inherit', cursor: 'pointer',
          background: set ? 'var(--color-muted)' : 'transparent', color: set ? 'var(--color-foreground)' : 'var(--color-muted-foreground)', ...style }}>
          <Icon name="flag" size={14} color={set ? m.color : 'currentColor'} fill={set ? 'currentColor' : 'none'} />{set ? m.label : 'Priority'}
        </button>}>
        {(close) => PRIORITY_META.map((p) => (
          <PopoverItem key={p.value} selected={p.value === value} onClick={() => { onChange && onChange(p.value); close(); }}
            icon={<Icon name="flag" size={14} color={p.value ? p.color : 'var(--color-muted-foreground)'} fill={p.value ? 'currentColor' : 'none'} />}>{p.label}</PopoverItem>))}
      </Popover>
    );
  }
  const ref = useRef(null);
  const idx = Math.max(0, PRIORITY_META.findIndex((m) => m.value === value));
  const box = useIndicator(ref, idx, [compact]);
  const [moved, setMoved] = useState(false);
  const cur = PRIORITY_META[idx];
  return (
    <div ref={ref} role="radiogroup" aria-label="Priority" style={{ display: 'inline-flex', width: '100%', alignItems: 'stretch', gap: 2, borderRadius: 6, border: '1px solid var(--color-border)', background: 'var(--color-input)', padding: 2, boxSizing: 'border-box', position: 'relative', ...style }}>
      {box ? <span aria-hidden="true" style={{ position: 'absolute', left: 0, top: box.y, width: box.w, height: box.h, transform: 'translateX(' + box.x + 'px)', borderRadius: 5, background: cur.color, boxShadow: 'var(--shadow-sm)',
        transition: moved ? 'transform var(--duration-slide) var(--spring-soft), background-color var(--duration-slide) ease' : 'none' }} /> : null}
      {PRIORITY_META.map((m) => {
        const sel = value === m.value;
        return (
          <button key={m.value} data-seg="" type="button" role="radio" aria-checked={sel} title={m.label} onClick={() => { setMoved(true); onChange && onChange(m.value); }}
            style={{ display: 'flex', alignItems: 'center', justifyContent: 'center', gap: 4, borderRadius: 5, border: 0, fontFamily: 'inherit', fontWeight: 500, cursor: 'pointer',
              padding: compact ? '2px 6px' : '4px 4px', fontSize: compact ? 10 : 11, flex: '1 1 0', minWidth: 0, overflow: 'hidden', position: 'relative', zIndex: 1, transition: 'color 200ms ease',
              background: 'transparent', color: sel ? '#fff' : compact && m.value ? m.color : 'var(--color-muted-foreground)' }}>
            {m.value === 0 ? <span>{sel ? 'None' : '–'}</span> : compact ? <span style={{ fontVariantNumeric: 'tabular-nums' }}>{m.value}</span> : (
              <>
                <span key={sel ? 'on' : 'off'} style={{ display: 'flex', transformOrigin: '30% 90%', animation: sel && moved ? 'cria-wiggle 520ms ease' : 'none' }}><Icon name="flag" size={12} color={sel ? '#fff' : m.color} fill={sel ? 'currentColor' : 'none'} /></span>
                {sel ? <span style={{ whiteSpace: 'nowrap', overflow: 'hidden', textOverflow: 'ellipsis', animation: moved ? 'cria-fade-in 220ms ease' : 'none' }}>{m.label}</span> : null}
              </>)}
          </button>);
      })}
    </div>
  );
}
