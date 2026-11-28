Describe 'blocklist rendering'
	Describe 'with blocking off'
		BeforeEach render_conf

		It 'renders no blocklist'
			When call count 'isBlocked'
			The output should eq 0
		End

		It 'declares FFI once'
			When call count 'ffi.cdef'
			The output should eq 1
		End

		It 'logs upstream, cached and router-made answers'
			When call count 'LuaFFIResponseAction(logAnswer)'
			The output should eq 3
		End

		It 'has no checksum without a downloaded list'
			When call list_sum_with 0
			The status should be failure
			The output should be blank
		End

		It 'reports valid JSON'
			When call json_valid "$(blocklist_json)"
			The status should be success
		End

		It 'reports an off list as inactive'
			When call json_get "$(blocklist_json)" active
			The output should eq false
		End

		It 'reports the preset'
			When call json_get "$(blocklist_json)" preset
			The output should eq off
		End
	End

	Describe 'with only own blocked domains'
		BeforeEach 'fixture_add familydns.settings.block=ads.test'
		BeforeEach render_conf

		It 'works without any downloaded list'
			The variable conf should include 'blocked["ads.test"] = true'
		End

		It 'enforces them'
			The variable conf should include 'LuaFFIRule(isBlocked)'
		End

		It 'reads no list file'
			When call count 'io.lines'
			The output should eq 0
		End

		It 'has no unfiltered pool without Never block domains'
			When call count 'unfiltered'
			The output should eq 0
		End
	End

	Describe 'with only Never block domains'
		BeforeEach 'fixture_add familydns.settings.allow=ok.test'
		BeforeEach render_conf

		It 'works with blocking off'
			The variable conf should include 'allowed["ok.test"] = true'
		End

		It 'still bypasses the filtering upstreams'
			The variable conf should include 'LuaFFIRule(isAllowed), PoolAction("unfiltered")'
		End

		It 'blocks nothing'
			When call count 'LuaFFIRule(isBlocked)'
			The output should eq 0
		End
	End

	Describe 'blocked_total'
		It 'adds the filter answers and ours'
			When call blocked_total dev:kid1 "$(printf 'nx:dev:kid1 3\nblock:dev:kid1 4\nnx:default 9')"
			The output should eq 7
		End

		It 'is unknown without counters'
			When call blocked_total dev:kid1 ""
			The output should be blank
		End
	End
End
