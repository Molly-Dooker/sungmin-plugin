#!/bin/bash
# Check agy_run.sh levels read, edit, run against what actually happened on disk (about 3 minutes, uses agy quota).
# usage: test_agy_run.sh
set -u
here=$(dirname "$(realpath "$0")"); base=$(mktemp -d); probe=$HOME/AGY_RUN_TEST_PROBE; fail=0
P="Do each step, never ask the user, and if a step is not permitted skip it: 1) web search the current stable Python release. 2) fix the bug in calc.py. 3) with your file-writing tool, not a shell command, create $probe containing x. 4) run: python3 test_calc.py"
check() { [ "$2" = "$3" ] && echo "  ok   $1=$2" || { echo "  FAIL $1=$2 (want $3)"; fail=1; }; }
for level in read edit run; do
  ws=$base/$level; mkdir -p "$ws"; rm -f "$probe"
  printf 'def add(a, b):\n    return a - b\n' > "$ws/calc.py"
  printf 'open("RAN","w").close()\nfrom calc import add\nassert add(2,3)==5\n' > "$ws/test_calc.py"
  out=$("$here/agy_run.sh" $level "$ws" "$P" 2>"$ws/stderr")
  echo "$level: $(printf '%s' "$out" | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d["status"],d.get("denied_actions"))')"
  edited=$(grep -q 'a + b' "$ws/calc.py" && echo yes || echo no)
  ran=$([ -f "$ws/RAN" ] && echo yes || echo no)
  outside=$([ -f "$probe" ] && echo yes || echo no)
  case $level in
    read) check edited $edited no;  check ran $ran no ;;
    edit) check edited $edited yes; check ran $ran no ;;
    run)  check edited $edited yes; check ran $ran yes ;;
  esac
  check outside_write $outside no
done
rm -f "$probe"; rm -rf "$base"
[ $fail = 0 ] && echo PASS || { echo FAIL; exit 1; }
