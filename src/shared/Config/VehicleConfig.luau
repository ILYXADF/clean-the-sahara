--!strict

export type VehicleDef = {
	id: string,
	name: string,
	cost: number,
	carryCapacity: number,
	scoopPower: number,
	cooldown: number,
	speed: number,
	desc: string,
	color: Color3,
	accentColor: Color3,
}

local VehicleConfig = {
	VEHICLES = {
		{
			id = "handvac_scooter",
			name = "Hand-Vac Rover",
			cost = 480,
			carryCapacity = 240,
			scoopPower = 24,
			cooldown = 0.55,
			speed = 23,
			desc = "Compact scooter with mounted hand-vacuum & sand hopper.",
			color = Color3.fromRGB(64, 158, 235),
			accentColor = Color3.fromRGB(115, 240, 255),
		},
		{
			id = "dune_buggy",
			name = "Dune Vacuum Buggy",
			cost = 1500,
			carryCapacity = 680,
			scoopPower = 65,
			cooldown = 0.52,
			speed = 27,
			desc = "Fast off-road buggy with front sand intake & rear tank.",
			color = Color3.fromRGB(238, 128, 52),
			accentColor = Color3.fromRGB(255, 224, 96),
		},
		{
			id = "sweeper_quad",
			name = "Sand Sweeper Quad",
			cost = 3800,
			carryCapacity = 1650,
			scoopPower = 155,
			cooldown = 0.48,
			speed = 29,
			desc = "4x4 quad with wide vacuum blade & pressurized tank.",
			color = Color3.fromRGB(68, 198, 128),
			accentColor = Color3.fromRGB(160, 255, 198),
		},
		{
			id = "suction_van",
			name = "Desert Suction Van",
			cost = 9200,
			carryCapacity = 4200,
			scoopPower = 320,
			cooldown = 0.42,
			speed = 28,
			desc = "Armored desert van with high-flow roof turbine.",
			color = Color3.fromRGB(158, 108, 235),
			accentColor = Color3.fromRGB(220, 185, 255),
		},
		{
			id = "heavy_rig",
			name = "Heavy Vacuum Rig",
			cost = 21000,
			carryCapacity = 10500,
			scoopPower = 620,
			cooldown = 0.36,
			speed = 27,
			desc = "Industrial 6-wheeler with huge rear sand silo.",
			color = Color3.fromRGB(214, 72, 62),
			accentColor = Color3.fromRGB(255, 198, 92),
		},
		{
			id = "mega_twin_truck",
			name = "Twin-Suction Mega Truck",
			cost = 46000,
			carryCapacity = 26000,
			scoopPower = 1250,
			cooldown = 0.30,
			speed = 29,
			desc = "Massive truck with double suction turbines & mega tank!",
			color = Color3.fromRGB(245, 188, 48),
			accentColor = Color3.fromRGB(115, 245, 255),
		},
	} :: { VehicleDef },
}

local VEHICLES_BY_ID: { [string]: VehicleDef } = {}
for _, v in VehicleConfig.VEHICLES do
	VEHICLES_BY_ID[v.id] = v
end

function VehicleConfig.GetById(id: string?): VehicleDef?
	if not id then
		return nil
	end
	return VEHICLES_BY_ID[id]
end

return VehicleConfig
