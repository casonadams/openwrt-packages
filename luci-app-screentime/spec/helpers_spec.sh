Describe "helpers"
	BeforeEach 'spec_setup'
	AfterEach 'spec_cleanup'

	Describe "newly_blocked"
		It "returns only additions"
			When call newly_blocked "$(printf 'a\nb')" a
			The output should eq b
		End

		It "returns all blocked MACs when the previous set is empty"
			When call newly_blocked a ''
			The output should eq a
		End
	End

	Describe "fmt_duration"
		Parameters
			"formats hours and minutes" 7500 "2h 05m"
			"reports no change as a dash" -1 "-"
		End

		It "$1"
			When call fmt_duration "$2"
			The output should eq "$3"
		End
	End

	Describe "ips_for_mac"
		It "merges neighbours (v4 + v6)"
			When call ips_for_mac "$TV"
			The output should eq "10.0.0.5
fd00::5"
		End
	End

	Describe "mac_valid"
		It "accepts a valid MAC"
			When call mac_valid 00:11:22:AA:bb:cc
			The status should be success
		End

		It "rejects an invalid MAC"
			When call mac_valid 00:11:22
			The status should be failure
		End
	End
End
