--!strict

const Eyes = require("@game/ServerScriptService/Modules/Utilities/Eyes")
const WalletTypes = require(
	"@game/ServerScriptService/Modules/Systems/Economy/WalletSystem/SystemPackage/WalletTypes"
)

export type VehicleStats = {
	DownhillSpeed: number, -- studs per second
	UphillSpeed: number,
	ReverseSpeed: number,
	Acceleration: number, -- studs per second squared
	Braking: number,
	Grip: number, -- share of sideways slide removed per second, as an exponent
	DriftGrip: number,
	TurnRadius: number, -- studs, at low speed
	TurnRate: number, -- radians per second, the most at low speed
	HighSpeedTurnRate: number,
	-- From the driver's skills or the vehicle itself, and 1 without either.
	ControlShare: number?, -- how fast the truck answers the wheel
	UnsettledShare: number?, -- how long spins and throws last
}

export type Mouth = "Grin" | "BuckTeeth" | "Yawn" | "Grit" | "Pout"

-- The shape of the coachwork, apart from size and color.
export type BodyStyle =
	"Van"
	| "Buggy"
	| "Hauler"
	| "Tank"
	| "FireEngine"
	| "Roadster"
	| "Cabriolet"
	| "Cruiser"

export type Face = {
	Eyes: Eyes.EyeLook,
	EyeSize: number, -- studs
	EyeSpread: number, -- share of the width, from the middle
	EyeHeight: number, -- share of the height, from the middle
	Mouth: Mouth,
}

export type Vehicle = {
	Id: string,
	Name: string,
	Tagline: string,
	Size: Vector3,
	Body: BodyStyle,
	BodyColor: Color3,
	TrimColor: Color3,
	FenderColor: Color3?, -- the trim color unless told otherwise
	Topper: "Cone" | "Scoops" | "Cherry" | "Turret" | "Hose" | "Wing" | "Bow" | "LightBar",
	Face: Face,
	HasTreads: boolean?,
	CannonReloadSeconds: number?, -- nil for a vehicle without a cannon
	HoseSeconds: number?, -- how long a full tank of water sprays, nil without a hose
	Siren: ("Fire" | "Police")?, -- plays in place of the ice cream jingle
	Stats: VehicleStats,
	Price: WalletTypes.Price?, -- nil for a free truck
}

-- Vehicles trade one strength for another, so a paid one is never simply better.
const VEHICLES: { Vehicle } = {
	{
		Id = "IceCreamVan",
		Name = "Ice Cream Van",
		Tagline = "For everyone. Good at everything",
		Size = Vector3.new(7.4, 5.4, 12.5),
		Body = "Van",
		BodyColor = Color3.fromRGB(250, 240, 220),
		TrimColor = Color3.fromRGB(226, 76, 74),
		FenderColor = Color3.fromRGB(236, 222, 198),
		Topper = "Cone",
		Face = {
			Eyes = {
				Kind = "Open",
				Height = 1,
				Iris = Color3.fromRGB(70, 116, 150),
				Droop = 0.16,
				Tilt = -0.05,
				Lid = Color3.fromRGB(236, 222, 198),
			},
			EyeSize = 1.9,
			EyeSpread = 0.31,
			EyeHeight = -0.04,
			Mouth = "Grin",
		},
		Stats = {
			DownhillSpeed = 48,
			UphillSpeed = 36,
			ReverseSpeed = 28,
			Acceleration = 29,
			Braking = 66,
			Grip = 4.6,
			DriftGrip = 1.7,
			TurnRadius = 16,
			TurnRate = 1.8,
			HighSpeedTurnRate = 0.88,
		},
	},
	{
		Id = "ScoopBuggy",
		Name = "Scoop Buggy",
		Price = { Coins = 15000, Robux = 249 },
		Tagline = "For explorers. Small and turns tight",
		Size = Vector3.new(6.8, 4.8, 10.5),
		Body = "Buggy",
		BodyColor = Color3.fromRGB(54, 146, 190),
		TrimColor = Color3.fromRGB(250, 190, 66),
		Topper = "Scoops",
		Face = {
			Eyes = { Kind = "Bead", Width = 1.05, Height = 1 },
			EyeSize = 1.35,
			EyeSpread = 0.32,
			EyeHeight = -0.12,
			Mouth = "BuckTeeth",
		},
		Stats = {
			DownhillSpeed = 44,
			UphillSpeed = 37,
			ReverseSpeed = 30,
			Acceleration = 31.5,
			Braking = 70,
			Grip = 5.4,
			DriftGrip = 2,
			TurnRadius = 13.5,
			TurnRate = 2.05,
			HighSpeedTurnRate = 1.04,
		},
	},
	{
		Id = "BigDipper",
		Name = "Big Dipper",
		Price = { Coins = 20000, Robux = 299 },
		Tagline = "For road bosses. Fast, but turns wide",
		Size = Vector3.new(8.2, 5.8, 14.5),
		Body = "Hauler",
		BodyColor = Color3.fromRGB(126, 84, 62),
		TrimColor = Color3.fromRGB(212, 58, 58),
		Topper = "Cherry",
		Face = {
			Eyes = {
				Kind = "Open",
				Width = 1.25,
				Height = 0.95,
				Iris = Color3.fromRGB(226, 150, 60),
				Droop = 0.56,
				Tilt = -0.1,
				Lid = Color3.fromRGB(152, 106, 80),
			},
			EyeSize = 1.75,
			EyeSpread = 0.31,
			EyeHeight = 0.02,
			Mouth = "Yawn",
		},
		Stats = {
			DownhillSpeed = 53,
			UphillSpeed = 34,
			ReverseSpeed = 25,
			Acceleration = 27,
			Braking = 60,
			Grip = 3.9,
			DriftGrip = 1.4,
			TurnRadius = 18,
			TurnRate = 1.6,
			HighSpeedTurnRate = 0.76,
		},
	},
	{
		Id = "PoliceCar",
		Name = "Cone Patrol",
		Price = { Coins = 27500, Robux = 399 },
		Tagline = "For law and order. Quick, but slow uphill",
		Size = Vector3.new(7.4, 4.6, 13),
		Body = "Cruiser",
		BodyColor = Color3.fromRGB(42, 52, 78),
		TrimColor = Color3.fromRGB(240, 238, 230),
		FenderColor = Color3.fromRGB(32, 40, 62),
		Topper = "LightBar",
		Face = {
			Eyes = {
				Kind = "Open",
				Width = 1.2,
				Height = 0.9,
				Iris = Color3.fromRGB(96, 156, 196),
				Droop = 0.4,
				Tilt = 0.22,
				Lid = Color3.fromRGB(32, 40, 62),
			},
			EyeSize = 1.4,
			EyeSpread = 0.31,
			EyeHeight = -0.06,
			Mouth = "Grit",
		},
		Siren = "Police",
		-- Right between the free van and the fastest ones.
		Stats = {
			DownhillSpeed = 51,
			UphillSpeed = 35,
			ReverseSpeed = 30,
			Acceleration = 32,
			Braking = 71,
			Grip = 5,
			DriftGrip = 1.8,
			TurnRadius = 15,
			TurnRate = 1.92,
			HighSpeedTurnRate = 0.95,
		},
	},
	{
		Id = "SundaeTank",
		Name = "Sundae Tank",
		Price = { Coins = 35000, Robux = 499 },
		Tagline = "For commanders. A big shot every 30 seconds!",
		Size = Vector3.new(8.2, 5, 12),
		Body = "Tank",
		BodyColor = Color3.fromRGB(122, 182, 138),
		TrimColor = Color3.fromRGB(130, 94, 74),
		Topper = "Turret",
		Face = {
			Eyes = {
				Kind = "Open",
				Width = 1.15,
				Height = 0.9,
				Iris = Color3.fromRGB(206, 78, 70),
				Pupil = 0.44,
				Droop = 0.42,
				Tilt = 0.38,
				Lid = Color3.fromRGB(92, 146, 108),
			},
			EyeSize = 1.45,
			EyeSpread = 0.27,
			EyeHeight = -0.08,
			Mouth = "Grit",
		},
		HasTreads = true,
		CannonReloadSeconds = 30,
		Stats = {
			DownhillSpeed = 40,
			UphillSpeed = 38,
			ReverseSpeed = 32,
			Acceleration = 30.5,
			Braking = 74,
			Grip = 6,
			DriftGrip = 2.5,
			TurnRadius = 12,
			TurnRate = 2.3,
			HighSpeedTurnRate = 1.15,
		},
	},
	{
		Id = "FireTruck",
		Name = "Splash Engine",
		Price = { Coins = 40000, Robux = 549 },
		Tagline = "For heroes. One tank of water to spray!",
		Size = Vector3.new(8, 5.8, 14.5),
		Body = "FireEngine",
		BodyColor = Color3.fromRGB(208, 48, 44),
		TrimColor = Color3.fromRGB(244, 238, 224),
		FenderColor = Color3.fromRGB(168, 36, 36),
		Topper = "Hose",
		Face = {
			Eyes = {
				Kind = "Open",
				Width = 1,
				Height = 1.15,
				Iris = Color3.fromRGB(64, 148, 206),
				Droop = 0.08,
				Tilt = 0.18,
				Lid = Color3.fromRGB(168, 36, 36),
			},
			EyeSize = 1.6,
			EyeSpread = 0.31,
			EyeHeight = -0.03,
			Mouth = "Grin",
		},
		HoseSeconds = 14,
		Siren = "Fire",
		-- Heavy and slow to turn, since a soaked runner cannot get away.
		Stats = {
			DownhillSpeed = 44,
			UphillSpeed = 34,
			ReverseSpeed = 26,
			Acceleration = 27,
			Braking = 62,
			Grip = 4.2,
			DriftGrip = 1.6,
			TurnRadius = 18,
			TurnRate = 1.6,
			HighSpeedTurnRate = 0.78,
		},
	},
	{
		Id = "LemonBolt",
		Name = "Lemon Bolt",
		Price = { Coins = 60000, Robux = 799 },
		Tagline = "For show-offs. The fastest of all",
		Size = Vector3.new(7.6, 4.2, 13.5),
		Body = "Roadster",
		BodyColor = Color3.fromRGB(244, 200, 40),
		TrimColor = Color3.fromRGB(48, 48, 54),
		FenderColor = Color3.fromRGB(222, 172, 28),
		Topper = "Wing",
		Face = {
			Eyes = {
				Kind = "Open",
				Width = 1.4,
				Height = 0.8,
				Iris = Color3.fromRGB(70, 150, 190),
				Droop = 0.34,
				Tilt = 0.34,
				Lid = Color3.fromRGB(222, 172, 28),
			},
			EyeSize = 1.3,
			EyeSpread = 0.3,
			EyeHeight = -0.1,
			Mouth = "Grin",
		},
		Stats = {
			DownhillSpeed = 60,
			UphillSpeed = 41,
			ReverseSpeed = 30,
			Acceleration = 37,
			Braking = 76,
			Grip = 5.8,
			DriftGrip = 1.9,
			TurnRadius = 13.5,
			TurnRate = 2.05,
			HighSpeedTurnRate = 1.04,
			ControlShare = 1.3,
		},
	},
	{
		Id = "BonbonDiva",
		Name = "Bonbon Diva",
		Price = { Coins = 70000, Robux = 899 },
		Tagline = "For stars. Quick and sharp, but hits hurt more",
		Size = Vector3.new(7.2, 4.8, 12),
		Body = "Cabriolet",
		BodyColor = Color3.fromRGB(232, 122, 164),
		TrimColor = Color3.fromRGB(250, 236, 222),
		FenderColor = Color3.fromRGB(214, 98, 144),
		Topper = "Bow",
		Face = {
			Eyes = {
				Kind = "Open",
				Width = 1.05,
				Height = 1.15,
				Iris = Color3.fromRGB(128, 92, 190),
				Pupil = 0.6,
				Droop = 0.22,
				Tilt = -0.16,
				Lid = Color3.fromRGB(196, 104, 178),
				HasLashes = true,
			},
			EyeSize = 1.8,
			EyeSpread = 0.3,
			EyeHeight = 0,
			Mouth = "Pout",
		},
		-- Better than most at everything, so spins and throws last longer for her.
		Stats = {
			DownhillSpeed = 51,
			UphillSpeed = 39,
			ReverseSpeed = 30,
			Acceleration = 34,
			Braking = 72,
			Grip = 5.2,
			DriftGrip = 1.9,
			TurnRadius = 14.5,
			TurnRate = 1.95,
			HighSpeedTurnRate = 0.98,
			UnsettledShare = 1.5,
		},
	},
}

local Module = {}

Module.Vehicles = VEHICLES
Module.Default = VEHICLES[1]

function Module.find(id: unknown): Vehicle?
	for _, vehicle in VEHICLES do
		if vehicle.Id == id then
			return vehicle
		end
	end
	return nil
end

return Module
