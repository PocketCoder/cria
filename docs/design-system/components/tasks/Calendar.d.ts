/** Month grid (ui/calendar.tsx, react-day-picker re-skin). Purple filled selected day, purple bold today, dot under days with tasks. */
export interface CalendarProps {
  selected?: Date;
  onSelect?: (date: Date) => void;
  /** Adds a "Clear" link under the grid */
  onClear?: () => void;
  month?: Date;
  today?: Date;
  /** 0 = Sunday, 1 = Monday (default) */
  weekStart?: number;
  /** Days that get the has-tasks dot (Upcoming) */
  marked?: Date[];
  style?: React.CSSProperties;
}
export function Calendar(props: CalendarProps): JSX.Element;
