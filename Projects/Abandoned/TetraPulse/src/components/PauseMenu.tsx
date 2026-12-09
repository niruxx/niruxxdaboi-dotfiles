import { motion } from "framer-motion";
import { Home, Play, RotateCcw } from "lucide-react";

interface PauseMenuProps {
  onResume: () => void;
  onRestart: () => void;
  onMenu: () => void;
  canRestart: boolean;
}

export function PauseMenu({ onResume, onRestart, onMenu, canRestart }: PauseMenuProps) {
  return (
    <motion.div
      className="absolute inset-0 z-30 flex items-center justify-center bg-[#030812]/70 backdrop-blur-md"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.2 }}
    >
      <motion.div
        className="glass-panel theme-rounded flex min-w-[280px] flex-col items-stretch gap-3 rounded-3xl px-11 py-9"
        initial={{ opacity: 0, scale: 0.92, y: 10 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.92, y: 10 }}
        transition={{ type: "spring", stiffness: 340, damping: 28 }}
      >
        <h2 className="theme-font-display glow-text mb-2 bg-gradient-to-br from-white to-[rgb(var(--accent-rgb))] bg-clip-text text-center text-xl font-black tracking-[0.12em] text-transparent">
          PAUSED
        </h2>

        <motion.button
          whileHover={{ y: -2 }}
          whileTap={{ y: 0, scale: 0.98 }}
          onClick={onResume}
          className="theme-rounded flex items-center justify-center gap-2 rounded-xl bg-[rgb(var(--accent-rgb))] py-3.5 text-xs font-bold tracking-[0.14em] text-[#060608] uppercase shadow-[0_0_24px_rgba(var(--accent-rgb),0.45)] transition-shadow hover:shadow-[0_0_36px_rgba(var(--accent-rgb),0.65)]"
        >
          <Play size={15} strokeWidth={2.5} /> Resume
        </motion.button>

        {canRestart && (
          <motion.button
            whileHover={{ y: -2 }}
            whileTap={{ y: 0, scale: 0.98 }}
            onClick={onRestart}
            className="bevel theme-rounded flex items-center justify-center gap-2 rounded-xl border border-white/10 bg-white/[0.07] py-3.5 text-xs font-bold tracking-[0.14em] text-white uppercase transition-colors hover:border-white/20 hover:bg-white/[0.12]"
          >
            <RotateCcw size={14} strokeWidth={2.5} /> Restart
          </motion.button>
        )}

        <motion.button
          whileHover={{ y: -2 }}
          whileTap={{ y: 0, scale: 0.98 }}
          onClick={onMenu}
          className="bevel theme-rounded flex items-center justify-center gap-2 rounded-xl border border-red-400/20 bg-white/[0.03] py-3.5 text-xs font-bold tracking-[0.14em] text-white uppercase transition-colors hover:border-red-400/45 hover:text-red-300"
        >
          <Home size={14} strokeWidth={2.5} /> Main Menu
        </motion.button>
      </motion.div>
    </motion.div>
  );
}
