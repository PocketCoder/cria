/** Todoist-style round task checkbox (.task-check). Hollow 55% circle → fills Llama purple with a primary-foreground tick (white in light, ink in dark). Hover previews the tick; checking celebrates with a pop + ring burst. */
export interface TaskCheckProps { checked?: boolean; onChange?: (checked: boolean) => void; /** px, default 18 */ size?: number; /** Pop, tick-draw, ring burst + sparks on becoming checked (default true) */ celebrate?: boolean; style?: React.CSSProperties; }
export function TaskCheck(props: TaskCheckProps): JSX.Element;
