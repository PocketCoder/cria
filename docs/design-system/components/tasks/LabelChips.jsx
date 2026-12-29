import React from 'react';
function isLight(hex) {
  const m = String(hex || '').replace('#', '');
  if (m.length !== 6) return false;
  const r = parseInt(m.slice(0, 2), 16), g = parseInt(m.slice(2, 4), 16), b = parseInt(m.slice(4, 6), 16);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b > 160;
}
export function LabelChips({ labels = [], onRemove, style }) {
  if (!labels.length) return null;
  return (
    <ul style={{ display: 'flex', flexWrap: 'wrap', alignItems: 'center', gap: 4, margin: 0, padding: 0, listStyle: 'none', ...style }}>
      {labels.map((l, i) => {
        const hex = l.color && /^#?[0-9a-f]{6}$/i.test(l.color) ? (l.color[0] === '#' ? l.color : '#' + l.color) : null;
        return (
          <li key={l.title + i} style={{ display: 'inline-flex', alignItems: 'center', gap: 2, borderRadius: 9999, padding: '1px 6px', fontSize: 10, lineHeight: 1.25,
            background: hex || 'var(--color-muted)', color: hex ? (isLight(hex) ? '#111' : '#fff') : 'inherit', border: hex ? 'none' : '1px solid var(--color-border)' }}>
            {l.title}
            {onRemove ? <button type="button" aria-label={'Remove label ' + l.title} onClick={(e) => { e.stopPropagation(); onRemove(l); }}
              style={{ marginLeft: 2, border: 0, background: 'none', padding: 0, color: 'inherit', opacity: 0.7, cursor: 'pointer', fontSize: 10, lineHeight: 1 }}>×</button> : null}
          </li>
        );
      })}
    </ul>
  );
}
