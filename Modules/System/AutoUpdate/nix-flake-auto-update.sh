#!/usr/bin/env bash
# Update flake inputs, rebuild, and commit/push flake.lock only after the
# rebuild succeeds. Used by nix-flake-auto-update.service (runs as root) and by
# the interactive command (runs as the repo user and uses sudo to rebuild).
# All configuration comes from AUTOUPDATE_* variables set by the NixOS module.
set -euo pipefail

action="${1:-switch}"
case "$action" in
  switch | boot | test | build) ;;
  *)
    echo "Usage: $(basename "$0") [switch|boot|test|build]" >&2
    exit 2
    ;;
esac

sudo_bin=/run/wrappers/bin/sudo

log() {
  printf '[%s] %s\n' "$(date --iso-8601=seconds)" "$*"
}

is_root() {
  [[ $EUID -eq 0 ]]
}

notify() {
  local title="$1"
  local body="$2"
  local urgency="$3"
  local extra_body="$4"

  if [[ "$AUTOUPDATE_NOTIFY" != "1" ]]; then
    return
  fi

  local base_cmd=("$AUTOUPDATE_NOTIFY_COMMAND")
  local cmd=("${base_cmd[@]}")
  local notify_user="$AUTOUPDATE_NOTIFY_USER"

  # As root, deliver into the user's session bus.
  if is_root && [[ -n "$notify_user" ]]; then
    local notify_uid=""
    if notify_uid="$(id -u "$notify_user" 2>/dev/null)"; then
      local runtime_dir="/run/user/$notify_uid"
      local bus_path="$runtime_dir/bus"
      if [[ -S "$bus_path" ]]; then
        cmd=(
          "$sudo_bin" -u "$notify_user"
          env
          XDG_RUNTIME_DIR="$runtime_dir"
          DBUS_SESSION_BUS_ADDRESS="unix:path=$bus_path"
          "${base_cmd[@]}"
        )
      fi
    fi
  fi

  local full_body="$body"
  if [[ -n "$extra_body" ]]; then
    full_body+=$'\n'
    full_body+="$extra_body"
  fi

  if [[ -n "$AUTOUPDATE_NOTIFY_APP" ]]; then
    cmd+=("--app-name" "$AUTOUPDATE_NOTIFY_APP")
  fi

  if [[ -n "$AUTOUPDATE_NOTIFY_ICON" ]]; then
    cmd+=("--icon" "$AUTOUPDATE_NOTIFY_ICON")
  fi

  if [[ -n "$AUTOUPDATE_NOTIFY_TIMEOUT" ]]; then
    cmd+=("--expire-time" "$AUTOUPDATE_NOTIFY_TIMEOUT")
  fi

  if [[ -n "$urgency" ]]; then
    cmd+=("--urgency" "$urgency")
  fi

  if [[ -n "$AUTOUPDATE_NOTIFY_EXTRA" ]]; then
    # shellcheck disable=SC2206
    local extra_args=($AUTOUPDATE_NOTIFY_EXTRA)
    cmd+=("${extra_args[@]}")
  fi

  cmd+=("$title" "$full_body")

  "${cmd[@]}" >/dev/null 2>&1 || true
}

repo="$AUTOUPDATE_REPO"
nix_targets="$AUTOUPDATE_NIX_TARGETS"
repo_user="$AUTOUPDATE_REPO_USER"
nixos_rebuild="$AUTOUPDATE_NIXOS_REBUILD"
allow_dirty="$AUTOUPDATE_GIT_ALLOW_DIRTY"

# Flake and git commands run as the repo owner so Nix's ownership checks and
# the user's git/ssh config apply.
run_repo_cmd() {
  if is_root && [[ -n "$repo_user" && "$repo_user" != "root" ]]; then
    "$sudo_bin" -u "$repo_user" -H -- "$@"
  else
    "$@"
  fi
}

run_rebuild() {
  if is_root || [[ "$action" == "build" ]]; then
    "$nixos_rebuild" "$@"
  else
    "$sudo_bin" "$nixos_rebuild" "$@"
  fi
}

if [[ -z "$repo" ]]; then
  echo "AUTOUPDATE_REPO not set" >&2
  exit 1
fi

if [[ ! -d "$repo" ]]; then
  echo "Repository path $repo not found" >&2
  exit 1
fi

cd "$repo"

lock_backup=""
rebuilt=0

cleanup() {
  if [[ -n "$lock_backup" && -f "$lock_backup" ]]; then
    rm -f "$lock_backup"
  fi
}
trap cleanup EXIT

backup_lock() {
  if [[ -f "flake.lock" ]]; then
    lock_backup="$(mktemp --tmpdir auto-update-lock.XXXXXX)"
    cp flake.lock "$lock_backup"
  fi
}

restore_lock() {
  if [[ -n "$lock_backup" && -f "$lock_backup" ]]; then
    cp "$lock_backup" flake.lock
    return
  fi
  run_repo_cmd git checkout -- flake.lock >/dev/null 2>&1 || true
}

failure() {
  local message="$1"
  log "Failure: $message"
  if [[ "$rebuilt" == "1" ]]; then
    # The system already runs the new lock; keep it so the tree matches.
    message+=" (system was rebuilt; flake.lock left uncommitted)"
  else
    restore_lock
  fi
  notify "Nix auto update" "Update failed" "critical" "$message"
  exit 1
}

if [[ "$allow_dirty" != "1" ]]; then
  if [[ -n "$(run_repo_cmd git status --porcelain --untracked-files=all)" ]]; then
    failure "git working tree is dirty"
  fi
fi

log "Starting flake update ($action)"
notify "Nix auto update" "Update started" "normal" "NixOS: ${nix_targets:-none}"

backup_lock

log "Running nix flake update"
if ! run_repo_cmd nix flake update; then
  failure "flake update failed"
fi

for target in $nix_targets; do
  log "Running nixos-rebuild $action for $target"
  if ! run_rebuild "$action" --flake "$repo#$target"; then
    failure "nixos-rebuild $action failed for $target"
  fi
done
rebuilt=1

committed=0
if run_repo_cmd git diff --quiet -- flake.lock; then
  log "No lockfile changes detected"
else
  commit_message="$AUTOUPDATE_GIT_MESSAGE $(date --iso-8601=seconds)"
  # Commit only flake.lock, leaving any other work in the tree untouched.
  # The pre-commit format hook checks the whole tree, so skip it here.
  if ! run_repo_cmd git commit --no-verify -m "$commit_message" -- flake.lock; then
    failure "git commit failed"
  fi
  committed=1
  log "Committed lockfile update"
fi

push_result="skipped"
if [[ "$AUTOUPDATE_GIT_PUSH" == "1" && "$committed" == "1" ]]; then
  remote="$AUTOUPDATE_GIT_REMOTE"
  branch="$AUTOUPDATE_GIT_BRANCH"
  if [[ -z "$branch" ]]; then
    branch="$(run_repo_cmd git rev-parse --abbrev-ref HEAD)"
  fi
  log "Pushing to $remote $branch"
  if run_repo_cmd git push "$remote" "$branch"; then
    push_result="succeeded"
  else
    push_result="failed"
  fi
fi

summary="nixos-rebuild $action completed. Git push $push_result."
log "$summary"
if [[ "$push_result" == "failed" ]]; then
  notify "Nix auto update" "Update applied, but git push failed" "critical" "$summary"
else
  notify "Nix auto update" "Update succeeded" "normal" "$summary"
fi
