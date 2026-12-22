--!strict

local SaharaService = require(script:WaitForChild("SaharaService"))
local LobbyService = require(script:WaitForChild("LobbyService"))
local MonetizationService = require(script:WaitForChild("MonetizationService"))
local DataService = require(script:WaitForChild("DataService"))
local RelicService = require(script:WaitForChild("RelicService"))
local LeaderboardService = require(script:WaitForChild("LeaderboardService"))

SaharaService.Init()
RelicService.Init(SaharaService)
SaharaService.SetRelicService(RelicService)
MonetizationService.Init(SaharaService)
DataService.Init(SaharaService, MonetizationService)
MonetizationService.SetDataService(DataService)
LobbyService.Init(SaharaService)
LeaderboardService.Init(SaharaService)
