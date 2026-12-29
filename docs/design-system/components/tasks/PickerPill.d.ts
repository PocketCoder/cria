import * as React from 'react';
/**
 * Compact rounded chip that opens a picker — the shared trigger for DatePicker, LabelPicker,
 * ReminderPill and RecurrencePicker in the quick-add chip row.
 */
export interface PickerPillProps {
  /** Lucide name: calendar | tags | bell | refresh-cw | flag */
  icon?: string;
  /** Placeholder shown when empty ("Date", "Labels", "Reminders", "Repeat") */
  label: string;
  /** Current value text; when set the pill fills muted and text goes full-ink */
  value?: string | null;
  /** Icon tint when set (e.g. "Today" date = var(--meadow-500)) */
  iconColor?: string;
  onClick?: () => void;
  /** Popover content or render-fn(close) */
  children?: React.ReactNode | ((close: () => void) => React.ReactNode);
  popoverWidth?: number;
  style?: React.CSSProperties;
}
export function PickerPill(props: PickerPillProps): JSX.Element;
