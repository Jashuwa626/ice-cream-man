--!strict

export type Phase =
	"Waiting"
	| "Countdown" -- in the lobby, until the match loads
	| "Intro"
	| "GetReady" -- three, two, one
	| "HeadStart"
	| "Live"
	| "Results"
export type Outcome = "GoldenScoop" | "DriverDefeated" | "RunnersDown" | "TimeUp" | "DriverLeft"

return {}
