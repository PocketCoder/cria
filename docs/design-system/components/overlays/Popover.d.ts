import * as React from 'react';
/** Floating glass panel anchored to a trigger (ui/popover.tsx). Used by every picker pill. */
export interface PopoverProps {
  trigger: React.ReactNode;
  /** Content, or render-fn receiving close() */
  children: React.ReactNode | ((close: () => void) => React.ReactNode);
  open?: boolean;
  onOpenChange?: (open: boolean) => void;
  align?: 'start' | 'end';
  width?: number | string;
  style?: React.CSSProperties;
}
export function Popover(props: PopoverProps): JSX.Element;
export interface PopoverItemProps { icon?: React.ReactNode; selected?: boolean; children: React.ReactNode; onClick?: () => void; }
/** Row inside a popover list (priority / label options) — muted wash on hover, purple ✓ when selected. */
export function PopoverItem(props: PopoverItemProps): JSX.Element;
