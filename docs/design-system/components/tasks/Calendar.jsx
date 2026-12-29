import React, { useState } from 'react';
import { Icon } from '../core/Icon.jsx';
const same = (a, b) => a && b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
export function Calendar({ selected, onSelect, onClear, month: m0, today = new Date(), weekStart = 1, marked = [], style }) {
  const [month, setMonth] = useState(() => { const d = m0 || selected || today; return new Date(d.getFullYear(), d.getMonth(), 1); });
  const first = new Date(month.getFullYear(), month.getMonth(), 1);
  const offset = (first.getDay() - weekStart + 7) % 7;
  const days = Array.from({ length: 42 }, (_, i) => new Date(month.getFullYear(), month.getMonth(), 1 - offset + i));
  const names = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa']; const heads = names.slice(weekStart).concat(names.slice(0, weekStart));
  const nav = (d) => setMonth(new Date(month.getFullYear(), month.getMonth() + d, 1));
  const navBtn = { display: 'inline-flex', alignItems: 'center', justifyContent: 'center', width: 28, height: 28, borderRadius: 6, border: 0, background: 'none', cursor: 'pointer', color: 'var(--color-foreground)' };
  return (
    <div style={{ color: 'var(--color-foreground)', width: 252, ...style }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', padding: '2px 2px 8px' }}>
        <span style={{ fontSize: 14, fontWeight: 600, paddingLeft: 6 }}>{month.toLocaleString('en-GB', { month: 'long', year: 'numeric' })}</span>
        <span style={{ display: 'flex' }}><button type="button" aria-label="Previous month" style={navBtn} onClick={() => nav(-1)}><Icon name="chevron-left" size={16} /></button><button type="button" aria-label="Next month" style={navBtn} onClick={() => nav(1)}><Icon name="chevron-right" size={16} /></button></span>
      </div>
      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(7, 1fr)', rowGap: 2, textAlign: 'center' }}>
        {heads.map((h) => <div key={h} style={{ fontSize: 11, color: 'var(--color-muted-foreground)', padding: '4px 0' }}>{h}</div>)}
        {days.map((d, i) => {
          const out = d.getMonth() !== month.getMonth(); const sel = same(d, selected); const isToday = same(d, today);
          const mk = marked.some((x) => same(x, d));
          return (
            <button key={i} type="button" onClick={() => onSelect && onSelect(d)}
              style={{ position: 'relative', justifySelf: 'center', width: 34, height: 34, borderRadius: 9999, border: 0, fontFamily: 'inherit', fontSize: 13, cursor: 'pointer',
                background: sel ? 'var(--color-primary)' : 'transparent', color: sel ? 'var(--color-primary-foreground)' : isToday ? 'var(--color-primary)' : out ? 'var(--color-muted-foreground)' : 'var(--color-foreground)',
                fontWeight: isToday || sel ? 600 : 400, opacity: out ? 0.5 : 1 }}>
              {d.getDate()}
              {mk && !sel ? <span style={{ position: 'absolute', bottom: 3, left: '50%', transform: 'translateX(-50%)', width: 4, height: 4, borderRadius: 9999, background: 'var(--color-muted-foreground)' }} /> : null}
            </button>);
        })}
      </div>
      {onClear ? <div style={{ display: 'flex', justifyContent: 'flex-end', borderTop: '1px solid var(--color-border)', paddingTop: 4, marginTop: 6 }}><button type="button" onClick={onClear} style={{ border: 0, background: 'none', fontFamily: 'inherit', fontSize: 11, color: 'var(--color-muted-foreground)', cursor: 'pointer' }}>Clear</button></div> : null}
    </div>
  );
}
