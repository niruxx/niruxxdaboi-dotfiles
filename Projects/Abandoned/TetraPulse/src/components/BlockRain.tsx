import { useMemo } from "react";
import type { ThemeDef } from "../engine/types";

interface BlockRainProps {
  theme: ThemeDef;
}

interface ColumnSpec {
  left: number;
  duration: number;
  delay: number;
  blocks: string[];
}

export function BlockRain({ theme }: BlockRainProps) {
  const columns = useMemo<ColumnSpec[]>(() => {
    const width = typeof window !== "undefined" ? window.innerWidth : 1400;
    const n = Math.ceil(width / 38);
    return Array.from({ length: n }, (_, i) => {
      const len = 5 + ((Math.random() * 7) | 0);
      return {
        left: i * 38 + Math.random() * 8,
        duration: 7 + Math.random() * 9,
        delay: -Math.random() * 14,
        blocks: Array.from({ length: len }, () => theme.rainColors[(Math.random() * theme.rainColors.length) | 0]),
      };
    });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [theme.id]);

  return (
    <div className="block-rain pointer-events-none fixed inset-0 z-0">
      {columns.map((col, i) => (
        <div key={i} className="block-col" style={{ left: col.left, animationDuration: `${col.duration}s`, animationDelay: `${col.delay}s` }}>
          {col.blocks.map((color, j) => (
            <div key={j} className="bg-block" style={{ background: color }} />
          ))}
        </div>
      ))}
    </div>
  );
}
