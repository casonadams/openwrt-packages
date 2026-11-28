Describe 'escaping'
	It 'json_escape escapes quotes and backslashes'
		When call json_escape 'a"b\c'
		The output should eq 'a\"b\\c'
	End

	It 'json_escape flattens newlines'
		When call json_escape "$(printf 'a\nb')"
		The output should eq 'a b'
	End

	It 'xml_escape escapes markup'
		When call xml_escape '<a> & "b"'
		The output should eq '&lt;a&gt; &amp; &quot;b&quot;'
	End
End

Describe 'slugify'
	It 'turns a device name into an id'
		When call slugify "Kid 1's iPhone!"
		The output should eq 'kid-1-s-iphone'
	End

	It 'trims separators'
		When call slugify '  --Dad--  '
		The output should eq 'dad'
	End

	It 'caps the id at 63 characters'
		When call slugify "$(repeat_a 80)"
		The length of output should eq 63
	End
End

Describe 'valid_client_id'
	Describe 'accepts'
		Parameters:value kid1 a a-b 0x9
		It "$1"
			When call valid_client_id "$1"
			The status should be success
		End
	End

	It 'accepts 63 characters'
		When call valid_client_id "$(repeat_a 63)"
		The status should be success
	End

	Describe 'rejects'
		Parameters:value '' -kid kid- Kid1 kid_1 'kid 1' kid.one
		It "'$1'"
			When call valid_client_id "$1"
			The status should be failure
		End
	End

	It 'rejects 64 characters'
		When call valid_client_id "$(repeat_a 64)"
		The status should be failure
	End
End

Describe 'duck_label'
	It 'extracts the label'
		When call duck_label example.duckdns.org
		The output should eq example
	End

	Describe 'rejects'
		Parameters:value example.com a.b.duckdns.org
		It "$1"
			When call duck_label "$1"
			The status should be failure
		End
	End
End

Describe 'days_until'
	Parameters
		'in the future' 2027-01-29T18:47:40Z 2026-10-31 90
		'across a leap day' 2028-03-01T00:00:00Z 2027-03-01 366
		'when expired' 2026-10-28T00:00:00Z 2026-10-31 -3
	End

	It "$1"
		When call days_until "$2" "$3"
		The output should eq "$4"
	End
End

Describe 'enddate_iso'
	Parameters
		'converts openssl dates' 'Jan 29 18:47:40 2027 GMT' 2027-01-29T18:47:40Z
		'handles a space-padded day' 'Dec  9 01:02:03 2026 GMT' 2026-12-09T01:02:03Z
	End

	It "$1"
		When call enddate_iso "$2"
		The output should eq "$3"
	End
End

Describe 'valid_lan_id'
	Describe 'accepts'
		Parameters:value 192.168.1.50 10.0.0.0/8 255.255.255.255/32
		It "$1"
			When call valid_lan_id "$1"
			The status should be success
		End
	End

	Describe 'rejects'
		Parameters:value '' 192.168.1 192.168.1.256 192.168.1.1/33 192.168.1.1/ abc 1.2.3.4.5 ' 1.2.3.4'
		It "'$1'"
			When call valid_lan_id "$1"
			The status should be failure
		End
	End
End

Describe 'parse_upstream'
	Describe 'DoH'
		Parameters
			https://doh.cleanbrowsing.org/doh/family-filter/ doh doh.cleanbrowsing.org 443 /doh/family-filter/
			https://dns.example:8443 doh dns.example 8443 /dns-query
		End

		It "parses $1"
			When call parse_upstream "$1"
			The variable UP_KIND should eq "$2"
			The variable UP_HOST should eq "$3"
			The variable UP_PORT should eq "$4"
			The variable UP_PATH should eq "$5"
		End
	End

	Describe 'DoT and plain'
		Parameters
			tls://one.one.one.one dot one.one.one.one 853
			9.9.9.9 plain 9.9.9.9 53
			127.0.0.1:5353 plain 127.0.0.1 5353
		End

		It "parses $1"
			When call parse_upstream "$1"
			The variable UP_KIND should eq "$2"
			The variable UP_HOST should eq "$3"
			The variable UP_PORT should eq "$4"
		End
	End

	Describe 'rejects'
		Parameters:value '' dns.example 'tls://' tls://a:b tls://a/path https://a:0 https://a:70000 'https://a b' 300.1.1.1 1.1.1.1/24 quic://x
		It "'$1'"
			When call parse_upstream "$1"
			The status should be failure
		End
	End
End

Describe 'server_lua'
	server_for() {
		parse_upstream "$1" && shift && server_lua "$@"
	}

	It 'writes a DoH server line'
		When call server_for https://doh.example/dns-query kids 1 203.0.113.5
		The output should eq 'newServer({address="203.0.113.5:443", pool="kids", order=1, checkInterval=30, tls="openssl", subjectName="doh.example", validateCertificates=true, caStore="/etc/ssl/certs/ca-certificates.crt", dohPath="/dns-query"})'
	End

	It 'writes a DoT server line without dohPath and escapes the pool'
		When call server_for tls://dot.example:8853 'p"q' 2 203.0.113.6
		The output should eq 'newServer({address="203.0.113.6:8853", pool="p\"q", order=2, checkInterval=30, tls="openssl", subjectName="dot.example", validateCertificates=true, caStore="/etc/ssl/certs/ca-certificates.crt"})'
	End

	It 'writes a bare address for a plain server'
		When call server_for 1.1.1.1 kids 101 1.1.1.1
		The output should eq 'newServer({address="1.1.1.1:53", pool="kids", order=101, checkInterval=30})'
	End
End
