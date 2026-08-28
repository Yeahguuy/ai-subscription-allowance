const REFRESH_ALARM = "refresh-subscription-usage";
const REFRESH_MINUTES = 15;
const TRAY_ENDPOINT = "http://127.0.0.1:4011/usage";
const HISTORY_LIMIT = 24;

let providerCache = null;

async function loadProviders() {
  if (providerCache) return providerCache;
  const response = await fetch(chrome.runtime.getURL("providers.json"));
  const registry = await response.json();
  providerCache = (registry.providers || []).filter((provider) => provider.enabled !== false);
  return providerCache;
}

chrome.runtime.onInstalled.addListener(() => {
  chrome.alarms.create(REFRESH_ALARM, { periodInMinutes: REFRESH_MINUTES });
  void refreshAll();
});

chrome.runtime.onStartup.addListener(() => {
  chrome.alarms.create(REFRESH_ALARM, { periodInMinutes: REFRESH_MINUTES });
  void refreshAll();
});

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === REFRESH_ALARM) void refreshAll();
});

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.type !== "refresh") return false;
  refreshAll()
    .then((usage) => sendResponse({ ok: true, usage }))
    .catch((error) => sendResponse({ ok: false, error: String(error?.message || error) }));
  return true;
});

async function refreshAll() {
  const providers = await loadProviders();
  const stored = await chrome.storage.local.get(["subscriptionUsage", "usageHistory"]);
  const previous = stored.subscriptionUsage || {};
  const history = stored.usageHistory || {};

  const next = {
    checkedAt: new Date().toISOString(),
    order: providers.map((provider) => provider.id),
    providers: { ...(previous.providers || {}) },
  };

  for (const provider of providers) {
    const reading = await collectProvider(provider);
    reading.burn = updateHistory(history, provider.id, reading);
    next.providers[provider.id] = reading;
    await chrome.storage.local.set({ subscriptionUsage: next, usageHistory: history });
    await publishToTray(next);
  }

  await updateBadge(next);
  await publishToTray(next);
  return next;
}

// Keeps a short rolling series of used-percentages per provider and fits a slope
// through it, so the widget can say "~35m left at this pace". Percent only, no
// prompt or conversation data is ever stored.
function updateHistory(history, providerId, reading) {
  const series = history[providerId] || [];
  if (!reading.ok || !Number.isFinite(reading.used)) {
    history[providerId] = series;
    return null;
  }

  const now = Date.now();
  const last = series[series.length - 1];

  // A reset (usage dropped) invalidates the old slope, so start the series over.
  if (last && reading.used < last.used - 1) {
    history[providerId] = [{ t: now, used: reading.used }];
    return null;
  }

  series.push({ t: now, used: reading.used });
  while (series.length > HISTORY_LIMIT) series.shift();
  history[providerId] = series;

  if (series.length < 3) return null;

  const spanMinutes = (series[series.length - 1].t - series[0].t) / 60000;
  if (spanMinutes < 10) return null;

  const slope = fitSlopePerMinute(series);
  if (!Number.isFinite(slope) || slope <= 0.005) return null;

  const minutesToFull = (100 - reading.used) / slope;
  if (!Number.isFinite(minutesToFull) || minutesToFull < 0) return null;

  return {
    perHour: Math.round(slope * 60 * 10) / 10,
    minutesToFull: Math.round(minutesToFull),
    samples: series.length,
  };
}

function fitSlopePerMinute(series) {
  const originT = series[0].t;
  const points = series.map((point) => ({ x: (point.t - originT) / 60000, y: point.used }));
  const n = points.length;
  const meanX = points.reduce((sum, p) => sum + p.x, 0) / n;
  const meanY = points.reduce((sum, p) => sum + p.y, 0) / n;
  let numerator = 0;
  let denominator = 0;
  for (const p of points) {
    numerator += (p.x - meanX) * (p.y - meanY);
    denominator += (p.x - meanX) ** 2;
  }
  return denominator === 0 ? NaN : numerator / denominator;
}

async function publishToTray(usage) {
  try {
    await fetch(TRAY_ENDPOINT, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(usage),
    });
  } catch {
    // The optional Windows tray companion may not be running.
  }
}

async function collectProvider(provider) {
  let tab;
  let created = false;

  try {
    const existing = await chrome.tabs.query({ url: provider.urlPattern });
    tab = existing.find((candidate) => candidate.url === provider.url || candidate.pendingUrl === provider.url);

    if (!tab || tab.url !== provider.url) {
      tab = await chrome.tabs.create({ url: provider.url, active: false });
      created = true;
    } else {
      await chrome.tabs.reload(tab.id);
    }

    await waitForTab(tab.id, 20000);
    await delay(1800);

    let result;
    for (let attempt = 0; attempt < 12; attempt += 1) {
      [{ result }] = await chrome.scripting.executeScript({
        target: { tabId: tab.id },
        func: readUsagePage,
        args: [provider],
      });
      if (result?.ok || result?.limited) break;
      await delay(1000);
    }

    if (!result?.ok && !result?.limited) throw new Error(result?.error || provider.hint || "Usage percentage was not found");

    return { ...result, label: provider.label, checkedAt: new Date().toISOString() };
  } catch (error) {
    return {
      ok: false,
      label: provider.label,
      error: String(error?.message || error),
      checkedAt: new Date().toISOString(),
    };
  } finally {
    if (created && tab?.id) {
      try {
        await chrome.tabs.remove(tab.id);
      } catch {
        // The user may have closed the temporary tab first.
      }
    }
  }
}

function waitForTab(tabId, timeoutMs) {
  return new Promise((resolve, reject) => {
    let finished = false;
    const timeout = setTimeout(() => finish(new Error("Usage page timed out")), timeoutMs);

    function finish(error) {
      if (finished) return;
      finished = true;
      clearTimeout(timeout);
      chrome.tabs.onUpdated.removeListener(onUpdated);
      if (error) reject(error);
      else resolve();
    }

    function onUpdated(updatedTabId, changeInfo) {
      if (updatedTabId === tabId && changeInfo.status === "complete") finish();
    }

    chrome.tabs.onUpdated.addListener(onUpdated);
    chrome.tabs.get(tabId).then((current) => {
      if (current.status === "complete") finish();
    }).catch(finish);
  });
}

function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function updateBadge(usage) {
  const values = Object.values(usage.providers || {})
    .filter((provider) => provider?.ok && Number.isFinite(provider.remaining))
    .map((provider) => provider.remaining);
  const limited = Object.values(usage.providers || {}).some((provider) => provider?.limited);
  const lowest = values.length ? Math.min(...values) : null;
  const text = limited && (lowest === null || lowest > 0) ? "!" : lowest === null ? "?" : String(Math.round(lowest));
  await chrome.action.setBadgeText({ text });
  await chrome.action.setBadgeBackgroundColor({
    color: limited || (lowest !== null && lowest < 20) ? "#b42318" : "#315c49",
  });
}

// Runs inside the provider's own usage page. Reads only rendered text.
function readUsagePage(provider) {
  const accessibleLabels = Array.from(
    document.querySelectorAll?.("[aria-label], [title], button, [role='button']") || [],
  )
    .flatMap((element) => [
      element.getAttribute("aria-label"),
      element.getAttribute("title"),
      element.innerText,
      element.textContent,
    ])
    .filter(Boolean);
  const lines = [document.body?.innerText || "", ...accessibleLabels]
    .flatMap((value) => value.split(/\r?\n/))
    .map((line) => line.trim())
    .filter(Boolean);

  function findAnchor(spec) {
    if (!spec?.anchor) return -1;
    if (spec.match === "regex") {
      const pattern = new RegExp(spec.anchor, "i");
      return lines.findIndex((line) => pattern.test(line));
    }
    return lines.findIndex((line) => line.toLowerCase() === spec.anchor.toLowerCase());
  }

  function readBlock(spec) {
    const index = findAnchor(spec);
    if (index < 0) return null;
    const block = lines.slice(index, index + (spec.span || 10));
    const percentageLine = block.find((line) => /\b\d+(?:\.\d+)?%\s+(?:used|remaining|left)\b/i.test(line));
    if (!percentageLine) return null;
    const resetLine = block.find((line) => /\b(?:resets|reset)\b/i.test(line));
    const amount = Number(percentageLine.match(/\d+(?:\.\d+)?/)[0]);
    const remaining = /remaining|left/i.test(percentageLine) ? amount : 100 - amount;
    const resetMatch = resetLine?.match(/\b(?:resets|reset)\s+(.+)$/i);
    return {
      remaining: Math.max(0, Math.min(100, remaining)),
      used: Math.max(0, Math.min(100, 100 - remaining)),
      reset: resetMatch ? resetMatch[1] : null,
    };
  }

  const haystack = lines.join(" \n ").toLowerCase();

  if (/sign in|log in/i.test(lines.slice(0, 60).join(" ")) && lines.length < 100) {
    return { ok: false, error: "Sign in required" };
  }

  const primary = readBlock(provider.primary);
  if (primary) {
    const session = provider.session ? readBlock(provider.session) : null;
    const secondaryBlock = provider.secondary ? readBlock(provider.secondary) : null;
    return {
      ok: true,
      ...primary,
      currentSession: session,
      secondary: secondaryBlock ? { label: provider.secondary.label || "Secondary", ...secondaryBlock } : null,
    };
  }

  // No percentage anywhere. Free plans generally publish none, so fall back to
  // asking one question: are you cut off right now? This checks for a known
  // limit notice in the page text and reads nothing else.
  const banner = (provider.limitBanner || []).find((phrase) => haystack.includes(phrase.toLowerCase()));
  if (banner) {
    const resetLine = lines.find((line) => /\b(?:resets|reset|try again|available again)\b/i.test(line));
    return { ok: false, limited: true, reset: resetLine || null, note: "Limit reached" };
  }

  return { ok: false, error: provider.hint || "Usage percentage was not found" };
}
