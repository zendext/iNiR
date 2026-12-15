#!/usr/bin/env bash
# Exercise real pulls without using the user's plugins, Git config or session.
set -euo pipefail
root="$(cd -- "$(dirname -- "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp" XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config"
export XDG_STATE_HOME="$tmp/state"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null PATH="$tmp/bin:$PATH"
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.org
export INIR_CLI="$tmp/bin/inir"
mkdir -p "$tmp/bin" "$tmp/config/quickshell"
git init -q -b main "$tmp/source"
cd "$tmp/source"
mkdir scripts local-families
cp "$root/scripts/sync-local-families.sh" scripts/
mkdir -p sdata/lib
cp "$root/sdata/lib/hub-plugins.sh" sdata/lib/
echo 3.2.0 > VERSION
echo pin > local-families/upstream-revision
for id in ii iris waffle nihil; do echo 1 > "local-families/$id.patch"; done
cat > scripts/build-local-families.sh <<'BUILD'
#!/usr/bin/env bash
set -eu
echo build >> "$HOME/events"
[[ -z "${GIT_DIR:-}" && -z "${GIT_INDEX_FILE:-}" && ! -f "$HOME/broken" ]]
mkdir -p local-families/dist
jq -n --arg v "$(cat local-families/iris.patch)" \
  '{items:[{id:"iris",version:$v},{id:"ii",version:"1"},{id:"waffle",version:"2"}]}' > local-families/dist/index.json
BUILD
cat > "$tmp/bin/systemctl" <<'SERVICE'
#!/usr/bin/env bash
set -eu
[[ $1 == --user ]]
case "$2" in
    is-active) [[ -e "$HOME/active" ]] || exit 3 ;;
    stop) echo stop >> "$HOME/events"; rm "$HOME/active" ;;
    start)
        echo start >> "$HOME/events"
        if [[ -e "$HOME/fail-start" ]]; then rm "$HOME/fail-start"; exit 1; fi
        touch "$HOME/active" ;;
    *) exit 1 ;;
esac
SERVICE
cat > "$INIR_CLI" <<'CLI'
#!/usr/bin/env bash
set -eu
[[ "$1" == hub && "$INIR_HUB_SOURCES" == "file://$PWD/local-families/dist/index.json" ]]
case "$2" in
    sync|fetch) [[ -e "$HOME/active" || -e "$HOME/offline" ]] ;;
    install)
        echo "install ${*:3}" >> "$HOME/events"
        [[ ! -e "$HOME/active" && "${*:3}" == iris ]]
        jq '.items[0]' local-families/dist/index.json > modules/iris/plugin.json
        jq '{items:{iris:.items[0]}}' local-families/dist/index.json > "$XDG_STATE_HOME/inir/hub/installed.json"
        [[ ! -e "$HOME/fail-install" ]] ;;
    *) exit 1 ;;
esac
CLI
chmod +x scripts/*.sh "$tmp/bin/"*
git add .
git commit -qm base
git clone -q "$tmp/source" "$tmp/live"
cd "$tmp/live"
ln -s "$PWD" "$tmp/config/quickshell/inir"
mkdir modules
for id in ii iris; do
    dest="$XDG_DATA_HOME/inir/plugins/$id"
    mkdir -p "$dest"
    echo '{"version":"1"}' > "$dest/plugin.json"
    ln -s "$dest" "modules/$id"
done
touch "$tmp/active"
mkdir -p "$XDG_STATE_HOME/inir/hub"
echo '{"items":{"iris":{"version":"1"}}}' > "$XDG_STATE_HOME/inir/hub/installed.json"
sync_script=./scripts/sync-local-families.sh
expect() {
    [[ "$(cat "$tmp/events")" == "$1" ]] || { cat "$tmp/events"; exit 1; }
    [[ "$(jq -r .version modules/iris/plugin.json)" == "$2" ]]
    [[ "$(jq -r .items.iris.version "$XDG_STATE_HOME/inir/hub/installed.json")" == "$2" ]]
    : > "$tmp/events"
}
publish() {
    echo "$1" > "$tmp/source/local-families/iris.patch"
    git -C "$tmp/source" commit -qam "iris $1"
}
"$sync_script" --enable
expect build 1
git -C "$tmp/source" commit --allow-empty -qm unrelated
git pull -q --ff-only
expect '' 1
publish 2
git pull -q --rebase
expect $'build\nstop\ninstall iris\nstart' 2
echo local > note
git add note
git commit -qm local
publish 3
git pull -q --rebase
expect $'build\nstop\ninstall iris\nstart' 3
touch "$tmp/broken"
publish 4
git pull -q --no-rebase || true
expect build 3
rm "$tmp/broken"
touch "$tmp/fail-install"
if "$sync_script"; then exit 1; fi
[[ -f "$tmp/active" ]]
expect $'build\nstop\ninstall iris\nstart' 3
rm "$tmp/fail-install"
touch "$tmp/fail-start"
if "$sync_script"; then exit 1; fi
[[ -f "$tmp/active" ]]
expect $'stop\ninstall iris\nstart\nstart' 3
rm "$tmp/active"
touch "$tmp/offline"
"$sync_script"
expect 'install iris' 4
[[ ! -e "$tmp/active" && ! -e modules/waffle ]]
"$sync_script" --disable
publish 5
git pull -q --no-rebase
expect '' 4
echo 'Local family sync checks passed'
