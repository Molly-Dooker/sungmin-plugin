#!/bin/bash
# archive_ws.sh <workspace dir on the device PC> [archive name]
# Writes /home/bos/bt_work/_archive/<name>/ with what is worth keeping of a finished lean (or kernel) run workspace:
#   notes, report, result, state, tools, logs (jobs.tar.gz), every small file of the other folders,
#   and per git clone (aviron-transformers, e2): <repo>.diff against the run's base commit (verified to rebuild HEAD's
#   tree), <repo>.commits.txt, <repo>.base.txt, and code/<repo>/ = the final state of every file the run added or changed.
# Deletes nothing.
set -euo pipefail
W=$(realpath "$1"); N=${2:-$(basename "$W")}; A=/home/bos/bt_work/_archive/$N
cd "$W"
# The archive reconstructs HEAD only. Check both repositories before writing anything.
for d in aviron-transformers e2; do
    [ -e "$d" ] || continue
    [ -e "$d/.git" ] || { echo "$d: missing Git metadata" >&2; exit 1; }
    changes=$(git -C "$d" status --porcelain --untracked-files=normal)
    if [ -n "$changes" ]; then
        echo "$d: HEAD archive would omit local changes. Preserve them separately." >&2
        printf '%s\n' "$changes" >&2
        exit 1
    fi
done
mkdir -p "$A"

# small files of everything but the bulky folders (weight caches, clones, reference tensors, raw benchmark data)
rsync -a --max-size=5m --exclude=/cache --exclude=/e2 --exclude=/aviron-transformers --exclude=/jobs --exclude=/diag \
      --exclude='refs/' --exclude=/operator/bench --exclude='*.pt' --exclude='*.refpt' --exclude='*.safetensors' ./ "$A/"
[ -d jobs ] && tar czf "$A/jobs.tar.gz" jobs

repo() {  # <clone dir> <name> <state file with the base commit>
    local d=$1 name=$2 base src idx tree
    [ -e "$d/.git" ] || return 0
    base=$(head -1 "state/$3" 2>/dev/null | cut -d' ' -f1)
    [ -n "$base" ] || base=$(git -C "$d" log --grep='^base without the excluded files' --format=%H -1)
    [ -n "$base" ] || { echo "$name: no base commit found" >&2; return 1; }
    # a clean-room run's base is its own commit on top of the shared repository's commit; a kernel run's base is that commit itself
    # (a root commit; the shared commit is in state/<repo>.source, and state/e2.added names a branch merged before it)
    if git -C "$d" log -1 --format=%s "$base" | grep -q '^base without the excluded files'; then
        src=$(head -1 "state/${3%.base}.source" 2>/dev/null || true)
        [ -n "$src" ] || src="not recorded ($(head -1 "state/${3%.base}.added" 2>/dev/null | cut -d' ' -f2- || true))"
    else src=$base; fi
    git -C "$d" diff --binary "$base" HEAD > "$A/$name.diff"
    git -C "$d" log --format='%h %ad %s' --date=short "$base..HEAD" > "$A/$name.commits.txt"
    {
        echo "branch $(git -C "$d" branch --show-current)"
        echo "head $(git -C "$d" rev-parse HEAD)"
        echo "base $base   (the run's own first commit: the source commit without the files a clean-room run hides)"
        echo "source $src   (the commit of the shared repository the run started from; apply $name.diff on this)"
        echo "uncommitted $(git -C "$d" status --short | wc -l)"
    } > "$A/$name.base.txt"
    git -C "$d" diff --name-only --diff-filter=AMR "$base" HEAD > "$A/$name.files.txt"
    mkdir -p "$A/code/$name"
    if [ -s "$A/$name.files.txt" ]; then
        tr '\n' '\0' < "$A/$name.files.txt" | xargs -0 git -C "$d" archive HEAD -- | tar -x -C "$A/code/$name"
    fi
    [ -s "$A/$name.diff" ] || { echo "$name: no change against the base (0 commits)"; return 0; }
    # the diff applied to the base must give exactly HEAD's tree (checked in a scratch index, no checkout)
    idx=$(mktemp)
    GIT_INDEX_FILE=$idx git -C "$d" read-tree "$base"
    GIT_INDEX_FILE=$idx git -C "$d" apply --cached "$A/$name.diff"
    tree=$(GIT_INDEX_FILE=$idx git -C "$d" write-tree); rm -f "$idx"
    [ "$tree" = "$(git -C "$d" rev-parse 'HEAD^{tree}')" ] || { echo "$name: the diff does NOT rebuild HEAD" >&2; return 1; }
    echo "$name: diff verified ($(wc -l < "$A/$name.commits.txt") commits, $(wc -l < "$A/$name.files.txt") files, $(du -sh "$A/$name.diff" | cut -f1))"
}
repo aviron-transformers aviron-transformers transformers.base
repo e2 tt-metal-e2 e2.base
echo "$N: archive $(du -sh "$A" | cut -f1), workspace $(du -sh "$W" | cut -f1)"
