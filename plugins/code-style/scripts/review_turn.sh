#!/usr/bin/env bash
set -euo pipefail

readonly MAX_REVIEW_BYTES=200000

command -v jq >/dev/null || exit 0

hook_input=$(cat)
session_id=$(jq -r '.session_id // ""' <<<"$hook_input")
[[ -n $session_id ]] || exit 0

project_dir=${CLAUDE_PROJECT_DIR:-$PWD}
git_dir=$(git -C "$project_dir" rev-parse --absolute-git-dir 2>/dev/null) || exit 0
repository_root=$(git -C "$project_dir" rev-parse --show-toplevel)
session_dir="$git_dir/code-style/$session_id"
changed_files="$session_dir/changed-files"
turn_start_commit="$session_dir/turn-start-commit"
review_file="$session_dir/review.md"
rules_dir="$session_dir/rules"

start_turn() {
  mkdir -p "$session_dir"
  rm -f "$changed_files" "$review_file"
  git -C "$repository_root" rev-parse --verify --quiet HEAD >"$turn_start_commit" || true
}

end_session() {
  rm -rf "$session_dir"
}

turn_base() {
  local start_commit
  start_commit=$(cat "$turn_start_commit" 2>/dev/null || true)
  if [[ -n $start_commit ]]; then
    echo "$start_commit"
  else
    git -C "$repository_root" hash-object -t tree /dev/null
  fi
}

file_diff() {
  local path=$1
  if git -C "$repository_root" ls-files --error-unmatch -- "$path" >/dev/null 2>&1; then
    git -C "$repository_root" diff "$(turn_base)" -- "$path" 2>/dev/null || true
  elif [[ -f "$repository_root/$path" ]]; then
    git -C "$repository_root" diff --no-index -- /dev/null "$path" || true
  fi
}

created_commits() {
  git -C "$repository_root" reflog --format='%H%x09%gs' HEAD 2>/dev/null |
    awk -F '\t' '$2 ~ /^(commit|cherry-pick|revert)[ :(]/ { print $1 }' || true
}

turn_range() {
  local start_commit
  start_commit=$(cat "$turn_start_commit" 2>/dev/null || true)
  if [[ -n $start_commit ]]; then
    echo "$start_commit..HEAD"
  else
    echo HEAD
  fi
}

own_turn_commits() {
  git -C "$repository_root" rev-list "$(turn_range)" 2>/dev/null |
    awk 'NR == FNR { own[$1]; next } $1 in own' <(created_commits) - || true
}

turn_commits() {
  local commits
  [[ -f $turn_start_commit ]] || return 0
  commits=$(own_turn_commits)
  [[ -n $commits ]] || return 0
  git -C "$repository_root" log --no-walk=unsorted --stdin --format='commit %h%n%B' <<<"$commits" 2>/dev/null || true
}

write_review() {
  local path commits
  commits=$(turn_commits)
  if [[ -z $commits && ! -f $changed_files ]]; then
    rm -f "$review_file"
    return
  fi
  {
    printf "# Rules\n\n"
    cat "$rules_dir"/*.md 2>/dev/null || true
    printf "\n# Changes of this turn\n\n"
    if [[ -n $commits ]]; then
      printf '## Commit messages\n\n%s\n\n' "$commits"
    fi
    if [[ -f $changed_files ]]; then
      printf '## Diff\n\n'
      while IFS= read -r path; do
        file_diff "$path"
      done <"$changed_files"
    fi
  } | head -c "$MAX_REVIEW_BYTES" >"$review_file" || true
}

record_change() {
  local file_path relative_path
  mkdir -p "$session_dir"
  file_path=$(jq -r '.tool_input.file_path // ""' <<<"$hook_input")
  if [[ $file_path == "$repository_root"/* ]]; then
    relative_path=${file_path#"$repository_root"/}
    grep -qxF -- "$relative_path" "$changed_files" 2>/dev/null || echo "$relative_path" >>"$changed_files"
  fi
  write_review
}

case "${1:-}" in
  start-turn) start_turn ;;
  record) record_change ;;
  end-session) end_session ;;
  *) echo "Usage: review_turn.sh start-turn|record|end-session" >&2; exit 1 ;;
esac
