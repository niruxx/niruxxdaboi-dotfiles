import { revealItemInDir } from "@tauri-apps/plugin-opener";
import { ContextMenu } from "radix-ui";
import { type ReactNode, useState } from "react";
import { IS_TAURI } from "../lib/tauri-bridge";
import { isPaused } from "../lib/torrent-filters";
import type { TorrentDetailsResponse } from "../lib/types";
import { useSnackbarStore } from "../stores/snackbar";
import { useTorrentsStore } from "../stores/torrents";
import { useUiStore } from "../stores/ui";
import { ConfirmRemoveDialog } from "./ConfirmRemoveDialog";

function magnetLink(torrent: TorrentDetailsResponse): string {
  const name = torrent.name ?? torrent.info_hash;
  return `magnet:?xt=urn:btih:${torrent.info_hash}&dn=${encodeURIComponent(name)}`;
}

const menuItemClass =
  "flex cursor-pointer items-center gap-2.5 rounded-lg px-3 py-2 text-sm text-ink outline-none data-[highlighted]:bg-surface-hover data-[disabled]:cursor-default data-[disabled]:text-ink-muted/50 data-[disabled]:hover:bg-transparent";

function Item({
  icon,
  danger,
  disabled,
  onSelect,
  children,
}: {
  icon: string;
  danger?: boolean;
  disabled?: boolean;
  onSelect: () => void;
  children: ReactNode;
}) {
  return (
    <ContextMenu.Item
      disabled={disabled}
      onSelect={onSelect}
      className={`${menuItemClass} ${danger ? "data-[highlighted]:bg-accent-red/10 data-[highlighted]:text-accent-red" : ""}`}
    >
      <span className="material-symbols-rounded text-[17px]">{icon}</span>
      {children}
    </ContextMenu.Item>
  );
}

export function TorrentContextMenu({
  torrent,
  torrentKey,
  children,
}: {
  torrent: TorrentDetailsResponse;
  torrentKey: string;
  children: ReactNode;
}) {
  const openDetail = useUiStore((s) => s.openDetail);
  const pause = useTorrentsStore((s) => s.pause);
  const resume = useTorrentsStore((s) => s.resume);
  const remove = useTorrentsStore((s) => s.remove);
  const pushSnackbar = useSnackbarStore((s) => s.push);
  const [confirming, setConfirming] = useState(false);

  const name = torrent.name ?? torrent.info_hash;
  const paused = isPaused(torrent);

  function handleConfirmRemove(deleteFiles: boolean) {
    setConfirming(false);
    void remove(torrentKey, deleteFiles).then(() =>
      pushSnackbar(deleteFiles ? `Deleted "${name}" and its files` : `Removed "${name}"`),
    );
  }

  return (
    <>
      <ContextMenu.Root>
        <ContextMenu.Trigger asChild>{children}</ContextMenu.Trigger>
        <ContextMenu.Portal>
          <ContextMenu.Content
            className="z-50 min-w-56 rounded-card border border-subtle bg-surface-elevated p-1.5 shadow-overlay"
            onCloseAutoFocus={(e) => e.preventDefault()}
          >
            <Item icon="info" onSelect={() => openDetail(torrentKey)}>
              Details
            </Item>
            <ContextMenu.Separator className="my-1 h-px bg-subtle" />
            <Item icon="pause" disabled={paused} onSelect={() => void pause(torrentKey)}>
              Pause
            </Item>
            <Item icon="bolt" disabled={!paused} onSelect={() => void resume(torrentKey)}>
              Force Start
            </Item>
            <ContextMenu.Separator className="my-1 h-px bg-subtle" />
            <Item icon="cancel" danger onSelect={() => setConfirming(true)}>
              Cancel…
            </Item>
            <ContextMenu.Separator className="my-1 h-px bg-subtle" />
            <Item
              icon="link"
              onSelect={() => void navigator.clipboard.writeText(magnetLink(torrent)).then(() => pushSnackbar("Magnet link copied"))}
            >
              Copy Magnet Link
            </Item>
            <Item
              icon="tag"
              onSelect={() => void navigator.clipboard.writeText(torrent.info_hash).then(() => pushSnackbar("Info hash copied"))}
            >
              Copy Info Hash
            </Item>
            {IS_TAURI && (
              <Item
                icon="folder_open"
                onSelect={() => void revealItemInDir(torrent.output_folder)}
              >
                Open Containing Folder
              </Item>
            )}
          </ContextMenu.Content>
        </ContextMenu.Portal>
      </ContextMenu.Root>
      {confirming && (
        <ConfirmRemoveDialog
          name={name}
          onCancel={() => setConfirming(false)}
          onKeepFiles={() => handleConfirmRemove(false)}
          onDeleteFiles={() => handleConfirmRemove(true)}
        />
      )}
    </>
  );
}
