/* @ds-bundle: {"format":4,"namespace":"CriaDesignSystem_9331bd","components":[{"name":"Button","sourcePath":"components/core/Button.jsx"},{"name":"Icon","sourcePath":"components/core/Icon.jsx"},{"name":"Input","sourcePath":"components/core/Input.jsx"},{"name":"Label","sourcePath":"components/core/Label.jsx"},{"name":"Select","sourcePath":"components/core/Select.jsx"},{"name":"Switch","sourcePath":"components/core/Switch.jsx"},{"name":"Fab","sourcePath":"components/navigation/Fab.jsx"},{"name":"NavItem","sourcePath":"components/navigation/NavItem.jsx"},{"name":"SectionHeader","sourcePath":"components/navigation/SectionHeader.jsx"},{"name":"SegmentedControl","sourcePath":"components/navigation/SegmentedControl.jsx"},{"name":"DEFAULT_TABS","sourcePath":"components/navigation/TabBar.jsx"},{"name":"TabBar","sourcePath":"components/navigation/TabBar.jsx"},{"name":"MenuPanel","sourcePath":"components/overlays/ContextMenu.jsx"},{"name":"ContextMenu","sourcePath":"components/overlays/ContextMenu.jsx"},{"name":"Dialog","sourcePath":"components/overlays/Dialog.jsx"},{"name":"Popover","sourcePath":"components/overlays/Popover.jsx"},{"name":"PopoverItem","sourcePath":"components/overlays/Popover.jsx"},{"name":"Sheet","sourcePath":"components/overlays/Sheet.jsx"},{"name":"UndoToast","sourcePath":"components/overlays/UndoToast.jsx"},{"name":"ActionRow","sourcePath":"components/surfaces/ActionRow.jsx"},{"name":"InsetList","sourcePath":"components/surfaces/InsetList.jsx"},{"name":"ListRow","sourcePath":"components/surfaces/ListRow.jsx"},{"name":"SurfaceCard","sourcePath":"components/surfaces/SurfaceCard.jsx"},{"name":"Calendar","sourcePath":"components/tasks/Calendar.jsx"},{"name":"LabelChips","sourcePath":"components/tasks/LabelChips.jsx"},{"name":"PickerPill","sourcePath":"components/tasks/PickerPill.jsx"},{"name":"PRIORITY_META","sourcePath":"components/tasks/PrioritySelect.jsx"},{"name":"PrioritySelect","sourcePath":"components/tasks/PrioritySelect.jsx"},{"name":"TaskCheck","sourcePath":"components/tasks/TaskCheck.jsx"},{"name":"TaskRow","sourcePath":"components/tasks/TaskRow.jsx"},{"name":"UserSearch","sourcePath":"components/tasks/UserSearch.jsx"}],"sourceHashes":{"components/core/Button.jsx":"fcb25b32ec1f","components/core/Icon.jsx":"e122e2222bfc","components/core/Input.jsx":"58101635d20f","components/core/Label.jsx":"d933693ab5a7","components/core/Select.jsx":"afa20c9113b4","components/core/Switch.jsx":"2735f0cf8c6c","components/navigation/Fab.jsx":"df7aa2e10be7","components/navigation/NavItem.jsx":"7e9036b1ff08","components/navigation/SectionHeader.jsx":"7a79bba14a65","components/navigation/SegmentedControl.jsx":"fcddb31a59b2","components/navigation/TabBar.jsx":"d6040b445c2a","components/overlays/ContextMenu.jsx":"5388827a263b","components/overlays/Dialog.jsx":"dc6b63a6bbac","components/overlays/Popover.jsx":"1e7417224a23","components/overlays/Sheet.jsx":"0cd47d2d8113","components/overlays/UndoToast.jsx":"a78ba7b09d23","components/surfaces/ActionRow.jsx":"ce54ea223648","components/surfaces/InsetList.jsx":"fc83c57aa0ee","components/surfaces/ListRow.jsx":"4b6c37148c41","components/surfaces/SurfaceCard.jsx":"b83a9ca572df","components/tasks/Calendar.jsx":"2324fba39149","components/tasks/LabelChips.jsx":"5835ab3c4512","components/tasks/PickerPill.jsx":"dcfc0e7bdb57","components/tasks/PrioritySelect.jsx":"cd67fcc3e84f","components/tasks/TaskCheck.jsx":"1415fa340447","components/tasks/TaskRow.jsx":"35a42fc81925","components/tasks/UserSearch.jsx":"c93a8dd880c5"},"inlinedExternals":[],"unexposedExports":[]} */

(() => {

const __ds_ns = (window.CriaDesignSystem_9331bd = window.CriaDesignSystem_9331bd || {});

const __ds_scope = {};

(__ds_ns.__errors = __ds_ns.__errors || []);

// components/core/Button.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
const {
  useState
} = React;
const SIZES = {
  default: {
    height: 40,
    padding: '8px 16px',
    fontSize: 14
  },
  sm: {
    height: 32,
    padding: '0 12px',
    fontSize: 12
  },
  lg: {
    height: 44,
    padding: '0 24px',
    fontSize: 14
  },
  icon: {
    height: 40,
    width: 40,
    padding: 0,
    fontSize: 14
  }
};
function Button({
  variant = 'default',
  size = 'default',
  disabled,
  style,
  children,
  ...rest
}) {
  const [hov, setHov] = useState(false);
  const [down, setDown] = useState(false);
  const V = {
    default: {
      background: 'var(--color-primary)',
      color: 'var(--color-primary-foreground)',
      border: '1px solid transparent',
      opacity: hov ? 0.9 : 1
    },
    outline: {
      background: hov ? 'var(--color-muted)' : 'transparent',
      color: 'var(--color-foreground)',
      border: '1px solid var(--color-border)'
    },
    ghost: {
      background: hov ? 'var(--color-muted)' : 'transparent',
      color: 'var(--color-foreground)',
      border: '1px solid transparent'
    },
    glass: {
      background: 'var(--glass-bg)',
      backdropFilter: 'blur(var(--glass-blur))',
      WebkitBackdropFilter: 'blur(var(--glass-blur))',
      color: 'var(--color-foreground)',
      border: '1px solid var(--glass-border)',
      opacity: hov ? 0.9 : 1
    },
    destructive: {
      background: 'var(--color-destructive)',
      color: 'var(--color-destructive-foreground)',
      border: '1px solid transparent',
      opacity: hov ? 0.9 : 1
    }
  }[variant];
  return /*#__PURE__*/React.createElement("button", _extends({
    type: "button",
    disabled: disabled,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => {
      setHov(false);
      setDown(false);
    },
    onMouseDown: () => setDown(true),
    onMouseUp: () => setDown(false),
    style: {
      display: 'inline-flex',
      alignItems: 'center',
      justifyContent: 'center',
      gap: 8,
      whiteSpace: 'nowrap',
      borderRadius: 6,
      fontFamily: 'inherit',
      fontWeight: 500,
      letterSpacing: 'inherit',
      cursor: disabled ? 'default' : 'pointer',
      transition: 'background-color 150ms, opacity 150ms, transform 180ms var(--spring-bouncy)',
      transform: down && !disabled ? 'scale(var(--press-scale-subtle))' : 'scale(1)',
      ...SIZES[size],
      ...V,
      ...(disabled ? {
        opacity: 0.5,
        pointerEvents: 'none'
      } : null),
      ...style
    }
  }, rest), children);
}
Object.assign(__ds_scope, { Button });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/Button.jsx", error: String((e && e.message) || e) }); }

// components/core/Icon.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
const toPascal = s => String(s).replace(/(^|[-_ ])(\w)/g, (_, a, b) => b.toUpperCase());
/** Lucide icon renderer. Requires the Lucide UMD script (window.lucide) on the page. */
function Icon({
  name,
  size = 16,
  strokeWidth = 2,
  color = 'currentColor',
  fill = 'none',
  style,
  ...rest
}) {
  const lib = typeof window !== 'undefined' ? window.lucide : null;
  const node = lib && lib.icons ? lib.icons[toPascal(name)] || lib.icons[name] : null;
  const kids = node ? node[0] === 'svg' ? node[2] : node : [];
  return /*#__PURE__*/React.createElement("svg", _extends({
    xmlns: "http://www.w3.org/2000/svg",
    width: size,
    height: size,
    viewBox: "0 0 24 24",
    fill: fill,
    stroke: color,
    strokeWidth: strokeWidth,
    strokeLinecap: "round",
    strokeLinejoin: "round",
    "aria-hidden": "true",
    style: {
      flexShrink: 0,
      display: 'block',
      color,
      ...style
    }
  }, rest), (kids || []).map(([tag, attrs], i) => React.createElement(tag, {
    key: i,
    ...attrs
  })));
}
Object.assign(__ds_scope, { Icon });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/Icon.jsx", error: String((e && e.message) || e) }); }

// components/core/Input.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
const {
  useState
} = React;
function Input({
  style,
  icon,
  size = 'default',
  ...rest
}) {
  const [focus, setFocus] = useState(false);
  const h = size === 'sm' ? 32 : 40;
  const field = /*#__PURE__*/React.createElement("input", _extends({}, rest, {
    onFocus: e => {
      setFocus(true);
      rest.onFocus && rest.onFocus(e);
    },
    onBlur: e => {
      setFocus(false);
      rest.onBlur && rest.onBlur(e);
    },
    style: {
      display: 'flex',
      height: h,
      width: '100%',
      boxSizing: 'border-box',
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--color-input)',
      color: 'var(--color-foreground)',
      padding: icon ? '8px 12px 8px 36px' : '8px 12px',
      fontSize: 14,
      fontFamily: 'inherit',
      letterSpacing: 'inherit',
      outline: 'none',
      boxShadow: focus ? '0 0 0 2px var(--color-background), 0 0 0 4px var(--color-ring)' : 'none',
      ...(rest.disabled ? {
        opacity: 0.5,
        cursor: 'not-allowed'
      } : null),
      ...style
    }
  }));
  if (!icon) return field;
  return /*#__PURE__*/React.createElement("div", {
    style: {
      position: 'relative',
      width: '100%'
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      position: 'absolute',
      left: 12,
      top: '50%',
      transform: 'translateY(-50%)',
      color: 'var(--color-muted-foreground)',
      display: 'flex',
      pointerEvents: 'none'
    }
  }, icon), field);
}
Object.assign(__ds_scope, { Input });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/Input.jsx", error: String((e && e.message) || e) }); }

// components/core/Label.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
function Label({
  style,
  children,
  ...rest
}) {
  return /*#__PURE__*/React.createElement("label", _extends({
    style: {
      display: 'block',
      fontSize: 14,
      fontWeight: 500,
      lineHeight: 1,
      color: 'var(--color-foreground)',
      ...style
    }
  }, rest), children);
}
Object.assign(__ds_scope, { Label });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/Label.jsx", error: String((e && e.message) || e) }); }

// components/core/Select.jsx
try { (() => {
const {
  useState,
  useRef,
  useEffect
} = React;
function Select({
  value,
  onValueChange,
  options = [],
  placeholder = 'Select…',
  variant = 'default',
  style
}) {
  const [open, setOpen] = useState(false);
  const ref = useRef(null);
  useEffect(() => {
    if (!open) return;
    const h = e => {
      if (ref.current && !ref.current.contains(e.target)) setOpen(false);
    };
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, [open]);
  const cur = options.find(o => o.value === value);
  const ghost = variant === 'ghost';
  return /*#__PURE__*/React.createElement("div", {
    ref: ref,
    style: {
      position: 'relative',
      display: ghost ? 'inline-block' : 'block',
      ...style
    }
  }, /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: () => setOpen(!open),
    style: {
      display: 'flex',
      width: ghost ? 'auto' : '100%',
      height: ghost ? 'auto' : 32,
      alignItems: 'center',
      justifyContent: 'space-between',
      gap: 6,
      borderRadius: ghost ? 8 : 6,
      border: ghost ? 0 : '1px solid var(--color-border)',
      background: ghost ? 'transparent' : 'var(--color-background)',
      padding: '6px 8px',
      fontSize: 14,
      fontWeight: ghost ? 500 : 400,
      fontFamily: 'inherit',
      cursor: 'pointer',
      color: cur ? 'var(--color-foreground)' : 'var(--color-muted-foreground)'
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 8,
      minWidth: 0
    }
  }, cur && cur.color ? /*#__PURE__*/React.createElement("span", {
    style: {
      width: 10,
      height: 10,
      borderRadius: 9999,
      background: cur.color,
      flexShrink: 0
    }
  }) : null, /*#__PURE__*/React.createElement("span", {
    style: {
      overflow: 'hidden',
      textOverflow: 'ellipsis',
      whiteSpace: 'nowrap'
    }
  }, cur ? cur.label : placeholder)), /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "chevron-down",
    size: 14,
    color: "var(--color-muted-foreground)"
  })), open ? /*#__PURE__*/React.createElement("div", {
    role: "listbox",
    style: {
      position: 'absolute',
      zIndex: 50,
      top: 'calc(100% + 4px)',
      left: 0,
      minWidth: '100%',
      width: 'max-content',
      maxHeight: 256,
      overflowY: 'auto',
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--color-card)',
      color: 'var(--color-card-foreground)',
      boxShadow: 'var(--shadow-md)',
      padding: 4,
      boxSizing: 'border-box'
    }
  }, options.map(o => /*#__PURE__*/React.createElement(SelectItem, {
    key: o.value,
    option: o,
    selected: o.value === value,
    onPick: () => {
      onValueChange && onValueChange(o.value);
      setOpen(false);
    }
  }))) : null);
}
function SelectItem({
  option,
  selected,
  onPick
}) {
  const [hov, setHov] = useState(false);
  return /*#__PURE__*/React.createElement("div", {
    role: "option",
    "aria-selected": selected,
    onClick: onPick,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    style: {
      position: 'relative',
      display: 'flex',
      alignItems: 'center',
      gap: 8,
      borderRadius: 4,
      padding: '6px 8px 6px 32px',
      fontSize: 14,
      cursor: 'default',
      background: hov ? 'var(--color-muted)' : 'transparent'
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      position: 'absolute',
      left: 8
    }
  }, selected ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "check",
    size: 14
  }) : null), option.color ? /*#__PURE__*/React.createElement("span", {
    style: {
      width: 10,
      height: 10,
      borderRadius: 9999,
      background: option.color,
      flexShrink: 0
    }
  }) : null, option.label);
}
Object.assign(__ds_scope, { Select });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/Select.jsx", error: String((e && e.message) || e) }); }

// components/core/Switch.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
function Switch({
  checked = false,
  onCheckedChange,
  disabled,
  style,
  ...rest
}) {
  return /*#__PURE__*/React.createElement("button", _extends({
    type: "button",
    role: "switch",
    "aria-checked": checked,
    disabled: disabled,
    onClick: () => onCheckedChange && onCheckedChange(!checked),
    style: {
      display: 'inline-flex',
      alignItems: 'center',
      flexShrink: 0,
      width: 38,
      height: 22,
      borderRadius: 9999,
      border: 0,
      padding: 0,
      background: checked ? 'var(--color-primary)' : 'var(--color-muted-foreground)',
      cursor: disabled ? 'not-allowed' : 'pointer',
      opacity: disabled ? 0.5 : 1,
      transition: 'background-color 200ms ease',
      ...style
    }
  }, rest), /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'block',
      width: 18,
      height: 18,
      borderRadius: 9999,
      background: '#fff',
      boxShadow: '0 4px 6px -1px rgb(0 0 0 / 0.1), 0 2px 4px -2px rgb(0 0 0 / 0.1)',
      transform: checked ? 'translateX(18px)' : 'translateX(2px)',
      transition: 'transform 280ms var(--spring-bouncy)'
    }
  }));
}
Object.assign(__ds_scope, { Switch });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/core/Switch.jsx", error: String((e && e.message) || e) }); }

// components/navigation/Fab.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
const {
  useState
} = React;
function Fab({
  icon = 'plus',
  size = 'lg',
  disabled,
  style,
  ...rest
}) {
  const [hov, setHov] = useState(false);
  const [down, setDown] = useState(false);
  const px = size === 'lg' ? 56 : 44;
  return /*#__PURE__*/React.createElement("button", _extends({
    type: "button",
    "aria-label": "Add task",
    disabled: disabled,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => {
      setHov(false);
      setDown(false);
    },
    onMouseDown: () => setDown(true),
    onMouseUp: () => setDown(false),
    style: {
      width: px,
      height: px,
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      border: 0,
      borderRadius: 9999,
      cursor: 'pointer',
      background: 'var(--color-primary)',
      color: 'var(--color-primary-foreground)',
      boxShadow: disabled ? 'none' : hov ? 'var(--shadow-fab-hover)' : 'var(--shadow-fab)',
      filter: hov ? 'brightness(1.06)' : 'none',
      transform: down ? 'scale(0.94)' : 'scale(1)',
      opacity: disabled ? 0.4 : 1,
      transition: 'transform 220ms var(--spring-bouncy), box-shadow 140ms ease, filter 140ms ease',
      ...style
    }
  }, rest), /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: icon,
    size: size === 'lg' ? 28 : 24,
    strokeWidth: 2.5,
    style: {
      transform: hov ? 'rotate(90deg)' : 'none',
      transition: 'transform 320ms var(--spring-bouncy)'
    }
  }));
}
Object.assign(__ds_scope, { Fab });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/navigation/Fab.jsx", error: String((e && e.message) || e) }); }

// components/navigation/NavItem.jsx
try { (() => {
const {
  useState
} = React;
function NavItem({
  icon,
  color,
  label,
  count,
  selected,
  onClick,
  depth = 0,
  touch = false,
  style
}) {
  const [hov, setHov] = useState(false);
  return /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: onClick,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    style: {
      display: 'flex',
      width: '100%',
      alignItems: 'center',
      gap: touch ? 12 : 8,
      borderRadius: touch ? 8 : 6,
      padding: touch ? '10px 8px' : '6px 8px',
      paddingLeft: 8 + depth * 14,
      border: 0,
      textAlign: 'left',
      fontSize: 14,
      fontFamily: 'inherit',
      cursor: 'pointer',
      color: 'var(--color-foreground)',
      fontWeight: selected ? 500 : 400,
      background: selected || hov ? touch ? 'color-mix(in oklch, var(--color-accent) 10%, transparent)' : 'var(--color-muted)' : 'transparent',
      ...style
    }
  }, icon ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: icon,
    size: touch ? 16 : 14,
    color: touch && icon === 'star' ? 'var(--color-primary)' : 'var(--color-muted-foreground)'
  }) : /*#__PURE__*/React.createElement("span", {
    "aria-hidden": "true",
    style: {
      width: touch ? 12 : 8,
      height: touch ? 12 : 8,
      flexShrink: 0,
      borderRadius: 9999,
      background: color || 'var(--color-muted-foreground)',
      border: touch ? '1px solid var(--color-border)' : 0,
      boxSizing: 'border-box'
    }
  }), /*#__PURE__*/React.createElement("span", {
    style: {
      flex: 1,
      minWidth: 0,
      overflow: 'hidden',
      textOverflow: 'ellipsis',
      whiteSpace: 'nowrap'
    }
  }, label), count ? /*#__PURE__*/React.createElement("span", {
    style: {
      fontSize: touch ? 11 : 10,
      color: 'var(--color-muted-foreground)',
      fontVariantNumeric: 'tabular-nums'
    }
  }, count) : null);
}
Object.assign(__ds_scope, { NavItem });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/navigation/NavItem.jsx", error: String((e && e.message) || e) }); }

// components/navigation/SectionHeader.jsx
try { (() => {
function SectionHeader({
  children,
  count,
  action,
  sticky,
  style
}) {
  return /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'space-between',
      gap: 8,
      padding: '12px 8px 4px',
      fontSize: 10,
      fontWeight: 600,
      textTransform: 'uppercase',
      letterSpacing: '0.025em',
      color: 'var(--color-muted-foreground)',
      ...(sticky ? {
        position: 'sticky',
        top: 0,
        zIndex: 1,
        background: 'inherit'
      } : null),
      ...style
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 8
    }
  }, children, count != null ? /*#__PURE__*/React.createElement("span", {
    style: {
      fontWeight: 400,
      textTransform: 'none'
    }
  }, count) : null), action);
}
Object.assign(__ds_scope, { SectionHeader });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/navigation/SectionHeader.jsx", error: String((e && e.message) || e) }); }

// components/navigation/SegmentedControl.jsx
try { (() => {
const {
  useState,
  useRef,
  useLayoutEffect
} = React;
function useIndicator(ref, index, deps) {
  const [box, setBox] = useState(null);
  useLayoutEffect(() => {
    const el = ref.current && ref.current.querySelectorAll('[data-seg]')[index];
    if (!el) {
      setBox(null);
      return;
    }
    const m = () => setBox({
      x: el.offsetLeft,
      y: el.offsetTop,
      w: el.offsetWidth,
      h: el.offsetHeight
    });
    m();
    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(m) : null;
    ro && ro.observe(ref.current);
    return () => ro && ro.disconnect();
  }, [index, ...deps]);
  return box;
}
function SegmentedControl({
  options = [],
  value,
  onChange,
  variant = 'subtle',
  fill = false,
  style
}) {
  const primary = variant === 'primary';
  const ref = useRef(null);
  const idx = options.findIndex(o => (typeof o === 'string' ? o : o.value) === value);
  const box = useIndicator(ref, idx, [options.length, fill, variant]);
  const [moved, setMoved] = useState(false);
  return /*#__PURE__*/React.createElement("div", {
    ref: ref,
    style: {
      position: 'relative',
      display: 'flex',
      alignItems: 'stretch',
      gap: primary ? 0 : 2,
      borderRadius: 8,
      padding: primary ? 0 : 2,
      overflow: 'hidden',
      width: fill ? '100%' : 'auto',
      boxSizing: 'border-box',
      background: primary ? 'transparent' : 'color-mix(in oklch, var(--color-muted) 40%, transparent)',
      border: primary ? '1px solid var(--color-border)' : '0',
      ...style
    }
  }, box ? /*#__PURE__*/React.createElement("span", {
    "aria-hidden": "true",
    style: {
      position: 'absolute',
      left: 0,
      top: box.y,
      width: box.w,
      height: box.h,
      transform: 'translateX(' + box.x + 'px)',
      borderRadius: primary ? 7 : 6,
      background: primary ? 'var(--color-primary)' : 'var(--color-background)',
      boxShadow: primary ? 'none' : 'var(--shadow-sm)',
      transition: moved ? 'transform var(--duration-slide) var(--spring-soft), width var(--duration-slide) var(--spring-soft)' : 'none'
    }
  }) : null, options.map((o, i) => {
    const v = typeof o === 'string' ? o : o.value;
    const l = typeof o === 'string' ? o : o.label;
    const on = v === value;
    return /*#__PURE__*/React.createElement("button", {
      key: v,
      "data-seg": "",
      type: "button",
      onClick: () => {
        setMoved(true);
        onChange && onChange(v);
      },
      style: {
        position: 'relative',
        zIndex: 1,
        flex: fill ? 1 : 'none',
        margin: 0,
        WebkitAppearance: 'none',
        appearance: 'none',
        lineHeight: 1.25,
        borderRadius: primary ? 7 : 6,
        border: 0,
        cursor: 'pointer',
        fontFamily: 'inherit',
        fontWeight: 500,
        transition: 'color 200ms ease',
        padding: primary ? '8px 12px' : '4px 10px',
        fontSize: primary ? 14 : 12,
        background: 'transparent',
        color: on ? primary ? 'var(--color-primary-foreground)' : 'var(--color-foreground)' : 'var(--color-muted-foreground)'
      }
    }, l);
  }));
}
Object.assign(__ds_scope, { SegmentedControl });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/navigation/SegmentedControl.jsx", error: String((e && e.message) || e) }); }

// components/navigation/TabBar.jsx
try { (() => {
const DEFAULT_TABS = [{
  key: 'inbox',
  icon: 'inbox',
  label: 'Inbox'
}, {
  key: 'today',
  icon: 'calendar',
  label: 'Today'
}, {
  key: 'upcoming',
  icon: 'calendar-days',
  label: 'Upcoming'
}, {
  key: 'browse',
  icon: 'layout-grid',
  label: 'Browse'
}];
function TabBar({
  tabs = DEFAULT_TABS,
  active = 'inbox',
  onChange,
  style
}) {
  return /*#__PURE__*/React.createElement("nav", {
    style: {
      display: 'flex',
      justifyContent: 'center',
      padding: '0 16px',
      ...style
    }
  }, /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      width: '100%',
      maxWidth: 448,
      alignItems: 'center',
      justifyContent: 'space-around',
      gap: 4,
      borderRadius: 26,
      padding: '6px 8px',
      background: 'var(--color-card)',
      border: '0.5px solid var(--color-border)',
      boxShadow: 'var(--shadow-tabbar)',
      boxSizing: 'border-box'
    }
  }, tabs.map(t => {
    const on = t.key === active;
    const c = on ? 'var(--color-primary)' : 'var(--color-muted-foreground)';
    return /*#__PURE__*/React.createElement("button", {
      key: t.key,
      type: "button",
      "aria-label": t.label,
      onClick: () => onChange && onChange(t.key),
      style: {
        display: 'flex',
        flex: 1,
        flexDirection: 'column',
        alignItems: 'center',
        gap: 2,
        borderRadius: 20,
        padding: '6px 0',
        border: 0,
        background: 'none',
        cursor: 'pointer',
        fontFamily: 'inherit'
      }
    }, /*#__PURE__*/React.createElement("span", {
      key: on ? 'on' : 'off',
      style: {
        display: 'flex',
        animation: on ? 'cria-hop 420ms var(--spring-smooth)' : 'none'
      }
    }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
      name: t.icon,
      size: 20,
      color: c
    })), /*#__PURE__*/React.createElement("span", {
      style: {
        fontSize: 10,
        fontWeight: 500,
        color: c,
        transition: 'color 200ms ease'
      }
    }, t.label));
  })));
}
Object.assign(__ds_scope, { DEFAULT_TABS, TabBar });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/navigation/TabBar.jsx", error: String((e && e.message) || e) }); }

// components/overlays/ContextMenu.jsx
try { (() => {
const {
  useState,
  useEffect
} = React;
function MenuPanel({
  items = [],
  onSelect,
  style
}) {
  return /*#__PURE__*/React.createElement("div", {
    role: "menu",
    style: {
      minWidth: 192,
      overflow: 'hidden',
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--color-card)',
      color: 'var(--color-card-foreground)',
      padding: 4,
      boxShadow: 'var(--shadow-md)',
      boxSizing: 'border-box',
      transformOrigin: 'top left',
      animation: 'cria-pop-in 200ms var(--spring-soft)',
      ...style
    }
  }, items.map((it, i) => it === 'separator' || it.separator ? /*#__PURE__*/React.createElement("div", {
    key: i,
    style: {
      height: 1,
      background: 'var(--color-border)',
      margin: '4px -4px'
    }
  }) : /*#__PURE__*/React.createElement(MenuItem, {
    key: i,
    item: it,
    onSelect: onSelect
  })));
}
function MenuItem({
  item,
  onSelect
}) {
  const [hov, setHov] = useState(false);
  return /*#__PURE__*/React.createElement("div", {
    role: "menuitem",
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    onClick: () => {
      item.onSelect && item.onSelect();
      onSelect && onSelect(item);
    },
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 8,
      borderRadius: 4,
      padding: '6px 8px',
      fontSize: 14,
      cursor: 'default',
      userSelect: 'none',
      background: hov ? 'var(--color-muted)' : 'transparent',
      color: item.destructive ? 'var(--color-destructive)' : 'var(--color-foreground)'
    }
  }, item.icon ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: item.icon,
    size: 14
  }) : null, /*#__PURE__*/React.createElement("span", {
    style: {
      flex: 1
    }
  }, item.label), item.shortcut ? /*#__PURE__*/React.createElement("span", {
    style: {
      marginLeft: 'auto',
      fontSize: 12,
      letterSpacing: '0.1em',
      color: 'var(--color-muted-foreground)'
    }
  }, item.shortcut) : null);
}
function ContextMenu({
  items,
  children
}) {
  const [pos, setPos] = useState(null);
  useEffect(() => {
    if (!pos) return;
    const h = () => setPos(null);
    window.addEventListener('click', h);
    return () => window.removeEventListener('click', h);
  }, [pos]);
  return /*#__PURE__*/React.createElement("div", {
    onContextMenu: e => {
      e.preventDefault();
      setPos({
        x: e.clientX,
        y: e.clientY
      });
    }
  }, children, pos ? /*#__PURE__*/React.createElement(MenuPanel, {
    items: items,
    onSelect: () => setPos(null),
    style: {
      position: 'fixed',
      left: pos.x,
      top: pos.y,
      zIndex: 60,
      animation: 'cria-fade-in 120ms ease-out'
    }
  }) : null);
}
Object.assign(__ds_scope, { MenuPanel, ContextMenu });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/overlays/ContextMenu.jsx", error: String((e && e.message) || e) }); }

// components/overlays/Dialog.jsx
try { (() => {
function Dialog({
  open = true,
  onClose,
  title,
  width = 512,
  glass = true,
  fixed = false,
  align = 'top',
  children,
  style
}) {
  if (!open) return null;
  return /*#__PURE__*/React.createElement("div", {
    onClick: onClose,
    style: {
      position: fixed ? 'fixed' : 'absolute',
      inset: 0,
      zIndex: 50,
      display: 'flex',
      justifyContent: 'center',
      alignItems: align === 'top' ? 'flex-start' : 'center',
      paddingTop: align === 'top' ? 96 : 16,
      padding: align === 'top' ? '96px 16px 16px' : 16,
      background: 'rgba(0,0,0,0.5)',
      animation: 'cria-fade-in 180ms ease-out'
    }
  }, /*#__PURE__*/React.createElement("div", {
    onClick: e => e.stopPropagation(),
    style: {
      width: '100%',
      maxWidth: width,
      boxSizing: 'border-box',
      borderRadius: 8,
      padding: 16,
      boxShadow: 'var(--shadow-lg)',
      background: glass ? 'var(--glass-bg)' : 'var(--color-card)',
      backdropFilter: glass ? 'blur(var(--glass-blur))' : undefined,
      WebkitBackdropFilter: glass ? 'blur(var(--glass-blur))' : undefined,
      border: '1px solid ' + (glass ? 'var(--glass-border)' : 'var(--color-border)'),
      animation: 'cria-dialog-in 280ms var(--spring-soft)',
      ...style
    }
  }, title ? /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'space-between',
      marginBottom: 12
    }
  }, /*#__PURE__*/React.createElement("h2", {
    style: {
      margin: 0,
      fontSize: 14,
      fontWeight: 600
    }
  }, title), /*#__PURE__*/React.createElement("button", {
    type: "button",
    "aria-label": "Close",
    onClick: onClose,
    style: {
      border: 0,
      background: 'none',
      padding: 4,
      borderRadius: 4,
      cursor: 'pointer',
      color: 'var(--color-muted-foreground)',
      display: 'flex'
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "x",
    size: 16
  }))) : null, children));
}
Object.assign(__ds_scope, { Dialog });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/overlays/Dialog.jsx", error: String((e && e.message) || e) }); }

// components/overlays/Popover.jsx
try { (() => {
const {
  useState,
  useRef,
  useEffect
} = React;
function Popover({
  trigger,
  children,
  open: openProp,
  onOpenChange,
  align = 'start',
  width,
  style
}) {
  const [inner, setInner] = useState(false);
  const open = openProp !== undefined ? openProp : inner;
  const set = v => {
    setInner(v);
    onOpenChange && onOpenChange(v);
  };
  const ref = useRef(null);
  useEffect(() => {
    if (!open) return;
    const h = e => {
      if (ref.current && !ref.current.contains(e.target)) set(false);
    };
    document.addEventListener('mousedown', h);
    return () => document.removeEventListener('mousedown', h);
  }, [open]);
  return /*#__PURE__*/React.createElement("div", {
    ref: ref,
    style: {
      position: 'relative',
      display: 'inline-block'
    }
  }, /*#__PURE__*/React.createElement("span", {
    onClick: () => set(!open),
    style: {
      display: 'inline-flex'
    }
  }, trigger), open ? /*#__PURE__*/React.createElement("div", {
    style: {
      position: 'absolute',
      zIndex: 50,
      top: 'calc(100% + 6px)',
      [align === 'end' ? 'right' : 'left']: 0,
      width,
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--glass-bg)',
      backdropFilter: 'blur(var(--glass-blur))',
      WebkitBackdropFilter: 'blur(var(--glass-blur))',
      color: 'var(--color-card-foreground)',
      boxShadow: 'var(--shadow-md)',
      padding: 8,
      boxSizing: 'border-box',
      transformOrigin: align === 'end' ? 'top right' : 'top left',
      animation: 'cria-pop-in 220ms var(--spring-soft)',
      ...style
    }
  }, typeof children === 'function' ? children(() => set(false)) : children) : null);
}
function PopoverItem({
  icon,
  selected,
  children,
  onClick
}) {
  const [hov, setHov] = useState(false);
  return /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: onClick,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    style: {
      display: 'flex',
      width: '100%',
      alignItems: 'center',
      gap: 8,
      borderRadius: 6,
      padding: '6px 8px',
      border: 0,
      textAlign: 'left',
      fontSize: 14,
      fontFamily: 'inherit',
      color: 'var(--color-foreground)',
      cursor: 'pointer',
      background: hov || selected ? 'var(--color-muted)' : 'transparent',
      transition: 'background-color 120ms ease'
    }
  }, icon, /*#__PURE__*/React.createElement("span", {
    style: {
      flex: 1
    }
  }, children), selected ? /*#__PURE__*/React.createElement("span", {
    style: {
      color: 'var(--color-primary)'
    }
  }, "\u2713") : null);
}
Object.assign(__ds_scope, { Popover, PopoverItem });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/overlays/Popover.jsx", error: String((e && e.message) || e) }); }

// components/overlays/Sheet.jsx
try { (() => {
function Sheet({
  open = true,
  onClose,
  title,
  background = 'card',
  fixed = false,
  maxHeight = '88%',
  children,
  style
}) {
  if (!open) return null;
  const pos = fixed ? 'fixed' : 'absolute';
  return /*#__PURE__*/React.createElement("div", {
    role: "dialog",
    "aria-modal": "true",
    style: {
      position: pos,
      inset: 0,
      zIndex: 40,
      display: 'flex',
      flexDirection: 'column',
      justifyContent: 'flex-end'
    }
  }, /*#__PURE__*/React.createElement("div", {
    onClick: onClose,
    style: {
      position: 'absolute',
      inset: 0,
      background: 'var(--overlay-backdrop)',
      backdropFilter: 'blur(4px)',
      WebkitBackdropFilter: 'blur(4px)',
      animation: 'cria-fade-in 200ms ease-out'
    }
  }), /*#__PURE__*/React.createElement("div", {
    style: {
      position: 'relative',
      zIndex: 1,
      display: 'flex',
      flexDirection: 'column',
      maxHeight,
      borderRadius: '16px 16px 0 0',
      paddingTop: 8,
      background: background === 'card' ? 'var(--sheet-bg)' : 'var(--sheet-bg-grouped)',
      boxShadow: 'var(--shadow-sheet)',
      borderTop: '1px solid var(--sheet-border)',
      animation: 'cria-sheet-up 350ms var(--spring-snappy)',
      ...style
    }
  }, /*#__PURE__*/React.createElement("div", {
    style: {
      margin: '0 auto 8px',
      width: 36,
      height: 4,
      flexShrink: 0,
      borderRadius: 9999,
      background: 'color-mix(in oklch, var(--color-muted-foreground) 30%, transparent)'
    }
  }), title ? /*#__PURE__*/React.createElement("div", {
    style: {
      padding: '2px 12px 10px',
      textAlign: 'center',
      fontSize: 14,
      fontWeight: 600,
      color: 'var(--color-muted-foreground)',
      overflow: 'hidden',
      textOverflow: 'ellipsis',
      whiteSpace: 'nowrap'
    }
  }, title) : null, /*#__PURE__*/React.createElement("div", {
    style: {
      minHeight: 0,
      overflowY: 'auto'
    }
  }, children)));
}
Object.assign(__ds_scope, { Sheet });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/overlays/Sheet.jsx", error: String((e && e.message) || e) }); }

// components/overlays/UndoToast.jsx
try { (() => {
const {
  useEffect,
  useState
} = React;
function UndoToast({
  message,
  onUndo,
  duration = 5000,
  style
}) {
  const [p, setP] = useState(1);
  useEffect(() => {
    const start = Date.now();
    let raf;
    const tick = () => {
      const v = Math.max(0, 1 - (Date.now() - start) / duration);
      setP(v);
      if (v > 0) raf = requestAnimationFrame(tick);
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [duration, message]);
  return /*#__PURE__*/React.createElement("div", {
    role: "status",
    style: {
      display: 'flex',
      flexDirection: 'column',
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--color-card)',
      boxShadow: 'var(--shadow-lg)',
      overflow: 'hidden',
      animation: 'cria-toast-up 340ms var(--spring-soft)',
      ...style
    }
  }, /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 12,
      padding: '8px 12px',
      fontSize: 12
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      maxWidth: 256,
      overflow: 'hidden',
      textOverflow: 'ellipsis',
      whiteSpace: 'nowrap',
      color: 'var(--color-foreground)'
    }
  }, message), /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: onUndo,
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 4,
      flexShrink: 0,
      border: 0,
      background: 'none',
      padding: 0,
      fontFamily: 'inherit',
      fontSize: 12,
      fontWeight: 500,
      color: 'var(--color-primary)',
      cursor: 'pointer'
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "undo-2",
    size: 14
  }), "Undo")), /*#__PURE__*/React.createElement("div", {
    style: {
      height: 2,
      background: 'var(--color-border)'
    }
  }, /*#__PURE__*/React.createElement("div", {
    style: {
      height: '100%',
      width: p * 100 + '%',
      background: 'var(--color-primary)'
    }
  })));
}
Object.assign(__ds_scope, { UndoToast });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/overlays/UndoToast.jsx", error: String((e && e.message) || e) }); }

// components/surfaces/ActionRow.jsx
try { (() => {
const {
  useState
} = React;
function ActionRow({
  icon,
  label,
  onClick,
  chevron,
  destructive,
  checked,
  trailing,
  style
}) {
  const [down, setDown] = useState(false);
  return /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: onClick,
    onMouseDown: () => setDown(true),
    onMouseUp: () => setDown(false),
    onMouseLeave: () => setDown(false),
    style: {
      display: 'flex',
      width: '100%',
      alignItems: 'center',
      gap: 12,
      padding: '12px 16px',
      border: 0,
      textAlign: 'left',
      fontSize: 16,
      fontFamily: 'inherit',
      cursor: 'pointer',
      background: down ? 'var(--color-muted)' : 'transparent',
      color: destructive ? 'var(--color-destructive)' : 'var(--color-foreground)',
      ...style
    }
  }, icon ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: icon,
    size: 20,
    color: destructive ? 'currentColor' : 'var(--color-muted-foreground)'
  }) : null, /*#__PURE__*/React.createElement("span", {
    style: {
      flex: 1
    }
  }, label), trailing, checked ? /*#__PURE__*/React.createElement("span", {
    style: {
      color: 'var(--color-primary)'
    }
  }, "\u2713") : null, chevron ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "chevron-right",
    size: 16,
    color: "var(--color-muted-foreground)"
  }) : null);
}
Object.assign(__ds_scope, { ActionRow });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/surfaces/ActionRow.jsx", error: String((e && e.message) || e) }); }

// components/surfaces/InsetList.jsx
try { (() => {
function InsetList({
  children,
  style
}) {
  const kids = React.Children.toArray(children).filter(Boolean);
  return /*#__PURE__*/React.createElement("div", {
    style: {
      borderRadius: 10,
      overflow: 'hidden',
      background: 'var(--surface-inset)',
      ...style
    }
  }, kids.map((c, i) => /*#__PURE__*/React.createElement("div", {
    key: i,
    style: {
      borderBottom: i < kids.length - 1 ? '1px solid var(--color-border)' : 0
    }
  }, c)));
}
Object.assign(__ds_scope, { InsetList });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/surfaces/InsetList.jsx", error: String((e && e.message) || e) }); }

// components/surfaces/ListRow.jsx
try { (() => {
const {
  useState
} = React;
function ListRow({
  icon,
  iconColor,
  color,
  label,
  detail,
  chevron,
  divider,
  onClick,
  children,
  style
}) {
  const [hov, setHov] = useState(false);
  return /*#__PURE__*/React.createElement("div", {
    role: onClick ? 'button' : undefined,
    onClick: onClick,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 12,
      padding: '12px 16px',
      fontSize: 14,
      cursor: onClick ? 'pointer' : 'default',
      color: 'var(--color-foreground)',
      background: hov && onClick ? 'var(--color-muted)' : 'transparent',
      borderBottom: divider ? '1px solid var(--color-border)' : 0,
      transition: 'background-color 120ms ease',
      ...style
    }
  }, icon ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: icon,
    size: 18,
    color: iconColor || 'var(--color-primary)'
  }) : color ? /*#__PURE__*/React.createElement("span", {
    style: {
      width: 10,
      height: 10,
      borderRadius: 9999,
      background: color,
      flexShrink: 0
    }
  }) : null, /*#__PURE__*/React.createElement("span", {
    style: {
      flex: 1,
      minWidth: 0
    }
  }, children || label), detail != null ? /*#__PURE__*/React.createElement("span", {
    style: {
      fontSize: 12,
      color: 'var(--color-muted-foreground)',
      fontVariantNumeric: 'tabular-nums'
    }
  }, detail) : null, chevron ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "chevron-right",
    size: 16,
    color: "var(--color-muted-foreground)"
  }) : null);
}
Object.assign(__ds_scope, { ListRow });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/surfaces/ListRow.jsx", error: String((e && e.message) || e) }); }

// components/surfaces/SurfaceCard.jsx
try { (() => {
function SurfaceCard({
  children,
  padded = false,
  style
}) {
  const kids = React.Children.toArray(children).filter(Boolean);
  return /*#__PURE__*/React.createElement("div", {
    style: {
      background: 'var(--color-card)',
      border: '1px solid var(--color-border)',
      borderRadius: 16,
      boxShadow: 'var(--shadow-card)',
      overflow: 'hidden',
      padding: padded ? 16 : 0,
      ...style
    }
  }, kids.map((c, i) => React.isValidElement(c) && typeof c.type !== 'string' && i < kids.length - 1 && c.props.divider === undefined ? React.cloneElement(c, {
    divider: true
  }) : c));
}
Object.assign(__ds_scope, { SurfaceCard });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/surfaces/SurfaceCard.jsx", error: String((e && e.message) || e) }); }

// components/tasks/Calendar.jsx
try { (() => {
const {
  useState
} = React;
const same = (a, b) => a && b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
function Calendar({
  selected,
  onSelect,
  onClear,
  month: m0,
  today = new Date(),
  weekStart = 1,
  marked = [],
  style
}) {
  const [month, setMonth] = useState(() => {
    const d = m0 || selected || today;
    return new Date(d.getFullYear(), d.getMonth(), 1);
  });
  const first = new Date(month.getFullYear(), month.getMonth(), 1);
  const offset = (first.getDay() - weekStart + 7) % 7;
  const days = Array.from({
    length: 42
  }, (_, i) => new Date(month.getFullYear(), month.getMonth(), 1 - offset + i));
  const names = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
  const heads = names.slice(weekStart).concat(names.slice(0, weekStart));
  const nav = d => setMonth(new Date(month.getFullYear(), month.getMonth() + d, 1));
  const navBtn = {
    display: 'inline-flex',
    alignItems: 'center',
    justifyContent: 'center',
    width: 28,
    height: 28,
    borderRadius: 6,
    border: 0,
    background: 'none',
    cursor: 'pointer',
    color: 'var(--color-foreground)'
  };
  return /*#__PURE__*/React.createElement("div", {
    style: {
      color: 'var(--color-foreground)',
      width: 252,
      ...style
    }
  }, /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'space-between',
      padding: '2px 2px 8px'
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      fontSize: 14,
      fontWeight: 600,
      paddingLeft: 6
    }
  }, month.toLocaleString('en-GB', {
    month: 'long',
    year: 'numeric'
  })), /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex'
    }
  }, /*#__PURE__*/React.createElement("button", {
    type: "button",
    "aria-label": "Previous month",
    style: navBtn,
    onClick: () => nav(-1)
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "chevron-left",
    size: 16
  })), /*#__PURE__*/React.createElement("button", {
    type: "button",
    "aria-label": "Next month",
    style: navBtn,
    onClick: () => nav(1)
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "chevron-right",
    size: 16
  })))), /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'grid',
      gridTemplateColumns: 'repeat(7, 1fr)',
      rowGap: 2,
      textAlign: 'center'
    }
  }, heads.map(h => /*#__PURE__*/React.createElement("div", {
    key: h,
    style: {
      fontSize: 11,
      color: 'var(--color-muted-foreground)',
      padding: '4px 0'
    }
  }, h)), days.map((d, i) => {
    const out = d.getMonth() !== month.getMonth();
    const sel = same(d, selected);
    const isToday = same(d, today);
    const mk = marked.some(x => same(x, d));
    return /*#__PURE__*/React.createElement("button", {
      key: i,
      type: "button",
      onClick: () => onSelect && onSelect(d),
      style: {
        position: 'relative',
        justifySelf: 'center',
        width: 34,
        height: 34,
        borderRadius: 9999,
        border: 0,
        fontFamily: 'inherit',
        fontSize: 13,
        cursor: 'pointer',
        background: sel ? 'var(--color-primary)' : 'transparent',
        color: sel ? 'var(--color-primary-foreground)' : isToday ? 'var(--color-primary)' : out ? 'var(--color-muted-foreground)' : 'var(--color-foreground)',
        fontWeight: isToday || sel ? 600 : 400,
        opacity: out ? 0.5 : 1
      }
    }, d.getDate(), mk && !sel ? /*#__PURE__*/React.createElement("span", {
      style: {
        position: 'absolute',
        bottom: 3,
        left: '50%',
        transform: 'translateX(-50%)',
        width: 4,
        height: 4,
        borderRadius: 9999,
        background: 'var(--color-muted-foreground)'
      }
    }) : null);
  })), onClear ? /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      justifyContent: 'flex-end',
      borderTop: '1px solid var(--color-border)',
      paddingTop: 4,
      marginTop: 6
    }
  }, /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: onClear,
    style: {
      border: 0,
      background: 'none',
      fontFamily: 'inherit',
      fontSize: 11,
      color: 'var(--color-muted-foreground)',
      cursor: 'pointer'
    }
  }, "Clear")) : null);
}
Object.assign(__ds_scope, { Calendar });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/Calendar.jsx", error: String((e && e.message) || e) }); }

// components/tasks/LabelChips.jsx
try { (() => {
function isLight(hex) {
  const m = String(hex || '').replace('#', '');
  if (m.length !== 6) return false;
  const r = parseInt(m.slice(0, 2), 16),
    g = parseInt(m.slice(2, 4), 16),
    b = parseInt(m.slice(4, 6), 16);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b > 160;
}
function LabelChips({
  labels = [],
  onRemove,
  style
}) {
  if (!labels.length) return null;
  return /*#__PURE__*/React.createElement("ul", {
    style: {
      display: 'flex',
      flexWrap: 'wrap',
      alignItems: 'center',
      gap: 4,
      margin: 0,
      padding: 0,
      listStyle: 'none',
      ...style
    }
  }, labels.map((l, i) => {
    const hex = l.color && /^#?[0-9a-f]{6}$/i.test(l.color) ? l.color[0] === '#' ? l.color : '#' + l.color : null;
    return /*#__PURE__*/React.createElement("li", {
      key: l.title + i,
      style: {
        display: 'inline-flex',
        alignItems: 'center',
        gap: 2,
        borderRadius: 9999,
        padding: '1px 6px',
        fontSize: 10,
        lineHeight: 1.25,
        background: hex || 'var(--color-muted)',
        color: hex ? isLight(hex) ? '#111' : '#fff' : 'inherit',
        border: hex ? 'none' : '1px solid var(--color-border)'
      }
    }, l.title, onRemove ? /*#__PURE__*/React.createElement("button", {
      type: "button",
      "aria-label": 'Remove label ' + l.title,
      onClick: e => {
        e.stopPropagation();
        onRemove(l);
      },
      style: {
        marginLeft: 2,
        border: 0,
        background: 'none',
        padding: 0,
        color: 'inherit',
        opacity: 0.7,
        cursor: 'pointer',
        fontSize: 10,
        lineHeight: 1
      }
    }, "\xD7") : null);
  }));
}
Object.assign(__ds_scope, { LabelChips });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/LabelChips.jsx", error: String((e && e.message) || e) }); }

// components/tasks/PickerPill.jsx
try { (() => {
const {
  useState
} = React;
function PickerPill({
  icon,
  label,
  value,
  iconColor,
  onClick,
  children,
  popoverWidth = 240,
  style
}) {
  const [hov, setHov] = useState(false);
  const set = value != null && value !== '';
  const btn = /*#__PURE__*/React.createElement("button", {
    type: "button",
    onClick: onClick,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    style: {
      display: 'inline-flex',
      alignItems: 'center',
      gap: 6,
      flexShrink: 0,
      borderRadius: 9999,
      border: '1px solid var(--color-border)',
      padding: '6px 12px',
      fontSize: 12,
      fontFamily: 'inherit',
      cursor: 'pointer',
      whiteSpace: 'nowrap',
      background: set || hov ? 'var(--color-muted)' : 'transparent',
      color: set ? 'var(--color-foreground)' : 'var(--color-muted-foreground)',
      transition: 'background-color 150ms',
      ...style
    }
  }, icon ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: icon,
    size: 14,
    color: set && iconColor ? iconColor : 'currentColor'
  }) : null, /*#__PURE__*/React.createElement("span", null, set ? value : label));
  if (!children) return btn;
  return /*#__PURE__*/React.createElement(__ds_scope.Popover, {
    trigger: btn,
    width: popoverWidth
  }, children);
}
Object.assign(__ds_scope, { PickerPill });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/PickerPill.jsx", error: String((e && e.message) || e) }); }

// components/tasks/PrioritySelect.jsx
try { (() => {
const {
  useState,
  useRef,
  useLayoutEffect
} = React;
function useIndicator(ref, index, deps) {
  const [box, setBox] = useState(null);
  useLayoutEffect(() => {
    const el = ref.current && ref.current.querySelectorAll('[data-seg]')[index];
    if (!el) {
      setBox(null);
      return;
    }
    const m = () => setBox({
      x: el.offsetLeft,
      y: el.offsetTop,
      w: el.offsetWidth,
      h: el.offsetHeight
    });
    m();
    const ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(m) : null;
    ro && ro.observe(ref.current);
    return () => ro && ro.disconnect();
  }, [index, ...deps]);
  return box;
}
const PRIORITY_META = [{
  value: 0,
  label: 'None',
  color: 'var(--color-muted-foreground)'
}, {
  value: 1,
  label: 'Low',
  color: 'var(--priority-1)'
}, {
  value: 2,
  label: 'Medium',
  color: 'var(--priority-2)'
}, {
  value: 3,
  label: 'High',
  color: 'var(--priority-3)'
}, {
  value: 4,
  label: 'Urgent',
  color: 'var(--priority-4)'
}, {
  value: 5,
  label: 'Critical',
  color: 'var(--priority-5)'
}];
function PrioritySelect({
  value = 0,
  onChange,
  variant = 'segmented',
  compact = false,
  style
}) {
  if (variant === 'pill') {
    const m = PRIORITY_META[value] || PRIORITY_META[0];
    const set = value > 0;
    return /*#__PURE__*/React.createElement(__ds_scope.Popover, {
      width: 160,
      style: {
        padding: 4
      },
      trigger: /*#__PURE__*/React.createElement("button", {
        type: "button",
        style: {
          display: 'inline-flex',
          alignItems: 'center',
          gap: 6,
          borderRadius: 9999,
          border: '1px solid var(--color-border)',
          padding: '6px 12px',
          fontSize: 12,
          fontFamily: 'inherit',
          cursor: 'pointer',
          background: set ? 'var(--color-muted)' : 'transparent',
          color: set ? 'var(--color-foreground)' : 'var(--color-muted-foreground)',
          ...style
        }
      }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
        name: "flag",
        size: 14,
        color: set ? m.color : 'currentColor',
        fill: set ? 'currentColor' : 'none'
      }), set ? m.label : 'Priority')
    }, close => PRIORITY_META.map(p => /*#__PURE__*/React.createElement(__ds_scope.PopoverItem, {
      key: p.value,
      selected: p.value === value,
      onClick: () => {
        onChange && onChange(p.value);
        close();
      },
      icon: /*#__PURE__*/React.createElement(__ds_scope.Icon, {
        name: "flag",
        size: 14,
        color: p.value ? p.color : 'var(--color-muted-foreground)',
        fill: p.value ? 'currentColor' : 'none'
      })
    }, p.label)));
  }
  const ref = useRef(null);
  const idx = Math.max(0, PRIORITY_META.findIndex(m => m.value === value));
  const box = useIndicator(ref, idx, [compact]);
  const [moved, setMoved] = useState(false);
  const cur = PRIORITY_META[idx];
  return /*#__PURE__*/React.createElement("div", {
    ref: ref,
    role: "radiogroup",
    "aria-label": "Priority",
    style: {
      display: 'inline-flex',
      width: '100%',
      alignItems: 'stretch',
      gap: 2,
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--color-input)',
      padding: 2,
      boxSizing: 'border-box',
      position: 'relative',
      ...style
    }
  }, box ? /*#__PURE__*/React.createElement("span", {
    "aria-hidden": "true",
    style: {
      position: 'absolute',
      left: 0,
      top: box.y,
      width: box.w,
      height: box.h,
      transform: 'translateX(' + box.x + 'px)',
      borderRadius: 5,
      background: cur.color,
      boxShadow: 'var(--shadow-sm)',
      transition: moved ? 'transform var(--duration-slide) var(--spring-soft), background-color var(--duration-slide) ease' : 'none'
    }
  }) : null, PRIORITY_META.map(m => {
    const sel = value === m.value;
    return /*#__PURE__*/React.createElement("button", {
      key: m.value,
      "data-seg": "",
      type: "button",
      role: "radio",
      "aria-checked": sel,
      title: m.label,
      onClick: () => {
        setMoved(true);
        onChange && onChange(m.value);
      },
      style: {
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        gap: 4,
        borderRadius: 5,
        border: 0,
        fontFamily: 'inherit',
        fontWeight: 500,
        cursor: 'pointer',
        padding: compact ? '2px 6px' : '4px 4px',
        fontSize: compact ? 10 : 11,
        flex: '1 1 0',
        minWidth: 0,
        overflow: 'hidden',
        position: 'relative',
        zIndex: 1,
        transition: 'color 200ms ease',
        background: 'transparent',
        color: sel ? '#fff' : compact && m.value ? m.color : 'var(--color-muted-foreground)'
      }
    }, m.value === 0 ? /*#__PURE__*/React.createElement("span", null, sel ? 'None' : '–') : compact ? /*#__PURE__*/React.createElement("span", {
      style: {
        fontVariantNumeric: 'tabular-nums'
      }
    }, m.value) : /*#__PURE__*/React.createElement(React.Fragment, null, /*#__PURE__*/React.createElement("span", {
      key: sel ? 'on' : 'off',
      style: {
        display: 'flex',
        transformOrigin: '30% 90%',
        animation: sel && moved ? 'cria-wiggle 520ms ease' : 'none'
      }
    }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
      name: "flag",
      size: 12,
      color: sel ? '#fff' : m.color,
      fill: sel ? 'currentColor' : 'none'
    })), sel ? /*#__PURE__*/React.createElement("span", {
      style: {
        whiteSpace: 'nowrap',
        overflow: 'hidden',
        textOverflow: 'ellipsis',
        animation: moved ? 'cria-fade-in 220ms ease' : 'none'
      }
    }, m.label) : null));
  }));
}
Object.assign(__ds_scope, { PRIORITY_META, PrioritySelect });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/PrioritySelect.jsx", error: String((e && e.message) || e) }); }

// components/tasks/TaskCheck.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
const {
  useState,
  useRef
} = React;
const SPARKS = [0, 60, 120, 180, 240, 300];
function TaskCheck({
  checked = false,
  onChange,
  size = 18,
  celebrate = true,
  style,
  ...rest
}) {
  const [hov, setHov] = useState(false);
  const [down, setDown] = useState(false);
  const [burst, setBurst] = useState(0);
  const prev = useRef(checked);
  if (prev.current !== checked) {
    if (checked && celebrate) setBurst(b => b + 1);
    prev.current = checked;
  }
  return /*#__PURE__*/React.createElement("button", _extends({
    type: "button",
    role: "checkbox",
    "aria-checked": checked,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => {
      setHov(false);
      setDown(false);
    },
    onMouseDown: () => setDown(true),
    onMouseUp: () => setDown(false),
    onClick: e => {
      e.stopPropagation();
      onChange && onChange(!checked);
    },
    style: {
      position: 'relative',
      width: size,
      height: size,
      flex: 'none',
      padding: 0,
      border: 0,
      background: 'none',
      cursor: 'pointer',
      overflow: 'visible',
      ...style
    }
  }, rest), burst ? /*#__PURE__*/React.createElement("span", {
    key: 'r' + burst,
    "aria-hidden": "true",
    style: {
      position: 'absolute',
      inset: 0,
      borderRadius: 9999,
      border: '2px solid var(--color-primary)',
      animation: 'cria-ring-burst var(--duration-celebrate) var(--spring-smooth) forwards',
      pointerEvents: 'none'
    }
  }) : null, burst ? SPARKS.map((a, i) => /*#__PURE__*/React.createElement("span", {
    key: 's' + burst + i,
    "aria-hidden": "true",
    style: {
      '--a': a + 'deg',
      position: 'absolute',
      left: '50%',
      top: '50%',
      width: 3,
      height: 3,
      margin: -1.5,
      borderRadius: 9999,
      background: i % 2 ? 'var(--priority-3)' : 'var(--color-primary)',
      opacity: 0,
      animation: 'cria-spark var(--duration-celebrate) var(--spring-smooth) 60ms forwards',
      pointerEvents: 'none'
    }
  })) : null, /*#__PURE__*/React.createElement("span", {
    key: 'c' + burst,
    style: {
      position: 'absolute',
      inset: 0,
      borderRadius: 9999,
      boxSizing: 'border-box',
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      border: '1.5px solid ' + (checked || hov ? 'var(--color-primary)' : 'var(--color-muted-foreground)'),
      opacity: checked || hov ? 1 : 0.55,
      backgroundColor: checked ? 'var(--color-primary)' : hov ? 'color-mix(in oklch, var(--color-primary) 12%, transparent)' : 'transparent',
      transform: down ? 'scale(0.85)' : hov && !checked ? 'scale(1.08)' : 'scale(1)',
      animation: burst ? 'cria-check-pop var(--duration-pop) var(--spring-smooth)' : 'none',
      transition: 'background-color 160ms ease, border-color 160ms ease, opacity 160ms ease, transform 200ms var(--spring-bouncy)'
    }
  }, checked || hov ? /*#__PURE__*/React.createElement("svg", {
    viewBox: "0 0 24 24",
    width: size * 0.62,
    height: size * 0.62,
    fill: "none",
    stroke: checked ? 'var(--color-primary-foreground)' : 'var(--color-primary)',
    strokeWidth: "3.5",
    strokeLinecap: "round",
    strokeLinejoin: "round",
    "aria-hidden": "true",
    style: {
      opacity: checked ? 1 : 0.6
    }
  }, /*#__PURE__*/React.createElement("path", {
    d: "M5 13l4 4L19 7",
    strokeDasharray: "24",
    style: {
      animation: burst && checked ? 'cria-tick-draw 280ms var(--spring-smooth) 80ms backwards' : 'none'
    }
  })) : null));
}
Object.assign(__ds_scope, { TaskCheck });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/TaskCheck.jsx", error: String((e && e.message) || e) }); }

// components/tasks/TaskRow.jsx
try { (() => {
function _extends() { return _extends = Object.assign ? Object.assign.bind() : function (n) { for (var e = 1; e < arguments.length; e++) { var t = arguments[e]; for (var r in t) ({}).hasOwnProperty.call(t, r) && (n[r] = t[r]); } return n; }, _extends.apply(null, arguments); }
const {
  useState,
  useRef
} = React;
const PRI = ['var(--color-muted-foreground)', 'var(--priority-1)', 'var(--priority-2)', 'var(--priority-3)', 'var(--priority-4)', 'var(--priority-5)'];
function TaskRow({
  title,
  done = false,
  onToggle,
  onClick,
  due,
  overdue,
  priority = 0,
  labels = [],
  color,
  project,
  checklist,
  percentDone = 0,
  repeating,
  hasAttachments,
  selected,
  focused,
  depth = 0,
  actions = true,
  touch = false,
  style,
  onDelete,
  onRename,
  hasChildren = false,
  expanded = true,
  onToggleExpand,
  childCount,
  ...rest
}) {
  const [hov, setHov] = useState(false);
  const [glow, setGlow] = useState(0);
  const prevDone = useRef(done);
  if (prevDone.current !== done) {
    if (done) setGlow(g => g + 1);
    prevDone.current = done;
  }
  const meta = due || priority > 0 || labels.length || percentDone > 0 || repeating || hasAttachments || checklist && checklist.total || project || hasChildren && !expanded && childCount;
  return /*#__PURE__*/React.createElement("li", _extends({}, rest, {
    onClick: onClick,
    onMouseEnter: () => setHov(true),
    onMouseLeave: () => setHov(false),
    style: {
      listStyle: 'none',
      position: 'relative',
      display: 'flex',
      alignItems: 'flex-start',
      gap: 12,
      paddingLeft: 28 + depth * 28,
      borderBottom: '1px solid var(--color-border)',
      cursor: 'default',
      background: selected ? 'color-mix(in oklch, var(--color-accent) 10%, transparent)' : hov ? 'color-mix(in oklch, var(--color-accent) 5%, transparent)' : 'transparent',
      boxShadow: focused ? 'inset 0 0 0 1px var(--color-primary)' : 'none',
      opacity: done ? 0.6 : 1,
      transition: 'background-color 150ms, opacity 400ms ease 200ms',
      animation: glow ? 'cria-row-glow 700ms ease-out' : 'none',
      ...style
    }
  }), /*#__PURE__*/React.createElement("div", {
    style: {
      display: 'flex',
      width: '100%',
      alignItems: 'flex-start',
      gap: 12,
      padding: touch ? '14px 20px 14px 0' : '12px 24px 12px 0',
      minWidth: 0
    }
  }, hasChildren ? /*#__PURE__*/React.createElement("button", {
    type: "button",
    "aria-label": expanded ? 'Collapse subtasks' : 'Expand subtasks',
    "aria-expanded": expanded,
    onClick: e => {
      e.stopPropagation();
      onToggleExpand && onToggleExpand(!expanded);
    },
    style: {
      position: 'absolute',
      left: 28 + depth * 28 - 22,
      top: touch ? 14 : 12,
      width: 18,
      height: 20,
      display: 'flex',
      alignItems: 'center',
      justifyContent: 'center',
      border: 0,
      borderRadius: 4,
      padding: 0,
      background: 'none',
      cursor: 'pointer',
      color: 'var(--color-muted-foreground)'
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "chevron-right",
    size: 14,
    style: {
      transform: expanded ? 'rotate(90deg)' : 'none',
      transition: 'transform 150ms var(--spring-snappy)'
    }
  })) : null, /*#__PURE__*/React.createElement(__ds_scope.TaskCheck, {
    checked: done,
    onChange: onToggle,
    style: {
      marginTop: 2
    }
  }), /*#__PURE__*/React.createElement("div", {
    style: {
      minWidth: 0,
      flex: 1
    }
  }, /*#__PURE__*/React.createElement("p", {
    style: {
      margin: 0,
      padding: '2px 4px',
      fontSize: touch ? 15 : 14,
      overflow: 'hidden',
      textOverflow: 'ellipsis',
      whiteSpace: 'nowrap',
      color: done ? 'var(--color-muted-foreground)' : 'var(--color-foreground)',
      transition: 'color 300ms ease'
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      backgroundImage: 'linear-gradient(currentColor, currentColor)',
      backgroundRepeat: 'no-repeat',
      backgroundPosition: '0 55%',
      backgroundSize: (done ? '100%' : '0%') + ' 1px',
      transition: 'background-size 320ms var(--spring-smooth) 60ms'
    }
  }, title)), meta ? /*#__PURE__*/React.createElement("div", {
    style: {
      marginTop: 2,
      display: 'flex',
      flexWrap: 'wrap',
      alignItems: 'center',
      columnGap: 8,
      rowGap: 2,
      padding: '0 4px',
      fontSize: 11,
      color: 'var(--color-muted-foreground)'
    }
  }, due ? /*#__PURE__*/React.createElement("span", {
    style: {
      color: overdue ? 'var(--color-destructive)' : undefined
    }
  }, "Due ", due) : null, hasAttachments ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "paperclip",
    size: 12
  }) : null, checklist && checklist.total ? /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 4
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: checklist.checked === checklist.total ? 'square-check' : 'square',
    size: 12,
    color: checklist.checked === checklist.total ? 'var(--color-primary)' : undefined
  }), /*#__PURE__*/React.createElement("span", {
    style: {
      fontVariantNumeric: 'tabular-nums'
    }
  }, checklist.checked, "/", checklist.total)) : null, priority > 0 ? /*#__PURE__*/React.createElement("span", {
    style: {
      color: PRI[priority],
      fontWeight: 700
    }
  }, '!'.repeat(Math.min(5, priority))) : null, /*#__PURE__*/React.createElement(__ds_scope.LabelChips, {
    labels: labels
  }), percentDone > 0 ? /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 6
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      height: 6,
      width: 64,
      overflow: 'hidden',
      borderRadius: 9999,
      background: 'var(--color-border)'
    }
  }, /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'block',
      height: '100%',
      width: Math.min(100, percentDone) + '%',
      borderRadius: 9999,
      background: 'var(--color-primary)'
    }
  })), /*#__PURE__*/React.createElement("span", {
    style: {
      fontVariantNumeric: 'tabular-nums'
    }
  }, Math.round(percentDone), "%")) : null, repeating ? /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "refresh-cw",
    size: 12
  }) : null, hasChildren && !expanded && childCount ? /*#__PURE__*/React.createElement("span", {
    style: {
      display: 'flex',
      alignItems: 'center',
      gap: 3
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "list-tree",
    size: 12
  }), childCount) : null, project ? /*#__PURE__*/React.createElement("span", {
    style: {
      marginLeft: 'auto',
      display: 'flex',
      alignItems: 'center',
      gap: 4
    }
  }, project, /*#__PURE__*/React.createElement("span", {
    style: {
      width: 6,
      height: 6,
      borderRadius: 9999,
      background: color || 'var(--color-muted-foreground)'
    }
  })) : null) : null), color && !project ? /*#__PURE__*/React.createElement("span", {
    "aria-hidden": "true",
    style: {
      marginTop: 6,
      width: 8,
      height: 8,
      flexShrink: 0,
      borderRadius: 9999,
      background: color
    }
  }) : null, actions && !touch ? /*#__PURE__*/React.createElement("div", {
    style: {
      marginTop: 4,
      display: 'flex',
      alignItems: 'center',
      gap: 4,
      opacity: hov ? 1 : 0,
      transition: 'opacity 150ms'
    }
  }, /*#__PURE__*/React.createElement("span", {
    onClick: e => {
      e.stopPropagation();
      onRename && onRename();
    },
    style: {
      padding: 4,
      color: 'var(--color-muted-foreground)',
      cursor: 'pointer'
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "pencil",
    size: 14
  })), /*#__PURE__*/React.createElement("span", {
    onClick: e => {
      e.stopPropagation();
      onDelete && onDelete();
    },
    style: {
      padding: 4,
      color: 'var(--color-muted-foreground)',
      cursor: 'pointer'
    }
  }, /*#__PURE__*/React.createElement(__ds_scope.Icon, {
    name: "trash-2",
    size: 14
  }))) : null));
}
Object.assign(__ds_scope, { TaskRow });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/TaskRow.jsx", error: String((e && e.message) || e) }); }

// components/tasks/UserSearch.jsx
try { (() => {
const {
  useState
} = React;
function UserSearch({
  users = [],
  placeholder = 'Search users…',
  onPick,
  style
}) {
  const [q, setQ] = useState('');
  const [focus, setFocus] = useState(false);
  const t = q.trim().toLowerCase();
  const res = t ? users.filter(u => (u.name + ' ' + u.username).toLowerCase().includes(t)) : [];
  return /*#__PURE__*/React.createElement("div", {
    style: {
      position: 'relative',
      ...style
    }
  }, /*#__PURE__*/React.createElement("input", {
    value: q,
    onChange: e => setQ(e.target.value),
    placeholder: placeholder,
    onFocus: () => setFocus(true),
    onBlur: () => setTimeout(() => setFocus(false), 150),
    style: {
      width: '100%',
      boxSizing: 'border-box',
      borderRadius: 6,
      border: '1px solid ' + (focus ? 'var(--color-primary)' : 'var(--color-border)'),
      background: 'var(--color-card)',
      color: 'var(--color-foreground)',
      padding: '6px 10px',
      fontSize: 14,
      fontFamily: 'inherit',
      outline: 'none'
    }
  }), focus && res.length ? /*#__PURE__*/React.createElement("ul", {
    style: {
      position: 'absolute',
      left: 0,
      top: '100%',
      zIndex: 50,
      marginTop: 4,
      width: '100%',
      maxHeight: 192,
      overflowY: 'auto',
      borderRadius: 6,
      border: '1px solid var(--color-border)',
      background: 'var(--color-card)',
      padding: '4px 0',
      boxShadow: 'var(--shadow-md)',
      listStyle: 'none',
      boxSizing: 'border-box'
    }
  }, res.map(u => /*#__PURE__*/React.createElement("li", {
    key: u.username
  }, /*#__PURE__*/React.createElement("button", {
    type: "button",
    onMouseDown: () => {
      onPick && onPick(u);
      setQ('');
    },
    style: {
      display: 'flex',
      width: '100%',
      alignItems: 'baseline',
      gap: 8,
      padding: '6px 10px',
      border: 0,
      background: 'none',
      textAlign: 'left',
      fontSize: 14,
      fontFamily: 'inherit',
      color: 'var(--color-foreground)',
      cursor: 'pointer'
    }
  }, u.name, /*#__PURE__*/React.createElement("span", {
    style: {
      fontSize: 12,
      color: 'var(--color-muted-foreground)'
    }
  }, "@", u.username))))) : null);
}
Object.assign(__ds_scope, { UserSearch });
})(); } catch (e) { __ds_ns.__errors.push({ path: "components/tasks/UserSearch.jsx", error: String((e && e.message) || e) }); }

__ds_ns.Button = __ds_scope.Button;

__ds_ns.Icon = __ds_scope.Icon;

__ds_ns.Input = __ds_scope.Input;

__ds_ns.Label = __ds_scope.Label;

__ds_ns.Select = __ds_scope.Select;

__ds_ns.Switch = __ds_scope.Switch;

__ds_ns.Fab = __ds_scope.Fab;

__ds_ns.NavItem = __ds_scope.NavItem;

__ds_ns.SectionHeader = __ds_scope.SectionHeader;

__ds_ns.SegmentedControl = __ds_scope.SegmentedControl;

__ds_ns.DEFAULT_TABS = __ds_scope.DEFAULT_TABS;

__ds_ns.TabBar = __ds_scope.TabBar;

__ds_ns.MenuPanel = __ds_scope.MenuPanel;

__ds_ns.ContextMenu = __ds_scope.ContextMenu;

__ds_ns.Dialog = __ds_scope.Dialog;

__ds_ns.Popover = __ds_scope.Popover;

__ds_ns.PopoverItem = __ds_scope.PopoverItem;

__ds_ns.Sheet = __ds_scope.Sheet;

__ds_ns.UndoToast = __ds_scope.UndoToast;

__ds_ns.ActionRow = __ds_scope.ActionRow;

__ds_ns.InsetList = __ds_scope.InsetList;

__ds_ns.ListRow = __ds_scope.ListRow;

__ds_ns.SurfaceCard = __ds_scope.SurfaceCard;

__ds_ns.Calendar = __ds_scope.Calendar;

__ds_ns.LabelChips = __ds_scope.LabelChips;

__ds_ns.PickerPill = __ds_scope.PickerPill;

__ds_ns.PRIORITY_META = __ds_scope.PRIORITY_META;

__ds_ns.PrioritySelect = __ds_scope.PrioritySelect;

__ds_ns.TaskCheck = __ds_scope.TaskCheck;

__ds_ns.TaskRow = __ds_scope.TaskRow;

__ds_ns.UserSearch = __ds_scope.UserSearch;

})();
