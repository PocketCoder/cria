import * as React from 'react';
/** Text field (ui/input.tsx). 40px, 6px radius, soft input fill, 2px ring on focus. */
export interface InputProps extends Omit<React.InputHTMLAttributes<HTMLInputElement>, 'size'> {
  /** Leading glyph, e.g. <Icon name="search" size={16}/> — used by the header search field */
  icon?: React.ReactNode;
  /** default 40px · sm 32px (header search) */
  size?: 'default' | 'sm';
}
export function Input(props: InputProps): JSX.Element;
