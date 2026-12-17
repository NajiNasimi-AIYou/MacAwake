# MacAwake

Keep your Mac’s display on while you read, give a presentation, or watch a long-running task. MacAwake uses the built-in macOS `caffeinate -d` command and starts when you sign in. It runs under your account without an administrator password or additional software.

## Get started

1. [Download MacAwake.zip](https://github.com/NajiNasimi-AIYou/MacAwake/releases/latest/download/MacAwake.zip) and unzip it. The ZIP includes the executable script and a short guide.
2. Double-click **Keep Display Awake.command**. In Terminal, type **1** and press Return.
3. When macOS confirms display wake is active, press Return and close Terminal.

Open the same file again to manage the login item.

| Choice | Action |
| --- | --- |
| **1** | Turn on now and at every login |
| **2** | Check whether macOS is keeping the display awake for this login item |
| **3** | Stop and remove the login item. Confirm with **Y** and Return |
| **Q** | Quit without changes |

Deleting the download leaves the login item in place. Use option **3** to uninstall.

## What changes

MacAwake installs one file at `~/Library/LaunchAgents/local.keep-display-awake.plist`. It runs on AC power and battery, so it can shorten battery life. Closing the lid, low battery, or putting the Mac to sleep manually can still turn off the display.

MacAwake leaves password, screen saver, and device management settings unchanged. Your Mac can still lock. Lock it manually before leaving it unattended. Use the script only where permitted.

## Terminal

You can [review the source](./Keep%20Display%20Awake.command) or run any of these commands from the folder containing the script.

```sh
/bin/zsh -f "Keep Display Awake.command" install
/bin/zsh -f "Keep Display Awake.command" status
/bin/zsh -f "Keep Display Awake.command" uninstall
```

The status check succeeds only when macOS reports that this login item is actively preventing idle display sleep. Other apps can independently keep the display awake.
