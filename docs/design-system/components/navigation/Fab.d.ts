import * as React from 'react';
/** Round purple floating action button (.fab). lg 56px "+" above the tab bar; md 44px "↑" send in quick-add. */
export interface FabProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  /** Lucide name — "plus" (default) or "arrow-up" */
  icon?: string;
  size?: 'lg' | 'md';
}
export function Fab(props: FabProps): JSX.Element;
