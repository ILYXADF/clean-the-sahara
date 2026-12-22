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
	"HudTickUpdated",
	"ScoopVFX",
	"Unstuck",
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
	HudTickUpdated: RemoteEvent,
	ScoopVFX: RemoteEvent,
	Unstuck: RemoteEvent,
}

local cachedMap: RemoteMap? = nil

function Remotes.Get(): RemoteMap
	if cachedMap then
		return cachedMap
	end

	local folder: Instance? = ReplicatedStorage:FindFirstChild("Remotes")
	local map: { [string]: RemoteEvent } = {}

	if RunService:IsServer() then
		if not folder then
			local newFolder = Instance.new("Folder")
			newFolder.Name = "Remotes"
			newFolder.Parent = ReplicatedStorage
			folder = newFolder
		end
		local resolved = folder :: Folder
		for _, name in ipairs(REMOTE_NAMES) do
			local existing = resolved:FindFirstChild(name)
			if existing and existing:IsA("RemoteEvent") then
				map[name] = existing
			else
				local event = Instance.new("RemoteEvent")
				event.Name = name
				event.Parent = resolved
				map[name] = event
			end
		end
	else
		local resolved = ReplicatedStorage:WaitForChild("Remotes") :: Folder
		for _, name in ipairs(REMOTE_NAMES) do
			map[name] = resolved:WaitForChild(name) :: RemoteEvent
		end
	end

	local typedMap = (map :: any) :: RemoteMap
	cachedMap = typedMap
	return typedMap
end

return Remotes
