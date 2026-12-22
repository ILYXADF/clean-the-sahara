--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SaharaConfig = require(Shared:WaitForChild("Config"):WaitForChild("SaharaConfig"))
local UpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("UpgradeConfig"))
local GlassConfig = require(Shared:WaitForChild("Config"):WaitForChild("GlassConfig"))
local MonetizationConfig = require(Shared:WaitForChild("Config"):WaitForChild("MonetizationConfig"))
local RelicConfig = require(Shared:WaitForChild("Config"):WaitForChild("RelicConfig"))
local VehicleConfig = require(Shared:WaitForChild("Config"):WaitForChild("VehicleConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local SaharaController = {}

function SaharaController.Init()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = Remotes.Get()

	local inSahara = false
	local isHolding = false
	local lastLocalScoop = 0
	local playerStats = {
		coins = 0,
		carriedGrains = 0,
		carriedPanels = {} :: { any },
		conveyorPanels = {} :: { any },
		smeltQueueCount = 0,
		activeSmelt = nil :: { tierId: string, remaining: number, duration: number }?,
		conveyorFull = false,
		robuxSmeltMult = 1,
		prestige = 0,
		friendBonusPct = 0,
		coinMult = 1,
		heat = 0,
		waterSips = 0,
		maxWaterSips = 0,
		inShade = true,
		hasUmbrella = false,
		discoveredRelics = {} :: { [string]: boolean },
		equippedRelics = {} :: { string },
		coinRelicSlots = 0,
		robuxRelicSlots = 0,
		maxRelicSlots = 1,
		effectiveMaxCarry = 1,
		effectiveScoopPower = 1,
		effectiveCooldown = 0.55,
		glassSellBonus = 1,
		equippedToolId = "bare_hands",
		toolLevels = { bare_hands = 1 } :: { [string]: number },
		ownedVehicles = {} :: { [string]: boolean },
		equippedVehicleId = nil :: string?,
		inVehicle = false,
		isVip = false,
		robuxLuckLevel = 0,
		robuxGlassPriceLevel = 0,
		toolName = "Bare Hands",
		containerName = "Bare Hands",
		totalGrains = 0,
		upgrades = {
			MaxCarry = 1,
			WalkSpeed = 1,
			ScoopCooldown = 1,
			GlassValue = 1,
			GlassSellBonus = 1,
			FurnaceSpeed = 1,
			FurnaceTier = 1,
			ScoopRadius = 1,
			WaterCanteen = 1,
		},
	}

	local function getStatValue(key: string): number
		local def = UpgradeConfig.STATS[key]
		local lvl = playerStats.upgrades[key] or 1
		local entry = def.levels[lvl] or def.levels[1]
		return entry.value
	end

	-- Main ScreenGui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "SaharaGui"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Enabled = false
	screenGui.Parent = playerGui

	local uiScale = Instance.new("UIScale")
	uiScale.Parent = screenGui

	local function updateResponsiveScale()
		local cam = Workspace.CurrentCamera
		if cam then
			local minDim = math.min(cam.ViewportSize.X, cam.ViewportSize.Y)
			uiScale.Scale = if minDim < 520 then 0.78 else 1
		end
	end
	updateResponsiveScale()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
	end

	local function playSfx(soundId: string, volume: number, pitch: number?)
		local s = Instance.new("Sound")
		s.SoundId = soundId
		s.Volume = volume
		s.PlaybackSpeed = pitch or 1
		s.Parent = screenGui
		s:Play()
		task.delay(1.5, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end

	local function spawnCoinPopup(amount: number)
		local popup = Instance.new("TextLabel")
		popup.Size = UDim2.fromOffset(180, 32)
		popup.Position = UDim2.new(0.5, math.random(-60, 60), 0, 146)
		popup.AnchorPoint = Vector2.new(0.5, 0)
		popup.BackgroundTransparency = 1
		popup.Font = Enum.Font.GothamBlack
		popup.Text = string.format("+%d Coins!", amount)
		popup.TextColor3 = Color3.fromRGB(115, 255, 160)
		popup.TextStrokeTransparency = 0.2
		popup.TextScaled = true
		popup.ZIndex = 25
		popup.Parent = screenGui
		task.spawn(function()
			for i = 1, 18 do
				task.wait(0.03)
				popup.Position = popup.Position - UDim2.fromOffset(0, 2)
				popup.TextTransparency = i / 18
			end
			popup:Destroy()
		end)
	end

	-- Top-center Progress & Stats HUD
	local hudFrame = Instance.new("Frame")
	hudFrame.Name = "HudFrame"
	hudFrame.Size = UDim2.fromOffset(420, 152)
	hudFrame.Position = UDim2.new(0.5, 0, 0, 14)
	hudFrame.AnchorPoint = Vector2.new(0.5, 0)
	hudFrame.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	hudFrame.BackgroundTransparency = 0.14
	hudFrame.Parent = screenGui

	local hudCorner = Instance.new("UICorner")
	hudCorner.CornerRadius = UDim.new(0, 12)
	hudCorner.Parent = hudFrame

	local hudStroke = Instance.new("UIStroke")
	hudStroke.Color = Color3.fromRGB(240, 194, 96)
	hudStroke.Thickness = 2
	hudStroke.Parent = hudFrame

	local progressLabel = Instance.new("TextLabel")
	progressLabel.Size = UDim2.new(1, -24, 0, 24)
	progressLabel.Position = UDim2.fromOffset(12, 8)
	progressLabel.BackgroundTransparency = 1
	progressLabel.Font = Enum.Font.GothamBlack
	progressLabel.Text = "SAHARA CLEANED: 0.00%"
	progressLabel.TextColor3 = Color3.fromRGB(255, 228, 145)
	progressLabel.TextScaled = true
	progressLabel.Parent = hudFrame

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -24, 0, 10)
	barBg.Position = UDim2.fromOffset(12, 34)
	barBg.BackgroundColor3 = Color3.fromRGB(54, 46, 38)
	barBg.BorderSizePixel = 0
	barBg.Parent = hudFrame
	local barBgCorner = Instance.new("UICorner")
	barBgCorner.CornerRadius = UDim.new(1, 0)
	barBgCorner.Parent = barBg

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.fromScale(0, 1)
	barFill.BackgroundColor3 = Color3.fromRGB(255, 198, 72)
	barFill.BorderSizePixel = 0
	barFill.Parent = barBg
	local barFillCorner = Instance.new("UICorner")
	barFillCorner.CornerRadius = UDim.new(1, 0)
	barFillCorner.Parent = barFill

	local coinsLabel = Instance.new("TextLabel")
	coinsLabel.Size = UDim2.new(0.34, -10, 0, 22)
	coinsLabel.Position = UDim2.fromOffset(12, 50)
	coinsLabel.BackgroundTransparency = 1
	coinsLabel.Font = Enum.Font.GothamBold
	coinsLabel.Text = "Coins: 0"
	coinsLabel.TextColor3 = Color3.fromRGB(128, 242, 168)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.TextScaled = true
	coinsLabel.Parent = hudFrame

	local glassLabel = Instance.new("TextLabel")
	glassLabel.Size = UDim2.new(0.32, -8, 0, 22)
	glassLabel.Position = UDim2.new(0.34, 4, 0, 50)
	glassLabel.BackgroundTransparency = 1
	glassLabel.Font = Enum.Font.GothamBold
	glassLabel.Text = "Glass: 0"
	glassLabel.TextColor3 = Color3.fromRGB(115, 232, 255)
	glassLabel.TextXAlignment = Enum.TextXAlignment.Center
	glassLabel.TextScaled = true
	glassLabel.Parent = hudFrame

	local powerLabel = Instance.new("TextLabel")
	powerLabel.Size = UDim2.new(0.34, -12, 0, 22)
	powerLabel.Position = UDim2.new(0.66, 0, 0, 50)
	powerLabel.BackgroundTransparency = 1
	powerLabel.Font = Enum.Font.GothamBold
	powerLabel.Text = "Power: 1/dig"
	powerLabel.TextColor3 = Color3.fromRGB(232, 232, 232)
	powerLabel.TextXAlignment = Enum.TextXAlignment.Right
	powerLabel.TextScaled = true
	powerLabel.Parent = hudFrame

	local holdingLabel = Instance.new("TextLabel")
	holdingLabel.Size = UDim2.new(1, -24, 0, 20)
	holdingLabel.Position = UDim2.fromOffset(12, 76)
	holdingLabel.BackgroundTransparency = 1
	holdingLabel.Font = Enum.Font.GothamBlack
	holdingLabel.Text = "Sand: 0 / 1 grains"
	holdingLabel.TextColor3 = Color3.fromRGB(255, 220, 128)
	holdingLabel.TextScaled = true
	holdingLabel.Parent = hudFrame

	local furnaceStatusLabel = Instance.new("TextLabel")
	furnaceStatusLabel.Size = UDim2.new(1, -24, 0, 20)
	furnaceStatusLabel.Position = UDim2.fromOffset(12, 99)
	furnaceStatusLabel.BackgroundTransparency = 1
	furnaceStatusLabel.Font = Enum.Font.GothamBold
	furnaceStatusLabel.Text = "Furnace: Idle"
	furnaceStatusLabel.TextColor3 = Color3.fromRGB(255, 178, 96)
	furnaceStatusLabel.TextScaled = true
	furnaceStatusLabel.Parent = hudFrame

	local heatLabel = Instance.new("TextLabel")
	heatLabel.Size = UDim2.new(1, -24, 0, 18)
	heatLabel.Position = UDim2.fromOffset(12, 124)
	heatLabel.BackgroundTransparency = 1
	heatLabel.Font = Enum.Font.GothamBlack
	heatLabel.Text = "IN SHADE (0% Heat)"
	heatLabel.TextColor3 = Color3.fromRGB(130, 235, 255)
	heatLabel.TextScaled = true
	heatLabel.Parent = hudFrame

	-- Heatstroke red screen vignette
	local heatVignette = Instance.new("Frame")
	heatVignette.Name = "HeatVignette"
	heatVignette.Size = UDim2.fromScale(1, 1)
	heatVignette.BackgroundColor3 = Color3.fromRGB(255, 58, 32)
	heatVignette.BackgroundTransparency = 1
	heatVignette.ZIndex = 1
	heatVignette.Visible = false
	heatVignette.Parent = screenGui

	-- Global Random Event Banner below top HUD
	local eventBanner = Instance.new("TextLabel")
	eventBanner.Name = "GlobalEventBanner"
	eventBanner.Size = UDim2.fromOffset(360, 28)
	eventBanner.Position = UDim2.new(0.5, 0, 0, 170)
	eventBanner.AnchorPoint = Vector2.new(0.5, 0)
	eventBanner.BackgroundColor3 = Color3.fromRGB(48, 28, 72)
	eventBanner.BackgroundTransparency = 0.12
	eventBanner.Font = Enum.Font.GothamBlack
	eventBanner.Text = ""
	eventBanner.TextColor3 = Color3.fromRGB(255, 224, 96)
	eventBanner.TextScaled = true
	eventBanner.Visible = false
	eventBanner.Parent = screenGui
	local evCorner = Instance.new("UICorner")
	evCorner.CornerRadius = UDim.new(0, 8)
	evCorner.Parent = eventBanner

	-- Top-left ESC Return hint pill (also clickable on mobile)
	local escHintBtn = Instance.new("TextButton")
	escHintBtn.Name = "EscHintButton"
	escHintBtn.Size = UDim2.fromOffset(220, 34)
	escHintBtn.Position = UDim2.fromOffset(16, 62)
	escHintBtn.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	escHintBtn.BackgroundTransparency = 0.2
	escHintBtn.Font = Enum.Font.GothamBold
	escHintBtn.Text = "Press [ESC] to Return to Lobby"
	escHintBtn.TextColor3 = Color3.fromRGB(235, 224, 196)
	escHintBtn.TextScaled = true
	escHintBtn.Parent = screenGui

	local escHintCorner = Instance.new("UICorner")
	escHintCorner.CornerRadius = UDim.new(0, 8)
	escHintCorner.Parent = escHintBtn
	local escHintPad = Instance.new("UIPadding")
	escHintPad.PaddingLeft = UDim.new(0, 10)
	escHintPad.PaddingRight = UDim.new(0, 10)
	escHintPad.Parent = escHintBtn

	-- Quick Store (R$) button
	local openStoreBtn = Instance.new("TextButton")
	openStoreBtn.Name = "OpenStoreButton"
	openStoreBtn.Size = UDim2.fromOffset(128, 36)
	openStoreBtn.Position = UDim2.new(1, -16, 0, 62)
	openStoreBtn.AnchorPoint = Vector2.new(1, 0)
	openStoreBtn.BackgroundColor3 = Color3.fromRGB(56, 200, 120)
	openStoreBtn.Font = Enum.Font.GothamBlack
	openStoreBtn.Text = "STORE (R$)"
	openStoreBtn.TextColor3 = Color3.fromRGB(16, 26, 18)
	openStoreBtn.TextScaled = true
	openStoreBtn.Parent = screenGui
	local storeBtnCorner = Instance.new("UICorner")
	storeBtnCorner.CornerRadius = UDim.new(0, 8)
	storeBtnCorner.Parent = openStoreBtn

	-- Relics Index button
	local openRelicsBtn = Instance.new("TextButton")
	openRelicsBtn.Name = "OpenRelicsButton"
	openRelicsBtn.Size = UDim2.fromOffset(128, 34)
	openRelicsBtn.Position = UDim2.new(1, -16, 0, 104)
	openRelicsBtn.AnchorPoint = Vector2.new(1, 0)
	openRelicsBtn.BackgroundColor3 = Color3.fromRGB(165, 110, 245)
	openRelicsBtn.Font = Enum.Font.GothamBlack
	openRelicsBtn.Text = "RELICS (0/12)"
	openRelicsBtn.TextColor3 = Color3.new(1, 1, 1)
	openRelicsBtn.TextScaled = true
	openRelicsBtn.Parent = screenGui
	local relicsBtnCorner = Instance.new("UICorner")
	relicsBtnCorner.CornerRadius = UDim.new(0, 8)
	relicsBtnCorner.Parent = openRelicsBtn

	-- Prestige Ready shortcut button
	local prestigeReadyBtn = Instance.new("TextButton")
	prestigeReadyBtn.Name = "PrestigeReadyButton"
	prestigeReadyBtn.Size = UDim2.fromOffset(148, 34)
	prestigeReadyBtn.Position = UDim2.new(1, -16, 0, 144)
	prestigeReadyBtn.AnchorPoint = Vector2.new(1, 0)
	prestigeReadyBtn.BackgroundColor3 = Color3.fromRGB(245, 148, 46)
	prestigeReadyBtn.Font = Enum.Font.GothamBlack
	prestigeReadyBtn.Text = "PRESTIGE READY!"
	prestigeReadyBtn.TextColor3 = Color3.fromRGB(24, 16, 10)
	prestigeReadyBtn.TextScaled = true
	prestigeReadyBtn.Visible = false
	prestigeReadyBtn.Parent = screenGui
	local prReadyCorner = Instance.new("UICorner")
	prReadyCorner.CornerRadius = UDim.new(0, 8)
	prReadyCorner.Parent = prestigeReadyBtn

	-- Garage & Vehicle Toggle buttons
	local openGarageBtn = Instance.new("TextButton")
	openGarageBtn.Name = "OpenGarageButton"
	openGarageBtn.Size = UDim2.fromOffset(128, 34)
	openGarageBtn.Position = UDim2.new(1, -16, 0, 184)
	openGarageBtn.AnchorPoint = Vector2.new(1, 0)
	openGarageBtn.BackgroundColor3 = Color3.fromRGB(64, 158, 235)
	openGarageBtn.Font = Enum.Font.GothamBlack
	openGarageBtn.Text = "GARAGE"
	openGarageBtn.TextColor3 = Color3.fromRGB(14, 22, 32)
	openGarageBtn.TextScaled = true
	openGarageBtn.Parent = screenGui
	local ogCorner = Instance.new("UICorner")
	ogCorner.CornerRadius = UDim.new(0, 8)
	ogCorner.Parent = openGarageBtn

	local toggleVehicleBtn = Instance.new("TextButton")
	toggleVehicleBtn.Name = "ToggleVehicleButton"
	toggleVehicleBtn.Size = UDim2.fromOffset(148, 34)
	toggleVehicleBtn.Position = UDim2.new(1, -16, 0, 224)
	toggleVehicleBtn.AnchorPoint = Vector2.new(1, 0)
	toggleVehicleBtn.BackgroundColor3 = Color3.fromRGB(115, 232, 255)
	toggleVehicleBtn.Font = Enum.Font.GothamBlack
	toggleVehicleBtn.Text = "[V] DRIVE CAR"
	toggleVehicleBtn.TextColor3 = Color3.fromRGB(14, 24, 30)
	toggleVehicleBtn.TextScaled = true
	toggleVehicleBtn.Visible = false
	toggleVehicleBtn.Parent = screenGui
	local tvCorner = Instance.new("UICorner")
	tvCorner.CornerRadius = UDim.new(0, 8)
	tvCorner.Parent = toggleVehicleBtn

	-- Garage Modal
	local garageModal = Instance.new("Frame")
	garageModal.Name = "GarageModal"
	garageModal.Size = UDim2.fromOffset(460, 430)
	garageModal.Position = UDim2.fromScale(0.5, 0.5)
	garageModal.AnchorPoint = Vector2.new(0.5, 0.5)
	garageModal.BackgroundColor3 = Color3.fromRGB(24, 26, 30)
	garageModal.BackgroundTransparency = 0.05
	garageModal.Visible = false
	garageModal.ZIndex = 14
	garageModal.Parent = screenGui
	local gmCorner = Instance.new("UICorner")
	gmCorner.CornerRadius = UDim.new(0, 14)
	gmCorner.Parent = garageModal
	local gmStroke = Instance.new("UIStroke")
	gmStroke.Color = Color3.fromRGB(92, 200, 255)
	gmStroke.Thickness = 2
	gmStroke.Parent = garageModal

	local garageTitle = Instance.new("TextLabel")
	garageTitle.Size = UDim2.new(1, -60, 0, 34)
	garageTitle.Position = UDim2.fromOffset(16, 10)
	garageTitle.BackgroundTransparency = 1
	garageTitle.Font = Enum.Font.GothamBlack
	garageTitle.Text = "SAND VACUUM GARAGE (25% SUN HEAT)"
	garageTitle.TextColor3 = Color3.fromRGB(130, 235, 255)
	garageTitle.TextXAlignment = Enum.TextXAlignment.Left
	garageTitle.TextScaled = true
	garageTitle.ZIndex = 15
	garageTitle.Parent = garageModal

	local closeGarageBtn = Instance.new("TextButton")
	closeGarageBtn.Size = UDim2.fromOffset(34, 34)
	closeGarageBtn.Position = UDim2.new(1, -44, 0, 10)
	closeGarageBtn.BackgroundColor3 = Color3.fromRGB(185, 64, 58)
	closeGarageBtn.Font = Enum.Font.GothamBlack
	closeGarageBtn.Text = "X"
	closeGarageBtn.TextColor3 = Color3.new(1, 1, 1)
	closeGarageBtn.TextScaled = true
	closeGarageBtn.ZIndex = 15
	closeGarageBtn.Parent = garageModal
	local cgCorner = Instance.new("UICorner")
	cgCorner.CornerRadius = UDim.new(0, 8)
	cgCorner.Parent = closeGarageBtn

	local garageScroll = Instance.new("ScrollingFrame")
	garageScroll.Size = UDim2.new(1, -24, 1, -64)
	garageScroll.Position = UDim2.fromOffset(12, 52)
	garageScroll.BackgroundTransparency = 1
	garageScroll.BorderSizePixel = 0
	garageScroll.ScrollBarThickness = 6
	garageScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	garageScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	garageScroll.ZIndex = 15
	garageScroll.Parent = garageModal
	local gListLayout = Instance.new("UIListLayout")
	gListLayout.Padding = UDim.new(0, 8)
	gListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gListLayout.Parent = garageScroll

	local vehicleRowRefs: { [string]: { info: TextLabel, btn: TextButton } } = {}
	for idx, veh in ipairs(VehicleConfig.VEHICLES) do
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -10, 0, 78)
		row.BackgroundColor3 = Color3.fromRGB(36, 40, 48)
		row.ZIndex = 15
		row.Parent = garageScroll
		local rCorner = Instance.new("UICorner")
		rCorner.CornerRadius = UDim.new(0, 10)
		rCorner.Parent = row

		local rTitle = Instance.new("TextLabel")
		rTitle.Size = UDim2.new(0.64, -12, 0, 26)
		rTitle.Position = UDim2.fromOffset(12, 6)
		rTitle.BackgroundTransparency = 1
		rTitle.Font = Enum.Font.GothamBlack
		rTitle.Text = veh.name
		rTitle.TextColor3 = veh.accentColor
		rTitle.TextXAlignment = Enum.TextXAlignment.Left
		rTitle.TextScaled = true
		rTitle.ZIndex = 16
		rTitle.Parent = row

		local rInfo = Instance.new("TextLabel")
		rInfo.Size = UDim2.new(0.64, -12, 0, 38)
		rInfo.Position = UDim2.fromOffset(12, 34)
		rInfo.BackgroundTransparency = 1
		rInfo.Font = Enum.Font.GothamMedium
		rInfo.Text = string.format("Cap: %d | Suction: %d/dig | Spd: %d\n%s", veh.carryCapacity, veh.scoopPower, veh.speed, veh.desc)
		rInfo.TextColor3 = Color3.fromRGB(224, 228, 234)
		rInfo.TextXAlignment = Enum.TextXAlignment.Left
		rInfo.TextScaled = true
		rInfo.ZIndex = 16
		rInfo.Parent = row

		local vBtn = Instance.new("TextButton")
		vBtn.Size = UDim2.new(0.32, -12, 0, 48)
		vBtn.Position = UDim2.new(0.67, 0, 0.5, -24)
		vBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
		vBtn.Font = Enum.Font.GothamBlack
		vBtn.Text = string.format("BUY %dc", veh.cost)
		vBtn.TextColor3 = Color3.fromRGB(16, 24, 20)
		vBtn.TextScaled = true
		vBtn.ZIndex = 16
		vBtn.Parent = row
		local vbCorner = Instance.new("UICorner")
		vbCorner.CornerRadius = UDim.new(0, 8)
		vbCorner.Parent = vBtn

		vBtn.Activated:Connect(function()
			playSfx("rbxassetid://12221967", 0.35, 1.05)
			if playerStats.ownedVehicles[veh.id] then
				remotes.ToggleVehicle:FireServer(veh.id)
			else
				remotes.BuyVehicle:FireServer(veh.id)
			end
		end)
		vehicleRowRefs[veh.id] = { info = rInfo, btn = vBtn }
	end

	local function refreshGarageUI()
		local ownsAny = false
		for _, veh in ipairs(VehicleConfig.VEHICLES) do
			local ref = vehicleRowRefs[veh.id]
			if ref then
				if playerStats.ownedVehicles[veh.id] then
					ownsAny = true
					local isDriving = playerStats.inVehicle and playerStats.equippedVehicleId == veh.id
					ref.btn.Text = if isDriving then "EXIT" else "DRIVE"
					ref.btn.BackgroundColor3 = if isDriving then Color3.fromRGB(235, 118, 66) else Color3.fromRGB(92, 214, 255)
				else
					ref.btn.Text = string.format("BUY %dc", veh.cost)
					ref.btn.BackgroundColor3 = if playerStats.coins >= veh.cost then Color3.fromRGB(56, 214, 130) else Color3.fromRGB(92, 86, 78)
				end
			end
		end
		toggleVehicleBtn.Visible = ownsAny or (playerStats.equippedVehicleId ~= nil)
		toggleVehicleBtn.Text = if playerStats.inVehicle then "[V] EXIT CAR" else "[V] DRIVE CAR"
		toggleVehicleBtn.BackgroundColor3 = if playerStats.inVehicle then Color3.fromRGB(235, 118, 66) else Color3.fromRGB(115, 232, 255)
	end

	-- Relics Modal
	local relicsModal = Instance.new("Frame")
	relicsModal.Name = "RelicsModal"
	relicsModal.Size = UDim2.fromOffset(440, 420)
	relicsModal.Position = UDim2.fromScale(0.5, 0.5)
	relicsModal.AnchorPoint = Vector2.new(0.5, 0.5)
	relicsModal.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	relicsModal.BackgroundTransparency = 0.05
	relicsModal.Visible = false
	relicsModal.ZIndex = 14
	relicsModal.Parent = screenGui
	local rmCorner = Instance.new("UICorner")
	rmCorner.CornerRadius = UDim.new(0, 14)
	rmCorner.Parent = relicsModal
	local rmStroke = Instance.new("UIStroke")
	rmStroke.Color = Color3.fromRGB(165, 110, 245)
	rmStroke.Thickness = 2
	rmStroke.Parent = relicsModal

	local relicsTitle = Instance.new("TextLabel")
	relicsTitle.Size = UDim2.new(1, -60, 0, 34)
	relicsTitle.Position = UDim2.fromOffset(16, 10)
	relicsTitle.BackgroundTransparency = 1
	relicsTitle.Font = Enum.Font.GothamBlack
	relicsTitle.Text = "BURIED RELICS INDEX"
	relicsTitle.TextColor3 = Color3.fromRGB(215, 180, 255)
	relicsTitle.TextXAlignment = Enum.TextXAlignment.Left
	relicsTitle.TextScaled = true
	relicsTitle.ZIndex = 15
	relicsTitle.Parent = relicsModal

	local closeRelicsBtn = Instance.new("TextButton")
	closeRelicsBtn.Size = UDim2.fromOffset(34, 34)
	closeRelicsBtn.Position = UDim2.new(1, -44, 0, 10)
	closeRelicsBtn.BackgroundColor3 = Color3.fromRGB(185, 64, 58)
	closeRelicsBtn.Font = Enum.Font.GothamBlack
	closeRelicsBtn.Text = "X"
	closeRelicsBtn.TextColor3 = Color3.new(1, 1, 1)
	closeRelicsBtn.TextScaled = true
	closeRelicsBtn.ZIndex = 15
	closeRelicsBtn.Parent = relicsModal
	local crCorner = Instance.new("UICorner")
	crCorner.CornerRadius = UDim.new(0, 8)
	crCorner.Parent = closeRelicsBtn

	local relicsScroll = Instance.new("ScrollingFrame")
	relicsScroll.Size = UDim2.new(1, -24, 1, -138)
	relicsScroll.Position = UDim2.fromOffset(12, 126)
	relicsScroll.BackgroundTransparency = 1
	relicsScroll.BorderSizePixel = 0
	relicsScroll.ScrollBarThickness = 6
	relicsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	relicsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	relicsScroll.ZIndex = 15
	relicsScroll.Parent = relicsModal

	-- Relic Slots Bar inside RelicsModal
	local relicSlotsLabel = Instance.new("TextLabel")
	relicSlotsLabel.Size = UDim2.new(1, -24, 0, 22)
	relicSlotsLabel.Position = UDim2.fromOffset(12, 46)
	relicSlotsLabel.BackgroundTransparency = 1
	relicSlotsLabel.Font = Enum.Font.GothamBold
	relicSlotsLabel.Text = "Equipped: 0 / 1 Slots"
	relicSlotsLabel.TextColor3 = Color3.fromRGB(255, 226, 140)
	relicSlotsLabel.TextXAlignment = Enum.TextXAlignment.Left
	relicSlotsLabel.TextScaled = true
	relicSlotsLabel.ZIndex = 15
	relicSlotsLabel.Parent = relicsModal

	local slotBtnRow = Instance.new("Frame")
	slotBtnRow.Size = UDim2.new(1, -24, 0, 42)
	slotBtnRow.Position = UDim2.fromOffset(12, 74)
	slotBtnRow.BackgroundTransparency = 1
	slotBtnRow.ZIndex = 15
	slotBtnRow.Parent = relicsModal
	local slotRowLayout = Instance.new("UIListLayout")
	slotRowLayout.FillDirection = Enum.FillDirection.Horizontal
	slotRowLayout.Padding = UDim.new(0, 6)
	slotRowLayout.Parent = slotBtnRow

	local buyCoinSlotBtn = Instance.new("TextButton")
	buyCoinSlotBtn.Size = UDim2.new(0.38, -4, 1, 0)
	buyCoinSlotBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
	buyCoinSlotBtn.Font = Enum.Font.GothamBlack
	buyCoinSlotBtn.Text = "+1 SLOT (250c)"
	buyCoinSlotBtn.TextColor3 = Color3.fromRGB(16, 26, 18)
	buyCoinSlotBtn.TextScaled = true
	buyCoinSlotBtn.ZIndex = 16
	buyCoinSlotBtn.Parent = slotBtnRow
	local bcsCorner = Instance.new("UICorner")
	bcsCorner.CornerRadius = UDim.new(0, 8)
	bcsCorner.Parent = buyCoinSlotBtn

	local buyVipSlot5Btn = Instance.new("TextButton")
	buyVipSlot5Btn.Size = UDim2.new(0.31, -4, 1, 0)
	buyVipSlot5Btn.BackgroundColor3 = Color3.fromRGB(245, 152, 54)
	buyVipSlot5Btn.Font = Enum.Font.GothamBlack
	buyVipSlot5Btn.Text = "SLOT #5 (99 R$)"
	buyVipSlot5Btn.TextColor3 = Color3.fromRGB(22, 18, 12)
	buyVipSlot5Btn.TextScaled = true
	buyVipSlot5Btn.ZIndex = 16
	buyVipSlot5Btn.Parent = slotBtnRow
	local bs5Corner = Instance.new("UICorner")
	bs5Corner.CornerRadius = UDim.new(0, 8)
	bs5Corner.Parent = buyVipSlot5Btn

	local buyVipSlot6Btn = Instance.new("TextButton")
	buyVipSlot6Btn.Size = UDim2.new(0.31, -4, 1, 0)
	buyVipSlot6Btn.BackgroundColor3 = Color3.fromRGB(245, 152, 54)
	buyVipSlot6Btn.Font = Enum.Font.GothamBlack
	buyVipSlot6Btn.Text = "SLOT #6 (199 R$)"
	buyVipSlot6Btn.TextColor3 = Color3.fromRGB(22, 18, 12)
	buyVipSlot6Btn.TextScaled = true
	buyVipSlot6Btn.ZIndex = 16
	buyVipSlot6Btn.Parent = slotBtnRow
	local bs6Corner = Instance.new("UICorner")
	bs6Corner.CornerRadius = UDim.new(0, 8)
	bs6Corner.Parent = buyVipSlot6Btn

	buyCoinSlotBtn.Activated:Connect(function()
		remotes.UnlockRelicSlot:FireServer()
	end)
	buyVipSlot5Btn.Activated:Connect(function()
		remotes.BuyGamePass:FireServer("relic_slot_5")
	end)
	buyVipSlot6Btn.Activated:Connect(function()
		remotes.BuyGamePass:FireServer("relic_slot_6")
	end)

	-- Celebratory "Congratulations, you have found a relic!" Pop-up Modal
	local relicFoundPopup = Instance.new("Frame")
	relicFoundPopup.Name = "RelicFoundPopup"
	relicFoundPopup.Size = UDim2.fromOffset(400, 260)
	relicFoundPopup.Position = UDim2.fromScale(0.5, 0.5)
	relicFoundPopup.AnchorPoint = Vector2.new(0.5, 0.5)
	relicFoundPopup.BackgroundColor3 = Color3.fromRGB(32, 24, 42)
	relicFoundPopup.Visible = false
	relicFoundPopup.ZIndex = 35
	relicFoundPopup.Parent = screenGui
	local rfpCorner = Instance.new("UICorner")
	rfpCorner.CornerRadius = UDim.new(0, 14)
	rfpCorner.Parent = relicFoundPopup
	local rfpStroke = Instance.new("UIStroke")
	rfpStroke.Color = Color3.fromRGB(255, 214, 92)
	rfpStroke.Thickness = 3
	rfpStroke.Parent = relicFoundPopup

	local rfpHeader = Instance.new("TextLabel")
	rfpHeader.Size = UDim2.new(1, -24, 0, 38)
	rfpHeader.Position = UDim2.fromOffset(12, 12)
	rfpHeader.BackgroundTransparency = 1
	rfpHeader.Font = Enum.Font.GothamBlack
	rfpHeader.Text = "Congratulations, you have found a relic!"
	rfpHeader.TextColor3 = Color3.fromRGB(255, 224, 110)
	rfpHeader.TextScaled = true
	rfpHeader.ZIndex = 36
	rfpHeader.Parent = relicFoundPopup

	local rfpName = Instance.new("TextLabel")
	rfpName.Size = UDim2.new(1, -24, 0, 36)
	rfpName.Position = UDim2.fromOffset(12, 56)
	rfpName.BackgroundTransparency = 1
	rfpName.Font = Enum.Font.GothamBlack
	rfpName.Text = ""
	rfpName.TextColor3 = Color3.new(1, 1, 1)
	rfpName.TextScaled = true
	rfpName.ZIndex = 36
	rfpName.Parent = relicFoundPopup

	local rfpDetails = Instance.new("TextLabel")
	rfpDetails.Size = UDim2.new(1, -24, 0, 80)
	rfpDetails.Position = UDim2.fromOffset(12, 98)
	rfpDetails.BackgroundTransparency = 1
	rfpDetails.Font = Enum.Font.GothamBold
	rfpDetails.Text = ""
	rfpDetails.TextWrapped = true
	rfpDetails.TextColor3 = Color3.fromRGB(220, 235, 255)
	rfpDetails.TextScaled = true
	rfpDetails.ZIndex = 36
	rfpDetails.Parent = relicFoundPopup

	local lastFoundRelicId = ""
	local rfpEquipBtn = Instance.new("TextButton")
	rfpEquipBtn.Size = UDim2.new(0.48, -14, 0, 46)
	rfpEquipBtn.Position = UDim2.new(0, 14, 1, -60)
	rfpEquipBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
	rfpEquipBtn.Font = Enum.Font.GothamBlack
	rfpEquipBtn.Text = "EQUIP NOW"
	rfpEquipBtn.TextColor3 = Color3.fromRGB(16, 26, 18)
	rfpEquipBtn.TextScaled = true
	rfpEquipBtn.ZIndex = 36
	rfpEquipBtn.Parent = relicFoundPopup
	local rfeCorner = Instance.new("UICorner")
	rfeCorner.CornerRadius = UDim.new(0, 8)
	rfeCorner.Parent = rfpEquipBtn

	local rfpCloseBtn = Instance.new("TextButton")
	rfpCloseBtn.Size = UDim2.new(0.48, -14, 0, 46)
	rfpCloseBtn.Position = UDim2.new(0.52, 0, 1, -60)
	rfpCloseBtn.BackgroundColor3 = Color3.fromRGB(92, 82, 110)
	rfpCloseBtn.Font = Enum.Font.GothamBlack
	rfpCloseBtn.Text = "AWESOME!"
	rfpCloseBtn.TextColor3 = Color3.new(1, 1, 1)
	rfpCloseBtn.TextScaled = true
	rfpCloseBtn.ZIndex = 36
	rfpCloseBtn.Parent = relicFoundPopup
	local rfcCorner = Instance.new("UICorner")
	rfcCorner.CornerRadius = UDim.new(0, 8)
	rfcCorner.Parent = rfpCloseBtn

	rfpEquipBtn.Activated:Connect(function()
		if lastFoundRelicId ~= "" then
			remotes.EquipRelic:FireServer(lastFoundRelicId)
		end
		relicFoundPopup.Visible = false
	end)
	rfpCloseBtn.Activated:Connect(function()
		relicFoundPopup.Visible = false
	end)

	local relicsGrid = Instance.new("UIGridLayout")
	relicsGrid.CellSize = UDim2.fromOffset(126, 92)
	relicsGrid.CellPadding = UDim2.fromOffset(8, 8)
	relicsGrid.SortOrder = Enum.SortOrder.LayoutOrder
	relicsGrid.Parent = relicsScroll

	local relicGrid = relicsGrid or relicsScroll:FindFirstChildOfClass("UIGridLayout")
	if relicGrid then
		relicGrid.CellSize = UDim2.fromOffset(126, 118)
	end
	local relicCardRefs: { [string]: { title: TextLabel, sub: TextLabel, btn: TextButton, frame: Frame } } = {}
	for idx, relic in ipairs(RelicConfig.RELICS) do
		local card = Instance.new("Frame")
		card.LayoutOrder = idx
		card.BackgroundColor3 = Color3.fromRGB(38, 32, 28)
		card.ZIndex = 15
		card.Parent = relicsScroll
		local cCorner = Instance.new("UICorner")
		cCorner.CornerRadius = UDim.new(0, 8)
		cCorner.Parent = card

		local cTitle = Instance.new("TextLabel")
		cTitle.Size = UDim2.new(1, -10, 0, 32)
		cTitle.Position = UDim2.fromOffset(5, 6)
		cTitle.BackgroundTransparency = 1
		cTitle.Font = Enum.Font.GothamBlack
		cTitle.Text = "???"
		cTitle.TextColor3 = Color3.fromRGB(160, 150, 140)
		cTitle.TextWrapped = true
		cTitle.TextScaled = true
		cTitle.ZIndex = 16
		cTitle.Parent = card

		local cSub = Instance.new("TextLabel")
		cSub.Size = UDim2.new(1, -10, 0, 42)
		cSub.Position = UDim2.fromOffset(5, 38)
		cSub.BackgroundTransparency = 1
		cSub.Font = Enum.Font.GothamBold
		cSub.Text = relic.rarity
		cSub.TextWrapped = true
		cSub.TextColor3 = Color3.fromRGB(130, 120, 110)
		cSub.TextScaled = true
		cSub.ZIndex = 16
		cSub.Parent = card

		local eqBtn = Instance.new("TextButton")
		eqBtn.Size = UDim2.new(1, -12, 0, 28)
		eqBtn.Position = UDim2.new(0, 6, 1, -34)
		eqBtn.BackgroundColor3 = Color3.fromRGB(68, 60, 52)
		eqBtn.Font = Enum.Font.GothamBlack
		eqBtn.Text = "LOCKED"
		eqBtn.TextColor3 = Color3.new(1, 1, 1)
		eqBtn.TextScaled = true
		eqBtn.ZIndex = 16
		eqBtn.Parent = card
		local eqCorner = Instance.new("UICorner")
		eqCorner.CornerRadius = UDim.new(0, 6)
		eqCorner.Parent = eqBtn

		eqBtn.Activated:Connect(function()
			if playerStats.discoveredRelics[relic.id] ~= true then
				return
			end
			local isEquipped = false
			for _, id in ipairs(playerStats.equippedRelics) do
				if id == relic.id then
					isEquipped = true
					break
				end
			end
			if isEquipped then
				remotes.UnequipRelic:FireServer(relic.id)
			else
				remotes.EquipRelic:FireServer(relic.id)
			end
		end)

		relicCardRefs[relic.id] = { title = cTitle, sub = cSub, btn = eqBtn, frame = card }
	end

	-- Toast notification banner
	local toastLabel = Instance.new("TextLabel")
	toastLabel.Name = "ToastBanner"
	toastLabel.Size = UDim2.fromOffset(420, 38)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 150)
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.BackgroundColor3 = Color3.fromRGB(32, 46, 36)
	toastLabel.BackgroundTransparency = 0.1
	toastLabel.Font = Enum.Font.GothamBlack
	toastLabel.Text = ""
	toastLabel.TextColor3 = Color3.fromRGB(145, 255, 178)
	toastLabel.TextScaled = true
	toastLabel.Visible = false
	toastLabel.ZIndex = 20
	toastLabel.Parent = screenGui
	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 10)
	toastCorner.Parent = toastLabel
	local toastStroke = Instance.new("UIStroke")
	toastStroke.Color = Color3.fromRGB(80, 235, 145)
	toastStroke.Thickness = 2
	toastStroke.Parent = toastLabel

	-- Reusable Specific Sand Part HP Bar (BillboardGui)
	local sandHpBar = Instance.new("BillboardGui")
	sandHpBar.Name = "SandHpBar"
	sandHpBar.Size = UDim2.fromOffset(180, 48)
	sandHpBar.StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0)
	sandHpBar.AlwaysOnTop = true
	sandHpBar.Enabled = false
	sandHpBar.Parent = playerGui

	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.fromScale(1, 1)
	hpBg.BackgroundColor3 = Color3.fromRGB(22, 18, 14)
	hpBg.BackgroundTransparency = 0.15
	hpBg.Parent = sandHpBar
	local hpCorner = Instance.new("UICorner")
	hpCorner.CornerRadius = UDim.new(0, 8)
	hpCorner.Parent = hpBg
	local hpStroke = Instance.new("UIStroke")
	hpStroke.Color = Color3.fromRGB(245, 200, 95)
	hpStroke.Thickness = 1.5
	hpStroke.Parent = hpBg

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.new(1, -12, 0, 22)
	hpText.Position = UDim2.fromOffset(6, 4)
	hpText.BackgroundTransparency = 1
	hpText.Font = Enum.Font.GothamBold
	hpText.Text = "Sand: 0 / 0 grains"
	hpText.TextColor3 = Color3.new(1, 1, 1)
	hpText.TextScaled = true
	hpText.Parent = hpBg

	local hpBarTrack = Instance.new("Frame")
	hpBarTrack.Size = UDim2.new(1, -16, 0, 10)
	hpBarTrack.Position = UDim2.fromOffset(8, 30)
	hpBarTrack.BackgroundColor3 = Color3.fromRGB(58, 48, 40)
	hpBarTrack.BorderSizePixel = 0
	hpBarTrack.Parent = hpBg
	local hpTrackCorner = Instance.new("UICorner")
	hpTrackCorner.CornerRadius = UDim.new(1, 0)
	hpTrackCorner.Parent = hpBarTrack

	local hpBarFill = Instance.new("Frame")
	hpBarFill.Size = UDim2.fromScale(1, 1)
	hpBarFill.BackgroundColor3 = Color3.fromRGB(255, 200, 74)
	hpBarFill.BorderSizePixel = 0
	hpBarFill.Parent = hpBarTrack
	local hpFillCorner = Instance.new("UICorner")
	hpFillCorner.CornerRadius = UDim.new(1, 0)
	hpFillCorner.Parent = hpBarFill

	-- Shop Stand Upgrades Modal
	local shopModal = Instance.new("Frame")
	shopModal.Name = "ShopModal"
	shopModal.Size = UDim2.fromOffset(440, 440)
	shopModal.Position = UDim2.fromScale(0.5, 0.5)
	shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
	shopModal.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	shopModal.BackgroundTransparency = 0.05
	shopModal.Visible = false
	shopModal.ZIndex = 10
	shopModal.Parent = screenGui

	local shopCorner = Instance.new("UICorner")
	shopCorner.CornerRadius = UDim.new(0, 14)
	shopCorner.Parent = shopModal
	local shopStroke = Instance.new("UIStroke")
	shopStroke.Color = Color3.fromRGB(245, 198, 92)
	shopStroke.Thickness = 2
	shopStroke.Parent = shopModal

	local shopTitle = Instance.new("TextLabel")
	shopTitle.Size = UDim2.new(1, -60, 0, 34)
	shopTitle.Position = UDim2.fromOffset(16, 10)
	shopTitle.BackgroundTransparency = 1
	shopTitle.Font = Enum.Font.GothamBlack
	shopTitle.Text = "SAHARA UPGRADE SHOP"
	shopTitle.TextColor3 = Color3.fromRGB(255, 226, 140)
	shopTitle.TextXAlignment = Enum.TextXAlignment.Left
	shopTitle.TextScaled = true
	shopTitle.ZIndex = 11
	shopTitle.Parent = shopModal

	local shopCoins = Instance.new("TextLabel")
	shopCoins.Size = UDim2.new(1, -32, 0, 22)
	shopCoins.Position = UDim2.fromOffset(16, 44)
	shopCoins.BackgroundTransparency = 1
	shopCoins.Font = Enum.Font.GothamBold
	shopCoins.Text = "Available Sand Coins: 0"
	shopCoins.TextColor3 = Color3.fromRGB(128, 242, 168)
	shopCoins.TextXAlignment = Enum.TextXAlignment.Left
	shopCoins.TextScaled = true
	shopCoins.ZIndex = 11
	shopCoins.Parent = shopModal

	local closeShopBtn = Instance.new("TextButton")
	closeShopBtn.Size = UDim2.fromOffset(34, 34)
	closeShopBtn.Position = UDim2.new(1, -44, 0, 10)
	closeShopBtn.BackgroundColor3 = Color3.fromRGB(185, 64, 58)
	closeShopBtn.Font = Enum.Font.GothamBlack
	closeShopBtn.Text = "X"
	closeShopBtn.TextColor3 = Color3.new(1, 1, 1)
	closeShopBtn.TextScaled = true
	closeShopBtn.ZIndex = 11
	closeShopBtn.Parent = shopModal
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = closeShopBtn

	local scrollFrame = Instance.new("ScrollingFrame")
	scrollFrame.Size = UDim2.new(1, -24, 1, -124)
	scrollFrame.Position = UDim2.fromOffset(12, 112)
	scrollFrame.BackgroundTransparency = 1
	scrollFrame.BorderSizePixel = 0
	scrollFrame.ScrollBarThickness = 6
	scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scrollFrame.ZIndex = 11
	scrollFrame.Parent = shopModal

	-- Tab bar inside ShopModal
	local tabBar = Instance.new("Frame")
	tabBar.Name = "TabBar"
	tabBar.Size = UDim2.new(1, -24, 0, 34)
	tabBar.Position = UDim2.fromOffset(12, 70)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 11
	tabBar.Parent = shopModal

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 8)
	tabLayout.Parent = tabBar

	local upgradesTabBtn = Instance.new("TextButton")
	upgradesTabBtn.Size = UDim2.new(0.25, -6, 1, 0)
	upgradesTabBtn.BackgroundColor3 = Color3.fromRGB(245, 198, 92)
	upgradesTabBtn.Font = Enum.Font.GothamBlack
	upgradesTabBtn.Text = "UPGRADES"
	upgradesTabBtn.TextColor3 = Color3.fromRGB(26, 22, 18)
	upgradesTabBtn.TextScaled = true
	upgradesTabBtn.ZIndex = 12
	upgradesTabBtn.Parent = tabBar
	local upTabCorner = Instance.new("UICorner")
	upTabCorner.CornerRadius = UDim.new(0, 8)
	upTabCorner.Parent = upgradesTabBtn

	local toolsTabBtn = Instance.new("TextButton")
	toolsTabBtn.Size = UDim2.new(0.25, -6, 1, 0)
	toolsTabBtn.BackgroundColor3 = Color3.fromRGB(58, 52, 46)
	toolsTabBtn.Font = Enum.Font.GothamBlack
	toolsTabBtn.Text = "TOOLS"
	toolsTabBtn.TextColor3 = Color3.new(1, 1, 1)
	toolsTabBtn.TextScaled = true
	toolsTabBtn.ZIndex = 12
	toolsTabBtn.Parent = tabBar
	local tlTabCorner = Instance.new("UICorner")
	tlTabCorner.CornerRadius = UDim.new(0, 8)
	tlTabCorner.Parent = toolsTabBtn

	local storeTabBtn = Instance.new("TextButton")
	storeTabBtn.Size = UDim2.new(0.25, -6, 1, 0)
	storeTabBtn.BackgroundColor3 = Color3.fromRGB(58, 52, 46)
	storeTabBtn.Font = Enum.Font.GothamBlack
	storeTabBtn.Text = "STORE (R$)"
	storeTabBtn.TextColor3 = Color3.new(1, 1, 1)
	storeTabBtn.TextScaled = true
	storeTabBtn.ZIndex = 12
	storeTabBtn.Parent = tabBar
	local stTabCorner = Instance.new("UICorner")
	stTabCorner.CornerRadius = UDim.new(0, 8)
	stTabCorner.Parent = storeTabBtn

	local prestigeTabBtn = Instance.new("TextButton")
	prestigeTabBtn.Size = UDim2.new(0.25, -6, 1, 0)
	prestigeTabBtn.BackgroundColor3 = Color3.fromRGB(58, 52, 46)
	prestigeTabBtn.Font = Enum.Font.GothamBlack
	prestigeTabBtn.Text = "PRESTIGE"
	prestigeTabBtn.TextColor3 = Color3.new(1, 1, 1)
	prestigeTabBtn.TextScaled = true
	prestigeTabBtn.ZIndex = 12
	prestigeTabBtn.Parent = tabBar
	local prTabCorner = Instance.new("UICorner")
	prTabCorner.CornerRadius = UDim.new(0, 8)
	prTabCorner.Parent = prestigeTabBtn

	local toolsScrollFrame = Instance.new("ScrollingFrame")
	toolsScrollFrame.Name = "ToolsScrollFrame"
	toolsScrollFrame.Size = UDim2.new(1, -24, 1, -124)
	toolsScrollFrame.Position = UDim2.fromOffset(12, 112)
	toolsScrollFrame.BackgroundTransparency = 1
	toolsScrollFrame.BorderSizePixel = 0
	toolsScrollFrame.ScrollBarThickness = 6
	toolsScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	toolsScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	toolsScrollFrame.Visible = false
	toolsScrollFrame.ZIndex = 11
	toolsScrollFrame.Parent = shopModal

	local toolsListLayout = Instance.new("UIListLayout")
	toolsListLayout.Padding = UDim.new(0, 8)
	toolsListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	toolsListLayout.Parent = toolsScrollFrame

	local toolRowRefs: { [string]: { title: TextLabel, info: TextLabel, equipBtn: TextButton, upgBtn: TextButton } } = {}
	for idx, tool in ipairs(UpgradeConfig.TOOLS) do
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -10, 0, 74)
		row.BackgroundColor3 = Color3.fromRGB(38, 32, 26)
		row.ZIndex = 11
		row.Parent = toolsScrollFrame
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowTitle = Instance.new("TextLabel")
		rowTitle.Size = UDim2.new(0.56, -12, 0, 26)
		rowTitle.Position = UDim2.fromOffset(12, 8)
		rowTitle.BackgroundTransparency = 1
		rowTitle.Font = Enum.Font.GothamBlack
		rowTitle.Text = tool.name
		rowTitle.TextColor3 = Color3.fromRGB(255, 232, 165)
		rowTitle.TextXAlignment = Enum.TextXAlignment.Left
		rowTitle.TextScaled = true
		rowTitle.ZIndex = 12
		rowTitle.Parent = row

		local rowInfo = Instance.new("TextLabel")
		rowInfo.Size = UDim2.new(0.56, -12, 0, 30)
		rowInfo.Position = UDim2.fromOffset(12, 36)
		rowInfo.BackgroundTransparency = 1
		rowInfo.Font = Enum.Font.GothamMedium
		rowInfo.Text = ""
		rowInfo.TextColor3 = Color3.fromRGB(224, 224, 224)
		rowInfo.TextXAlignment = Enum.TextXAlignment.Left
		rowInfo.TextScaled = true
		rowInfo.ZIndex = 12
		rowInfo.Parent = row

		local equipBtn = Instance.new("TextButton")
		equipBtn.Size = UDim2.new(0.20, -6, 0, 46)
		equipBtn.Position = UDim2.new(0.57, 0, 0.5, -23)
		equipBtn.BackgroundColor3 = Color3.fromRGB(78, 180, 210)
		equipBtn.Font = Enum.Font.GothamBlack
		equipBtn.Text = "EQUIP"
		equipBtn.TextColor3 = Color3.fromRGB(16, 24, 28)
		equipBtn.TextScaled = true
		equipBtn.ZIndex = 12
		equipBtn.Parent = row
		local eqCorner = Instance.new("UICorner")
		eqCorner.CornerRadius = UDim.new(0, 8)
		eqCorner.Parent = equipBtn

		local upgBtn = Instance.new("TextButton")
		upgBtn.Size = UDim2.new(0.22, -8, 0, 46)
		upgBtn.Position = UDim2.new(0.78, 0, 0.5, -23)
		upgBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
		upgBtn.Font = Enum.Font.GothamBlack
		upgBtn.Text = "BUY"
		upgBtn.TextColor3 = Color3.fromRGB(16, 26, 18)
		upgBtn.TextScaled = true
		upgBtn.ZIndex = 12
		upgBtn.Parent = row
		local upgCorner = Instance.new("UICorner")
		upgCorner.CornerRadius = UDim.new(0, 8)
		upgCorner.Parent = upgBtn

		equipBtn.Activated:Connect(function()
			playSfx("rbxassetid://12221967", 0.3, 1.0)
			remotes.EquipTool:FireServer(tool.id)
		end)
		upgBtn.Activated:Connect(function()
			playSfx("rbxassetid://12221967", 0.35, 1.1)
			remotes.BuyOrUpgradeTool:FireServer(tool.id)
		end)

		toolRowRefs[tool.id] = { title = rowTitle, info = rowInfo, equipBtn = equipBtn, upgBtn = upgBtn }
	end

	local storeScrollFrame = Instance.new("ScrollingFrame")
	storeScrollFrame.Name = "StoreScrollFrame"
	storeScrollFrame.Size = UDim2.new(1, -24, 1, -124)
	storeScrollFrame.Position = UDim2.fromOffset(12, 112)
	storeScrollFrame.BackgroundTransparency = 1
	storeScrollFrame.BorderSizePixel = 0
	storeScrollFrame.ScrollBarThickness = 6
	storeScrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	storeScrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	storeScrollFrame.Visible = false
	storeScrollFrame.ZIndex = 11
	storeScrollFrame.Parent = shopModal

	local storeListLayout = Instance.new("UIListLayout")
	storeListLayout.Padding = UDim.new(0, 8)
	storeListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	storeListLayout.Parent = storeScrollFrame

	local passBtnRefs: { [string]: { btn: TextButton, mult: number } } = {}
	local orderIdx = 1

	for _, upass in ipairs(MonetizationConfig.UTILITY_PASSES) do
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		orderIdx += 1
		row.Size = UDim2.new(1, -10, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(54, 34, 42)
		row.ZIndex = 11
		row.Parent = storeScrollFrame
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowTitle = Instance.new("TextLabel")
		rowTitle.Size = UDim2.new(0.62, -12, 0, 26)
		rowTitle.Position = UDim2.fromOffset(12, 8)
		rowTitle.BackgroundTransparency = 1
		rowTitle.Font = Enum.Font.GothamBlack
		rowTitle.Text = upass.name
		rowTitle.TextColor3 = Color3.fromRGB(255, 178, 215)
		rowTitle.TextXAlignment = Enum.TextXAlignment.Left
		rowTitle.TextScaled = true
		rowTitle.ZIndex = 12
		rowTitle.Parent = row

		local rowInfo = Instance.new("TextLabel")
		rowInfo.Size = UDim2.new(0.62, -12, 0, 24)
		rowInfo.Position = UDim2.fromOffset(12, 36)
		rowInfo.BackgroundTransparency = 1
		rowInfo.Font = Enum.Font.GothamMedium
		rowInfo.Text = upass.desc
		rowInfo.TextColor3 = Color3.fromRGB(224, 224, 224)
		rowInfo.TextXAlignment = Enum.TextXAlignment.Left
		rowInfo.TextScaled = true
		rowInfo.ZIndex = 12
		rowInfo.Parent = row

		local buyPassBtn = Instance.new("TextButton")
		buyPassBtn.Size = UDim2.new(0.34, -12, 0, 44)
		buyPassBtn.Position = UDim2.new(0.66, 0, 0.5, -22)
		buyPassBtn.BackgroundColor3 = Color3.fromRGB(245, 152, 54)
		buyPassBtn.Font = Enum.Font.GothamBlack
		buyPassBtn.Text = string.format("%d R$", upass.priceRobux)
		buyPassBtn.TextColor3 = Color3.fromRGB(22, 18, 12)
		buyPassBtn.TextScaled = true
		buyPassBtn.ZIndex = 12
		buyPassBtn.Parent = row
		local bpCorner = Instance.new("UICorner")
		bpCorner.CornerRadius = UDim.new(0, 8)
		bpCorner.Parent = buyPassBtn

		buyPassBtn.Activated:Connect(function()
			remotes.BuyGamePass:FireServer(upass.id)
		end)
		passBtnRefs[upass.id] = { btn = buyPassBtn, mult = 0 }
	end

	for _, pass in ipairs(MonetizationConfig.SMELT_PASSES) do
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		orderIdx += 1
		row.Size = UDim2.new(1, -10, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(48, 36, 26)
		row.ZIndex = 11
		row.Parent = storeScrollFrame
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowTitle = Instance.new("TextLabel")
		rowTitle.Size = UDim2.new(0.62, -12, 0, 26)
		rowTitle.Position = UDim2.fromOffset(12, 8)
		rowTitle.BackgroundTransparency = 1
		rowTitle.Font = Enum.Font.GothamBlack
		rowTitle.Text = pass.name
		rowTitle.TextColor3 = Color3.fromRGB(255, 194, 108)
		rowTitle.TextXAlignment = Enum.TextXAlignment.Left
		rowTitle.TextScaled = true
		rowTitle.ZIndex = 12
		rowTitle.Parent = row

		local rowInfo = Instance.new("TextLabel")
		rowInfo.Size = UDim2.new(0.62, -12, 0, 24)
		rowInfo.Position = UDim2.fromOffset(12, 36)
		rowInfo.BackgroundTransparency = 1
		rowInfo.Font = Enum.Font.GothamMedium
		rowInfo.Text = pass.desc
		rowInfo.TextColor3 = Color3.fromRGB(224, 224, 224)
		rowInfo.TextXAlignment = Enum.TextXAlignment.Left
		rowInfo.TextScaled = true
		rowInfo.ZIndex = 12
		rowInfo.Parent = row

		local buyPassBtn = Instance.new("TextButton")
		buyPassBtn.Size = UDim2.new(0.34, -12, 0, 44)
		buyPassBtn.Position = UDim2.new(0.66, 0, 0.5, -22)
		buyPassBtn.BackgroundColor3 = Color3.fromRGB(245, 152, 54)
		buyPassBtn.Font = Enum.Font.GothamBlack
		buyPassBtn.Text = string.format("%d R$", pass.priceRobux)
		buyPassBtn.TextColor3 = Color3.fromRGB(22, 18, 12)
		buyPassBtn.TextScaled = true
		buyPassBtn.ZIndex = 12
		buyPassBtn.Parent = row
		local bpCorner = Instance.new("UICorner")
		bpCorner.CornerRadius = UDim.new(0, 8)
		bpCorner.Parent = buyPassBtn

		buyPassBtn.Activated:Connect(function()
			remotes.BuyGamePass:FireServer(pass.id)
		end)
		passBtnRefs[pass.id] = { btn = buyPassBtn, mult = pass.mult }
	end

	for _, pack in ipairs(MonetizationConfig.COIN_PACKS) do
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		orderIdx += 1
		row.Size = UDim2.new(1, -10, 0, 64)
		row.BackgroundColor3 = Color3.fromRGB(32, 44, 34)
		row.ZIndex = 11
		row.Parent = storeScrollFrame
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowTitle = Instance.new("TextLabel")
		rowTitle.Size = UDim2.new(0.62, -12, 0, 26)
		rowTitle.Position = UDim2.fromOffset(12, 8)
		rowTitle.BackgroundTransparency = 1
		rowTitle.Font = Enum.Font.GothamBlack
		rowTitle.Text = string.format("%s (+%d Coins)", pack.name, pack.coins)
		rowTitle.TextColor3 = Color3.fromRGB(132, 245, 168)
		rowTitle.TextXAlignment = Enum.TextXAlignment.Left
		rowTitle.TextScaled = true
		rowTitle.ZIndex = 12
		rowTitle.Parent = row

		local rowInfo = Instance.new("TextLabel")
		rowInfo.Size = UDim2.new(0.62, -12, 0, 22)
		rowInfo.Position = UDim2.fromOffset(12, 36)
		rowInfo.BackgroundTransparency = 1
		rowInfo.Font = Enum.Font.GothamMedium
		rowInfo.Text = "Instant Sand Coins"
		rowInfo.TextColor3 = Color3.fromRGB(210, 224, 214)
		rowInfo.TextXAlignment = Enum.TextXAlignment.Left
		rowInfo.TextScaled = true
		rowInfo.ZIndex = 12
		rowInfo.Parent = row

		local buyPackBtn = Instance.new("TextButton")
		buyPackBtn.Size = UDim2.new(0.34, -12, 0, 44)
		buyPackBtn.Position = UDim2.new(0.66, 0, 0.5, -22)
		buyPackBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
		buyPackBtn.Font = Enum.Font.GothamBlack
		buyPackBtn.Text = string.format("%d R$", pack.priceRobux)
		buyPackBtn.TextColor3 = Color3.fromRGB(16, 26, 18)
		buyPackBtn.TextScaled = true
		buyPackBtn.ZIndex = 12
		buyPackBtn.Parent = row
		local bpkCorner = Instance.new("UICorner")
		bpkCorner.CornerRadius = UDim.new(0, 8)
		bpkCorner.Parent = buyPackBtn

		buyPackBtn.Activated:Connect(function()
			remotes.BuyCoinPack:FireServer(pack.id)
		end)
	end

	local boostBtnRefs: { [string]: TextButton } = {}
	for _, boost in ipairs(MonetizationConfig.ROBUX_BOOSTS) do
		local row = Instance.new("Frame")
		row.LayoutOrder = orderIdx
		orderIdx += 1
		row.Size = UDim2.new(1, -10, 0, 68)
		row.BackgroundColor3 = Color3.fromRGB(42, 34, 58)
		row.ZIndex = 11
		row.Parent = storeScrollFrame
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowTitle = Instance.new("TextLabel")
		rowTitle.Size = UDim2.new(0.62, -12, 0, 26)
		rowTitle.Position = UDim2.fromOffset(12, 8)
		rowTitle.BackgroundTransparency = 1
		rowTitle.Font = Enum.Font.GothamBlack
		rowTitle.Text = boost.name
		rowTitle.TextColor3 = Color3.fromRGB(220, 185, 255)
		rowTitle.TextXAlignment = Enum.TextXAlignment.Left
		rowTitle.TextScaled = true
		rowTitle.ZIndex = 12
		rowTitle.Parent = row

		local rowInfo = Instance.new("TextLabel")
		rowInfo.Size = UDim2.new(0.62, -12, 0, 24)
		rowInfo.Position = UDim2.fromOffset(12, 36)
		rowInfo.BackgroundTransparency = 1
		rowInfo.Font = Enum.Font.GothamMedium
		rowInfo.Text = boost.desc
		rowInfo.TextColor3 = Color3.fromRGB(224, 224, 224)
		rowInfo.TextXAlignment = Enum.TextXAlignment.Left
		rowInfo.TextScaled = true
		rowInfo.ZIndex = 12
		rowInfo.Parent = row

		local buyBoostBtn = Instance.new("TextButton")
		buyBoostBtn.Size = UDim2.new(0.34, -12, 0, 44)
		buyBoostBtn.Position = UDim2.new(0.66, 0, 0.5, -22)
		buyBoostBtn.BackgroundColor3 = Color3.fromRGB(165, 110, 245)
		buyBoostBtn.Font = Enum.Font.GothamBlack
		buyBoostBtn.Text = string.format("%d R$ (Lv.0/%d)", boost.priceRobux, boost.maxLevel)
		buyBoostBtn.TextColor3 = Color3.new(1, 1, 1)
		buyBoostBtn.TextScaled = true
		buyBoostBtn.ZIndex = 12
		buyBoostBtn.Parent = row
		local bbCorner = Instance.new("UICorner")
		bbCorner.CornerRadius = UDim.new(0, 8)
		bbCorner.Parent = buyBoostBtn

		buyBoostBtn.Activated:Connect(function()
			remotes.BuyRobuxBoost:FireServer(boost.id)
		end)
		boostBtnRefs[boost.id] = buyBoostBtn
	end

	local listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 8)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scrollFrame

	local upgradeRowRefs: { [string]: { info: TextLabel, btn: TextButton } } = {}
	for idx, key in ipairs(UpgradeConfig.ORDER) do
		local def = UpgradeConfig.STATS[key]
		local row = Instance.new("Frame")
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -10, 0, 72)
		row.BackgroundColor3 = Color3.fromRGB(38, 32, 26)
		row.ZIndex = 11
		row.Parent = scrollFrame
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 10)
		rowCorner.Parent = row

		local rowTitle = Instance.new("TextLabel")
		rowTitle.Size = UDim2.new(0.62, -12, 0, 26)
		rowTitle.Position = UDim2.fromOffset(12, 8)
		rowTitle.BackgroundTransparency = 1
		rowTitle.Font = Enum.Font.GothamBlack
		rowTitle.Text = def.title
		rowTitle.TextColor3 = Color3.fromRGB(255, 232, 165)
		rowTitle.TextXAlignment = Enum.TextXAlignment.Left
		rowTitle.TextScaled = true
		rowTitle.ZIndex = 12
		rowTitle.Parent = row

		local rowInfo = Instance.new("TextLabel")
		rowInfo.Size = UDim2.new(0.62, -12, 0, 28)
		rowInfo.Position = UDim2.fromOffset(12, 38)
		rowInfo.BackgroundTransparency = 1
		rowInfo.Font = Enum.Font.GothamMedium
		rowInfo.Text = ""
		rowInfo.TextColor3 = Color3.fromRGB(224, 224, 224)
		rowInfo.TextXAlignment = Enum.TextXAlignment.Left
		rowInfo.TextScaled = true
		rowInfo.ZIndex = 12
		rowInfo.Parent = row

		local buyBtn = Instance.new("TextButton")
		buyBtn.Size = UDim2.new(0.34, -12, 0, 46)
		buyBtn.Position = UDim2.new(0.66, 0, 0.5, -23)
		buyBtn.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
		buyBtn.Font = Enum.Font.GothamBlack
		buyBtn.Text = "BUY"
		buyBtn.TextColor3 = Color3.fromRGB(16, 26, 18)
		buyBtn.TextScaled = true
		buyBtn.ZIndex = 12
		buyBtn.Parent = row
		local buyCorner = Instance.new("UICorner")
		buyCorner.CornerRadius = UDim.new(0, 8)
		buyCorner.Parent = buyBtn

		buyBtn.Activated:Connect(function()
			playSfx("rbxassetid://12221967", 0.35, 1.1)
			remotes.BuyUpgrade:FireServer(key)
		end)

		upgradeRowRefs[key] = { info = rowInfo, btn = buyBtn }
	end

	-- Bottom-center Return-to-Lobby Bar (triggered on ESC MenuOpened or hint click)
	local returnBar = Instance.new("Frame")
	returnBar.Name = "ReturnToLobbyBar"
	returnBar.Size = UDim2.fromOffset(340, 68)
	returnBar.Position = UDim2.new(0.5, 0, 1, -28)
	returnBar.AnchorPoint = Vector2.new(0.5, 1)
	returnBar.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	returnBar.BackgroundTransparency = 0.08
	returnBar.Visible = false
	returnBar.ZIndex = 15
	returnBar.Parent = screenGui

	local returnCorner = Instance.new("UICorner")
	returnCorner.CornerRadius = UDim.new(0, 12)
	returnCorner.Parent = returnBar
	local returnStroke = Instance.new("UIStroke")
	returnStroke.Color = Color3.fromRGB(245, 198, 92)
	returnStroke.Thickness = 2
	returnStroke.Parent = returnBar

	local returnBtn = Instance.new("TextButton")
	returnBtn.Size = UDim2.new(0.62, -16, 0, 44)
	returnBtn.Position = UDim2.fromOffset(12, 12)
	returnBtn.BackgroundColor3 = Color3.fromRGB(235, 118, 66)
	returnBtn.Font = Enum.Font.GothamBlack
	returnBtn.Text = "RETURN TO LOBBY"
	returnBtn.TextColor3 = Color3.new(1, 1, 1)
	returnBtn.TextScaled = true
	returnBtn.ZIndex = 16
	returnBtn.Parent = returnBar
	local returnBtnCorner = Instance.new("UICorner")
	returnBtnCorner.CornerRadius = UDim.new(0, 8)
	returnBtnCorner.Parent = returnBtn

	local stayBtn = Instance.new("TextButton")
	stayBtn.Size = UDim2.new(0.38, -16, 0, 44)
	stayBtn.Position = UDim2.new(0.62, 4, 0, 12)
	stayBtn.BackgroundColor3 = Color3.fromRGB(70, 62, 54)
	stayBtn.Font = Enum.Font.GothamBold
	stayBtn.Text = "Stay"
	stayBtn.TextColor3 = Color3.new(1, 1, 1)
	stayBtn.TextScaled = true
	stayBtn.ZIndex = 16
	stayBtn.Parent = returnBar
	local stayBtnCorner = Instance.new("UICorner")
	stayBtnCorner.CornerRadius = UDim.new(0, 8)
	stayBtnCorner.Parent = stayBtn

	-- Bottom-right [E] SCOOP button (mobile + visual prompt)
	local scoopBtn = Instance.new("TextButton")
	scoopBtn.Name = "ScoopButton"
	scoopBtn.Size = UDim2.fromOffset(164, 54)
	scoopBtn.Position = UDim2.new(1, -24, 1, -28)
	scoopBtn.AnchorPoint = Vector2.new(1, 1)
	scoopBtn.BackgroundColor3 = Color3.fromRGB(238, 178, 56)
	scoopBtn.Font = Enum.Font.GothamBlack
	scoopBtn.Text = "[E] SCOOP"
	scoopBtn.TextColor3 = Color3.fromRGB(28, 22, 14)
	scoopBtn.TextScaled = true
	scoopBtn.Visible = false
	scoopBtn.Parent = screenGui

	local scoopBtnCorner = Instance.new("UICorner")
	scoopBtnCorner.CornerRadius = UDim.new(0, 12)
	scoopBtnCorner.Parent = scoopBtn
	local scoopBtnStroke = Instance.new("UIStroke")
	scoopBtnStroke.Color = Color3.fromRGB(48, 34, 16)
	scoopBtnStroke.Thickness = 2
	scoopBtnStroke.Parent = scoopBtn

	local scoopCooldownBar = Instance.new("Frame")
	scoopCooldownBar.Name = "CooldownBar"
	scoopCooldownBar.Size = UDim2.new(1, 0, 0, 6)
	scoopCooldownBar.Position = UDim2.new(0, 0, 1, -6)
	scoopCooldownBar.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
	scoopCooldownBar.BorderSizePixel = 0
	scoopCooldownBar.Parent = scoopBtn

	-- Bottom-center Dedicated Scoop Cooldown Bar
	local cdHudFrame = Instance.new("Frame")
	cdHudFrame.Name = "ScoopCooldownHud"
	cdHudFrame.Size = UDim2.fromOffset(280, 34)
	cdHudFrame.Position = UDim2.new(0.5, 0, 1, -22)
	cdHudFrame.AnchorPoint = Vector2.new(0.5, 1)
	cdHudFrame.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	cdHudFrame.BackgroundTransparency = 0.15
	cdHudFrame.Parent = screenGui
	local cdHudCorner = Instance.new("UICorner")
	cdHudCorner.CornerRadius = UDim.new(0, 10)
	cdHudCorner.Parent = cdHudFrame
	local cdHudStroke = Instance.new("UIStroke")
	cdHudStroke.Color = Color3.fromRGB(240, 194, 96)
	cdHudStroke.Thickness = 1.5
	cdHudStroke.Parent = cdHudFrame

	local cdHudFill = Instance.new("Frame")
	cdHudFill.Size = UDim2.fromScale(1, 1)
	cdHudFill.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
	cdHudFill.BackgroundTransparency = 0.35
	cdHudFill.BorderSizePixel = 0
	cdHudFill.Parent = cdHudFrame
	local cdFillCorner = Instance.new("UICorner")
	cdFillCorner.CornerRadius = UDim.new(0, 10)
	cdFillCorner.Parent = cdHudFill

	local cdHudLabel = Instance.new("TextLabel")
	cdHudLabel.Size = UDim2.fromScale(1, 1)
	cdHudLabel.BackgroundTransparency = 1
	cdHudLabel.Font = Enum.Font.GothamBlack
	cdHudLabel.Text = "SCOOP READY [E]"
	cdHudLabel.TextColor3 = Color3.new(1, 1, 1)
	cdHudLabel.TextScaled = true
	cdHudLabel.ZIndex = 2
	cdHudLabel.Parent = cdHudFrame

	-- Bottom-right [F] WATER button
	local waterBtn = Instance.new("TextButton")
	waterBtn.Name = "WaterButton"
	waterBtn.Size = UDim2.fromOffset(148, 46)
	waterBtn.Position = UDim2.new(1, -200, 1, -28)
	waterBtn.AnchorPoint = Vector2.new(1, 1)
	waterBtn.BackgroundColor3 = Color3.fromRGB(56, 178, 245)
	waterBtn.Font = Enum.Font.GothamBlack
	waterBtn.Text = "[F] WATER (0/0)"
	waterBtn.TextColor3 = Color3.fromRGB(16, 26, 36)
	waterBtn.TextScaled = true
	waterBtn.Visible = false
	waterBtn.Parent = screenGui
	local waterBtnCorner = Instance.new("UICorner")
	waterBtnCorner.CornerRadius = UDim.new(0, 12)
	waterBtnCorner.Parent = waterBtn

	-- Smooth Terrain Ground Dig Ring (replaces blocky SelectionBox)
	local digMarker = Instance.new("Part")
	digMarker.Name = "FrontSandDigRing"
	digMarker.Shape = Enum.PartType.Cylinder
	digMarker.Size = Vector3.new(0.18, 4.4, 4.4)
	digMarker.Color = Color3.fromRGB(255, 215, 80)
	digMarker.Material = Enum.Material.Neon
	digMarker.Transparency = 0.45
	digMarker.Anchored = true
	digMarker.CanCollide = false
	digMarker.CanQuery = false
	digMarker.Parent = nil

	-- Prestige Panel inside ShopModal
	local prestigeFrame = Instance.new("Frame")
	prestigeFrame.Name = "PrestigeFrame"
	prestigeFrame.Size = UDim2.new(1, -24, 1, -124)
	prestigeFrame.Position = UDim2.fromOffset(12, 112)
	prestigeFrame.BackgroundColor3 = Color3.fromRGB(40, 30, 20)
	prestigeFrame.Visible = false
	prestigeFrame.ZIndex = 11
	prestigeFrame.Parent = shopModal
	local pfCorner = Instance.new("UICorner")
	pfCorner.CornerRadius = UDim.new(0, 12)
	pfCorner.Parent = prestigeFrame

	local prestigeHeader = Instance.new("TextLabel")
	prestigeHeader.Size = UDim2.new(1, -24, 0, 38)
	prestigeHeader.Position = UDim2.fromOffset(12, 16)
	prestigeHeader.BackgroundTransparency = 1
	prestigeHeader.Font = Enum.Font.GothamBlack
	prestigeHeader.Text = "SANDSTORM PRESTIGE [P0]"
	prestigeHeader.TextColor3 = Color3.fromRGB(255, 212, 92)
	prestigeHeader.TextScaled = true
	prestigeHeader.ZIndex = 12
	prestigeHeader.Parent = prestigeFrame

	local prestigeDesc = Instance.new("TextLabel")
	prestigeDesc.Size = UDim2.new(1, -24, 0, 120)
	prestigeDesc.Position = UDim2.fromOffset(12, 62)
	prestigeDesc.BackgroundTransparency = 1
	prestigeDesc.Font = Enum.Font.GothamMedium
	prestigeDesc.TextWrapped = true
	prestigeDesc.Text = ""
	prestigeDesc.TextColor3 = Color3.fromRGB(235, 224, 198)
	prestigeDesc.TextScaled = true
	prestigeDesc.ZIndex = 12
	prestigeDesc.Parent = prestigeFrame

	local triggerPrestigeBtn = Instance.new("TextButton")
	triggerPrestigeBtn.Size = UDim2.new(1, -32, 0, 56)
	triggerPrestigeBtn.Position = UDim2.new(0, 16, 1, -72)
	triggerPrestigeBtn.BackgroundColor3 = Color3.fromRGB(240, 140, 48)
	triggerPrestigeBtn.Font = Enum.Font.GothamBlack
	triggerPrestigeBtn.Text = "TRIGGER SANDSTORM PRESTIGE"
	triggerPrestigeBtn.TextColor3 = Color3.fromRGB(24, 16, 10)
	triggerPrestigeBtn.TextScaled = true
	triggerPrestigeBtn.ZIndex = 12
	triggerPrestigeBtn.Parent = prestigeFrame
	local tpCorner = Instance.new("UICorner")
	tpCorner.CornerRadius = UDim.new(0, 10)
	tpCorner.Parent = triggerPrestigeBtn

	triggerPrestigeBtn.Activated:Connect(function()
		remotes.TriggerPrestige:FireServer()
	end)

	-- Sandstorm fullscreen overlay
	local sandstormOverlay = Instance.new("Frame")
	sandstormOverlay.Name = "SandstormOverlay"
	sandstormOverlay.Size = UDim2.fromScale(1, 1)
	sandstormOverlay.BackgroundColor3 = Color3.fromRGB(235, 188, 102)
	sandstormOverlay.BackgroundTransparency = 1
	sandstormOverlay.Visible = false
	sandstormOverlay.ZIndex = 30
	sandstormOverlay.Parent = screenGui

	local function setShopTab(tabName: string)
		local isUpgrades = (tabName == "upgrades")
		local isTools = (tabName == "tools")
		local isStore = (tabName == "store")
		local isPrestige = (tabName == "prestige")
		scrollFrame.Visible = isUpgrades
		toolsScrollFrame.Visible = isTools
		storeScrollFrame.Visible = isStore
		prestigeFrame.Visible = isPrestige

		upgradesTabBtn.BackgroundColor3 = if isUpgrades then Color3.fromRGB(245, 198, 92) else Color3.fromRGB(58, 52, 46)
		upgradesTabBtn.TextColor3 = if isUpgrades then Color3.fromRGB(26, 22, 18) else Color3.new(1, 1, 1)
		toolsTabBtn.BackgroundColor3 = if isTools then Color3.fromRGB(115, 220, 255) else Color3.fromRGB(58, 52, 46)
		toolsTabBtn.TextColor3 = if isTools then Color3.fromRGB(18, 24, 28) else Color3.new(1, 1, 1)
		storeTabBtn.BackgroundColor3 = if isStore then Color3.fromRGB(56, 214, 130) else Color3.fromRGB(58, 52, 46)
		storeTabBtn.TextColor3 = if isStore then Color3.fromRGB(16, 26, 18) else Color3.new(1, 1, 1)
		prestigeTabBtn.BackgroundColor3 = if isPrestige then Color3.fromRGB(240, 140, 48) else Color3.fromRGB(58, 52, 46)
		prestigeTabBtn.TextColor3 = if isPrestige then Color3.fromRGB(24, 16, 10) else Color3.new(1, 1, 1)
	end

	local function refreshShopUI()
		shopCoins.Text = string.format("Coins: %d | Smelt: %dx | Glass Sell: %.2fx", playerStats.coins, playerStats.robuxSmeltMult, playerStats.coinMult * playerStats.glassSellBonus)
		local pCost = SaharaConfig.GetPrestigeCost(playerStats.prestige)
		local curMult = 1 + playerStats.prestige * SaharaConfig.PRESTIGE_BONUS_PER_LEVEL
		local nextMult = 1 + (playerStats.prestige + 1) * SaharaConfig.PRESTIGE_BONUS_PER_LEVEL
		prestigeHeader.Text = string.format("SANDSTORM PRESTIGE [P%d]", playerStats.prestige)
		prestigeDesc.Text = string.format(
			"Resets Coins & Upgrades for permanent scaling!\nCash: %.1fx -> %.1fx | Smelt: +25%%/P | Scoop: +20%%/P\nKeeps all Relics, Relic Slots & Robux Passes.\nCost: %d Coins",
			curMult,
			nextMult,
			pCost
		)
		local canPrestige = playerStats.coins >= pCost
		triggerPrestigeBtn.Text = if canPrestige
			then string.format("PRESTIGE NOW (%d Coins)", pCost)
			else string.format("NEED %d COINS", pCost)
		triggerPrestigeBtn.BackgroundColor3 = if canPrestige
			then Color3.fromRGB(240, 140, 48)
			else Color3.fromRGB(92, 86, 78)
		for _, upass in ipairs(MonetizationConfig.UTILITY_PASSES) do
			local ref = passBtnRefs[upass.id]
			if ref then
				local isOwned = if upass.id == "sun_umbrella"
					then playerStats.hasUmbrella
					elseif upass.id == "vip_pass" then playerStats.isVip
					elseif upass.id == "relic_slot_5" then playerStats.robuxRelicSlots >= 1
					elseif upass.id == "relic_slot_6" then playerStats.robuxRelicSlots >= 2
					else false
				if isOwned then
					ref.btn.Text = "OWNED"
					ref.btn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
				else
					ref.btn.Text = string.format("%d R$", upass.priceRobux)
					ref.btn.BackgroundColor3 = Color3.fromRGB(245, 152, 54)
				end
			end
		end
		for _, boost in ipairs(MonetizationConfig.ROBUX_BOOSTS) do
			local bBtn = boostBtnRefs[boost.id]
			if bBtn then
				local cur = if boost.id == "luck_boost" then playerStats.robuxLuckLevel else playerStats.robuxGlassPriceLevel
				if cur >= boost.maxLevel then
					bBtn.Text = string.format("MAX (Lv.%d/%d)", cur, boost.maxLevel)
					bBtn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
				else
					bBtn.Text = string.format("%d R$ (Lv.%d/%d)", boost.priceRobux, cur, boost.maxLevel)
					bBtn.BackgroundColor3 = Color3.fromRGB(165, 110, 245)
				end
			end
		end
		for _, pass in ipairs(MonetizationConfig.SMELT_PASSES) do
			local ref = passBtnRefs[pass.id]
			if ref then
				if playerStats.robuxSmeltMult >= pass.mult then
					ref.btn.Text = "OWNED"
					ref.btn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
				else
					ref.btn.Text = string.format("%d R$", pass.priceRobux)
					ref.btn.BackgroundColor3 = Color3.fromRGB(245, 152, 54)
				end
			end
		end
		for _, key in ipairs(UpgradeConfig.ORDER) do
			local def = UpgradeConfig.STATS[key]
			local lvl = playerStats.upgrades[key] or 1
			local cur = def.levels[lvl]
			local nxt = def.levels[lvl + 1]
			local refs = upgradeRowRefs[key]
			if nxt then
				local curDisp = if cur.label then string.format("%s (%s)", cur.label, tostring(cur.value)) else tostring(cur.value)
				local nxtDisp = if nxt.label then string.format("%s (%s)", nxt.label, tostring(nxt.value)) else tostring(nxt.value)
				refs.info.Text = string.format(
					"Lv.%d: %s -> %s %s",
					lvl,
					curDisp,
					nxtDisp,
					def.unit
				)
				refs.btn.Text = string.format("BUY (%d)", nxt.cost)
				local canAfford = playerStats.coins >= nxt.cost
				refs.btn.Active = canAfford
				refs.btn.BackgroundColor3 = if canAfford
					then Color3.fromRGB(56, 214, 130)
					else Color3.fromRGB(92, 86, 78)
			else
				refs.info.Text = string.format("MAX Lv.%d (%s %s)", lvl, tostring(cur.value), def.unit)
				refs.btn.Text = "MAXED"
				refs.btn.Active = false
				refs.btn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
			end
		end
		for _, tool in ipairs(UpgradeConfig.TOOLS) do
			local ref = toolRowRefs[tool.id]
			if ref then
				local lvl = playerStats.toolLevels[tool.id] or 0
				local isOwned = lvl >= 1
				local isEq = playerStats.equippedToolId == tool.id
				local cost = UpgradeConfig.GetToolUpgradeCost(tool.id, lvl)
				if isOwned then
					ref.title.Text = string.format("%s (Lv.%d/%d)", tool.name, lvl, UpgradeConfig.MAX_TOOL_LEVEL)
					local curG = UpgradeConfig.GetToolGrains(tool.id, lvl)
					local curCd = UpgradeConfig.GetToolCooldown(tool.id, lvl)
					if cost then
						local nxtG = UpgradeConfig.GetToolGrains(tool.id, lvl + 1)
						local nxtCd = UpgradeConfig.GetToolCooldown(tool.id, lvl + 1)
						ref.info.Text = string.format("%d->%d grains | %.2fs->%.2fs cd", curG, nxtG, curCd, nxtCd)
						ref.upgBtn.Text = string.format("UPG %dc", cost)
						local canAfford = playerStats.coins >= cost
						ref.upgBtn.BackgroundColor3 = if canAfford then Color3.fromRGB(56, 214, 130) else Color3.fromRGB(92, 86, 78)
					else
						ref.info.Text = string.format("MAX: %d grains/dig | %.2fs cd", curG, curCd)
						ref.upgBtn.Text = "MAX"
						ref.upgBtn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
					end
					ref.equipBtn.Visible = true
					ref.equipBtn.Text = if isEq then "EQUIPPED" else "EQUIP"
					ref.equipBtn.BackgroundColor3 = if isEq then Color3.fromRGB(165, 110, 245) else Color3.fromRGB(78, 180, 210)
				else
					ref.title.Text = string.format("%s (LOCKED)", tool.name)
					ref.info.Text = string.format("%d grains/dig | %.2fs cd", tool.baseGrains, tool.baseCooldown)
					ref.equipBtn.Visible = false
					local buyCost = cost or tool.unlockCost
					ref.upgBtn.Text = string.format("BUY %dc", buyCost)
					local canAfford = playerStats.coins >= buyCost
					ref.upgBtn.BackgroundColor3 = if canAfford then Color3.fromRGB(245, 198, 92) else Color3.fromRGB(92, 86, 78)
				end
			end
		end
	end

	local function renderConveyorPanels()
		local saharaMap = Workspace:FindFirstChild("SaharaMap")
		local basecamp = if saharaMap then saharaMap:FindFirstChild("Basecamp") else nil
		local stand = if basecamp then basecamp:FindFirstChild("ShopStand") else nil
		local conveyor = if stand then stand:FindFirstChild("ConveyorBelt") else nil
		if not conveyor then
			return
		end

		local visuals = conveyor:FindFirstChild("ClientPanelVisuals") :: Folder?
		if not visuals then
			local newFolder = Instance.new("Folder")
			newFolder.Name = "ClientPanelVisuals"
			newFolder.Parent = conveyor
			visuals = newFolder
		end
		(visuals :: Folder):ClearAllChildren()

		for i, panel in ipairs(playerStats.conveyorPanels) do
			local slot = conveyor:FindFirstChild("ConveyorSlot_" .. tostring(i)) :: BasePart?
			if not slot then
				continue
			end
			local tier = GlassConfig.GetTierById(panel.tierId or "Shard")
			local rarity = GlassConfig.GetRarityById(panel.rarityId or "Common")
			local part = Instance.new("Part")
			part.Name = "Panel_" .. tostring(i)
			part.Size = tier.size
			part.Position = slot.Position + Vector3.new(0, tier.size.Y * 0.5 + 0.1, 0)
			part.Color = rarity.color
			part.Material = Enum.Material.Glass
			part.Transparency = 0.25
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.Parent = visuals

			if rarity.id ~= "Common" and rarity.id ~= "Uncommon" then
				local glow = Instance.new("PointLight")
				glow.Color = rarity.color
				glow.Brightness = 2
				glow.Range = 8
				glow.Parent = part
			end

			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(140, 42)
			bb.StudsOffset = Vector3.new(0, 1.5, 0)
			bb.MaxDistance = 45
			bb.Parent = part

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundColor3 = Color3.fromRGB(20, 18, 16)
			lbl.BackgroundTransparency = 0.25
			lbl.Font = Enum.Font.GothamBold
			lbl.Text = string.format("%s %s\n(%d) %dc", rarity.name, tier.name, panel.sand or 1, panel.value or 1)
			lbl.TextColor3 = rarity.color
			lbl.TextScaled = true
			lbl.Parent = bb
		end
	end

	local function refreshRelicsUI()
		local equippedSet: { [string]: boolean } = {}
		for _, id in ipairs(playerStats.equippedRelics) do
			equippedSet[id] = true
		end
		relicSlotsLabel.Text = string.format("Equipped: %d / %d Slots (Coin Slots: %d/3 | VIP Slots: %d/2)", #playerStats.equippedRelics, playerStats.maxRelicSlots, playerStats.coinRelicSlots, playerStats.robuxRelicSlots)

		local nextCost = RelicConfig.COIN_SLOT_COSTS[playerStats.coinRelicSlots + 1]
		if nextCost then
			buyCoinSlotBtn.Text = string.format("+1 SLOT (%dc)", nextCost)
			buyCoinSlotBtn.BackgroundColor3 = if playerStats.coins >= nextCost then Color3.fromRGB(56, 214, 130) else Color3.fromRGB(92, 86, 78)
		else
			buyCoinSlotBtn.Text = "COIN SLOTS MAX"
			buyCoinSlotBtn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
		end
		if playerStats.robuxRelicSlots >= 1 then
			buyVipSlot5Btn.Text = "SLOT #5 OWNED"
			buyVipSlot5Btn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
		end
		if playerStats.robuxRelicSlots >= 2 then
			buyVipSlot6Btn.Text = "SLOT #6 OWNED"
			buyVipSlot6Btn.BackgroundColor3 = Color3.fromRGB(92, 86, 78)
		end

		local foundCount = 0
		for _, relic in ipairs(RelicConfig.RELICS) do
			local isFound = playerStats.discoveredRelics[relic.id] == true
			local isEq = equippedSet[relic.id] == true
			local ref = relicCardRefs[relic.id]
			if ref then
				if isFound then
					foundCount += 1
					ref.title.Text = relic.name
					ref.title.TextColor3 = relic.color
					ref.sub.Text = string.format("%s\n%s", relic.rarity, relic.bonusDesc)
					ref.sub.TextColor3 = Color3.fromRGB(220, 220, 220)
					ref.frame.BackgroundColor3 = if isEq then Color3.fromRGB(56, 42, 74) else Color3.fromRGB(46, 38, 52)
					ref.btn.Text = if isEq then "EQUIPPED" else "EQUIP"
					ref.btn.BackgroundColor3 = if isEq then Color3.fromRGB(165, 110, 245) else Color3.fromRGB(56, 214, 130)
				else
					ref.title.Text = "???"
					ref.title.TextColor3 = Color3.fromRGB(140, 130, 120)
					ref.sub.Text = relic.rarity
					ref.sub.TextColor3 = Color3.fromRGB(120, 110, 100)
					ref.frame.BackgroundColor3 = Color3.fromRGB(34, 28, 24)
					ref.btn.Text = "LOCKED"
					ref.btn.BackgroundColor3 = Color3.fromRGB(68, 60, 52)
				end
			end
		end
		openRelicsBtn.Text = string.format("RELICS (%d/%d)", foundCount, #RelicConfig.RELICS)
	end

	local function refreshHudUI()
		coinsLabel.Text = string.format("Coins: %d", playerStats.coins)
		glassLabel.Text = string.format("Panels: %d", #playerStats.carriedPanels)
		if playerStats.friendBonusPct > 0 then
			powerLabel.Text = string.format("Power: %d | +%d%% Friend", playerStats.effectiveScoopPower, playerStats.friendBonusPct)
		else
			powerLabel.Text = string.format("Power: %d/dig", playerStats.effectiveScoopPower)
		end
		local maxCarry = playerStats.effectiveMaxCarry
		if playerStats.carriedGrains >= maxCarry then
			holdingLabel.Text = string.format("%s FULL (SLOW!) (%d / %d) — GO TO FURNACE!", string.upper(playerStats.containerName), playerStats.carriedGrains, maxCarry)
			holdingLabel.TextColor3 = Color3.fromRGB(255, 118, 92)
			scoopBtn.Text = "HANDS FULL!"
		else
			holdingLabel.Text = string.format("%s: %d / %d grains", playerStats.containerName, playerStats.carriedGrains, maxCarry)
			holdingLabel.TextColor3 = Color3.fromRGB(255, 220, 128)
			scoopBtn.Text = "[E] SCOOP"
		end

		local convCount = #playerStats.conveyorPanels
		if playerStats.conveyorFull then
			furnaceStatusLabel.Text = string.format("CONVEYOR FULL (%d/%d) — COLLECT GLASS [E]!", convCount, GlassConfig.MAX_CONVEYOR_PANELS)
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(255, 98, 92)
		elseif playerStats.activeSmelt then
			local tier = GlassConfig.GetTierById(playerStats.activeSmelt.tierId)
			furnaceStatusLabel.Text = string.format(
				"Melting %s: %.1fs | Queue: %d | Belt: %d/%d",
				tier.name,
				playerStats.activeSmelt.remaining,
				playerStats.smeltQueueCount,
				convCount,
				GlassConfig.MAX_CONVEYOR_PANELS
			)
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(255, 178, 96)
		elseif convCount > 0 then
			furnaceStatusLabel.Text = string.format("Belt: %d/%d Panels Ready [E] | Queue: %d", convCount, GlassConfig.MAX_CONVEYOR_PANELS, playerStats.smeltQueueCount)
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(115, 232, 255)
		else
			furnaceStatusLabel.Text = "Furnace: Idle (Deposit sand with [E])"
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(190, 178, 158)
		end

		renderConveyorPanels()
		refreshRelicsUI()
		refreshGarageUI()

		if playerStats.hasUmbrella then
			heatLabel.Text = "UMBRELLA PROTECTED (0% Heat)"
			heatLabel.TextColor3 = Color3.fromRGB(145, 255, 178)
			heatVignette.Visible = false
			waterBtn.Visible = false
		else
			local hPct = math.round(playerStats.heat)
			if playerStats.inShade then
				heatLabel.Text = string.format("IN SHADE — Cooling (%d%% Heat)", hPct)
				heatLabel.TextColor3 = Color3.fromRGB(115, 232, 255)
			elseif hPct >= 70 then
				heatLabel.Text = string.format("SUNSTROKE DANGER: %d%% — FIND SHADE OR DRINK [F]!", hPct)
				heatLabel.TextColor3 = Color3.fromRGB(255, 86, 72)
			else
				heatLabel.Text = string.format("SUN HEAT: %d%% (Return to Basecamp Shade)", hPct)
				heatLabel.TextColor3 = Color3.fromRGB(255, 198, 92)
			end
			heatVignette.Visible = hPct >= 65
			heatVignette.BackgroundTransparency = math.clamp(1 - ((hPct - 65) / 35) * 0.48, 0.52, 1)
			waterBtn.Visible = playerStats.maxWaterSips > 0
			waterBtn.Text = string.format("[F] WATER (%d/%d)", playerStats.waterSips, playerStats.maxWaterSips)
		end

		local pCost = SaharaConfig.GetPrestigeCost(playerStats.prestige)
		prestigeReadyBtn.Visible = playerStats.coins >= pCost

		if activeEventName ~= "" then
			local rem = math.max(0, math.ceil(activeEventEndTime - os.clock()))
			if rem > 0 then
				eventBanner.Text = string.format("EVENT: %s (%ds)", activeEventName, rem)
				eventBanner.Visible = true
			else
				activeEventName = ""
				eventBanner.Visible = false
			end
		end

		if shopModal.Visible then
			refreshShopUI()
		end
	end

	-- Smooth Terrain target tracking
	local function setTargetTerrain(hitPos: Vector3?, mat: Enum.Material?)
		if hitPos and (mat == Enum.Material.Sand or mat == Enum.Material.Sandstone) then
			digMarker.CFrame = CFrame.new(hitPos + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.rad(90))
			if digMarker.Parent ~= Workspace then
				digMarker.Parent = Workspace
			end
			local isProtected = (mat == Enum.Material.Sandstone)
			digMarker.Color = if isProtected then Color3.fromRGB(160, 150, 130) else Color3.fromRGB(255, 215, 80)
			sandHpBar.Adornee = digMarker
			sandHpBar.Enabled = true
			if isProtected then
				hpText.Text = "Protected Basecamp"
				hpBarFill.Size = UDim2.fromScale(1, 1)
				hpBarFill.BackgroundColor3 = Color3.fromRGB(160, 150, 130)
			else
				hpText.Text = string.format("Sahara Sand (%d/scoop)", playerStats.effectiveScoopPower)
				hpBarFill.Size = UDim2.fromScale(1, 1)
				hpBarFill.BackgroundColor3 = Color3.fromRGB(255, 200, 74)
			end
			scoopBtn.Visible = (not shopModal.Visible) and (not isProtected)
		else
			digMarker.Parent = nil
			sandHpBar.Adornee = nil
			sandHpBar.Enabled = false
			scoopBtn.Visible = false
		end
	end

	local function spawnFlyingGrains(hitPos: Vector3)
		-- 1) Fine sand dust burst at impact point
		local anchor = Instance.new("Part")
		anchor.Size = Vector3.new(0.5, 0.5, 0.5)
		anchor.Position = hitPos + Vector3.new(0, 0.25, 0)
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Parent = Workspace

		local puff = Instance.new("ParticleEmitter")
		puff.Color = ColorSequence.new(Color3.fromRGB(238, 202, 124))
		puff.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
		puff.Lifetime = NumberRange.new(0.2, 0.4)
		puff.Speed = NumberRange.new(5, 11)
		puff.SpreadAngle = Vector2.new(55, 55)
		puff.EmissionDirection = Enum.NormalId.Top
		puff.Enabled = false
		puff.Parent = anchor
		puff:Emit(10)
		task.delay(0.55, function()
			if anchor.Parent then
				anchor:Destroy()
			end
		end)

		-- 2) Micro-grains arcing from the sand surface into the player's tool/hand
		local char = localPlayer.Character
		local targetPart = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart? else nil
		if not targetPart then
			return
		end
		local grainCount = 12
		for _ = 1, grainCount do
			local g = Instance.new("Part")
			local s = 0.16 + math.random() * 0.12
			g.Size = Vector3.new(s, s, s)
			g.Color = Color3.fromRGB(234 + math.random(-10, 12), 198 + math.random(-10, 10), 120 + math.random(-10, 10))
			g.Material = Enum.Material.Sand
			g.Anchored = true
			g.CanCollide = false
			g.CanQuery = false
			local startPos = hitPos + Vector3.new((math.random() - 0.5) * 2.2, 0.15, (math.random() - 0.5) * 2.2)
			g.Position = startPos
			g.Parent = Workspace
			task.spawn(function()
				local steps = 10
				for step = 1, steps do
					task.wait(0.024)
					if not g.Parent or not targetPart.Parent then
						break
					end
					local t = step / steps
					local arcY = math.sin(t * math.pi) * 2.2
					local dest = targetPart.Position
					g.Position = startPos:Lerp(dest, t) + Vector3.new(0, arcY, 0)
					g.Transparency = t * 0.5
				end
				if g.Parent then
					g:Destroy()
				end
			end)
		end
	end

	local function findFrontSandTarget(): (Vector3?, Enum.Material?)
		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp then
			return nil, nil
		end

		local look = hrp.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		if forward.Magnitude < 0.01 then
			forward = Vector3.new(0, 0, -1)
		else
			forward = forward.Unit
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { Workspace.Terrain }

		-- 1) Forward-and-slightly-down ray from character chest
		local origin = hrp.Position + Vector3.new(0, 0.5, 0)
		local dir = forward * SaharaConfig.PLAYER_REACH_STUDS + Vector3.new(0, -4.5, 0)
		local result = Workspace:Raycast(origin, dir, params)
		if result and (result.Material == Enum.Material.Sand or result.Material == Enum.Material.Sandstone) then
			return result.Position, result.Material
		end

		-- 2) Fallback: downward ray right in front of the player
		local probeOrigin = hrp.Position + forward * 5 + Vector3.new(0, 5, 0)
		local downResult = Workspace:Raycast(probeOrigin, Vector3.new(0, -16, 0), params)
		if downResult and (downResult.Material == Enum.Material.Sand or downResult.Material == Enum.Material.Sandstone) then
			return downResult.Position, downResult.Material
		end
		return nil, nil
	end

	-- UI Interactions
	closeShopBtn.Activated:Connect(function()
		shopModal.Visible = false
	end)

	upgradesTabBtn.Activated:Connect(function()
		setShopTab("upgrades")
	end)

	toolsTabBtn.Activated:Connect(function()
		setShopTab("tools")
	end)

	storeTabBtn.Activated:Connect(function()
		setShopTab("store")
	end)

	prestigeTabBtn.Activated:Connect(function()
		setShopTab("prestige")
	end)

	openStoreBtn.Activated:Connect(function()
		if inSahara then
			relicsModal.Visible = false
			refreshShopUI()
			setShopTab("store")
			shopModal.Visible = true
		end
	end)

	openRelicsBtn.Activated:Connect(function()
		if inSahara then
			shopModal.Visible = false
			refreshRelicsUI()
			relicsModal.Visible = not relicsModal.Visible
		end
	end)

	prestigeReadyBtn.Activated:Connect(function()
		if inSahara then
			relicsModal.Visible = false
			refreshShopUI()
			setShopTab("prestige")
			shopModal.Visible = true
		end
	end)

	openGarageBtn.Activated:Connect(function()
		if inSahara then
			shopModal.Visible = false
			relicsModal.Visible = false
			refreshGarageUI()
			garageModal.Visible = not garageModal.Visible
		end
	end)

	closeGarageBtn.Activated:Connect(function()
		garageModal.Visible = false
	end)

	toggleVehicleBtn.Activated:Connect(function()
		if inSahara then
			remotes.ToggleVehicle:FireServer(nil)
		end
	end)

	remotes.OpenGarage.OnClientEvent:Connect(function()
		if inSahara then
			shopModal.Visible = false
			relicsModal.Visible = false
			refreshGarageUI()
			garageModal.Visible = true
		end
	end)

	closeRelicsBtn.Activated:Connect(function()
		relicsModal.Visible = false
	end)

	escHintBtn.Activated:Connect(function()
		if inSahara then
			returnBar.Visible = not returnBar.Visible
		end
	end)

	stayBtn.Activated:Connect(function()
		returnBar.Visible = false
	end)

	returnBtn.Activated:Connect(function()
		returnBar.Visible = false
		shopModal.Visible = false
		remotes.ReturnToLobby:FireServer()
	end)

	GuiService.MenuOpened:Connect(function()
		if inSahara then
			returnBar.Visible = true
		end
	end)

	-- Input listeners ([E] key + mobile scoop button)
	scoopBtn.MouseButton1Down:Connect(function()
		if inSahara and not shopModal.Visible then
			isHolding = true
		end
	end)
	scoopBtn.MouseButton1Up:Connect(function()
		isHolding = false
	end)

	waterBtn.Activated:Connect(function()
		if inSahara then
			remotes.DrinkWater:FireServer()
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed or not inSahara then
			return
		end
		if input.KeyCode == Enum.KeyCode.E then
			isHolding = true
		elseif input.KeyCode == Enum.KeyCode.F then
			remotes.DrinkWater:FireServer()
		elseif input.KeyCode == Enum.KeyCode.V then
			remotes.ToggleVehicle:FireServer(nil)
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.E or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isHolding = false
		end
	end)

	-- Remote listeners
	local toastSerial = 0
	remotes.NotifyToast.OnClientEvent:Connect(function(msg: string)
		toastSerial += 1
		local mySerial = toastSerial
		toastLabel.Text = msg
		toastLabel.Visible = true
		task.delay(3.5, function()
			if toastSerial == mySerial then
				toastLabel.Visible = false
			end
		end)
	end)

	remotes.RelicFound.OnClientEvent:Connect(function(payload: { [string]: any })
		lastFoundRelicId = payload.id or ""
		rfpName.Text = string.format("%s (%s)", payload.name or "Relic", payload.rarity or "Common")
		rfpName.TextColor3 = payload.color or Color3.fromRGB(255, 224, 110)
		rfpDetails.Text = string.format("Reward: +%d Coins\nAccessory Buff: %s", payload.reward or 0, payload.bonusDesc or "")
		relicFoundPopup.Visible = true
		playSfx("rbxassetid://131323304", 0.5, 1.2)
	end)

	remotes.SandstormVFX.OnClientEvent:Connect(function()
		sandstormOverlay.Visible = true
		sandstormOverlay.BackgroundTransparency = 0.25
		task.spawn(function()
			for i = 1, 20 do
				task.wait(0.06)
				sandstormOverlay.BackgroundTransparency = 0.25 + (i / 20) * 0.75
			end
			sandstormOverlay.Visible = false
		end)
	end)

	remotes.OpenShop.OnClientEvent:Connect(function()
		if not inSahara then
			return
		end
		refreshShopUI()
		setShopTab("upgrades")
		shopModal.Visible = true
	end)

	local prevCoins = 0
	remotes.PlayerStatsUpdated.OnClientEvent:Connect(function(payload: { [string]: any })
		local newCoins = payload.coins or 0
		if inSahara and newCoins > prevCoins then
			spawnCoinPopup(newCoins - prevCoins)
			playSfx("rbxassetid://131323304", 0.4, 1.05)
		end
		prevCoins = newCoins
		playerStats.coins = newCoins
		playerStats.carriedGrains = payload.carriedGrains or 0
		playerStats.carriedPanels = payload.carriedPanels or {}
		playerStats.conveyorPanels = payload.conveyorPanels or {}
		playerStats.smeltQueueCount = payload.smeltQueueCount or 0
		playerStats.activeSmelt = payload.activeSmelt
		playerStats.conveyorFull = payload.conveyorFull == true
		playerStats.robuxSmeltMult = payload.robuxSmeltMult or 1
		playerStats.prestige = payload.prestige or 0
		playerStats.friendBonusPct = payload.friendBonusPct or 0
		playerStats.coinMult = payload.coinMult or 1
		playerStats.heat = payload.heat or 0
		playerStats.waterSips = payload.waterSips or 0
		playerStats.maxWaterSips = payload.maxWaterSips or 0
		playerStats.inShade = payload.inShade == true
		playerStats.hasUmbrella = payload.hasUmbrella == true
		playerStats.discoveredRelics = payload.discoveredRelics or playerStats.discoveredRelics
		playerStats.equippedRelics = payload.equippedRelics or playerStats.equippedRelics
		playerStats.coinRelicSlots = payload.coinRelicSlots or 0
		playerStats.robuxRelicSlots = payload.robuxRelicSlots or 0
		playerStats.maxRelicSlots = payload.maxRelicSlots or 1
		playerStats.effectiveMaxCarry = payload.effectiveMaxCarry or getStatValue("MaxCarry")
		playerStats.effectiveScoopPower = payload.effectiveScoopPower or 1
		playerStats.effectiveCooldown = payload.effectiveCooldown or 0.55
		playerStats.glassSellBonus = payload.glassSellBonus or 1
		playerStats.equippedToolId = payload.equippedToolId or playerStats.equippedToolId
		playerStats.toolLevels = payload.toolLevels or playerStats.toolLevels
		playerStats.ownedVehicles = payload.ownedVehicles or playerStats.ownedVehicles
		playerStats.equippedVehicleId = payload.equippedVehicleId
		playerStats.inVehicle = payload.inVehicle == true
		playerStats.isVip = payload.isVip == true
		playerStats.robuxLuckLevel = payload.robuxLuckLevel or 0
		playerStats.robuxGlassPriceLevel = payload.robuxGlassPriceLevel or 0
		playerStats.toolName = payload.toolName or playerStats.toolName
		playerStats.containerName = payload.containerName or playerStats.containerName
		playerStats.totalGrains = payload.totalGrains or 0
		playerStats.upgrades = payload.upgrades or playerStats.upgrades
		inSahara = payload.inSahara == true
		screenGui.Enabled = inSahara
		if not inSahara then
			isHolding = false
			shopModal.Visible = false
			relicsModal.Visible = false
			garageModal.Visible = false
			returnBar.Visible = false
			setTargetTerrain(nil, nil)
		else
			refreshHudUI()
		end
	end)

	local activeEventName = ""
	local activeEventEndTime = 0
	remotes.GlobalEventUpdated.OnClientEvent:Connect(function(payload: { [string]: any }?)
		if payload and typeof(payload.name) == "string" then
			activeEventName = payload.name
			activeEventEndTime = os.clock() + (payload.remaining or 90)
			eventBanner.Visible = true
		else
			activeEventName = ""
			eventBanner.Visible = false
		end
	end)

	remotes.SaharaProgressUpdated.OnClientEvent:Connect(function(payload: { [string]: any })
		local pct = payload.percent or 0
		progressLabel.Text = string.format("SAHARA CLEANED: %.2f%%", pct)
		barFill.Size = UDim2.fromScale(math.clamp(pct / 100, 0, 1), 1)
	end)

	remotes.SandSlideVFX.OnClientEvent:Connect(function(fromPos: Vector3, _toPos: Vector3)
		if not inSahara then
			return
		end
		local anchor = Instance.new("Part")
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.Position = fromPos
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.Transparency = 1
		anchor.Parent = Workspace

		local puff = Instance.new("ParticleEmitter")
		puff.Color = ColorSequence.new(Color3.fromRGB(235, 200, 118))
		puff.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		})
		puff.Lifetime = NumberRange.new(0.3, 0.55)
		puff.Speed = NumberRange.new(4, 9)
		puff.Acceleration = Vector3.new(0, -28, 0)
		puff.SpreadAngle = Vector2.new(35, 35)
		puff.Enabled = false
		puff.Parent = anchor
		puff:Emit(6)

		task.delay(0.7, function()
			if anchor.Parent then
				anchor:Destroy()
			end
		end)
	end)

	-- Frame loop: update Sand HP Bar hover + hold-to-dig + auto-close shop when walking away
	RunService.RenderStepped:Connect(function()
		if not inSahara then
			return
		end

		local pCost = SaharaConfig.GetPrestigeCost(playerStats.prestige)
		prestigeReadyBtn.Visible = playerStats.coins >= pCost

		if activeEventName ~= "" then
			local rem = math.max(0, math.ceil(activeEventEndTime - os.clock()))
			if rem > 0 then
				eventBanner.Text = string.format("EVENT: %s (%ds)", activeEventName, rem)
				eventBanner.Visible = true
			else
				activeEventName = ""
				eventBanner.Visible = false
			end
		end

		if shopModal.Visible then
			local char = localPlayer.Character
			local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if not hrp or (hrp.Position - SaharaConfig.SHOP_STAND_POS).Magnitude > 45 then
				shopModal.Visible = false
			end
		end

		local hitPos, hitMat = findFrontSandTarget()
		setTargetTerrain(hitPos, hitMat)

		local now = os.clock()
		local cooldown = playerStats.effectiveCooldown
		local elapsed = now - lastLocalScoop
		local cdProgress = math.clamp(elapsed / math.max(0.01, cooldown), 0, 1)
		scoopCooldownBar.Size = UDim2.new(cdProgress, 0, 0, 6)
		scoopCooldownBar.BackgroundColor3 = if cdProgress >= 1
			then Color3.fromRGB(56, 214, 130)
			else Color3.fromRGB(235, 118, 66)

		cdHudFill.Size = UDim2.fromScale(cdProgress, 1)
		if cdProgress >= 1 then
			cdHudFill.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
			cdHudLabel.Text = string.format("SCOOP READY [E] (%s)", playerStats.toolName)
		else
			cdHudFill.BackgroundColor3 = Color3.fromRGB(235, 128, 56)
			cdHudLabel.Text = string.format("NEXT SCOOP: %.2fs", math.max(0, cooldown - elapsed))
		end

		if isHolding and hitPos and hitMat == Enum.Material.Sand and not shopModal.Visible then
			if playerStats.carriedGrains < playerStats.effectiveMaxCarry and now - lastLocalScoop >= cooldown then
				lastLocalScoop = now
				spawnFlyingGrains(hitPos)
				playSfx("rbxassetid://12222200", 0.22, 0.9 + math.random() * 0.25)
				remotes.ScoopSand:FireServer(hitPos)
			end
		end
	end)
end

return SaharaController
