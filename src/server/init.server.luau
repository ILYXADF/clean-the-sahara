--!strict

local SaharaService = require(script:WaitForChild("SaharaService"))
local LobbyService = require(script:WaitForChild("LobbyService"))

SaharaService.Init()
LobbyService.Init(SaharaService)
