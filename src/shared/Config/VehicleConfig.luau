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
			cost = 180,
			carryCapacity = 120,
			scoopPower = 18,
			cooldown = 0.85,
			speed = 22,
			desc = "Compact scooter with mounted hand-vacuum & sand hopper.",
			color = Color3.fromRGB(64, 158, 235),
			accentColor = Color3.fromRGB(115, 240, 255),
		},
		{
			id = "dune_buggy",
			name = "Dune Vacuum Buggy",
			cost = 650,
			carryCapacity = 420,
			scoopPower = 55,
			cooldown = 1.05,
			speed = 26,
			desc = "Fast off-road buggy with front sand intake & rear tank.",
			color = Color3.fromRGB(238, 128, 52),
			accentColor = Color3.fromRGB(255, 224, 96),
		},
		{
			id = "sweeper_quad",
			name = "Sand Sweeper Quad",
			cost = 1800,
			carryCapacity = 1200,
			scoopPower = 145,
			cooldown = 1.25,
			speed = 28,
			desc = "4x4 quad with wide vacuum blade & pressurized tank.",
			color = Color3.fromRGB(68, 198, 128),
			accentColor = Color3.fromRGB(160, 255, 198),
		},
		{
			id = "suction_van",
			name = "Desert Suction Van",
			cost = 4800,
			carryCapacity = 3400,
			scoopPower = 360,
			cooldown = 1.45,
			speed = 27,
			desc = "Armored desert van with high-flow roof turbine.",
			color = Color3.fromRGB(158, 108, 235),
			accentColor = Color3.fromRGB(220, 185, 255),
		},
		{
			id = "heavy_rig",
			name = "Heavy Vacuum Rig",
			cost = 12500,
			carryCapacity = 9000,
			scoopPower = 850,
			cooldown = 1.70,
			speed = 26,
			desc = "Industrial 6-wheeler with huge rear sand silo.",
			color = Color3.fromRGB(214, 72, 62),
			accentColor = Color3.fromRGB(255, 198, 92),
		},
		{
			id = "mega_twin_truck",
			name = "Twin-Suction Mega Truck",
			cost = 32000,
			carryCapacity = 25000,
			scoopPower = 2200,
			cooldown = 1.95,
			speed = 28,
			desc = "Massive truck with double suction turbines & mega tank!",
			color = Color3.fromRGB(245, 188, 48),
			accentColor = Color3.fromRGB(115, 245, 255),
		},
	} :: { VehicleDef },
}

function VehicleConfig.GetById(id: string?): VehicleDef?
	if not id then
		return nil
	end
	for _, v in ipairs(VehicleConfig.VEHICLES) do
		if v.id == id then
			return v
		end
	end
	return nil
end

return VehicleConfig
