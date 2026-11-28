Describe 'settings'
	It 'accepts valid settings'
		When call validate_settings
		The status should be success
	End

	It 'derives the label'
		When call validate_settings
		The variable LABEL should eq example
	End

	It 'reports a missing token'
		fixture_sed 's/^familydns.settings.duckdns_token=.*/familydns.settings.duckdns_token=/'
		When call validate_settings
		The status should be failure
		The variable MSG should eq 'DuckDNS token is empty'
	End

	It 'rejects a non-duckdns domain'
		fixture_sed 's/^familydns.settings.domain=.*/familydns.settings.domain=example.com/'
		When call validate_settings
		The status should be failure
		The variable MSG should eq 'domain must be a single-label <name>.duckdns.org'
	End

	It 'defaults the LAN address to 192.168.1.1'
		When call lan_ip
		The output should eq 192.168.1.1
	End

	It 'lets the LAN address be overridden'
		LAN_IP=127.0.0.1
		When call lan_ip
		The output should eq 127.0.0.1
	End
End

Describe 'devices'
	It 'finds the device sections'
		When call device_sections
		The line 1 of output should eq '@device[0]'
		The line 2 of output should eq '@device[1]'
	End

	It 'does not list the default section as a device'
		When call device_sections
		The lines of output should eq 2
	End
End

Describe 'default section'
	enabled_default() {
		fixture_add familydns.everyone.enabled=1
	}
	legacy_settings() {
		fixture_sed '/^familydns.everyone/d'
		fixture_add familydns.settings.lan_profile=adult familydns.settings.lan_dns=1
		record_uci
		migrate_default
	}
	logged() {
		grep -qx "$1" "$UCI_LOG"
	}
	logged_deletes() {
		grep -c '^delete familydns.settings.lan_' "$UCI_LOG"
	}

	It 'names the network profile'
		When call lan_profile
		The output should eq kids
	End

	It 'keeps network DNS off until the default section enables it'
		When call default_enabled
		The status should be failure
	End

	It 'turns network DNS on with enabled=1'
		enabled_default
		When call default_enabled
		The status should be success
	End

	Describe 'migration'
		BeforeEach legacy_settings

		It 'creates the section with the old profile'
			When call logged 'set familydns.everyone.profile=adult'
			The status should be success
		End

		It 'keeps network DNS on'
			When call logged 'set familydns.everyone.enabled=1'
			The status should be success
		End

		It 'removes the old settings'
			When call logged_deletes
			The output should eq 2
		End

		It 'puts the section first'
			When call logged 'reorder familydns.everyone=0'
			The status should be success
		End
	End

	It 'does nothing when the section exists'
		record_uci
		migrate_default
		When call uci_log_lines
		The output should eq 0
	End
End

Describe 'duckdns_update'
	fake_reply() {
		sleep() { :; }
		wget() { printf '%s' "$FAKE_REPLY"; }
	}
	BeforeEach fake_reply

	It 'succeeds on an OK reply'
		FAKE_REPLY=OK
		When call duckdns_update example
		The status should be success
	End

	It 'blames the token or name on a KO reply'
		FAKE_REPLY=KO
		When call duckdns_update example
		The status should be failure
		The variable MSG should eq 'DuckDNS rejected the update (wrong token or name?)'
	End

	It 'blames connectivity, not the token, on an empty reply'
		FAKE_REPLY=
		When call duckdns_update example
		The status should be failure
		The variable MSG should eq "could not reach DuckDNS (check the router's DNS and internet access)"
	End
End

Describe 'progress'
	failed_progress() {
		progress_init
		progress_set ddns ok 'record updated'
		progress_set cert running ''
	}
	all_ok() {
		progress_init
		for s in $STAGES; do progress_set "$s" ok ''; done
	}
	live_process() {
		failed_progress
		echo $$ > "$PID_FILE"
	}
	dead_process() {
		failed_progress
		echo 99999999 > "$PID_FILE"
	}
	errored() {
		dead_process
		progress_set cert error 'no certificate'
	}
	progress_message() {
		json_get "$(progress_json)" message
	}

	It 'is idle without a progress file'
		When call progress_overall
		The output should eq idle
	End

	It 'is idle when fresh'
		progress_init
		When call progress_overall
		The output should eq idle
	End

	It 'is running for a running stage with a live process'
		live_process
		When call progress_overall
		The output should eq running
	End

	It 'is an error for a running stage whose process died'
		dead_process
		When call progress_overall
		The output should eq error
	End

	It 'lets an error win'
		errored
		When call progress_overall
		The output should eq error
	End

	It 'reports valid JSON'
		errored
		When call json_valid "$(progress_json)"
		The status should be success
	End

	It 'carries the error message in JSON'
		errored
		When call progress_message
		The output should eq 'no certificate'
	End

	It 'is ok when every stage is ok'
		all_ok
		When call progress_overall
		The output should eq ok
	End

	It 'lists all five stages'
		all_ok
		When call json_get "$(progress_json)" stages.length
		The output should eq 5
	End

	It 'ends with network DNS'
		all_ok
		When call json_get "$(progress_json)" 'stages[4].name'
		The output should eq lan
	End
End
