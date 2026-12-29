Anchored floating panel (frosted glass, 6px radius, shadow-md) for pickers and small menus.
```jsx
<Popover trigger={<PickerPill icon="flag" label="Priority" />} width={160}>
  {(close) => <PopoverItem onClick={close}>High</PopoverItem>}
</Popover>
```
