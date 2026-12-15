#!/usr/bin/env bash
# Opt in once per repo-linked installation. Git adds 0/1 or rebase/amend.
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
cd "$root"
case "${1:-}" in
    --disable)
        git config --local --remove-section hook.inir-families
        exit ;;
    --hook)
        [[ "${2:-}" == 0 || "${2:-}" == rebase ]] || exit 0
        # A Git hook inherits paths belonging to the parent repository. The
        # builder initializes a separate repository for the pinned Hub source.
        mapfile -t git_vars < <(git rev-parse --local-env-vars)
        unset "${git_vars[@]}"
        exec </dev/null ;;
    --enable|'') ;;
    *) echo "Usage: $0 [--enable|--disable]" >&2; exit 2 ;;
esac
if [[ ! "$root" -ef "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/inir" ]]; then
    [[ "${1:-}" != --hook ]] || exit 0
    echo "Expected the repo-linked iNiR checkout at $root" >&2
    exit 1
fi
if [[ "${1:-}" == --enable ]]; then
    if ! git -c hook.probe.command=true -c hook.probe.event=post-merge hook list post-merge | grep -qx probe; then
        echo "Git with config-based hooks is required for automatic sync." >&2
        exit 1
    fi
    git config --local hook.inir-families.command './scripts/sync-local-families.sh --hook'
    git config --local --replace-all hook.inir-families.event post-merge
    git config --local --add hook.inir-families.event post-rewrite
fi

trap 'echo "Family sync failed. Retry with ./scripts/sync-local-families.sh" >&2' ERR
dest=local-families/dist
mkdir -p "$dest"
exec 9>"$dest/.sync.lock"
flock 9
inputs=(local-families/{ii,iris,waffle,nihil}.patch local-families/upstream-revision scripts/build-local-families.sh)
if [[ "${1:-}" == --hook ]] && ! git diff --quiet HEAD -- "${inputs[@]}"; then
    echo "Local family inputs have edits. Run ./scripts/sync-local-families.sh when ready." >&2
    exit 1
fi
digest="$(sha256sum "${inputs[@]}" | sha256sum)"
if [[ ! -f "$dest/index.json" || ! -f "$dest/.inputs" || "$(<"$dest/.inputs")" != "$digest" ]]; then
    ./scripts/build-local-families.sh
    printf '%s\n' "$digest" > "$dest/.inputs"
fi

plugins="${XDG_DATA_HOME:-$HOME/.local/share}/inir/plugins"
registry="${XDG_STATE_HOME:-$HOME/.local/state}/inir/hub/installed.json"
pending=()
declare -A wanted
for id in ii iris waffle nihil; do
    [[ -f "$plugins/$id/plugin.json" ]] || continue
    wanted[$id]="$(jq -er --arg id "$id" '.items[] | select(.id == $id) | .version' "$dest/index.json")"
    installed="$(jq -er .version "$plugins/$id/plugin.json")"
    [[ "$installed" != "${wanted[$id]}" ]] || continue
    if [[ -L "$plugins/$id" || ! "modules/$id" -ef "$plugins/$id" ]]; then
        echo "Refusing to replace a custom link for $id" >&2
        exit 1
    fi
    jq -e --arg id "$id" '.items[$id] != null' "$registry" >/dev/null || {
        echo "Cannot sync $id without a Hub installation record" >&2
        exit 1
    }
    pending+=("$id")
done
(( ${#pending[@]} )) || exit 0

source sdata/lib/hub-plugins.sh
REPO_ROOT="$root"
export INIR_RUNTIME_DIR="$root"
export INIR_HUB_SOURCES="file://$(jq -nr --arg path "$root/$dest/index.json" '$path | @uri | gsub("%2F"; "/")')"
_hub sync
hub_fetch_plugins "$(<VERSION)" "${pending[@]}"

# Keep the desktop running through network, build, validation and backup.
backup="$(mktemp -d "$plugins/../.family-sync.XXXXXXXX")"
active=false
installing=false
finish() {
    local status=$? restored
    if $installing; then
        echo "Restoring plugins from $backup" >&2
        for id in "${pending[@]}"; do
            if [[ -e "$plugins/$id" ]]; then mv "$plugins/$id" "$backup/$id.failed"; fi
            mv "$backup/$id" "$plugins/$id"
        done
        # Preserve unrelated entries if Hub updated other plugins meanwhile.
        restored="$(mktemp "$registry.XXXXXXXX")"
        jq -e --slurpfile old "$backup/installed.json" \
            'reduce $ARGS.positional[] as $id (.; .items[$id] = $old[0].items[$id])' \
            "$registry" --args "${pending[@]}" > "$restored" || cp "$backup/installed.json" "$restored"
        mv -f "$restored" "$registry"
    fi
    if $active; then systemctl --user start inir.service; fi
    rm -rf -- "$backup"
    exit "$status"
}
trap finish EXIT
cp "$registry" "$backup/installed.json"
for id in "${pending[@]}"; do cp -a "$plugins/$id" "$backup/"; done
if systemctl --user is-active --quiet inir.service; then
    active=true
    systemctl --user stop inir.service
else
    [[ $? == 3 ]] || exit 1
fi
installing=true
hub_install_plugins "${pending[@]}"
for id in "${pending[@]}"; do
    [[ "$(jq -er .version "$plugins/$id/plugin.json")" == "${wanted[$id]}" ]]
    jq -e --arg id "$id" --arg v "${wanted[$id]}" '.items[$id].version == $v' "$registry" >/dev/null
done
if $active; then
    systemctl --user start inir.service
    active=false
fi
installing=false
printf 'Updated local iNiR families: %s\n' "${pending[*]}"
