#!/bin/bash

# Read JSON input from stdin
input=$(cat)

# Parse all fields in one jq call
IFS=$'\x1f' read -r cwd model model_id used effort five_pct seven_pct < <(
    echo "$input" | jq -r '[
        .workspace.current_dir,
        .model.display_name,
        (.model.id // ""),
        ((.context_window.used_percentage // "") | tostring),
        (.effort.level // ""),
        ((.rate_limits.five_hour.used_percentage // "") | tostring),
        ((.rate_limits.seven_day.used_percentage // "") | tostring)
    ] | join("\u001f")'
)

# ANSI colors
cyan="\033[36m"
yellow="\033[33m"
magenta="\033[35m"
green="\033[32m"
blue="\033[34m"
reset="\033[0m"

# Short hostname (strip any domain suffix)
host=$(hostname 2>/dev/null)
host=${host%%.*}

# Project name (last path segment)
proj=$(basename "$cwd")

# Git branch in [brackets], with * when dirty
branch_section=""
if git -C "$cwd" --no-optional-locks rev-parse --git-dir > /dev/null 2>&1; then
    branch=$(git -C "$cwd" --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
    [ "$branch" = "HEAD" ] && branch="detached"
    git -C "$cwd" --no-optional-locks diff-index --quiet HEAD -- 2>/dev/null || branch="${branch}*"
    branch_section=" ${blue}[${branch}]${reset}"
fi

# Shorten model: "Claude Sonnet 4.6 20251022" -> "Sonnet 4.6"
short_model=$(echo "$model" | sed 's/^Claude //; s/ [0-9]\{8\}$//')

ctx_section=""
[ -n "$used" ] && [ "$used" != "null" ] && ctx_section=" | ctx:${used}%"

# Reasoning effort (absent on models that don't support it)
effort_section=""
[ -n "$effort" ] && [ "$effort" != "null" ] && effort_section=" | ${magenta}${effort}${reset}"

# Rate-limit usage (the numbers /usage shows; absent on API billing)
usage_parts=""
[ -n "$five_pct" ]  && [ "$five_pct" != "null" ]  && usage_parts="5h $(printf '%.0f' "$five_pct")%"
[ -n "$seven_pct" ] && [ "$seven_pct" != "null" ] && usage_parts="${usage_parts:+$usage_parts }7d $(printf '%.0f' "$seven_pct")%"
usage_section=""
[ -n "$usage_parts" ] && usage_section=" | ${green}${usage_parts}${reset}"

echo -e "${cyan}${host}${reset} | ${proj}${branch_section}${ctx_section} | ${yellow}${short_model}${reset}${effort_section}${usage_section}"
