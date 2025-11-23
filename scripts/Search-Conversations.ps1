<#
.SYNOPSIS
    Search through saved conversation logs

.DESCRIPTION
    Search for terms in conversation history, list all conversations,
    or show recent conversations.

.PARAMETER SearchTerm
    Term to search for in conversations

.PARAMETER List
    List all available conversation logs

.PARAMETER Recent
    Show N most recent conversations (default: 5)

.PARAMETER Context
    Number of lines of context around matches (default: 2)

.EXAMPLE
    .\Search-Conversations.ps1 -SearchTerm "docker"

.EXAMPLE
    .\Search-Conversations.ps1 -List

.EXAMPLE
    .\Search-Conversations.ps1 -Recent 3

.EXAMPLE
    .\Search-Conversations.ps1 -SearchTerm "git commit" -Context 5
#>

param(
    [Parameter(Position=0)]
    [string]$SearchTerm,

    [Parameter()]
    [switch]$List,

    [Parameter()]
    [int]$Recent = 0,

    [Parameter()]
    [int]$Context = 2
)

# Configuration
$LOGS_DIR = Join-Path $env:USERPROFILE ".claude\conversation-logs"

# Check if logs directory exists
if (-not (Test-Path $LOGS_DIR)) {
    Write-Host "No conversation logs found at $LOGS_DIR" -ForegroundColor Yellow
    exit 1
}

# Show usage if no arguments
if (-not $SearchTerm -and -not $List -and $Recent -eq 0) {
    Write-Host @"
Usage: .\Search-Conversations.ps1 [options]

Search through conversation logs in $LOGS_DIR

Options:
  -SearchTerm <term>   Search for a term in conversations
  -List                List all available conversation logs
  -Recent <N>          Show N most recent conversations (default: 5)
  -Context <N>         Lines of context around matches (default: 2)

Examples:
  .\Search-Conversations.ps1 -List
  .\Search-Conversations.ps1 -Recent 3
  .\Search-Conversations.ps1 -SearchTerm "hooks"
  .\Search-Conversations.ps1 -SearchTerm "git commit" -Context 5
"@
    exit 0
}

# List all conversations
if ($List) {
    Write-Host "Available conversation logs:" -ForegroundColor Cyan
    Write-Host ""

    $files = Get-ChildItem -Path $LOGS_DIR -Filter "conversation_*.md" -ErrorAction SilentlyContinue |
             Sort-Object LastWriteTime -Descending

    if ($files.Count -eq 0) {
        Write-Host "  No conversations found." -ForegroundColor Yellow
        exit 0
    }

    foreach ($file in $files) {
        $date = $file.BaseName -replace 'conversation_', '' -replace '_', ' '
        $size = "{0:N1} KB" -f ($file.Length / 1KB)
        Write-Host "  $date ($size)"
    }

    Write-Host ""
    Write-Host "Total: $($files.Count) conversation(s)"
    exit 0
}

# Show recent conversations
if ($Recent -gt 0) {
    Write-Host "Most recent $Recent conversations:" -ForegroundColor Cyan
    Write-Host ""

    $files = Get-ChildItem -Path $LOGS_DIR -Filter "conversation_*.md" -ErrorAction SilentlyContinue |
             Sort-Object LastWriteTime -Descending |
             Select-Object -First $Recent

    if ($files.Count -eq 0) {
        Write-Host "  No conversations found." -ForegroundColor Yellow
        exit 0
    }

    foreach ($file in $files) {
        $date = $file.BaseName -replace 'conversation_', '' -replace '_', ' '
        $lineCount = (Get-Content $file.FullName | Measure-Object -Line).Lines

        Write-Host "=== $date ($lineCount lines) ===" -ForegroundColor Green
        Get-Content $file.FullName -TotalCount 20
        Write-Host ""
        Write-Host "... (use 'Get-Content $($file.FullName)' to see full conversation)" -ForegroundColor Gray
        Write-Host ""
    }
    exit 0
}

# Search for term
if (-not $SearchTerm) {
    Write-Error "No search term provided"
    exit 1
}

Write-Host "Searching for '$SearchTerm' in conversation logs..." -ForegroundColor Cyan
Write-Host ""

$files = Get-ChildItem -Path $LOGS_DIR -Filter "conversation_*.md" -ErrorAction SilentlyContinue
$matchCount = 0
$filesWithMatches = @()

foreach ($file in $files) {
    $content = Get-Content $file.FullName
    $matches = @()

    for ($i = 0; $i -lt $content.Count; $i++) {
        if ($content[$i] -match [regex]::Escape($SearchTerm)) {
            $matches += $i
        }
    }

    if ($matches.Count -gt 0) {
        $filesWithMatches += $file
        $date = $file.BaseName -replace 'conversation_', '' -replace '_', ' '

        foreach ($lineNum in $matches) {
            # Calculate context range
            $start = [Math]::Max(0, $lineNum - $Context)
            $end = [Math]::Min($content.Count - 1, $lineNum + $Context)

            Write-Host "[$date] Line $($lineNum + 1):" -ForegroundColor Yellow

            for ($j = $start; $j -le $end; $j++) {
                $line = $content[$j]
                if ($j -eq $lineNum) {
                    # Highlight the matching line
                    Write-Host "  > $line" -ForegroundColor Green
                } else {
                    Write-Host "    $line" -ForegroundColor Gray
                }
            }
            Write-Host ""
        }

        $matchCount += $matches.Count
    }
}

Write-Host ""
if ($filesWithMatches.Count -gt 0) {
    Write-Host "Found $matchCount match(es) in $($filesWithMatches.Count) conversation(s)" -ForegroundColor Cyan
} else {
    Write-Host "No matches found for '$SearchTerm'" -ForegroundColor Yellow
}
