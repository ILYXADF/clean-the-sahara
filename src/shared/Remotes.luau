--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local REMOTE_NAMES = {
	"StartExpedition",
	"PadStateChanged",
	"LaunchTransition",
}

local Remotes = {}

function Remotes.Get(): {
	StartExpedition: RemoteEvent,
	PadStateChanged: RemoteEvent,
	LaunchTransition: RemoteEvent,
}
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if RunService:IsServer() then
		if not folder then
			local newFolder = Instance.new("Folder")
			newFolder.Name = "Remotes"
			newFolder.Parent = ReplicatedStorage
			folder = newFolder
		end
		for _, name in ipairs(REMOTE_NAMES) do
			if not (folder :: Folder):FindFirstChild(name) then
				local event = Instance.new("RemoteEvent")
				event.Name = name
				event.Parent = folder
			end
		end
	else
		folder = ReplicatedStorage:WaitForChild("Remotes")
		for _, name in ipairs(REMOTE_NAMES) do
			(folder :: Folder):WaitForChild(name)
		end
	end

	local resolved = folder :: Folder
	return {
		StartExpedition = resolved:WaitForChild("StartExpedition") :: RemoteEvent,
		PadStateChanged = resolved:WaitForChild("PadStateChanged") :: RemoteEvent,
		LaunchTransition = resolved:WaitForChild("LaunchTransition") :: RemoteEvent,
	}
end

return Remotes
