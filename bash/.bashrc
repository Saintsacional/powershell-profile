# Git-aware Bash profile with a Berserk-inspired red, gold, and charcoal prompt.
# Works in Git Bash and WSL; uses only the Git CLI and Bash built-ins.

# Match the PowerShell profile's default starting directory when available.
if [[ -d /c/workspace ]]; then
    cd -- /c/workspace 2>/dev/null || true
elif [[ -d /mnt/c/workspace ]]; then
    cd -- /mnt/c/workspace 2>/dev/null || true
fi

_BERSERK_RED=$'\033[31m'
_BERSERK_GOLD=$'\033[33m'
_BERSERK_DIM=$'\033[90m'
_BERSERK_RESET=$'\033[0m'

# Keep `ls --color` in the same palette. Replace its default blue foregrounds
# with red and green directory backgrounds with orange.
_berserk_ls_colors=''
IFS=: read -r -a _berserk_ls_entries <<< "${LS_COLORS:-}"
for _berserk_ls_entry in "${_berserk_ls_entries[@]}"; do
    case ${_berserk_ls_entry%%=*} in
        di|ow|tw|st|ln|or|mi|ex) continue ;;
    esac
    [[ -n $_berserk_ls_entry ]] && _berserk_ls_colors="${_berserk_ls_colors:+${_berserk_ls_colors}:}${_berserk_ls_entry}"
done
_BERSERK_ORANGE='38;2;255;165;0'
_BERSERK_RED_LS='01;31'
_BERSERK_RED_ON_ORANGE='1;38;2;128;0;0;48;2;255;165;0'
_berserk_ls_overrides="di=${_BERSERK_RED_LS}:ow=${_BERSERK_RED_ON_ORANGE}:tw=${_BERSERK_RED_ON_ORANGE}:st=${_BERSERK_RED_ON_ORANGE}:ln=${_BERSERK_RED_LS}:or=${_BERSERK_RED_LS}:mi=${_BERSERK_RED_LS}:ex=${_BERSERK_ORANGE}"
export LS_COLORS="${_berserk_ls_colors:+${_berserk_ls_colors}:}${_berserk_ls_overrides}"
unset _berserk_ls_colors _berserk_ls_entries _berserk_ls_entry _berserk_ls_overrides _BERSERK_ORANGE _BERSERK_RED_LS _BERSERK_RED_ON_ORANGE

# Read-only, quick status for each prompt: skip untracked scans and submodules.
__berserk_update_prompt() {
    local cwd root git_status header branch status_rows line code
    local staged=0 changed=0 conflicts=0 changes='' divergence=''
    cwd=$PWD
    root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || root=''

    # Bash prompt escapes keep the ANSI color sequences from confusing Readline.
    local p_red='\[\033[31m\]' p_gold='\[\033[33m\]' p_dim='\[\033[90m\]' p_reset='\[\033[0m\]'
    PS1="${p_dim}PS ${cwd}${p_reset}"

    if [[ -n $root ]]; then
        git_status=$(git -C "$root" status --short --branch --untracked-files=no 2>/dev/null) || git_status=''
        if [[ -n $git_status ]]; then
            header=${git_status%%$'\n'*}
            branch=${header#\#\# }
            if [[ $branch == *...* ]]; then branch=${branch%%...*}; fi
            if [[ $branch == *' ['* ]]; then branch=${branch%% \[*}; fi
            if [[ $branch == 'HEAD (no branch)' ]]; then
                branch="detached@$(git -C "$root" rev-parse --short HEAD 2>/dev/null)"
                [[ $branch == detached@ ]] && branch='detached'
            fi

            if [[ $git_status == *$'\n'* ]]; then
                status_rows=${git_status#*$'\n'}
                while IFS= read -r line; do
                    [[ ${#line} -ge 2 ]] || continue
                    code=${line:0:2}
                    case $code in
                        '??') continue ;;
                        *U*|AA|DD) conflicts=$((conflicts + 1)); continue ;;
                    esac
                    [[ ${code:0:1} != ' ' ]] && staged=$((staged + 1))
                    [[ ${code:1:1} != ' ' ]] && changed=$((changed + 1))
                done <<< "$status_rows"
            fi

            PS1+=$'\n  '
            PS1+="${p_red}[${root##*/}]${p_reset}  ${p_gold}${branch}${p_reset}  ${p_dim}|${p_reset}  "
            if (( staged || changed || conflicts )); then
                (( staged )) && changes+="+${staged} staged  "
                (( changed )) && changes+="~${changed} modified  "
                (( conflicts )) && changes+="!${conflicts} conflicts  "
                changes=${changes%  }
                PS1+="${p_red}${changes}${p_reset}"
            else
                PS1+="${p_gold}tracked clean${p_reset}"
            fi

            if [[ $header == *'['*']'* ]]; then
                divergence=${header#*\[}
                divergence=${divergence%%\]*}
                case $divergence in
                    ahead*|behind*) divergence=${divergence//, / }; PS1+="  ${p_gold}${divergence}${p_reset}" ;;
                esac
            fi
        fi
    fi

    PS1+=$'\n'"${p_red}>${p_reset} "
    return 0
}

# Full report, including untracked files and recursive submodule branches.
gs() {
    local root branch upstream divergence ahead behind status line code
    local staged=0 changed=0 untracked=0 conflicts=0
    local sub_status entry marker sub_path sub_root sub_branch sub_dirty color
    root=$(git rev-parse --show-toplevel 2>/dev/null) || root=''
    if [[ -z $root ]]; then
        printf '%sNot inside a Git repository.%s\n' "$_BERSERK_DIM" "$_BERSERK_RESET"
        return 0
    fi

    branch=$(git -C "$root" symbolic-ref --quiet --short HEAD 2>/dev/null) || branch=''
    if [[ -z $branch ]]; then
        branch="detached@$(git -C "$root" rev-parse --short HEAD 2>/dev/null)"
    fi

    status=$(git -C "$root" status --porcelain=v1 --untracked-files=all 2>/dev/null)
    while IFS= read -r line; do
        [[ ${#line} -ge 2 ]] || continue
        code=${line:0:2}
        case $code in
            '??') untracked=$((untracked + 1)); continue ;;
            *U*|AA|DD) conflicts=$((conflicts + 1)); continue ;;
        esac
        [[ ${code:0:1} != ' ' ]] && staged=$((staged + 1))
        [[ ${code:1:1} != ' ' ]] && changed=$((changed + 1))
    done <<< "$status"

    printf '%sRepository :%s %s\n' "$_BERSERK_RED" "$_BERSERK_RESET" "$root"
    printf '%sBranch     :%s %s\n' "$_BERSERK_GOLD" "$_BERSERK_RESET" "$branch"
    upstream=$(git -C "$root" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null) || upstream=''
    if [[ -n $upstream ]]; then
        divergence=$(git -C "$root" rev-list --left-right --count 'HEAD...@{upstream}' 2>/dev/null) || divergence=''
        read -r ahead behind <<< "$divergence"
        printf '%sUpstream   :%s %s  (ahead %s, behind %s)\n' "$_BERSERK_GOLD" "$_BERSERK_RESET" "$upstream" "${ahead:-0}" "${behind:-0}"
    else
        printf '%sUpstream   :%s none configured\n' "$_BERSERK_DIM" "$_BERSERK_RESET"
    fi
    printf 'Working tree: %s staged, %s modified, %s untracked, %s conflicts\n' "$staged" "$changed" "$untracked" "$conflicts"
    git -C "$root" status --short --branch

    sub_status=$(git -C "$root" submodule status --recursive 2>/dev/null)
    if [[ -n $sub_status ]]; then
        printf '%sSubmodules:%s\n' "$_BERSERK_RED" "$_BERSERK_RESET"
        while IFS= read -r entry; do
            [[ $entry =~ ^([[:space:]+U-])([[:xdigit:]]+)[[:space:]]+(.+)$ ]] || continue
            marker=${BASH_REMATCH[1]}
            sub_path=${BASH_REMATCH[3]}
            sub_path=${sub_path% (*}
            sub_root="$root/$sub_path"
            if [[ $marker == '-' ]]; then
                printf '  %s [%suninitialized%s]\n' "$sub_path" "$_BERSERK_GOLD" "$_BERSERK_RESET"
                continue
            fi
            sub_branch=$(git -C "$sub_root" symbolic-ref --quiet --short HEAD 2>/dev/null) || sub_branch=''
            if [[ -z $sub_branch ]]; then
                sub_branch="detached@$(git -C "$sub_root" rev-parse --short HEAD 2>/dev/null)"
                [[ $sub_branch == detached@ ]] && sub_branch='unavailable'
            fi
            sub_dirty=$(git -C "$sub_root" status --porcelain --untracked-files=normal 2>/dev/null)
            color=$_BERSERK_GOLD
            [[ $marker == '+' || $marker == 'U' || -n $sub_dirty ]] && color=$_BERSERK_RED
            printf '  %s [%s]%s' "$sub_path" "$sub_branch" "$color"
            [[ $marker == '+' ]] && printf ' (commit differs from recorded gitlink)'
            [[ $marker == 'U' ]] && printf ' (merge conflict)'
            [[ -n $sub_dirty ]] && printf ' *dirty*'
            printf '%s\n' "$_BERSERK_RESET"
        done <<< "$sub_status"
    else
        printf '%sSubmodules : none%s\n' "$_BERSERK_DIM" "$_BERSERK_RESET"
    fi
}

alias gst='gs'

# Retain an existing prompt hook if this file is sourced into a configured shell.
if [[ ${PROMPT_COMMAND:-} != *__berserk_update_prompt* ]]; then
    if [[ -n ${PROMPT_COMMAND:-} ]]; then
        PROMPT_COMMAND="__berserk_update_prompt; ${PROMPT_COMMAND}"
    else
        PROMPT_COMMAND='__berserk_update_prompt'
    fi
fi
