import React from 'react';
export function InsetList({ children, style }) {
  const kids = React.Children.toArray(children).filter(Boolean);
  return (
    <div style={{ borderRadius: 10, overflow: 'hidden', background: 'var(--surface-inset)', ...style }}>
      {kids.map((c, i) => <div key={i} style={{ borderBottom: i < kids.length - 1 ? '1px solid var(--color-border)' : 0 }}>{c}</div>)}
    </div>
  );
}
