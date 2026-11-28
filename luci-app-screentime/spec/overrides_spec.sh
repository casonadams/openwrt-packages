# Engine refusals call exit, so they run in a subshell to keep the example alive
in_subshell() {
	( "$@" )
}

schedule_field() {
	load_state
	decide lines | awk -F'|' -v k="$1" -v n="$2" '$2 == k {print $n}'
}

Describe "per-schedule overrides"
	BeforeEach 'spec_setup'
	AfterEach 'spec_cleanup'

	It "ignores a pre-upgrade global override line"
		echo "ignore 1900000000" > "$OVERRIDE_FILE"
		at sun 12 0
		When call state "$TV"
		The output should eq blocked
	End

	Describe "ignore downtime of the late schedule (opens Sun 23:00)"
		BeforeEach 'at sun 12 0; set_override ignore late >/dev/null'

		It "lasts until this schedule opens, not the next window of any schedule"
			When run cat "$OVERRIDE_FILE"
			The output should eq "late ignore $((1800000000 + 23 * 3600))"
		End

		It "allows the schedule's device"
			When call state "$TABLET"
			The output should eq allowed
		End

		It "leaves devices of other schedules blocked"
			When call state "$TV"
			The output should eq blocked
		End

		It "reports the schedule as open"
			When call schedule_field late 3
			The output should eq 1
		End

		It "reports the schedule's override"
			When call schedule_field late 4
			The output should eq ignore
		End

		It "reports the device as overridden"
			When call schedule_field "$TABLET" 4
			The output should eq override
		End

		It "keeps the device allowed through both windows until 01:00"
			When call schedule_field "$TABLET" 5
			The output should eq "$((13 * 3600))"
		End

		It "stays active a minute before the window"
			at sun 22 59
			When call state "$TABLET"
			The output should eq allowed
		End

		It "expires exactly at window open"
			at sun 23 0
			When call schedule_field late 4
			The output should eq none
		End
	End

	Describe "forced downtime of the Evening schedule (closes Sun 20:30)"
		BeforeEach 'at sun 12 0; set_override ignore late >/dev/null; at sun 19 0; set_override forced evening >/dev/null'

		It "finds the schedule by name and keeps both overrides"
			When run cut -d' ' -f1 "$OVERRIDE_FILE"
			The output should eq "late
schedule_a"
		End

		It "lasts until the window closes (Sun 20:30)"
			When run awk '$1 == "schedule_a" {print $3}' "$OVERRIDE_FILE"
			The output should eq "$((1800000000 + 20 * 3600 + 30 * 60))"
		End

		It "blocks devices only that schedule covers"
			When call state "$TV"
			The output should eq blocked
		End

		It "keeps a device another open schedule covers allowed"
			When call state "$TABLET"
			The output should eq allowed
		End

		It "resume drops only that schedule's override"
			clear_override late >/dev/null
			When run cut -d' ' -f1 "$OVERRIDE_FILE"
			The output should eq schedule_a
		End

		It "resumed schedule follows its windows again"
			clear_override late >/dev/null
			When call state "$TABLET"
			The output should eq blocked
		End

		It "ends when the window closes"
			at sun 20 30
			When call schedule_field schedule_a 4
			The output should eq none
		End

		It "resume without a schedule removes every override"
			clear_override >/dev/null
			The path "$OVERRIDE_FILE" should not be exist
		End
	End

	Describe "refused commands (Sun 23:30)"
		BeforeEach 'at sun 23 30'

		It "ignoring an open schedule is refused"
			When call in_subshell set_override ignore late
			The stderr should eq "Error: schedule 'late' is already open"
			The status should be failure
		End

		It "forcing a closed schedule is refused"
			When call in_subshell set_override forced Evening
			The stderr should eq "Error: schedule 'Evening' is already in downtime"
			The status should be failure
		End

		It "anonymous schedule is refused"
			When call in_subshell set_override ignore '@schedule[1]'
			The stderr should eq "Error: schedule '@schedule[1]' has no section name; name it with 'uci rename' first"
			The status should be failure
		End

		It "disabled schedule is refused"
			When call in_subshell clear_override '@schedule[3]'
			The stderr should eq "Error: no enabled schedule '@schedule[3]'"
			The status should be failure
		End

		It "refused commands write nothing"
			When call in_subshell set_override ignore late
			The status should be failure
			The stderr should be present
			The path "$OVERRIDE_FILE" should not be exist
		End
	End

	It "ignores malformed and unknown-schedule lines"
		printf 'late bogus 1900000000\nlate ignore soon\nnope ignore 1900000000\n' > "$OVERRIDE_FILE"
		at sun 12 0
		When call state "$TABLET"
		The output should eq blocked
	End
End
