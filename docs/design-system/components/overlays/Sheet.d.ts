import * as React from 'react';
/** iOS bottom sheet (TabBar Browse drawer, QuickAdd, TaskActionSheet, task detail on phone). */
export interface SheetProps {
  open?: boolean;
  onClose?: () => void;
  /** Centered muted header (task title in the action sheet) */
  title?: React.ReactNode;
  /** card = white sheet; background = warm canvas (action sheet holding inset lists) */
  background?: 'card' | 'background';
  /** position:fixed to viewport instead of nearest positioned ancestor (e.g. a phone frame) */
  fixed?: boolean;
  maxHeight?: string;
  children?: React.ReactNode;
  style?: React.CSSProperties;
}
export function Sheet(props: SheetProps): JSX.Element | null;
