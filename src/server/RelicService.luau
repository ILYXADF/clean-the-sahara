--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RelicConfig = require(Shared:WaitForChild("Config"):WaitForChild("RelicConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type BuriedRelic = {
	def: RelicConfig.RelicDef,
	gx: number,
	gz: number,
	y: number,
	part: Part,
	beam: Part,
	prompt: ProximityPrompt,
	revealed: boolean,
	collected: boolean,
}

local RelicService = {}

local remotes: Remotes.RemoteMap
local saharaServiceRef: any = nil
local relicsByCell: { [string]: { BuriedRelic } } = {}
local relicFolderRef: Folder? = nil

local function cellKey(gx: number, gz: number): string
	return tostring(gx) .. ":" .. tostring(gz)
end

local function revealRelic(relic: BuriedRelic)
	if relic.revealed or relic.collected then
		return
	end
	relic.revealed = true
	relic.part.Transparency = 0
	relic.beam.Transparency = 0.55
	relic.prompt.Enabled = true
	local light = relic.part:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = true
	end
end

function RelicService.SpawnRelicsForMap(mapFolder: Folder, gridTiles: { [number]: { [number]: any } })
	if relicFolderRef and relicFolderRef.Parent then
		relicFolderRef:Destroy()
	end
	table.clear(relicsByCell)

	local folder = Instance.new("Folder")
	folder.Name = "BuriedRelics"
	folder.Parent = mapFolder
	relicFolderRef = folder

	local candidates: { any } = {}
	for _, col in pairs(gridTiles) do
		for _, tile in pairs(col) do
			if tile and not tile.protected and tile.height >= 4.5 then
				table.insert(candidates, tile)
			end
		end
	end

	local targetCount = math.min(20, #candidates)
	for i = 1, targetCount do
		local idx = math.random(1, #candidates)
		local tile = table.remove(candidates, idx)
		if not tile then
			break
		end

		local def = RelicConfig.PickRandom()
		local y = math.max(1.2, tile.height * (0.2 + math.random() * 0.45))

		local part = Instance.new("Part")
		part.Name = "Relic_" .. def.id
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(2.2, 2.2, 2.2)
		part.Position = Vector3.new(tile.pos.X, y, tile.pos.Z)
		part.Color = def.color
		part.Material = Enum.Material.Neon
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.Transparency = 1
		part.Parent = folder

		local light = Instance.new("PointLight")
		light.Color = def.color
		light.Brightness = 3
		light.Range = 18
		light.Enabled = false
		light.Parent = part

		local beam = Instance.new("Part")
		beam.Name = "LightBeam"
		beam.Size = Vector3.new(0.7, 16, 0.7)
		beam.Position = Vector3.new(tile.pos.X, y + 8, tile.pos.Z)
		beam.Color = def.color
		beam.Material = Enum.Material.Neon
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.Transparency = 1
		beam.Parent = part

		local prompt = Instance.new("ProximityPrompt")
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.ActionText = "Collect " .. def.name
		prompt.ObjectText = def.rarity .. " Relic"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 11
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = part

		local relic: BuriedRelic = {
			def = def,
			gx = tile.gx,
			gz = tile.gz,
			y = y,
			part = part,
			beam = beam,
			prompt = prompt,
			revealed = false,
			collected = false,
		}

		prompt.Triggered:Connect(function(player: Player)
			if relic.collected or not relic.revealed then
				return
			end
			local state = if saharaServiceRef then saharaServiceRef.GetPlayerState(player) else nil
			if not state or not state.inSahara then
				return
			end
			relic.collected = true
			local mult = if saharaServiceRef then saharaServiceRef.GetCoinMultiplier(player) else 1
			local reward = math.max(1, math.round(def.coinReward * mult))
			state.discoveredRelics[def.id] = true
			saharaServiceRef.AddCoins(player, reward)
			remotes.RelicFound:FireClient(player, {
				id = def.id,
				name = def.name,
				rarity = def.rarity,
				reward = reward,
				bonusDesc = def.bonusDesc,
				color = def.color,
			})
			remotes.NotifyToast:FireClient(player, string.format("RELIC UNCOVERED: %s (%s) +%d Coins!", def.name, def.rarity, reward))
			part:Destroy()
		end)

		local key = cellKey(tile.gx, tile.gz)
		if not relicsByCell[key] then
			relicsByCell[key] = {}
		end
		table.insert(relicsByCell[key], relic)
	end
end

function RelicService.OnTileHeightChanged(gx: number, gz: number, newHeight: number)
	local key = cellKey(gx, gz)
	local list = relicsByCell[key]
	if not list then
		return
	end
	for _, relic in ipairs(list) do
		if not relic.revealed and not relic.collected and newHeight <= relic.y + 0.5 then
			revealRelic(relic)
		end
	end
end

function RelicService.Init(saharaService: any)
	saharaServiceRef = saharaService
	remotes = Remotes.Get()
end

return RelicService
