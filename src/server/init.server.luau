--!strict

local SaharaService = require(script:WaitForChild("SaharaService"))
local LobbyService = require(script:WaitForChild("LobbyService"))
local MonetizationService = require(script:WaitForChild("MonetizationService"))

SaharaService.Init()
MonetizationService.Init(SaharaService)
LobbyService.Init(SaharaService)
