# AI Subscription Allowance

A tiny Windows dashboard that shows how much weekly usage remains for
ChatGPT/Codex, Claude, and Gemini.

![AI Subscription Allowance preview](docs/widget-preview.svg)

## Download

**[Download the latest Windows ZIP](https://github.com/Yeahguuy/ai-subscription-allowance/releases/latest/download/AI-Subscription-Allowance-Windows.zip)**

No API keys are needed. The app reads the percentages already shown on your
signed-in provider usage pages.

## What it shows

- Remaining ChatGPT/Codex usage
- Remaining Claude usage
- Remaining Gemini usage
- A live countdown until each allowance resets

The compact dark dashboard refreshes every 15 minutes while Chrome is running.

## Beginner setup

1. Download the ZIP using the link above.
2. Right-click the ZIP, choose **Extract All**, and put it somewhere permanent,
   such as your Documents folder. Do not delete or move the extracted folder
   after setup.
3. Open the extracted folder, open `windows`, and double-click `INSTALL.cmd`.
4. Open Chrome and enter `chrome://extensions` in the address bar.
5. Turn on **Developer mode** in the upper-right corner.
6. Click **Load unpacked** and select the extracted `extension` folder.
7. Pin **AI Subscription Allowance** from Chrome's Extensions menu.
8. Make sure you are signed into ChatGPT, Claude, and Gemini in Chrome.
9. Click the extension and choose **Refresh**.

Double-click **AI Allowance Dashboard** on your Windows desktop whenever you
want to see the compact dashboard.

For screenshots, troubleshooting, and removal instructions, read the
**[complete installation guide](INSTALL.md)**.

## Privacy

The project:

- Sends no AI prompts and makes no paid API calls.
- Does not request or store API keys, passwords, cookies, or conversations.
- Stores only percentages, reset text, timestamps, and errors locally.
- Sends those readings only to `127.0.0.1:4011` on the same computer.
- Includes no analytics or tracking.

See [PRIVACY.md](PRIVACY.md) and [SECURITY.md](SECURITY.md) for details.

## Important limitations

This is an unofficial community project. It is not affiliated with OpenAI,
Anthropic, or Google. Provider interfaces can change, which may temporarily
break a reading until the page parser is updated.

Windows and Google Chrome are currently required.

## Creator

Created by [Fullsent.com](https://fullsent.com).

Licensed under the [MIT License](LICENSE).
