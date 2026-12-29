import React from 'react';
import { Icon } from '../core/Icon.jsx';
export const DEFAULT_TABS = [
  { key: 'inbox', icon: 'inbox', label: 'Inbox' },
  { key: 'today', icon: 'calendar', label: 'Today' },
  { key: 'upcoming', icon: 'calendar-days', label: 'Upcoming' },
  { key: 'browse', icon: 'layout-grid', label: 'Browse' },
];
export function TabBar({ tabs = DEFAULT_TABS, active = 'inbox', onChange, style }) {
  return (
    <nav style={{ display: 'flex', justifyContent: 'center', padding: '0 16px', ...style }}>
      <div style={{ display: 'flex', width: '100%', maxWidth: 448, alignItems: 'center', justifyContent: 'space-around', gap: 4, borderRadius: 26, padding: '6px 8px',
        background: 'var(--color-card)', border: '0.5px solid var(--color-border)', boxShadow: 'var(--shadow-tabbar)', boxSizing: 'border-box' }}>
        {tabs.map((t) => {
          const on = t.key === active;
          const c = on ? 'var(--color-primary)' : 'var(--color-muted-foreground)';
          return (
            <button key={t.key} type="button" aria-label={t.label} onClick={() => onChange && onChange(t.key)}
              style={{ display: 'flex', flex: 1, flexDirection: 'column', alignItems: 'center', gap: 2, borderRadius: 20, padding: '6px 0', border: 0, background: 'none', cursor: 'pointer', fontFamily: 'inherit' }}>
              <span key={on ? 'on' : 'off'} style={{ display: 'flex', animation: on ? 'cria-hop 420ms var(--spring-smooth)' : 'none' }}><Icon name={t.icon} size={20} color={c} /></span>
              <span style={{ fontSize: 10, fontWeight: 500, color: c, transition: 'color 200ms ease' }}>{t.label}</span>
            </button>);
        })}
      </div>
    </nav>
  );
}
