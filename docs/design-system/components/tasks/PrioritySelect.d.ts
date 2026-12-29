/** Priority picker (priority-select.tsx). Vikunja 0–5 heat ramp; segmented row or compact pill + popover. */
export interface PrioritySelectProps {
  value?: number;
  onChange?: (value: number) => void;
  /** segmented = inline 0–5 row (detail card) · pill = chip + popover (quick-add chip row) */
  variant?: 'segmented' | 'pill';
  /** segmented only: numbers instead of flags */
  compact?: boolean;
  style?: React.CSSProperties;
}
export function PrioritySelect(props: PrioritySelectProps): JSX.Element;
export const PRIORITY_META: readonly { value: number; label: string; color: string }[];
