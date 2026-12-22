--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local REMOTE_NAMES = {
	"StartExpedition",
	"PadStateChanged",
	"LaunchTransition",
	"ScoopSand",
	"BuyUpgrade",
	"ReturnToLobby",
	"PlayerStatsUpdated",
	"SaharaProgressUpdated",
	"OpenShop",
	"SandSlideVFX",
	"BuyGamePass",
	"BuyCoinPack",
	"NotifyToast",
	"TriggerPrestige",
	"SandstormVFX",
	"RelicFound",
	"DrinkWater",
	"EquipRelic",
	"UnequipRelic",
	"UnlockRelicSlot",
	"BuyOrUpgradeTool",
	"EquipTool",
	"BuyVehicle",
	"ToggleVehicle",
	"OpenGarage",
	"BuyRobuxBoost",
	"GlobalEventUpdated",
}

local Remotes = {}

export type RemoteMap = {
	StartExpedition: RemoteEvent,
	PadStateChanged: RemoteEvent,
	LaunchTransition: RemoteEvent,
	ScoopSand: RemoteEvent,
	BuyUpgrade: RemoteEvent,
	ReturnToLobby: RemoteEvent,
	PlayerStatsUpdated: RemoteEvent,
	SaharaProgressUpdated: RemoteEvent,
	OpenShop: RemoteEvent,
	SandSlideVFX: RemoteEvent,
	BuyGamePass: RemoteEvent,
	BuyCoinPack: RemoteEvent,
	NotifyToast: RemoteEvent,
	TriggerPrestige: RemoteEvent,
	SandstormVFX: RemoteEvent,
	RelicFound: RemoteEvent,
	DrinkWater: RemoteEvent,
	EquipRelic: RemoteEvent,
	UnequipRelic: RemoteEvent,
	UnlockRelicSlot: RemoteEvent,
	BuyOrUpgradeTool: RemoteEvent,
	EquipTool: RemoteEvent,
	BuyVehicle: RemoteEvent,
	ToggleVehicle: RemoteEvent,
	OpenGarage: RemoteEvent,
	BuyRobuxBoost: RemoteEvent,
	GlobalEventUpdated: RemoteEvent,
}

function Remotes.Get(): RemoteMap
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
		ScoopSand = resolved:WaitForChild("ScoopSand") :: RemoteEvent,
		BuyUpgrade = resolved:WaitForChild("BuyUpgrade") :: RemoteEvent,
		ReturnToLobby = resolved:WaitForChild("ReturnToLobby") :: RemoteEvent,
		PlayerStatsUpdated = resolved:WaitForChild("PlayerStatsUpdated") :: RemoteEvent,
		SaharaProgressUpdated = resolved:WaitForChild("SaharaProgressUpdated") :: RemoteEvent,
		OpenShop = resolved:WaitForChild("OpenShop") :: RemoteEvent,
		SandSlideVFX = resolved:WaitForChild("SandSlideVFX") :: RemoteEvent,
		BuyGamePass = resolved:WaitForChild("BuyGamePass") :: RemoteEvent,
		BuyCoinPack = resolved:WaitForChild("BuyCoinPack") :: RemoteEvent,
		NotifyToast = resolved:WaitForChild("NotifyToast") :: RemoteEvent,
		TriggerPrestige = resolved:WaitForChild("TriggerPrestige") :: RemoteEvent,
		SandstormVFX = resolved:WaitForChild("SandstormVFX") :: RemoteEvent,
		RelicFound = resolved:WaitForChild("RelicFound") :: RemoteEvent,
		DrinkWater = resolved:WaitForChild("DrinkWater") :: RemoteEvent,
		EquipRelic = resolved:WaitForChild("EquipRelic") :: RemoteEvent,
		UnequipRelic = resolved:WaitForChild("UnequipRelic") :: RemoteEvent,
		UnlockRelicSlot = resolved:WaitForChild("UnlockRelicSlot") :: RemoteEvent,
		BuyOrUpgradeTool = resolved:WaitForChild("BuyOrUpgradeTool") :: RemoteEvent,
		EquipTool = resolved:WaitForChild("EquipTool") :: RemoteEvent,
		BuyVehicle = resolved:WaitForChild("BuyVehicle") :: RemoteEvent,
		ToggleVehicle = resolved:WaitForChild("ToggleVehicle") :: RemoteEvent,
		OpenGarage = resolved:WaitForChild("OpenGarage") :: RemoteEvent,
		BuyRobuxBoost = resolved:WaitForChild("BuyRobuxBoost") :: RemoteEvent,
		GlobalEventUpdated = resolved:WaitForChild("GlobalEventUpdated") :: RemoteEvent,
	}
end

return Remotes
