#!/usr/bin/env python3
"""
AWS Bedrock Authentication Script
Obtains temporary AWS credentials using MFA and keeps them refreshed.
Credentials are stored in AWS CLI profiles with a '-refresh' suffix for use by AWS CLI, AWS MCP, and Claude Code.
For example: 'ic-dev' profile credentials are stored in 'ic-dev-refresh'.
This script replicates the behavior of IAM_MFA-Bypass.ps1 but in Python.
Usage:
    # Manage profiles
    python claude-bedrock-auth.py --list-profiles
    python claude-bedrock-auth.py --add-profile ic-dev
    python claude-bedrock-auth.py --remove-profile ic-sandbox
    python claude-bedrock-auth.py --set-claude-code-profile ic-sandbox
    # Start refreshing credentials for all configured profiles
    python claude-bedrock-auth.py
    python claude-bedrock-auth.py --username Your.Name --role GroupAccess-Developers-ESC
"""
from __future__ import annotations
import argparse
import json
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path
# Constants
MAIN_IAM_ACCOUNT_NUM = "736763050260"  # nice-identity account
SOURCE_PROFILE = "nice-identity"
DEFAULT_REGION = "us-west-2"
TOKEN_EXPIRATION_SECONDS = 129600  # 36 hours
REFRESH_INTERVAL_SECONDS = 3540  # 59 minutes
TARGET_CREDENTIALS_PROFILE = "claude-code"  # Profile where we store credentials for Claude Code
CONFIG_FILE = Path.home() / ".claude-auth.json"  # Cache for username, profiles, role, claude-code profile
# Account mappings
ACCOUNT_MAPPINGS = {
    "ic-sandbox": "197353405550",
    "ic-dev": "300813158921",
    "ic-test": "265671366761",
    "ic-staging": "545209810301",
    "ic-prod": "737494165703",
    "wfodev": "934137132601",
    "wfotest": "557414474363",
    "wfostaging": "946153222386",
    "wfoprod": "918987959928",
}
 
def load_config() -> dict:
    """Load cached configuration from file."""
    if CONFIG_FILE.exists():
        try:
            return json.loads(CONFIG_FILE.read_text())
        except (json.JSONDecodeError, IOError):
            pass
    return {}
 
def save_config(username: str, profiles: list[str], role: str, claude_code_profile: str = None):
    """Save configuration to cache file."""
    config = load_config()  # Load existing to preserve claude_code_profile if not provided
    config.update({
        "username": username,
        "profiles": profiles,
        "role": role
    })
    if claude_code_profile is not None:
        config["claude_code_profile"] = claude_code_profile
    try:
        CONFIG_FILE.write_text(json.dumps(config, indent=2))
    except IOError as e:
        print(f"[WARN] Could not save config: {e}")
 
def add_profile_to_config(profile: str):
    """Add a profile to the config file."""
    config = load_config()
    profiles = config.get("profiles", [])
    if profile not in ACCOUNT_MAPPINGS:
        print(f"[ERROR] Unknown profile: {profile}")
        print(f"Valid profiles: {', '.join(ACCOUNT_MAPPINGS.keys())}")
        return False
    if profile in profiles:
        print(f"[INFO] Profile '{profile}' is already in the list")
        return True
    profiles.append(profile)
    config["profiles"] = profiles
    try:
        CONFIG_FILE.write_text(json.dumps(config, indent=2))
        print(f"[OK] Added profile: {profile}")
        return True
    except IOError as e:
        print(f"[ERROR] Could not save config: {e}")
        return False
 
def remove_profile_from_config(profile: str):
    """Remove a profile from the config file."""
    config = load_config()
    profiles = config.get("profiles", [])
    if profile not in profiles:
        print(f"[INFO] Profile '{profile}' is not in the list")
        return True
    profiles.remove(profile)
    config["profiles"] = profiles
    try:
        CONFIG_FILE.write_text(json.dumps(config, indent=2))
        print(f"[OK] Removed profile: {profile}")
        return True
    except IOError as e:
        print(f"[ERROR] Could not save config: {e}")
        return False
 
def set_claude_code_profile(profile: str):
    """Set which profile to use for the claude-code profile."""
    config = load_config()
    profiles = config.get("profiles", [])
    if profile not in ACCOUNT_MAPPINGS:
        print(f"[ERROR] Unknown profile: {profile}")
        print(f"Valid profiles: {', '.join(ACCOUNT_MAPPINGS.keys())}")
        return False
    if profile not in profiles:
        print(f"[WARN] Profile '{profile}' is not in the refresh list.")
        print(f"You should add it first with: --add-profile {profile}")
        return False
    config["claude_code_profile"] = profile
    try:
        CONFIG_FILE.write_text(json.dumps(config, indent=2))
        print(f"[OK] Set claude-code profile to: {profile}")
        print(f"    Credentials from '{profile}-refresh' will be copied to '{TARGET_CREDENTIALS_PROFILE}' profile")
        return True
    except IOError as e:
        print(f"[ERROR] Could not save config: {e}")
        return False
 
def list_profiles():
    """List all configured profiles."""
    config = load_config()
    profiles = config.get("profiles", [])
    username = config.get("username", "")
    role = config.get("role", "")
    claude_code_profile = config.get("claude_code_profile", "")
    print("=" * 70)
    print("AWS Authentication Configuration")
    print("=" * 70)
    print()
    if username:
        print(f"Username: {username}")
    else:
        print("Username: (not set)")
    if role:
        print(f"Role: {role}")
    else:
        print("Role: (not set)")
    print()
    if claude_code_profile:
        print(f"Claude Code profile: {claude_code_profile}")
        print(f"  (credentials from '{claude_code_profile}-refresh' are copied to '{TARGET_CREDENTIALS_PROFILE}')")
    else:
        print(f"Claude Code profile: (not set)")
        print(f"  Use --set-claude-code-profile to configure")
    print()
    print("Profiles to refresh:")
    if profiles:
        for profile in profiles:
            account = ACCOUNT_MAPPINGS.get(profile, "unknown")
            marker = " <- Claude Code" if profile == claude_code_profile else ""
            print(f"  - {profile}-refresh (Account: {account}){marker}")
    else:
        print("  (none configured)")
    print()
    print("Available profiles:")
    for name, account in ACCOUNT_MAPPINGS.items():
        status = "X" if name in profiles else " "
        print(f"  [{status}] {name} (Account: {account})")
    print()
 
def run_aws_command(args: list[str], capture_output: bool = True) -> tuple[int, str, str]:
    """Run an AWS CLI command and return exit code, stdout, stderr."""
    try:
        result = subprocess.run(
            ["aws"] + args,
            capture_output=capture_output,
            text=True,
            timeout=30
        )
        return result.returncode, result.stdout, result.stderr
    except subprocess.TimeoutExpired:
        return -1, "", "Command timed out"
    except FileNotFoundError:
        return -1, "", "AWS CLI not found. Please install it first."
 
def get_session_token(username: str, mfa_token: str) -> dict | None:
    """Get session token using MFA."""
    mfa_device = f"arn:aws:iam::{MAIN_IAM_ACCOUNT_NUM}:mfa/{username}"
    exit_code, stdout, stderr = run_aws_command([
        "sts", "get-session-token",
        "--serial-number", mfa_device,
        "--duration-seconds", str(TOKEN_EXPIRATION_SECONDS),
        "--token-code", mfa_token,
        "--profile", SOURCE_PROFILE
    ])
    if exit_code != 0:
        print(f"[ERROR] Failed to get session token: {stderr}")
        return None
    try:
        return json.loads(stdout)
    except json.JSONDecodeError:
        print(f"[ERROR] Invalid JSON response: {stdout}")
        return None
 
def assume_role(target_account: str, role_name: str, username: str, session_profile: str) -> dict | None:
    """Assume role using the MFA session credentials."""
    target_role = f"arn:aws:iam::{target_account}:role/{role_name}"
    exit_code, stdout, stderr = run_aws_command([
        "sts", "assume-role",
        "--role-arn", target_role,
        "--role-session-name", username,
        "--profile", session_profile,
        "--query", "Credentials"
    ])
    if exit_code != 0:
        print(f"[ERROR] Failed to assume role: {stderr}")
        return None
    try:
        return json.loads(stdout)
    except json.JSONDecodeError:
        print(f"[ERROR] Invalid JSON response: {stdout}")
        return None
 
def configure_credentials(access_key: str, secret_key: str, session_token: str,
                         profile: str = None, region: str = None):
    """Set AWS credentials using aws configure."""
    profile_args = ["--profile", profile] if profile else []
    run_aws_command(["configure", "set", "aws_access_key_id", access_key] + profile_args)
    run_aws_command(["configure", "set", "aws_secret_access_key", secret_key] + profile_args)
    run_aws_command(["configure", "set", "aws_session_token", session_token] + profile_args)
    if region:
        run_aws_command(["configure", "set", "region", region] + profile_args)
 
def ensure_credentials_file_newline():
    """Ensure credentials file ends with newline to prevent profile corruption."""
    creds_file = Path.home() / ".aws" / "credentials"
    if creds_file.exists():
        content = creds_file.read_text()
        if content and not content.endswith("\n"):
            creds_file.write_text(content + "\n")
 
def main():
    parser = argparse.ArgumentParser(
        description="AWS Bedrock Authentication - MFA credential manager"
    )
    parser.add_argument("--username", "-u", help="Your AWS IAM username (e.g., Spencer.Holman)")
    parser.add_argument("--role", "-r", help="IAM role to assume (e.g., GroupAccess-Developers-ESC)")
    parser.add_argument("--mfa", "-m", help="MFA token code (will prompt if not provided)")
    # Profile management
    parser.add_argument("--add-profile", help="Add a profile to the refresh list")
    parser.add_argument("--remove-profile", help="Remove a profile from the refresh list")
    parser.add_argument("--set-claude-code-profile", help="Set which profile to use for claude-code")
    parser.add_argument("--list-profiles", action="store_true", help="List configured profiles")
    args = parser.parse_args()
    # Handle profile management commands
    if args.list_profiles:
        list_profiles()
        sys.exit(0)
    if args.add_profile:
        success = add_profile_to_config(args.add_profile)
        sys.exit(0 if success else 1)
    if args.remove_profile:
        success = remove_profile_from_config(args.remove_profile)
        sys.exit(0 if success else 1)
    if args.set_claude_code_profile:
        success = set_claude_code_profile(args.set_claude_code_profile)
        sys.exit(0 if success else 1)
    print("=" * 70)
    print("AWS Bedrock Authentication")
    print("=" * 70)
    print()
    print(f"This script will obtain temporary credentials and store them in")
    print(f"AWS CLI profiles with a '-refresh' suffix (e.g., 'ic-dev-refresh').")
    print(f"Keep this window open to auto-refresh credentials every 59 minutes.")
    print()
    # Load cached config
    cached = load_config()
    cached_username = cached.get("username", "")
    cached_profiles = cached.get("profiles", [])
    cached_role = cached.get("role", "GroupAccess-Developers-ESC")
    cached_claude_code_profile = cached.get("claude_code_profile", "")
    # Get username
    username = args.username
    if not username:
        if cached_username:
            username = input(f"Enter your AWS IAM username [{cached_username}]: ").strip() or cached_username
        else:
            username = input("Enter your AWS IAM username (e.g., Spencer.Holman): ").strip()
        if not username:
            print("[ERROR] Username is required")
            sys.exit(1)
    # Get role name
    role_name = args.role
    if not role_name:
        role_name = input(f"Enter IAM role [{cached_role}]: ").strip() or cached_role
    # Get profiles to refresh
    profiles_to_refresh = cached_profiles
    if not profiles_to_refresh:
        print()
        print("[WARN] No profiles configured to refresh!")
        print("Use --add-profile to add profiles, or --list-profiles to see available profiles.")
        print()
        print("Would you like to add a profile now? (y/n): ", end="")
        response = input().strip().lower()
        if response == "y":
            print("\nAvailable profiles:")
            for name in ACCOUNT_MAPPINGS.keys():
                print(f"  - {name}")
            print()
            profile = input("Enter profile to add: ").strip()
            if profile in ACCOUNT_MAPPINGS:
                profiles_to_refresh = [profile]
            else:
                print(f"[ERROR] Unknown profile: {profile}")
                sys.exit(1)
        else:
            sys.exit(1)
    # Validate all profiles
    for profile in profiles_to_refresh:
        if profile not in ACCOUNT_MAPPINGS:
            print(f"[ERROR] Unknown profile in config: {profile}")
            print(f"Valid profiles: {', '.join(ACCOUNT_MAPPINGS.keys())}")
            sys.exit(1)
    # Get MFA token
    mfa_token = args.mfa
    if not mfa_token:
        mfa_token = input("\nEnter MFA code: ").strip()
        if not mfa_token:
            print("[ERROR] MFA code is required")
            sys.exit(1)
    # Save config for next time
    save_config(username, profiles_to_refresh, role_name)
    print()
    print(f"Username: {username}")
    print(f"Role: {role_name}")
    print(f"Profiles to refresh:")
    for profile in profiles_to_refresh:
        account = ACCOUNT_MAPPINGS[profile]
        marker = " <- Claude Code" if profile == cached_claude_code_profile else ""
        print(f"  - {profile}-refresh (Account: {account}){marker}")
    if cached_claude_code_profile:
        print(f"\nCredentials from '{cached_claude_code_profile}-refresh' will be copied to '{TARGET_CREDENTIALS_PROFILE}' profile")
    print()
    # Step 1: Get session token with MFA
    print("Getting MFA session token...")
    token_response = get_session_token(username, mfa_token)
    if not token_response:
        sys.exit(1)
    creds = token_response.get("Credentials", {})
    if not creds:
        print("[ERROR] No credentials in response")
        sys.exit(1)
    # Store MFA session credentials
    session_profile = f"{SOURCE_PROFILE}-mfa-session-refresh"
    ensure_credentials_file_newline()
    configure_credentials(
        creds["AccessKeyId"],
        creds["SecretAccessKey"],
        creds["SessionToken"],
        profile=session_profile
    )
    print(f"[OK] MFA session cached to profile '{session_profile}' (valid for {TOKEN_EXPIRATION_SECONDS // 3600} hours)")
    print()
    # Step 1.5: Set claude-code profile if not already set
    if not cached_claude_code_profile:
        print("Configure Claude Code profile:")
        print("Which profile should be used for Claude Code?")
        for i, profile in enumerate(profiles_to_refresh, 1):
            print(f"  {i}. {profile}")
        print()
        choice = input("Enter your choice (number or profile name): ").strip()
        # Try to match by number or name
        selected_profile = None
        try:
            index = int(choice) - 1
            if 0 <= index < len(profiles_to_refresh):
                selected_profile = profiles_to_refresh[index]
        except ValueError:
            if choice in profiles_to_refresh:
                selected_profile = choice
        if selected_profile:
            config = load_config()
            config["claude_code_profile"] = selected_profile
            try:
                CONFIG_FILE.write_text(json.dumps(config, indent=2))
                cached_claude_code_profile = selected_profile
                print(f"[OK] Claude Code profile set to: {selected_profile}")
                print(f"    Credentials from '{selected_profile}-refresh' will be copied to '{TARGET_CREDENTIALS_PROFILE}' profile")
            except IOError as e:
                print(f"[WARN] Could not save claude-code profile: {e}")
        else:
            print("[WARN] Invalid choice. Claude Code profile not set.")
        print()
    # Step 2: Loop refreshing role credentials for all profiles every 59 minutes
    hours_remaining = 36
    while hours_remaining > 0:
        timestamp = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
        print(f"[{timestamp}] Refreshing credentials for {len(profiles_to_refresh)} profile(s)...")
        print()
        # Reload claude_code_profile from config in case it was just set
        cached_config = load_config()
        cached_claude_code_profile = cached_config.get("claude_code_profile", "")
        all_success = True
        profile_credentials = {}  # Store credentials for each profile
        for profile in profiles_to_refresh:
            target_account = ACCOUNT_MAPPINGS[profile]
            print(f"  Assuming role {role_name} in {profile}...")
            role_creds = assume_role(target_account, role_name, username, session_profile)
            if not role_creds:
                print(f"  [ERROR] Failed to assume role for {profile}. MFA session may have expired.")
                all_success = False
                continue
            # Store credentials in a new profile with -refresh suffix
            refresh_profile = f"{profile}-refresh"
            ensure_credentials_file_newline()
            configure_credentials(
                role_creds["AccessKeyId"],
                role_creds["SecretAccessKey"],
                role_creds["SessionToken"],
                profile=refresh_profile,
                region=DEFAULT_REGION
            )
            # Save credentials for potential copy to claude-code profile
            profile_credentials[profile] = role_creds
            print(f"  [OK] Profile '{refresh_profile}' updated")
        # Copy designated profile to claude-code profile
        if all_success and cached_claude_code_profile and cached_claude_code_profile in profile_credentials:
            print()
            source_profile = f"{cached_claude_code_profile}-refresh"
            print(f"  Copying '{source_profile}' credentials to '{TARGET_CREDENTIALS_PROFILE}' profile...")
            creds = profile_credentials[cached_claude_code_profile]
            ensure_credentials_file_newline()
            configure_credentials(
                creds["AccessKeyId"],
                creds["SecretAccessKey"],
                creds["SessionToken"],
                profile=TARGET_CREDENTIALS_PROFILE,
                region=DEFAULT_REGION
            )
            print(f"  [OK] Profile '{TARGET_CREDENTIALS_PROFILE}' updated")
        if not all_success:
            print()
            print("[ERROR] Some profiles failed to refresh. Check errors above.")
            break
        print()
        if hours_remaining == 1:
            print(f"Credentials will auto-refresh for {hours_remaining} more hour.")
        else:
            print(f"Credentials will auto-refresh for {hours_remaining} more hours.")
        print(f"Next refresh in 59 minutes. Keep this window open.")
        print()
        hours_remaining -= 1
        if hours_remaining > 0:
            try:
                time.sleep(REFRESH_INTERVAL_SECONDS)
            except KeyboardInterrupt:
                print("\n\nInterrupted by user. Credentials are still valid until they expire.")
                sys.exit(0)
    print()
    print("MFA session has expired. Please restart this script.")
    input("Press Enter to exit...")
 
if __name__ == "__main__":
    main()