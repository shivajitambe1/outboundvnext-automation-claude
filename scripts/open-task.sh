#!/bin/bash

# open-task.sh - Open or switch to a task workspace in tmux

set -e

# Source path utilities for consistency (though not heavily used in this script)
SCRIPT_DIR_TEMP="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR_TEMP/path-utils.sh"

# Function to display usage
usage() {
    echo "Usage: $0 <task-name>"
    echo ""
    echo "Opens or switches to a task workspace in tmux with a 3-pane layout:"
    echo "  - Left pane (50%): Claude command"
    echo "  - Top-right pane (20%): $EDITOR README.md"
    echo "  - Bottom-right pane (80%): terminal"
    echo ""
    echo "All panes start in the tasks/<task-name>/ directory."
    exit 1
}

# Function to check if tmux is running
check_tmux() {
    if ! command -v tmux &> /dev/null; then
        echo "Error: tmux is not installed or not in PATH"
        exit 1
    fi

    if ! tmux info &> /dev/null; then
        echo "Error: tmux server is not running. Please start tmux first."
        exit 1
    fi
}

# Function to check if window exists
window_exists() {
    local window_name=$1
    tmux list-windows -F "#{window_name}" 2>/dev/null | grep -q "^${window_name}$"
}

# Check arguments
if [ $# -ne 1 ]; then
    echo "Error: Exactly one argument required"
    usage
fi

task_name=$1

# Validate task name (basic validation)
if [[ ! "$task_name" =~ ^[a-zA-Z0-9_-]+$ ]]; then
    echo "Error: Task name can only contain letters, numbers, hyphens, and underscores"
    exit 1
fi

# Check if tmux is available and running
check_tmux

# Set up paths
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
claude_root="$(cd "$script_dir/.." && pwd)"
task_dir="${claude_root}/tasks/${task_name}"

# Check if task directory exists
if [ ! -d "$task_dir" ]; then
    echo "Error: Task directory does not exist: $task_dir"
    echo "Please create the task directory first or check the task name."
    exit 1
fi

# Check if README.md exists in task directory
readme_path="${task_dir}/README.md"
if [ ! -f "$readme_path" ]; then
    echo "Warning: README.md not found in task directory: $readme_path"
    echo "$EDITOR will create a new file."
fi

# Check if window already exists
if window_exists "$task_name"; then
    echo "Switching to existing tmux window: $task_name"
    tmux select-window -t "$task_name"
    exit 0
fi

echo "Creating new tmux window: $task_name"
echo "Task directory: $task_dir"

# Create new window with the task name, starting in task directory
tmux new-window -n "$task_name" -c "$task_dir"

# Split window vertically - left pane (50%) and right pane (50%)
tmux split-window -h -p 50 -c "$task_dir"

# Split the right pane horizontally - top-right (20%) and bottom-right (80%)
tmux split-window -v -p 80 -c "$task_dir"

# Set up the panes
# Pane 0 (left): Start claude command
tmux select-pane -t 0
tmux send-keys -t 0 "claude" Enter

# Pane 1 (top-right): Start $EDITOR with README.md
tmux select-pane -t 1
tmux send-keys -t 1 "$EDITOR README.md" Enter

# Pane 2 (bottom-right): Just a terminal - no command needed
tmux select-pane -t 2

# Switch back to the left pane (claude) as the active pane
tmux select-pane -t 0

# Switch to the newly created window
tmux select-window -t "$task_name"

echo "Task workspace '$task_name' is ready!"
echo "Layout:"
echo "  - Left pane: Claude Code"
echo "  - Top-right pane: $EDITOR README.md"
echo "  - Bottom-right pane: terminal"
