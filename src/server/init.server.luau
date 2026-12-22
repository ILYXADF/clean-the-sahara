--!strict

local SaharaService = require(script:WaitForChild("SaharaService"))
local LobbyService = require(script:WaitForChild("LobbyService"))
local MonetizationService = require(script:WaitForChild("MonetizationService"))
local DataService = require(script:WaitForChild("DataService"))

SaharaService.Init()
MonetizationService.Init(SaharaService)
DataService.Init(SaharaService, MonetizationService)
LobbyService.Init(SaharaService)
