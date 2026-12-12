const BRIDGE_BASE = "http://127.0.0.1:38372";
let inflight = false;
let pendingPayload = null;
let offlineUntil = 0;

// Built-in standalone synced-lyrics cache (works 100% without Better Lyrics!)
const lrcCache = new Map();
const lrcFetching = new Set();

async function fetchStandaloneLrc(trackKey, title, artist, duration) {
  if (!title || lrcCache.has(trackKey) || lrcFetching.has(trackKey)) return;
  lrcFetching.add(trackKey);
  try {
    const cleanT = String(title).replace(/\s*[\(\[][^)\]]*(official|video|audio|lyrics|visualizer|hd|4k)[^)\]]*[\)\]]/gi, "").trim();
    const cleanA = String(artist || "").replace(/\s*-\s*Topic$/i, "").trim();
    const u = new URL("https://lrclib.net/api/search");
    u.searchParams.set("track_name", cleanT);
    if (cleanA) u.searchParams.set("artist_name", cleanA);
    const res = await fetch(u.toString(), { headers: { "Accept": "application/json" } });
    if (res.ok) {
      const arr = await res.json();
      if (Array.isArray(arr) && arr.length) {
        const withSync = arr.filter((x) => x && x.syncedLyrics && x.syncedLyrics.length > 30);
        let best = withSync[0] || null;
        if (withSync.length > 1 && duration > 0) {
          best = withSync.sort((a, b) => Math.abs((a.duration || 0) - duration) - Math.abs((b.duration || 0) - duration))[0];
        }
        if (best && best.syncedLyrics) {
          lrcCache.set(trackKey, best.syncedLyrics);
          if (lrcCache.size > 80) {
            const firstKey = lrcCache.keys().next().value;
            lrcCache.delete(firstKey);
          }
          return;
        }
      }
    }
    lrcCache.set(trackKey, "");
  } catch (_) {
  } finally {
    lrcFetching.delete(trackKey);
  }
}

async function postJson(path, data) {
  const now = Date.now();
  if (now < offlineUntil) return false;
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 900);
  try {
    const res = await fetch(BRIDGE_BASE + path, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(data || {}),
      signal: ctrl.signal
    });
    if (res.ok) {
      offlineUntil = 0;
      return true;
    }
  } catch (_) {
    // Retry quickly (2s) so as soon as KineticLyricsBridge.exe is up, connection is instant!
    offlineUntil = Date.now() + 2000;
  } finally {
    clearTimeout(timer);
  }
  return false;
}

async function flushState() {
  if (inflight || !pendingPayload) return;
  if (Date.now() < offlineUntil) {
    pendingPayload = null;
    return;
  }
  inflight = true;
  const payload = pendingPayload;
  pendingPayload = null;

  const trackKey = payload.videoId || `${payload.title}|${payload.artist}`;
  if (!payload.liveLrc && trackKey) {
    const cached = lrcCache.get(trackKey);
    if (cached) {
      payload.liveLrc = cached;
      payload.liveSource = "pulselyrics-lrclib";
    } else {
      fetchStandaloneLrc(trackKey, payload.title, payload.artist, payload.duration || 0);
    }
  }

  const ok = await postJson("/state", payload);
  inflight = false;
  if (ok && pendingPayload) flushState();
}

chrome.runtime.onMessage.addListener((msg) => {
  if (!msg || typeof msg !== "object") return;
  if (msg.type === "KL_YTM_STATE" && msg.payload) {
    pendingPayload = msg.payload;
    flushState();
  } else if (msg.type === "KL_YTM_CLEAR") {
    pendingPayload = null;
    postJson("/clear", {});
  }
});
