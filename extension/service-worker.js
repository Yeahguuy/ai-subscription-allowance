const REFRESH_ALARM = "refresh-subscription-usage";
const REFRESH_MINUTES = 15;
const TRAY_ENDPOINT = "http://127.0.0.1:4011/usage";

const PROVIDERS = [
  {
    id: "chatgpt",
    label: "ChatGPT / Codex",
    url: "https://chatgpt.com/?no_universal_links=1#settings/Usage",
    urlPattern: "https://chatgpt.com/*",
  },
  {
    id: "claude",
    label: "Claude",
    url: "https://claude.ai/new#settings/usage",
    urlPattern: "https://claude.ai/*",
  },
  {
    id: "gemini",
    label: "Gemini Pro",
    url: "https://gemini.google.com/usage",
    urlPattern: "https://gemini.google.com/*",
  },
];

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
  const previous = (await chrome.storage.local.get("subscriptionUsage")).subscriptionUsage || {};
  const next = { ...previous, checkedAt: new Date().toISOString(), providers: { ...(previous.providers || {}) } };

  for (const provider of PROVIDERS) {
    next.providers[provider.id] = await collectProvider(provider);
    await chrome.storage.local.set({ subscriptionUsage: next });
    await publishToTray(next);
  }

  await updateBadge(next);
  await publishToTray(next);
  return next;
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

    if (!tab) {
      tab = await chrome.tabs.create({ url: provider.url, active: false });
      created = true;
    } else if (tab.url !== provider.url) {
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
        args: [provider.id],
      });
      if (result?.ok) break;
      await delay(1000);
    }

    if (!result?.ok) throw new Error(result?.error || "Usage percentage was not found");

    return {
      ...result,
      label: provider.label,
      checkedAt: new Date().toISOString(),
    };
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
  const lowest = values.length ? Math.min(...values) : null;
  await chrome.action.setBadgeText({ text: lowest === null ? "?" : String(Math.round(lowest)) });
  await chrome.action.setBadgeBackgroundColor({ color: lowest !== null && lowest < 20 ? "#b42318" : "#315c49" });
}

function readUsagePage(providerId) {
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

  function findLine(label) {
    return lines.findIndex((line) => line.toLowerCase() === label.toLowerCase());
  }

  function readBlock(label, span = 10) {
    const index = findLine(label);
    return readBlockAt(index, span);
  }

  function readMatchingBlock(labelPattern, span = 10) {
    const index = lines.findIndex((line) => labelPattern.test(line));
    return readBlockAt(index, span);
  }

  function readBlockAt(index, span) {
    if (index < 0) return null;
    const block = lines.slice(index, index + span);
    const percentageLine = block.find((line) => /\b\d+(?:\.\d+)?%\s+(?:used|remaining)\b/i.test(line));
    const resetLine = block.find((line) => /\b(?:resets|reset)\b/i.test(line));
    if (!percentageLine) return null;
    const amount = Number(percentageLine.match(/\d+(?:\.\d+)?/)[0]);
    const remaining = /remaining/i.test(percentageLine) ? amount : 100 - amount;
    const resetMatch = resetLine?.match(/\b(?:resets|reset)\s+(.+)$/i);
    return {
      remaining: Math.max(0, Math.min(100, remaining)),
      used: Math.max(0, Math.min(100, 100 - remaining)),
      reset: resetMatch ? resetMatch[1] : null,
    };
  }

  if (/sign in|log in/i.test(lines.slice(0, 60).join(" ")) && lines.length < 100) {
    return { ok: false, error: "Sign in required" };
  }

  if (providerId === "chatgpt") {
    const weekly = readMatchingBlock(/\bWeekly(?: usage)? limit\b/i, 8);
    return weekly ? { ok: true, ...weekly } : { ok: false, error: "Open ChatGPT Settings > Usage once, then refresh" };
  }

  if (providerId === "claude") {
    const weekly = readBlock("All models", 7);
    const currentSession = readBlock("Current session", 7);
    const fable = readBlock("Fable", 7);
    return weekly
      ? { ok: true, ...weekly, currentSession, secondary: fable ? { label: "Fable", ...fable } : null }
      : { ok: false, error: "Open Claude Settings > Usage once, then refresh" };
  }

  if (providerId === "gemini") {
    const weekly = readBlock("Weekly limit", 7);
    const currentSession = readBlock("Current usage", 7);
    return weekly
      ? { ok: true, ...weekly, currentSession }
      : { ok: false, error: "Open Gemini Settings > Usage limits once, then refresh" };
  }

  return { ok: false, error: "Unknown provider" };
}
