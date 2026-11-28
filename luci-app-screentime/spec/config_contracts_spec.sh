check_contracts() {
	node -e '
const fs = require("fs");
const [menuFile, aclFile] = process.argv.slice(1);
const menu = JSON.parse(fs.readFileSync(menuFile, "utf8"));
if (!menu["admin/services/screentime"]) throw new Error("Missing menu entry");
if (menu["admin/services/screentime"].action.type !== "view") throw new Error("Invalid menu action type");

const acl = JSON.parse(fs.readFileSync(aclFile, "utf8"));
if (!acl["luci-app-screentime"]) throw new Error("Missing ACL root");
const readAcl = acl["luci-app-screentime"].read;
const writeAcl = acl["luci-app-screentime"].write;
if (!readAcl.uci.includes("screentime")) throw new Error("Missing UCI read ACL");
if (!writeAcl.uci.includes("screentime")) throw new Error("Missing UCI write ACL");
if (!writeAcl.file["/usr/bin/screentime"]) throw new Error("Missing file exec ACL");
' "$SHELLSPEC_PROJECT_ROOT/root/usr/share/luci/menu.d/luci-app-screentime.json" \
		"$SHELLSPEC_PROJECT_ROOT/root/usr/share/rpcd/acl.d/luci-app-screentime.json"
}

Describe "LuCI menu and RPCD ACL contracts"
	It "are valid"
		When call check_contracts
		The status should be success
	End
End
