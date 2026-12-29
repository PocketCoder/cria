import React, { useState, useRef } from 'react';
import { Icon } from '../core/Icon.jsx';
import { TaskCheck } from './TaskCheck.jsx';
import { LabelChips } from './LabelChips.jsx';
const PRI = ['var(--color-muted-foreground)', 'var(--priority-1)', 'var(--priority-2)', 'var(--priority-3)', 'var(--priority-4)', 'var(--priority-5)'];
export function TaskRow({ title, done = false, onToggle, onClick, due, overdue, priority = 0, labels = [], color, project, checklist, percentDone = 0,
  repeating, hasAttachments, selected, focused, depth = 0, actions = true, touch = false, style, onDelete, onRename, hasChildren = false, expanded = true, onToggleExpand, childCount, ...rest }) {
  const [hov, setHov] = useState(false);
  const [glow, setGlow] = useState(0);
  const prevDone = useRef(done);
  if (prevDone.current !== done) { if (done) setGlow((g) => g + 1); prevDone.current = done; }
  const meta = due || priority > 0 || labels.length || percentDone > 0 || repeating || hasAttachments || (checklist && checklist.total) || project || (hasChildren && !expanded && childCount);
  return (
    <li {...rest} onClick={onClick} onMouseEnter={() => setHov(true)} onMouseLeave={() => setHov(false)}
      style={{ listStyle: 'none', position: 'relative', display: 'flex', alignItems: 'flex-start', gap: 12, paddingLeft: 28 + depth * 28, borderBottom: '1px solid var(--color-border)', cursor: 'default',
        background: selected ? 'color-mix(in oklch, var(--color-accent) 10%, transparent)' : hov ? 'color-mix(in oklch, var(--color-accent) 5%, transparent)' : 'transparent',
        boxShadow: focused ? 'inset 0 0 0 1px var(--color-primary)' : 'none', opacity: done ? 0.6 : 1, transition: 'background-color 150ms, opacity 400ms ease 200ms', animation: glow ? 'cria-row-glow 700ms ease-out' : 'none', ...style }}>
      <div style={{ display: 'flex', width: '100%', alignItems: 'flex-start', gap: 12, padding: touch ? '14px 20px 14px 0' : '12px 24px 12px 0', minWidth: 0 }}>
        {hasChildren ? (
          <button type="button" aria-label={expanded ? 'Collapse subtasks' : 'Expand subtasks'} aria-expanded={expanded}
            onClick={(e) => { e.stopPropagation(); onToggleExpand && onToggleExpand(!expanded); }}
            style={{ position: 'absolute', left: 28 + depth * 28 - 22, top: touch ? 14 : 12, width: 18, height: 20, display: 'flex', alignItems: 'center', justifyContent: 'center', border: 0, borderRadius: 4, padding: 0, background: 'none', cursor: 'pointer', color: 'var(--color-muted-foreground)' }}>
            <Icon name="chevron-right" size={14} style={{ transform: expanded ? 'rotate(90deg)' : 'none', transition: 'transform 150ms var(--spring-snappy)' }} />
          </button>) : null}
        <TaskCheck checked={done} onChange={onToggle} style={{ marginTop: 2 }} />
        <div style={{ minWidth: 0, flex: 1 }}>
          <p style={{ margin: 0, padding: '2px 4px', fontSize: touch ? 15 : 14, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap',
            color: done ? 'var(--color-muted-foreground)' : 'var(--color-foreground)', transition: 'color 300ms ease' }}>
            <span style={{ backgroundImage: 'linear-gradient(currentColor, currentColor)', backgroundRepeat: 'no-repeat', backgroundPosition: '0 55%', backgroundSize: (done ? '100%' : '0%') + ' 1px', transition: 'background-size 320ms var(--spring-smooth) 60ms' }}>{title}</span></p>
          {meta ? (
            <div style={{ marginTop: 2, display: 'flex', flexWrap: 'wrap', alignItems: 'center', columnGap: 8, rowGap: 2, padding: '0 4px', fontSize: 11, color: 'var(--color-muted-foreground)' }}>
              {due ? <span style={{ color: overdue ? 'var(--color-destructive)' : undefined }}>Due {due}</span> : null}
              {hasAttachments ? <Icon name="paperclip" size={12} /> : null}
              {checklist && checklist.total ? (
                <span style={{ display: 'flex', alignItems: 'center', gap: 4 }}>
                  <Icon name={checklist.checked === checklist.total ? 'square-check' : 'square'} size={12} color={checklist.checked === checklist.total ? 'var(--color-primary)' : undefined} />
                  <span style={{ fontVariantNumeric: 'tabular-nums' }}>{checklist.checked}/{checklist.total}</span>
                </span>) : null}
              {priority > 0 ? <span style={{ color: PRI[priority], fontWeight: 700 }}>{'!'.repeat(Math.min(5, priority))}</span> : null}
              <LabelChips labels={labels} />
              {percentDone > 0 ? (
                <span style={{ display: 'flex', alignItems: 'center', gap: 6 }}>
                  <span style={{ height: 6, width: 64, overflow: 'hidden', borderRadius: 9999, background: 'var(--color-border)' }}><span style={{ display: 'block', height: '100%', width: Math.min(100, percentDone) + '%', borderRadius: 9999, background: 'var(--color-primary)' }} /></span>
                  <span style={{ fontVariantNumeric: 'tabular-nums' }}>{Math.round(percentDone)}%</span>
                </span>) : null}
              {repeating ? <Icon name="refresh-cw" size={12} /> : null}
              {hasChildren && !expanded && childCount ? <span style={{ display: 'flex', alignItems: 'center', gap: 3 }}><Icon name="list-tree" size={12} />{childCount}</span> : null}
              {project ? <span style={{ marginLeft: 'auto', display: 'flex', alignItems: 'center', gap: 4 }}>{project}<span style={{ width: 6, height: 6, borderRadius: 9999, background: color || 'var(--color-muted-foreground)' }} /></span> : null}
            </div>) : null}
        </div>
        {color && !project ? <span aria-hidden="true" style={{ marginTop: 6, width: 8, height: 8, flexShrink: 0, borderRadius: 9999, background: color }} /> : null}
        {actions && !touch ? (
          <div style={{ marginTop: 4, display: 'flex', alignItems: 'center', gap: 4, opacity: hov ? 1 : 0, transition: 'opacity 150ms' }}>
            <span onClick={(e) => { e.stopPropagation(); onRename && onRename(); }} style={{ padding: 4, color: 'var(--color-muted-foreground)', cursor: 'pointer' }}><Icon name="pencil" size={14} /></span>
            <span onClick={(e) => { e.stopPropagation(); onDelete && onDelete(); }} style={{ padding: 4, color: 'var(--color-muted-foreground)', cursor: 'pointer' }}><Icon name="trash-2" size={14} /></span>
          </div>) : null}
      </div>
    </li>
  );
}
