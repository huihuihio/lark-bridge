# Lark Bridge Skill Installer
# Run: powershell -ExecutionPolicy Bypass -File install.ps1

$skillDir = "$env:USERPROFILE\.claude\skills\lark-bridge"
$sourceDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "Installing lark-bridge skill..." -ForegroundColor Cyan

# Create skills dir if needed
New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.claude\skills" | Out-Null

# Remove existing if any
if (Test-Path $skillDir) {
    Remove-Item $skillDir -Recurse -Force
}

# Copy skill
Copy-Item $sourceDir $skillDir -Recurse -Force
Write-Host "✓ Skill installed to $skillDir" -ForegroundColor Green
Write-Host ""
Write-Host "Usage: Just say 'setup Feishu bot' or 'install lark-channel-bridge' in Claude Code." -ForegroundColor Yellow
Write-Host "       Claude will ask which drive to install to (default: D)." -ForegroundColor Yellow
