--!strict
-- Paste your real Roblox Creator Hub GamePass IDs and Developer Product IDs below before publishing.
-- While IDs are 0 in Roblox Studio, clicking Buy grants them in Studio Test Mode so you can test everything!

export type SmeltPassDef = {
	id: string,
	name: string,
	mult: number,
	priceRobux: number,
	gamePassId: number,
	desc: string,
}

export type CoinPackDef = {
	id: string,
	name: string,
	coins: number,
	priceRobux: number,
	productId: number,
}

export type UtilityPassDef = {
	id: string,
	name: string,
	priceRobux: number,
	gamePassId: number,
	desc: string,
}

export type RobuxBoostDef = {
	id: string,
	name: string,
	maxLevel: number,
	priceRobux: number,
	productId: number,
	desc: string,
}

local MonetizationConfig = {
	UTILITY_PASSES = {
		{
			id = "vip_pass",
			name = "VIP Sahara Club",
			priceRobux = 399,
			gamePassId = 0,
			desc = "[VIP] Tag, +50% Cash, +25% Speed & Carry, 2x Luck, +1 Relic Slot",
		},
		{
			id = "sun_umbrella",
			name = "Sun Umbrella",
			priceRobux = 149,
			gamePassId = 0,
			desc = "Blocks 100% of desert heat forever + 3D Umbrella",
		},
		{
			id = "relic_slot_5",
			name = "Relic Slot #5 (VIP)",
			priceRobux = 99,
			gamePassId = 0,
			desc = "Equip +1 extra Relic accessory forever",
		},
		{
			id = "relic_slot_6",
			name = "Relic Slot #6 (VIP)",
			priceRobux = 199,
			gamePassId = 0,
			desc = "Equip +1 extra Relic accessory forever (+1 more with VIP Club)",
		},
	} :: { UtilityPassDef },

	SMELT_PASSES = {
		{
			id = "smelt_2x",
			name = "2x Smelt Speed",
			mult = 2,
			priceRobux = 49,
			gamePassId = 0,
			desc = "Melt sand 2x faster forever",
		},
		{
			id = "smelt_4x",
			name = "4x Smelt Speed",
			mult = 4,
			priceRobux = 149,
			gamePassId = 0,
			desc = "Melt sand 4x faster forever",
		},
		{
			id = "smelt_10x",
			name = "10x Smelt Speed",
			mult = 10,
			priceRobux = 399,
			gamePassId = 0,
			desc = "Blazing 10x furnace speed forever",
		},
	} :: { SmeltPassDef },

	COIN_PACKS = {
		{ id = "coins_small", name = "Sand Coin Pouch", coins = 200, priceRobux = 25, productId = 0 },
		{ id = "coins_medium", name = "Merchant Chest", coins = 1000, priceRobux = 99, productId = 0 },
		{ id = "coins_large", name = "Sahara Vault", coins = 4500, priceRobux = 349, productId = 0 },
		{ id = "coins_mega", name = "Pharaoh Treasury", coins = 20000, priceRobux = 999, productId = 0 },
	} :: { CoinPackDef },

	ROBUX_BOOSTS = {
		{
			id = "luck_boost",
			name = "Permanent Luck (+1x)",
			maxLevel = 5,
			priceRobux = 79,
			productId = 0,
			desc = "+1.0x Rare Glass & Golden Sand Luck forever (Max Lv.5)",
		},
		{
			id = "glass_price_boost",
			name = "Permanent Glass Price (+35%)",
			maxLevel = 5,
			priceRobux = 89,
			productId = 0,
			desc = "+35% Glass Sell Coins forever (Max Lv.5)",
		},
	} :: { RobuxBoostDef },
}

function MonetizationConfig.GetUtilityPassById(id: string): UtilityPassDef?
	for _, pass in ipairs(MonetizationConfig.UTILITY_PASSES) do
		if pass.id == id then
			return pass
		end
	end
	return nil
end

function MonetizationConfig.GetUtilityPassByGamePassId(gamePassId: number): UtilityPassDef?
	for _, pass in ipairs(MonetizationConfig.UTILITY_PASSES) do
		if pass.gamePassId > 0 and pass.gamePassId == gamePassId then
			return pass
		end
	end
	return nil
end

function MonetizationConfig.GetPassById(id: string): SmeltPassDef?
	for _, pass in ipairs(MonetizationConfig.SMELT_PASSES) do
		if pass.id == id then
			return pass
		end
	end
	return nil
end

function MonetizationConfig.GetPassByGamePassId(gamePassId: number): SmeltPassDef?
	for _, pass in ipairs(MonetizationConfig.SMELT_PASSES) do
		if pass.gamePassId > 0 and pass.gamePassId == gamePassId then
			return pass
		end
	end
	return nil
end

function MonetizationConfig.GetPackById(id: string): CoinPackDef?
	for _, pack in ipairs(MonetizationConfig.COIN_PACKS) do
		if pack.id == id then
			return pack
		end
	end
	return nil
end

function MonetizationConfig.GetPackByProductId(productId: number): CoinPackDef?
	for _, pack in ipairs(MonetizationConfig.COIN_PACKS) do
		if pack.productId > 0 and pack.productId == productId then
			return pack
		end
	end
	return nil
end

function MonetizationConfig.GetBoostById(id: string): RobuxBoostDef?
	for _, b in ipairs(MonetizationConfig.ROBUX_BOOSTS) do
		if b.id == id then
			return b
		end
	end
	return nil
end

function MonetizationConfig.GetBoostByProductId(productId: number): RobuxBoostDef?
	for _, b in ipairs(MonetizationConfig.ROBUX_BOOSTS) do
		if b.productId > 0 and b.productId == productId then
			return b
		end
	end
	return nil
end

return MonetizationConfig
