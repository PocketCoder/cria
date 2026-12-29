One task in a list: check, title, and a compact metadata line (due · attachments · checklist · !!! · labels · progress · repeat).
```jsx
<ul style={{margin:0,padding:0}}>
  <TaskRow title="Pay rent" due="1 Apr" priority={4} labels={[{title:'home',color:'#8b5cf6'}]} />
  <TaskRow title="Groceries" checklist={{checked:2,total:5}} depth={1} />
</ul>
```
Hover = 5% accent wash; selected = 10%; done = 60% opacity + strike. Place inside a `<ul>`.

Subtasks: give the parent `hasChildren`, `expanded` and `onToggleExpand`. A chevron appears in the 28px left gutter and rotates 90° when open. Render child rows (`depth={1}`) only while expanded. When collapsed, `childCount` shows in the meta line.
