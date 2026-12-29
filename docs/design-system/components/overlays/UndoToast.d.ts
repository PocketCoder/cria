/** Deferred-delete toast (UndoToast.tsx) with draining purple progress line. */
export interface UndoToastProps { message: string; onUndo?: () => void; /** ms */ duration?: number; style?: React.CSSProperties; }
export function UndoToast(props: UndoToastProps): JSX.Element;
