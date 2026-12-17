--!strict
-- First caller per key wins. Used so two players can never buy the same conveyor meme.
local Claim = {}

function Claim.new()
	local owners: { [any]: any } = {}
	local self = {}
	function self.try(key: any, who: any): boolean
		if owners[key] ~= nil then
			return false
		end
		owners[key] = who
		return true
	end
	function self.release(key: any)
		owners[key] = nil
	end
	return self
end

return Claim
