-- Remote names. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.Events = {
	"DataChanged", -- server -> client: (state: {coins, incomePerSec, slots, maxSlots, memeCount})
	"Notice", -- server -> client: (text: string, kind: "info" | "good" | "bad" | "server")
	"StageUp", -- server -> client: (memeName: string, stageName: string, stage: number)
}

function Net.setup()
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in Net.Events do
		local ev = Instance.new("RemoteEvent")
		ev.Name = name
		ev.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

function Net.get(name: string): RemoteEvent
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild(name) :: RemoteEvent
end

return Net
