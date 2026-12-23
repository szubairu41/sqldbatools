-- Every number worth tuning lives here.
return {
	-- Rounds (seconds)
	Intermission = 15,
	RoundTime = 480,
	EndScreen = 8,
	HeadStart = 12, -- the Landlord sleeps this long at the start of a round

	-- Objective: batteries needed = clamp(BaseBatteries + players, Min, Max)
	BaseBatteries = 2,
	MinBatteries = 3,
	MaxBatteries = 7,
	ExtraBatteries = 2, -- spares in the house beyond what is needed

	-- Players
	Lives = 3,
	WalkSpeed = 14,
	SprintSpeed = 25,
	CarryMultiplier = 0.9,
	StaminaSeconds = 5,
	StaminaRegenSeconds = 9,
	SprintNoise = 75, -- how far away sprinting is heard, in studs
	HideLimit = 25, -- hide longer than this in one spot and you make noise
	HideNoise = 140,
	JarTime = 45, -- wriggle out alone after this long
	JarTimeNobodyFree = 8, -- shorter when no teammate can come for you
	FreedGrace = 4,

	-- The Landlord
	Giant = {
		Radius = 10,
		EyeHeight = 60,
		PatrolSpeed = 16,
		InvestigateSpeed = 19,
		ChaseSpeed = 21,
		SpeedPerBattery = 0.03, -- 3% faster for every battery installed
		TurnRate = 3,
		SightRange = 165,
		FlashlightSight = 1.35, -- your light is visible from further away
		SightHalfAngle = 58, -- degrees
		NoticeTime = 0.9, -- seconds in view before he is sure (less when close)
		Reach = 24,
		HideReach = 36, -- reach when he saw you climb into a hiding spot
		GrabTime = 0.4,
		LoseTime = 4,
		SearchTime = 12,
		CheckSpotChance = 0.2,
		HuntBias = 0.35, -- chance that a patrol heads towards somebody
	},

	-- Built-in engine sounds, used as placeholders so the game works with no uploads.
	-- Replace with "rbxassetid://<id>" from the Creator Store for real scares.
	Sounds = {
		GiantStep = { Id = "rbxasset://sounds/action_jump_land.mp3", Speed = 0.35, Volume = 3 },
		Heartbeat = { Id = "rbxasset://sounds/action_jump_land.mp3", Speed = 0.6, Volume = 0.8 },
		Jumpscare = { Id = "rbxasset://sounds/action_get_up.mp3", Speed = 0.3, Volume = 6 },
		Spotted = { Id = "rbxasset://sounds/action_get_up.mp3", Speed = 0.5, Volume = 3 },
		Pickup = { Id = "rbxasset://sounds/electronicpingshort.wav", Speed = 1, Volume = 0.6 },
		Wind = { Id = "rbxasset://sounds/action_falling.ogg", Speed = 0.4, Volume = 0.15 },
	},
}
