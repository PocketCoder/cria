import * as React from 'react';
export interface MenuItemDef { label: string; /** Lucide name */ icon?: string; shortcut?: string; destructive?: boolean; onSelect?: () => void; separator?: boolean; }
/** Right-click menu (ui/context-menu.tsx) — Open / Rename / Duplicate / Select / — / Delete on task rows. */
export interface ContextMenuProps { items: (MenuItemDef | 'separator')[]; children: React.ReactNode; }
export function ContextMenu(props: ContextMenuProps): JSX.Element;
/** The menu surface on its own (static render, dropdown "…" menus). */
export interface MenuPanelProps { items: (MenuItemDef | 'separator')[]; onSelect?: (item: MenuItemDef) => void; style?: React.CSSProperties; }
export function MenuPanel(props: MenuPanelProps): JSX.Element;
