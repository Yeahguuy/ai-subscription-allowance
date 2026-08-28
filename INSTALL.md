# Installation guide for Windows beginners

This guide assumes you have Windows and Google Chrome. You do not need to know
how to code, and you do not need any API keys.

## 1. Download and extract the app

1. Open the [latest release page](https://github.com/Yeahguuy/ai-subscription-allowance/releases/latest).
2. Under **Assets**, download `AI-Subscription-Allowance-Windows.zip`.
3. Open your Downloads folder.
4. Right-click the ZIP and choose **Extract All**.
5. Choose a permanent location, such as:
   `Documents\AI Subscription Allowance`
6. Click **Extract**.

Keep this extracted folder. Chrome needs it to run the extension.

## 2. Install the Windows dashboard

1. Open the extracted folder.
2. Open the `windows` folder.
3. Double-click `INSTALL.cmd`.
4. A small command window will confirm that installation finished.
5. Press any key to close that window.

This adds an **AI Allowance Dashboard** shortcut to your desktop and starts the
small background tray process. It will start automatically when you sign into
Windows.

If Windows asks whether you want to run the file, verify that the file came
from this GitHub repository before continuing.

## 3. Load the Chrome extension

Chrome requires this one manual step for extensions that are not in the Chrome
Web Store.

1. Open Google Chrome.
2. Enter `chrome://extensions` in the address bar and press Enter.
3. Turn on **Developer mode** in the upper-right corner.
4. Click **Load unpacked**.
5. Select the `extension` folder inside the extracted download.
6. Confirm that **AI Subscription Allowance** appears and is turned on.

Chrome may display a notice about developer-mode extensions. That is expected
for an extension loaded directly from source code.

## 4. Pin the Chrome button

1. Click Chrome's puzzle-piece Extensions button.
2. Find **AI Subscription Allowance**.
3. Click its pin icon.

The small badge displays the lowest remaining allowance.

## 5. Sign in and get the first reading

Sign into these services in Chrome using your normal browser sessions:

- [ChatGPT](https://chatgpt.com/)
- [Claude](https://claude.ai/)
- [Gemini](https://gemini.google.com/)
- [GitHub](https://github.com/) (for Copilot, which works on the free plan too)

Then click the **AI Subscription Allowance** Chrome button and click
**Refresh**. The check can take up to a minute because the providers are checked
one at a time.

The extension may briefly open background tabs. It closes tabs that it created
after reading the displayed usage information.

## 6. Open the desktop dashboard

Double-click **AI Allowance Dashboard** on your Windows desktop.

The window shows each remaining percentage and a countdown to its reset. Drag
the `AI // ALLOWANCE` header to move it. Click the `x` to hide it. Double-click
the desktop shortcut to bring it back.

## Troubleshooting

### A provider says unavailable

Open that provider in Chrome, confirm that you are signed in, open its usage
page once, and click **Refresh** again.

### The desktop dashboard does not open

Run `windows\INSTALL.cmd` again. It safely recreates the startup and desktop
shortcuts.

### The percentages stopped updating

Confirm that Chrome is running and that the extension is enabled at
`chrome://extensions`.

### Chrome removed the extension after I moved the folder

Extract the ZIP again to a permanent location, then repeat the **Load unpacked**
steps using the new `extension` folder.

## Updating

Download the newest release ZIP and extract it to a new permanent folder. On
`chrome://extensions`, click the reload button on the extension card or remove
the old copy and load the new `extension` folder. Then run the new
`windows\INSTALL.cmd`.

## Uninstalling

1. Open `chrome://extensions` and remove **AI Subscription Allowance**.
2. Open the extracted `windows` folder.
3. Double-click `UNINSTALL.cmd`.
4. If the current tray process remains, right-click its icon and choose
   **Exit**, or sign out of Windows.
5. Delete the extracted folder if you no longer want the source files.

Need help? Open an issue on the
[GitHub repository](https://github.com/Yeahguuy/ai-subscription-allowance/issues).
