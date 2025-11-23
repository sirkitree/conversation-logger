<#
.SYNOPSIS
    Install Conversation Logger skill for Claude Code on Windows

.DESCRIPTION
    Creates required directories and copies the conversation-logger skill
    to the appropriate location for Claude Code to use.

.PARAMETER SkillsPath
    Custom path for skills installation (default: %USERPROFILE%\.claude\skills)

.PARAMETER LogsPath
    Custom path for conversation logs (default: %USERPROFILE%\.claude\conversation-logs)

.EXAMPLE
    .\Install-ConversationLogger.ps1

.EXAMPLE
    .\Install-ConversationLogger.ps1 -SkillsPath "D:\MySkills" -LogsPath "D:\MyLogs"
#>

param(
    [Parameter()]
    [string]$SkillsPath = "$env:USERPROFILE\.claude\skills",

    [Parameter()]
    [string]$LogsPath = "$env:USERPROFILE\.claude\conversation-logs"
)

Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
Write-Host " Conversation Logger Installer" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""

# Get the directory where this script is located
$SOURCE_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$DEST_DIR = Join-Path $SkillsPath "conversation-logger"

Write-Host "Source: $SOURCE_DIR"
Write-Host "Destination: $DEST_DIR"
Write-Host "Logs: $LogsPath"
Write-Host ""

# Step 1: Create skills directory
Write-Host "[1/4] Creating skills directory..." -ForegroundColor Yellow
if (-not (Test-Path $SkillsPath)) {
    New-Item -ItemType Directory -Force -Path $SkillsPath | Out-Null
    Write-Host "  Created: $SkillsPath" -ForegroundColor Green
} else {
    Write-Host "  Already exists: $SkillsPath" -ForegroundColor Gray
}

# Step 2: Create logs directory
Write-Host "[2/4] Creating logs directory..." -ForegroundColor Yellow
if (-not (Test-Path $LogsPath)) {
    New-Item -ItemType Directory -Force -Path $LogsPath | Out-Null
    Write-Host "  Created: $LogsPath" -ForegroundColor Green
} else {
    Write-Host "  Already exists: $LogsPath" -ForegroundColor Gray
}

# Step 3: Copy skill files
Write-Host "[3/4] Copying skill files..." -ForegroundColor Yellow

# Remove existing installation if present
if (Test-Path $DEST_DIR) {
    Write-Host "  Removing existing installation..." -ForegroundColor Gray
    Remove-Item -Recurse -Force $DEST_DIR
}

# Create destination directory
New-Item -ItemType Directory -Force -Path $DEST_DIR | Out-Null

# Copy all files
$filesToCopy = @(
    "SKILL.md",
    "README.md",
    "README-WINDOWS.md",
    "LICENSE",
    ".gitignore"
)

foreach ($file in $filesToCopy) {
    $sourcePath = Join-Path $SOURCE_DIR $file
    if (Test-Path $sourcePath) {
        Copy-Item $sourcePath $DEST_DIR
        Write-Host "  Copied: $file" -ForegroundColor Green
    }
}

# Copy scripts directory
$scriptsSource = Join-Path $SOURCE_DIR "scripts"
$scriptsDest = Join-Path $DEST_DIR "scripts"

if (Test-Path $scriptsSource) {
    New-Item -ItemType Directory -Force -Path $scriptsDest | Out-Null
    Copy-Item "$scriptsSource\*" $scriptsDest -Recurse
    Write-Host "  Copied: scripts\" -ForegroundColor Green
}

# Step 4: Verify installation
Write-Host "[4/4] Verifying installation..." -ForegroundColor Yellow

$requiredFiles = @(
    "SKILL.md",
    "scripts\Save-Conversation.ps1",
    "scripts\Search-Conversations.ps1",
    "scripts\parse-conversation.py"
)

$allPresent = $true
foreach ($file in $requiredFiles) {
    $path = Join-Path $DEST_DIR $file
    if (Test-Path $path) {
        Write-Host "  [OK] $file" -ForegroundColor Green
    } else {
        Write-Host "  [MISSING] $file" -ForegroundColor Red
        $allPresent = $false
    }
}

# Check Python
Write-Host ""
Write-Host "Checking Python..." -ForegroundColor Yellow
$pythonCmd = $null
if (Get-Command python3 -ErrorAction SilentlyContinue) {
    $pythonCmd = "python3"
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    $pythonCmd = "python"
}

if ($pythonCmd) {
    $version = & $pythonCmd --version 2>&1
    Write-Host "  [OK] $version" -ForegroundColor Green
} else {
    Write-Host "  [WARNING] Python not found - markdown conversion will be disabled" -ForegroundColor Yellow
    Write-Host "  Install from: https://www.python.org/downloads/" -ForegroundColor Gray
}

# Summary
Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
if ($allPresent) {
    Write-Host " Installation Complete!" -ForegroundColor Green
} else {
    Write-Host " Installation Incomplete" -ForegroundColor Yellow
}
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Usage:" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Save a conversation:" -ForegroundColor White
Write-Host "    & `"$DEST_DIR\scripts\Save-Conversation.ps1`" -TranscriptPath <path>" -ForegroundColor Gray
Write-Host ""
Write-Host "  Search conversations:" -ForegroundColor White
Write-Host "    & `"$DEST_DIR\scripts\Search-Conversations.ps1`" -SearchTerm `"keyword`"" -ForegroundColor Gray
Write-Host "    & `"$DEST_DIR\scripts\Search-Conversations.ps1`" -List" -ForegroundColor Gray
Write-Host ""
Write-Host "  Logs saved to:" -ForegroundColor White
Write-Host "    $LogsPath" -ForegroundColor Gray
Write-Host ""

# Optional: Add to PowerShell profile
Write-Host "Optional: Add shortcuts to your PowerShell profile" -ForegroundColor Cyan
Write-Host "  Run: notepad `$PROFILE" -ForegroundColor Gray
Write-Host "  See README-WINDOWS.md for profile functions" -ForegroundColor Gray
Write-Host ""
