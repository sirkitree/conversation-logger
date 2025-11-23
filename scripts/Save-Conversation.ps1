<#
.SYNOPSIS
    Save conversation transcript to logs directory

.DESCRIPTION
    Copies JSONL transcript to conversation logs, converts to markdown,
    and creates session metadata.

.PARAMETER TranscriptPath
    Path to the JSONL transcript file

.PARAMETER SessionId
    Optional session identifier (default: "unknown")

.EXAMPLE
    .\Save-Conversation.ps1 -TranscriptPath "C:\path\to\transcript.jsonl"

.EXAMPLE
    .\Save-Conversation.ps1 -TranscriptPath "C:\path\to\transcript.jsonl" -SessionId "my-session"
#>

param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$TranscriptPath,

    [Parameter(Mandatory=$false, Position=1)]
    [string]$SessionId = "unknown"
)

# Configuration
$LOG_DIR = Join-Path $env:USERPROFILE ".claude\conversation-logs"

# Create logs directory if it doesn't exist
if (-not (Test-Path $LOG_DIR)) {
    New-Item -ItemType Directory -Force -Path $LOG_DIR | Out-Null
    Write-Host "Created logs directory: $LOG_DIR"
}

# Check if transcript exists
if (-not (Test-Path $TranscriptPath)) {
    Write-Error "Transcript file not found: $TranscriptPath"
    exit 1
}

# Generate timestamp
$TIMESTAMP = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"

# Define output paths
$jsonlOutput = Join-Path $LOG_DIR "conversation_$TIMESTAMP.jsonl"
$mdOutput = Join-Path $LOG_DIR "conversation_$TIMESTAMP.md"
$metaOutput = Join-Path $LOG_DIR "session_$TIMESTAMP.json"
$latestFile = Join-Path $LOG_DIR "latest.txt"

# Copy the transcript
Copy-Item $TranscriptPath $jsonlOutput
Write-Host "Copied transcript to: $jsonlOutput"

# Save session metadata
$metadata = @{
    session_id = $SessionId
    timestamp = $TIMESTAMP
    date = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    transcript_path = $TranscriptPath
} | ConvertTo-Json

Set-Content -Path $metaOutput -Value $metadata
Write-Host "Created metadata: $metaOutput"

# Parse to markdown using Python
$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$PARSER_PATH = Join-Path $SCRIPT_DIR "parse-conversation.py"

# Check for Python
$pythonCmd = $null
if (Get-Command python3 -ErrorAction SilentlyContinue) {
    $pythonCmd = "python3"
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    $pythonCmd = "python"
}

if ($pythonCmd -and (Test-Path $PARSER_PATH)) {
    try {
        & $pythonCmd $PARSER_PATH $jsonlOutput $mdOutput $SessionId 2>$null

        if (Test-Path $mdOutput) {
            Write-Host "Created markdown: $mdOutput"

            # Update latest pointer
            Set-Content -Path $latestFile -Value "conversation_$TIMESTAMP"

            Write-Host ""
            Write-Host "Conversation saved successfully!" -ForegroundColor Green
            Write-Host "  - JSONL: $jsonlOutput"
            Write-Host "  - Markdown: $mdOutput"
            Write-Host "  - Metadata: $metaOutput"
        } else {
            Write-Warning "Failed to create markdown file"
        }
    } catch {
        Write-Warning "Failed to parse conversation to markdown: $_"
    }
} else {
    if (-not $pythonCmd) {
        Write-Warning "Python not found. Install Python to enable markdown conversion."
    }
    if (-not (Test-Path $PARSER_PATH)) {
        Write-Warning "Parser script not found: $PARSER_PATH"
    }
    Write-Host ""
    Write-Host "Conversation saved (JSONL only): $jsonlOutput" -ForegroundColor Yellow
}

exit 0
