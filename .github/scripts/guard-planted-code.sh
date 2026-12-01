#!/usr/bin/env bash
# guard-planted-code.sh [<commit>] - fail if the tree carries the planted loader seen on these repos in 2026:
#   R1 a run of 100+ spaces/tabs followed by more text on the same line (code hidden off-screen)
#   R2 obfuscator names: _0x followed by 4+ hex digits
#   R3 loader files: an extensionless `init` file, `.vscode/eslint*` helpers, a package.json script running `node init`,
#      a VS Code task that runs on folder open
#   R4 a config/init line longer than 4000 characters
# Reads git objects only; never installs or runs anything from the repository. Exit 0 clean, 1 findings.
set -uo pipefail
export LC_ALL=C
rev=${1:-HEAD}
self='.github/scripts/guard-planted-code.sh'
bad=0
hit() { echo "::error::$1"; bad=1; }
grep_tree() { git grep -I -n -E "$1" "$rev" -- ':/' ":(exclude)$self" 2>/dev/null | sed "s|^$rev:||" | cut -c1-120 | head -10; }

out=$(grep_tree '[[:blank:]]{100,}[^[:space:]]');                        [ -n "$out" ] && hit "R1 hidden text after a long run of blanks:"$'\n'"$out"
out=$(grep_tree '_0[x][0-9a-fA-F]{4}');                                   [ -n "$out" ] && hit "R2 obfuscated identifiers:"$'\n'"$out"
files=$(git ls-tree -r --name-only "$rev")
out=$(printf '%s\n' "$files" | grep -E '(^|/)init$|(^|/)\.vscode/eslint');  [ -n "$out" ] && hit "R3 loader files:"$'\n'"$out"
out=$(git grep -n -E 'node init|"runOn"[[:space:]]*:[[:space:]]*"folderOpen"' "$rev" -- '*package.json' '*.vscode/tasks.json' 2>/dev/null | head -5)
                                                                          [ -n "$out" ] && hit "R3 auto-run hook:"$'\n'"$out"
for f in $(printf '%s\n' "$files" | grep -E '(^|/)([^/]*\.config\.[cm]?[jt]s|package\.json|init)$'); do
  n=$(git show "$rev:$f" 2>/dev/null | awk '{ if (length($0) > m) m = length($0) } END { print m+0 }')
  [ "${n:-0}" -gt 4000 ] && hit "R4 $f has a $n-character line"
done
[ $bad -eq 0 ] && echo "guard: clean ($rev)"
exit $bad
