--!strict

-- Made by tools/sounds/place_sounds.py, in seconds.
const REGIONS: { [string]: NumberRange } = {
	ForestBed = NumberRange.new(0.120, 12.120),
	SeaBed = NumberRange.new(12.240, 24.240),
	CityBed = NumberRange.new(24.360, 36.360),
	LavaBed = NumberRange.new(36.480, 48.480),
	CricketBed = NumberRange.new(48.600, 60.600),
	CandyBed = NumberRange.new(60.720, 72.720),
	Songbird = NumberRange.new(72.840, 74.365),
	Cuckoo = NumberRange.new(74.485, 75.774),
	Woodpecker = NumberRange.new(75.894, 77.390),
	Gull = NumberRange.new(77.510, 79.436),
	BuoyBell = NumberRange.new(79.556, 83.115),
	Carousel = NumberRange.new(83.235, 86.137),
	Foghorn = NumberRange.new(86.257, 89.966),
	CableBell = NumberRange.new(90.086, 91.894),
	SeaLion = NumberRange.new(92.014, 93.787),
	Steam = NumberRange.new(93.907, 96.099),
	LavaBlub = NumberRange.new(96.219, 97.444),
	MountainGroan = NumberRange.new(97.564, 100.332),
	GoatBells = NumberRange.new(100.452, 102.712),
	Owl = NumberRange.new(102.832, 103.754),
	WindChimes = NumberRange.new(103.874, 106.866),
	MusicBox = NumberRange.new(106.986, 110.253),
	SodaFizz = NumberRange.new(110.373, 111.389),
}

return REGIONS
