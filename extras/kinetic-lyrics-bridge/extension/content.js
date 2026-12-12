(() => {
  window.addEventListener("message", (ev) => {
    if (ev.source !== window || !ev.data || ev.data.__klBridge !== true) return;
    try {
      if (ev.data.type === "STATE") {
        chrome.runtime.sendMessage({ type: "KL_YTM_STATE", payload: ev.data.payload });
      } else if (ev.data.type === "CLEAR") {
        chrome.runtime.sendMessage({ type: "KL_YTM_CLEAR" });
      }
    } catch (_) {}
  });
})();
