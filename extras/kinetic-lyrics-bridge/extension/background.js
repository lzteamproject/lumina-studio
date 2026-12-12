const BRIDGE_BASE = "http://127.0.0.1:38372";
let inflight = false;
let pendingPayload = null;
let offlineUntil = 0;

async function postJson(path, data) {
  const now = Date.now();
  if (now < offlineUntil) return false;
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 800);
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
    // Bridge offline: back off 5 seconds so we never spam local TCP sockets
    offlineUntil = Date.now() + 5000;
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
