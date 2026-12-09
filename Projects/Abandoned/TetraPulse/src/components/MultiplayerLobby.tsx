import { AnimatePresence, motion } from "framer-motion";
import { ArrowLeft } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { MultiplayerSession } from "../net/multiplayer";

type Stage = "choice" | "hosting" | "joining";
type StatusKind = "neutral" | "ok" | "err";

interface MultiplayerLobbyProps {
  onBack: () => void;
  onStartGame: (session: MultiplayerSession) => void;
}

const LOBBY_BG =
  "radial-gradient(ellipse 65% 55% at 25% 35%, rgba(80,20,200,0.25) 0%, transparent 65%), radial-gradient(ellipse 50% 60% at 75% 65%, rgba(0,160,140,0.18) 0%, transparent 65%), linear-gradient(160deg, #030b18 0%, #06112a 40%, #0a1838 70%, #03080f 100%)";

export function MultiplayerLobby({ onBack, onStartGame }: MultiplayerLobbyProps) {
  const [stage, setStage] = useState<Stage>("choice");
  const [code] = useState(() => MultiplayerSession.generateCode());
  const [hostStatus, setHostStatus] = useState("Connecting to server…");
  const [hostStatusKind, setHostStatusKind] = useState<StatusKind>("neutral");
  const [opponentConnected, setOpponentConnected] = useState(false);

  const [joinCode, setJoinCode] = useState("");
  const [joinStatus, setJoinStatus] = useState("");
  const [joinStatusKind, setJoinStatusKind] = useState<StatusKind>("neutral");

  const sessionRef = useRef<MultiplayerSession | null>(null);
  const startedRef = useRef(false);

  useEffect(
    () => () => {
      if (!startedRef.current) sessionRef.current?.cleanup();
    },
    [],
  );

  function startHosting() {
    setStage("hosting");
    const session = new MultiplayerSession({
      onHostWaiting: () => {
        setHostStatus("Waiting for opponent…");
        setHostStatusKind("neutral");
      },
      onOpponentConnected: () => {
        setHostStatus("Opponent connected! Press Start when ready.");
        setHostStatusKind("ok");
        setOpponentConnected(true);
      },
      onOpponentDisconnected: () => {
        setHostStatus("Opponent disconnected.");
        setHostStatusKind("err");
        setOpponentConnected(false);
      },
      onHostError: (msg) => {
        setHostStatus(msg);
        setHostStatusKind("err");
      },
    });
    sessionRef.current = session;
    session.host(code);
  }

  function startJoining() {
    setStage("joining");
  }

  function connectToHost() {
    const raw = joinCode.trim().toUpperCase();
    if (raw.length !== 6) {
      setJoinStatus("Enter the full 6-character code.");
      setJoinStatusKind("err");
      return;
    }
    setJoinStatus("Connecting…");
    setJoinStatusKind("neutral");
    const session = new MultiplayerSession({
      onJoinConnected: () => {
        setJoinStatus("Connected! Waiting for host…");
        setJoinStatusKind("ok");
      },
      onJoinError: (msg) => {
        setJoinStatus(msg);
        setJoinStatusKind("err");
      },
      onStartReceived: () => {
        startedRef.current = true;
        onStartGame(session);
      },
    });
    sessionRef.current = session;
    session.join(raw);
  }

  function handleHostStart() {
    const session = sessionRef.current;
    if (!session) return;
    startedRef.current = true;
    session.sendStart();
    onStartGame(session);
  }

  function handleBack() {
    sessionRef.current?.cleanup();
    sessionRef.current = null;
    onBack();
  }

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
        className="glass-panel theme-rounded flex min-w-[360px] max-w-[90vw] flex-col items-stretch gap-3.5 rounded-3xl px-10 py-9"
      >
        <button
          onClick={handleBack}
          className="mb-1 flex items-center gap-1.5 self-start text-xs tracking-[0.1em] text-[#3a4a5a] transition-colors hover:text-[#8ab0cd]"
        >
          <ArrowLeft size={14} /> Back to menu
        </button>
        <h2 className="theme-font-display bg-gradient-to-br from-white to-[#b060ff] bg-clip-text text-center text-lg font-black tracking-[0.06em] text-transparent">
          Multiplayer{" "}
          <span className="align-middle rounded border border-[rgba(255,112,64,0.35)] bg-[rgba(255,112,64,0.08)] px-1.5 py-0.5 text-[0.48rem] font-bold tracking-[0.15em] text-[#ff7040]">
            BETA
          </span>
        </h2>
        <p className="-mt-2 text-center text-[0.62rem] tracking-[0.15em] text-[#556] uppercase">Peer-to-peer · No account needed</p>
        <div className="h-px bg-white/[0.07]" />

        <AnimatePresence mode="wait">
          {stage === "choice" && (
            <motion.div key="choice" className="flex gap-3" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }}>
              <ChoiceButton icon="🏠" label="Host a Game" onClick={startHosting} />
              <ChoiceButton icon="🔗" label="Join by Code" onClick={startJoining} />
            </motion.div>
          )}
          {stage === "hosting" && (
            <motion.div key="hosting" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} className="flex flex-col gap-2.5">
              <div className="text-center text-[0.65rem] tracking-[0.1em] text-[#445]">YOUR INVITE CODE — share with friend</div>
              <button
                onClick={() => {
                  navigator.clipboard?.writeText(code).catch(() => {});
                }}
                title="Click to copy"
                className="theme-rounded rounded-[10px] border border-[rgba(140,60,255,0.25)] bg-[rgba(140,60,255,0.07)] px-4 py-3.5 text-center text-[2.4rem] font-black tracking-[0.4em] text-[#b060ff] transition-colors hover:border-[rgba(160,80,255,0.5)]"
                style={{ textShadow: "0 0 22px rgba(160,80,255,.45)" }}
              >
                {code}
              </button>
              <div className="text-center text-[0.58rem] tracking-[0.1em] text-[#445]">Click code to copy · Code expires when you leave</div>
              <div className={statusClass(hostStatusKind)}>{hostStatus}</div>
              <AnimatePresence>
                {opponentConnected && (
                  <motion.button
                    initial={{ opacity: 0, y: 6 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, y: 6 }}
                    whileHover={{ y: -2 }}
                    whileTap={{ scale: 0.98 }}
                    onClick={handleHostStart}
                    className="mt-1 rounded-lg bg-gradient-to-br from-[#8840ff] to-[#5020cc] py-3 text-center text-[0.82rem] font-bold tracking-[0.14em] text-white uppercase shadow-[0_0_22px_rgba(140,60,255,0.35)]"
                  >
                    ▶ Start Game
                  </motion.button>
                )}
              </AnimatePresence>
            </motion.div>
          )}
          {stage === "joining" && (
            <motion.div key="joining" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} className="flex flex-col gap-2.5">
              <div className="text-[0.65rem] tracking-[0.1em] text-[#445]">ENTER FRIEND'S CODE</div>
              <input
                value={joinCode}
                onChange={(e) => setJoinCode(e.target.value.toUpperCase())}
                onKeyDown={(e) => {
                  if (e.key === "Enter") connectToHost();
                }}
                maxLength={6}
                placeholder="ABC123"
                autoComplete="off"
                spellCheck={false}
                className="theme-rounded w-full rounded-lg border border-white/[0.14] bg-white/[0.04] px-4 py-3.5 text-center text-2xl font-bold tracking-[0.3em] text-white uppercase outline-none focus:border-[rgba(160,80,255,0.4)]"
              />
              <motion.button
                whileHover={{ y: -2 }}
                whileTap={{ scale: 0.98 }}
                onClick={connectToHost}
                className="rounded-lg bg-gradient-to-br from-[#8840ff] to-[#5020cc] py-3 text-center text-[0.82rem] font-bold tracking-[0.14em] text-white uppercase shadow-[0_0_22px_rgba(140,60,255,0.35)]"
              >
                Connect
              </motion.button>
              <div className={statusClass(joinStatusKind)}>{joinStatus}</div>
            </motion.div>
          )}
        </AnimatePresence>
      </motion.div>
    </motion.div>
  );
}

function statusClass(kind: StatusKind) {
  const base = "min-h-[1.1rem] text-center text-xs tracking-[0.08em]";
  if (kind === "ok") return `${base} text-[#69f0ae]`;
  if (kind === "err") return `${base} text-[#ff6060]`;
  return `${base} text-[#556]`;
}

function ChoiceButton({ icon, label, onClick }: { icon: string; label: string; onClick: () => void }) {
  return (
    <motion.button
      whileHover={{ y: -3 }}
      whileTap={{ scale: 0.98 }}
      onClick={onClick}
      className="bevel theme-rounded flex flex-1 flex-col items-center gap-2 rounded-[10px] border border-white/10 bg-white/[0.04] px-3 py-5 text-sm font-bold tracking-[0.08em] text-white uppercase"
    >
      <span className="text-3xl">{icon}</span>
      {label}
    </motion.button>
  );
}
