---
name: lark-bridge
description: One-command setup of Feishu/Lark bot bridge to Claude Code. Auto-detects/installs Node.js, Claude CLI, lark-channel-bridge to a non-C drive, guides QR code scan, and configures auto-start on boot with hidden windows. Use when user wants to chat with Claude via Feishu/Lark, set up a Feishu bot, or integrate Claude with Lark.
---

# Lark Channel Bridge — One-Click Setup

Automates the complete setup of `lark-channel-bridge` to connect Feishu/Lark with Claude Code.
After setup, user chats with Claude via Feishu bot — private chat or group @bot.

## Prerequisites Check

Before starting, verify:
1. **Feishu/Lark account** — user needs the Feishu/Lark mobile app for QR code scan
2. **Admin rights on Windows** — needed for scheduled task (auto-start)

## Step 1: Detect Node.js & Install

```bash
where.exe node 2>$null || where.exe "$env:USERPROFILE\scoop\shims\node.exe" 2>$null
```

If Node.js not found:
1. Ask user which **non-C drive** to install to (check available: `Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -gt 10GB }`)
2. Download latest LTS from https://nodejs.org/dist/index.json → find latest `lts` version → download `node-v{VERSION}-win-x64.zip`
3. Extract to `<DRIVE>:\Tools\nodejs`
4. Add to user PATH permanently: `[Environment]::SetEnvironmentVariable("PATH", "$currentPath;<DRIVE>:\Tools\nodejs", "User")`

## Step 2: Install Claude Code CLI

```bash
$env:PATH = "<DRIVE>:\Tools\nodejs;$env:PATH"
npm install -g @anthropic-ai/claude-code
```

Then add `claude.exe` bin directory to PATH:
```powershell
$binDir = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin"
[Environment]::SetEnvironmentVariable("PATH", "$currentPath;$binDir", "User")
```

**Why:** `spawn('claude')` on Windows needs to find `claude.exe` directly (not `.cmd` wrapper) because `child_process.spawn` without `shell: true` can't resolve `.cmd` files.

## Step 3: Install lark-channel-bridge Globally

```bash
$env:PATH = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;$env:PATH"
npm install -g lark-channel-bridge
```

> ⚠️ Must be global install, NOT `npx`. `start` command hardcodes the binary path in the scheduled task; npx cache gets GC'd and the task breaks.

## Step 4: Initial App Creation (QR Code)

Run the `run` command first to create the Feishu app:

```bash
$env:PATH = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;$env:PATH"
lark-channel-bridge run
```

This will:
1. Print a QR code and a browser link
2. User scans with Feishu app (or opens browser link)
3. Creates a PersonalAgent app automatically
4. Saves config to `~/.lark-channel/config.json`

Tell the user: "Scan the QR code with Feishu App, or open the browser link. QR code expires in 60 minutes."

After success, show App ID and remind user this process runs in foreground — closing terminal kills it. We'll fix this with `start` next.

## Step 5: Fix windowsHide (Windows Only)

The bridge uses `spawn(this.binary, ...)` without `windowsHide: true`, so each Claude invocation opens a visible console window. Patch the bridge code:

In `<DRIVE>:\Tools\nodejs\node_modules\lark-channel-bridge\dist\cli.js`:

1. Find: `const child = spawn(this.binary, ["--version"], { stdio: "ignore" });`
   Replace with: `const child = spawn(this.binary, ["--version"], { stdio: "ignore", windowsHide: true });`

2. Find: `const child = spawn(this.binary, args, {\n      cwd: opts.cwd,\n      env: { ...process.env, LARK_CHANNEL: "1" },\n      stdio: ["ignore", "pipe", "pipe"]\n    });`
   Replace with same but add `windowsHide: true` after `stdio` line.

## Step 6: Create Detached Launcher Scripts

### VBS Launcher (`~/.lark-channel/daemon-launcher.vbs`):

```vbscript
Set WshShell = CreateObject("WScript.Shell")
Set WshEnv = WshShell.Environment("PROCESS")
WshEnv("NODE_OPTIONS") = "--require C:\Users\<USER>\.lark-channel\hide-windows.js"
WshEnv("PATH") = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;" & WshEnv("PATH")
WshShell.Run """<DRIVE>:\Tools\nodejs\node.exe"" ""<DRIVE>:\Tools\nodejs\node_modules\lark-channel-bridge\bin\lark-channel-bridge.mjs"" run >> ""C:\Users\<USER>\.lark-channel\logs\daemon-stdout.log"" 2>> ""C:\Users\<USER>\.lark-channel\logs\daemon-stderr.log""", 0, False
```

The `0` means window hidden. The VBS exits immediately, leaving node as an orphan process — completely detached from any window.

### CMD Launcher (`~/.lark-channel/daemon-launcher.cmd`):

```batch
@echo off
wscript.exe //B "C:\Users\<USER>\.lark-channel\daemon-launcher.vbs"
```

## Step 7: Handle PowerShell Execution Policy

On many Windows systems, `.ps1` execution is blocked. Use `.cmd` wrappers to bypass:

```powershell
# Use .cmd instead of bare command
& "<DRIVE>:\Tools\nodejs\lark-channel-bridge.cmd" start
```

Optionally offer: `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser`

## Step 8: Start the Service

Launch via **elevated** PowerShell (required for Task Scheduler registration):

```powershell
$script = @'
$env:PATH = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;$env:PATH"
& "<DRIVE>:\Tools\nodejs\lark-channel-bridge.cmd" start
'@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
Start-Process powershell -Verb RunAs -ArgumentList "-NoExit", "-EncodedCommand", $encoded
```

The `start` command:
- Registers scheduled task `LarkChannelBridge.Bot` (ONLOGON trigger)
- Creates `~/.lark-channel/daemon-launcher.cmd` (overwrite with our VBS version after)
- Starts the daemon immediately

**After `start` completes:**
1. Replace `daemon-launcher.cmd` with our version (from Step 6) that calls VBS
2. The bot should now be connected — test by sending a message in Feishu

## Step 9: Verify

Check everything is working:
```powershell
# Daemon should be running
Get-Process node -ErrorAction SilentlyContinue

# Scheduled task should exist
Get-ScheduledTask -TaskName "LarkChannelBridge.Bot"

# Bot should show as connected
Get-Content ~\.lark-channel\logs\daemon-stdout.log -Tail 5
```

Tell the user:
- **Now:** Bot is online. Send a message in Feishu to test.
- **After reboot:** Daemon auto-starts on login. Nothing to do.
- **All PowerShell windows can be closed** — daemon is detached.

## Post-Setup: Group Chat

To use bot in groups:
1. Add the Feishu app to the group (群设置 → 添加机器人)
2. In that group, send: `@bot /invite group`
3. Now anyone in the group can `@bot` to chat

## Troubleshooting

| Symptom | Likely Cause | Fix |
|---------|-------------|-----|
| "未找到 claude CLI" | `claude.exe` bin dir not in daemon PATH | Check daemon-launcher.vbs PATH includes `claude-code\bin` |
| Bot not responding | Daemon died | Run `Start-ScheduledTask -TaskName "LarkChannelBridge.Bot"` |
| Console windows popping up | windowsHide patch not applied | Re-check Step 5 edits in cli.js |
| "Access is denied" on start | Not running as admin | Must use elevated PowerShell for `start` |
| Bot connects but no reply | Claude CLI not logged in | Run `claude` once to check login status |
| Daemon dies after closing window | Old CMD launcher (not VBS) | Ensure daemon-launcher.cmd calls the VBS version |

## Key Files After Setup

| File | Purpose |
|------|---------|
| `~/.lark-channel/config.json` | App credentials |
| `~/.lark-channel/daemon-launcher.cmd` | Task Scheduler entry point → calls VBS |
| `~/.lark-channel/daemon-launcher.vbs` | Detached node launcher (hidden) |
| `~/.lark-channel/logs/daemon-stdout.log` | Bot activity log |
| `~/.lark-channel/logs/daemon-stderr.log` | Error log |
| `<DRIVE>:\Tools\nodejs\node_modules\lark-channel-bridge\dist\cli.js` | Bridge code (patched) |
