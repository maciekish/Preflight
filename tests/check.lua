local toc = assert(io.open("SwicPreflight/SwicPreflight.toc", "r"))
local manifest = toc:read("*a")
toc:close()
assert(manifest:match("## X%-Curse%-Project%-ID: (%d+)") == "1880597", "wrong CurseForge project")

local root = os.getenv("SWICUI_DIR") or "../SwicUI"
local check = dofile(root.."/tests/coverage.lua")
check("SwicPreflight", {"tests/run.lua", "tests/departures.lua", "tests/updates.lua", "tests/roles.lua", "tests/snooze.lua", "tests/ranges.lua", "tests/vendors.lua", "tests/shopping.lua", "tests/disenchant.lua", "tests/town.lua", "tests/restock.lua", "tests/actions.lua", "tests/ui/run.lua","tests/ui/merchant.lua","tests/ui/preferences.lua"})
