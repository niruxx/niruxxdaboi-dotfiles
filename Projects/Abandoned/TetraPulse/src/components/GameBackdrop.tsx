interface GameBackdropProps {
  enabled: boolean;
}

/** Ambient drifting glow behind the game board — pure CSS, no canvas buffer to size. */
export function GameBackdrop({ enabled }: GameBackdropProps) {
  if (!enabled) return null;
  return (
    <div className="pointer-events-none absolute inset-0 overflow-hidden">
      <div className="game-backdrop-blob game-backdrop-blob-a" />
      <div className="game-backdrop-blob game-backdrop-blob-b" />
      <div className="game-backdrop-blob game-backdrop-blob-c" />
    </div>
  );
}
