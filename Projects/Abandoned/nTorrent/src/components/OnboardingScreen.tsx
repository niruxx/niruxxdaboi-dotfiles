import { AnimatePresence, motion } from "motion/react";
import { useEffect, useState } from "react";
import { LANGUAGES } from "../lib/i18n";
import { interfaceLabel } from "../lib/network";
import { listNetworkInterfaces } from "../lib/tauri-bridge";
import type {
  BackgroundAnimation,
  NetworkInterfaceInfo,
  ThemeMode,
  UiStyle,
} from "../lib/types";
import { useSettingsStore } from "../stores/settings";
import { Select, SelectGroup, SelectItem, ToggleSwitch } from "./FormKit";
import { Logo } from "./Logo";

const STEPS = ["welcome", "customization", "startup", "downloads", "network", "done"] as const;
type Step = (typeof STEPS)[number];

const THEME_OPTIONS: { value: ThemeMode; label: string; icon: string }[] = [
  { value: "system", label: "System", icon: "brightness_auto" },
  { value: "light", label: "Light", icon: "light_mode" },
  { value: "dark", label: "Dark", icon: "dark_mode" },
];

const UI_STYLE_OPTIONS: { value: UiStyle; label: string; icon: string }[] = [
  { value: "material", label: "Material", icon: "palette" },
  { value: "retro", label: "Retro", icon: "album" },
  { value: "classic", label: "Classic", icon: "desktop_windows" },
];

const BACKGROUND_OPTIONS: { value: BackgroundAnimation; label: string }[] = [
  { value: "none", label: "None" },
  { value: "snowfall", label: "Snowfall" },
  { value: "xmb", label: "XMB waves" },
  { value: "minimal", label: "Minimal" },
];

export function OnboardingScreen() {
  const settings = useSettingsStore((s) => s.settings);
  const setTheme = useSettingsStore((s) => s.setTheme);
  const update = useSettingsStore((s) => s.update);

  const [stepIndex, setStepIndex] = useState(0);
  const [downloadDir, setDownloadDir] = useState("");
  const [bindInterface, setBindInterface] = useState<string | null>(null);
  const [interfaces, setInterfaces] = useState<NetworkInterfaceInfo[]>([]);
  const [finishing, setFinishing] = useState(false);

  useEffect(() => {
    listNetworkInterfaces()
      .then(setInterfaces)
      .catch(() => {});
  }, []);

  const step: Step = STEPS[stepIndex];

  function next() {
    setStepIndex((i) => Math.min(i + 1, STEPS.length - 1));
  }
  function back() {
    setStepIndex((i) => Math.max(i - 1, 0));
  }

  async function finish() {
    setFinishing(true);
    await update({
      onboarding_completed: true,
      download_dir: downloadDir.trim() || null,
      bind_interface: bindInterface,
    });
  }

  return (
    <div className="flex h-full items-center justify-center bg-surface-sunken px-4">
      <div className="w-full max-w-lg overflow-hidden rounded-card bg-surface shadow-overlay">
        <div className="px-8 pt-8 pb-6">
          <AnimatePresence mode="wait">
            <motion.div
              key={step}
              initial={{ opacity: 0, x: 16 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: -16 }}
              transition={{ type: "spring", stiffness: 380, damping: 34 }}
            >
              {step === "welcome" && <WelcomeStep />}
              {step === "customization" && (
                <CustomizationStep
                  theme={settings.theme}
                  onThemeChange={setTheme}
                  uiStyle={settings.ui_style}
                  onUiStyleChange={(v) => void update({ ui_style: v })}
                  backgroundAnimation={settings.background_animation}
                  onBackgroundAnimationChange={(v) => void update({ background_animation: v })}
                  immersiveBackground={settings.immersive_background}
                  onImmersiveBackgroundChange={(v) => void update({ immersive_background: v })}
                  language={settings.language}
                  onLanguageChange={(v) => void update({ language: v })}
                />
              )}
              {step === "startup" && (
                <StartupStep
                  startWithWindows={settings.start_with_windows}
                  onStartWithWindowsChange={(v) => void update({ start_with_windows: v })}
                  startMinimized={settings.start_minimized}
                  onStartMinimizedChange={(v) => void update({ start_minimized: v })}
                  closeToTray={settings.close_to_tray}
                  onCloseToTrayChange={(v) => void update({ close_to_tray: v })}
                />
              )}
              {step === "downloads" && (
                <DownloadsStep value={downloadDir} onChange={setDownloadDir} />
              )}
              {step === "network" && (
                <NetworkStep
                  interfaces={interfaces}
                  value={bindInterface}
                  onChange={setBindInterface}
                />
              )}
              {step === "done" && <DoneStep />}
            </motion.div>
          </AnimatePresence>
        </div>

        <div className="flex items-center gap-2 border-t border-subtle px-8 py-5">
          <div className="flex gap-1.5">
            {STEPS.map((s, i) => (
              <span
                key={s}
                className={`size-1.5 rounded-full transition-colors ${
                  i === stepIndex ? "bg-accent-blue" : "bg-subtle"
                }`}
              />
            ))}
          </div>
          <div className="flex-1" />
          {stepIndex > 0 && step !== "done" && (
            <button
              onClick={back}
              className="rounded-full px-4 py-2 text-sm font-medium text-ink-muted hover:bg-surface-hover"
            >
              Back
            </button>
          )}
          {step !== "done" ? (
            <button
              onClick={next}
              className="rounded-full bg-accent-blue px-5 py-2 text-sm font-medium text-white hover:opacity-90"
            >
              {step === "welcome" ? "Get started" : "Next"}
            </button>
          ) : (
            <button
              onClick={finish}
              disabled={finishing}
              className="rounded-full bg-accent-blue px-5 py-2 text-sm font-medium text-white transition-opacity hover:opacity-90 disabled:opacity-40"
            >
              {finishing ? "Finishing…" : "Start using nTorrent"}
            </button>
          )}
        </div>
      </div>
    </div>
  );
}

function StepHeading({ title, subtitle }: { title: string; subtitle: string }) {
  return (
    <div className="mb-6">
      <h2 className="text-lg font-medium text-ink">{title}</h2>
      <p className="mt-1 text-sm text-ink-muted">{subtitle}</p>
    </div>
  );
}

function WelcomeStep() {
  return (
    <div className="flex flex-col items-center py-4 text-center">
      <Logo size={72} />
      <h1 className="mt-5 text-xl font-medium text-ink">Welcome to nTorrent</h1>
      <p className="mt-2 max-w-sm text-sm text-ink-muted">
        A fast, animated torrent client with VPN port mapping and interface binding built in.
        Let's get a few things set up before you start downloading.
      </p>
    </div>
  );
}

function OptionGrid<T extends string>({
  options,
  value,
  onChange,
}: {
  options: { value: T; label: string; icon: string }[];
  value: T;
  onChange: (v: T) => void;
}) {
  return (
    <div className="grid grid-cols-3 gap-2">
      {options.map((opt) => (
        <button
          key={opt.value}
          onClick={() => onChange(opt.value)}
          className={`flex flex-col items-center gap-2 rounded-card border-2 py-4 text-sm font-medium transition-colors ${
            value === opt.value
              ? "border-accent-blue bg-accent-blue/5 text-accent-blue-dark"
              : "border-subtle text-ink-muted hover:bg-surface-hover"
          }`}
        >
          <span className="material-symbols-rounded text-[22px]">{opt.icon}</span>
          {opt.label}
        </button>
      ))}
    </div>
  );
}

function CustomizationStep({
  theme,
  onThemeChange,
  uiStyle,
  onUiStyleChange,
  backgroundAnimation,
  onBackgroundAnimationChange,
  immersiveBackground,
  onImmersiveBackgroundChange,
  language,
  onLanguageChange,
}: {
  theme: ThemeMode;
  onThemeChange: (t: ThemeMode) => void;
  uiStyle: UiStyle;
  onUiStyleChange: (v: UiStyle) => void;
  backgroundAnimation: BackgroundAnimation;
  onBackgroundAnimationChange: (v: BackgroundAnimation) => void;
  immersiveBackground: boolean;
  onImmersiveBackgroundChange: (v: boolean) => void;
  language: string;
  onLanguageChange: (v: string) => void;
}) {
  return (
    <div>
      <StepHeading
        title="Customization"
        subtitle="Make it yours — everything here can be changed later in Settings."
      />
      <div className="space-y-5">
        <div>
          <p className="mb-2 text-xs font-medium tracking-wide text-ink-muted uppercase">Theme</p>
          <OptionGrid options={THEME_OPTIONS} value={theme} onChange={onThemeChange} />
        </div>
        <div>
          <p className="mb-2 text-xs font-medium tracking-wide text-ink-muted uppercase">UI style</p>
          <OptionGrid options={UI_STYLE_OPTIONS} value={uiStyle} onChange={onUiStyleChange} />
        </div>
        <div className="flex items-center gap-3">
          <div className="flex-1">
            <p className="mb-1 text-xs font-medium tracking-wide text-ink-muted uppercase">
              Background animation
            </p>
            <Select value={backgroundAnimation} onChange={(v) => onBackgroundAnimationChange(v as BackgroundAnimation)}>
              {BACKGROUND_OPTIONS.map((opt) => (
                <SelectItem key={opt.value} value={opt.value}>
                  {opt.label}
                </SelectItem>
              ))}
            </Select>
          </div>
          <label className="flex items-center gap-2 pt-4 text-sm text-ink-muted">
            <ToggleSwitch
              checked={immersiveBackground}
              disabled={backgroundAnimation === "none"}
              onChange={onImmersiveBackgroundChange}
            />
            Immersive
          </label>
        </div>
        <div>
          <p className="mb-2 text-xs font-medium tracking-wide text-ink-muted uppercase">Language</p>
          <Select value={language} onChange={onLanguageChange}>
            {LANGUAGES.map((l) => (
              <SelectItem key={l.code} value={l.code}>
                {l.label}
              </SelectItem>
            ))}
          </Select>
        </div>
      </div>
    </div>
  );
}

function StartupStep({
  startWithWindows,
  onStartWithWindowsChange,
  startMinimized,
  onStartMinimizedChange,
  closeToTray,
  onCloseToTrayChange,
}: {
  startWithWindows: boolean;
  onStartWithWindowsChange: (v: boolean) => void;
  startMinimized: boolean;
  onStartMinimizedChange: (v: boolean) => void;
  closeToTray: boolean;
  onCloseToTrayChange: (v: boolean) => void;
}) {
  return (
    <div>
      <StepHeading
        title="Startup & tray"
        subtitle="How nTorrent behaves when your PC starts and when you close the window."
      />
      <div className="space-y-1">
        <div className="flex items-center justify-between gap-6 rounded-card px-3 py-3 hover:bg-surface-hover">
          <div>
            <p className="text-sm text-ink">Start with Windows</p>
            <p className="mt-0.5 text-xs text-ink-muted">Launch nTorrent automatically at sign-in.</p>
          </div>
          <ToggleSwitch checked={startWithWindows} onChange={onStartWithWindowsChange} />
        </div>
        <div className="flex items-center justify-between gap-6 rounded-card px-3 py-3 hover:bg-surface-hover">
          <div>
            <p className="text-sm text-ink">Start minimized</p>
            <p className="mt-0.5 text-xs text-ink-muted">Open straight to the tray instead of a window.</p>
          </div>
          <ToggleSwitch checked={startMinimized} onChange={onStartMinimizedChange} />
        </div>
        <div className="flex items-center justify-between gap-6 rounded-card px-3 py-3 hover:bg-surface-hover">
          <div>
            <p className="text-sm text-ink">Close to tray</p>
            <p className="mt-0.5 text-xs text-ink-muted">
              Closing the window keeps torrents running in the background.
            </p>
          </div>
          <ToggleSwitch checked={closeToTray} onChange={onCloseToTrayChange} />
        </div>
      </div>
    </div>
  );
}

function DownloadsStep({
  value,
  onChange,
}: {
  value: string;
  onChange: (v: string) => void;
}) {
  return (
    <div>
      <StepHeading
        title="Downloads"
        subtitle="Where should finished and in-progress downloads go?"
      />
      <input
        value={value}
        onChange={(e) => onChange(e.target.value)}
        placeholder="Default (your OS Downloads folder)"
        className="w-full rounded-full border border-subtle bg-surface px-4 py-2.5 text-sm text-ink outline-none focus:border-accent-blue"
      />
      <p className="mt-2 text-xs text-ink-muted">Leave blank to use the default. You can change this anytime.</p>
    </div>
  );
}

function NetworkStep({
  interfaces,
  value,
  onChange,
}: {
  interfaces: NetworkInterfaceInfo[];
  value: string | null;
  onChange: (v: string | null) => void;
}) {
  const vpnInterfaces = interfaces.filter((i) => i.vpn_hint);
  const otherInterfaces = interfaces.filter((i) => !i.vpn_hint);

  return (
    <div>
      <StepHeading
        title="VPN binding"
        subtitle="Optional: force all torrent traffic through a specific adapter — like ProtonVPN's — so nothing leaks if it disconnects."
      />
      <Select value={value ?? ""} onChange={(v) => onChange(v || null)} className="w-full">
        <SelectItem value="">Don't bind — use the default network route</SelectItem>
        {vpnInterfaces.length > 0 && (
          <SelectGroup label="Detected VPN adapters">
            {vpnInterfaces.map((iface) => (
              <SelectItem key={iface.name} value={iface.name}>
                {interfaceLabel(iface)}
              </SelectItem>
            ))}
          </SelectGroup>
        )}
        <SelectGroup label={vpnInterfaces.length > 0 ? "Other adapters" : "Adapters"}>
          {otherInterfaces.map((iface) => (
            <SelectItem key={iface.name} value={iface.name}>
              {interfaceLabel(iface)}
            </SelectItem>
          ))}
        </SelectGroup>
      </Select>
      <p className="mt-2 text-xs text-ink-muted">
        Using ProtonVPN? Look for the adapter tagged "ProtonVPN" or "WireGuard" above. Port
        mapping (NAT-PMP/UPnP) is on automatically — fine-tune both anytime in Settings.
      </p>
    </div>
  );
}

function DoneStep() {
  return (
    <div className="flex flex-col items-center py-4 text-center">
      <div className="grid size-16 place-items-center rounded-full bg-accent-green/12 text-accent-green">
        <span className="material-symbols-rounded text-[32px]">check</span>
      </div>
      <h2 className="mt-5 text-lg font-medium text-ink">You're all set</h2>
      <p className="mt-2 max-w-sm text-sm text-ink-muted">
        Add a magnet link or a .torrent file to get started. Everything else — labels, RSS, the
        web UI — is in the sidebar whenever you need it.
      </p>
    </div>
  );
}
