import React from 'react';
export function Label({ style, children, ...rest }) {
  return <label style={{ display: 'block', fontSize: 14, fontWeight: 500, lineHeight: 1, color: 'var(--color-foreground)', ...style }} {...rest}>{children}</label>;
}
