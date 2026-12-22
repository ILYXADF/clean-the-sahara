--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("Config"):WaitForChild("LobbyConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local LobbyController = {}
local FADE_TWEEN_INFO = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function LobbyController.Init()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local remotes = Remotes.Get()

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "LobbyGui"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui

	-- Top-left Unstuck button (shown in Lobby; hidden once inside Sahara where SaharaGui has its own bar)
	local lobbyUnstuckBtn = Instance.new("TextButton")
	lobbyUnstuckBtn.Name = "LobbyUnstuckButton"
	lobbyUnstuckBtn.Size = UDim2.fromOffset(112, 32)
	lobbyUnstuckBtn.Position = UDim2.fromOffset(16, 66)
	lobbyUnstuckBtn.BackgroundColor3 = Color3.fromRGB(24, 32, 36)
	lobbyUnstuckBtn.BackgroundTransparency = 0.15
	lobbyUnstuckBtn.Font = Enum.Font.GothamBold
	lobbyUnstuckBtn.Text = "UNSTUCK [U]"
	lobbyUnstuckBtn.TextColor3 = Color3.fromRGB(130, 235, 255)
	lobbyUnstuckBtn.TextScaled = true
	lobbyUnstuckBtn.Parent = screenGui
	local luCorner = Instance.new("UICorner")
	luCorner.CornerRadius = UDim.new(0, 8)
	luCorner.Parent = lobbyUnstuckBtn
	local luStroke = Instance.new("UIStroke")
	luStroke.Color = Color3.fromRGB(92, 214, 245)
	luStroke.Thickness = 1.2
	luStroke.Transparency = 0.4
	luStroke.Parent = lobbyUnstuckBtn
	local luPad = Instance.new("UIPadding")
	luPad.PaddingLeft = UDim.new(0, 8)
	luPad.PaddingRight = UDim.new(0, 8)
	luPad.PaddingTop = UDim.new(0, 5)
	luPad.PaddingBottom = UDim.new(0, 5)
	luPad.Parent = lobbyUnstuckBtn

	lobbyUnstuckBtn.Activated:Connect(function()
		remotes.Unstuck:FireServer()
	end)

	remotes.PlayerStatsUpdated.OnClientEvent:Connect(function(payload: { [string]: any })
		lobbyUnstuckBtn.Visible = not (payload.inSahara == true)
	end)

	-- Bottom-center Party Panel (shown only while standing on a pad)
	local panel = Instance.new("Frame")
	panel.Name = "PartyPanel"
	panel.Size = UDim2.fromOffset(340, 140)
	panel.Position = UDim2.new(0.5, 0, 1, -28)
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.BackgroundColor3 = Color3.fromRGB(26, 22, 18)
	panel.BackgroundTransparency = 0.1
	panel.Visible = false
	panel.Parent = screenGui

	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 14)
	panelCorner.Parent = panel

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Color3.fromRGB(255, 200, 88)
	panelStroke.Thickness = 2
	panelStroke.Parent = panel

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -24, 0, 28)
	titleLabel.Position = UDim2.fromOffset(12, 10)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Text = "EXPEDITION 1"
	titleLabel.TextColor3 = Color3.fromRGB(255, 226, 142)
	titleLabel.TextScaled = true
	titleLabel.Parent = panel

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(1, -24, 0, 26)
	infoLabel.Position = UDim2.fromOffset(12, 40)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.GothamBold
	infoLabel.Text = "1 / 5 Players  •  Launching in 15s"
	infoLabel.TextColor3 = Color3.new(1, 1, 1)
	infoLabel.TextScaled = true
	infoLabel.Parent = panel

	local startButton = Instance.new("TextButton")
	startButton.Name = "StartNowButton"
	startButton.Size = UDim2.new(1, -32, 0, 48)
	startButton.Position = UDim2.fromOffset(16, 78)
	startButton.BackgroundColor3 = Color3.fromRGB(56, 214, 130)
	startButton.Font = Enum.Font.GothamBlack
	startButton.Text = "START NOW"
	startButton.TextColor3 = Color3.fromRGB(16, 26, 18)
	startButton.TextScaled = true
	startButton.Parent = panel

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 10)
	btnCorner.Parent = startButton

	-- Full-screen Launch Transition Overlay
	local overlay = Instance.new("Frame")
	overlay.Name = "LaunchOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundColor3 = Color3.fromRGB(22, 17, 12)
	overlay.BackgroundTransparency = 1
	overlay.Visible = false
	overlay.ZIndex = 20
	overlay.Parent = screenGui

	local overlayText = Instance.new("TextLabel")
	overlayText.Size = UDim2.new(0.85, 0, 0, 72)
	overlayText.Position = UDim2.fromScale(0.5, 0.5)
	overlayText.AnchorPoint = Vector2.new(0.5, 0.5)
	overlayText.BackgroundTransparency = 1
	overlayText.Font = Enum.Font.GothamBlack
	overlayText.Text = "DEPLOYING TO THE SAHARA..."
	overlayText.TextColor3 = Color3.fromRGB(255, 224, 128)
	overlayText.TextTransparency = 1
	overlayText.TextScaled = true
	overlayText.ZIndex = 21
	overlayText.Parent = overlay

	local activePadId: number? = nil

	startButton.Activated:Connect(function()
		if activePadId then
			startButton.Active = false
			startButton.Text = "LAUNCHING..."
			remotes.StartExpedition:FireServer(activePadId)
		end
	end)

	remotes.PadStateChanged.OnClientEvent:Connect(function(snapshot: { any })
		local foundPad: any = nil
		for _, padState in ipairs(snapshot) do
			if table.find(padState.userIds, localPlayer.UserId) then
				foundPad = padState
				break
			end
		end

		if foundPad and not foundPad.isLaunching then
			activePadId = foundPad.id
			titleLabel.Text = foundPad.name
			infoLabel.Text = string.format(
				"%d / %d Players  •  Launching in %ds",
				#foundPad.userIds,
				LobbyConfig.MAX_PARTY_SIZE,
				foundPad.countdown
			)
			startButton.Active = true
			startButton.Text = "START NOW"
			panel.Visible = true
		else
			activePadId = nil
			panel.Visible = false
		end
	end)

	remotes.LaunchTransition.OnClientEvent:Connect(function(payload: { [string]: any })
		if payload.phase == "start" then
			overlay.Visible = true
			overlayText.Text = string.format(
				"DEPLOYING SQUAD (%d/%d) TO THE SAHARA...",
				payload.count or 1,
				LobbyConfig.MAX_PARTY_SIZE
			)
			TweenService:Create(overlay, FADE_TWEEN_INFO, {
				BackgroundTransparency = 0.08,
			}):Play()
			TweenService:Create(overlayText, FADE_TWEEN_INFO, {
				TextTransparency = 0,
			}):Play()
		elseif payload.phase == "arrived" or payload.phase == "error" then
			if payload.phase == "error" and payload.message then
				overlayText.Text = payload.message
				task.wait(1.2)
			end
			local fadeBg = TweenService:Create(overlay, FADE_TWEEN_INFO, {
				BackgroundTransparency = 1,
			})
			local fadeText = TweenService:Create(overlayText, FADE_TWEEN_INFO, {
				TextTransparency = 1,
			})
			fadeBg:Play()
			fadeText:Play()
			fadeBg.Completed:Wait()
			overlay.Visible = false
		end
	end)
end

return LobbyController
