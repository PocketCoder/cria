import * as React from 'react';
/**
 * Cria button (ui/button.tsx). Filled purple for primary, outline/ghost for chrome.
 */
export interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'default' | 'outline' | 'ghost' | 'glass' | 'destructive';
  /** default 40px · sm 32px/12px text · lg 44px · icon 40×40 */
  size?: 'default' | 'sm' | 'lg' | 'icon';
}
export function Button(props: ButtonProps): JSX.Element;
