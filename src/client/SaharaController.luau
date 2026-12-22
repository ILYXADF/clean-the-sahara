--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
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
	local activeEventName = ""
	local activeEventEndTime = 0
	local shopOpenedFromWorld = false
	local lastConveyorSig = ""
	local currentSectorName = "Basecamp Plaza"
	local currentSectorPct = 0

	local function formatNum(n: number): string
		local absN = math.abs(n)
		if absN >= 1_000_000_000 then
			return string.format("%.2fB", n / 1_000_000_000)
		elseif absN >= 1_000_000 then
			return string.format("%.2fM", n / 1_000_000)
		elseif absN >= 10_000 then
			return string.format("%.1fK", n / 1_000)
		end
		return tostring(math.floor(n + 0.5))
	end

	local function animateModalOpen(frame: Frame)
		local scale = frame:FindFirstChild("ModalPopScale") :: UIScale?
		if not scale then
			local s = Instance.new("UIScale")
			s.Name = "ModalPopScale"
			s.Parent = frame
			scale = s
		end
		(scale :: UIScale).Scale = 0.86
		frame.Visible = true
		TweenService:Create(scale :: UIScale, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	end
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
		toolArchetype = "hand",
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

	local sfxPool: { Sound } = {}
	local sfxPoolIdx = 1
	for i = 1, 6 do
		local s = Instance.new("Sound")
		s.Name = "SfxPool_" .. tostring(i)
		s.Parent = screenGui
		sfxPool[i] = s
	end

	local function playSfx(soundId: string, volume: number, pitch: number?)
		local s = sfxPool[sfxPoolIdx]
		sfxPoolIdx = (sfxPoolIdx % #sfxPool) + 1
		s.SoundId = soundId
		s.Volume = volume
		s.PlaybackSpeed = pitch or 1
		s.TimePosition = 0
		s:Play()
	end

	local function spawnCoinPopup(amount: number)
		local popup = Instance.new("TextLabel")
		popup.Size = UDim2.fromOffset(200, 30)
		popup.Position = UDim2.new(0.5, math.random(-70, 70), 0, 136)
		popup.AnchorPoint = Vector2.new(0.5, 0)
		popup.BackgroundTransparency = 1
		popup.Font = Enum.Font.GothamBlack
		popup.Text = string.format("+%s Coins!", formatNum(amount))
		popup.TextColor3 = Color3.fromRGB(115, 255, 160)
		popup.TextStrokeTransparency = 0.2
		popup.TextScaled = true
		popup.ZIndex = 25
		popup.Parent = screenGui
		local tw = TweenService:Create(popup, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = popup.Position - UDim2.fromOffset(0, 46),
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		tw:Play()
		tw.Completed:Connect(function()
			if popup.Parent then
				popup:Destroy()
			end
		end)
	end

	-- Top-center Compact Progress & Stats HUD
	local hudFrame = Instance.new("Frame")
	hudFrame.Name = "HudFrame"
	hudFrame.Size = UDim2.fromOffset(436, 118)
	hudFrame.Position = UDim2.new(0.5, 0, 0, 10)
	hudFrame.AnchorPoint = Vector2.new(0.5, 0)
	hudFrame.BackgroundColor3 = Color3.fromRGB(22, 19, 16)
	hudFrame.BackgroundTransparency = 0.14
	hudFrame.Parent = screenGui

	local hudCorner = Instance.new("UICorner")
	hudCorner.CornerRadius = UDim.new(0, 12)
	hudCorner.Parent = hudFrame

	local hudStroke = Instance.new("UIStroke")
	hudStroke.Color = Color3.fromRGB(240, 194, 96)
	hudStroke.Thickness = 1.5
	hudStroke.Transparency = 0.25
	hudStroke.Parent = hudFrame

	-- Row 1: Global Progress (left) + Current Sector (right)
	local progressLabel = Instance.new("TextLabel")
	progressLabel.Size = UDim2.new(0.48, -12, 0, 20)
	progressLabel.Position = UDim2.fromOffset(12, 7)
	progressLabel.BackgroundTransparency = 1
	progressLabel.Font = Enum.Font.GothamBlack
	progressLabel.Text = "SAHARA: 0.00%"
	progressLabel.TextColor3 = Color3.fromRGB(255, 228, 145)
	progressLabel.TextXAlignment = Enum.TextXAlignment.Left
	progressLabel.TextScaled = true
	progressLabel.Parent = hudFrame

	local sectorLabel = Instance.new("TextLabel")
	sectorLabel.Size = UDim2.new(0.52, -12, 0, 18)
	sectorLabel.Position = UDim2.new(0.48, 0, 0, 8)
	sectorLabel.BackgroundTransparency = 1
	sectorLabel.Font = Enum.Font.GothamBold
	sectorLabel.Text = "Basecamp Plaza (0.0%)"
	sectorLabel.TextColor3 = Color3.fromRGB(205, 190, 152)
	sectorLabel.TextXAlignment = Enum.TextXAlignment.Right
	sectorLabel.TextScaled = true
	sectorLabel.Parent = hudFrame

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, -24, 0, 7)
	barBg.Position = UDim2.fromOffset(12, 30)
	barBg.BackgroundColor3 = Color3.fromRGB(50, 43, 36)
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

	-- Row 2: 3 Clean Stat Pills (Coins | Sand Carry | Glass Panels)
	local function makeStatPill(xScale: number, widthScale: number, textColor: Color3, defaultText: string): TextLabel
		local pill = Instance.new("Frame")
		pill.Size = UDim2.new(widthScale, -6, 0, 30)
		pill.Position = UDim2.new(xScale, 3, 0, 44)
		pill.BackgroundColor3 = Color3.fromRGB(34, 29, 24)
		pill.BackgroundTransparency = 0.2
		pill.Parent = hudFrame
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -10, 1, -6)
		lbl.Position = UDim2.fromOffset(5, 3)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = defaultText
		lbl.TextColor3 = textColor
		lbl.TextScaled = true
		lbl.Parent = pill
		return lbl
	end

	local coinsLabel = makeStatPill(0.02, 0.30, Color3.fromRGB(128, 242, 168), "Coins: 0")
	local holdingLabel = makeStatPill(0.32, 0.42, Color3.fromRGB(255, 220, 128), "Sand: 0 / 12")
	local glassLabel = makeStatPill(0.74, 0.24, Color3.fromRGB(115, 232, 255), "Glass: 0")

	-- Row 3: Compact 2-Column Status Strip (Furnace | Heat)
	local furnaceStatusLabel = Instance.new("TextLabel")
	furnaceStatusLabel.Size = UDim2.new(0.54, -14, 0, 22)
	furnaceStatusLabel.Position = UDim2.fromOffset(12, 84)
	furnaceStatusLabel.BackgroundTransparency = 1
	furnaceStatusLabel.Font = Enum.Font.GothamBold
	furnaceStatusLabel.Text = "Furnace: Idle"
	furnaceStatusLabel.TextColor3 = Color3.fromRGB(255, 178, 96)
	furnaceStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
	furnaceStatusLabel.TextScaled = true
	furnaceStatusLabel.Parent = hudFrame

	local heatLabel = Instance.new("TextLabel")
	heatLabel.Size = UDim2.new(0.46, -14, 0, 22)
	heatLabel.Position = UDim2.new(0.54, 2, 0, 84)
	heatLabel.BackgroundTransparency = 1
	heatLabel.Font = Enum.Font.GothamBlack
	heatLabel.Text = "Shade (0%)"
	heatLabel.TextColor3 = Color3.fromRGB(130, 235, 255)
	heatLabel.TextXAlignment = Enum.TextXAlignment.Right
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

	-- Global Random Event Banner cleanly below top HUD
	local eventBanner = Instance.new("TextLabel")
	eventBanner.Name = "GlobalEventBanner"
	eventBanner.Size = UDim2.fromOffset(360, 26)
	eventBanner.Position = UDim2.new(0.5, 0, 0, 136)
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

	-- Top-left Compact Utility Bar (LOBBY + UNSTUCK [U], clears Roblox Experience Controls)
	local utilityBar = Instance.new("Frame")
	utilityBar.Name = "TopLeftUtilityBar"
	utilityBar.Size = UDim2.fromOffset(204, 32)
	utilityBar.Position = UDim2.fromOffset(16, 66)
	utilityBar.BackgroundTransparency = 1
	utilityBar.Parent = screenGui
	local utilLayout = Instance.new("UIListLayout")
	utilLayout.FillDirection = Enum.FillDirection.Horizontal
	utilLayout.Padding = UDim.new(0, 8)
	utilLayout.SortOrder = Enum.SortOrder.LayoutOrder
	utilLayout.Parent = utilityBar

	local lobbyBtn = Instance.new("TextButton")
	lobbyBtn.Name = "LobbyButton"
	lobbyBtn.LayoutOrder = 1
	lobbyBtn.Size = UDim2.fromOffset(82, 32)
	lobbyBtn.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	lobbyBtn.BackgroundTransparency = 0.15
	lobbyBtn.Font = Enum.Font.GothamBold
	lobbyBtn.Text = "LOBBY"
	lobbyBtn.TextColor3 = Color3.fromRGB(240, 214, 150)
	lobbyBtn.TextScaled = true
	lobbyBtn.Parent = utilityBar
	local lobbyBtnCorner = Instance.new("UICorner")
	lobbyBtnCorner.CornerRadius = UDim.new(0, 8)
	lobbyBtnCorner.Parent = lobbyBtn
	local lobbyBtnStroke = Instance.new("UIStroke")
	lobbyBtnStroke.Color = Color3.fromRGB(240, 194, 96)
	lobbyBtnStroke.Thickness = 1.2
	lobbyBtnStroke.Transparency = 0.4
	lobbyBtnStroke.Parent = lobbyBtn
	local lobbyBtnPad = Instance.new("UIPadding")
	lobbyBtnPad.PaddingLeft = UDim.new(0, 8)
	lobbyBtnPad.PaddingRight = UDim.new(0, 8)
	lobbyBtnPad.PaddingTop = UDim.new(0, 5)
	lobbyBtnPad.PaddingBottom = UDim.new(0, 5)
	lobbyBtnPad.Parent = lobbyBtn

	local unstuckBtn = Instance.new("TextButton")
	unstuckBtn.Name = "UnstuckButton"
	unstuckBtn.LayoutOrder = 2
	unstuckBtn.Size = UDim2.fromOffset(112, 32)
	unstuckBtn.BackgroundColor3 = Color3.fromRGB(24, 32, 36)
	unstuckBtn.BackgroundTransparency = 0.15
	unstuckBtn.Font = Enum.Font.GothamBold
	unstuckBtn.Text = "UNSTUCK [U]"
	unstuckBtn.TextColor3 = Color3.fromRGB(130, 235, 255)
	unstuckBtn.TextScaled = true
	unstuckBtn.Parent = utilityBar
	local unstuckBtnCorner = Instance.new("UICorner")
	unstuckBtnCorner.CornerRadius = UDim.new(0, 8)
	unstuckBtnCorner.Parent = unstuckBtn
	local unstuckBtnStroke = Instance.new("UIStroke")
	unstuckBtnStroke.Color = Color3.fromRGB(92, 214, 245)
	unstuckBtnStroke.Thickness = 1.2
	unstuckBtnStroke.Transparency = 0.4
	unstuckBtnStroke.Parent = unstuckBtn
	local unstuckBtnPad = Instance.new("UIPadding")
	unstuckBtnPad.PaddingLeft = UDim.new(0, 8)
	unstuckBtnPad.PaddingRight = UDim.new(0, 8)
	unstuckBtnPad.PaddingTop = UDim.new(0, 5)
	unstuckBtnPad.PaddingBottom = UDim.new(0, 5)
	unstuckBtnPad.Parent = unstuckBtn

	-- Right-side Unified Action Stack (auto-collapses hidden buttons with zero gaps)
	local rightActionBar = Instance.new("Frame")
	rightActionBar.Name = "RightActionBar"
	rightActionBar.Size = UDim2.fromOffset(138, 260)
	rightActionBar.Position = UDim2.new(1, -16, 0, 66)
	rightActionBar.AnchorPoint = Vector2.new(1, 0)
	rightActionBar.BackgroundTransparency = 1
	rightActionBar.Parent = screenGui
	local rightLayout = Instance.new("UIListLayout")
	rightLayout.Padding = UDim.new(0, 7)
	rightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rightLayout.Parent = rightActionBar

	local function makeSideButton(name: string, order: number, text: string, bgColor: Color3, textColor: Color3): TextButton
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.LayoutOrder = order
		btn.Size = UDim2.fromOffset(136, 34)
		btn.BackgroundColor3 = bgColor
		btn.Font = Enum.Font.GothamBlack
		btn.Text = text
		btn.TextColor3 = textColor
		btn.TextScaled = true
		btn.Parent = rightActionBar
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = btn
		local p = Instance.new("UIPadding")
		p.PaddingLeft = UDim.new(0, 8)
		p.PaddingRight = UDim.new(0, 8)
		p.PaddingTop = UDim.new(0, 4)
		p.PaddingBottom = UDim.new(0, 4)
		p.Parent = btn
		return btn
	end

	local openStoreBtn = makeSideButton("OpenStoreButton", 1, "STORE (R$)", Color3.fromRGB(56, 200, 120), Color3.fromRGB(16, 26, 18))
	local openRelicsBtn = makeSideButton("OpenRelicsButton", 2, "RELICS (0/12)", Color3.fromRGB(152, 102, 232), Color3.new(1, 1, 1))
	local openGarageBtn = makeSideButton("OpenGarageButton", 3, "GARAGE", Color3.fromRGB(64, 158, 235), Color3.fromRGB(14, 22, 32))
	local toggleVehicleBtn = makeSideButton("ToggleVehicleButton", 4, "[V] DRIVE CAR", Color3.fromRGB(115, 232, 255), Color3.fromRGB(14, 24, 30))
	toggleVehicleBtn.Visible = false
	local prestigeReadyBtn = makeSideButton("PrestigeReadyButton", 5, "PRESTIGE!", Color3.fromRGB(245, 148, 46), Color3.fromRGB(24, 16, 10))
	prestigeReadyBtn.Visible = false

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

	local vehicleRowRefs: { [string]: TextButton } = {}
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
		vehicleRowRefs[veh.id] = vBtn
	end

	local function refreshGarageUI(forceModal: boolean?)
		local ownsAny = false
		for _, veh in ipairs(VehicleConfig.VEHICLES) do
			if playerStats.ownedVehicles[veh.id] then
				ownsAny = true
				break
			end
		end
		toggleVehicleBtn.Visible = ownsAny or (playerStats.equippedVehicleId ~= nil)
		toggleVehicleBtn.Text = if playerStats.inVehicle then "[V] EXIT CAR" else "[V] DRIVE CAR"
		toggleVehicleBtn.BackgroundColor3 = if playerStats.inVehicle then Color3.fromRGB(235, 118, 66) else Color3.fromRGB(115, 232, 255)

		if not (forceModal or garageModal.Visible) then
			return
		end
		for _, veh in ipairs(VehicleConfig.VEHICLES) do
			local btn = vehicleRowRefs[veh.id]
			if btn then
				if playerStats.ownedVehicles[veh.id] then
					local isDriving = playerStats.inVehicle and playerStats.equippedVehicleId == veh.id
					btn.Text = if isDriving then "EXIT" else "DRIVE"
					btn.BackgroundColor3 = if isDriving then Color3.fromRGB(235, 118, 66) else Color3.fromRGB(92, 214, 255)
				else
					btn.Text = string.format("BUY %dc", veh.cost)
					btn.BackgroundColor3 = if playerStats.coins >= veh.cost then Color3.fromRGB(56, 214, 130) else Color3.fromRGB(92, 86, 78)
				end
			end
		end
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
	relicsGrid.CellSize = UDim2.fromOffset(126, 118)
	relicsGrid.CellPadding = UDim2.fromOffset(8, 8)
	relicsGrid.SortOrder = Enum.SortOrder.LayoutOrder
	relicsGrid.Parent = relicsScroll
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

	-- Toast notification banner (cleanly below EventBanner, zero overlap)
	local toastLabel = Instance.new("TextLabel")
	toastLabel.Name = "ToastBanner"
	toastLabel.Size = UDim2.fromOffset(420, 32)
	toastLabel.Position = UDim2.new(0.5, 0, 0, 168)
	toastLabel.AnchorPoint = Vector2.new(0.5, 0)
	toastLabel.BackgroundColor3 = Color3.fromRGB(28, 42, 32)
	toastLabel.BackgroundTransparency = 0.1
	toastLabel.Font = Enum.Font.GothamBlack
	toastLabel.Text = ""
	toastLabel.TextColor3 = Color3.fromRGB(145, 255, 178)
	toastLabel.TextScaled = true
	toastLabel.Visible = false
	toastLabel.ZIndex = 20
	toastLabel.Parent = screenGui
	local toastCorner = Instance.new("UICorner")
	toastCorner.CornerRadius = UDim.new(0, 8)
	toastCorner.Parent = toastLabel
	local toastStroke = Instance.new("UIStroke")
	toastStroke.Color = Color3.fromRGB(80, 235, 145)
	toastStroke.Thickness = 1.5
	toastStroke.Parent = toastLabel

	-- Minimal World Sand Target Pill (replaces static fake health bar)
	local sandHpBar = Instance.new("BillboardGui")
	sandHpBar.Name = "SandHpBar"
	sandHpBar.Size = UDim2.fromOffset(168, 28)
	sandHpBar.StudsOffsetWorldSpace = Vector3.new(0, 2.8, 0)
	sandHpBar.AlwaysOnTop = true
	sandHpBar.Enabled = false
	sandHpBar.Parent = playerGui

	local hpBg = Instance.new("Frame")
	hpBg.Size = UDim2.fromScale(1, 1)
	hpBg.BackgroundColor3 = Color3.fromRGB(22, 18, 14)
	hpBg.BackgroundTransparency = 0.18
	hpBg.Parent = sandHpBar
	local hpCorner = Instance.new("UICorner")
	hpCorner.CornerRadius = UDim.new(0, 8)
	hpCorner.Parent = hpBg
	local hpStroke = Instance.new("UIStroke")
	hpStroke.Color = Color3.fromRGB(245, 200, 95)
	hpStroke.Thickness = 1.5
	hpStroke.Parent = hpBg

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.new(1, -12, 1, -6)
	hpText.Position = UDim2.fromOffset(6, 3)
	hpText.BackgroundTransparency = 1
	hpText.Font = Enum.Font.GothamBold
	hpText.Text = "DIG [LMB/E] • 2/scoop"
	hpText.TextColor3 = Color3.new(1, 1, 1)
	hpText.TextScaled = true
	hpText.Parent = hpBg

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

	-- Bottom-center Return-to-Lobby Bar (positioned cleanly above ScoopCooldownHud)
	local returnBar = Instance.new("Frame")
	returnBar.Name = "ReturnToLobbyBar"
	returnBar.Size = UDim2.fromOffset(340, 68)
	returnBar.Position = UDim2.new(0.5, 0, 1, -72)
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

	-- Bottom-right [LMB / E] SCOOP button (clears mobile jump button)
	local scoopBtn = Instance.new("TextButton")
	scoopBtn.Name = "ScoopButton"
	scoopBtn.Size = UDim2.fromOffset(164, 54)
	scoopBtn.Position = UDim2.new(1, -110, 1, -115)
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

	-- Bottom-center Context-Aware Scoop Cooldown Bar (only visible while digging or targeting sand)
	local cdHudFrame = Instance.new("Frame")
	cdHudFrame.Name = "ScoopCooldownHud"
	cdHudFrame.Size = UDim2.fromOffset(230, 26)
	cdHudFrame.Position = UDim2.new(0.5, 0, 1, -20)
	cdHudFrame.AnchorPoint = Vector2.new(0.5, 1)
	cdHudFrame.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	cdHudFrame.BackgroundTransparency = 0.18
	cdHudFrame.Visible = false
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

	-- Bottom-right [F] WATER button (clears mobile jump button)
	local waterBtn = Instance.new("TextButton")
	waterBtn.Name = "WaterButton"
	waterBtn.Size = UDim2.fromOffset(148, 46)
	waterBtn.Position = UDim2.new(1, -285, 1, -115)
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
		shopCoins.Text = string.format("Coins: %s | Smelt: %dx | Glass Sell: %.2fx", formatNum(playerStats.coins), playerStats.robuxSmeltMult, playerStats.coinMult * playerStats.glassSellBonus)
		local pCost = SaharaConfig.GetPrestigeCost(playerStats.prestige)
		local curMult = 1 + playerStats.prestige * SaharaConfig.PRESTIGE_BONUS_PER_LEVEL
		local nextMult = 1 + (playerStats.prestige + 1) * SaharaConfig.PRESTIGE_BONUS_PER_LEVEL
		prestigeHeader.Text = string.format("SANDSTORM PRESTIGE [P%d]", playerStats.prestige)
		prestigeDesc.Text = string.format(
			"Resets Coins, Upgrades, Tools & Vehicles for permanent scaling!\nCash: %.1fx -> %.1fx | Smelt: +25%%/P | Scoop: +20%%/P\nKeeps all Relics, Relic Slots & Robux Passes.\nCost: %s Coins",
			curMult,
			nextMult,
			formatNum(pCost)
		)
		local canPrestige = playerStats.coins >= pCost
		triggerPrestigeBtn.Text = if canPrestige
			then string.format("PRESTIGE NOW (%s Coins)", formatNum(pCost))
			else string.format("NEED %s COINS", formatNum(pCost))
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

	local function renderConveyorPanels(force: boolean?)
		local sigParts = {}
		for _, panel in ipairs(playerStats.conveyorPanels) do
			table.insert(sigParts, tostring(panel.id or 0) .. ":" .. tostring(panel.value or 0))
		end
		local sig = table.concat(sigParts, "|")
		if not force and sig == lastConveyorSig then
			return
		end
		lastConveyorSig = sig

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

	local function refreshRelicsUI(forceModal: boolean?)
		local foundCount = 0
		for _, relic in ipairs(RelicConfig.RELICS) do
			if playerStats.discoveredRelics[relic.id] == true then
				foundCount += 1
			end
		end
		openRelicsBtn.Text = string.format("RELICS (%d/%d)", foundCount, #RelicConfig.RELICS)

		if not (forceModal or relicsModal.Visible) then
			return
		end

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

		for _, relic in ipairs(RelicConfig.RELICS) do
			local isFound = playerStats.discoveredRelics[relic.id] == true
			local isEq = equippedSet[relic.id] == true
			local ref = relicCardRefs[relic.id]
			if ref then
				if isFound then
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
	end

	local function refreshLightHud()
		sectorLabel.Text = string.format("%s (%.1f%%)", currentSectorName, currentSectorPct)

		local convCount = #playerStats.conveyorPanels
		if playerStats.conveyorFull then
			furnaceStatusLabel.Text = string.format("BELT FULL (%d/%d) [E]!", convCount, GlassConfig.MAX_CONVEYOR_PANELS)
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(255, 98, 92)
		elseif playerStats.activeSmelt then
			local tier = GlassConfig.GetTierById(playerStats.activeSmelt.tierId)
			furnaceStatusLabel.Text = string.format(
				"Melting %s %.1fs (Q:%d)",
				tier.name,
				playerStats.activeSmelt.remaining,
				playerStats.smeltQueueCount
			)
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(255, 178, 96)
		elseif convCount > 0 then
			furnaceStatusLabel.Text = string.format("Belt Ready: %d/%d [E]", convCount, GlassConfig.MAX_CONVEYOR_PANELS)
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(115, 232, 255)
		else
			furnaceStatusLabel.Text = "Furnace: Idle"
			furnaceStatusLabel.TextColor3 = Color3.fromRGB(180, 170, 152)
		end

		if playerStats.hasUmbrella then
			heatLabel.Text = "Umbrella (0%)"
			heatLabel.TextColor3 = Color3.fromRGB(145, 255, 178)
			heatVignette.Visible = false
			waterBtn.Visible = false
		else
			local hPct = math.round(playerStats.heat)
			if playerStats.inShade then
				heatLabel.Text = string.format("Shade (%d%%)", hPct)
				heatLabel.TextColor3 = Color3.fromRGB(115, 232, 255)
			elseif hPct >= 70 then
				heatLabel.Text = string.format("HEAT %d%% [F]!", hPct)
				heatLabel.TextColor3 = Color3.fromRGB(255, 86, 72)
			else
				heatLabel.Text = string.format("Heat: %d%%", hPct)
				heatLabel.TextColor3 = Color3.fromRGB(255, 198, 92)
			end
			heatVignette.Visible = hPct >= 65
			heatVignette.BackgroundTransparency = math.clamp(1 - ((hPct - 65) / 35) * 0.48, 0.52, 1)
			waterBtn.Visible = playerStats.maxWaterSips > 0
			waterBtn.Text = string.format("[F] WATER (%d/%d)", playerStats.waterSips, playerStats.maxWaterSips)
		end
	end

	local function refreshHudUI()
		coinsLabel.Text = string.format("Coins: %s", formatNum(playerStats.coins))
		glassLabel.Text = string.format("Glass: %d", #playerStats.carriedPanels)
		local maxCarry = playerStats.effectiveMaxCarry
		if playerStats.carriedGrains >= maxCarry then
			holdingLabel.Text = string.format("FULL! %s / %s", formatNum(playerStats.carriedGrains), formatNum(maxCarry))
			holdingLabel.TextColor3 = Color3.fromRGB(255, 118, 92)
			scoopBtn.Text = "FULL!"
		else
			holdingLabel.Text = string.format("Sand: %s / %s", formatNum(playerStats.carriedGrains), formatNum(maxCarry))
			holdingLabel.TextColor3 = Color3.fromRGB(255, 220, 128)
			scoopBtn.Text = "[E] SCOOP"
		end

		refreshLightHud()
		renderConveyorPanels(false)
		refreshRelicsUI()
		refreshGarageUI()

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

	-- Smooth Terrain target tracking (cached constants & dirty-state to avoid per-frame UI churn)
	local DIG_MARKER_OFFSET = Vector3.new(0, 0.14, 0)
	local DIG_MARKER_ROT = CFrame.Angles(0, 0, math.rad(90))
	local COLOR_SAND_MARKER = Color3.fromRGB(255, 215, 80)
	local COLOR_PROTECTED_MARKER = Color3.fromRGB(160, 150, 130)
	local COLOR_SAND_BAR = Color3.fromRGB(255, 200, 74)
	local lastTargetKind = "none"
	local lastTargetPower = -1
	local lastTargetShopOpen = false

	local function setTargetTerrain(hitPos: Vector3?, mat: Enum.Material?)
		if hitPos and (mat == Enum.Material.Sand or mat == Enum.Material.Sandstone) then
			digMarker.CFrame = CFrame.new(hitPos + DIG_MARKER_OFFSET) * DIG_MARKER_ROT
			local isProtected = (mat == Enum.Material.Sandstone)
			local kind = if isProtected then "protected" else "sand"
			local curPower = playerStats.effectiveScoopPower
			local shopOpen = shopModal.Visible
			if kind ~= lastTargetKind or curPower ~= lastTargetPower or shopOpen ~= lastTargetShopOpen then
				lastTargetKind = kind
				lastTargetPower = curPower
				lastTargetShopOpen = shopOpen
				if digMarker.Parent ~= Workspace then
					digMarker.Parent = Workspace
				end
				digMarker.Color = if isProtected then COLOR_PROTECTED_MARKER else COLOR_SAND_MARKER
				sandHpBar.Adornee = digMarker
				sandHpBar.Enabled = true
				if isProtected then
					hpText.Text = "Basecamp (Safe)"
					hpStroke.Color = COLOR_PROTECTED_MARKER
				else
					hpText.Text = string.format("DIG [LMB/E] • %s/dig", formatNum(curPower))
					hpStroke.Color = COLOR_SAND_BAR
				end
				scoopBtn.Visible = (not shopOpen) and (not isProtected)
			end
		elseif lastTargetKind ~= "none" then
			lastTargetKind = "none"
			digMarker.Parent = nil
			sandHpBar.Adornee = nil
			sandHpBar.Enabled = false
			scoopBtn.Visible = false
		end
	end

	local function spawnFlyingGrains(hitPos: Vector3, targetChar: Model?, archetype: string?)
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
		puff:Emit(if archetype == "pusher" then 16 else 10)
		task.delay(0.55, function()
			if anchor.Parent then
				anchor:Destroy()
			end
		end)

		local char = targetChar or localPlayer.Character
		local targetPart = if char then (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or char:FindFirstChild("HumanoidRootPart")) :: BasePart? else nil
		if not targetPart then
			return
		end

		-- Vacuum suction beam VFX for vacuum tools & vehicles
		if archetype == "vacuum" then
			local a0 = Instance.new("Attachment")
			a0.Parent = anchor
			local a1 = Instance.new("Attachment")
			a1.Parent = targetPart
			local beam = Instance.new("Beam")
			beam.Attachment0 = a0
			beam.Attachment1 = a1
			beam.Color = ColorSequence.new(Color3.fromRGB(115, 240, 255), Color3.fromRGB(245, 212, 118))
			beam.Width0 = 1.6
			beam.Width1 = 0.4
			beam.Transparency = NumberSequence.new(0.35)
			beam.FaceCamera = true
			beam.Parent = anchor
			task.delay(0.18, function()
				if beam.Parent then beam:Destroy() end
				if a1.Parent then a1:Destroy() end
			end)
		end

		-- 2) Micro-grains arcing from the sand surface into the player's tool/hand
		local grainCount = if targetChar and targetChar ~= localPlayer.Character then 5 else 9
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

	local terrainRaycastParams = RaycastParams.new()
	terrainRaycastParams.FilterType = Enum.RaycastFilterType.Include
	terrainRaycastParams.FilterDescendantsInstances = { Workspace.Terrain }
	local RAY_CHEST_OFFSET = Vector3.new(0, 0.5, 0)
	local RAY_DOWN_TILT = Vector3.new(0, -4.5, 0)
	local RAY_PROBE_UP = Vector3.new(0, 5, 0)
	local RAY_PROBE_DOWN = Vector3.new(0, -16, 0)
	local FALLBACK_FORWARD = Vector3.new(0, 0, -1)

	local function findFrontSandTarget(hrp: BasePart?): (Vector3?, Enum.Material?)
		if not hrp then
			return nil, nil
		end

		local look = hrp.CFrame.LookVector
		local forward = Vector3.new(look.X, 0, look.Z)
		if forward.Magnitude < 0.01 then
			forward = FALLBACK_FORWARD
		else
			forward = forward.Unit
		end

		-- 1) Forward-and-slightly-down ray from character chest
		local origin = hrp.Position + RAY_CHEST_OFFSET
		local dir = forward * SaharaConfig.PLAYER_REACH_STUDS + RAY_DOWN_TILT
		local result = Workspace:Raycast(origin, dir, terrainRaycastParams)
		if result and (result.Material == Enum.Material.Sand or result.Material == Enum.Material.Sandstone) then
			return result.Position, result.Material
		end

		-- 2) Fallback: downward ray right in front of the player
		local probeOrigin = hrp.Position + forward * 5 + RAY_PROBE_UP
		local downResult = Workspace:Raycast(probeOrigin, RAY_PROBE_DOWN, terrainRaycastParams)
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
			garageModal.Visible = false
			shopOpenedFromWorld = false
			refreshShopUI()
			setShopTab("store")
			animateModalOpen(shopModal)
		end
	end)

	openRelicsBtn.Activated:Connect(function()
		if inSahara then
			shopModal.Visible = false
			garageModal.Visible = false
			if relicsModal.Visible then
				relicsModal.Visible = false
			else
				refreshRelicsUI(true)
				animateModalOpen(relicsModal)
			end
		end
	end)

	prestigeReadyBtn.Activated:Connect(function()
		if inSahara then
			relicsModal.Visible = false
			garageModal.Visible = false
			shopOpenedFromWorld = false
			refreshShopUI()
			setShopTab("prestige")
			animateModalOpen(shopModal)
		end
	end)

	openGarageBtn.Activated:Connect(function()
		if inSahara then
			shopModal.Visible = false
			relicsModal.Visible = false
			if garageModal.Visible then
				garageModal.Visible = false
			else
				refreshGarageUI(true)
				animateModalOpen(garageModal)
			end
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
			refreshGarageUI(true)
			animateModalOpen(garageModal)
		end
	end)

	closeRelicsBtn.Activated:Connect(function()
		relicsModal.Visible = false
	end)

	lobbyBtn.Activated:Connect(function()
		if inSahara then
			returnBar.Visible = not returnBar.Visible
		end
	end)

	unstuckBtn.Activated:Connect(function()
		playSfx("rbxassetid://12221967", 0.3, 1.1)
		remotes.Unstuck:FireServer()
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
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.U then
			remotes.Unstuck:FireServer()
			return
		end
		if not inSahara then
			return
		end
		local modalOpen = shopModal.Visible or relicsModal.Visible or garageModal.Visible or relicFoundPopup.Visible
		if input.KeyCode == Enum.KeyCode.E or (input.UserInputType == Enum.UserInputType.MouseButton1 and not modalOpen) then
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
		rfpDetails.Text = string.format("Reward: +%s Coins\nAccessory Buff: %s", formatNum(payload.reward or 0), payload.bonusDesc or "")
		animateModalOpen(relicFoundPopup)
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
		relicsModal.Visible = false
		garageModal.Visible = false
		shopOpenedFromWorld = true
		refreshShopUI()
		setShopTab("upgrades")
		animateModalOpen(shopModal)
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
		playerStats.toolArchetype = payload.toolArchetype or playerStats.toolArchetype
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

	remotes.HudTickUpdated.OnClientEvent:Connect(function(payload: { [string]: any })
		if not inSahara then
			return
		end
		playerStats.heat = payload.heat or playerStats.heat
		playerStats.inShade = payload.inShade == true
		playerStats.waterSips = payload.waterSips or playerStats.waterSips
		playerStats.activeSmelt = payload.activeSmelt
		if typeof(payload.sectorName) == "string" then
			currentSectorName = payload.sectorName
		end
		if typeof(payload.sectorPercent) == "number" then
			currentSectorPct = payload.sectorPercent
		end
		refreshLightHud()
	end)

	remotes.ScoopVFX.OnClientEvent:Connect(function(userId: number, hitPos: Vector3, archetype: string?)
		if not inSahara or userId == localPlayer.UserId then
			return
		end
		local otherPlayer = Players:GetPlayerByUserId(userId)
		local otherChar = if otherPlayer then otherPlayer.Character else nil
		spawnFlyingGrains(hitPos, otherChar, archetype)
	end)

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
		progressLabel.Text = string.format("SAHARA: %.2f%%", pct)
		barFill.Size = UDim2.fromScale(math.clamp(pct / 100, 0, 1), 1)
	end)

	remotes.SandSlideVFX.OnClientEvent:Connect(function(fromPos: Vector3)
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

	-- Onboarding Guiding Beam for new players (guides Dig -> Deposit -> Collect -> Sell)
	local guideAnchor = Instance.new("Part")
	guideAnchor.Name = "OnboardingGuideTarget"
	guideAnchor.Size = Vector3.new(0.5, 0.5, 0.5)
	guideAnchor.Anchored = true
	guideAnchor.CanCollide = false
	guideAnchor.CanQuery = false
	guideAnchor.Transparency = 1
	guideAnchor.Parent = nil
	local guideTargetAtt = Instance.new("Attachment")
	guideTargetAtt.Parent = guideAnchor
	local guideBeam = Instance.new("Beam")
	guideBeam.Color = ColorSequence.new(Color3.fromRGB(255, 224, 96), Color3.fromRGB(115, 240, 255))
	guideBeam.Width0 = 0.55
	guideBeam.Width1 = 0.55
	guideBeam.Transparency = NumberSequence.new(0.25)
	guideBeam.FaceCamera = true
	guideBeam.Parent = guideAnchor

	-- Cached Basecamp pad refs for Onboarding Guiding Beam (avoids 5+ FindFirstChild calls every frame)
	local cachedGuideStand: Instance? = nil
	local cachedSellTray: BasePart? = nil
	local cachedBeltFrame: BasePart? = nil
	local cachedDepPad: BasePart? = nil
	local cachedUpgPad: BasePart? = nil
	local lastGuideTargetPos: Vector3? = nil

	local function resolveGuideRefs()
		if cachedGuideStand and cachedGuideStand.Parent then
			return
		end
		local saharaMap = Workspace:FindFirstChild("SaharaMap")
		local basecamp = if saharaMap then saharaMap:FindFirstChild("Basecamp") else nil
		local stand = if basecamp then basecamp:FindFirstChild("ShopStand") else nil
		cachedGuideStand = stand
		if stand then
			cachedSellTray = stand:FindFirstChild("SellTray") :: BasePart?
			local belt = stand:FindFirstChild("ConveyorBelt")
			cachedBeltFrame = if belt then belt:FindFirstChild("BeltFrame") :: BasePart? else nil
			local furnace = stand:FindFirstChild("SaharaFurnace")
			cachedDepPad = if furnace then furnace:FindFirstChild("DepositZonePad") :: BasePart? else nil
			cachedUpgPad = stand:FindFirstChild("UpgradeCounterPad") :: BasePart?
		else
			cachedSellTray = nil
			cachedBeltFrame = nil
			cachedDepPad = nil
			cachedUpgPad = nil
		end
	end

	local function updateOnboardingBeam(hrp: BasePart?)
		if not inSahara or playerStats.totalGrains >= 25 or not hrp then
			if guideAnchor.Parent ~= nil then
				guideAnchor.Parent = nil
				lastGuideTargetPos = nil
			end
			return
		end
		local playerAtt = hrp:FindFirstChild("OnboardingGuideAtt") :: Attachment?
		if not playerAtt then
			local att = Instance.new("Attachment")
			att.Name = "OnboardingGuideAtt"
			att.Parent = hrp
			playerAtt = att
		end
		resolveGuideRefs()
		local targetWorldPos: Vector3? = nil

		if #playerStats.carriedPanels > 0 and cachedSellTray then
			targetWorldPos = cachedSellTray.Position
		elseif #playerStats.conveyorPanels > 0 and cachedBeltFrame then
			targetWorldPos = cachedBeltFrame.Position + Vector3.new(0, 1.5, 0)
		elseif playerStats.carriedGrains >= playerStats.effectiveMaxCarry and cachedDepPad then
			targetWorldPos = cachedDepPad.Position + Vector3.new(0, 1, 0)
		elseif playerStats.coins >= 20 and (playerStats.upgrades.MaxCarry or 1) == 1 and cachedUpgPad then
			targetWorldPos = cachedUpgPad.Position
		elseif cachedDepPad then
			targetWorldPos = cachedDepPad.Position + Vector3.new(10, 2, -62)
		else
			targetWorldPos = hrp.Position + Vector3.new(0, 0, -45)
		end

		if targetWorldPos then
			if lastGuideTargetPos ~= targetWorldPos then
				lastGuideTargetPos = targetWorldPos
				guideAnchor.Position = targetWorldPos
			end
			if guideAnchor.Parent ~= Workspace then
				guideAnchor.Parent = Workspace
			end
			if guideBeam.Attachment0 ~= playerAtt then
				guideBeam.Attachment0 = playerAtt
				guideBeam.Attachment1 = guideTargetAtt
			end
		elseif guideAnchor.Parent ~= nil then
			guideAnchor.Parent = nil
			lastGuideTargetPos = nil
		end
	end

	local COLOR_CD_READY = Color3.fromRGB(56, 214, 130)
	local COLOR_CD_WAIT_BTN = Color3.fromRGB(235, 118, 66)
	local COLOR_CD_WAIT_HUD = Color3.fromRGB(235, 128, 56)
	local wasCdReady = false
	local lastCdToolName = ""
	local lastEventRemSec = -1
	local SHOP_CLOSE_DIST_SQ = 48 * 48

	-- Frame loop: update Sand HP Bar hover + hold-to-dig + auto-close world-opened shop when walking away
	RunService.RenderStepped:Connect(function()
		if not inSahara then
			if guideAnchor.Parent ~= nil then
				guideAnchor.Parent = nil
				lastGuideTargetPos = nil
			end
			return
		end

		local char = localPlayer.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil

		updateOnboardingBeam(hrp)

		if activeEventName ~= "" then
			local rem = math.max(0, math.ceil(activeEventEndTime - os.clock()))
			if rem > 0 then
				if rem ~= lastEventRemSec then
					lastEventRemSec = rem
					eventBanner.Text = string.format("EVENT: %s (%ds)", activeEventName, rem)
					eventBanner.Visible = true
				end
			else
				activeEventName = ""
				lastEventRemSec = -1
				eventBanner.Visible = false
			end
		end

		if shopModal.Visible and shopOpenedFromWorld then
			if not hrp then
				shopModal.Visible = false
			else
				local dx = hrp.Position.X - SaharaConfig.SHOP_STAND_POS.X
				local dz = hrp.Position.Z - SaharaConfig.SHOP_STAND_POS.Z
				if (dx * dx + dz * dz) > SHOP_CLOSE_DIST_SQ then
					shopModal.Visible = false
				end
			end
		end

		local hitPos, hitMat = findFrontSandTarget(hrp)
		setTargetTerrain(hitPos, hitMat)

		local now = os.clock()
		local cooldown = playerStats.effectiveCooldown
		local elapsed = now - lastLocalScoop
		local cdProgress = math.clamp(elapsed / math.max(0.01, cooldown), 0, 1)
		if cdProgress >= 1 then
			if not wasCdReady or lastCdToolName ~= playerStats.toolName then
				wasCdReady = true
				lastCdToolName = playerStats.toolName
				scoopCooldownBar.Size = UDim2.new(1, 0, 0, 6)
				scoopCooldownBar.BackgroundColor3 = COLOR_CD_READY
				cdHudFill.Size = UDim2.fromScale(1, 1)
				cdHudFill.BackgroundColor3 = COLOR_CD_READY
				cdHudLabel.Text = string.format("SCOOP READY [LMB / E] (%s)", playerStats.toolName)
			end
		else
			wasCdReady = false
			scoopCooldownBar.Size = UDim2.new(cdProgress, 0, 0, 6)
			scoopCooldownBar.BackgroundColor3 = COLOR_CD_WAIT_BTN
			cdHudFill.Size = UDim2.fromScale(cdProgress, 1)
			cdHudFill.BackgroundColor3 = COLOR_CD_WAIT_HUD
			cdHudLabel.Text = string.format("NEXT SCOOP: %.2fs", math.max(0, cooldown - elapsed))
		end

		local modalOpen = shopModal.Visible or relicsModal.Visible or garageModal.Visible or relicFoundPopup.Visible
		local showCdHud = (not modalOpen) and ((cdProgress < 1) or (hitPos ~= nil and hitMat == Enum.Material.Sand))
		if cdHudFrame.Visible ~= showCdHud then
			cdHudFrame.Visible = showCdHud
		end

		if isHolding and hitPos and hitMat == Enum.Material.Sand and not modalOpen then
			if playerStats.carriedGrains < playerStats.effectiveMaxCarry and now - lastLocalScoop >= cooldown then
				lastLocalScoop = now
				spawnFlyingGrains(hitPos, char, playerStats.toolArchetype)
				playSfx("rbxassetid://12222200", 0.22, 0.9 + math.random() * 0.25)
				remotes.ScoopSand:FireServer(hitPos)
			end
		end
	end)
end

return SaharaController
