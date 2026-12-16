local root = os.getenv("SWICUI_DIR") or "../SwicUI"
local check = dofile(root.."/tests/coverage.lua")
check("SwicPreflight", {"tests/run.lua", "tests/vendors.lua", "tests/shopping.lua", "tests/disenchant.lua", "tests/town.lua", "tests/restock.lua", "tests/actions.lua", "tests/ui/run.lua"})
