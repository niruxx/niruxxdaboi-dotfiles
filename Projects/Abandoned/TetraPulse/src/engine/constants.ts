import type { Matrix, PieceType } from "./types";

export const COLS = 10;
export const ROWS = 20;
export const BS = 32;
export const NBS = 24;
export const BS_OPP = 14;

export const FLASH_PHASES = 4;
export const FLASH_MS = 38;
export const DAS = 110;
export const ARR = 35;
export const LOCK_DELAY = 500;
export const SOFT_DROP_RATE = 50;
export const MP_SYNC_MS = 100;

export const PIECE_SHAPES: Record<PieceType, Matrix> = {
  I: [
    [0, 0, 0, 0],
    [1, 1, 1, 1],
    [0, 0, 0, 0],
    [0, 0, 0, 0],
  ],
  O: [
    [1, 1],
    [1, 1],
  ],
  T: [
    [0, 1, 0],
    [1, 1, 1],
    [0, 0, 0],
  ],
  S: [
    [0, 1, 1],
    [1, 1, 0],
    [0, 0, 0],
  ],
  Z: [
    [1, 1, 0],
    [0, 1, 1],
    [0, 0, 0],
  ],
  J: [
    [1, 0, 0],
    [1, 1, 1],
    [0, 0, 0],
  ],
  L: [
    [0, 0, 1],
    [1, 1, 1],
    [0, 0, 0],
  ],
};

export const PIECE_TYPES = Object.keys(PIECE_SHAPES) as PieceType[];

export const NORMAL_LINE_POINTS = [0, 100, 300, 500, 800];
export const TSPIN_LINE_POINTS = [0, 800, 1200, 1600, 0];
export const TSPIN_GARBAGE = [0, 2, 4, 6];
export const TSPIN_NAMES = ["", "T-SPIN SINGLE", "T-SPIN DOUBLE", "T-SPIN TRIPLE"];

export const GARBAGE_COLOR = "#2a2d3e";
