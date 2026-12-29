import * as React from 'react';
/** Todoist-style grouped card (.surface-card): white, 16px radius, hairline border, soft lifted shadow. Auto-adds dividers to child ListRows except the last. */
export interface SurfaceCardProps { children?: React.ReactNode; padded?: boolean; style?: React.CSSProperties; }
export function SurfaceCard(props: SurfaceCardProps): JSX.Element;
