const cards = document.getElementById("cards");
const status = document.getElementById("status");
const refreshButton = document.getElementById("refresh");

const ORDER = ["chatgpt", "claude", "gemini"];

function render(usage) {
  const providers = usage?.providers || {};
  cards.replaceChildren(...ORDER.map((id) => renderCard(providers[id], id)));

  if (usage?.checkedAt) {
    const checked = new Date(usage.checkedAt);
    status.textContent = `Updated ${checked.toLocaleTimeString([], { hour: "numeric", minute: "2-digit" })}`;
  } else {
    status.textContent = "Click Refresh to collect your current allowances.";
  }
}

function renderCard(provider, id) {
  const article = document.createElement("article");
  article.className = "card";

  const label = provider?.label || ({ chatgpt: "ChatGPT / Codex", claude: "Claude", gemini: "Gemini Pro" }[id]);
  if (!provider?.ok) {
    article.innerHTML = `<div class="card-top"><h2 class="provider"></h2><span>Unavailable</span></div><p class="error"></p>`;
    article.querySelector(".provider").textContent = label;
    article.querySelector(".error").textContent = provider?.error || "Not checked yet";
    return article;
  }

  if (provider.remaining < 20) article.classList.add("low");
  article.innerHTML = `
    <div class="card-top">
      <h2 class="provider"></h2>
      <span class="remaining"></span>
    </div>
    <div class="track" role="progressbar" aria-valuemin="0" aria-valuemax="100"><div class="fill"></div></div>
    <div class="card-meta"><span class="used"></span><span class="reset"></span></div>
    <div class="secondary"></div>
  `;
  article.querySelector(".provider").textContent = label;
  article.querySelector(".remaining").textContent = `${provider.remaining}% left`;
  article.querySelector(".track").setAttribute("aria-valuenow", String(provider.remaining));
  article.querySelector(".fill").style.width = `${provider.remaining}%`;
  article.querySelector(".used").textContent = `${provider.used}% used`;
  article.querySelector(".reset").textContent = provider.reset ? `Resets ${provider.reset}` : "Reset time unavailable";

  const secondary = article.querySelector(".secondary");
  if (provider.secondary) {
    secondary.textContent = `${provider.secondary.label}: ${provider.secondary.remaining}% left`;
  } else if (provider.currentSession) {
    secondary.textContent = `Current session: ${provider.currentSession.remaining}% left`;
  } else {
    secondary.remove();
  }

  return article;
}

async function loadStored() {
  const { subscriptionUsage } = await chrome.storage.local.get("subscriptionUsage");
  render(subscriptionUsage);
}

async function refresh() {
  refreshButton.disabled = true;
  status.textContent = "Checking signed-in usage pages…";
  try {
    const response = await chrome.runtime.sendMessage({ type: "refresh" });
    if (!response?.ok) throw new Error(response?.error || "Refresh failed");
    render(response.usage);
  } catch (error) {
    status.textContent = `Refresh failed: ${error.message}`;
  } finally {
    refreshButton.disabled = false;
  }
}

refreshButton.addEventListener("click", refresh);
void loadStored();
