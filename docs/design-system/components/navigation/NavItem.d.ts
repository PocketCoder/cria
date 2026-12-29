/** Sidebar / Browse row (ProjectSidebar NavItem + ProjectRow, ProjectPickerList). Icon or colour dot, label, open-task count. */
export interface NavItemProps {
  /** Lucide name for smart views (calendar, calendar-days, star, inbox, list-filter) */
  icon?: string;
  /** Project/label hex — renders a dot instead of an icon */
  color?: string;
  label: string;
  count?: number;
  selected?: boolean;
  onClick?: () => void;
  /** Sub-project depth (+14px each) */
  depth?: number;
  /** iPhone Browse sheet density (12px dot, 10px padding, accent wash) */
  touch?: boolean;
  style?: React.CSSProperties;
}
export function NavItem(props: NavItemProps): JSX.Element;
