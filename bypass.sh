#!/bin/bash

################################################################################################################################
##  IMPORTANT: Make sure you have AWS CLI installed and configured. You can install it with:                                ##
##  curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"                                      ##
##  unzip awscliv2.zip && sudo ./aws/install                                                                                ##
################################################################################################################################

# AWS IAM user and config target_profile to use
user='First.Name' # Your AWS username
read -p "Target AWS CLI Account Profile: " target_profile_name
role_name='GroupAccess-Developers-Orchestration' # Your role in the target account
source_profile='nice-identity-root' # This may be 'nice-identity' or 'default' depending on how you configured AWS CLI
main_iam_acct_num='736763050260' # This should be the nice-identity account number
default_region='us-west-2' # Default region for where your CLI session lives.

# Account mapping
case "$target_profile_name" in
    ic-sandbox)
        target_account_num="197353405550"
        ;;
    ic-dev)
        target_account_num="300813158921"
        ;;
    ic-test)
        target_account_num="265671366761"
        ;;
    ic-staging)
        target_account_num="545209810301"
        ;;
    ic-prod)
        target_account_num="737494165703"
        ;;
    wfodev)
        target_account_num="934137132601"
        ;;
    wfotest)
        target_account_num="557414474363"
        ;;
    wfostaging)
        target_account_num="946153222386"
        ;;
    wfoprod)
        target_account_num="918987959928"
        ;;
    ic-perf)
        target_account_num="150598861634"
        ;;
    *)
        read -p "AWS CLI Profile Not Found. Enter account number: " target_account_num
        ;;
esac

# ========================================
# |         Account Alias Numbers        |
# ========================================
# ic-dev              |   300813158921
# ----------------------------------------
# ic-test             |   265671366761
# ----------------------------------------
# ic-staging          |   545209810301
# ----------------------------------------
# ic-prod             |   737494165703
# ----------------------------------------
# ic-compliance-prod  |   751344753113
# ----------------------------------------
# nice-identity       |   736763050260
# ----------------------------------------
# nice-devops         |   369498121101
# ----------------------------------------
# nice-devops-sandbox |   032474939542
# ----------------------------------------

########################### DO NOT EDIT ANYTHING BELOW THIS LINE ###########################

echo "**********************************************************************************"
echo "This script will obtain temporary credentials for $target_profile_name and store them"
echo "in your AWS CLI configuration. This will allow certain programs (e.g., Visual Studio)"
echo "to access $target_profile_name through your $source_profile account."
echo "**********************************************************************************"

# Get MFA token from user
mfa_device="arn:aws:iam::${main_iam_acct_num}:mfa/${user}"
read -p "Enter MFA Code: " mfa_token
token_expiration_seconds=129600 # 36 Hours

# Piece together role information
target_role="arn:aws:iam::${target_account_num}:role/${role_name}"

# Get session token with MFA
token_creds=$(aws sts get-session-token \
    --serial-number "$mfa_device" \
    --duration-seconds "$token_expiration_seconds" \
    --token-code "$mfa_token" \
    --profile "$source_profile")

# Check if aws command executed successfully
if [ $? -eq 0 ]; then
    # Parse credentials using jq
    access_key=$(echo "$token_creds" | jq -r '.Credentials.AccessKeyId')
    secret_key=$(echo "$token_creds" | jq -r '.Credentials.SecretAccessKey')
    session_token=$(echo "$token_creds" | jq -r '.Credentials.SessionToken')

    echo "$access_key"
    echo "$secret_key"
    echo "$session_token"

    echo "Renewed AWS CLI Session with temporary credentials with MFA info..."

    # Pad credentials file with a new line to prevent cli from putting new profiles on existing lines
    creds_file="$HOME/.aws/credentials"
    if ! grep -q "$target_profile_name" "$creds_file" 2>/dev/null; then
        echo "" >> "$creds_file"
    fi

    # Set AWS credentials via CLI
    aws configure set aws_access_key_id "$access_key" --profile "${source_profile}-mfa-session"
    aws configure set aws_secret_access_key "$secret_key" --profile "${source_profile}-mfa-session"
    aws configure set aws_session_token "$session_token" --profile "${source_profile}-mfa-session"
    aws configure set region "$default_region" --profile "$target_profile_name"

    echo -e "\n$(date -u '+%Y-%m-%d %H:%M:%S') - Successfully cached token for $token_expiration_seconds seconds."
else
    echo "Failed to get session token. Please check your credentials and MFA code."
    exit 1
fi

# Loop for 36 hours, renewing credentials every 59 minutes
for ((hour=36; hour>0; hour--)); do
    echo -e "\nRenewing $target_profile_name access keys..."

    creds=$(aws sts assume-role \
        --role-arn "$target_role" \
        --role-session-name "$user" \
        --profile "${source_profile}-mfa-session" \
        --query "Credentials")

    # Check if aws command executed successfully
    if [ $? -eq 0 ]; then
        # Parse credentials using jq
        access_key=$(echo "$creds" | jq -r '.AccessKeyId')
        secret_key=$(echo "$creds" | jq -r '.SecretAccessKey')
        session_token=$(echo "$creds" | jq -r '.SessionToken')

        # Pad credentials file with a new line to prevent cli from putting new profiles on existing lines
        creds_file="$HOME/.aws/credentials"
        if ! grep -q "$target_profile_name" "$creds_file" 2>/dev/null; then
            echo "" >> "$creds_file"
        fi

        config_file="$HOME/.aws/config"
        if ! grep -q "$target_profile_name" "$config_file" 2>/dev/null; then
            echo "" >> "$config_file"
        fi

        # Set AWS credentials via CLI
        aws configure set aws_access_key_id "$access_key"
        aws configure set aws_secret_access_key "$secret_key"
        aws configure set aws_session_token "$session_token"
        aws configure set region "$default_region"

        # Write to credentials cache for credential_process
        # Assumed role credentials expire in 60 minutes
        expiration_time=$(date -u -d "+60 minutes" '+%Y-%m-%dT%H:%M:%SZ')
        cache_file="$HOME/.aws/credentials-cache.json"
        cat > "$cache_file" <<EOF
{
"Version": 1,
"AccessKeyId": "$access_key",
"SecretAccessKey": "$secret_key",
"SessionToken": "$session_token",
"Expiration": "$expiration_time"
}
EOF

        echo -e "\n$(date -u '+%Y-%m-%d %H:%M:%S') - $target_profile_name profile has been updated in ~/.aws/credentials."

        if [ $hour -eq 1 ]; then
            echo "Keep this window open to have your keys renewed every 59 minutes for the next $hour hour."
        else
            echo "Keep this window open to have your keys renewed every 59 minutes for the next $hour hours."
        fi

        sleep 3400
    else
        echo "Failed to assume role. Check your permissions and profile configuration."
        exit 1
    fi
done

echo "MFA token credentials have expired. Please restart this script."
