#!/usr/bin/env bash
cat "${CLAUDE_PLUGIN_ROOT}"/rules/*.md

session_id=$(sed -n 's/.*"session_id" *: *"\([^"]*\)".*/\1/p' | head -n 1)
[[ -n $session_id ]] || exit 0
git_dir=$(git -C "${CLAUDE_PROJECT_DIR:-$PWD}" rev-parse --absolute-git-dir 2>/dev/null) || exit 0
plugin_name=$(sed -n 's/.*"name" *: *"\([^"]*\)".*/\1/p' "${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json" | head -n 1)

rules_dir="$git_dir/code-style/$session_id/rules"
mkdir -p "$rules_dir"
for rule_file in "${CLAUDE_PLUGIN_ROOT}"/rules/*.md; do
  cp "$rule_file" "$rules_dir/$plugin_name-$(basename "$rule_file")"
done
