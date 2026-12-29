#!/bin/sh
# Battery current of stock HARMATTAN at idle, from the same gauge (bq27521) as scripts/power-log.sh.
# Run it in your own terminal: ssh asks for the password of "user". No root needed.
# Usage: scripts/stock-power.sh start [user@host]   (default user@192.168.2.15)
#        scripts/stock-power.sh ret [user@host]     (stock held at retention for one phase; asks for devel-su's password)
#        scripts/stock-power.sh fetch [user@host]   (after the replug)
#        scripts/stock-power.sh summary DIR
# Harmattan has no driver for the gauge, its BME daemon reads it; Aegis refuses I2C to anyone else (EPERM, also for
# devel-su's root). So this runs Nokia's own bmedatalogger, which asks BME. How often BME itself reads the gauge is not
# known: the coulomb counter gives the true average over a phase whatever the rate.
# start changes no setting. ret writes 0 to stock's own pm_debug/enable_off_mode for 2.5 min and then 1 again (the value
# /etc/pmconfig sets at boot), through a small root helper; a reboot undoes it too. Phases: OFF 160 s (the first 120
# dropped), retention 150 s and OFF 120 s (the first 60 of each dropped); a sample every 10 s.
# Its files are in /dev/shm (RAM) and go away with a reboot.
# After the cable is out: 5 min with a sample every 2 s (as power-log.sh), then 5 min with one every 10 s, to see
# what the sampling itself costs (start). Stops when the cable is back, or if it is not unplugged within 10 min.
set -eu
cd "$(dirname "$0")/.."
mkdir -p build/reference
TARGET=${2:-user@192.168.2.15}
on_phone() {    # OpenSSH 5.1 on the phone: old key types. One login for all calls.
    ssh -o UserKnownHostsFile=build/reference/known_hosts_harmattan -o HostKeyAlias=n9-harmattan \
        -o StrictHostKeyChecking=accept-new -o HostKeyAlgorithms=+ssh-rsa -o PubkeyAcceptedAlgorithms=+ssh-rsa \
        -o KexAlgorithms=+diffie-hellman-group14-sha1,diffie-hellman-group-exchange-sha1 \
        -o ControlMaster=auto -o ControlPersist=60 -o ControlPath="${XDG_RUNTIME_DIR:-/tmp}/n9-stock-%C" \
        -o ConnectTimeout=10 "$@"
}
summary() {
    # HDR and S lines: "S uptime cable interval display|bmedatalogger's CSV". Signs and units are BME's own.
    # The first 90 s without the cable are dropped (settling, blanking).
    awk -F'|' '
    $1 ~ /^HDR/ { k = split($2, h, /, */); for (j = 1; j <= k; j++) { sub(/ +$/, "", h[j]); c[h[j]] = j } next }
    $1 ~ /^OUT/ { split($1, a, " "); t0 = a[2]; next }
    $1 ~ /^S / && t0 {
        split($1, a, " "); if (a[3] == 1) next
        split($2, f, /, */); t = a[2] - t0; i = f[c["BATTERY_CURRENT"]]; q = f[c["COULOMB_COUNTER"]]
        m = int(t / 60); s[m] += i; n[m]++; d[m] = a[5]; av[m] = f[c["BATTERY_AVG_CURRENT"]]; if (m > mm) mm = m
        if (t < 90 || a[4] ~ /settle/) next
        p = a[4]; if (!(p in N)) { order[++np] = p; q0[p] = q; t1[p] = t }
        N[p]++; I[p] += i; V[p] += f[c["VOLT_NOW"]]; q2[p] = q; t2[p] = t
        if (i != last) ch[p]++; last = i; if (N[p] == 1 || i < lo[p]) lo[p] = i; if (N[p] == 1 || i > hi[p]) hi[p] = i
    }
    END {
        for (x = 1; x <= np; x++) { p = order[x]; dt = t2[p] - t1[p]
            printf "%s s: n %d, BATTERY_CURRENT mean %.1f (min %s, max %s, %d changes), %.0f mV; coulomb counter %+d in %.0f s", \
                p, N[p], I[p] / N[p], lo[p], hi[p], ch[p], V[p] / N[p], q2[p] - q0[p], dt
            if (dt > 0) printf " = %.2f mA if it counts mAs, %.1f if mAh", (q2[p] - q0[p]) / dt, (q2[p] - q0[p]) * 3600 / dt
            print "" }
        print "per minute without the cable: mean BATTERY_CURRENT, last BATTERY_AVG_CURRENT, display files"
        for (m = 0; m <= mm; m++) if (n[m]) printf "  %2d: %7.1f %6s  %s\n", m, s[m] / n[m], av[m], d[m]
    }' "$1/log.txt"
    awk '    # time in OFF and RET between the snapshots
    /^== snapshot/ { name = $0; sub(/^== snapshot /, "", name); sub(/ at .*/, "", name); at = $NF; intime = 0 }
    /pm_debug\/time:/ { intime = 1 }
    /pm_debug\/count:/ { intime = 0 }
    intime && /(core|per|mpu)_pwrdm/ {
        d = $0; sub(/_pwrdm.*/, "", d); sub(/.* /, "", d); off = ret = $0
        sub(/.*,OFF:/, "", off); sub(/,.*/, "", off); sub(/.*,RET:/, "", ret); sub(/,.*/, "", ret)
        if (d in T && at > T[d]) printf "%s -> %s: %s OFF %.0f%% RET %.0f%%\n", was[d], name, d, \
            (off - O[d]) / 1e7 / (at - T[d]), (ret - R[d]) / 1e7 / (at - T[d])
        T[d] = at; O[d] = off; R[d] = ret; was[d] = name
    }' "$1/log.txt"
    grep -E '^(ERR|DONE|STOP|OFFMODE)' "$1/log.txt" || true
}
case ${1:-} in
start|ret) ;;
fetch)
    OUT=build/hw/stock-power-$(date +%Y%m%d-%H%M%S); mkdir -p "$OUT"
    on_phone "$TARGET" 'cat /dev/shm/n9-power.log' >"$OUT/log.txt"
    summary "$OUT" | tee "$OUT/summary.txt"; echo "in $OUT"; exit ;;
summary) summary "$2"; exit ;;
*) sed -n '2,17p' "$0"; exit 2 ;;
esac
on_phone "$TARGET" 'cat >/dev/shm/n9-power.pl' <<'PERL'
use strict; use warnings; use POSIX ();
my $BME = '/usr/bin/bmedatalogger';
sub slurp { open(my $f, '<', $_[0]) or return ''; local $/; my $x = <$f>; $x = '' unless defined $x; $x =~ s/\s+$//; $x }
sub up { (split ' ', slurp('/proc/uptime'))[0] }
sub cable { slurp('/sys/class/power_supply/usb/uevent') =~ /PRESENT=1/ ? 1 : 0 }
my ($label, $label_at, $label2) = ('', 1e9, '');    # phase name; after $label_at seconds of uptime, $label2
my @disp = grep { -r } glob('/sys/devices/omapdss/display*/enabled /sys/class/graphics/fb0/blank /sys/class/backlight/*/brightness');
sub disp { my $d = join ',', map { my $x = slurp($_); $x =~ s/\s+/_/g; $x } @disp; $d eq '' ? '-' : $d }
sub snap {    # for comparing with our kernel later
    print "== snapshot $_[0] at " . up() . "\n";
    for my $f (glob('/sys/devices/system/cpu/cpu0/cpuidle/state*/{name,usage,time} /sys/kernel/debug/pm_debug/{count,time} /sys/class/gpio/cmt_*/value'), '/proc/interrupts') {
        print "$f: " . slurp($f) . "\n";
    }
    for my $r (glob('/sys/class/regulator/regulator.*')) { print 'REG ' . join(' ', map { slurp("$r/$_") } qw(name state microvolts num_users)) . "\n" }
}
sub offmode {    # ask the root helper for 0 or 1 ("end": 1, then it exits), and read the knob back
    my $f;
    if (!sysopen($f, '/dev/shm/n9-offmode', POSIX::O_WRONLY() | POSIX::O_NONBLOCK())) { print "ERR no helper: $!\n"; return }
    syswrite($f, "$_[0]\n"); close $f; sleep 2;
    print "OFFMODE asked $_[0], reads " . slurp('/sys/kernel/debug/pm_debug/enable_off_mode') . ' at ' . up() . "\n";
}
sub phase {    # name, seconds, seconds dropped at the start
    ($label, $label_at, $label2) = ("/settle-$_[0]", up() + $_[2], "/$_[0]"); snap("$_[0] start");
    run(10, $_[1], 1e9, 1); snap("$_[0] end");
}
sub run {    # interval, seconds, most samples, stop when the cable is back; returns the number of samples
    my ($int, $secs, $max, $watch) = @_;
    my $pid = open(my $p, '-|', $BME, "--interval=$int"); if (!$pid) { print "ERR $BME: $!\n"; return 0 }
    my $end = up() + $secs; my ($n, $mid) = (0, 0); my $stop = '';
    local $SIG{ALRM} = sub { die "timeout\n" };
    while (1) {
        my $l; my $ok = eval { alarm 30 + $int; $l = <$p>; alarm 0; 1 }; alarm 0;
        if (!$ok) { print 'ERR no answer from BME at ' . up() . "\n"; last }
        if (!defined $l) { print 'ERR bmedatalogger ended at ' . up() . "\n"; last }
        chomp $l; next if $l eq '';
        if ($l =~ /CHARGER_STATE/) { print "HDR|$l\n"; next }
        if ($l !~ /,/) { print "ERR $l\n"; next }
        my $c = cable(); my $p = up() >= $label_at ? $label2 : $label;
        print 'S ' . up() . " $c $int$p " . disp() . "|$l\n"; $n++;
        if ($watch && $c) { $stop = 'cable back'; last }
        if ($watch && !$mid && up() > $end - $secs / 2) { snap("every ${int}s"); $mid = 1 }
        last if $n >= $max || up() >= $end;
    }
    kill 'TERM', $pid; close $p;
    if ($stop) { print "STOP $stop at " . up() . "\n"; snap('end'); offmode('end') if $label ne ''; exit }
    return $n;
}
$| = 1;
if (@ARGV && $ARGV[0] eq 'test') { print "display files: @disp\n"; exit(run(1, 20, 4, 0) ? 0 : 1) }
open(STDIN, '<', '/dev/null'); open(STDOUT, '>', '/dev/shm/n9-power.log') or die "ERR log: $!\n"; open(STDERR, '>&', \*STDOUT);
$| = 1;
exit 0 if fork; POSIX::setsid();
print "display files: @disp\n"; print "LOGGER ready at " . up() . "\n"; snap('start');
my $n = 0; while (cable()) { if (++$n > 600) { print "STOP cable never unplugged\n"; exit } sleep 1 }
print 'OUT ' . up() . "\n";
if (@ARGV && $ARGV[0] eq 'ret') {
    phase('off1', 160, 120); offmode(0); phase('ret', 150, 60); offmode(1); phase('off2', 120, 60); offmode('end');
} else { run(2, 300, 1e9, 1); run(10, 300, 1e9, 1) }
snap('end'); print 'DONE at ' . up() . "\n";
PERL
if [ "$1" = ret ]; then
    on_phone "$TARGET" 'cat >/dev/shm/n9-root.pl' <<'PERL'
# Runs as root (devel-su): writes only 0 or 1 to pm_debug/enable_off_mode, as asked over the fifo.
use strict; use warnings; use POSIX ();
my $K = '/sys/kernel/debug/pm_debug/enable_off_mode'; my $Q = '/dev/shm/n9-offmode';
sub get { open(my $f, '<', $K) or return "unreadable: $!"; my $x = <$f>; $x =~ s/\s+//g; $x }
sub put { open(my $f, '>', $K) or return 0; print $f "$_[0]\n"; close $f; get() eq $_[0] }
$| = 1; my $was = get(); print "enable_off_mode is $was\n"; $was eq '1' or die "expected 1, stop\n";
my $ok = put(0); print 'wrote 0: ' . get() . "\n"; $ok = put(1) && $ok; print 'wrote 1: ' . get() . "\n"; $ok or die "cannot switch it\n";
unlink $Q; POSIX::mkfifo($Q, 0622) or die "fifo: $!\n"; chmod 0622, $Q;
sysopen(my $q, $Q, POSIX::O_RDWR()) or die "fifo: $!\n";
print "HELPER ready\n";
open(STDIN, '<', '/dev/null'); open(STDOUT, '>', '/dev/null'); open(STDERR, '>', '/dev/null');
exit 0 if fork; POSIX::setsid(); $SIG{HUP} = 'IGNORE';
$SIG{ALRM} = sub { put(1); unlink $Q; exit }; alarm 2400;    # whatever happens, back to 1
while (my $l = <$q>) { chomp $l; if ($l eq '0' || $l eq '1') { put($l) } elsif ($l eq 'end') { last } }
put(1); unlink $Q;
PERL
    printf 'password for devel-su (root on the phone, not stored): ' >&2
    trap 'stty echo' EXIT INT TERM; stty -echo; IFS= read -r PW || true; stty echo; echo >&2
    R=$(printf '%s\n' "$PW" | on_phone "$TARGET" 'PATH=/sbin:/usr/sbin:/bin:/usr/bin devel-su -c "perl /dev/shm/n9-root.pl" 2>&1') || true
    PW=; echo "$R"
    case $R in *"HELPER ready"*) ;; *) echo "no root helper, nothing started" >&2; exit 1 ;; esac
fi
echo "test readings:"
on_phone "$TARGET" 'bmestat; perl /dev/shm/n9-power.pl test' || { echo "test reading failed, nothing started" >&2; exit 1; }
on_phone "$TARGET" "perl /dev/shm/n9-power.pl $1"
sleep 2
on_phone "$TARGET" 'grep "^LOGGER" /dev/shm/n9-power.log' || { echo "logger did not start" >&2; exit 1; }
on_phone -O exit "$TARGET" 2>/dev/null || true    # no stale connection after the unplug
cat <<'TXT'
Armed. Now: flight mode on, screen off, unplug the cable, leave the phone alone: 11 min for start, 8 for ret (it stops by itself).
Then plug it in again, pick the same USB mode, and run: scripts/stock-power.sh fetch
TXT
