import * as React from 'react';
/** 10px uppercase eyebrow (SMART VIEWS, PROJECTS, OVERDUE, COMPLETED) used across sidebar, lists and sheets. */
export interface SectionHeaderProps { children: React.ReactNode; /** Lower-case count after the label */ count?: number; /** Right-side control, e.g. a "+" */ action?: React.ReactNode; sticky?: boolean; style?: React.CSSProperties; }
export function SectionHeader(props: SectionHeaderProps): JSX.Element;
