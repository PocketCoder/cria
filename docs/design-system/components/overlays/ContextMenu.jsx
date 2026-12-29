import React, { useState, useEffect } from 'react';
import { Icon } from '../core/Icon.jsx';
export function MenuPanel({ items = [], onSelect, style }) {
  return (
    <div role="menu" style={{ minWidth: 192, overflow: 'hidden', borderRadius: 6, border: '1px solid var(--color-border)', background: 'var(--color-card)',
      color: 'var(--color-card-foreground)', padding: 4, boxShadow: 'var(--shadow-md)', boxSizing: 'border-box', transformOrigin: 'top left', animation: 'cria-pop-in 200ms var(--spring-soft)', ...style }}>
      {items.map((it, i) => it === 'separator' || it.separator
        ? <div key={i} style={{ height: 1, background: 'var(--color-border)', margin: '4px -4px' }} />
        : <MenuItem key={i} item={it} onSelect={onSelect} />)}
    </div>
  );
}
function MenuItem({ item, onSelect }) {
  const [hov, setHov] = useState(false);
  return (
    <div role="menuitem" onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)} onClick={() => { item.onSelect && item.onSelect(); onSelect && onSelect(item); }}
      style={{ display: 'flex', alignItems: 'center', gap: 8, borderRadius: 4, padding: '6px 8px', fontSize: 14, cursor: 'default', userSelect: 'none',
        background: hov ? 'var(--color-muted)' : 'transparent', color: item.destructive ? 'var(--color-destructive)' : 'var(--color-foreground)' }}>
      {item.icon ? <Icon name={item.icon} size={14} /> : null}
      <span style={{ flex: 1 }}>{item.label}</span>
      {item.shortcut ? <span style={{ marginLeft: 'auto', fontSize: 12, letterSpacing: '0.1em', color: 'var(--color-muted-foreground)' }}>{item.shortcut}</span> : null}
    </div>
  );
}
export function ContextMenu({ items, children }) {
  const [pos, setPos] = useState(null);
  useEffect(() => {
    if (!pos) return;
    const h = () => setPos(null);
    window.addEventListener('click', h);
    return () => window.removeEventListener('click', h);
  }, [pos]);
  return (
    <div onContextMenu={(e) => { e.preventDefault(); setPos({ x: e.clientX, y: e.clientY }); }}>
      {children}
      {pos ? <MenuPanel items={items} onSelect={() => setPos(null)} style={{ position: 'fixed', left: pos.x, top: pos.y, zIndex: 60, animation: 'cria-fade-in 120ms ease-out' }} /> : null}
    </div>
  );
}
