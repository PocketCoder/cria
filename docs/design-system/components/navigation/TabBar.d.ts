/**
 * iOS floating capsule tab bar (TabBar.tsx): Inbox · Today · Upcoming · Browse.
 */
export interface TabDef { key: string; /** Lucide name */ icon: string; label: string; }
export interface TabBarProps { tabs?: TabDef[]; active?: string; onChange?: (key: string) => void; style?: React.CSSProperties; }
export function TabBar(props: TabBarProps): JSX.Element;
export const DEFAULT_TABS: TabDef[];
