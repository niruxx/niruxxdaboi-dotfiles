import { AnimatePresence, motion } from "framer-motion";
import { ChevronDown, MessageCircle } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { isTextInputFocused } from "../lib/dom";
import { GlobalChat, type ChatStatus } from "../net/chat";
import { useUserStore } from "../store/userStore";

interface ChatMsg {
  id: number;
  name: string | null;
  text: string;
  isSelf: boolean;
  isSystem: boolean;
}

export function ChatWidget() {
  const username = useUserStore((s) => s.username);
  const [open, setOpen] = useState(false);
  const [messages, setMessages] = useState<ChatMsg[]>([]);
  const [unread, setUnread] = useState(0);
  const [status, setStatus] = useState<ChatStatus>("connecting");
  const [draft, setDraft] = useState("");

  const chatRef = useRef<GlobalChat | null>(null);
  const usernameRef = useRef(username);
  usernameRef.current = username;
  const openRef = useRef(open);
  openRef.current = open;
  const idRef = useRef(0);
  const listRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    const chat = new GlobalChat(
      {
        onStatusChange: setStatus,
        onMessage: (name, text, isSelf, isSystem) => {
          setMessages((msgs) => {
            const next = [...msgs, { id: idRef.current++, name, text, isSelf, isSystem }];
            return next.length > 150 ? next.slice(next.length - 150) : next;
          });
          if (!openRef.current && !isSelf) setUnread((u) => u + 1);
        },
      },
      usernameRef.current,
    );
    chatRef.current = chat;
    chat.start();
    return () => chat.destroy();
  }, []);

  useEffect(() => {
    chatRef.current?.setUsername(username);
  }, [username]);

  useEffect(() => {
    if (listRef.current) listRef.current.scrollTop = listRef.current.scrollHeight;
  }, [messages]);

  function openChat() {
    setOpen(true);
    setUnread(0);
    requestAnimationFrame(() => inputRef.current?.focus());
  }
  function closeChat() {
    setOpen(false);
  }

  function send() {
    if (!draft.trim()) return;
    chatRef.current?.send(draft);
    setDraft("");
  }

  useEffect(() => {
    function onKey(e: KeyboardEvent) {
      if ((e.key === "t" || e.key === "T") && !isTextInputFocused()) {
        e.preventDefault();
        openChat();
      }
    }
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const statusColor = status === "connected" ? "#69f0ae" : status === "disconnected" ? "#ff6060" : "#556";

  return (
    <>
      <AnimatePresence>
        {!open && (
          <motion.button
            key="fab"
            initial={{ opacity: 0, scale: 0.4 }}
            animate={{ opacity: 1, scale: 1 }}
            exit={{ opacity: 0, scale: 0.4 }}
            whileHover={{ scale: 1.08 }}
            onClick={openChat}
            title="Open chat (T)"
            aria-label="Open global chat"
            className="fixed bottom-6 left-6 z-30 flex h-[46px] w-[46px] items-center justify-center rounded-full border border-white/[0.14] bg-white/[0.06] text-[#cdd6dd] backdrop-blur-md transition-shadow hover:border-[rgba(var(--accent-rgb),0.5)] hover:shadow-[0_0_18px_rgba(var(--accent-rgb),0.25)]"
          >
            <MessageCircle size={19} />
            {unread > 0 && (
              <span className="absolute -top-1 -right-1 flex h-[18px] min-w-[18px] items-center justify-center rounded-full bg-[#ff4060] px-1 text-[0.6rem] font-bold text-white shadow-[0_0_8px_rgba(255,60,80,.6)]">
                {unread > 99 ? "99+" : unread}
              </span>
            )}
          </motion.button>
        )}
      </AnimatePresence>

      <AnimatePresence>
        {open && (
          <motion.div
            key="box"
            initial={{ opacity: 0, y: 18, scale: 0.92 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: 18, scale: 0.92 }}
            transition={{ type: "spring", stiffness: 420, damping: 32 }}
            className="theme-rounded fixed bottom-6 left-6 z-30 flex w-[300px] max-w-[calc(100vw-3rem)] flex-col overflow-hidden rounded-xl border border-white/[0.12] bg-[#080d16]/80 shadow-[0_12px_40px_rgba(0,0,0,0.45)] backdrop-blur-2xl"
          >
            <div className="flex items-center gap-2 border-b border-white/[0.08] px-3 py-2">
              <span className="flex-1 text-[0.64rem] font-bold tracking-[0.1em] text-[#cdd6dd] uppercase">Global Chat</span>
              <span className="h-[7px] w-[7px] shrink-0 rounded-full transition-colors" style={{ background: statusColor, boxShadow: status !== "connecting" ? `0 0 6px ${statusColor}` : "none" }} />
              <button onClick={closeChat} title="Collapse (Esc)" className="p-0.5 text-[#6a7688] transition-colors hover:text-[#cdd6dd]">
                <ChevronDown size={14} />
              </button>
            </div>
            <div ref={listRef} className="themed-scroll flex h-[180px] flex-col gap-1.5 overflow-y-auto px-3 py-2 text-[0.7rem] leading-snug">
              {messages.map((m) => (
                <div key={m.id} className={m.isSystem ? "text-[#566475] italic" : "break-words text-[#f2f5f8]"}>
                  {!m.isSystem && (
                    <span className="mr-1.5 font-bold" style={{ color: m.isSelf ? "rgb(var(--accent-rgb))" : "#ff9f5a" }}>
                      {m.name}
                    </span>
                  )}
                  {m.text}
                </div>
              ))}
            </div>
            <div className="border-t border-white/[0.08] p-1.5">
              <input
                ref={inputRef}
                value={draft}
                onChange={(e) => setDraft(e.target.value)}
                onKeyDown={(e) => {
                  e.stopPropagation();
                  if (e.key === "Enter") {
                    e.preventDefault();
                    send();
                  } else if (e.key === "Escape") {
                    e.preventDefault();
                    closeChat();
                  }
                }}
                maxLength={180}
                placeholder="Message everyone… (Enter to send)"
                autoComplete="off"
                spellCheck={false}
                className="theme-rounded w-full rounded-md border border-white/10 bg-white/[0.05] px-2.5 py-1.5 text-xs text-white outline-none focus:border-[rgba(var(--accent-rgb),0.4)]"
              />
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </>
  );
}
