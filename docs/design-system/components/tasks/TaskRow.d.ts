/**
 * Task list row (TaskList.tsx / SmartViews.tsx). Round check, 14px title, 11px metadata line.
 */
export interface TaskRowProps {
  title: string;
  done?: boolean;
  onToggle?: (done: boolean) => void;
  onClick?: () => void;
  /** Pre-formatted, e.g. "12 Mar" or "12 Mar, 09:00" (rendered as "Due …") */
  due?: string;
  overdue?: boolean;
  /** 0–5 → rendered as !…!!!!! in the priority colour */
  priority?: number;
  labels?: { title: string; color?: string }[];
  /** Task/project hex — a trailing 8px dot */
  color?: string;
  /** Project name shown right-aligned in smart views (Today/Upcoming) */
  project?: string;
  checklist?: { checked: number; total: number };
  percentDone?: number;
  repeating?: boolean;
  hasAttachments?: boolean;
  selected?: boolean;
  /** j/k keyboard focus ring */
  focused?: boolean;
  /** Subtask depth — +28px indent each */
  depth?: number;
  /** Row has subtasks — shows a chevron in the left gutter to collapse/expand them */
  hasChildren?: boolean;
  /** Subtasks visible (default true). Parent owns this state and hides child rows when false */
  expanded?: boolean;
  onToggleExpand?: (expanded: boolean) => void;
  /** Shown as a "⌥ n" subtask count in the meta line while collapsed */
  childCount?: number;
  /** Hover-reveal rename/delete (desktop) */
  actions?: boolean;
  /** iPhone density: 15px title, taller padding, no hover actions */
  touch?: boolean;
  /** Hover trash action */
  onDelete?: () => void;
  /** Hover pencil action */
  onRename?: () => void;
  /** Any other <li> attrs (onContextMenu, data-*) pass through */
  [key: string]: unknown;
  style?: React.CSSProperties;
}
export function TaskRow(props: TaskRowProps): JSX.Element;
