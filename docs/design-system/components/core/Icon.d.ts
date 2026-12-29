import * as React from 'react';
/** Lucide icon (the app uses lucide-react). Load https://unpkg.com/lucide@0.460.0/dist/umd/lucide.min.js first. */
export interface IconProps extends Omit<React.SVGProps<SVGSVGElement>, 'name'> {
  /** Lucide name, kebab or Pascal: "calendar-days" | "CalendarDays" */
  name: string;
  /** px. App sizes: 12 (meta), 14 (rows/menus), 16 (toolbar), 20 (tab bar / iOS rows), 28 (FAB) */
  size?: number;
  strokeWidth?: number;
  color?: string;
  /** "currentColor" for filled flags/stars */
  fill?: string;
}
export function Icon(props: IconProps): JSX.Element;
