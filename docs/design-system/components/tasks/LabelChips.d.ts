/** Inline label pills (LabelChips.tsx). Label hex fills the pill; text flips dark/light by luminance. */
export interface LabelChip { title: string; /** #rrggbb — omit for an outlined neutral chip */ color?: string; }
export interface LabelChipsProps { labels: LabelChip[]; /** adds × per chip (detail card only) */ onRemove?: (label: LabelChip) => void; style?: React.CSSProperties; }
export function LabelChips(props: LabelChipsProps): JSX.Element | null;
