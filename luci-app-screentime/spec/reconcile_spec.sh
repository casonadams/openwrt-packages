Describe "reconcile (nft set and flow teardown)"
	BeforeEach 'spec_setup'
	AfterEach 'spec_cleanup'

	Describe "downtime (Mon 17:00)"
		BeforeEach 'reconcile_at mon 17 0'

		It "puts both devices in the blocked set"
			When run cat "$STATE_FILE"
			The output should eq "$TV
$TABLET"
		End

		It "writes a private nft table"
			When call ruleset
			The output should include "table inet screentime"
		End

		It "lists the blocked MACs in the set"
			When call ruleset
			The output should include "elements = { $TV, $TABLET }"
		End

		It "flushes IPv4 flows of the blocked device"
			When call calls
			The output should include "conntrack -f ipv4 -D -s 10.0.0.5"
		End

		It "flushes IPv6 flows of the blocked device"
			When call calls
			The output should include "conntrack -f ipv6 -D -d fd00::5"
		End

		It "releases the lock"
			The path "$LOCK_DIR" should not be exist
		End
	End

	Describe "unchanged state"
		BeforeEach 'reconcile_at mon 17 0; rm -f "$CALLS"'

		It "does not touch nft again"
			reconcile
			When call calls
			The output should eq ""
		End
	End

	Describe "window open (Mon 18:00)"
		BeforeEach 'reconcile_at mon 17 0; reconcile_at mon 18 0'

		It "empties the blocked set"
			When run sed '/^$/d' "$STATE_FILE"
			The output should eq ""
		End

		It "leaves the set without elements"
			When call ruleset
			The output should not include "elements"
		End
	End

	Describe "window close (Mon 20:30)"
		BeforeEach 'reconcile_at mon 17 0; reconcile_at mon 18 0; rm -f "$CALLS"; reconcile_at mon 20 30'

		It "refills the blocked set"
			When call ruleset
			The output should include "elements = { $TV, $TABLET }"
		End

		It "flushes flows of the newly blocked device"
			When call calls
			The output should include "conntrack -f ipv4 -D -s 10.0.0.5"
		End
	End

	Describe "missing table"
		BeforeEach 'reconcile_at mon 17 0; rm -f "$CALLS" "$TEST_TMP/table"'

		It "is recreated even if the state is unchanged"
			reconcile
			When call ruleset
			The output should include "table inet screentime"
		End

		It "does not flush flows when recreated"
			reconcile
			When call calls
			The output should eq "nft apply"
		End
	End

	Describe "before NTP sync"
		BeforeEach 'export SCREENTIME_CLOCK="mon 100 1000"'

		It "changes no ruleset"
			reconcile
			When call ruleset
			The output should eq ""
		End

		It "runs no nft or conntrack command"
			reconcile
			When call calls
			The output should eq ""
		End
	End

	Describe "teardown"
		BeforeEach 'reconcile_at mon 17 0; mkdir "$LOCK_DIR"'

		It "removes the state file"
			When call cmd_teardown
			The path "$STATE_FILE" should not be exist
		End

		It "removes the nft table"
			When call cmd_teardown
			The path "$TEST_TMP/table" should not be exist
		End

		It "removes a stale lock"
			When call cmd_teardown
			The path "$LOCK_DIR" should not be exist
		End
	End
End
