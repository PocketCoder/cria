import * as React from 'react';
/** Row in an InsetList (TaskActionSheet ActionRow): 20px muted icon, 16px label, optional chevron/✓, destructive red. */
export interface ActionRowProps {
  icon?: string;
  label: React.ReactNode;
  onClick?: () => void;
  chevron?: boolean;
  destructive?: boolean;
  checked?: boolean;
  /** e.g. a <Switch/> */
  trailing?: React.ReactNode;
  style?: React.CSSProperties;
}
export function ActionRow(props: ActionRowProps): JSX.Element;
