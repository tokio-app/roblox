--!nocheck
--!nolint UnknownGlobal
-- The levels in Course.ORDER, for Roblox (the tests require each module themselves).

local Course = require(script.Parent:WaitForChild("Course")) :: any

local list = {}
for _, id in Course.ORDER do
	table.insert(list, require(script:WaitForChild(id)) :: any)
end
return list
