// ==UserScript==
// @name         Kinetic Lyrics — YouTube Music & Better Lyrics Bridge
// @namespace    https://betterlyrics.org/
// @version      1.0.0
// @description  Envia em tempo real o tempo exato, videoId, capa, legendas do YouTube e letras do Better Lyrics para o Kinetic Lyrics (Wallpaper Engine).
// @match        https://music.youtube.com/*
// @grant        GM_xmlhttpRequest
// @grant        unsafeWindow
// @connect      127.0.0.1
// @run-at       document-idle
// ==/UserScript==

(() => {
  const BRIDGE_BASE = "http://127.0.0.1:38372";
  const MUSIC_NOTES = "♪𝅘𝅥𝅮𝅘𝅥𝅯𝅘𝅥𝅰𝅘𝅥𝅱𝅘𝅥𝅲";
  const win = typeof unsafeWindow !== "undefined" ? unsafeWindow : window;

  let lastBlyrics = null;
  let lastSentAt = 0;
  let lastVideoId = "";
  let cachedCaptionsVid = "";
  let cachedCaptionsLrc = "";
  let attemptedCaptionsVid = "";
  let cachedDomVid = "";
  let cachedDomLrc = "";
  let lastDomCheckAt = 0;
  let lastWasPlaying = false;
  let lastIdleKey = "";
  let lastIdleSentAt = 0;
  let offlineUntil = 0;
  let inflight = false;

  const fmtT = (t) => {
    const sTot = Math.max(0, Number(t) || 0);
    const m = Math.floor(sTot / 60);
    const s = (sTot - m * 60).toFixed(2).padStart(5, "0");
    return `${String(m).padStart(2, "0")}:${s}`;
  };

  function postBridge(path, payload) {
    if (inflight || Date.now() < offlineUntil) return;
    inflight = true;
    try {
      GM_xmlhttpRequest({
        method: "POST",
        url: BRIDGE_BASE + path,
        headers: { "Content-Type": "application/json" },
        data: JSON.stringify(payload || {}),
        timeout: 800,
        onload: () => { inflight = false; offlineUntil = 0; },
        onerror: () => { inflight = false; offlineUntil = Date.now() + 5000; },
        ontimeout: () => { inflight = false; offlineUntil = Date.now() + 5000; }
      });
    } catch (_) { inflight = false; }
  }

  function isAdPlaying() {
    const bar = document.querySelector("ytmusic-player-bar");
    return !!(bar && bar.hasAttribute("is-advertisement"));
  }

  function getMediaSessionInfo() {
    const ms = navigator.mediaSession && navigator.mediaSession.metadata;
    let artwork = "";
    if (ms && Array.isArray(ms.artwork) && ms.artwork.length) {
      let best = ms.artwork[ms.artwork.length - 1];
      let bestW = 0;
      for (const a of ms.artwork) {
        const w = parseInt(String(a.sizes || "0").split("x")[0], 10) || 0;
        if (w >= bestW && a.src) { bestW = w; best = a; }
      }
      artwork = (best && best.src) || "";
    }
    if (!artwork) {
      const img = document.querySelector("ytmusic-player-bar img.image");
      if (img && img.src && !img.src.startsWith("data:")) artwork = img.src;
    }
    return {
      title: (ms && ms.title) || "",
      artist: (ms && ms.artist) || "",
      album: (ms && ms.album) || "",
      thumbnail: artwork
    };
  }

  async function fetchYtCaptions(videoId, audioTrackData) {
    if (!videoId || videoId === attemptedCaptionsVid) return;
    const tracks = audioTrackData && Array.isArray(audioTrackData.captionTracks) ? audioTrackData.captionTracks : [];
    if (!tracks.length) return;
    attemptedCaptionsVid = videoId;
    const manual = tracks.filter((t) => {
      const name = String(t.displayName || t.name || "");
      return t.url && t.kind !== "asr" && !/auto-generated|gerad/i.test(name);
    });
    if (!manual.length) return;
    try {
      const asr = tracks.find((t) => t.kind === "asr" || /auto-generated/i.test(String(t.displayName || "")));
      const lang = asr ? asr.languageCode : null;
      const picked = (lang && manual.find((t) => t.languageCode === lang || String(t.languageCode || "").startsWith(lang))) || manual[0];
      const u = new URL(picked.url);
      u.searchParams.set("fmt", "json3");
      const res = await fetch(u.toString());
      if (!res.ok) return;
      const data = await res.json();
      if (!data || !Array.isArray(data.events)) return;
      const lines = [];
      for (const ev of data.events) {
        if (!ev || !Array.isArray(ev.segs) || ev.tStartMs == null) continue;
        let text = ev.segs.map((s) => s.utf8 || "").join("").replace(/\s+/g, " ").trim();
        for (const ch of MUSIC_NOTES) {
          while (text.startsWith(ch)) text = text.slice(1).trim();
          while (text.endsWith(ch)) text = text.slice(0, -1).trim();
        }
        if (text) lines.push(`[${fmtT(ev.tStartMs / 1000)}]${text}`);
      }
      if (lines.length >= 3) {
        cachedCaptionsVid = videoId;
        cachedCaptionsLrc = lines.join("\n");
        sendSnapshot(true);
      }
    } catch (_) {}
  }

  function readBetterLyricsDom(videoId) {
    if (!videoId) return "";
    if (cachedDomVid === videoId && cachedDomLrc) return cachedDomLrc;
    const now = Date.now();
    if (now - lastDomCheckAt < 1500) return "";
    lastDomCheckAt = now;
    try {
      const nodes = document.querySelectorAll(".blyrics--line[data-time]");
      if (!nodes || nodes.length < 3) return "";
      const out = [];
      for (const line of nodes) {
        const lt = parseFloat(line.getAttribute("data-time"));
        if (!isFinite(lt)) continue;
        const wordEls = line.querySelectorAll(".blyrics--word[data-time], span[data-time]");
        if (wordEls.length) {
          const ws = [];
          for (const w of wordEls) {
            const wt = parseFloat(w.getAttribute("data-time"));
            const txt = (w.textContent || "").replace(/\s+/g, " ").trim();
            if (isFinite(wt) && txt) ws.push(`<${fmtT(wt)}>${txt}`);
          }
          if (ws.length) { out.push(`[${fmtT(lt)}]${ws.join(" ")}`); continue; }
        }
        const txt = (line.textContent || "").replace(/\s+/g, " ").trim();
        if (txt) out.push(`[${fmtT(lt)}]${txt}`);
      }
      if (out.length >= 3) {
        cachedDomVid = videoId;
        cachedDomLrc = out.join("\n");
        return cachedDomLrc;
      }
    } catch (_) {}
    return "";
  }

  function collectState() {
    if (isAdPlaying()) return null;
    const player = win.document.getElementById("movie_player");
    const video = (player && player.querySelector("video")) || document.querySelector("video");
    const ms = getMediaSessionInfo();

    let videoId = "", title = "", artist = "", duration = 0, currentTime = 0, playing = false, playbackRate = 1, audioTrackData = null;

    if (lastBlyrics && Date.now() - lastBlyrics._at < 3000) {
      videoId = lastBlyrics.videoId || "";
      title = lastBlyrics.song || "";
      artist = lastBlyrics.artist || "";
      duration = Number(lastBlyrics.duration) || 0;
      audioTrackData = lastBlyrics.audioTrackData || null;
      playbackRate = Number(lastBlyrics.playbackRate) || 1;
      playing = !!lastBlyrics.playing;
      currentTime = Number(lastBlyrics.currentTime) || 0;
    }

    if (player && typeof player.getVideoData === "function") {
      try {
        const vd = player.getVideoData();
        if (vd) {
          if (vd.video_id) videoId = vd.video_id;
          if (!title && vd.title) title = vd.title;
          if (!artist && vd.author) artist = vd.author;
        }
        if (!duration && typeof player.getDuration === "function") {
          const d = Number(player.getDuration());
          if (isFinite(d) && d > 0) duration = d;
        }
        if (!audioTrackData && typeof player.getAudioTrack === "function") {
          audioTrackData = player.getAudioTrack();
        }
        if (typeof player.getPlayerStateObject === "function") {
          const st = player.getPlayerStateObject();
          if (st) playing = !!(st.isPlaying && !st.isBuffering && !st.isSeeking && !st.isUiSeeking);
        }
        if (typeof player.getCurrentTime === "function") {
          const ct = Number(player.getCurrentTime());
          if (isFinite(ct) && ct >= 0) currentTime = ct;
        }
      } catch (_) {}
    }

    if (video) {
      if (isFinite(video.currentTime) && video.currentTime >= 0) currentTime = video.currentTime;
      if (!duration && isFinite(video.duration) && video.duration > 0) duration = video.duration;
      if (isFinite(video.playbackRate) && video.playbackRate > 0) playbackRate = video.playbackRate;
      if (video.paused || video.ended) playing = false;
    }

    if (!title) title = ms.title;
    if (!artist) artist = ms.artist;
    if (!videoId) {
      try { videoId = new URLSearchParams(location.search).get("v") || ""; } catch (_) {}
    }
    if (!title) return null;

    if (videoId && videoId !== lastVideoId) {
      lastVideoId = videoId;
      cachedDomVid = "";
      cachedDomLrc = "";
      lastDomCheckAt = 0;
      if (audioTrackData) fetchYtCaptions(videoId, audioTrackData);
    } else if (videoId && audioTrackData && attemptedCaptionsVid !== videoId) {
      fetchYtCaptions(videoId, audioTrackData);
    }

    const liveLrc = readBetterLyricsDom(videoId);
    lastWasPlaying = playing;

    return {
      source: "ytmusic",
      videoId,
      title,
      artist,
      album: ms.album || "",
      thumbnail: ms.thumbnail || "",
      currentTime,
      duration,
      playing,
      playbackRate,
      sentAt: Date.now(),
      captionsLrc: cachedCaptionsVid === videoId ? cachedCaptionsLrc : "",
      liveLrc: liveLrc || "",
      liveSource: liveLrc ? "betterlyrics-live" : ""
    };
  }

  function sendSnapshot(force) {
    const now = Date.now();
    if (!force && now - lastSentAt < 320) return;
    const state = collectState();
    if (!state) return;
    if (!force && !state.playing) {
      const k = `${state.videoId}|${state.title}|${Math.round(state.currentTime)}`;
      if (k === lastIdleKey && now - lastIdleSentAt < 2500) return;
      lastIdleKey = k;
      lastIdleSentAt = now;
    }
    lastSentAt = now;
    postBridge("/state", state);
  }

  document.addEventListener("blyrics-send-player-time", (ev) => {
    if (ev && ev.detail) {
      const prevVid = lastBlyrics && lastBlyrics.videoId;
      const prevPlay = lastBlyrics && !!lastBlyrics.playing;
      lastBlyrics = { ...ev.detail, _at: Date.now() };
      const changed = (ev.detail.videoId && ev.detail.videoId !== prevVid) || (!!ev.detail.playing !== prevPlay);
      sendSnapshot(changed);
    }
  });

  window.addEventListener("yt-navigate-finish", () => {
    setTimeout(() => sendSnapshot(true), 40);
  });

  let boundVideo = null;
  function bindVideo() {
    const v = document.querySelector("#movie_player video") || document.querySelector("video");
    if (!v || v === boundVideo) return;
    boundVideo = v;
    for (const ev of ["play", "playing", "pause", "seeked", "ratechange", "loadedmetadata", "loadeddata", "ended"]) {
      v.addEventListener(ev, () => sendSnapshot(true));
    }
  }

  let lastTitleFast = "";
  setInterval(() => {
    bindVideo();
    const t = (navigator.mediaSession && navigator.mediaSession.metadata && navigator.mediaSession.metadata.title) || "";
    const changed = !!(t && t !== lastTitleFast);
    if (changed) lastTitleFast = t;
    sendSnapshot(changed);
  }, 220);

  window.addEventListener("pagehide", () => {
    if (lastWasPlaying) postBridge("/clear", {});
  });
})();
