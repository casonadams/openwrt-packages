spec_helper_configure() {
	before_each setup_env
	after_each cleanup_env
}

setup_env() {
	TEST_TMP=$(mktemp -d)
	sed '/^case "\$1" in/,$d' "$SHELLSPEC_PROJECT_ROOT/root/usr/bin/familydns" > "$TEST_TMP/harness.sh"
	FAMILYDNS_LIB="$SHELLSPEC_PROJECT_ROOT/root/usr/share/familydns/lib.sh"
	PROGRESS_FILE="$TEST_TMP/progress" PID_FILE="$TEST_TMP/pid" STATE_DIR="$TEST_TMP/state" ACME_SSL="$TEST_TMP/acme"
	QLOG_DIR="$TEST_TMP/qlog" FIXTURE="$TEST_TMP/fixture" UCI_LOG="$TEST_TMP/uci.log"
	export FAMILYDNS_LIB PROGRESS_FILE PID_FILE STATE_DIR ACME_SSL QLOG_DIR FIXTURE UCI_LOG
	mkdir -p "$ACME_SSL" "$QLOG_DIR"
	echo cert > "$ACME_SSL/*.example.duckdns.org.fullchain.crt"
	echo key > "$ACME_SSL/*.example.duckdns.org.key"
	write_fixture
	# shellcheck source=/dev/null
	. "$TEST_TMP/harness.sh"
	uci_q() { fixture_uci "$@"; }
	resolveip() { echo 1.1.1.1; }
}

cleanup_env() {
	rm -rf "$TEST_TMP"
}

write_fixture() {
	cat > "$FIXTURE" <<'CFG'
familydns.settings=settings
familydns.settings.enabled=1
familydns.settings.domain=example.duckdns.org
familydns.settings.duckdns_token=secret-token
familydns.settings.email=me@example.com
familydns.settings.dot_port=853
familydns.everyone=device
familydns.everyone.name=Everyone else
familydns.everyone.profile=kids
familydns.settings.fallback=9.9.9.9
familydns.settings.blocklist=off
familydns.kids=profile
familydns.kids.name=Kids
familydns.kids.upstream=https://doh.cleanbrowsing.org/doh/family-filter/ tls://one.one.one.one
familydns.adult=profile
familydns.adult.name=Adult
familydns.adult.upstream=1.1.1.1:5353
familydns.bare=profile
familydns.bare.name=Bare
familydns.@device[0]=device
familydns.@device[0].name=Kid "One" <iPhone>
familydns.@device[0].client_id=kid1
familydns.@device[0].profile=kids
familydns.@device[0].lan_ip=192.168.1.50
familydns.@device[1]=device
familydns.@device[1].name=Dad
familydns.@device[1].client_id=dad
familydns.@device[1].profile=adult
CFG
}

fixture_uci() {
	case "$1" in
		get) awk -v k="$2" 'index($0, k "=") == 1 {print substr($0, length(k) + 2); exit}' "$FIXTURE" ;;
		show) cat "$FIXTURE" ;;
		*) return 1 ;;
	esac
}

record_uci() {
	uci_q() {
		case "$1" in
			get) fixture_uci get "$2" ;;
			*) echo "$*" >> "$UCI_LOG" ;;
		esac
	}
	: > "$UCI_LOG"
}

fixture_sed() {
	sed "$1" "$FIXTURE" > "$FIXTURE.new" && mv "$FIXTURE.new" "$FIXTURE"
}

fixture_add() {
	printf '%s\n' "$@" >> "$FIXTURE"
}

render_conf() {
	conf=$(render_dnsdist)
}

render_quiet() {
	render_dnsdist > /dev/null
}

count() {
	printf '%s\n' "$conf" | grep -cF -- "$1" || true
}

line_of() {
	printf '%s\n' "$conf" | grep -nF -- "$1" | head -n 1 | cut -d: -f1
}

before_line() {
	[ "$(line_of "$1")" -lt "$(line_of "$2")" ]
}

repeat_a() {
	printf 'a%.0s' $(seq 1 "$1")
}

json_valid() {
	printf '%s' "$1" | FORCE_COLOR=0 NO_COLOR=1 node -e 'JSON.parse(require("fs").readFileSync(0, "utf8"))' 2> /dev/null
}

json_get() {
	printf '%s' "$1" | FORCE_COLOR=0 NO_COLOR=1 node -e 'const d = JSON.parse(require("fs").readFileSync(0, "utf8")); const v = eval("d." + process.argv[1]); console.log(typeof v === "object" ? JSON.stringify(v) : v)' "$2"
}

uci_log_lines() {
	wc -l < "$UCI_LOG" | tr -d ' '
}

list_sum_with() {
	BLOCKLIST_FILE_ON=$1 list_sum
}
