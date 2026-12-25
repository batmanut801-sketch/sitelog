/* SiteLog popup.
 * Asks the content script for the list on the current page, shows counts and entries,
 * lets the user clear the list, and exports it as a .txt file.
 */
(function () {
  "use strict";

  var SL = globalThis.SiteLog;
  var extApi = typeof browser !== "undefined" ? browser : chrome;

  var KIND_LABELS = { ad: "Ads", tracker: "Trackers", redirect: "Redirects" };
  var KIND_ORDER = ["ad", "tracker", "redirect"];

  var el = {
    host: document.getElementById("page-host"),
    pageLabel: document.getElementById("page-label"),
    countAd: document.getElementById("count-ad"),
    countTracker: document.getElementById("count-tracker"),
    countRedirect: document.getElementById("count-redirect"),
    countTotal: document.getElementById("count-total"),
    clear: document.getElementById("clear"),
    exportBtn: document.getElementById("export"),
    rescan: document.getElementById("rescan"),
    status: document.getElementById("status"),
    list: document.getElementById("list"),
    empty: document.getElementById("empty"),
    emptyTitle: document.getElementById("empty-title"),
    emptyText: document.getElementById("empty-text")
  };

  var state = null;
  var tab = null;
  var statusTimer = 0;

  function setStatus(text, sticky) {
    el.status.textContent = text || "";
    if (statusTimer) {
      clearTimeout(statusTimer);
      statusTimer = 0;
    }
    if (text && !sticky) {
      statusTimer = setTimeout(function () {
        el.status.textContent = "";
      }, 7000);
    }
  }

  function getActiveTab() {
    return new Promise(function (resolve) {
      try {
        extApi.tabs.query({ active: true, currentWindow: true }, function (tabs) {
          void extApi.runtime.lastError;
          resolve(tabs && tabs.length ? tabs[0] : null);
        });
      } catch (e) {
        resolve(null);
      }
    });
  }

  function sendToTab(tabId, message) {
    return new Promise(function (resolve) {
      var done = false;
      var timer = setTimeout(function () {
        if (!done) {
          done = true;
          resolve(null);
        }
      }, 3000);
      try {
        extApi.tabs.sendMessage(tabId, message, function (response) {
          if (done) return;
          done = true;
          clearTimeout(timer);
          if (extApi.runtime.lastError) {
            resolve(null);
            return;
          }
          resolve(response || null);
        });
      } catch (e) {
        if (!done) {
          done = true;
          clearTimeout(timer);
          resolve(null);
        }
      }
    });
  }

  function showUnavailable(title, text) {
    state = null;
    el.countAd.textContent = "0";
    el.countTracker.textContent = "0";
    el.countRedirect.textContent = "0";
    el.countTotal.textContent = "0";
    el.clear.disabled = true;
    el.exportBtn.disabled = true;
    el.list.textContent = "";
    el.empty.hidden = false;
    el.emptyTitle.textContent = title;
    el.emptyText.textContent = text;
  }

  function makeEntryElement(entry) {
    var article = document.createElement("article");
    article.className = "entry";

    var badge = document.createElement("span");
    badge.className = "badge " + entry.kind;
    badge.textContent = entry.kind;

    var body = document.createElement("div");
    body.className = "entry-body";

    var url = document.createElement("div");
    url.className = "url";
    url.textContent = entry.url;

    var dest = document.createElement("div");
    dest.className = "dest";
    var isAppLink = entry.kind === "redirect" && entry.destination === entry.url;
    var label = isAppLink ? "Opens app link " : (entry.kind === "redirect" ? "Goes to " : "Domain ");
    dest.appendChild(document.createTextNode(label));
    var strong = document.createElement("strong");
    if (isAppLink) {
      var scheme = entry.url.split("://")[0];
      strong.textContent = scheme + "://";
    } else {
      strong.textContent = entry.destination || "-";
    }
    dest.appendChild(strong);

    body.appendChild(url);
    body.appendChild(dest);
    article.appendChild(badge);
    article.appendChild(body);
    return article;
  }

  function render() {
    if (!state) return;
    var counts = SL.countEntries(state.entries);
    el.countAd.textContent = String(counts.ad);
    el.countTracker.textContent = String(counts.tracker);
    el.countRedirect.textContent = String(counts.redirect);
    el.countTotal.textContent = String(counts.total);

    var page = state.page || {};
    el.host.textContent = page.host || "Current page";
    el.pageLabel.textContent = page.url || "";

    el.clear.disabled = counts.total === 0;
    el.exportBtn.disabled = counts.total === 0;

    el.list.textContent = "";
    if (counts.total === 0) {
      el.empty.hidden = false;
      el.emptyTitle.textContent = "No entries on this page";
      el.emptyText.textContent = "SiteLog found no ad or tracker requests and no redirect links here. Reload the page, then tap Scan again. Some pages keep their ads inside other frames that Safari does not show to extensions.";
      return;
    }

    el.empty.hidden = true;
    for (var i = 0; i < KIND_ORDER.length; i++) {
      var kind = KIND_ORDER[i];
      var group = [];
      for (var j = 0; j < state.entries.length; j++) {
        if (state.entries[j] && state.entries[j].kind === kind) group.push(state.entries[j]);
      }
      if (!group.length) continue;

      var title = document.createElement("h2");
      title.className = "group-title";
      title.textContent = KIND_LABELS[kind] + " (" + group.length + ")";
      el.list.appendChild(title);

      for (var k = 0; k < group.length; k++) {
        el.list.appendChild(makeEntryElement(group[k]));
      }
    }

    if (state.limit && state.entries.length >= state.limit) {
      var note = document.createElement("p");
      note.className = "group-title";
      note.textContent = "List capped at " + state.limit + " entries for this page";
      el.list.appendChild(note);
    }
  }

  function load() {
    return getActiveTab().then(function (activeTab) {
      tab = activeTab;
      var url = tab && tab.url ? tab.url : "";
      if (!tab || !/^https?:\/\//i.test(url)) {
        el.host.textContent = "No website open";
        showUnavailable("Open a website first", "SiteLog works on normal http and https websites. Open a site in Safari, then tap SiteLog again.");
        return;
      }
      return sendToTab(tab.id, { type: "getState" }).then(function (response) {
        if (!response || !response.ok) {
          el.host.textContent = tab.url || "Current page";
          showUnavailable("SiteLog is not on this page yet", "Reload the page in Safari, then open SiteLog again. Pages that were already open before you enabled SiteLog also need a reload.");
          return;
        }
        state = response;
        render();
      });
    });
  }

  function onClear() {
    if (!tab || !state) return;
    sendToTab(tab.id, { type: "clear" }).then(function (response) {
      if (response && response.ok) {
        state = response;
        render();
        setStatus("Cleared this page's list.");
      } else {
        setStatus("Could not clear this page. Reload the page and try again.", true);
      }
    });
  }

  function downloadText(text, filename) {
    try {
      var blob = new Blob([text], { type: "text/plain;charset=utf-8" });
      var url = URL.createObjectURL(blob);
      var link = document.createElement("a");
      link.href = url;
      link.download = filename;
      link.rel = "noopener";
      link.style.display = "none";
      document.body.appendChild(link);
      link.click();
      setTimeout(function () {
        try {
          document.body.removeChild(link);
          URL.revokeObjectURL(url);
        } catch (e) {}
      }, 4000);
      return true;
    } catch (e) {
      return false;
    }
  }

  function onExport() {
    if (!state || !state.entries || !state.entries.length) {
      setStatus("Nothing to export yet.");
      return;
    }
    var page = state.page || {};
    var text = SL.formatTxt(page, state.entries, new Date());
    var filename = SL.exportFilename(page.host || "page", new Date());
    var count = state.entries.length;

    // Keep a copy in the app's shared storage through the native handler.
    try {
      extApi.runtime.sendNativeMessage("com.frankie.sitelog", { action: "export", filename: filename, text: text }, function () {
        void extApi.runtime.lastError;
      });
    } catch (e) {}

    // iOS share sheet with the text file: "Save to Files" is one of the choices.
    var file = null;
    try {
      file = new File([text], filename, { type: "text/plain" });
    } catch (e) {
      file = null;
    }
    if (file && navigator.share && navigator.canShare && navigator.canShare({ files: [file] })) {
      navigator.share({ files: [file], title: filename }).then(function () {
        setStatus("Shared " + filename + " (" + count + " entries). Pick Save to Files to keep it.");
      }).catch(function (error) {
        if (error && error.name === "AbortError") {
          setStatus("Export cancelled. Tap Export .txt to try again.");
          return;
        }
        var ok = downloadText(text, filename);
        setStatus(ok ? "Saved " + filename + " (" + count + " entries). If no file appeared, open the SiteLog app and tap Export .txt." : "Could not open the share sheet. Open the SiteLog app and tap Export .txt.", true);
      });
      return;
    }

    // Fallback when the share sheet with files is not available.
    var ok = downloadText(text, filename);
    setStatus(ok
      ? "Saved " + filename + " (" + count + " entries). If no file appeared, open the SiteLog app and tap Export .txt."
      : "Could not open the share sheet. Open the SiteLog app and tap Export .txt.", true);
  }

  el.clear.addEventListener("click", onClear);
  el.exportBtn.addEventListener("click", onExport);
  el.rescan.addEventListener("click", function () {
    setStatus("Scanning...");
    load().then(function () {
      setStatus("");
    });
  });

  load().then(function () {
    if (!state && !el.status.textContent) setStatus("");
  }).catch(function () {
    showUnavailable("Could not scan this page", "Reload the page in Safari, then open SiteLog again.");
  });
})();
