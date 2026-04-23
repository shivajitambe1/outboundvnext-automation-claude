#!/bin/bash

# new-task.sh - Create a new task workspace with git worktrees
# Usage: ./new-task.sh <task-name> <readme-content>

set -e

# Source path utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/path-utils.sh"

# Test symbolic link privileges on Windows
test_symlink_privileges() {
    if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
        local test_dir="/tmp/symlink_test_$$"
        local test_file="$test_dir/test_file"
        local test_link="$test_dir/test_link"

        mkdir -p "$test_dir"
        echo "test" > "$test_file"

        if MSYS=winsymlinks:nativestrict ln -sf "$test_file" "$test_link" 2>/dev/null; then
            rm -rf "$test_dir"
            return 0
        else
            rm -rf "$test_dir"
            echo "ERROR: Symbolic link creation failed!"
            echo ""
            echo "You need to grant yourself the 'Create symbolic links' permission in Windows."
            echo ""
            echo "To fix this:"
            echo "1. Press Windows+R and type 'secpol.msc' then press Enter"
            echo "2. Navigate to: Security Settings -> Local Policies -> User Rights Assignment"
            echo "3. Find and double-click 'Create symbolic links'"
            echo "4. Click 'Add User or Group'"
            echo "5. Type your username and click 'Check Names', then click 'OK'"
            echo "6. Click 'OK' to close the policy editor"
            echo "7. Log out and log back in (or restart) for the changes to take effect"
            echo ""
            echo "Also ensure Git Bash was installed with symbolic links enabled. When installing"
            echo "Git, there's an 'Enable symbolic links' checkbox that should be checked (it's"
            echo "checked by default, but you may have unchecked it during installation)."
            echo ""
            echo "Alternatively, if you have Windows 10/11 Developer Mode enabled, that should"
            echo "also work. You can enable it in Settings -> Update & Security -> For developers."
            echo ""
            exit 1
        fi
    fi
}

# Check arguments
if [ $# -ne 2 ]; then
    echo "Usage: $0 <task-name> <readme-content>"
    echo "Example: $0 esc-12345 'Working on JIRA ESC-12345 to implement new feature'"
    exit 1
fi

# Test symbolic link privileges before doing anything else
echo "Testing symbolic link privileges..."
test_symlink_privileges
echo "✓ Symbolic link privileges confirmed"

TASK_NAME="$1"
README_CONTENT="$2"

# Validate task name (no spaces, reasonable characters)
if [[ ! "$TASK_NAME" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    echo "Error: Task name can only contain letters, numbers, hyphens, and underscores"
    exit 1
fi

# Get the claude root directory (already have SCRIPT_DIR from path-utils sourcing)
CLAUDE_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TASK_DIR="$CLAUDE_ROOT/tasks/$TASK_NAME"
REPOS_DIR="$CLAUDE_ROOT/repos"

echo "Creating new task: $TASK_NAME"
echo "Task directory: $TASK_DIR"

# Check if task directory already exists
if [ -d "$TASK_DIR" ]; then
    echo "Error: Task directory '$TASK_DIR' already exists!"
    echo "Use a different task name or remove the existing directory."
    exit 1
fi

# Check if repos directory exists
if [ ! -d "$REPOS_DIR" ]; then
    echo "Error: repos directory '$REPOS_DIR' does not exist!"
    echo "Make sure you're running this from the claude root directory."
    exit 1
fi

# Create the task directory
echo "Creating task directory..."
mkdir -p "$TASK_DIR"

# Create symlinks to shared resources
echo "Creating symlinks..."

# Check if we're on Windows and use appropriate symlink method
if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
    # Windows - use MSYS native symlinks (no fallback, fail fast)
    MSYS=winsymlinks:nativestrict ln -sf "../../CLAUDE.md" "$TASK_DIR/CLAUDE.md"
    MSYS=winsymlinks:nativestrict ln -sf "../../.claude" "$TASK_DIR/.claude"
    if [ -f "$CLAUDE_ROOT/.mcp.json" ]; then
        MSYS=winsymlinks:nativestrict ln -sf "../../.mcp.json" "$TASK_DIR/.mcp.json"
    fi
    if [ -d "$CLAUDE_ROOT/scripts" ]; then
        MSYS=winsymlinks:nativestrict ln -sf "../../scripts" "$TASK_DIR/scripts"
    fi
    if [ -d "$CLAUDE_ROOT/kb" ]; then
        MSYS=winsymlinks:nativestrict ln -sf "../../kb" "$TASK_DIR/kb"
    fi
else
    # Unix/Linux/Mac - use standard ln
    ln -sf "../../CLAUDE.md" "$TASK_DIR/CLAUDE.md"
    ln -sf "../../.claude" "$TASK_DIR/.claude"
    if [ -f "$CLAUDE_ROOT/.mcp.json" ]; then
        ln -sf "../../.mcp.json" "$TASK_DIR/.mcp.json"
    fi
    if [ -d "$CLAUDE_ROOT/scripts" ]; then
        ln -sf "../../scripts" "$TASK_DIR/scripts"
    fi
    if [ -d "$CLAUDE_ROOT/kb" ]; then
        ln -sf "../../kb" "$TASK_DIR/kb"
    fi
fi

# Create README.md with task info
echo "Creating README.md..."
cat > "$TASK_DIR/README.md" << EOF
# Task: $TASK_NAME

Created: $(date '+%Y-%m-%d %H:%M:%S')

## Description

$README_CONTENT
EOF

# Find all git repositories in repos/ directory
echo "Scanning for git repositories..."
REPO_COUNT=0
for repo_path in "$REPOS_DIR"/*; do
    if [ -d "$repo_path" ] && [ -d "$repo_path/.git" ]; then
        repo_name=$(basename "$repo_path")
        echo "Found repository: $repo_name"


        REPO_COUNT=$((REPO_COUNT + 1))
    fi
done

if [ $REPO_COUNT -eq 0 ]; then
    echo "Warning: No git repositories found in $REPOS_DIR"
    echo "Make sure you have cloned some repositories first."
else
    echo "Found $REPO_COUNT git repositories"
fi


# Create git worktrees for each repository
echo "Creating git worktrees..."
for repo_path in "$REPOS_DIR"/*; do
    if [ -d "$repo_path" ] && [ -d "$repo_path/.git" ]; then
        repo_name=$(basename "$repo_path")
        worktree_path="$TASK_DIR/$repo_name"

        echo "Creating worktree for $repo_name..."

        # Get the default branch for this repo
        cd "$repo_path"
        default_branch=$(git symbolic-ref refs/remotes/origin/HEAD | sed 's@^refs/remotes/origin/@@')

        # Normalize the worktree path for the current environment
        worktree_path_normalized=$(normalize_path "$worktree_path")

        # Create the worktree with normalized path
        #if git worktree add "$worktree_path_normalized" "$default_branch" 2>/dev/null; then
        if git worktree add "$worktree_path_normalized" --detach "$default_branch"; then
            echo "  ✓ Created worktree: $worktree_path_normalized"
        else
            echo "  ⚠ Failed to create worktree for $repo_name"
            echo "    This might be normal if the repo has issues or is empty"
        fi
    fi
done

echo ""
echo "Task workspace created successfully!"
echo "Task directory: $TASK_DIR"

# Check if open-task.sh exists and call it
OPEN_TASK_SCRIPT="$SCRIPT_DIR/open-task.sh"
if [ -f "$OPEN_TASK_SCRIPT" ] && [ -x "$OPEN_TASK_SCRIPT" ]; then
    echo "Opening task workspace..."
    "$OPEN_TASK_SCRIPT" "$TASK_NAME"
else
    echo "Note: open-task.sh not found or not executable"
    echo "You can manually navigate to: $TASK_DIR"
fi

echo "Done!"
