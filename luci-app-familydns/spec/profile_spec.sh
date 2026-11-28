Describe 'Apple profile'
	make_profiles() {
		MC_NAME='Kid "One" <iPhone>' MC_CLIENT_ID=kid1 MC_DOMAIN=example.duckdns.org MC_IP=203.0.113.7 MC_FAILOVER=1 \
			MC_UUID1=11111111-1111-1111-1111-111111111111 MC_UUID2=22222222-2222-2222-2222-222222222222 mobileconfig > "$TEST_TMP/open.mobileconfig"
		MC_NAME=Dad MC_CLIENT_ID=dad MC_DOMAIN=example.duckdns.org MC_IP='' MC_FAILOVER=0 \
			MC_UUID1=11111111-1111-1111-1111-111111111111 MC_UUID2=22222222-2222-2222-2222-222222222222 mobileconfig > "$TEST_TMP/nofailover.mobileconfig"
	}
	lint_profile() {
		if command -v plutil > /dev/null 2>&1; then
			plutil -lint "$TEST_TMP/open.mobileconfig" > /dev/null 2>&1
		else
			xmllint --noout "$TEST_TMP/open.mobileconfig" 2> /dev/null
		fi
	}
	no_linter() {
		! command -v plutil > /dev/null 2>&1 && ! command -v xmllint > /dev/null 2>&1
	}
	BeforeEach make_profiles

	It 'is a valid plist or well-formed XML'
		Skip if 'neither plutil nor xmllint is installed' no_linter
		When call lint_profile
		The status should be success
	End

	It 'uses <id>.<domain> as the DoT host'
		The contents of file "$TEST_TMP/open.mobileconfig" should include '<string>kid1.example.duckdns.org</string>'
	End

	It 'includes the bootstrap address when known'
		The contents of file "$TEST_TMP/open.mobileconfig" should include '<string>203.0.113.7</string>'
	End

	It 'XML-escapes the name'
		The contents of file "$TEST_TMP/open.mobileconfig" should include 'Kid &quot;One&quot; &lt;iPhone&gt; DNS'
	End

	It 'allows failover when asked'
		The contents of file "$TEST_TMP/open.mobileconfig" should include '<key>AllowFailover</key><true/>'
	End

	It 'omits failover when off'
		The contents of file "$TEST_TMP/nofailover.mobileconfig" should not include AllowFailover
	End

	It 'can always be removed'
		When call grep -c -E 'ProhibitDisablement|PayloadRemovalDisallowed' "$TEST_TMP/open.mobileconfig"
		The output should eq 0
		The status should be failure
	End

	It 'has no ServerAddresses when the IP is unknown'
		The contents of file "$TEST_TMP/nofailover.mobileconfig" should not include ServerAddresses
	End

	It 'fails closed when the failover setting is absent'
		When call cmd_profile kid1
		The output should not include AllowFailover
	End

	It 'allows failover when it is switched on'
		fixture_add familydns.settings.allow_failover=1
		When call cmd_profile kid1
		The output should include '<key>AllowFailover</key><true/>'
	End
End
