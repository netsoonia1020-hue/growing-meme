-- Remote names. The server creates them; clients wait for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

Net.Events = {
	-- server -> client
	"DataChanged", -- (state: table) see BaseService.pushState
	"Notice", -- (text: string, kind: "info" | "good" | "bad" | "server")
	"StageUp", -- (memeName: string, stageName: string, stage: number)
	"Tutorial", -- (step: number, text: string?, target: Instance?)  step 0 = finished
	"Arrow", -- (target: Instance?, seconds: number)  temporary guide arrow (e.g. to a thief)
	-- client -> server (always validated on the server)
	"BuyConveyor", -- (key: number) remote shop pass
	"UpgradeLock", -- ()
	"Track", -- (name: string) whitelisted analytics events from UI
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
