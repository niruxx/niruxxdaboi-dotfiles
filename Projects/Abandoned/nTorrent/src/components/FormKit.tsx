import { Select as SelectPrimitive, Switch } from "radix-ui";
import type { ReactNode, InputHTMLAttributes } from "react";

export function Section({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="rounded-card bg-surface p-6 shadow-card">
      <h3 className="text-sm font-medium text-ink">{title}</h3>
      <div className="mt-4 space-y-4">{children}</div>
    </div>
  );
}

export function Row({
  label,
  hint,
  children,
}: {
  label: string;
  hint?: string;
  children: ReactNode;
}) {
  return (
    <div className="flex items-center justify-between gap-6">
      <div>
        <p className="text-sm text-ink">{label}</p>
        {hint && <p className="mt-0.5 text-xs text-ink-muted">{hint}</p>}
      </div>
      <div className="shrink-0">{children}</div>
    </div>
  );
}

export function ToggleSwitch({
  checked,
  onChange,
  disabled,
}: {
  checked: boolean;
  onChange: (v: boolean) => void;
  disabled?: boolean;
}) {
  return (
    <Switch.Root
      checked={checked}
      onCheckedChange={onChange}
      disabled={disabled}
      className="relative h-6 w-10 rounded-full bg-subtle transition-colors data-[state=checked]:bg-accent-blue disabled:cursor-not-allowed disabled:opacity-40"
    >
      <Switch.Thumb className="block size-4 translate-x-1 rounded-full bg-white shadow-card transition-transform will-change-transform data-[state=checked]:translate-x-5" />
    </Switch.Root>
  );
}

export function TextInput(props: InputHTMLAttributes<HTMLInputElement>) {
  return (
    <input
      {...props}
      className={`w-56 rounded-full border border-subtle bg-surface px-3 py-1.5 text-sm text-ink outline-none focus:border-accent-blue disabled:opacity-50 ${props.className ?? ""}`}
    />
  );
}

// Radix's Select treats "" as "no selection" and refuses it as an <Item>
// value, but several call sites here use "" as a real option (e.g. "Any (no
// binding)"). Swap it for a sentinel at the wrapper boundary so callers can
// keep passing/receiving plain "".
const EMPTY_VALUE = "__nt_empty__";

export function Select({
  value,
  onChange,
  className,
  disabled,
  title,
  children,
}: {
  value: string;
  onChange: (value: string) => void;
  className?: string;
  disabled?: boolean;
  title?: string;
  children: ReactNode;
}) {
  return (
    <SelectPrimitive.Root
      value={value === "" ? EMPTY_VALUE : value}
      onValueChange={(v) => onChange(v === EMPTY_VALUE ? "" : v)}
      disabled={disabled}
    >
      <SelectPrimitive.Trigger
        title={title}
        className={`flex items-center justify-between gap-2 rounded-full border border-subtle bg-surface px-3 py-1.5 text-sm text-ink outline-none transition-colors hover:border-ink-muted/40 focus:border-accent-blue data-[state=open]:border-accent-blue disabled:cursor-not-allowed disabled:opacity-50 ${className ?? ""}`}
      >
        <SelectPrimitive.Value placeholder="Select…" />
        <SelectPrimitive.Icon className="shrink-0 text-ink-muted">
          <span className="material-symbols-rounded text-[18px]">expand_more</span>
        </SelectPrimitive.Icon>
      </SelectPrimitive.Trigger>
      <SelectPrimitive.Portal>
        <SelectPrimitive.Content
          position="popper"
          sideOffset={6}
          className="select-content z-50 max-w-[var(--radix-select-trigger-width)] min-w-[var(--radix-select-trigger-width)] overflow-hidden rounded-card border border-subtle bg-surface-elevated shadow-overlay"
        >
          <SelectPrimitive.ScrollUpButton className="flex items-center justify-center py-1 text-ink-muted">
            <span className="material-symbols-rounded text-[16px]">expand_less</span>
          </SelectPrimitive.ScrollUpButton>
          <SelectPrimitive.Viewport className="max-h-72 p-1">{children}</SelectPrimitive.Viewport>
          <SelectPrimitive.ScrollDownButton className="flex items-center justify-center py-1 text-ink-muted">
            <span className="material-symbols-rounded text-[16px]">expand_more</span>
          </SelectPrimitive.ScrollDownButton>
        </SelectPrimitive.Content>
      </SelectPrimitive.Portal>
    </SelectPrimitive.Root>
  );
}

export function SelectItem({
  value,
  disabled,
  children,
}: {
  value: string;
  disabled?: boolean;
  children: ReactNode;
}) {
  return (
    <SelectPrimitive.Item
      value={value === "" ? EMPTY_VALUE : value}
      disabled={disabled}
      className="relative flex min-h-8 cursor-pointer select-none items-center rounded-lg py-1.5 pr-8 pl-3 text-sm text-ink outline-none data-[disabled]:pointer-events-none data-[disabled]:opacity-40 data-[highlighted]:bg-accent-blue/12 data-[highlighted]:text-accent-blue-dark"
    >
      <SelectPrimitive.ItemText>{children}</SelectPrimitive.ItemText>
      <SelectPrimitive.ItemIndicator className="absolute right-2.5 flex items-center">
        <span className="material-symbols-rounded text-[16px]">check</span>
      </SelectPrimitive.ItemIndicator>
    </SelectPrimitive.Item>
  );
}

export function SelectGroup({ label, children }: { label: string; children: ReactNode }) {
  return (
    <SelectPrimitive.Group>
      <SelectPrimitive.Label className="px-3 pt-2 pb-1 text-[11px] font-medium tracking-wide text-ink-muted uppercase">
        {label}
      </SelectPrimitive.Label>
      {children}
    </SelectPrimitive.Group>
  );
}

export function IconButton({
  icon,
  onClick,
  danger,
  title,
}: {
  icon: string;
  onClick: () => void;
  danger?: boolean;
  title?: string;
}) {
  return (
    <button
      onClick={onClick}
      title={title}
      className={`grid size-7 place-items-center rounded-full text-ink-muted hover:bg-surface-hover ${danger ? "hover:text-accent-red" : ""}`}
    >
      <span className="material-symbols-rounded text-[16px]">{icon}</span>
    </button>
  );
}
