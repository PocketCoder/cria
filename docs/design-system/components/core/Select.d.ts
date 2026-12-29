/** Dropdown select (ui/select.tsx, Radix). Card popover with check indicator; optional colour dot per option. */
export interface SelectOption { value: string; label: string; /** project colour dot */ color?: string; }
export interface SelectProps {
  value?: string;
  onValueChange?: (value: string) => void;
  options: SelectOption[];
  placeholder?: string;
  /** default = bordered 32px trigger; ghost = borderless medium label (quick-add project picker) */
  variant?: 'default' | 'ghost';
  style?: React.CSSProperties;
}
export function Select(props: SelectProps): JSX.Element;
