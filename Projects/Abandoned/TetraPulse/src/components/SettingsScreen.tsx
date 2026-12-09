import { motion } from "framer-motion";
import { ArrowLeft } from "lucide-react";
import { THEMES, THEME_IDS } from "../engine/themes";
import type { ThemeId } from "../engine/types";
import { useSettingsStore } from "../store/settingsStore";

interface SettingsScreenProps {
  onBack: () => void;
}

export function SettingsScreen({ onBack }: SettingsScreenProps) {
  const settings = useSettingsStore();

  return (
    <motion.div
      className="fixed inset-0 z-20 flex items-center justify-center pt-10"
      style={{
        background:
          "radial-gradient(ellipse 65% 55% at 25% 35%, rgba(var(--accent-rgb),0.14) 0%, transparent 65%), radial-gradient(ellipse 50% 60% at 75% 65%, rgba(var(--accent-rgb),0.08) 0%, transparent 65%), linear-gradient(160deg, #030b18 0%, #06112a 40%, #0a1838 70%, #03080f 100%)",
      }}
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.35 }}
    >
      <motion.div
        initial={{ opacity: 0, scale: 0.96, y: 12 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        transition={{ type: "spring", stiffness: 260, damping: 26 }}
        className="glass-panel retro-panel flex max-h-[86vh] min-w-[440px] max-w-[92vw] flex-col items-stretch gap-5 overflow-hidden rounded-lg px-10 py-9"
      >
        <button
          onClick={onBack}
          className="retro-btn mb-1 flex items-center gap-1.5 self-start rounded-sm border border-white/10 bg-white/[0.05] px-2.5 py-1.5 text-[0.62rem] font-bold tracking-[0.1em] text-[#8ab0cd] uppercase transition-colors hover:border-white/20 hover:text-white"
        >
          <ArrowLeft size={12} strokeWidth={3} /> Back
        </button>

        <h2 className="theme-font-display bg-gradient-to-br from-white to-[rgb(var(--accent-rgb))] bg-clip-text text-center text-base font-black tracking-[0.04em] text-transparent">
          [ SETTINGS ]
        </h2>
        <p className="-mt-3 text-center text-[0.6rem] tracking-[0.2em] text-[#556] uppercase">Customize your experience</p>
        <div className="themed-scroll flex min-h-0 flex-1 flex-col gap-5 overflow-y-auto pr-1">
          <div className="h-px bg-white/[0.07]" />

          <section className="flex flex-col gap-3">
            <SectionHeader>Theme</SectionHeader>
            <div className="grid grid-cols-2 gap-3">
              {THEME_IDS.map((id) => (
                <ThemeCard key={id} id={id} active={settings.theme === id} onSelect={() => settings.setTheme(id)} />
              ))}
            </div>
          </section>

          <section className="flex flex-col gap-3">
            <SectionHeader>Audio</SectionHeader>
            <SliderRow label="Music Volume" value={settings.musicVolume} onChange={settings.setMusicVolume} />
            <SliderRow label="SFX Volume" value={settings.sfxVolume} onChange={settings.setSfxVolume} />
          </section>

          <section className="flex flex-col gap-3">
            <SectionHeader>Gameplay</SectionHeader>
            <ToggleRow label="Ghost Piece" checked={settings.ghostPiece} onChange={settings.setGhostPiece} />
            <ToggleRow label="Grid Lines" checked={settings.gridLines} onChange={settings.setGridLines} />
            <ToggleRow label="Particle Effects" checked={settings.particles} onChange={settings.setParticles} />
            <ToggleRow label="Background Effects" checked={settings.bgEffects} onChange={settings.setBgEffects} />
          </section>
        </div>
      </motion.div>
    </motion.div>
  );
}

function SectionHeader({ children }: { children: React.ReactNode }) {
  return (
    <h3 className="theme-font-display flex items-center gap-1.5 text-[0.56rem] tracking-[0.05em] text-[rgba(var(--accent-light-rgb),0.85)] uppercase">
      <span className="text-[rgb(var(--accent-rgb))]">▸</span>
      {children}
    </h3>
  );
}

function ThemeCard({ id, active, onSelect }: { id: ThemeId; active: boolean; onSelect: () => void }) {
  const t = THEMES[id];
  return (
    <motion.button
      whileHover={{ y: -2 }}
      whileTap={{ y: 1, scale: 0.99 }}
      onClick={onSelect}
      className="retro-btn flex flex-col gap-1.5 rounded-md border bg-white/[0.04] p-2.5 text-left"
      style={
        active
          ? { borderColor: "rgba(var(--accent-rgb),0.75)", boxShadow: "0 0 0 1px rgba(var(--accent-rgb),0.3), 0 0 18px rgba(var(--accent-rgb),0.3)" }
          : { borderColor: "rgba(255,255,255,0.14)" }
      }
    >
      <div className="relative h-[42px] overflow-hidden rounded-sm border border-black/30" style={{ background: t.swatch }}>
        {active && (
          <span className="absolute right-1 bottom-1 rounded-[2px] bg-black/55 px-1 py-[1px] text-[0.5rem] font-bold tracking-[0.05em] text-[rgb(var(--accent-rgb))] uppercase">
            active
          </span>
        )}
      </div>
      <div className="text-xs font-bold tracking-[0.05em] text-white">
        {t.icon} {t.name}
      </div>
      <div className="text-[0.56rem] font-light tracking-[0.03em] text-[#566475]">{t.desc}</div>
    </motion.button>
  );
}

function SliderRow({ label, value, onChange }: { label: string; value: number; onChange: (v: number) => void }) {
  return (
    <div className="flex items-center justify-between gap-4 text-xs">
      <span className="font-normal tracking-[0.04em] text-[#a8bccb]">{label}</span>
      <div className="flex items-center gap-2">
        <input
          type="range"
          min={0}
          max={100}
          value={Math.round(value * 100)}
          onChange={(e) => onChange(Number(e.target.value) / 100)}
          className="settings-slider h-2.5 w-[130px] cursor-pointer rounded-sm"
        />
        <span className="w-8 shrink-0 text-right font-mono text-[0.62rem] text-[#5a6472] tabular-nums">{Math.round(value * 100)}</span>
      </div>
    </div>
  );
}

function ToggleRow({ label, checked, onChange }: { label: string; checked: boolean; onChange: (v: boolean) => void }) {
  return (
    <div className="flex items-center justify-between gap-4 text-xs">
      <span className="font-normal tracking-[0.04em] text-[#a8bccb]">{label}</span>
      <button
        role="switch"
        aria-checked={checked}
        onClick={() => onChange(!checked)}
        className="relative flex h-6 w-12 shrink-0 items-center rounded-sm border-2 px-[3px] transition-colors"
        style={{
          borderColor: checked ? "rgba(var(--accent-rgb),0.75)" : "rgba(255,255,255,0.18)",
          background: checked ? "rgba(var(--accent-rgb),0.14)" : "rgba(0,0,0,0.35)",
        }}
      >
        <motion.span
          className="h-4 w-4 rounded-[2px] border border-black/50"
          animate={{
            x: checked ? 22 : 0,
            backgroundColor: checked ? "rgb(var(--accent-rgb))" : "#3a4250",
            boxShadow: checked ? "0 0 9px rgba(var(--accent-rgb),0.75)" : "0 0 0 rgba(0,0,0,0)",
          }}
          transition={{ type: "spring", stiffness: 500, damping: 32 }}
        />
        <span
          className="pointer-events-none absolute right-1.5 text-[0.42rem] font-black tracking-wider uppercase"
          style={{ color: checked ? "transparent" : "rgba(255,255,255,0.3)" }}
        >
          off
        </span>
        <span
          className="pointer-events-none absolute left-1.5 text-[0.42rem] font-black tracking-wider uppercase"
          style={{ color: checked ? "rgba(6,6,8,0.55)" : "transparent" }}
        >
          on
        </span>
      </button>
    </div>
  );
}
