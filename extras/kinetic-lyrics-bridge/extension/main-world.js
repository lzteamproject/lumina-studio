(() => {
  if (window.__klYtmBridgeLoaded) return;
  window.__klYtmBridgeLoaded = true;

  const MUSIC_NOTES = "♪𝅘𝅥𝅮𝅘𝅥𝅯𝅘𝅥𝅰𝅘𝅥𝅱𝅘𝅥𝅲";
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

  const fmtT = (t) => {
    const sTot = Math.max(0, Number(t) || 0);
    const m = Math.floor(sTot / 60);
    const s = (sTot - m * 60).toFixed(2).padStart(5, "0");
    return `${String(m).padStart(2, "0")}:${s}`;
  };

  function postBridge(type, payload) {
    window.postMessage({ __klBridge: true, type, payload }, "*");
  }

  function isAdPlaying() {
    const bar = document.querySelector("ytmusic-player-bar");
    if (bar && bar.hasAttribute("is-advertisement")) return true;
    const player = document.getElementById("movie_player");
    return !!(player && player.classList && player.classList.contains("ad-showing"));
  }

  function getDomTrackFallback() {
    let title = "";
    let artist = "";
    let album = "";
    let artwork = "";
    try {
      const tEl = document.querySelector("ytmusic-player-bar yt-formatted-string.title");
      if (tEl && tEl.textContent) title = tEl.textContent.trim();
      const byEl = document.querySelector("ytmusic-player-bar .byline");
      if (byEl && byEl.textContent) {
        const parts = byEl.textContent.split("•").map((x) => x.trim()).filter(Boolean);
        if (parts[0]) artist = parts[0];
        if (parts[1]) album = parts[1];
      }
      const img = document.querySelector("ytmusic-player-bar img.image, ytmusic-player-bar #img");
      if (img && img.src && !img.src.startsWith("data:")) {
        artwork = img.src.replace(/=w\d+-h\d+[^&?]*/g, "=w544-h544");
      }
    } catch (_) {}
    return { title, artist, album, thumbnail: artwork };
  }

  function getMediaSessionInfo() {
    const ms = navigator.mediaSession && navigator.mediaSession.metadata;
    const dom = getDomTrackFallback();
    let artwork = "";
    if (ms && Array.isArray(ms.artwork) && ms.artwork.length) {
      let best = ms.artwork[ms.artwork.length - 1];
      let bestW = 0;
      for (const a of ms.artwork) {
        const w = parseInt(String(a.sizes || "0").split("x")[0], 10) || 0;
        if (w >= bestW && a.src) {
          bestW = w;
          best = a;
        }
      }
      artwork = (best && best.src) || "";
    }
    if (!artwork) artwork = dom.thumbnail;
    return {
      title: (ms && ms.title) || dom.title || "",
      artist: (ms && ms.artist) || dom.artist || "",
      album: (ms && ms.album) || dom.album || "",
      thumbnail: artwork
    };
  }

  function getCaptionTracksFromPlayer(player, audioTrackData) {
    if (audioTrackData && Array.isArray(audioTrackData.captionTracks) && audioTrackData.captionTracks.length) {
      return audioTrackData.captionTracks;
    }
    try {
      if (player && typeof player.getPlayerResponse === "function") {
        const pr = player.getPlayerResponse();
        const list = pr && pr.captions && pr.captions.playerCaptionsTracklistRenderer && pr.captions.playerCaptionsTracklistRenderer.captionTracks;
        if (Array.isArray(list) && list.length) return list;
      }
    } catch (_) {}
    return [];
  }

  // Extract YouTube Captions ONCE per videoId (prefers manual captions, falls back to ASR/CC!)
  async function fetchYtCaptions(videoId, tracks) {
    if (!videoId || videoId === attemptedCaptionsVid) return;
    if (!Array.isArray(tracks) || !tracks.length) return;
    attemptedCaptionsVid = videoId;
    const valid = tracks.filter((t) => t && (t.url || t.baseUrl));
    if (!valid.length) return;
    const manual = valid.filter((t) => {
      const name = String((t.name && t.name.simpleText) || t.displayName || t.name || "");
      return t.kind !== "asr" && !/auto-generated|gerad/i.test(name);
    });
    const picked = manual[0] || valid[0];
    const rawUrl = picked.url || picked.baseUrl;
    if (!rawUrl) return;
    try {
      const u = new URL(rawUrl, location.origin);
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

  // Optional bonus capture if Better Lyrics happens to be installed (100% optional!)
  function readOptionalDomLyrics(videoId) {
    if (!videoId) return "";
    if (cachedDomVid === videoId && cachedDomLrc) return cachedDomLrc;
    const now = Date.now();
    if (now - lastDomCheckAt < 1500) return "";
    lastDomCheckAt = now;
    try {
      const nodes = document.querySelectorAll(".blyrics--line[data-time]");
      if (nodes && nodes.length >= 3) {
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
            if (ws.length) {
              out.push(`[${fmtT(lt)}]${ws.join(" ")}`);
              continue;
            }
          }
          const txt = (line.textContent || "").replace(/\s+/g, " ").trim();
          if (txt) out.push(`[${fmtT(lt)}]${txt}`);
        }
        if (out.length >= 3) {
          cachedDomVid = videoId;
          cachedDomLrc = out.join("\n");
          return cachedDomLrc;
        }
      }
    } catch (_) {}
    return "";
  }

  function collectState() {
    if (isAdPlaying()) return null;
    const player = document.getElementById("movie_player");
    const video = (player && player.querySelector("video")) || document.querySelector("video");
    const ms = getMediaSessionInfo();

    let videoId = "";
    let title = "";
    let artist = "";
    let duration = 0;
    let currentTime = 0;
    let playing = false;
    let playbackRate = 1;
    let audioTrackData = null;

    // 1) Direct native HTML5 <video> state (100% standalone — never needs Better Lyrics!)
    if (video) {
      if (isFinite(video.currentTime) && video.currentTime >= 0) currentTime = video.currentTime;
      if (isFinite(video.duration) && video.duration > 0) duration = video.duration;
      if (isFinite(video.playbackRate) && video.playbackRate > 0) playbackRate = video.playbackRate;
      playing = !video.paused && !video.ended && video.readyState >= 2;
    }

    // 2) Native YouTube Music #movie_player API
    if (player && typeof player.getVideoData === "function") {
      try {
        const vd = player.getVideoData();
        if (vd) {
          if (vd.video_id) videoId = vd.video_id;
          if (vd.title) title = vd.title;
          if (vd.author) artist = vd.author;
        }
        if (!duration && typeof player.getDuration === "function") {
          const d = Number(player.getDuration());
          if (isFinite(d) && d > 0) duration = d;
        }
        if (typeof player.getAudioTrack === "function") {
          audioTrackData = player.getAudioTrack();
        }
        if (!video && typeof player.getPlayerState === "function") {
          playing = player.getPlayerState() === 1;
        }
        if (!video && typeof player.getCurrentTime === "function") {
          const ct = Number(player.getCurrentTime());
          if (isFinite(ct) && ct >= 0) currentTime = ct;
        }
      } catch (_) {}
    }

    // 3) Prefer clean MediaSession / player-bar metadata over raw YouTube channel names (e.g. "Artist - Topic")
    if (ms.title) title = ms.title;
    if (ms.artist) artist = ms.artist;

    // 4) Optional bonus override if Better Lyrics event arrived recently (< 2.5s)
    if (lastBlyrics && Date.now() - lastBlyrics._at < 2500) {
      if (!videoId && lastBlyrics.videoId) videoId = lastBlyrics.videoId;
      if (!title && lastBlyrics.song) title = lastBlyrics.song;
      if (!artist && lastBlyrics.artist) artist = lastBlyrics.artist;
      if (!audioTrackData && lastBlyrics.audioTrackData) audioTrackData = lastBlyrics.audioTrackData;
    }

    if (!videoId) {
      try { videoId = new URLSearchParams(location.search).get("v") || ""; } catch (_) {}
    }
    if (!videoId && ms.thumbnail) {
      const m = ms.thumbnail.match(/\/vi(?:_webp)?\/([a-zA-Z0-9_-]{11})\//);
      if (m) videoId = m[1];
    }
    if (!title) return null;

    const capTracks = getCaptionTracksFromPlayer(player, audioTrackData);
    if (videoId && videoId !== lastVideoId) {
      lastVideoId = videoId;
      cachedDomVid = "";
      cachedDomLrc = "";
      lastDomCheckAt = 0;
      if (capTracks.length) fetchYtCaptions(videoId, capTracks);
    } else if (videoId && capTracks.length && attemptedCaptionsVid !== videoId) {
      fetchYtCaptions(videoId, capTracks);
    }

    const liveLrc = readOptionalDomLyrics(videoId);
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
      liveSource: liveLrc ? "ytm-dom" : ""
    };
  }

  function sendSnapshot(force) {
    const now = Date.now();
    if (!force && now - lastSentAt < 260) return;
    const state = collectState();
    if (!state) return;
    if (!force && !state.playing) {
      const k = `${state.videoId}|${state.title}|${Math.round(state.currentTime)}`;
      if (k === lastIdleKey && now - lastIdleSentAt < 2500) return;
      lastIdleKey = k;
      lastIdleSentAt = now;
    }
    lastSentAt = now;
    postBridge("STATE", state);
  }

  document.addEventListener("blyrics-send-player-time", (ev) => {
    if (ev && ev.detail) {
      lastBlyrics = { ...ev.detail, _at: Date.now() };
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

  let lastTrackKeyFast = "";
  setInterval(() => {
    bindVideo();
    const ms = getMediaSessionInfo();
    const tk = `${ms.title}|${ms.artist}`;
    const changed = !!(ms.title && tk !== lastTrackKeyFast);
    if (changed) lastTrackKeyFast = tk;
    sendSnapshot(changed);
  }, 220);

  window.addEventListener("pagehide", () => {
    if (lastWasPlaying) postBridge("CLEAR", {});
  });
})();
