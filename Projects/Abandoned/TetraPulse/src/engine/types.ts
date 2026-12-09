export type PieceType = "I" | "O" | "T" | "S" | "Z" | "J" | "L";

export type Matrix = number[][];

export interface Piece {
  type: PieceType;
  m: Matrix;
  c: string;
  x: number;
  y: number;
}

export type Cell = string | null;
export type Board = Cell[][];

export type ThemeId = "aero" | "retro" | "synthwave" | "minimal";

export interface ThemeDef {
  id: ThemeId;
  name: string;
  icon: string;
  desc: string;
  accentRgb: string;
  accentLightRgb: string;
  sceneGradient: string;
  boardBg: [string, string, string];
  swatch: string;
  rainColors: string[];
  pieces: Record<PieceType, string>;
}

export interface Settings {
  theme: ThemeId;
  musicVolume: number;
  sfxVolume: number;
  ghostPiece: boolean;
  gridLines: boolean;
  particles: boolean;
  bgEffects: boolean;
}

export type GameMode = "zen" | "competitive" | "multi" | "universal";

export interface HudSnapshot {
  score: number;
  level: number;
  lines: number;
  holdType: PieceType | null;
  nextType: PieceType | null;
  canHold: boolean;
  dead: boolean;
  mpWinState: "win" | "lose" | null;
}

export interface WireCurPiece {
  type: PieceType;
  x: number;
  y: number;
  m: Matrix;
  c: string;
}

export interface MpStateMsg {
  type: "state";
  board: Board;
  cur: WireCurPiece | null;
  score: number;
  lines: number;
  level: number;
}
export interface MpGarbageMsg {
  type: "garbage";
  count: number;
  holeCol: number;
}
export interface MpGameOverMsg {
  type: "gameover";
}
export interface MpStartMsg {
  type: "start";
}
export type MpMessage = MpStateMsg | MpGarbageMsg | MpGameOverMsg | MpStartMsg;

export interface ChatHelloMsg {
  type: "hello";
  name: string;
}
export interface ChatChatMsg {
  type: "chat";
  name: string;
  text: string;
}
export interface ChatSysMsg {
  type: "sys";
  text: string;
}
export type ChatWireMessage = ChatHelloMsg | ChatChatMsg | ChatSysMsg;

// ── Universal (global battle-royale lobby) ──

export interface UniversalPlayer {
  peerId: string;
  name: string;
  ready: boolean;
  alive: boolean;
  score: number;
  lines: number;
}

export interface UHelloMsg {
  type: "u-hello";
  name: string;
}
export interface URosterMsg {
  type: "u-roster";
  players: UniversalPlayer[];
}
export interface UReadyMsg {
  type: "u-ready";
  ready: boolean;
}
export interface UStartMsg {
  type: "u-start";
  countdownMs: number;
}
export interface UStateMsg {
  type: "u-state";
  from: string;
  board: Board;
  cur: WireCurPiece | null;
  score: number;
  lines: number;
}
export interface UGarbageMsg {
  type: "u-garbage";
  from: string;
  targetPeerId: string;
  count: number;
  holeCol: number;
}
export interface UEliminatedMsg {
  type: "u-eliminated";
  from: string;
}
export interface UWinnerMsg {
  type: "u-winner";
  peerId: string | null;
  name: string | null;
}
export type UniversalWireMessage =
  | UHelloMsg
  | URosterMsg
  | UReadyMsg
  | UStartMsg
  | UStateMsg
  | UGarbageMsg
  | UEliminatedMsg
  | UWinnerMsg;
