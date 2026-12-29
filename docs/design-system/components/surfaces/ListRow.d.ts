import * as React from 'react';
/** Row inside a SurfaceCard (.list-row) — soft muted wash on hover/press, hairline divider. */
export interface ListRowProps {
  /** Lucide name, purple by default */
  icon?: string;
  iconColor?: string;
  /** Colour dot instead of icon */
  color?: string;
  label?: React.ReactNode;
  /** Right-aligned muted text (counts) */
  detail?: React.ReactNode;
  chevron?: boolean;
  divider?: boolean;
  onClick?: () => void;
  children?: React.ReactNode;
  style?: React.CSSProperties;
}
export function ListRow(props: ListRowProps): JSX.Element;
