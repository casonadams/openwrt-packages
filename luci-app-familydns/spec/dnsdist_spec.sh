Describe 'render_dnsdist'
	mapped_dns() {
		resolveip() {
			case "$4" in
				doh.cleanbrowsing.org) echo 185.228.168.10 ;;
				one.one.one.one) echo 1.1.1.1 ;;
			esac
		}
	}
	no_dns() {
		resolveip() { :; }
	}
	BeforeEach mapped_dns

	It 'succeeds'
		When call render_dnsdist
		The status should be success
		The output should be present
	End

	Describe 'with the default fixture'
		BeforeEach render_conf

		It 'listens for DoT with the wildcard cert'
			The variable conf should include "addTLSLocal(\"0.0.0.0:853\", \"$ACME_SSL/*.example.duckdns.org.fullchain.crt\""
		End

		It 'listens for plain DNS on loopback, the LAN address and IPv6'
			When call count ':5300'
			The output should eq 3
		End

		It 'listens for plain DNS on IPv6 for redirected queries'
			The variable conf should include 'addLocal("[::]:5300")'
		End

		It 'resolves the kids DoH upstream and orders it first'
			The variable conf should include 'address="185.228.168.10:443", pool="kids", order=1,'
		End

		It 'orders the kids DoT upstream second'
			The variable conf should include 'address="1.1.1.1:853", pool="kids", order=2,'
		End

		It 'keeps the port of the adult plain upstream'
			The variable conf should include 'address="1.1.1.1:5353", pool="adult", order=1,'
		End

		It 'puts fallback servers after every profile upstream'
			The variable conf should include 'address="9.9.9.9:53", pool="kids", order=101'
		End

		It 'gives an unused profile no pool'
			When call count 'pool="bare"'
			The output should eq 0
		End

		It 'defaults the per-address rate limit to 500'
			The variable conf should include 'MaxQPSIPRule(500, 32, 128)'
		End

		It 'matches DoT names by SNI and tags them'
			The variable conf should include 'addAction(AndRule({SNIRule("kid1.example.duckdns.org"), NotRule(TagRule("who"))}), SetTagAction("who", "dev:kid1"), {name="dev:kid1"})'
		End

		It 'sends a tagged query to its profile'
			The variable conf should include 'addAction(TagRule("who", "dev:kid1"), PoolAction("kids"))'
		End

		It 'makes an untagged query the default sender'
			The variable conf should include 'addAction(NotRule(TagRule("who")), SetTagAction("who", "default"), {name="default"})'
		End

		It 'counts NXDOMAIN answers per device, live and from the cache'
			When call count 'name="nx:dev:kid1"'
			The output should eq 2
		End

		It 'counts NXDOMAIN answers for the default sender too'
			When call count 'name="nx:default"'
			The output should eq 2
		End

		It 'tags a device by its LAN address unless already tagged'
			The variable conf should include 'addAction(AndRule({NetmaskGroupRule("192.168.1.50"), NotRule(TagRule("who"))}), SetTagAction("who", "dev:kid1"), {name="dev:kid1"})'
		End

		It 'refuses an unknown name outside the LAN'
			The variable conf should include 'SNIRule("kid1.example.duckdns.org"), SNIRule("dad.example.duckdns.org")}))}), RCodeAction(DNSRCode.REFUSED), {name="refused"})'
		End

		It 'sends local names to dnsmasq'
			The variable conf should include 'addAction(SuffixMatchNodeRule(localnames), PoolAction("local"), {name="local"})'
		End

		It 'sends everything else to the network profile'
			The variable conf should include 'addAction(TagRule("who", "default"), PoolAction("kids"))'
		End

		It 'puts the default pool rule after the device pool rules'
			When call before_line 'TagRule("who", "dev:kid1"), PoolAction' 'TagRule("who", "default"), PoolAction'
			The status should be success
		End

		It 'puts the refuse rule before any tagging'
			When call before_line REFUSED 'SetTagAction("who", "dev:kid1")'
			The status should be success
		End
	End

	Describe 'variations'
		It 'leaves the rate limit off at 0'
			fixture_add familydns.settings.ratelimit=0
			When call render_dnsdist
			The output should not include MaxQPSIPRule
		End

		It 'has no DoT listener without a key'
			rm "$ACME_SSL"/*.key
			When call render_dnsdist
			The output should not include addTLSLocal
		End

		It 'refuses every outside source without devices'
			fixture_sed '/^familydns.@device/d'
			When call render_dnsdist
			The output should include 'addAction(NotRule(NetmaskGroupRule(private)), RCodeAction(DNSRCode.REFUSED), {name="refused"})'
		End
	End

	Describe 'configuration errors'
		It 'reports a device with a missing profile'
			fixture_sed 's/^familydns.@device\[1\].profile=adult/familydns.@device[1].profile=ghost/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "device 'dad' uses the missing profile 'ghost'"
		End

		It 'reports a missing network profile'
			fixture_sed 's/^familydns.everyone.profile=.*/familydns.everyone.profile=ghost/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "network profile 'ghost' does not exist"
		End

		It 'reports an invalid client id'
			fixture_sed 's/^familydns.@device\[0\].client_id=.*/familydns.@device[0].client_id=Bad_ID/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "device 'Bad_ID' has an invalid client id"
		End

		It 'reports an invalid LAN address'
			fixture_sed 's/^familydns.@device\[0\].lan_ip=.*/familydns.@device[0].lan_ip=10.0.0/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "device 'kid1' has an invalid LAN address '10.0.0'"
		End

		It 'reports a profile without upstreams, not hidden by the fallback'
			fixture_sed 's/^familydns.kids.upstream=.*/familydns.kids.upstream=/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "profile 'kids' has no upstream servers"
		End

		It 'reports an invalid upstream'
			fixture_sed 's/^familydns.kids.upstream=.*/familydns.kids.upstream=quic:\/\/x/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "invalid upstream 'quic://x' for profile 'kids'"
		End
	End

	Describe 'unresolvable upstreams'
		BeforeEach no_dns

		It 'reports a profile whose upstreams cannot be resolved'
			fixture_sed 's/^familydns.settings.fallback=.*//'
			fixture_sed 's/^familydns.kids.upstream=.*/familydns.kids.upstream=tls:\/\/one.one.one.one/'
			When call render_quiet
			The status should be failure
			The variable MSG should eq "profile 'kids' has no reachable upstream (check the router's DNS)"
		End

		It 'reports an unresolvable Never block upstream'
			fixture_add familydns.settings.allow=ok.test
			When call render_quiet
			The status should be failure
			The variable MSG should eq "the Never block pool has no reachable upstream (check the router's DNS)"
		End

		It 'keeps the last good answer through a DNS outage'
			resolveip() { echo 1.1.1.1; }
			render_dnsdist > /dev/null
			no_dns
			When call resolve_upstream_ip one.one.one.one
			The output should eq 1.1.1.1
		End

		It 'uses an IP literal as is'
			When call resolve_upstream_ip 192.0.2.9
			The output should eq 192.0.2.9
		End
	End
End
