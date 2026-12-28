--!strict

export type Surface = {
	Color: Color3,
	Material: Enum.Material,
}

export type ShopKind =
	"Pizza"
	| "Bakery"
	| "Surf"
	| "Toys"
	| "Arcade"
	| "Flowers"
	| "Records"
	| "Smoothies"
	| "Skate"
	| "Seafood"
	| "Market"
	| "Sourdough"
	| "Fortune"
	| "Chocolate"
	| "Books"
	| "Trolley"

export type HillTheme = {
	Id: string, -- clients pick the scenery by it
	Name: string,
	Style: "Forest" | "Beach" | "City" | "Volcano",
	BaseGround: Surface, -- around the start area
	BaseFloor: Surface,
	Grass: Surface,
	Road: Surface,
	CenterLine: Surface,
	EdgeLine: Surface,
	Hedge: Surface,
	HutFloor: Surface,
	Door: Surface,
	Summit: Surface,
	Goal: Surface,
	Bump: Surface,
	BumpStripe: Surface,
	-- Each hut takes the next flavor: its walls, then its scoop roof.
	HutWalls: { Color3 },
	HutScoops: { Color3 },
	HutGlass: Color3,
	-- For a street, bottom of the hill first.
	Shops: { { Name: string, Kind: ShopKind } },
	Sidewalk: Surface,
	Curb: Surface,
	Sauce: Color3,
	Brush: Color3, -- leaves over the trail mouths and in the flower beds
	Post: Surface, -- around the start area
}

return {}
