Describe 'query counters'
	fake_api() {
		wget() {
			printf '%s' '{"rules": [{"action": "drop", "action-stats": {"": 0}, "creationOrder": 0, "id": 0, "matches": 0, "name": "limited", "rule": "x", "uuid": "a"}, {"action": "to pool kids", "action-stats": {"": 0}, "creationOrder": 1, "id": 1, "matches": 7, "name": "dev:kid1", "rule": "SNI", "uuid": "b"}, {"action": "to pool kids", "action-stats": {"": 0}, "creationOrder": 2, "id": 2, "matches": 5, "name": "dev:kid1", "rule": "Src", "uuid": "c"}, {"action": "to pool kids", "action-stats": {"": 0}, "creationOrder": 3, "id": 3, "matches": 1200, "name": "default", "rule": "All", "uuid": "d"}, {"action": "allow", "action-stats": {"": 0}, "creationOrder": 4, "id": 0, "matches": 3, "name": "nx:dev:kid1", "rule": "x", "uuid": "e"}, {"action": "allow", "action-stats": {"": 0}, "creationOrder": 5, "id": 1, "matches": 2, "name": "nx:dev:kid1", "rule": "x", "uuid": "f"}, {"action": "allow", "action-stats": {"": 0}, "creationOrder": 6, "id": 2, "matches": 9, "name": "nx:default", "rule": "x", "uuid": "g"}]}'
		}
	}
	unreachable_api() {
		wget() { return 1; }
	}
	counts_with() {
		sum_counts "$1" "$(rule_counts)"
	}
	counts_words() {
		rule_counts | tr '\n' ' ' | sed 's/ $//'
	}
	devices_with_counts() {
		devices_json "$(rule_counts)"
	}
	unnamed_rules() {
		printf '%s\n' "$conf" | grep '^add[A-Za-z]*Action' | grep -v 'PoolAction' | grep -vc 'name=' || true
	}
	mode() {
		stat -c %a "$1" 2> /dev/null || stat -f %Lp "$1"
	}

	Describe 'API'
		BeforeEach render_conf

		It 'is loopback only and keyed'
			The variable conf should include 'webserver("127.0.0.1:8083")'
		End

		It 'generates the key once and keeps it'
			key=$(api_key)
			When call api_key
			The output should eq "$key"
		End

		It 'writes the key into the config'
			key=$(api_key)
			The variable conf should include "apiKey=\"$key\""
		End

		It 'keeps the key file private'
			When call mode "$STATE_DIR/api.key"
			The output should eq 600
		End

		It 'names every rule so counts line up'
			When call unnamed_rules
			The output should eq 0
		End
	End

	Describe 'rule counts'
		BeforeEach fake_api

		It 'reads them from the API body'
			When call counts_words
			The output should eq 'limited 0 dev:kid1 7 dev:kid1 5 default 1200 nx:dev:kid1 3 nx:dev:kid1 2 nx:default 9'
		End

		It 'adds up a device SNI and LAN rules'
			When call counts_with dev:kid1
			The output should eq 12
		End

		It 'reports a rule that never matched as zero'
			When call counts_with limited
			The output should eq 0
		End

		It 'counts the default path'
			When call counts_with default
			The output should eq 1200
		End

		It 'counts the default sender blocked answers'
			When call counts_with nx:default
			The output should eq 9
		End

		It 'has no count for an unknown rule'
			When call counts_with dev:ghost
			The output should be blank
		End

		It 'is unknown without any counts'
			When call sum_counts default ""
			The output should be blank
		End

		It 'is empty when the API is unreachable'
			unreachable_api
			When call rule_counts
			The status should be failure
			The output should be blank
		End
	End

	Describe 'number_or_null'
		It 'turns unknown counts into JSON null'
			When call number_or_null ""
			The output should eq null
		End

		It 'keeps zero a number'
			When call number_or_null 0
			The output should eq 0
		End
	End

	Describe 'devices_json'
		BeforeEach fake_api

		It 'is valid'
			When call json_valid "$(devices_with_counts)"
			The status should be success
		End

		It 'carries the summed queries of a device'
			When call json_get "$(devices_with_counts)" 'at(0).queries'
			The output should eq 12
		End

		It 'is null for a device without counters'
			When call json_get "$(devices_with_counts)" 'at(1).queries'
			The output should eq null
		End

		It 'carries blocked answers, live and cached'
			When call json_get "$(devices_with_counts)" 'at(0).blocked'
			The output should eq 5
		End

		It 'is valid without any counts'
			When call json_valid "$(devices_json "")"
			The status should be success
		End
	End
End
