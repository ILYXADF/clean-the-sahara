--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local LeaderboardService = {}

type BoardEntry = {
	name: string,
	value: number,
}

type BoardVisual = {
	kind: string,
	rows: { TextLabel },
}

local grainsStore: OrderedDataStore? = nil
local prestigeStore: OrderedDataStore? = nil
local saharaServiceRef: any = nil
local boards: { BoardVisual } = {}
local warnedDisabled = false
local nameCache: { [number]: string } = {}
local lastSubmittedGrains: { [number]: number } = {}
local lastSubmittedPrestige: { [number]: number } = {}

local function resolveName(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local online = Players:GetPlayerByUserId(userId)
	if online then
		nameCache[userId] = online.Name
		return online.Name
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and typeof(name) == "string" then
		nameCache[userId] = name
		return name
	end
	return "Player_" .. tostring(userId)
end

local function createBoardWall(name: string, title: string, pos: Vector3, rotYDeg: number, kind: string, parent: Instance)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(12, 10, 1.2)
	part.CFrame = CFrame.new(pos) * CFrame.Angles(0, math.rad(rotYDeg), 0)
	part.Color = Color3.fromRGB(52, 42, 34)
	part.Material = Enum.Material.Sandstone
	part.Anchored = true
	part.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 35
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	bg.Parent = gui

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -16, 0, 44)
	header.Position = UDim2.fromOffset(8, 8)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.Text = title
	header.TextColor3 = Color3.fromRGB(255, 214, 96)
	header.TextScaled = true
	header.Parent = bg

	local rows: { TextLabel } = {}
	for i = 1, 10 do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -20, 0, 26)
		row.Position = UDim2.fromOffset(10, 56 + (i - 1) * 28)
		row.BackgroundColor3 = if i % 2 == 0 then Color3.fromRGB(36, 30, 24) else Color3.fromRGB(44, 36, 28)
		row.Font = Enum.Font.GothamBold
		row.Text = string.format("#%d  ---", i)
		row.TextColor3 = if i == 1 then Color3.fromRGB(255, 224, 110) else Color3.fromRGB(230, 230, 230)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextScaled = true
		row.Parent = bg
		table.insert(rows, row)
	end

	table.insert(boards, { kind = kind, rows = rows })
end

local function fetchEntries(kind: string): { BoardEntry }
	local store = if kind == "grains" then grainsStore else prestigeStore
	if store then
		local ok, pages = pcall(function()
			return (store :: OrderedDataStore):GetSortedAsync(false, 10)
		end)
		if ok and pages then
			local list: { BoardEntry } = {}
			for _, item in ipairs(pages:GetCurrentPage()) do
				local uid = tonumber(item.key) or 0
				table.insert(list, {
					name = resolveName(uid),
					value = item.value,
				})
			end
			if #list > 0 then
				return list
			end
		elseif not ok and not warnedDisabled then
			warnedDisabled = true
			warn("[LeaderboardService] OrderedDataStore unavailable, using live server fallback:", pages)
		end
	end

	-- Live in-server fallback
	local fallback: { BoardEntry } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local st = if saharaServiceRef then saharaServiceRef.GetPlayerState(p) else nil
		local val = if st then (if kind == "grains" then st.totalGrains else st.prestige) else 0
		table.insert(fallback, { name = p.Name, value = val })
	end
	table.sort(fallback, function(a, b)
		return a.value > b.value
	end)
	return fallback
end

local function refreshBoards()
	-- Submit live player scores only when changed to stay well within OrderedDataStore budgets
	for _, p in ipairs(Players:GetPlayers()) do
		local st = if saharaServiceRef then saharaServiceRef.GetPlayerState(p) else nil
		if st then
			local grainsVal = math.floor(st.totalGrains)
			if grainsStore and grainsVal > 0 and lastSubmittedGrains[p.UserId] ~= grainsVal then
				local ok = pcall(function()
					(grainsStore :: OrderedDataStore):SetAsync(tostring(p.UserId), grainsVal)
				end)
				if ok then
					lastSubmittedGrains[p.UserId] = grainsVal
				end
			end
			local prestigeVal = math.floor(st.prestige)
			if prestigeStore and prestigeVal > 0 and lastSubmittedPrestige[p.UserId] ~= prestigeVal then
				local ok = pcall(function()
					(prestigeStore :: OrderedDataStore):SetAsync(tostring(p.UserId), prestigeVal)
				end)
				if ok then
					lastSubmittedPrestige[p.UserId] = prestigeVal
				end
			end
		end
	end

	local grainsList = fetchEntries("grains")
	local prestigeList = fetchEntries("prestige")

	for _, board in ipairs(boards) do
		local source = if board.kind == "grains" then grainsList else prestigeList
		local unit = if board.kind == "grains" then " grains" else " P"
		for i, lbl in ipairs(board.rows) do
			local entry = source[i]
			local nextText = if entry
				then string.format(" #%d  %s — %d%s", i, entry.name, entry.value, unit)
				else string.format(" #%d  ---", i)
			if lbl.Text ~= nextText then
				lbl.Text = nextText
			end
		end
	end
end

function LeaderboardService.Init(saharaService: any)
	saharaServiceRef = saharaService

	local okG, gs = pcall(function()
		return DataStoreService:GetOrderedDataStore("SaharaTopGrains_v1")
	end)
	if okG then
		grainsStore = gs
	end
	local okP, ps = pcall(function()
		return DataStoreService:GetOrderedDataStore("SaharaTopPrestige_v1")
	end)
	if okP then
		prestigeStore = ps
	end

	local lbFolder = Instance.new("Folder")
	lbFolder.Name = "Leaderboards"
	lbFolder.Parent = Workspace

	-- Lobby leaderboards (flanking the Grand Welcome Arch)
	createBoardWall("LobbyTopGrains", "TOP SAND CLEARED", Vector3.new(-46, 8, -94), 180, "grains", lbFolder)
	createBoardWall("LobbyTopPrestige", "TOP PRESTIGES", Vector3.new(46, 8, -94), 180, "prestige", lbFolder)

	-- Sahara Basecamp leaderboard (beside Upgrade Shop Stall)
	local shopPos = saharaService.GetShopPosition()
	createBoardWall("SaharaTopGrains", "TOP SAND CLEARED", shopPos + Vector3.new(34, 5.5, 0), 180, "grains", lbFolder)

	Players.PlayerRemoving:Connect(function(player: Player)
		lastSubmittedGrains[player.UserId] = nil
		lastSubmittedPrestige[player.UserId] = nil
	end)

	task.spawn(function()
		task.wait(3)
		while true do
			refreshBoards()
			task.wait(60)
		end
	end)
end

return LeaderboardService
