import { useEffect, useRef } from "react";
import type { TetrisEngine } from "../engine/tetris";
import type { GameMode } from "../engine/types";
import { isTextInputFocused } from "../lib/dom";

interface Options {
  engine: TetrisEngine | null;
  mode: GameMode;
  paused: boolean;
  onTogglePause: () => void;
  enabled: boolean;
}

export function useKeyboardControls({ engine, mode, paused, onTogglePause, enabled }: Options) {
  const pressedKeys = useRef(new Set<string>());
  const engineRef = useRef(engine);
  engineRef.current = engine;
  const pausedRef = useRef(paused);
  pausedRef.current = paused;
  const onTogglePauseRef = useRef(onTogglePause);
  onTogglePauseRef.current = onTogglePause;

  useEffect(() => {
    if (!enabled) return;

    function handleKeyDown(e: KeyboardEvent) {
      if (isTextInputFocused()) return;
      const engine = engineRef.current;
      const firstPress = !pressedKeys.current.has(e.key);
      pressedKeys.current.add(e.key);
      engine?.setKeyDown(e.key);
      if (!engine) return;

      if (e.key === "Escape") {
        e.preventDefault();
        if (!engine.dead) onTogglePauseRef.current();
        return;
      }
      if (firstPress && (e.key === "r" || e.key === "R") && mode !== "multi" && mode !== "universal") {
        engine.restart(mode);
        return;
      }
      if (engine.dead || pausedRef.current) return;

      if (e.key === "ArrowLeft") {
        e.preventDefault();
        if (firstPress) engine.stepLeft();
        return;
      }
      if (e.key === "ArrowRight") {
        e.preventDefault();
        if (firstPress) engine.stepRight();
        return;
      }
      if (!firstPress) return;
      switch (e.key) {
        case "ArrowDown":
          e.preventDefault();
          engine.stepDown();
          break;
        case "ArrowUp":
        case "x":
        case "X":
          e.preventDefault();
          engine.rotateCW();
          break;
        case "z":
        case "Z":
          engine.rotateCCW();
          break;
        case " ":
          e.preventDefault();
          engine.hardDrop();
          break;
        case "Shift":
          if (e.location === 1) {
            e.preventDefault();
            engine.hold();
          }
          break;
      }
    }

    function handleKeyUp(e: KeyboardEvent) {
      if (isTextInputFocused()) return;
      pressedKeys.current.delete(e.key);
      engineRef.current?.setKeyUp(e.key);
    }

    window.addEventListener("keydown", handleKeyDown);
    window.addEventListener("keyup", handleKeyUp);
    return () => {
      window.removeEventListener("keydown", handleKeyDown);
      window.removeEventListener("keyup", handleKeyUp);
    };
  }, [enabled, mode]);
}
