Describe 'query log'
	snapshot='{"now":5,"devices":{"dev:kid1":[[4,"ads.example.com",1,3]]}}'
	responder() {
		for _ in 1 2 3 4 5 6 7 8 9 10; do
			token=$(cat "$QLOG_REQ" 2> /dev/null)
			[ -n "$token" ] && { printf '%s\n%s\n' "$token" "$snapshot" > "$QLOG_OUT"; break; }
			sleep 0.2
		done
	}
	log_with_responder() {
		responder &
		cmd_log
		status=$?
		wait
		return $status
	}
	stale_snapshot() {
		printf 'old-token\n%s\n' "$snapshot" > "$QLOG_OUT"
		QLOG_TRIES=1
	}

	It "returns the resolver's answer to this request"
		When call log_with_responder
		The output should eq "$snapshot"
	End

	It 'never returns a stale snapshot'
		stale_snapshot
		When call cmd_log
		The status should eq 1
		The stderr should be present
	End
End

Describe 'allow and block from the log'
	allowed_ads() {
		printf 'familydns.settings.allow=ads.example.com\n' > "$FIXTURE"
		record_uci
	}
	logged_commands() {
		tr '\n' '|' < "$UCI_LOG" | sed 's/|$//'
	}
	rejected_log_lines() {
		(cmd_lists block 'not a domain' 2> /dev/null)
		uci_log_lines
	}
	BeforeEach allowed_ads

	It 'moves a blocked domain from Never block to Always block'
		cmd_lists block ADS.Example.com > /dev/null
		When call logged_commands
		The output should eq 'del_list familydns.settings.allow=ads.example.com|add_list familydns.settings.block=ads.example.com|commit familydns'
	End

	It 'does not add a listed domain twice'
		cmd_lists allow ads.example.com > /dev/null
		When call grep -c add_list "$UCI_LOG"
		The output should eq 0
		The status should be failure
	End

	It 'rejects a non-domain'
		When call cmd_lists block 'not a domain'
		The status should eq 1
		The stderr should be present
	End

	It 'writes nothing for a non-domain'
		When call rejected_log_lines
		The output should eq 0
	End
End
