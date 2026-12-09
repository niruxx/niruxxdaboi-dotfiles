import { AnimatePresence, motion } from "framer-motion";
import { ArrowLeft, Crown, Skull, Users } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import type { UniversalPlayer } from "../engine/types";
import { UNIVERSAL_MAX_PLAYERS, type UniversalSession, type UniversalStatus } from "../net/universal";

interface UniversalLobbyProps {
  session: UniversalSession;
  onBack: () => void;
  onMatchStart: (roster: UniversalPlayer[]) => void;
}

const LOBBY_BG =
  "radial-gradient(ellipse 65% 55% at 25% 35%, rgba(255,220,20,0.12) 0%, transparent 65%), radial-gradient(ellipse 50% 60% at 75% 65%, rgba(0,160,140,0.16) 0%, transparent 65%), linear-gradient(160deg, #030b18 0%, #06112a 40%, #0a1838 70%, #03080f 100%)";

export function UniversalLobby({ session, onBack, onMatchStart }: UniversalLobbyProps) {
  const [status, setStatus] = useState<UniversalStatus>("connecting");
  const [roster, setRoster] = useState<UniversalPlayer[]>([]);
  const [ready, setReady] = useState(false);

  const rosterRef = useRef(roster);
  rosterRef.current = roster;
  const onMatchStartRef = useRef(onMatchStart);
  onMatchStartRef.current = onMatchStart;

  useEffect(() => {
    session.setCallbacks({
      onStatusChange: setStatus,
      onRoster: (players) => {
        setRoster(players);
        const self = players.find((p) => p.peerId === session.id);
        setReady(self?.ready ?? false);
      },
      onMatchStart: () => onMatchStartRef.current(rosterRef.current),
      onOpponentState: () => {},
      onOpponentEliminated: () => {},
      onGarbageReceived: () => {},
      onMatchEnd: () => {},
    });
    session.start();
  }, [session]);

  function toggleReady() {
    const next = !ready;
    setReady(next);
    session.setReady(next);
  }

  const statusColor = status === "connected" ? "#69f0ae" : status === "disconnected" ? "#ff6060" : "#8ab0cd";
  const readyCount = roster.filter((p) => p.ready).length;

  return (
    <motion.div
      className="fixed inset-0 z-20 flex items-center justify-center pt-10"
      style={{ background: LOBBY_BG }}
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      transition={{ duration: 0.35 }}
    >
      <motion.div
        initial={{ opacity: 0, scale: 0.96, y: 12 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        transition={{ type: "spring", stiffness: 260, damping: 26 }}
        className="glass-panel retro-panel flex min-w-[400px] max-w-[92vw] flex-col items-stretch gap-3.5 rounded-lg px-10 py-9"
      >
        <button
          onClick={onBack}
          className="retro-btn mb-1 flex items-center gap-1.5 self-start rounded-sm border border-white/10 bg-white/[0.05] px-2.5 py-1.5 text-[0.62rem] font-bold tracking-[0.1em] text-[#8ab0cd] uppercase transition-colors hover:border-white/20 hover:text-white"
        >
          <ArrowLeft size={12} strokeWidth={3} /> Back
        </button>

        <h2 className="theme-font-display bg-gradient-to-br from-white to-[#ffea00] bg-clip-text text-center text-base font-black tracking-[0.04em] text-transparent">
          [ UNIVERSAL ]
        </h2>
        <p className="-mt-2 flex items-center justify-center gap-1.5 text-center text-[0.6rem] tracking-[0.15em] text-[#556] uppercase">
          <span className="h-[6px] w-[6px] rounded-full" style={{ background: statusColor, boxShadow: `0 0 6px ${statusColor}` }} />
          {status === "connected" ? "Connected to the global lobby" : status === "connecting" ? "Connecting…" : "Reconnecting…"}
        </p>
        <div className="h-px bg-white/[0.07]" />

        <div className="flex items-center justify-between text-[0.62rem] tracking-[0.1em] text-[#556] uppercase">
          <span className="flex items-center gap-1.5">
            <Users size={12} /> {roster.length}/{UNIVERSAL_MAX_PLAYERS} online
          </span>
          <span>{readyCount} ready</span>
        </div>

        <div className="themed-scroll flex max-h-[220px] min-h-[80px] flex-col gap-1.5 overflow-y-auto pr-1">
          <AnimatePresence initial={false}>
            {roster.map((p) => (
              <motion.div
                key={p.peerId}
                initial={{ opacity: 0, x: -8 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: 8 }}
                className="retro-panel flex items-center justify-between gap-2 rounded-sm border bg-white/[0.03] px-2.5 py-1.5"
              >
                <span className="flex items-center gap-1.5 truncate text-xs font-semibold text-white">
                  {p.peerId === session.id && <Crown size={12} className="shrink-0 text-[#ffea00]" />}
                  <span className="truncate">{p.name}</span>
                </span>
                <span
                  className="shrink-0 text-[0.58rem] font-bold tracking-[0.08em] uppercase"
                  style={{ color: p.ready ? "#69f0ae" : "#556" }}
                >
                  {p.ready ? "Ready" : "Waiting"}
                </span>
              </motion.div>
            ))}
          </AnimatePresence>
          {roster.length === 0 && (
            <div className="flex flex-1 items-center justify-center py-6 text-[0.65rem] tracking-[0.1em] text-[#445] uppercase">
              <Skull size={13} className="mr-1.5" /> Nobody else is here yet
            </div>
          )}
        </div>

        <motion.button
          whileTap={{ scale: 0.98 }}
          onClick={toggleReady}
          disabled={status !== "connected"}
          className="retro-btn rounded-md py-3 text-center text-[0.82rem] font-bold tracking-[0.14em] uppercase disabled:opacity-40"
          style={
            ready
              ? { background: "rgba(255,60,80,0.16)", border: "2px solid rgba(255,96,96,0.5)", color: "#ff8888" }
              : { background: "#ffea00", border: "2px solid rgba(0,0,0,0.4)", color: "#060608" }
          }
        >
          {ready ? "Cancel Ready" : "Ready Up"}
        </motion.button>
        <p className="text-center text-[0.56rem] tracking-[0.08em] text-[#445] uppercase">
          A round auto-starts once 2+ players are ready — garbage flies until one is left standing.
        </p>
      </motion.div>
    </motion.div>
  );
}
