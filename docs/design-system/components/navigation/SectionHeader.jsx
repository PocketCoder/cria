import React from 'react';
export function SectionHeader({ children, count, action, sticky, style }) {
  return (
    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, padding: '12px 8px 4px', fontSize: 10, fontWeight: 600, textTransform: 'uppercase',
      letterSpacing: '0.025em', color: 'var(--color-muted-foreground)', ...(sticky ? { position: 'sticky', top: 0, zIndex: 1, background: 'inherit' } : null), ...style }}>
      <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>{children}{count != null ? <span style={{ fontWeight: 400, textTransform: 'none' }}>{count}</span> : null}</span>
      {action}
    </div>
  );
}
