import React from 'react';
const toPascal = (s) => String(s).replace(/(^|[-_ ])(\w)/g, (_, a, b) => b.toUpperCase());
/** Lucide icon renderer. Requires the Lucide UMD script (window.lucide) on the page. */
export function Icon({ name, size = 16, strokeWidth = 2, color = 'currentColor', fill = 'none', style, ...rest }) {
  const lib = typeof window !== 'undefined' ? window.lucide : null;
  const node = lib && lib.icons ? lib.icons[toPascal(name)] || lib.icons[name] : null;
  const kids = node ? (node[0] === 'svg' ? node[2] : node) : [];
  return (
    <svg xmlns="http://www.w3.org/2000/svg" width={size} height={size} viewBox="0 0 24 24" fill={fill} stroke={color}
      strokeWidth={strokeWidth} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"
      style={{ flexShrink: 0, display: 'block', color, ...style }} {...rest}>
      {(kids || []).map(([tag, attrs], i) => React.createElement(tag, { key: i, ...attrs }))}
    </svg>
  );
}
