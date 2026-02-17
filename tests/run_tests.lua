local sep = package.config:sub(1, 1)
local function getScriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then source = source:sub(2) end
  return source:match("^(.*)[/\\\\]") or "."
end

local testDir = getScriptDir()
package.path = package.path .. ";" .. testDir .. sep .. "?.lua"

local luaunit = require("luaunit")

require("test_enhanced_critical")
require("test_enhanced_critical_damage")

os.exit(luaunit.LuaUnit.run())
