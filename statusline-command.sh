#!/bin/bash

# Read JSON input from stdin
input=$(cat)

# DEBUG: Save input to file for inspection
echo "$input" > /tmp/claude-statusline-debug.json

# Extract basic info
current_dir=$(echo "$input" | jq -r '.workspace.current_dir')
model_name=$(echo "$input" | jq -r '.model.display_name')
output_style=$(echo "$input" | jq -r '.output_style.name // empty')

# Extract current context active tokens (sum of all input types in current_usage)
input_tokens=$(echo "$input" | jq -r '.context_window.current_usage.input_tokens // 0')
cache_creation_tokens=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
cache_read_tokens=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')

# Calculate total active context tokens
active_context_tokens=$((input_tokens + cache_creation_tokens + cache_read_tokens))

# Change to current directory and get git info
cd "$current_dir" 2>/dev/null || exit 0

git_branch=$(git -c core.fileMode=false branch --show-current 2>/dev/null)
git_dirty=''

if [ -n "$git_branch" ]; then
  if ! git -c core.fileMode=false diff --quiet 2>/dev/null || \
     ! git -c core.fileMode=false diff --cached --quiet 2>/dev/null; then
    git_dirty=' ✗'
  fi
fi

# Extract cost info
total_cost=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')

# Build status line (agnoster theme style)
# Format: dir ⎇ branch✗ [model] active:12.5k [$1.39]

# Directory segment (blue background, black text)
printf "\033[30;44m %s \033[0m" "$(basename "$current_dir")"

# Git branch segment (green if clean, yellow if dirty)
if [ -n "$git_branch" ]; then
  if [ -n "$git_dirty" ]; then
    printf "\033[30;43m ⎇ %s%s \033[0m" "$git_branch" "$git_dirty"
  else
    printf "\033[30;42m ⎇ %s \033[0m" "$git_branch"
  fi
fi

# Model info (magenta)
printf " \033[35m[%s]\033[0m" "$model_name"

# Current active context tokens (cyan)
if [ "$active_context_tokens" -gt 0 ]; then
  active_tokens_k=$(awk "BEGIN {printf \"%.1f\", $active_context_tokens/1000}")
  printf " \033[36mactive:%sk\033[0m" "$active_tokens_k"
fi

# Output style (if not default)
if [ -n "$output_style" ] && [ "$output_style" != "default" ]; then
  printf " \033[36m{%s}\033[0m" "$output_style"
fi

# Cost info (dim gray)
if [ -n "$total_cost" ] && [ "$total_cost" != "null" ] && [ "$total_cost" != "empty" ]; then
  printf " \033[90m[\$%.2f]\033[0m" "$total_cost"
fi

echo
