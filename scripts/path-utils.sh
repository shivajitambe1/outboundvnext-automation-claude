#!/bin/bash

# path-utils.sh - Cross-platform path utilities for Git Bash and WSL
# Source this file in other scripts: source "$(dirname "${BASH_SOURCE[0]}")/path-utils.sh"

# Detect the current environment
# Returns: "gitbash", "wsl", or "unix"
detect_environment() {
    if [[ "$OSTYPE" == "msys" || "$OSTYPE" == "cygwin" ]]; then
        echo "gitbash"
    elif grep -qi microsoft /proc/version 2>/dev/null; then
        echo "wsl"
    else
        echo "unix"
    fi
}

# Convert a Windows path (C:/Users/...) to WSL path (/mnt/c/Users/...)
to_wsl_path() {
    local path="$1"

    # Check if it's already a WSL path
    if [[ "$path" =~ ^/mnt/[a-z]/ ]]; then
        echo "$path"
        return
    fi

    # Convert Windows path to WSL path
    # C:/Users/... -> /mnt/c/Users/...
    # C:\Users\... -> /mnt/c/Users/...
    if [[ "$path" =~ ^([A-Za-z]):[\\/](.*)$ ]]; then
        local drive="${BASH_REMATCH[1]}"
        local rest="${BASH_REMATCH[2]}"
        # Convert backslashes to forward slashes
        rest="${rest//\\//}"
        echo "/mnt/${drive,,}/${rest}"
    else
        # Not a Windows path, return as-is
        echo "$path"
    fi
}

# Convert a WSL path (/mnt/c/Users/...) to Windows path (C:/Users/...)
to_windows_path() {
    local path="$1"

    # Check if it's already a Windows path
    if [[ "$path" =~ ^[A-Za-z]:[\\/] ]]; then
        # Normalize to forward slashes
        echo "${path//\\//}"
        return
    fi

    # Convert WSL path to Windows path
    # /mnt/c/Users/... -> C:/Users/...
    if [[ "$path" =~ ^/mnt/([a-z])/(.*)$ ]]; then
        local drive="${BASH_REMATCH[1]}"
        local rest="${BASH_REMATCH[2]}"
        echo "${drive^^}:/${rest}"
    else
        # Not a WSL path, return as-is
        echo "$path"
    fi
}

# Normalize a path to the current environment's format
# In WSL: converts to /mnt/c/... format
# In Git Bash: converts to C:/... format
# In Unix: returns as-is
normalize_path() {
    local path="$1"
    local env=$(detect_environment)

    case "$env" in
        wsl)
            to_wsl_path "$path"
            ;;
        gitbash)
            to_windows_path "$path"
            ;;
        *)
            # Unix - just return the path as-is
            echo "$path"
            ;;
    esac
}

# Get the absolute path in the current environment's format
get_absolute_path() {
    local path="$1"
    local env=$(detect_environment)

    # Get the absolute path using realpath or readlink
    if command -v realpath &> /dev/null; then
        local abs_path=$(realpath -m "$path" 2>/dev/null || echo "$path")
    else
        local abs_path=$(readlink -f "$path" 2>/dev/null || echo "$path")
    fi

    # Normalize to current environment
    normalize_path "$abs_path"
}

# Check if a path needs conversion for the current environment
needs_conversion() {
    local path="$1"
    local env=$(detect_environment)

    case "$env" in
        wsl)
            # In WSL, Windows paths need conversion
            if [[ "$path" =~ ^[A-Za-z]:[\\/] ]]; then
                return 0  # true - needs conversion
            fi
            ;;
        gitbash)
            # In Git Bash, WSL paths need conversion
            if [[ "$path" =~ ^/mnt/[a-z]/ ]]; then
                return 0  # true - needs conversion
            fi
            ;;
    esac

    return 1  # false - no conversion needed
}

# Export functions so they can be used by scripts that source this file
export -f detect_environment
export -f to_wsl_path
export -f to_windows_path
export -f normalize_path
export -f get_absolute_path
export -f needs_conversion
