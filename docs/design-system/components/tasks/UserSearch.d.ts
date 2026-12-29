/** Assignee / share combobox (ui/user-search.tsx). Border turns purple on focus; results show name + @username. */
export interface UserSearchUser { name: string; username: string; }
export interface UserSearchProps { users: UserSearchUser[]; placeholder?: string; onPick?: (u: UserSearchUser) => void; style?: React.CSSProperties; }
export function UserSearch(props: UserSearchProps): JSX.Element;
