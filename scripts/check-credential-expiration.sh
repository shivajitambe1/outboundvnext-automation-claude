#!/bin/bash
# Check AWS credential expiration and return minutes remaining

CRED_FILE="$HOME/.aws/credentials-cache.json"

if [[ ! -f "$CRED_FILE" ]]; then
    echo "ERROR: Credential cache file not found at $CRED_FILE"
    exit 1
fi

# Extract expiration time
EXPIRATION=$(grep -o '"Expiration": "[^"]*"' "$CRED_FILE" | cut -d'"' -f4)

if [[ -z "$EXPIRATION" ]]; then
    echo "ERROR: Could not extract expiration time from credential cache"
    exit 1
fi

# Convert expiration time to epoch seconds
EXP_EPOCH=$(date -d "$EXPIRATION" +%s 2>/dev/null)
if [[ $? -ne 0 ]]; then
    echo "ERROR: Could not parse expiration time: $EXPIRATION"
    exit 1
fi

# Get current time in epoch seconds
CURRENT_EPOCH=$(date -u +%s)

# Calculate difference in seconds
DIFF_SECONDS=$((EXP_EPOCH - CURRENT_EPOCH))

# Convert to minutes
DIFF_MINUTES=$((DIFF_SECONDS / 60))

# Output results
echo "Credentials expire at: $EXPIRATION"
echo "Current time (UTC): $(date -u '+%Y-%m-%d %H:%M:%S')"
echo "Minutes remaining: $DIFF_MINUTES"

# Return exit code based on urgency
if [[ $DIFF_MINUTES -le 5 ]]; then
    echo "WARNING: Less than 5 minutes remaining!"
    exit 2
elif [[ $DIFF_MINUTES -le 10 ]]; then
    echo "CAUTION: Less than 10 minutes remaining"
    exit 1
else
    echo "Status: OK"
    exit 0
fi
