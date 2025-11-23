# Conversation Logger - Windows Setup

This guide covers installation and usage on Windows using PowerShell scripts.

## Prerequisites

- **PowerShell 5.1+** (included with Windows 10/11)
- **Python 3.x** (for markdown conversion)
  - Download from [python.org](https://www.python.org/downloads/)
  - Make sure to check "Add Python to PATH" during installation

## Installation

### 1. Create the skills directory

```powershell
# Create the Claude skills directory
New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\.claude\skills"
```

### 2. Clone or copy the project

```powershell
# Option A: Clone with git
cd "$env:USERPROFILE\.claude\skills"
git clone https://github.com/sirkitree/conversation-logger.git

# Option B: Copy manually
# Extract the zip to: %USERPROFILE%\.claude\skills\conversation-logger
```

### 3. Verify installation

```powershell
# Check the scripts are in place
ls "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\*.ps1"
```

You should see:
- `Save-Conversation.ps1`
- `Search-Conversations.ps1`

## Usage

### Save a Conversation

```powershell
# Basic usage
& "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\Save-Conversation.ps1" `
    -TranscriptPath "C:\path\to\transcript.jsonl"

# With session ID
& "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\Save-Conversation.ps1" `
    -TranscriptPath "C:\path\to\transcript.jsonl" `
    -SessionId "my-project-session"
```

**Output:**
- `%USERPROFILE%\.claude\conversation-logs\conversation_YYYY-MM-DD_HH-MM-SS.jsonl`
- `%USERPROFILE%\.claude\conversation-logs\conversation_YYYY-MM-DD_HH-MM-SS.md`
- `%USERPROFILE%\.claude\conversation-logs\session_YYYY-MM-DD_HH-MM-SS.json`

### Search Conversations

```powershell
$scriptPath = "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\Search-Conversations.ps1"

# List all conversations
& $scriptPath -List

# Show recent conversations
& $scriptPath -Recent 5

# Search for a term
& $scriptPath -SearchTerm "docker"

# Search with more context
& $scriptPath -SearchTerm "authentication bug" -Context 10
```

### Quick Access Functions

Add these to your PowerShell profile (`$PROFILE`) for easier access:

```powershell
# Add to your PowerShell profile
function Save-ClaudeConvo {
    param([string]$Path, [string]$SessionId = "unknown")
    & "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\Save-Conversation.ps1" `
        -TranscriptPath $Path -SessionId $SessionId
}

function Search-ClaudeConvo {
    param(
        [string]$SearchTerm,
        [switch]$List,
        [int]$Recent = 0,
        [int]$Context = 2
    )
    $script = "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\Search-Conversations.ps1"

    if ($List) {
        & $script -List
    } elseif ($Recent -gt 0) {
        & $script -Recent $Recent
    } else {
        & $script -SearchTerm $SearchTerm -Context $Context
    }
}

# Usage after adding to profile:
# Save-ClaudeConvo -Path "C:\path\to\transcript.jsonl"
# Search-ClaudeConvo -List
# Search-ClaudeConvo -SearchTerm "docker"
```

To edit your profile:
```powershell
notepad $PROFILE
```

## File Locations

| File Type | Location |
|-----------|----------|
| Scripts | `%USERPROFILE%\.claude\skills\conversation-logger\scripts\` |
| Logs | `%USERPROFILE%\.claude\conversation-logs\` |
| Latest pointer | `%USERPROFILE%\.claude\conversation-logs\latest.txt` |

## Finding Transcript Files

Claude Code transcripts are typically located at:

```
%USERPROFILE%\.claude\sessions\<session-id>\transcript.jsonl
```

To find available transcripts:

```powershell
# List all session directories
Get-ChildItem "$env:USERPROFILE\.claude\sessions" -Directory

# Find transcript files
Get-ChildItem "$env:USERPROFILE\.claude\sessions" -Recurse -Filter "transcript.jsonl"
```

## Troubleshooting

### Python not found

If you see "Python not found" warning:

1. Install Python from [python.org](https://www.python.org/downloads/)
2. During installation, check "Add Python to PATH"
3. Restart PowerShell
4. Verify: `python --version`

### Execution Policy Error

If PowerShell blocks script execution:

```powershell
# Option 1: Allow for current session only
Set-ExecutionPolicy -ExecutionPolicy Bypass -Scope Process

# Option 2: Allow for current user (persistent)
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### Permission Issues

Run PowerShell as Administrator if you encounter permission errors creating directories.

### Path Issues

If paths with spaces cause problems, wrap them in quotes:

```powershell
& "$env:USERPROFILE\.claude\skills\conversation-logger\scripts\Save-Conversation.ps1" `
    -TranscriptPath "C:\Users\My Name\Documents\transcript.jsonl"
```

## Comparison: PowerShell vs Bash

| Feature | PowerShell | Bash |
|---------|------------|------|
| Save conversation | `Save-Conversation.ps1` | `save-conversation.sh` |
| Search conversations | `Search-Conversations.ps1` | `search-conversations.sh` |
| Symlinks | Uses `latest.txt` pointer file | Uses `ln -sf` symlinks |
| Path separator | `\` (backslash) | `/` (forward slash) |
| Home directory | `$env:USERPROFILE` | `~` or `$HOME` |

## Using with Git Bash (Alternative)

If you prefer using the original bash scripts with Git Bash:

```bash
# In Git Bash terminal
bash ~/.claude/skills/conversation-logger/scripts/save-conversation.sh /path/to/transcript.jsonl

bash ~/.claude/skills/conversation-logger/scripts/search-conversations.sh "search term"
```

Note: Git Bash uses Unix-style paths even on Windows.

## Integration with Claude Code

The SKILL.md file tells Claude when to use this skill. Claude will automatically:

1. Suggest saving conversations at natural breakpoints
2. Search past conversations when you ask about previous work
3. Retrieve full conversations when needed

### Example Prompts

- "Save this conversation"
- "Search conversations about docker configuration"
- "When did we work on the authentication bug?"
- "Show me recent conversations"

---

*For issues or contributions, see the main [README.md](README.md)*
