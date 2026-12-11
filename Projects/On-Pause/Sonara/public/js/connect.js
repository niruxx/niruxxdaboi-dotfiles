// Sonara Connect (client): this tab reports what it plays, obeys commands from
// your other devices, can remote-control them (and the server speakers / DLNA
// speakers), hand playback over, cast to a Chromecast, and follow a listening party.
import { api } from './api.js';
import { Emitter, shuffleArray } from './util.js';
import { player, deviceId, deviceName } from './player.js';
import { toast, toastError } from './ui.js';
import { t as tr } from './i18n.js';

const tabId = (() => {
  let t = sessionStorage.getItem('sonara.tab');
  if (!t) { t = Math.random().toString(36).slice(2, 7); sessionStorage.setItem('sonara.tab', t); }
  return t;
})();
export const clientId = `${deviceId}-${tabId}`;

export const connect = new Emitter();
connect.devices = [];
connect.party = null; // { id, host, hostClient, members, state } while hosting or in a party
connect.connected = false;

let es = null;
let lastSent = 0;
let sendTimer = null;
let clockOffset = null;
let clockRtt = Infinity;
const localClock = () => performance.timeOrigin + performance.now();

const trackInfo = (t) => t && {
  id: t.id, title: t.title, artist: t.artist, album: t.album, albumId: t.albumId, artistId: t.artistId,
  cover: t.cover, duration: t.duration, artists: t.artists, kind: t.kind, podcastId: t.podcastId, live: t.live,
};
const isLib = (t) => !!t && typeof t.id === 'number';
const LOCAL_ONLY = 'Podcasts and radio play in this browser only. Pause it first, then pick a device.';

// ───────── Reporting our state ─────────

function localState() {
  const local = player.local;
  return {
    buffering: player.audio.readyState < 3 || player.audio.seeking,
    rate: player.audio.playbackRate,
    playing: local.playing, time: local.time, duration: local.duration, volume: player.remote ? player.localVolume : player.volume,
    track: trackInfo(local.current), index: local.index, queueLength: local.queueLength, shuffle: player.shuffle, repeat: player.repeat,
  };
}

function report(now = false) {
  if (!connect.connected) return;
  clearTimeout(sendTimer);
  const go = () => {
    lastSent = Date.now();
    const sent = localClock();
    const state = localState();
    if (clockOffset != null) state.sampledAt = sent + clockOffset;
    fetch('/api/connect/state', {
      method: 'POST', credentials: 'same-origin', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ device: clientId, state }),
    }).then(async (res) => {
      const received = localClock();
      if (!res.ok) return;
      const { at } = await res.json();
      const rtt = received - sent;
      if (Number.isFinite(at) && rtt <= clockRtt) {
        clockRtt = rtt;
        clockOffset = at - (sent + received) / 2;
      }
    }).catch(() => {});
  };
  const interval = connect.party?.hostClient === clientId ? 150 : 800;
  const wait = now ? 0 : Math.max(0, interval - (Date.now() - lastSent));
  sendTimer = setTimeout(go, wait);
}

// ───────── Obeying commands ─────────

async function lookup(ids) {
  const found = await api.post('/tracks/lookup', { ids });
  return found.filter(Boolean);
}

async function onCommand({ cmd, args = {} }) {
  if (player.remote) player.leaveRemote({ quiet: true });
  switch (cmd) {
    case 'play': return player.play();
    case 'pause': return player.pause();
    case 'toggle': return player.toggle();
    case 'next': return player.next();
    case 'prev': return player.prev();
    case 'seek': return player.seek(Number(args.time) || 0);
    case 'volume': return player.setVolume(Number(args.value));
    case 'jump': return player.jump(Number(args.index));
    case 'shuffle': return player.toggleShuffle();
    case 'repeat': while (player.repeat !== args.value && ['off', 'all', 'one'].includes(args.value)) player.cycleRepeat(); return;
    case 'stop': player.pause(); return;
    case 'playTracks': {
      const tracks = await lookup(args.ids || []);
      if (!tracks.length) return toast("Couldn't find those songs in your library", { type: 'error' });
      const index = Math.min(Math.max(0, Number(args.index) || 0), tracks.length - 1);
      if (['off', 'all', 'one'].includes(args.repeat)) player.repeat = args.repeat;
      player.playList(tracks, index, { time: Number(args.time) || 0 });
      if (args.from) toast(tr('Playing here, moved from {name}', { name: args.from }));
      return;
    }
    case 'handoff': {
      // Another device asked to take over what we're playing.
      if (!isLib(player.local.current)) return;
      const ids = player.queue.filter(isLib).map((t) => t.id);
      if (!ids.length) return;
      await api.post('/connect/command', { target: args.to, cmd: 'playTracks', args: { ids, index: player.index, time: player.time, repeat: player.repeat, from: deviceName() } });
      player.pause();
      return;
    }
    default:
  }
}

// ───────── Remote targets ─────────

/** A device controlled through the server (another tab, the jukebox, a DLNA speaker). */
function serverTarget(dev) {
  return {
    id: dev.id, name: dev.name, kind: dev.kind, state: dev.state || null,
    send: (cmd, args = {}) => api.post('/connect/command', { target: dev.id, cmd, args, from: clientId }).catch((err) => { toastError(err); throw err; }),
  };
}

/** Make another device play our queue from where we are, then control it from here. */
export async function moveTo(dev) {
  try {
    if (player.remote?.id === dev.id) return;
    const wasRemote = player.remote;
    const src = wasRemote ? null : player.local;
    if (src && src.current) {
      if (!isLib(src.current)) { toast(LOCAL_ONLY); return; }
      const lib = player.queue.filter(isLib);
      const ids = lib.map((t) => t.id);
      await api.post('/connect/command', { target: dev.id, cmd: 'playTracks', args: { ids, index: Math.max(0, lib.indexOf(src.current)), time: player.time, repeat: player.repeat, from: deviceName() } });
      player.pause();
    }
    controlDevice(dev);
  } catch (err) { toastError(err); }
}

export function controlDevice(dev) {
  const target = dev.kind === 'cast' ? dev : serverTarget(dev);
  player.enterRemote(target);
  toast(tr('Controlling {name}', { name: dev.name }));
}

/** Bring playback back to this tab (pulling the queue from a browser device when we can). */
export async function playHere() {
  const r = player.remote;
  if (!r) return;
  const s = r.state;
  player.leaveRemote({ quiet: true });
  try {
    if (r.kind === 'browser') {
      await api.post('/connect/command', { target: r.id, cmd: 'handoff', args: { to: clientId } });
    } else if (s?.track) {
      const time = s.playing ? s.time + (Date.now() - (r.receivedAt || Date.now())) / 1000 : s.time;
      await r.send('pause').catch(() => {});
      if (r.kind === 'cast') r.stop?.();
      const [t] = isLib(s.track) ? await lookup([s.track.id]) : [];
      if (t) player.playList([t], 0, { time });
    }
  } catch (err) { toastError(err); }
}

// ───────── Chromecast (Google Cast Web Sender) ─────────

let castReady = null;
export const castSupported = () => !!window.chrome && window.isSecureContext && /Chrome|Edg/.test(navigator.userAgent);

function loadCast() {
  if (castReady) return castReady;
  castReady = new Promise((resolve, reject) => {
    window.__onGCastApiAvailable = (ok) => {
      if (!ok) return reject(new Error(tr('Casting is not available in this browser')));
      const ctx = cast.framework.CastContext.getInstance();
      ctx.setOptions({ receiverApplicationId: chrome.cast.media.DEFAULT_MEDIA_RECEIVER_APP_ID, autoJoinPolicy: chrome.cast.AutoJoinPolicy.ORIGIN_SCOPED });
      resolve(ctx);
    };
    const s = document.createElement('script');
    s.src = 'https://www.gstatic.com/cv/js/sender/v1/cast_sender.js?loadCastFramework=1';
    s.onerror = () => reject(new Error("Couldn't load the Cast library (are you offline?)"));
    document.head.append(s);
    setTimeout(() => reject(new Error(tr('Casting took too long to start'))), 15000);
  });
  castReady.catch(() => { castReady = null; });
  return castReady;
}

export async function startCast() {
  try {
    if (player.local.current && !isLib(player.local.current)) { toast(LOCAL_ONLY); return; }
    const ctx = await loadCast();
    await ctx.requestSession();
    const session = ctx.getCurrentSession();
    if (!session) return;
    const rp = new cast.framework.RemotePlayer();
    const rc = new cast.framework.RemotePlayerController(rp);
    const queue = player.queue.filter(isLib);
    let index = Math.max(0, queue.indexOf(player.local.current));
    const startTime = player.time;
    player.pause();
    const target = {
      id: 'cast', name: session.getCastDevice().friendlyName || 'Chromecast', kind: 'cast', state: null,
      async load(i, time = 0) {
        index = i;
        const t = queue[i];
        if (!t) return;
        const u = await api.post('/connect/cast-url', { trackId: t.id });
        const info = new chrome.cast.media.MediaInfo(u.url, u.contentType);
        info.metadata = new chrome.cast.media.MusicTrackMediaMetadata();
        Object.assign(info.metadata, { title: t.title, artist: t.artist, albumName: t.album, images: u.cover ? [new chrome.cast.Image(u.cover)] : [] });
        const req = new chrome.cast.media.LoadRequest(info);
        req.currentTime = time;
        await session.loadMedia(req);
        this.push();
      },
      push() {
        const t = queue[index];
        this.state = { playing: !rp.isPaused && rp.playerState !== 'IDLE', time: rp.currentTime || 0, duration: rp.duration || t?.duration || 0, volume: rp.volumeLevel ?? 1, track: trackInfo(t), index, queueLength: queue.length };
        player.remoteState(this.state);
      },
      async send(cmd, args = {}) {
        if (cmd === 'toggle' || cmd === 'play' || cmd === 'pause') {
          if ((cmd === 'play' && !rp.isPaused) || (cmd === 'pause' && rp.isPaused)) return;
          rc.playOrPause();
        } else if (cmd === 'next') await this.load((index + 1) % queue.length);
        else if (cmd === 'prev') await (rp.currentTime > 3 || index === 0 ? this.send('seek', { time: 0 }) : this.load(index - 1));
        else if (cmd === 'seek') { rp.currentTime = Number(args.time) || 0; rc.seek(); }
        else if (cmd === 'volume') { rp.volumeLevel = Number(args.value); rc.setVolumeLevel(); }
        else if (cmd === 'jump') await this.load(Number(args.index));
        else if (cmd === 'playTracks') {
          const tracks = await lookup(args.ids || []);
          queue.splice(0, queue.length, ...tracks);
          await this.load(Number(args.index) || 0, Number(args.time) || 0);
        }
      },
      stop() { try { ctx.endCurrentSession(true); } catch { /* ignore */ } },
    };
    let ending = false;
    rc.addEventListener(cast.framework.RemotePlayerEventType.ANY_CHANGE, (e) => {
      if (e.field === 'isConnected' && !rp.isConnected) {
        if (player.remote === target) player.leaveRemote();
        return;
      }
      if (e.field === 'playerState' && rp.playerState === 'IDLE' && !ending) {
        const ms = session.getMediaSession();
        if (ms?.idleReason === 'FINISHED' && index < queue.length - 1) { ending = true; target.load(index + 1).finally(() => { ending = false; }); }
      }
      if (['currentTime', 'isPaused', 'playerState', 'volumeLevel', 'duration'].includes(e.field)) target.push();
    });
    player.enterRemote(target);
    await target.load(index, startTime);
    toast(tr('Casting to {name}', { name: target.name }));
  } catch (err) {
    if (err?.code === 'cancel' || err === 'cancel') return;
    toastError(err?.description || err);
  }
}

// ───────── Listening parties ─────────

let follower = null;

function setParty(party) {
  if (party?.id !== connect.party?.id) {
    if (follower) {
      player.setFollowingSession(false);
      if (!player.remote) player.pause();
    }
    follower = party && party.hostClient !== clientId ? {} : null;
    if (follower) {
      player.leaveRemote({ quiet: true });
      player.setFollowingSession(true);
      player.pause();
    }
  }
  connect.party = party;
  connect.emit('party', party);
  syncParty();
}

function partyTime(state) {
  const elapsed = clockOffset == null ? 0 : Math.max(0, localClock() + clockOffset - state.at) / 1000;
  return Math.min(state.duration || Infinity, state.time + (state.playing ? Math.min(6, elapsed) * state.rate : 0));
}

async function syncParty() {
  const following = follower;
  if (!following || player.remote) return;
  const state = connect.party.state;
  const trackId = state?.track?.id;
  if (!trackId) {
    if (player.playing) player.pause();
    return;
  }
  if (player.local.current?.id !== trackId) {
    if (player.playing) player.pause();
    if (following.loading === trackId || following.unavailable === trackId || performance.now() < following.retryAt) return;
    following.loading = trackId;
    try {
      const [track] = await lookup([trackId]);
      if (follower !== following || connect.party.state?.track?.id !== trackId) return;
      if (!track) {
        following.unavailable = trackId;
        toast(tr("That song isn't in your library"), { type: 'error' });
        return;
      }
      following.unavailable = null;
      player.playList([track], 0, { time: partyTime(connect.party.state), autoplay: false });
    } catch {
      // Retry after a brief delay if the library request failed.
      following.retryAt = performance.now() + 2000;
    } finally {
      if (following.loading === trackId) following.loading = null;
    }
    return;
  }

  const audio = player.audio;
  const expected = partyTime(state);
  const fresh = clockOffset == null || localClock() + clockOffset - state.at < 6000;
  const shouldPlay = state.playing && fresh && (!state.duration || expected < state.duration);
  if (!shouldPlay && player.playing) player.pause();
  if (!audio.readyState || audio.seeking) return;
  const drift = expected - audio.currentTime;
  if (Math.abs(drift) > (shouldPlay && player.playing ? 0.65 : 0.10)) {
    player.seek(expected);
  }
  const correction = shouldPlay && Math.abs(drift) > 0.08 && Math.abs(drift) <= 0.65
    ? Math.max(-0.05, Math.min(0.05, drift * 0.2)) : 0;
  audio.playbackRate = Math.max(0.25, Math.min(4, state.rate * (1 + correction)));
  if (shouldPlay && !player.playing && !audio.seeking && !following.starting && !following.blocked) {
    following.starting = true;
    await player.play();
    following.starting = false;
    if (follower === following && player.audio === audio && player.local.current?.id === trackId && audio.paused && connect.party.state?.playing) {
      following.blocked = true;
      toast(tr('Press Play to start synced playback'));
    }
  }
}

export async function startParty() {
  try {
    setParty(await api.post('/party', { device: clientId }));
    report(true);
    return connect.party;
  } catch (err) { toastError(err); return null; }
}

export async function joinParty(id) {
  try {
    for (let i = 0; i < 20 && !connect.connected; i++) await new Promise((r) => setTimeout(r, 250));
    const party = await api.post(`/party/${id}/join`, { device: clientId });
    if (connect.party?.id !== party.id) setParty(party);
    toast(tr("Joined {name}'s listening party", { name: party.host }), { type: 'success' });
    return true;
  } catch (err) { toastError(err); return false; }
}

export async function leaveParty({ end = false } = {}) {
  const p = connect.party;
  if (!p) return;
  try {
    await api.post(`/party/${p.id}/leave`, { device: clientId, end });
    if (connect.party?.id === p.id) setParty(null);
  } catch (err) { toastError(err); }
}

export const partyUrl = (p) => `${location.origin}/party/${p.id}`;

// ───────── Connection ─────────

export function startConnect() {
  if (es) return;
  const open = () => {
    es = new EventSource(`/api/connect/events?device=${encodeURIComponent(clientId)}&name=${encodeURIComponent(deviceName())}`);
    es.addEventListener('hello', (e) => {
      const { partyId } = JSON.parse(e.data);
      if (connect.party && connect.party.id !== partyId) setParty(null);
      clockRtt = Infinity;
      connect.connected = true;
      report(true);
      connect.emit('status', true);
    });
    es.addEventListener('devices', (e) => {
      connect.devices = JSON.parse(e.data).filter((d) => d.id !== clientId);
      // The device we were controlling went away.
      if (player.remote && player.remote.kind !== 'cast' && !connect.devices.some((d) => d.id === player.remote.id)) {
        player.leaveRemote();
        toast(tr('The device you were controlling disconnected'));
      }
      connect.emit('devices', connect.devices);
    });
    es.addEventListener('state', (e) => {
      const { device, state } = JSON.parse(e.data);
      const d = connect.devices.find((x) => x.id === device);
      if (d) d.state = state;
      if (player.remote?.id === device) player.remoteState(state);
      connect.emit('devices', connect.devices);
    });
    es.addEventListener('command', (e) => onCommand(JSON.parse(e.data)).catch(toastError));
    es.addEventListener('party', (e) => {
      const p = JSON.parse(e.data);
      if (p.ended) {
        if (connect.party?.id === p.id) {
          setParty(null);
          if (p.hostClient !== clientId) toast(tr('The listening party has ended'));
        }
        return;
      }
      setParty(p);
    });
    es.addEventListener('party-state', (e) => {
      const { id, state } = JSON.parse(e.data);
      if (connect.party?.id !== id) return;
      connect.party.state = state;
      syncParty();
    });
    es.onerror = () => { connect.connected = false; connect.emit('status', false); };
  };
  open();
  for (const ev of ['track', 'state', 'volume', 'mode', 'queue', 'rate', 'seek']) player.on(ev, () => report());
  player.on('state', (playing, buffering) => {
    if (follower && playing && !buffering) follower.blocked = false;
  });
  setInterval(syncParty, 400);
  // While playing, refresh the position now and then (more often when hosting a party).
  setInterval(() => {
    const hosting = connect.party?.hostClient === clientId;
    if ((hosting || player.local.playing) && Date.now() - lastSent >= (hosting ? 2000 : 10000)) report(true);
  }, 1000);
}

/** Shuffle helper for playing a list on a remote device. */
export const shuffledIds = (tracks, start) => {
  const first = tracks[start] || tracks[0];
  return [first, ...shuffleArray(tracks.filter((t) => t !== first))].map((t) => t.id);
};

