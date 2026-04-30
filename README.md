# Claude Code for Automation-VNext Testing

This repository provides a comprehensive Claude Code setup for Automation-VNext test automation development, including access to shared testing context and MCPs for GitHub, JIRA, Confluence, SonarQube, and more.

⚠️ **Important**: Claude Code with AWS Bedrock is very expensive! Check with your manager before getting this setup.

## Table of Contents

- [TLDR](#tldr)
- [Directory Structure](#directory-structure)
  - [Key Concepts](#key-concepts)
- [Setup Instructions](#setup-instructions)
  - [Prerequisites](#prerequisites)
  - [Claude Code Installation](#claude-code-installation)
  - [MCP Setup Instructions](#mcp-setup-instructions)
- [Getting Started](#getting-started)
- [Parallel Task Management System](#parallel-task-management-system)
  - [Benefits](#benefits)
  - [Creating a New Task](#creating-a-new-task)
  - [Working in a Task](#working-in-a-task)
  - [Alternative: Single-Task Mode](#alternative-single-task-mode-working-from-root)
- [Knowledge Base](#knowledge-base)
- [Best Practices](#best-practices)
- [FAQs](#faqs)

## TLDR

### First time?

1. Follow the setup instructions in [Prerequisites](#prerequisites) section.
2. Follow the setup instructions in [Claude Code Installation](#claude-code-installation) section.
   - You may need to use [MCP Setup Instructions](#mcp-setup-instructions) for some initial setup as well
3. [Create a new task](#creating-a-new-task)
4. [Getting Started](#getting-started)

### Already installed?

1. **Start AWS credential refresh** (keep this terminal open for 36 hours of auto-refresh)

   ```shell
   uv run scripts/claude-bedrock-auth.py
   ```

2. [Create a new task](#creating-a-new-task)

   > Make sure you're at the repo root

   ```shell
   ./scripts/new-task.sh test-example "Add login page tests"
   ```

3. Change directory to your task

   ```shell
   cd tasks/test-example
   ```

4. Run Claude

   ```shell
   claude
   ```

## Directory Structure

This workspace can be organized to support multiple parallel Claude instances working on different tasks simultaneously (using the Parallel Task Management System):

```bash
automation-testing-setup/              # Root directory for Claude Code workspace
├── CLAUDE.md                          # Shared instructions for Claude across all tasks
├── README.md                          # This file
├── .gitignore                         # Git ignore rules (repos/, tasks/ are ignored)
├── bypass.sh                          # AWS credential automation (optional, for Bedrock)
├── .claude/
│   └── settings.local.json            # Claude Code settings & permissions
├── .mcp.json                          # MCP server configurations
├── scripts/
│   ├── path-utils.sh                  # Cross-platform path utilities
│   ├── new-task.sh                    # Create new test task workspace
│   ├── open-task.sh                   # Open existing task in tmux
│   ├── open-tasks.sh                  # Open all tasks at once
│   ├── remove-task.sh                 # Remove task and clean up worktrees
│   ├── check-credential-expiration.sh # Check AWS credential status
│   └── capture-tmux-history.sh        # Capture tmux output
├── kb/                                # Knowledge base - shared documentation
│   └── test-framework-guide.md        # Test framework documentation
├── repos/                             # Main git repositories (DON'T work directly here!)
│   └── Automation-VNext/              # Main repo - shared .git folder
└── tasks/                             # Task-specific workspaces (WORK HERE!)
    └── <task-name>/                   # Individual task directory (e.g., test-login-123)
        ├── CLAUDE.md -> ../../CLAUDE.md    # Symlink to shared instructions
        ├── .claude -> ../../.claude        # Symlink to shared Claude settings
        ├── .mcp.json -> ../../.mcp.json    # Symlink to shared MCP config
        ├── kb -> ../../kb                  # Symlink to shared knowledge base
        ├── scripts -> ../../scripts        # Symlink to shared utility scripts
        ├── README.md                       # Task-specific notes and progress
        └── Automation-VNext/               # Git worktree - can be on different branch
```

### Key Concepts

- **Git Worktrees**: Each repo in `tasks/<task-name>/` is a git worktree that shares the same `.git` folder with `repos/` but can be on different branches
- **Symbolic Links**: Shared resources (CLAUDE.md, .claude, kb, scripts) are symlinked so all tasks use the same configuration
- **Isolation**: Each task gets its own working directories so multiple Claude instances don't conflict
- **Main vs Task Repos**: `repos/` contains the main git repositories; `tasks/` contains task-specific worktrees

## Setup Instructions

### Prerequisites

**Note**: Choose either Git Bash OR WSL - you don't need both. WSL is recommended for better compatibility.

<details>
<summary><b>Git Bash Setup (Windows)</b></summary>

> If you haven't updated Git Bash recently, upgrade first, especially if you need `winpty` before commands

#### Install tmux (Optional - for Parallel Task Management)

> Required only if you plan to use the Parallel Task Management System. If you're just running Claude Code from the root directory for simple tasks, you can skip this step.

1. **Install MSYS2**: Download and install from https://www.msys2.org/

2. **Update MSYS2** (run twice):
   ```shell
   pacman -Syu
   ```
   Close terminal, reopen, and run again

3. **Install tmux**:
   ```shell
   pacman -S tmux
   ```

4. **Copy tmux to Git Bash**:
   ```shell
   GIT_BIN="/c/Program Files/Git/usr/bin"
   MSYS2_BIN="/c/msys64/usr/bin"

   cp "$MSYS2_BIN/tmux.exe" "$GIT_BIN/"
   cp "$MSYS2_BIN/msys-event-"*.dll "$GIT_BIN/"
   ```

#### Windows Symbolic Links Setup

Before installing Claude Code, ensure symbolic links work:

**Option 1: Enable Developer Mode (Recommended)**
1. Open Windows Settings → System → For developers → Developer Mode
2. Turn on Developer Mode
3. Restart your computer

**Option 2: Grant "Create symbolic links" Permission**
1. Press Windows+R, type `secpol.msc`
2. Navigate to: Security Settings → Local Policies → User Rights Assignment
3. Find "Create symbolic links", add your username
4. Log out and log back in

</details>

<details>
<summary><b>WSL Setup (Recommended)</b></summary>

If you don't have WSL, follow the [official guide](https://learn.microsoft.com/en-us/windows/wsl/install).

> `tmux` is installed by default on WSL.

#### Install npm

Follow the [official guide](https://learn.microsoft.com/en-us/windows/dev-environment/javascript/nodejs-on-wsl#install-nvm-nodejs-and-npm)

Make sure to point npm to the default registry:
```shell
npm config set registry https://registry.npmjs.org
```

#### Install AWS CLI

```shell
mkdir aws-install && cd aws-install
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip && sudo ./aws/install --update
cd .. && rm -rf aws-install
```

</details>

### Claude Code Installation

1. **Install Claude Code**

   ```shell
   npm install -g @anthropic-ai/claude-code
   ```

2. **Create Claude Settings**

   Create `$HOME/.claude/settings.json` with these contents:

   ```json
   {
     "permissions": {
       "allow": [],
       "deny": [
         "Read(./.env)",
         "Read(./.env.*)",
         "Read(./secrets/**)",
         "Read(~/.bashrc)"
       ],
       "ask": []
     },
     "env": {
       "ANTHROPIC_API_PROVIDER": "bedrock",
       "ANTHROPIC_MODEL": "arn:aws:bedrock:us-west-2:197353405550:inference-profile/global.anthropic.claude-sonnet-4-20250514-v1:0",
       "ANTHROPIC_SMALL_FAST_MODEL": "arn:aws:bedrock:us-west-2:197353405550:inference-profile/global.anthropic.claude-3-5-haiku-20241022-v1:0",
       "CLAUDE_CODE_USE_BEDROCK": 1,
       "ANTHROPIC_SMALL_FAST_MODEL_AWS_REGION": "us-west-2",
       "CLAUDE_CODE_MAX_OUTPUT_TOKENS": 4096,
       "MAX_THINKING_TOKENS": 1024
     }
   }
   ```

3. **AWS Authentication**

   > ⚠️ **Security Notice**: Claude Code is NOT approved for use by NiCE Security UNLESS configured to use AWS Bedrock. Do not use a personal Anthropic account for Claude Code on NiCE repositories!

   Follow AWS authentication setup similar to your organization's requirements.

4. **Clone and Setup**

   ```shell
   # Clone this repo
   git clone <your-repo-url> automation-testing
   cd automation-testing

   # Create directory structure
   mkdir -p repos tasks

   # Clone Automation-VNext into repos/
   cd repos
   git clone git@github.com:inContact/Automation-VNext.git
   cd ..

   # Run Claude Code
   claude
   ```

### MCP Setup Instructions

MCPs (Model Context Protocol) give Claude powerful integrations with external systems. **BE CAREFUL** - these MCPs give Claude the ability to do everything YOU can do on these platforms.

The `.mcp.json` file in this repository already contains all MCP configurations. You typically only need these manual setup commands if you're setting up MCPs elsewhere or troubleshooting.

> **Tip**: Run the `/mcp` command to diagnose any broken MCPs

#### GitHub MCP

1. Set the `GH_TOKEN` environment variable with your GitHub Personal Access Token
2. Run:
   ```shell
   claude mcp add --transport http github https://api.githubcopilot.com/mcp -H "Authorization: Bearer ${GH_TOKEN}"
   ```

#### Atlassian MCP (Recommended - API Token Based)

**Project**: [sooperset/mcp-atlassian](https://github.com/sooperset/mcp-atlassian) - Works in office network with API tokens.

1. **Generate API Token**:
   - Go to https://id.atlassian.com/manage-profile/security/api-tokens
   - Click "Create API token"
   - Copy the token

2. **Pull Docker Image**:
   ```shell
   docker pull ghcr.io/sooperset/mcp-atlassian:latest
   ```

3. **Create Environment File** (`~/.atlassian.env`):
   ```env
   CONFLUENCE_URL=https://nice-ce-cxone-prod.atlassian.net/wiki
   CONFLUENCE_USERNAME=your.email@niceincontact.com
   CONFLUENCE_API_TOKEN=your-api-token-here
   JIRA_URL=https://nice-ce-cxone-prod.atlassian.net
   JIRA_USERNAME=your.email@niceincontact.com
   JIRA_API_TOKEN=your-api-token-here
   ```

4. **Ensure Docker is Running** and restart Claude Code

#### SonarQube MCP

1. Set the `SONAR_TOKEN` environment variable
2. Configure in `.mcp.json` (already set up)

## Getting Started

1. Try asking Claude:

   ```
   Start implementing test case TC-12345 (Look it up using the Atlassian MCP)
   ```

2. Clone Automation-VNext repo inside the `repos/` directory and start coding in task directories

3. Ask Claude questions about the test framework - Claude has access to the shared knowledge base including test-framework-guide.md

## Parallel Task Management System

The Parallel Task Management System is **optional but highly recommended** for complex test development or when you need to run multiple Claude instances simultaneously. It provides isolated workspaces for different tasks while sharing configuration and knowledge base.

**Note**: This system requires `tmux` for managing multiple terminal sessions. If you're only planning to run Claude Code from the root directory for simple, single-task work, you don't need this system or `tmux`.

### Benefits

- **Isolation**: Multiple Claude instances can work on different tasks simultaneously without conflicts
- **Shared Configuration**: All tasks use the same CLAUDE.md instructions, settings, and knowledge base
- **Git Worktrees**: Each task has its own working directories that can be on different branches
- **Clean Organization**: Task-specific notes and progress tracking

### Creating a New Task

```shell
./scripts/new-task.sh <task-name> "<description>"
```

Example:
```shell
./scripts/new-task.sh test-login-123 "Adding tests for login page functionality"
```

This creates a complete task workspace with:
- Symbolic links to shared resources (CLAUDE.md, .claude, .mcp.json, kb, scripts)
- Git worktrees for all repositories in `repos/`
- Task-specific README.md
- Isolated working directories

### Working in a Task

1. Navigate to your task directory: `cd tasks/<task-name>`
2. Run `claude` from within the task directory
3. All git operations work normally within the repo directories
4. Changes, commits, and pushes work exactly like normal git
5. Each repo directory is a git worktree that can be on a different branch

### Alternative: Single-Task Mode (Working from Root)

You can also run Claude directly from the root directory without using the Parallel Task Management System:

```shell
cd automation-testing
claude
```

**When to use this approach**:
- Working on simple, single tasks
- Don't need multiple Claude instances running simultaneously
- Want to avoid tmux setup complexity
- Prefer a simpler workflow

**Benefits**:
- No tmux required
- Simpler setup and workflow
- Still get all MCP integrations and knowledge base access
- Works perfectly for most test development tasks

**Limitations**:
- Can't run multiple Claude instances simultaneously without conflicts
- No task-specific isolation or organization
- All work happens in the same git working directories

### Utility Scripts

The `scripts/` directory contains helpful utilities for managing tasks:

#### `./scripts/open-tasks.sh`
Opens all tasks at once in tmux:
```shell
./scripts/open-tasks.sh
```
- Finds all task directories
- Opens each one in a tmux window
- Shows summary of successes/failures

#### `./scripts/remove-task.sh <task-name>`
Removes a task workspace and cleans up properly:
```shell
./scripts/remove-task.sh test-login-123
```
- Cleans up git worktrees
- Removes task directory
- Optionally closes tmux window
- Handles cases where directory was manually deleted

#### `./scripts/check-credential-expiration.sh`
Checks AWS credential expiration (when using bypass.sh):
```shell
./scripts/check-credential-expiration.sh
```
- Shows minutes remaining on credentials
- Warns when credentials are about to expire
- Useful for knowing when to restart bypass.sh

#### `bypass.sh` (AWS Bedrock Authentication)
Automates AWS credential management for Bedrock:
```shell
./bypass.sh
```
- Handles MFA authentication
- Auto-refreshes credentials every 59 minutes
- Runs for 36 hours
- Writes credentials to `~/.aws/credentials-cache.json`
- **Important**: Customize AWS account numbers and role names for your organization

## Knowledge Base

The `kb/` directory contains shared knowledge about test frameworks, processes, and best practices. This is primarily managed by Claude:

- **Claude automatically checks** - Claude will proactively read relevant documentation before starting work
- **Claude updates proactively** - Claude adds new learnings that could help with future tasks
- **Human oversight welcome** - You're welcome to review and update the knowledge base, but you don't need to read these files yourself
- **Shared across tasks** - All knowledge is available to every Claude instance via symbolic links

## Best Practices

### Configuration Updates

If Claude does something incorrect:
- Update `CLAUDE.md` with specific instructions
- Use **bold**, _italics_, or ALL CAPS for emphasis
- Put critical rules at the top of the file
- For persistent issues, consider Claude Code System Reminders

### Repository Guidelines

- Add test framework details to the knowledge base before starting work
- Define clear rules for each test project in `CLAUDE.md`
- Don't allow dangerous operations in `.claude/settings.local.json`

### Safety Guidelines

**Never allow Claude to always do:**
- Sync production deployments
- Access directories outside the workspace
- Destructive operations without confirmation
- Commit with `TestingLocal = true`

**Safe to always allow:**
- READ MCP operations
- Creating pull requests
- Running tests and builds
- Reading test results

## FAQs

### Atlassian MCP is in a failed state

1. **Check environment file exists**:
   ```shell
   cat ~/.atlassian.env
   ```

2. **Check Docker is running**:
   ```shell
   docker ps
   ```

3. **Pull or verify the Docker image**:
   ```shell
   docker pull ghcr.io/sooperset/mcp-atlassian:latest
   ```

4. **Verify environment file format** (no quotes, no spaces around =)

5. **Check API token validity** and regenerate if needed at https://id.atlassian.com/manage-profile/security/api-tokens

6. **Restart Claude Code** after fixing issues

### GitHub MCP is in a failed state

Check if the `GH_TOKEN` environment variable is set:
```
! echo $GH_TOKEN
```

### SonarQube MCP is in a failed state

Check if the `SONAR_TOKEN` environment variable is set:
```
! echo $SONAR_TOKEN
```

### Symbolic link creation fails

See the Windows Symbolic Links Setup section. You need either:
- Developer Mode enabled, OR
- "Create symbolic links" permission granted

### Task creation script fails

1. Ensure you have symbolic link permissions
2. Run the script from the repo root directory
3. Check that the `repos/` directory exists and contains git repositories

### Claude keeps making the same mistakes

1. Update `CLAUDE.md` with specific instructions
2. Use **bold**, _italics_, or ALL CAPS for emphasis
3. Put critical rules at the top of the file
4. Review test framework documentation in `kb/`

### tmux command not found (Git Bash)

- Ensure you followed all tmux installation steps
- Verify tmux.exe was copied to your Git Bash bin directory
- Try restarting Git Bash after copying files

### Tests are failing

- Check if `TestingLocal` flag is set correctly in test base classes
- Verify environment/cluster configuration
- Check browser compatibility (Chrome, Firefox, Edge)
- Review logs for timing issues or race conditions

### How do I remove a task?

Use the remove-task.sh script:
```shell
./scripts/remove-task.sh <task-name>
```

This properly cleans up:
- Git worktrees
- Task directory
- Optionally the tmux window

### How do I open all my tasks at once?

Use the open-tasks.sh script:
```shell
./scripts/open-tasks.sh
```

This opens all task directories in tmux windows automatically.

### AWS credentials keep expiring

If using AWS Bedrock with bypass.sh:

1. **Check credential expiration**:
   ```shell
   ./scripts/check-credential-expiration.sh
   ```

2. **Keep bypass.sh running**: The bypass.sh script must stay running in a tmux pane to auto-refresh credentials every 59 minutes

3. **Restart bypass.sh if expired**: If credentials expire, restart the script:
   ```shell
   ./bypass.sh
   ```

### Debugging Issues

For detailed logging:
```shell
export ANTHROPIC_LOG=debug
claude --debug
```

This shows comprehensive logging including MCP operation details.

### Getting Help

1. Check the knowledge base (`kb/` directory) for test framework guidance
2. Ask teammates about environment variables and tokens
3. Update `CLAUDE.md` with new rules if Claude misbehaves
4. Use the debugging commands above for detailed error information
