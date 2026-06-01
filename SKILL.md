---
name: lark-bridge
description: One-command setup of Feishu/Lark bot bridge to Claude Code. Auto-detects platform (Windows/macOS), installs dependencies, guides QR code scan, and configures auto-start on boot. Use when user wants to chat with Claude via Feishu/Lark, set up a Feishu bot, or integrate Claude with Lark.
---

# Lark Channel Bridge — One-Click Setup

Automates the complete setup of `lark-channel-bridge` to connect Feishu/Lark with Claude Code.
After setup, user chats with Claude via Feishu bot — private chat or group @bot.

## Phase 0: Detect Platform

First, detect the platform:

```bash
# Windows: $env:OS = "Windows_NT", macOS: `uname` = "Darwin"
uname -s 2>/dev/null || echo "Windows"
```

Set `$PLATFORM = "macos"` or `$PLATFORM = "windows"`. All subsequent steps branch on this.

---

## Phase 1: Node.js ≥ 20

### macOS

```bash
# Check
which node && node --version

# Install if missing
brew install node
# Or via nvm: nvm install 22 && nvm use 22
```

No special path handling needed — brew puts everything in `/usr/local` or `/opt/homebrew`.

### Windows

```bash
where.exe node 2>$null
```

If missing:
1. Ask user which **non-C drive** to install to (check: `Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -gt 10GB }`)
2. Fetch latest LTS from `https://nodejs.org/dist/index.json` → extract version → download `node-v{VERSION}-win-x64.zip`
3. Extract to `<DRIVE>:\Tools\nodejs`
4. Add to PATH: `[Environment]::SetEnvironmentVariable("PATH", "$currentPath;<DRIVE>:\Tools\nodejs", "User")`

---

## Phase 2: Claude Code CLI

### macOS

```bash
npm install -g @anthropic-ai/claude-code
claude --version
```

### Windows

```bash
$env:PATH = "<DRIVE>:\Tools\nodejs;$env:PATH"
npm install -g @anthropic-ai/claude-code
```

Then add `claude.exe` bin dir to PATH (needed for `spawn('claude')` to find `.exe` directly):
```powershell
$binDir = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin"
[Environment]::SetEnvironmentVariable("PATH", "$currentPath;$binDir", "User")
```

---

## Phase 3: lark-channel-bridge (Global Install)

**Must use global install, not npx.** The `start` command hardcodes the binary path; npx cache gets GC'd.

### macOS

```bash
npm install -g lark-channel-bridge
```

### Windows

```bash
$env:PATH = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;$env:PATH"
npm install -g lark-channel-bridge
```

---

## Phase 4: Create Feishu App (QR Code Scan)

```bash
lark-channel-bridge run
```

This prints a QR code + browser link. User scans with Feishu app.
- Creates a PersonalAgent app automatically
- Saves config to `~/.lark-channel/config.json`
- QR code valid ~60 minutes

**Tell the user:** "Scan the QR code with Feishu App, or open the browser link."

After success, note the App ID. This process runs in foreground — closing terminal kills it. We fix that with `start` next.

---

## Phase 5: Start as Background Service

### macOS (launchd)

The `start` command auto-registers a launchd user agent at `~/Library/LaunchAgents/ai.lark-channel-bridge.bot.plist`.
It auto-starts on login and respawns on crash.

```bash
lark-channel-bridge start
```

Done. Nothing else needed.

### Windows (Task Scheduler + detached process)

The `start` command registers a Task Scheduler task `LarkChannelBridge.Bot`. But it needs fixes for hidden operation:

**5a. windowsHide patch** — Prevents Claude CLI from opening visible console windows each time it processes a message.

In `<DRIVE>:\Tools\nodejs\node_modules\lark-channel-bridge\dist\cli.js`, add `windowsHide: true` to two spawn calls:

1. Line ~1180: `const child = spawn(this.binary, ["--version"], { stdio: "ignore" });`
   → `{ stdio: "ignore", windowsHide: true }`

2. Line ~1199: `spawn(this.binary, args, { cwd: ..., env: ..., stdio: [...] })`
   → add `windowsHide: true` inside the options object

**5b. VBS detached launcher** — Write `~/.lark-channel/daemon-launcher.vbs`:

```vbscript
Set WshShell = CreateObject("WScript.Shell")
Set WshEnv = WshShell.Environment("PROCESS")
WshEnv("PATH") = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;" & WshEnv("PATH")
WshShell.Run """<DRIVE>:\Tools\nodejs\node.exe"" ""<DRIVE>:\Tools\nodejs\node_modules\lark-channel-bridge\bin\lark-channel-bridge.mjs"" run >> ""%USERPROFILE%\.lark-channel\logs\daemon-stdout.log"" 2>> ""%USERPROFILE%\.lark-channel\logs\daemon-stderr.log""", 0, False
```

(The `0` means hidden window. VBS exits immediately, node becomes detached orphan.)

**5c. CMD entry point** — Write `~/.lark-channel/daemon-launcher.cmd`:

```batch
@echo off
wscript.exe //B "%USERPROFILE%\.lark-channel\daemon-launcher.vbs"
```

**5d. Handle PowerShell execution policy** — On many Windows systems `.ps1` is blocked. Use `.cmd` wrappers:

```powershell
& "<DRIVE>:\Tools\nodejs\lark-channel-bridge.cmd" start
```

**5e. Launch `start` via elevated PowerShell** (required for Task Scheduler):

```powershell
$script = @'
$env:PATH = "<DRIVE>:\Tools\nodejs\node_modules\@anthropic-ai\claude-code\bin;<DRIVE>:\Tools\nodejs;$env:PATH"
& "<DRIVE>:\Tools\nodejs\lark-channel-bridge.cmd" start
'@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($script))
Start-Process powershell -Verb RunAs -ArgumentList "-NoExit", "-EncodedCommand", $encoded
```

**5f. After `start` completes**, replace `daemon-launcher.cmd` with the VBS-calling version from 5c. The `start` command overwrites it, so always re-apply after `start`.

---

## Phase 6: Verify

### macOS

```bash
pgrep -f lark-channel-bridge
tail -5 ~/.lark-channel/logs/daemon-stdout.log
```

### Windows

```powershell
Get-Process node
Get-ScheduledTask -TaskName "LarkChannelBridge.Bot"
Get-Content ~\.lark-channel\logs\daemon-stdout.log -Tail 5
```

Bot should show: `已连接 bot: <name> (cli_xxx) agent: Claude Code`

---

## Phase 7: Post-Setup

Tell the user:
- **Now:** Bot is online. Send a message in Feishu to test.
- **After reboot:** Auto-starts on login. Nothing to do.
- **All terminal windows can be closed** — daemon is detached.

### Group Chat

1. Add the Feishu app to the group
2. In that group, send: `@bot /invite group`

---

## Troubleshooting

### macOS

| Symptom | Fix |
|---------|-----|
| Bot not responding | `launchctl kickstart gui/$UID/ai.lark-channel-bridge.bot` |
| "claude not found" | `which claude` — ensure npm global bin in PATH |
| Daemon keeps dying | `tail -50 ~/.lark-channel/logs/daemon-stderr.log` |

### Windows

| Symptom | Fix |
|---------|-----|
| "未找到 claude CLI" | Add `claude-code\bin` to PATH in daemon-launcher.vbs |
| Bot not responding | `Start-ScheduledTask -TaskName "LarkChannelBridge.Bot"` |
| Console windows popping up | windowsHide patch not applied (Phase 5a) |
| Daemon dies after closing window | daemon-launcher.cmd must call VBS version (Phase 5c) |
| "Access is denied" on start | Must use elevated PowerShell (Phase 5e) |
