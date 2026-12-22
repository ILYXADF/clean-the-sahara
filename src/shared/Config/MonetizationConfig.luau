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

local MonetizationConfig = {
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
}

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

return MonetizationConfig
