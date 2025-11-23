<#
.SYNOPSIS
    Convert multiple JSONL transcripts to markdown format

.DESCRIPTION
    Batch converts Claude Code JSONL transcript files to readable markdown.
    Scans a source directory for transcript files and converts them to
    a specified output directory.

.PARAMETER SourcePath
    Path to directory containing JSONL transcripts
    Default: %USERPROFILE%\.claude\projects

.PARAMETER OutputPath
    Path to save converted markdown files
    Default: %USERPROFILE%\.claude\conversation-logs

.PARAMETER Pattern
    File pattern to match (default: "*.jsonl")

.PARAMETER Recurse
    Search subdirectories recursively

.PARAMETER Force
    Overwrite existing markdown files

.PARAMETER MinSourceSize
    Minimum source JSONL file size in KB to process (default: 1 KB)

.PARAMETER MinOutputSize
    Minimum output markdown size in KB to keep (default: 0.5 KB)
    Files smaller than this are deleted after conversion

.PARAMETER CleanupSmall
    Delete existing small markdown files from output directory

.EXAMPLE
    .\Convert-PreviousChats.ps1 -SourcePath "C:\Users\rfell\.claude\projects\d--Code-GitHub" -OutputPath "D:\Code\Claude\Chats"

.EXAMPLE
    .\Convert-PreviousChats.ps1 -SourcePath "C:\Users\rfell\.claude\projects\d--Code-GitHub" -OutputPath "D:\Code\Claude\Chats" -MinSourceSize 5

.EXAMPLE
    .\Convert-PreviousChats.ps1 -SourcePath "C:\Users\rfell\.claude\projects" -OutputPath "D:\Chats" -Recurse

.EXAMPLE
    .\Convert-PreviousChats.ps1 -SourcePath "C:\path\to\transcripts" -OutputPath "D:\output" -Force
#>

param(
    [Parameter(Mandatory=$true, Position=0)]
    [string]$SourcePath,

    [Parameter(Mandatory=$true, Position=1)]
    [string]$OutputPath,

    [Parameter()]
    [string]$Pattern = "*.jsonl",

    [Parameter()]
    [switch]$Recurse,

    [Parameter()]
    [switch]$Force,

    [Parameter()]
    [double]$MinSourceSize = 1,

    [Parameter()]
    [double]$MinOutputSize = 0.5,

    [Parameter()]
    [switch]$CleanupSmall
)

Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
Write-Host " Batch Chat Converter" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""

# Validate source path
if (-not (Test-Path $SourcePath)) {
    Write-Error "Source path not found: $SourcePath"
    exit 1
}

# Create output directory
if (-not (Test-Path $OutputPath)) {
    New-Item -ItemType Directory -Force -Path $OutputPath | Out-Null
    Write-Host "Created output directory: $OutputPath" -ForegroundColor Green
}

# Find parser script
$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$PARSER_PATH = Join-Path $SCRIPT_DIR "parse-conversation.py"

if (-not (Test-Path $PARSER_PATH)) {
    Write-Error "Parser script not found: $PARSER_PATH"
    Write-Host "Make sure parse-conversation.py is in the same directory as this script."
    exit 1
}

# Check Python
$pythonCmd = $null
if (Get-Command python3 -ErrorAction SilentlyContinue) {
    $pythonCmd = "python3"
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    $pythonCmd = "python"
} else {
    Write-Error "Python not found. Please install Python 3."
    exit 1
}

Write-Host "Source: $SourcePath"
Write-Host "Output: $OutputPath"
Write-Host "Pattern: $Pattern"
Write-Host "Recurse: $Recurse"
Write-Host "Min source size: $MinSourceSize KB"
Write-Host "Min output size: $MinOutputSize KB"
Write-Host ""

# Cleanup small files if requested
if ($CleanupSmall) {
    Write-Host "Cleaning up small files (< $MinOutputSize KB)..." -ForegroundColor Yellow
    $smallFiles = Get-ChildItem -Path $OutputPath -Filter "*.md" -ErrorAction SilentlyContinue |
                  Where-Object { $_.Length -lt ($MinOutputSize * 1KB) }

    if ($smallFiles.Count -gt 0) {
        foreach ($smallFile in $smallFiles) {
            Remove-Item $smallFile.FullName -Force
            Write-Host "  Deleted: $($smallFile.Name)" -ForegroundColor Gray
        }
        Write-Host "  Removed $($smallFiles.Count) small file(s)" -ForegroundColor Green
    } else {
        Write-Host "  No small files found" -ForegroundColor Gray
    }
    Write-Host ""
}

# Find all JSONL files
$searchParams = @{
    Path = $SourcePath
    Filter = $Pattern
    File = $true
}

if ($Recurse) {
    $searchParams.Recurse = $true
}

$allFiles = Get-ChildItem @searchParams | Sort-Object LastWriteTime

if ($allFiles.Count -eq 0) {
    Write-Host "No files found matching pattern '$Pattern' in $SourcePath" -ForegroundColor Yellow
    exit 0
}

# Filter by minimum size
$files = $allFiles | Where-Object { $_.Length -ge ($MinSourceSize * 1KB) }
$tooSmall = $allFiles.Count - $files.Count

Write-Host "Found $($allFiles.Count) file(s) total" -ForegroundColor Cyan
if ($tooSmall -gt 0) {
    Write-Host "  Skipping $tooSmall file(s) smaller than $MinSourceSize KB" -ForegroundColor Gray
}
Write-Host "  Processing $($files.Count) file(s)" -ForegroundColor Cyan
Write-Host ""

# Process each file
$converted = 0
$skipped = 0
$failed = 0
$deleted = 0

foreach ($file in $files) {
    # Generate output filename
    # Use the last modified date if available, otherwise use filename
    $timestamp = $file.LastWriteTime.ToString("yyyy-MM-dd_HH-mm-ss")

    # Create a meaningful name from the source path
    $relativePath = $file.DirectoryName -replace [regex]::Escape($SourcePath), ""
    $relativePath = $relativePath.TrimStart('\', '/')

    if ($relativePath) {
        # Include folder context in filename
        $safePath = $relativePath -replace '[\\/:*?"<>|]', '-'
        $outputName = "chat_${timestamp}_${safePath}.md"
    } else {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
        $outputName = "chat_${timestamp}_${baseName}.md"
    }

    $outputFile = Join-Path $OutputPath $outputName

    # Check if output exists
    if ((Test-Path $outputFile) -and -not $Force) {
        Write-Host "  [SKIP] $($file.Name) - output exists (use -Force to overwrite)" -ForegroundColor Gray
        $skipped++
        continue
    }

    # Convert the file
    Write-Host "  Converting: $($file.Name)" -ForegroundColor White

    try {
        # Extract session ID from path if possible
        $sessionId = "unknown"
        if ($file.DirectoryName -match '([a-f0-9-]{36})') {
            $sessionId = $Matches[1]
        } elseif ($relativePath) {
            $sessionId = $relativePath -replace '[\\/:*?"<>|]', '-'
        }

        # Run the parser
        $result = & $pythonCmd $PARSER_PATH $file.FullName $outputFile $sessionId 2>&1

        if (Test-Path $outputFile) {
            $size = (Get-Item $outputFile).Length
            $sizeStr = if ($size -gt 1KB) { "{0:N1} KB" -f ($size / 1KB) } else { "$size bytes" }

            # Check if output is too small (likely empty/useless)
            if ($size -lt ($MinOutputSize * 1KB)) {
                Remove-Item $outputFile -Force
                Write-Host "    [DELETE] Output too small ($sizeStr < $MinOutputSize KB)" -ForegroundColor Yellow
                $deleted++
            } else {
                Write-Host "    -> $outputName ($sizeStr)" -ForegroundColor Green
                $converted++
            }
        } else {
            Write-Host "    [FAIL] Output file not created" -ForegroundColor Red
            $failed++
        }
    } catch {
        Write-Host "    [FAIL] $_" -ForegroundColor Red
        $failed++
    }
}

# Summary
Write-Host ""
Write-Host "================================" -ForegroundColor Cyan
Write-Host " Conversion Complete" -ForegroundColor Cyan
Write-Host "================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Converted: $converted" -ForegroundColor Green
if ($skipped -gt 0) {
    Write-Host "  Skipped:   $skipped" -ForegroundColor Yellow
}
if ($deleted -gt 0) {
    Write-Host "  Deleted:   $deleted (too small)" -ForegroundColor Yellow
}
if ($failed -gt 0) {
    Write-Host "  Failed:    $failed" -ForegroundColor Red
}
Write-Host ""
Write-Host "Output directory: $OutputPath" -ForegroundColor Cyan
Write-Host ""

# List converted files
if ($converted -gt 0) {
    Write-Host "Converted files:" -ForegroundColor Cyan
    Get-ChildItem -Path $OutputPath -Filter "*.md" |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 10 |
        ForEach-Object {
            $size = "{0:N1} KB" -f ($_.Length / 1KB)
            Write-Host "  $($_.Name) ($size)" -ForegroundColor Gray
        }

    if ($converted -gt 10) {
        Write-Host "  ... and $($converted - 10) more" -ForegroundColor Gray
    }
}
