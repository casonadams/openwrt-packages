PKG=$SHELLSPEC_PROJECT_ROOT
ENGINE="$PKG/root/usr/bin/screentime"
TV=00:00:5e:00:53:01
TABLET=00:00:5e:00:53:02
. "$PKG/tests/lib.sh"

spec_setup() {
	# ShellSpec enables errexit for each example; the engine is written for plain sh.
	set +e
	TEST_TMP=$(mktemp -d)
	CALLS="$TEST_TMP/calls"
	export SCREENTIME_DECIDE="$PKG/root/usr/share/screentime/decide.awk"
	export OVERRIDE_FILE="$TEST_TMP/override"
	export STATE_FILE="$TEST_TMP/blocked"
	export LOCK_DIR="$TEST_TMP/lock"
	export LEASES_FILE="$TEST_TMP/leases"

	cat > "$TEST_TMP/fixture" <<'EOF'
screentime.settings=settings
screentime.settings.enabled='1'
screentime.schedule_a=schedule
screentime.schedule_a.name='Evening'
screentime.schedule_a.enabled='1'
screentime.schedule_a.weekdays='mon' 'tue' 'wed' 'thu' 'sun'
screentime.schedule_a.start_time='18:00:00'
screentime.schedule_a.duration='150'
screentime.schedule_a.devices='all'
screentime.@schedule[1]=schedule
screentime.@schedule[1].weekdays='fri sat'
screentime.@schedule[1].start_time='6:00 PM'
screentime.@schedule[1].duration='240'
screentime.late=schedule
screentime.late.weekdays='sun'
screentime.late.start_time='23:00:00'
screentime.late.duration='120'
screentime.late.devices='00:00:5e:00:53:02'
screentime.@schedule[3]=schedule
screentime.@schedule[3].enabled='0'
screentime.@schedule[3].start_time='00:00:00'
screentime.@schedule[3].duration='1440'
screentime.dev_tv=device
screentime.dev_tv.name='Living Room TV'
screentime.dev_tv.mac='00:00:5e:00:53:01'
screentime.@device[1]=device
screentime.@device[1].name='Bedroom Tablet'
screentime.@device[1].mac='00:00:5e:00:53:02'
screentime.@device[2]=device
screentime.@device[2].mac='aa:bb:cc:dd:ee:ff'
screentime.@device[2].enabled='0'
screentime.@device[3]=device
screentime.@device[3].mac='not-a-mac'
EOF

	sed '/^case "\$1" in/,$d' "$ENGINE" > "$TEST_TMP/harness.sh"
	# shellcheck source=/dev/null
	. "$TEST_TMP/harness.sh"
	install_fakes
}

spec_cleanup() {
	rm -rf "$TEST_TMP"
}

install_fakes() {
	config_dump() { cat "$TEST_TMP/fixture"; }
	nft() {
		case "$1" in
			list) [ -f "$TEST_TMP/table" ]; return ;;
			delete) rm -f "$TEST_TMP/table"; return ;;
		esac
		echo "nft apply" >> "$CALLS"
		cat > "$TEST_TMP/table"
	}
	conntrack() { echo "conntrack $*" >> "$CALLS"; }
	ip() { echo "10.0.0.5 dev br-lan lladdr $TV REACHABLE"; echo "fd00::5 dev br-lan lladdr $TV STALE"; }
	sleep() { :; }
	uci() { return 1; }
}

calls() { cat "$CALLS" 2>/dev/null || :; }

ruleset() { cat "$TEST_TMP/table" 2>/dev/null || :; }

reconcile_at() {
	at "$@"
	reconcile
}
