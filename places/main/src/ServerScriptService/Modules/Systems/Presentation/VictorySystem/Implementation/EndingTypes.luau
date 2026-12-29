--!strict

const ShotClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/IntroSystem/SystemPackage/ShotClientService"
)

-- What a scene gets to work with.
export type Stage = {
	Folder: Folder, -- everything in it goes away with the scene
	IsStill: boolean, -- this player asked for less motion
	Runners: { Model }, -- copies of everybody who ran this round
	Shake: (amount: number) -> (),
	Flash: (seconds: number) -> (), -- one stark black and white frame, as in a cartoon
}

export type Scene = {
	Shots: { ShotClientService.Shot },
	Title: string,
	TitleAt: number,
	TitleSeconds: number,
	Voice: string,
	VoiceAt: number,
	Caption: string?,
	Update: (time: number, deltaTime: number) -> (),
	-- After the walk has set every joint for this frame.
	Pose: ((time: number) -> ())?,
	Stop: (() -> ())?,
}

return {}
