import React, { useState } from 'react';
export function UserSearch({ users = [], placeholder = 'Search users…', onPick, style }) {
  const [q, setQ] = useState('');
  const [focus, setFocus] = useState(false);
  const t = q.trim().toLowerCase();
  const res = t ? users.filter((u) => (u.name + ' ' + u.username).toLowerCase().includes(t)) : [];
  return (
    <div style={{ position: 'relative', ...style }}>
      <input value={q} onChange={(e) => setQ(e.target.value)} placeholder={placeholder} onFocus={() => setFocus(true)} onBlur={() => setTimeout(() => setFocus(false), 150)}
        style={{ width: '100%', boxSizing: 'border-box', borderRadius: 6, border: '1px solid ' + (focus ? 'var(--color-primary)' : 'var(--color-border)'), background: 'var(--color-card)', color: 'var(--color-foreground)', padding: '6px 10px', fontSize: 14, fontFamily: 'inherit', outline: 'none' }} />
      {focus && res.length ? (
        <ul style={{ position: 'absolute', left: 0, top: '100%', zIndex: 50, marginTop: 4, width: '100%', maxHeight: 192, overflowY: 'auto', borderRadius: 6, border: '1px solid var(--color-border)', background: 'var(--color-card)', padding: '4px 0', boxShadow: 'var(--shadow-md)', listStyle: 'none', boxSizing: 'border-box' }}>
          {res.map((u) => (
            <li key={u.username}><button type="button" onMouseDown={() => { onPick && onPick(u); setQ(''); }}
              style={{ display: 'flex', width: '100%', alignItems: 'baseline', gap: 8, padding: '6px 10px', border: 0, background: 'none', textAlign: 'left', fontSize: 14, fontFamily: 'inherit', color: 'var(--color-foreground)', cursor: 'pointer' }}>
              {u.name}<span style={{ fontSize: 12, color: 'var(--color-muted-foreground)' }}>@{u.username}</span></button></li>))}
        </ul>) : null}
    </div>
  );
}
