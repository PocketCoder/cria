Chip-row trigger for date, labels, reminders and repeat pickers (Todoist-style quick-add row).
```jsx
<PickerPill icon="calendar" label="Date" value="Tomorrow" iconColor="var(--marigold-500)">
  {(close) => <Calendar onSelect={close} />}
</PickerPill>
<PickerPill icon="tags" label="Labels" />
<PickerPill icon="bell" label="Reminders" />
<PickerPill icon="refresh-cw" label="Repeat" />
```
