import { motion } from "framer-motion";
import { Globe, Swords } from "lucide-react";
import type { ReactNode } from "react";

interface LandingProps {
  onStartMode: (mode: "zen" | "competitive") => void;
  onOpenMultiplayer: () => void;
  onOpenUniversal: () => void;
}

const container = {
  hidden: {},
  show: { transition: { staggerChildren: 0.07, delayChildren: 0.1 } },
};
const item = {
  hidden: { opacity: 0, y: 16 },
  show: { opacity: 1, y: 0, transition: { type: "spring" as const, stiffness: 300, damping: 26 } },
};

const LOGO_COLORS = ["#00e5ff", "#ff4081", "#ffea00", "#69f0ae", "#ff6d00", "#651fff", "#f50057"];

export function Landing({ onStartMode, onOpenMultiplayer, onOpenUniversal }: LandingProps) {
  return (
    <motion.div
      className="fixed inset-0 z-10 flex flex-col items-center justify-center px-8 pt-10 text-center"
      initial="hidden"
      animate="show"
      variants={container}
    >
      <motion.div variants={item} className="mb-3 flex gap-[5px]">
        {LOGO_COLORS.map((c, i) => (
          <div key={i} className="h-2.5 w-2.5 rounded-[2px]" style={{ background: c }} />
        ))}
      </motion.div>

      <motion.h1
        variants={item}
        className="theme-font-display bg-gradient-to-br from-white to-[rgb(var(--accent-rgb))] bg-clip-text text-[clamp(1.7rem,6vw,4.2rem)] leading-tight font-black tracking-[-0.01em] text-transparent"
      >
        TetraPulse
      </motion.h1>
      <motion.p variants={item} className="mt-3 mb-8 text-[clamp(0.85rem,2vw,1rem)] font-light tracking-[0.25em] text-[#666] uppercase">
        Multiplayer · Anonymous · Competitive
      </motion.p>

      <motion.div variants={item} className="mb-4 flex flex-wrap justify-center gap-5">
        <ModeButton icon="◈" name="Zen" accent="cyan" onClick={() => onStartMode("zen")}>
          Smooth &amp; consistent
          <br />
          speed never changes
        </ModeButton>
        <ModeButton icon="⚡" name="Competitive" accent="orange" onClick={() => onStartMode("competitive")}>
          Speeds up every
          <br />
          5,000 points
        </ModeButton>
      </motion.div>

      <motion.button
        variants={item}
        whileHover={{ y: -3 }}
        whileTap={{ y: -1 }}
        onClick={onOpenUniversal}
        className="theme-rounded relative mb-2.5 flex w-[358px] max-w-full items-center justify-center gap-2.5 rounded-xl border border-[rgba(255,234,0,0.3)] bg-white/[0.03] px-10 py-3.5 shadow-[0_0_18px_rgba(255,234,0,0.08)] backdrop-blur-md transition-shadow hover:border-[rgba(255,234,0,0.6)] hover:shadow-[0_0_32px_rgba(255,234,0,0.2)]"
      >
        <Swords size={22} className="text-[#ffea00]" />
        <span className="text-left">
          <span className="text-[0.88rem] font-bold tracking-[0.1em] text-[#ffea00] uppercase">Universal</span>{" "}
          <span className="rounded border border-[rgba(255,234,0,0.4)] bg-[rgba(255,234,0,0.1)] px-1.5 py-0.5 align-middle text-[0.48rem] font-bold tracking-[0.15em] text-[#ffea00]">
            LIVE
          </span>
          <br />
          <span className="text-[0.6rem] font-light tracking-[0.06em] text-[#666]">Join the global battle royale — everyone plays</span>
        </span>
      </motion.button>

      <motion.button
        variants={item}
        whileHover={{ y: -3 }}
        whileTap={{ y: -1 }}
        onClick={onOpenMultiplayer}
        className="theme-rounded relative flex w-[358px] max-w-full items-center justify-center gap-2.5 rounded-xl border border-[rgba(160,100,255,0.28)] bg-white/[0.03] px-10 py-3.5 shadow-[0_0_18px_rgba(140,80,255,0.07)] backdrop-blur-md transition-shadow hover:border-[rgba(160,100,255,0.55)] hover:shadow-[0_0_32px_rgba(140,80,255,0.18)]"
      >
        <Globe size={22} className="text-[#b060ff]" />
        <span className="text-left">
          <span className="text-[0.88rem] font-bold tracking-[0.1em] text-[#b060ff] uppercase">Multiplayer</span>{" "}
          <span className="rounded border border-[rgba(255,112,64,0.35)] bg-[rgba(255,112,64,0.08)] px-1.5 py-0.5 align-middle text-[0.48rem] font-bold tracking-[0.15em] text-[#ff7040]">
            BETA
          </span>
          <br />
          <span className="text-[0.6rem] font-light tracking-[0.06em] text-[#666]">Play vs a friend with an invite code</span>
        </span>
      </motion.button>
    </motion.div>
  );
}

function ModeButton({
  icon,
  name,
  children,
  accent,
  onClick,
}: {
  icon: string;
  name: string;
  children: ReactNode;
  accent: "cyan" | "orange";
  onClick: () => void;
}) {
  const colors =
    accent === "cyan"
      ? { border: "rgba(0,229,255,0.25)", glow: "rgba(0,229,255,0.08)", text: "#00e5ff" }
      : { border: "rgba(255,110,50,0.25)", glow: "rgba(255,110,50,0.08)", text: "#ff7040" };
  return (
    <motion.button
      whileHover={{ y: -4 }}
      whileTap={{ y: -1 }}
      onClick={onClick}
      className="theme-rounded relative flex w-[168px] flex-col items-center gap-1 overflow-hidden rounded-2xl bg-white/[0.04] px-6 py-5 backdrop-blur-md transition-shadow"
      style={{ border: `1px solid ${colors.border}`, boxShadow: `0 0 18px ${colors.glow}` }}
    >
      <div className="text-2xl" style={{ color: colors.text }}>
        {icon}
      </div>
      <div className="text-sm font-bold tracking-[0.1em] uppercase" style={{ color: colors.text }}>
        {name}
      </div>
      <div className="text-center text-[0.6rem] leading-relaxed font-light tracking-[0.06em] text-[#666]">{children}</div>
    </motion.button>
  );
}
