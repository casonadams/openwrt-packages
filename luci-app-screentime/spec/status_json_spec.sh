check_status_json() {
	node -e '
const fs = require("fs");
const s = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
const tv = s.devices.find(d => d.mac === "00:00:5e:00:53:01");
const a = s.schedules.find(x => x.id === "schedule_a");
const ok = s.enabled === 1 && tv.allowed === true && tv.name === "Living Room TV" && tv.by === "schedule_a"
	&& tv.change_at === s.now + 7200 && s.devices.length === 2 && s.schedules.length === 3
	&& a.name === "Evening" && a.open === true && a.override === "none" && a.change_at === s.now + 7200;
process.exit(ok ? 0 : 1);
' "$1"
}

# by_of <file>: "<mac>=<by>" per device, null when no open schedule covers it
by_of() {
	node -e '
const s = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8"));
console.log(s.devices.map(d => d.mac + "=" + d.by).join(" "));
' "$1"
}

Describe "status --json"
	BeforeEach 'spec_setup'
	AfterEach 'spec_cleanup'

	It "is valid and consistent with the schedules"
		at mon 18 30
		cmd_status_json > "$TEST_TMP/status.json"
		When call check_status_json "$TEST_TMP/status.json"
		The status should be success
	End

	It "names the targeted schedule that allows a device and none for the others"
		at sun 23 30
		cmd_status_json > "$TEST_TMP/status.json"
		When call by_of "$TEST_TMP/status.json"
		The output should eq "$TV=null $TABLET=late"
	End
End
