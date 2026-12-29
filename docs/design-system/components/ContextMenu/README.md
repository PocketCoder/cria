Desktop right-click menu for rows (tasks, projects, labels, filters). MenuPanel renders the same surface statically.
```jsx
<ContextMenu items={[{label:'Open',icon:'external-link'},{label:'Rename',icon:'pencil'},'separator',{label:'Delete',icon:'trash-2',destructive:true}]}>
  <TaskRow title="Pay rent" />
</ContextMenu>
```
