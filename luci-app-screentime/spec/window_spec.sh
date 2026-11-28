next_change() {
	load_state
	decide lines | awk -F'|' -v m="$1" '$2 == m {print $5}'
}

schedule_a_change() {
	load_state
	decide lines | awk -F'|' '$2 == "schedule_a" {print $3 "|" $5 "|" $6}'
}

Describe "window evaluation (decide.awk)"
	BeforeEach 'spec_setup'
	AfterEach 'spec_cleanup'

	Describe "state at a given clock"
		Parameters
			"Mon 17:59 blocked before window"                   mon 17 59 "$TV"           blocked
			"Mon 18:00 allowed at window start"                 mon 18 0  "$TV"           allowed
			"Mon 20:29 allowed inside 2h30 window"              mon 20 29 "$TV"           allowed
			"Mon 20:30 blocked at window end"                   mon 20 30 "$TV"           blocked
			"Fri 06:00 blocked (window is evening)"             fri 6 0   "$TV"           blocked
			"Fri 21:59 allowed (12h clock start, 4h window)"    fri 21 59 "$TV"           allowed
			"Sat 10:14 blocked"                                 sat 10 14 "$TV"           blocked
			"Sat 19:00 allowed"                                 sat 19 0  "$TV"           allowed
			"disabled all-day schedule is ignored"              tue 12 0  "$TV"           blocked
			"device-scoped late window allows its device"       sun 23 30 "$TABLET"       allowed
			"device-scoped late window does not allow others"   sun 23 30 "$TV"           blocked
			"midnight-crossing window spills into Monday"       mon 0 59  "$TABLET"       allowed
			"midnight-crossing window ends at 01:00"            mon 1 0   "$TABLET"       blocked
			"window does not repeat the day before its start"   sat 23 30 "$TABLET"       blocked
			"disabled device is not managed"                    mon 18 0  aa:bb:cc:dd:ee:ff ""
			"invalid MAC is not managed"                        mon 18 0  not-a-mac       ""
			"uppercase MAC is normalised"                       mon 18 0  "$TV"           allowed
		End

		It "$1"
			at "$2" "$3" "$4"
			When call state "$5"
			The output should eq "$6"
		End
	End

	Describe "next change"
		It "blocked device: window opens in 1h"
			at mon 17 0
			When call next_change "$TV"
			The output should eq 3600
		End

		It "allowed device: window closes in 2h"
			at mon 18 30
			When call next_change "$TV"
			The output should eq 7200
		End

		It "schedule next change matches"
			at mon 17 0
			When call schedule_a_change
			The output should eq "0|3600|3600"
		End
	End

	Describe "master switch and no schedules"
		It "master switch off allows everything"
			sed "s/settings.enabled='1'/settings.enabled='0'/" "$TEST_TMP/fixture" > "$TEST_TMP/fixture.off"
			mv "$TEST_TMP/fixture.off" "$TEST_TMP/fixture"
			at sat 10 0
			When call state "$TV"
			The output should eq allowed
		End

		It "no schedules blocks 24/7"
			grep -v 'schedule' "$TEST_TMP/fixture" | sed "s/'0'/'1'/" > "$TEST_TMP/fixture.none"
			mv "$TEST_TMP/fixture.none" "$TEST_TMP/fixture"
			at mon 18 30
			When call state "$TV"
			The output should eq blocked
		End

		It "no schedules: no next change"
			grep -v 'schedule' "$TEST_TMP/fixture" | sed "s/'0'/'1'/" > "$TEST_TMP/fixture.none"
			mv "$TEST_TMP/fixture.none" "$TEST_TMP/fixture"
			at mon 18 30
			When call next_change "$TV"
			The output should eq -1
		End
	End
End
