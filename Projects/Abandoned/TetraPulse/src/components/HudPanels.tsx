import type { ReactNode } from "react";

export function SidePanel({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="glass-panel retro-panel theme-rounded theme-glass-fx rounded-md px-2.5 py-2">
      <div
        className="mb-1.5 text-[0.5rem] font-bold tracking-[0.14em] text-[rgba(var(--accent-light-rgb),0.8)] uppercase"
        style={{ textShadow: "0 0 10px rgba(var(--accent-rgb),0.6)" }}
      >
        {label}
      </div>
      {children}
    </div>
  );
}

export function StatPanel({ label, value }: { label: string; value: string | number }) {
  return (
    <div className="glass-panel retro-panel theme-rounded theme-glass-fx rounded-md px-2.5 py-2">
      <div
        className="mb-1 text-[0.5rem] font-bold tracking-[0.14em] text-[rgba(var(--accent-light-rgb),0.8)] uppercase"
        style={{ textShadow: "0 0 10px rgba(var(--accent-rgb),0.6)" }}
      >
        {label}
      </div>
      <div className="font-mono text-xl font-bold tracking-tight text-white tabular-nums" style={{ textShadow: "0 0 18px rgba(var(--accent-rgb),0.35)" }}>
        {value}
      </div>
    </div>
  );
}
