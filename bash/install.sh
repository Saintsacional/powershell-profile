#!/usr/bin/env bash
set -eu

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source_profile="$script_dir/.bashrc"
config_root="${XDG_CONFIG_HOME:-$HOME/.config}/powershell-profile"
installed_profile="$config_root/bashrc"
user_bashrc="$HOME/.bashrc"

if [[ ! -f $source_profile ]]; then
    printf 'Bash profile not found: %s\n' "$source_profile" >&2
    exit 1
fi

mkdir -p -- "$config_root"
if [[ -f $installed_profile ]] && ! cmp -s -- "$source_profile" "$installed_profile"; then
    installed_backup="$installed_profile.$(date +%Y%m%d-%H%M%S).bak"
    if [[ -e $installed_backup ]]; then
        installed_backup="$installed_profile.$(date +%Y%m%d-%H%M%S)-$$.bak"
    fi
    cp -- "$installed_profile" "$installed_backup"
    printf 'Backed up existing installed profile to: %s\n' "$installed_backup"
fi
cp -- "$source_profile" "$installed_profile"

printf -v source_line 'source %q' "$installed_profile"
if [[ -f $user_bashrc ]] && grep -Fqx -- "$source_line" "$user_bashrc"; then
    printf 'Bash profile is already installed and up to date: %s\n' "$installed_profile"
    exit 0
fi

if [[ -f $user_bashrc ]]; then
    backup="$user_bashrc.$(date +%Y%m%d-%H%M%S).bak"
    if [[ -e $backup ]]; then
        backup="$user_bashrc.$(date +%Y%m%d-%H%M%S)-$$.bak"
    fi
    cp -- "$user_bashrc" "$backup"
    printf 'Backed up existing Bash config to: %s\n' "$backup"
fi

{
    printf '\n# Berserk-themed Git prompt (installed by powershell-profile)\n'
    printf '%s\n' "$source_line"
} >> "$user_bashrc"

printf 'Installed Bash profile: %s\n' "$installed_profile"
printf 'Open a new Bash session, or run: source ~/.bashrc\n'
