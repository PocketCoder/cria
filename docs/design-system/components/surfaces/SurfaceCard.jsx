import React from 'react';
export function SurfaceCard({ children, padded = false, style }) {
  const kids = React.Children.toArray(children).filter(Boolean);
  return (
    <div style={{ background: 'var(--color-card)', border: '1px solid var(--color-border)', borderRadius: 16, boxShadow: 'var(--shadow-card)', overflow: 'hidden', padding: padded ? 16 : 0, ...style }}>
      {kids.map((c, i) => (React.isValidElement(c) && typeof c.type !== 'string' && i < kids.length - 1 && c.props.divider === undefined
        ? React.cloneElement(c, { divider: true }) : c))}
    </div>
  );
}
