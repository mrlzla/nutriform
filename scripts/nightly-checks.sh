#!/usr/bin/env bash
# Install a trusted copy under ~/.local/libexec. Never fetch, pull or run a PR.
set -euo pipefail
umask 077
repo=${1:?supply the absolute path to the local NutriForm checkout}
state="$HOME/.local/state/nutriform"
cache="$HOME/.cache/nutriform"
mkdir -p "$state" "$cache"
exec 9>"$state/lock"
flock -n 9 || { echo "A NutriForm check is already running" >&2; exit 75; }
stamp=$(date +%Y%m%d-%H%M%S)
log="$state/$stamp.log"
exec >>"$log" 2>&1
work=
revision=unknown

status() {
    printf '%s %s revision=%s log=%s\n' "$(date -Is)" "$1" "$revision" "$log" > "$state/status.tmp"
    mv "$state/status.tmp" "$state/status"
}

finish() {
    code=$?
    trap - EXIT
    if [[ -n $work ]]; then rm -rf -- "$work"; fi
    if [[ $code == 0 ]]; then
        status PASS
        cp "$state/status" "$state/last-success"
    else
        status "FAIL($code)"
        logger -t nutriform "Data check failed for $revision. See $log" || true
    fi
    exit "$code"
}
trap finish EXIT
trap 'exit 143' TERM
trap 'exit 130' INT

status STARTING
find "$state" -maxdepth 1 -name '????????-??????.log' -type f -mtime +30 -delete
cd "$repo"
repo=$PWD
revision=$(git rev-parse --verify 'refs/remotes/origin/main^{commit}')
[[ $(git rev-parse HEAD) == "$revision" ]] || {
    echo 'HEAD differs from local origin/main. Refusing unpublished or unrelated code.'
    exit 1
}
echo "Checking $revision at $(date -Is)"
status RUNNING
work=$(mktemp -d "$cache/run.XXXXXXXX")
git archive --format=tar "$revision" | tar -xf - -C "$work"
for file in lean-toolchain lake-manifest.json lakefile.toml; do
    cmp "$file" "$work/$file"
done
test -x "$repo/.venv/bin/python"
test -d "$repo/.lake/packages/mathlib"
mkdir -p "$work/.lake/packages" "$work/data/build"
# Share installed dependencies only. Compile project sources in the snapshot.
for package in "$repo"/.lake/packages/*; do
    ln -s "$package" "$work/.lake/packages/"
done
rsync -a --no-links --include='*/' --include='*.tsv' --exclude='*' \
    "$repo/data/build/" "$work/data/build/"
cd "$work"
unset NUTRIFORM_DATA_ROOT NUTRIFORM_REPORT_DIR PYTHONPATH
export PATH="$repo/.venv/bin:$HOME/.elan/bin:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
export PYTHONNOUSERSITE=1
timeout --kill-after=60s 90m make check-data PYTHON=python
echo "Completed at $(date -Is)"
