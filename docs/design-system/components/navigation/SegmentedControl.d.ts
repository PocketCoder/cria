/** Segmented switch — ViewSwitcher (List/Board/Table/Gantt, subtle) and login method tabs (primary). */
export interface SegmentedOption { value: string; label: string; }
export interface SegmentedControlProps {
  options: (SegmentedOption | string)[];
  value?: string;
  onChange?: (value: string) => void;
  /** subtle = muted track, white active pill · primary = outlined track, active purple segment fills edge-to-edge to the border */
  variant?: 'subtle' | 'primary';
  /** stretch segments to full width */
  fill?: boolean;
  style?: React.CSSProperties;
}
export function SegmentedControl(props: SegmentedControlProps): JSX.Element;
