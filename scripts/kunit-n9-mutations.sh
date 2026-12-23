#!/bin/bash
# Each deliberately broken vibrator core must fail the suite. Run after kunit-n9.sh, also in scripts/dev.sh.
# Works on private copies in the container, not on the kernel tree.
cd /work; export TMPDIR=/tmp; unset ARCH CROSS_COMPILE; h=drivers/input/misc
run() { n=$1; shift; d=/tmp/m$n; mkdir -p $d/src; cp external/linux/$h/nokia-n9-vibra{.h,-test.c} $d/src/
 cp -a build/kunit-n9 $d/b; python3 -I - $d/src/nokia-n9-vibra.h "$@" <<'P' || { echo "$n BAD MUTATION"; return; }
import sys
p,a,b=sys.argv[1:4];s=open(p).read()
if s.count(a)<1: sys.exit(1)
open(p,'w').write(s.replace(a,b,1))
P
 cmd=$(sed -n 's/^savedcmd_[^ ]* := //p' $d/b/$h/.nokia-n9-vibra-test.o.cmd | sed 's/\$(pound)/#/g; s/\$\$/$/g')
 (cd $d/b; eval "$(echo "$cmd" | sed "s#[^ ]*/nokia-n9-vibra-test.c#$d/src/nokia-n9-vibra-test.c#g")" >$d/cc.log 2>&1) || { echo "$n COMPILE FAIL"; head -3 $d/cc.log; return; }
 (cd /work/external/linux; make -s ARCH=um O=$d/b -o $h/nokia-n9-vibra-test.o linux >$d/mk.log 2>&1)
 echo "$n: $(timeout 40 $d/b/linux 'kunit.filter_glob=n9-vibra*' kunit.enable=1 mem=128M console=tty kunit_shutdown=halt 2>&1 | grep -E '^ *not ok|Totals' | sed 's/^ *//' | tr '\n' ';')"; }

export -f run; export h
M=(
"1-no-deadline-in-loop" "	       !ktime_after(ktime_add_us(v->ops->now(v->ctx), N9_VIBRA_CYCLE_US),
			    v->deadline);" "	       true;"
"2-no-rest" "ktime_add(now, ktime_sub(now, v->start))" "now"
"3-short-rest" "ktime_add(now, ktime_sub(now, v->start))" "ktime_sub_us(ktime_add(now, ktime_sub(now, v->start)), 1)"
"4-rearm-without-zero" "if (v->want || v->spent)" "if (v->want)"
"5-stop-keeps-power" "	v->ops->power(v->ctx, false);
" ""
"6-error-ignored" "while (!error && " "while ("
"7-cutoff-unconditional" " && !ktime_before(v->ops->now(v->ctx), v->deadline)" ""
"8-cutoff-does-nothing" "	if (v->powered && !ktime_before" "	if (false && !ktime_before"
"9-quiesce-stays-enabled" "		v->enabled = false;
" ""
"10-shutdown-reopens" "		v->gone = true;" "		v->gone = false;"
"11-sum-magnitudes" "return max(strong, weak);" "return strong + weak;"
"12-lsb-first" "BIT(31 - i % 32)" "BIT(i % 32)"
"13-amplitude" "#define N9_VIBRA_AMPLITUDE	76" "#define N9_VIBRA_AMPLITUDE	100"
"14-suspend-forgets-spent" "		v->spent |= v->want;
" ""
"15-open-clears-rest" "	v->spent = false;
}

static inline void n9_vibra_shutdown" "	v->spent = false;
	v->rest_until = 0;
}

static inline void n9_vibra_shutdown"
"16-drop-is-retried" "v->rest_until)) {
		v->spent = true;" "v->rest_until)) {"
"17-no-cutoff-armed" "		v->ops->arm_cutoff(v->ctx, N9_VIBRA_MAX_ON_US);
" ""
"18-no-drain" "	v->ops->drain(v->ctx);
" ""
)
i=0; while [ $i -lt ${#M[@]} ]; do printf '%s\0%s\0%s\0' "${M[i]}" "${M[i+1]}" "${M[i+2]}"; i=$((i+3)); done | xargs -0 -n3 -P9 bash -c 'run "$@"' _
