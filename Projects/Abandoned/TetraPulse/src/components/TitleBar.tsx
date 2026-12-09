import type { Window as TauriWindow } from "@tauri-apps/api/window";
import { Copy, Minus, Settings2, Square, User, X } from "lucide-react";
import { useEffect, useRef, useState } from "react";

interface TitleBarProps {
  showMenuControls: boolean;
  onOpenSettings: () => void;
  username: string;
  onUsernameChange: (name: string) => void;
}

const LOGO_DOTS = ["#00e5ff", "#ff4081", "#ffea00", "#69f0ae"];

function useTauriWindow(): TauriWindow | null {
  const ref = useRef<TauriWindow | null>(null);
  const [, force] = useState(0);
  useEffect(() => {
    if (typeof window === "undefined" || !("__TAURI_INTERNALS__" in window)) return;
    import("@tauri-apps/api/window")
      .then(({ getCurrentWindow }) => {
        ref.current = getCurrentWindow();
        force((n) => n + 1);
      })
      .catch(() => {});
  }, []);
  return ref.current;
}

export function TitleBar({ showMenuControls, onOpenSettings, username, onUsernameChange }: TitleBarProps) {
  const tauriWindow = useTauriWindow();
  const [maximized, setMaximized] = useState(false);
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState(username);
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    if (!tauriWindow) return;
    let unlisten: (() => void) | undefined;
    tauriWindow
      .isMaximized()
      .then(setMaximized)
      .catch(() => {});
    tauriWindow
      .onResized(() => {
        tauriWindow.isMaximized().then(setMaximized).catch(() => {});
      })
      .then((fn) => {
        unlisten = fn;
      })
      .catch(() => {});
    return () => unlisten?.();
  }, [tauriWindow]);

  function startEdit() {
    setDraft(username);
    setEditing(true);
    requestAnimationFrame(() => {
      inputRef.current?.focus();
      inputRef.current?.select();
    });
  }
  function commit() {
    setEditing(false);
    if (draft.trim()) onUsernameChange(draft);
  }

  return (
    <div
      data-tauri-drag-region
      className="bevel fixed inset-x-0 top-0 z-50 flex h-10 items-stretch border-b border-white/10 bg-[#05070c]/92 backdrop-blur-md select-none"
    >
      <div data-tauri-drag-region className="flex items-center gap-2 px-3.5">
        <div className="flex gap-[3px]">
          {LOGO_DOTS.map((c, i) => (
            <div key={i} className="h-[7px] w-[7px] rounded-[1px]" style={{ background: c }} />
          ))}
        </div>
        <span className="theme-font-display text-[0.58rem] tracking-[0.1em] text-white/85">TETRAPULSE</span>
      </div>

      <div data-tauri-drag-region className="flex-1" />

      {showMenuControls && (
        <div className="flex items-center gap-1 px-2">
          {editing ? (
            <div className="flex items-center gap-1 rounded-md border border-[rgba(var(--accent-rgb),0.4)] bg-white/[0.06] px-2 py-1">
              <User size={11} className="shrink-0 opacity-55" />
              <input
                ref={inputRef}
                value={draft}
                maxLength={16}
                onChange={(e) => setDraft(e.target.value)}
                onBlur={commit}
                onKeyDown={(e) => {
                  e.stopPropagation();
                  if (e.key === "Enter") {
                    e.preventDefault();
                    inputRef.current?.blur();
                  } else if (e.key === "Escape") {
                    e.preventDefault();
                    setDraft(username);
                    inputRef.current?.blur();
                  }
                }}
                className="w-[100px] bg-transparent text-[0.68rem] font-semibold text-white outline-none"
              />
            </div>
          ) : (
            <button
              onClick={startEdit}
              title="Change your display name"
              className="flex items-center gap-1.5 rounded-md px-2.5 py-1.5 text-[0.68rem] font-semibold text-[#cdd6dd] transition-colors hover:bg-white/[0.08]"
            >
              <User size={11} className="shrink-0 opacity-55" />
              <span className="max-w-[110px] truncate">{username}</span>
            </button>
          )}
          <button
            onClick={onOpenSettings}
            title="Settings"
            aria-label="Open settings"
            className="flex h-7 w-7 items-center justify-center rounded-md text-[#cdd6dd] transition-colors hover:bg-white/[0.08]"
          >
            <Settings2 size={14} />
          </button>
          <div className="mx-1.5 h-4 w-px bg-white/10" />
        </div>
      )}

      <div className="flex items-stretch">
        <button
          onClick={() => tauriWindow?.minimize()}
          title="Minimize"
          aria-label="Minimize window"
          className="flex w-11 items-center justify-center text-[#9aa4b2] transition-colors hover:bg-white/[0.08] hover:text-white"
        >
          <Minus size={14} />
        </button>
        <button
          onClick={() => tauriWindow?.toggleMaximize()}
          title={maximized ? "Restore" : "Maximize"}
          aria-label={maximized ? "Restore window" : "Maximize window"}
          className="flex w-11 items-center justify-center text-[#9aa4b2] transition-colors hover:bg-white/[0.08] hover:text-white"
        >
          {maximized ? <Copy size={11} /> : <Square size={11} />}
        </button>
        <button
          onClick={() => tauriWindow?.close()}
          title="Close"
          aria-label="Close window"
          className="flex w-11 items-center justify-center text-[#9aa4b2] transition-colors hover:bg-[#e81123] hover:text-white"
        >
          <X size={15} />
        </button>
      </div>
    </div>
  );
}
