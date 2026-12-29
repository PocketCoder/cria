import * as React from 'react';
/** Desktop modal (QuickAddModal desktop, settings). Glass card over 50% black scrim, anchored 96px from top. */
export interface DialogProps {
  open?: boolean;
  onClose?: () => void;
  title?: React.ReactNode;
  width?: number;
  glass?: boolean;
  fixed?: boolean;
  align?: 'top' | 'center';
  children?: React.ReactNode;
  style?: React.CSSProperties;
}
export function Dialog(props: DialogProps): JSX.Element | null;
