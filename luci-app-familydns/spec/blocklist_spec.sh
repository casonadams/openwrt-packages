Describe 'blocklist'
	normalized() {
		printf '%s\n' "$@" | normalize_blocklist | tr '\n' ' ' | sed 's/ $//'
	}
	wget_list() {
		wget() { printf '%s\n' ads.example.com tracker.example.net ok.example.com > "$5"; }
	}
	wget_tiny() {
		wget() { printf '%s\n' a.example.com b.example.com > "$5"; }
	}
	wget_fails() {
		wget() { return 1; }
	}
	custom_list() {
		fixture_sed '/^familydns.settings.blocklist=off/d'
		fixture_add familydns.settings.blocklist=custom familydns.settings.blocklist_url=http://list.test/l.txt \
			"familydns.settings.allow=ok.example.com Bad_Entry" "familydns.settings.block=Mine.Example.ORG nonsense"
		wget_list
		render_conf
	}
	switch_to_preset() {
		GOOD=$(cat "$BLOCKLIST_FILE")
		fixture_sed '/^familydns.settings.blocklist_url=/d'
		fixture_sed 's/^familydns.settings.blocklist=custom/familydns.settings.blocklist=hagezi/'
		rm -f "$STATE_DIR/blocklist.src"
	}
	list_words() {
		tr '\n' ' ' < "$BLOCKLIST_FILE" | sed 's/ $//'
	}
	file_sum() {
		md5sum "$BLOCKLIST_FILE" | cut -d' ' -f1
	}

	Describe 'presets'
		It 'defaults to hagezi'
			fixture_sed '/^familydns.settings.blocklist=/d'
			When call blocklist_preset
			The output should eq hagezi
		End

		It 'knows the hagezi url'
			When call blocklist_url hagezi
			The output should include 'hagezi/dns-blocklists'
			The output should include 'multi-onlydomains.txt'
		End

		It 'knows stevenblack is a hosts file'
			When call blocklist_url stevenblack
			The output should include 'StevenBlack/hosts'
		End

		It 'has no source when off'
			When call blocklist_source
			The output should be blank
		End

		It 'is disabled when off'
			When call blocklist_enabled
			The status should be failure
		End

		It 'turns lists of every common format into sorted unique domains'
			When call normalized '# c' 'Ads.Example.COM' '*.wild.example.net' '||adblock.example.org^$third-party' '@@||allowed.example.org^' '0.0.0.0 hosts.example.com' '127.0.0.1 localhost' '0.0.0.0 0.0.0.0' 'http://path.example.com/x' 'dup.example.com' 'dup.example.com' 'trailing.example.com.' 'single'
			The output should eq 'adblock.example.org ads.example.com dup.example.com hosts.example.com trailing.example.com wild.example.net'
		End
	End

	Describe 'a custom list'
		BeforeEach custom_list

		It 'renders'
			When call render_quiet
			The status should be success
		End

		It 'is downloaded and normalised'
			When call list_words
			The output should eq 'ads.example.com ok.example.com tracker.example.net'
		End

		It 'remembers its source'
			When call cat "$STATE_DIR/blocklist.src"
			The output should eq http://list.test/l.txt
		End

		It 'is loaded by dnsdist'
			The variable conf should include "local blocklistFile = \"$BLOCKLIST_FILE\""
		End

		It 'embeds allowed domains and drops invalid ones'
			When call count 'allowed['
			The output should eq 1
		End

		It 'lists an allowed domain'
			The variable conf should include 'allowed["ok.example.com"] = true'
		End

		It 'sends allowed domains past the filtering upstreams'
			The variable conf should include 'addAction(LuaFFIRule(isAllowed), PoolAction("unfiltered"), {name="allowed"})'
		End

		It 'gives the unfiltered pool an encrypted upstream'
			The variable conf should include 'pool="unfiltered", order=1, checkInterval=30, tls="openssl", subjectName="cloudflare-dns.com"'
		End

		It 'makes the unfiltered upstream DoH'
			The variable conf should include 'dohPath="/dns-query"})'
		End

		It 'routes allowed domains before the device pools'
			When call before_line 'isAllowed), PoolAction' 'TagRule("who", "dev:kid1"), PoolAction'
			The status should be success
		End

		It 'lowercases a custom blocked domain and drops invalid ones'
			When call count 'blocked["'
			The output should eq 1
		End

		It 'lists the custom blocked domain'
			The variable conf should include 'blocked["mine.example.org"] = true'
		End

		It 'reads the query name through FFI'
			The variable conf should include 'LuaFFIRule(isBlocked)'
		End

		It 'gives each sender a block rule'
			When call count 'RCodeAction(DNSRCode.NXDOMAIN), {name="block:'
			The output should eq 3
		End

		It 'blocks the default sender too'
			The variable conf should include '{name="block:default"}'
		End

		It 'blocks after tagging and before routing'
			When call before_line 'SetTagAction("who", "default")' 'LuaFFIRule(isBlocked)'
			The status should be success
		End

		It 'blocks before routing to the device pools'
			When call before_line 'LuaFFIRule(isBlocked)' 'TagRule("who", "dev:kid1"), PoolAction'
			The status should be success
		End

		It 'declares FFI once with the list on'
			When call count 'ffi.cdef'
			The output should eq 1
		End

		It 'logs queries before the NXDOMAIN counters end response rules'
			When call before_line '{name="qlog"}' '{name="nx:'
			The status should be success
		End

		It 'checksums the list file'
			When call list_sum_with 1
			The output should eq "$(file_sum)"
		End

		It 'has no checksum without blocking'
			When call list_sum_with 0
			The status should be failure
			The output should be blank
		End
	End

	Describe 'downloads'
		BeforeEach custom_list

		It 'refuses a suspiciously small preset download'
			switch_to_preset
			wget_tiny
			When call fetch_blocklist
			The status should be failure
			The variable MSG should eq 'the downloaded blocklist looks wrong'
			The contents of file "$BLOCKLIST_FILE" should eq "$GOOD"
		End

		It 'reports a failed download and keeps the old list'
			GOOD=$(cat "$BLOCKLIST_FILE")
			rm -f "$STATE_DIR/blocklist.src"
			wget_fails
			When call fetch_blocklist
			The status should be failure
			The variable MSG should eq 'could not download the blocklist'
			The contents of file "$BLOCKLIST_FILE" should eq "$GOOD"
		End
	End
End
