local SLASHER = {}

SLASHER.Name = "Garry"
SLASHER.Aliases = {
	"Garry",
	"Garry",
	"Well, I do like Garry ...",
}
SLASHER.Class = SlashCo.SlasherClass.Garry
SLASHER.DangerLevel = SlashCo.DangerLevel.Garry
SLASHER.IsSelectable = true
SLASHER.Model = "models/slashco/slashers/garry/garry.mdl"
SLASHER.GasCanMod = 0
SLASHER.KillDelay = 1.5
SLASHER.ProwlSpeed = 150
SLASHER.Perception = 3.0
SLASHER.Eyesight = 3
SLASHER.KillDistance = 100
SLASHER.JumpscareDuration = 1.5
SLASHER.KillSound = "slashco/slasher/garry/jumpscare.ogg"
SLASHER.Description = "Garry_desc"
SLASHER.ProTip = "Garry_tip"
SLASHER.SpeedRating = "★☆☆☆☆"
SLASHER.EyeRating = "★★★★★"
SLASHER.DiffRating = "★★★★★"
SLASHER.AngerIncrease = 20
SLASHER.AngerPassiveDrain = -0.002
SLASHER.CustomBackgroundMusic = true

-- ALL OF THESE ARE ADDED ON TOP OF THE DEFAULT COOLDOWNS THAT YOU CAN FIND IN THE CONFIG BELOW
SLASHER.BendGasCooldown = 10
SLASHER.BendGeneratorCooldown = 30
SLASHER.GlobalTimeStopCooldown = 15

-- This controls the base cooldowns for all of Garry's abilities
SLASHER.Config = {
	Pass = {
		cooldown = 10,
	},
	Freeze = {
		cooldown = 15,
	},
	Bend = {
		cooldown = 30,
	},
	Kill = {
		cooldown = 5,
	}
}

local TimeStopEffect	-- Need this to control when timestop's visual effects should be active
local GarryNearby		-- Need this to control the volume of Garry's nearby ambience
local GarryPassing		-- Need this so we can disable/enable Garry's ambience accordingly
local prevprog = 0		-- Used to remove some lenience

-- This is just stolen from a gmod addon because getting a name change to work is kinda crazy ass
local PlayerMeta = FindMetaTable("Player")
local OriginalNick = PlayerMeta.Nick

function PlayerMeta:Nick()
	if not IsValid(self) then return "" end

	local customName = self:GetNW2String("PlayerName", "")

	if customName ~= "" then
		return customName
	end

	return OriginalNick(self)
end

function PlayerMeta:SetCustomName(name)
	self:SetNW2String("PlayerName", name)
end

function SLASHER.GetSpeed(slasher)
	if slasher:GetNW2Bool("GarryPassing") then
		return 400
	end

	if not slasher:GetInSlasherChaseMode() then
		return SLASHER.ProwlSpeed
	end

end

local function GarrySpawnSound()
	net.Start("GarrySpawn")
	net.Broadcast()
end
local function GarryNearbyFunc()
	net.Start("GarryNearby")
	net.Broadcast()
end
local function GarryStartTimeStopSound()
	net.Start("GarryStartTimeStopSound")
	net.Broadcast()
end
local function GarryTimeStopSound(ply)
	net.Start("GarryTimeStopSound")
	net.Send(ply)
end
local function GarryResumeTimeStopSound(ply)
	net.Start("GarryResumeTimeStopSound")
	net.Send(ply)
end
local function GarryStartTimeStopEffect(ply)
	net.Start("EnableGarryTimeStopEffect")
	net.Send(ply)
end
local function GarryStopTimeStopEffect(ply)
	net.Start("DisableGarryTimeStopEffect")
	net.Send(ply)
end
-- This'll allow us to print whatever chat messages we want with whatever colors, works like a charm for printing stuff that a normal "PrintMessage" wouldn't let us do
local function GarryMessage(...)
	if not SERVER then return end

	net.Start("GarryMessage")
		net.WriteTable({...})
	net.Broadcast()
end
-- It has to be done like this otherwise the slasher can't see the particle for some reason??
local function CreateTeleportParticle(ent)
	net.Start("CreateTeleportParticle")
		net.WriteVector(ent:WorldSpaceCenter())
	net.Broadcast()
end

local function GarryManipulateProgress()
	local garrycans = #ents.FindByClass("sc_garrycan")
	local generators = ents.FindByClass("sc_generator")
	local gasPerGen = SlashCo.GetGasCansPerGenerator()
	generators.CansRemaining = math.Clamp((generators.CansRemaining or gasPerGen) - 1, 0, gasPerGen)
	if table.IsEmpty(generators) then
		return
	end

	local random = math.random(1, #generators)
	generators[random]:ChangeCanProgress(-1)
end

local function GarryBendGenerator(gen)
	if not IsValid(gen) then return end
	local generators = ents.FindByClass("sc_generator")
	local infoGenerators = ents.FindByClass("info_sc_generator")

	if #generators == 0 or #infoGenerators == 0 then return end

	for i = #infoGenerators, 2, -1 do
		local j = math.random(i)
		infoGenerators[i], infoGenerators[j] = infoGenerators[j], infoGenerators[i]
	end

	for _, infoGenerator in ipairs(infoGenerators) do
		if not IsValid(infoGenerator) then continue end

		-- Don't teleport to the same location LOL
		if gen:GetPos():DistToSqr(infoGenerator:GetPos()) < 50 * 50 then continue end

		local occupied = false

		for _, otherGenerator in ipairs(ents.FindByClass("sc_generator")) do
				if not IsValid(otherGenerator) or otherGenerator == gen then continue end

			if otherGenerator:GetPos():DistToSqr(infoGenerator:GetPos()) < 50 * 50 then
				occupied = true
				break
			end
		end

		if occupied then continue end

		gen:SetPos(infoGenerator:GetPos())
		gen:SetAngles(infoGenerator:GetAngles())

		break
	end
end

-- Do it differently here since it doesn't matter
local function GarryBendHelicopter()
	local helicopters = ents.FindByClass("sc_helicopter")
	local infohelicopters = ents.FindByClass("info_sc_helicopter")

	for i = #infohelicopters, 2, -1 do
		local j = math.random(i)
		infohelicopters[i], infohelicopters[j] = infohelicopters[j], infohelicopters[i]
	end

	local occupied = {}

	for _, helicopter in ipairs(helicopters) do
		if not IsValid(helicopter) then continue end

		for _, infohelicopter in ipairs(infohelicopters) do
			if helicopter:GetPos():DistToSqr(infohelicopter:GetPos()) < 50 * 50 then
				occupied[infohelicopter] = true
			end
		end
	end

	for _, helicopter in ipairs(helicopters) do
		if not IsValid(helicopter) then continue end

		for _, infohelicopter in ipairs(infohelicopters) do
			if occupied[infohelicopter] then continue end

			occupied[infohelicopter] = true

			helicopter:SetPos(infohelicopter:GetPos())
			helicopter:SetAngles(infohelicopter:GetAngles())

			break
		end
	end
end

local mat = Material("lights/white")
local function targetPaint(ply)
	if not IsValid(ply) then return end

	cam.Start3D()
	render.MaterialOverride(mat)
	render.SetColorModulation(1, 0, 0)

	ply:DrawModel()

	render.SetColorModulation(1, 1, 1)
	render.MaterialOverride("")
	cam.End3D()
end

local function GarryDuality()
	local slashers = team.GetPlayers(TEAM_SLASHER)

	if #slashers < 2 then return end
	for _, slashersactive in ipairs(slashers) do
		SetGlobal2Bool("DualityActive", true)
	end
	local voicelines = {
			"Hm...there appears to be someone else other than me in here, let's make this fair",
			"Let's make this fair",
			"This is quite unexpected, I'll make this fair"
		}
	GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
end

hook.Add("PreDrawHalos", "DualityActive", function(slasher)
	local slashers = team.GetPlayers(TEAM_SLASHER)
	if #slashers < 2 then return end
	if not GetGlobal2Bool("DualityActive") then return end

	for i, ply in ipairs(slashers) do
		if i > 1 then continue end

		if IsValid(ply) and ply:Alive() then
			halo.Add({ply}, Color(255, 0, 0), 2, 2, 1, true, true)
		end
	end

end)

-- Holy fucking networking
if SERVER then
	game.AddParticles("particles/drg_engineer.pcf")
	util.AddNetworkString("GarrySpawn")
	util.AddNetworkString("GarryNearby")
	util.AddNetworkString("GarryMessage")
	util.AddNetworkString("GarryStartTimeStopSound")
	util.AddNetworkString("GarryTimeStopSound")
	util.AddNetworkString("GarryResumeTimeStopSound")
	util.AddNetworkString("EnableGarryTimeStopEffect")
	util.AddNetworkString("DisableGarryTimeStopEffect")
	util.AddNetworkString("CreateTeleportParticle")
end

if CLIENT then
	game.AddParticles("particles/drg_engineer.pcf")
	net.Receive("GarrySpawn", function()
			sound.PlayFile("sound/friends/friend_join.wav", "noplay", function(channel)
			if IsValid(channel) then
				channel:SetVolume(2)
				channel:Play()
			end
		end)
	end)
	net.Receive("GarryNearby", function()
			sound.PlayFile("sound/slashco/slasher/garry/garry_close.ogg", "noplay", function(channel)
			if IsValid(channel) then
				GarryNearby = channel
				GarryNearby:EnableLooping(true)
				GarryNearby:SetVolume(0)
				GarryNearby:Play()
			end
		end)
	end)
	net.Receive("GarryStartTimeStopSound", function()
			sound.PlayFile("sound/slashco/slasher/garry/timestoppre.ogg", "noplay", function(channel)
			if IsValid(channel) then
				channel:SetVolume(2)
				channel:Play()
			end
		end)
	end)
	net.Receive("GarryTimeStopSound", function()
			sound.PlayFile("sound/slashco/slasher/garry/timestopplayer.ogg", "noplay", function(channel)
			if IsValid(channel) then
				channel:SetVolume(1)
				channel:Play()
			end
		end)
	end)
	net.Receive("GarryResumeTimeStopSound", function()
			sound.PlayFile("sound/slashco/slasher/garry/timeresume.ogg", "noplay", function(channel)
			if IsValid(channel) then
				channel:SetVolume(1)
				channel:Play()
			end
		end)
	end)
	net.Receive("EnableGarryTimeStopEffect", function()
		TimeStopEffect = true
	end)
	net.Receive("DisableGarryTimeStopEffect", function()
		TimeStopEffect = false
	end)
	net.Receive("GarryMessage", function()
		local message = net.ReadTable()
			for i, part in ipairs(message) do
				if istable(part) and isstring(part.translationKey) then
					local key = part.translationKey
					local lang = SlashCo.LangTable
					message[i] = (lang and lang[key]) or key
				end
			end	
		chat.AddText(unpack(message))
	end)
	net.Receive("CreateTeleportParticle", function()
		local pos = net.ReadVector()
		ParticleEffect("wrenchmotron_teleport_beam",pos,angle_zero)
	end)
end

function SLASHER.OnSpawn(slasher)
	SetGlobal2Bool("DualityActive", false)
	slasher:SetCanKill(true) -- Kind of a necessity otherwise he can't do shit lol
	------------------------------------------- All of these are for debugging so they shouldn't matter
	slasher:SetNW2Bool("GarryPassing", false)
	slasher:SetNW2Bool("FreezeHelicopter", false)
	slasher:SetNW2Bool("NoLenience", false)
	slasher:SetNW2Bool("IsTimeStopping", false)
	-------------------------------------------
	slasher:SetCustomName("Garry") -- Fancy player name change, doesn't affect chat but survivors can't see what slashers type anyway
	GarryMessage(Color(162, 255, 162), "Garry has joined the game") -- Prints a very believable but fake message in the chat
	GarrySpawnSound()	-- Plays a sound globally
	GarryNearbyFunc()	-- Plays a passive ambience song similar to Postal Dude, except here it's not directional
	-- Try to call it with a delay, it sometimes fails to successfully grab the other slasher, might be because it's calling before the other slasher spawns
	timer.Simple(1.5, function()
		GarryDuality() -- Checks for duality/triality/nightmare/sex
	end)
	SlashCo.AudioSystem.EnableBackgroundMusic()
	SlashCo.AudioSystem.SetBackgroundMusic("slashco/slasher/garry/phase_1.ogg", 1.0)	-- cool music
	SlashCo.AddSlasherAnger(slasher, 100)

	slasher.MainCooldown = 0
	slasher.StunCount = 0
	slasher.TimeStopCooldown = 0
end

function SLASHER.OnTickBehaviour(slasher)
	local MainCD = slasher.MainCooldown or 0 -- kill cooldown

	local final_eyesight = SLASHER.Eyesight
	local final_perception = SLASHER.Perception

	if MainCD > 0 then
		slasher.MainCooldown = MainCD - FrameTime()
	end

	-- Some of Krazy's shit, don't touch ples
	if (slasher:GetNW2Float("PassCooldown") > 0) then slasher:SetNW2Float("PassCooldown", slasher:GetNW2Float("PassCooldown") - FrameTime()) end
	if (slasher:GetNW2Float("FreezeCooldown") > 0) then slasher:SetNW2Float("FreezeCooldown", slasher:GetNW2Float("FreezeCooldown") - FrameTime()) end
	if (slasher:GetNW2Float("BendCooldown") > 0) then slasher:SetNW2Float("BendCooldown", slasher:GetNW2Float("BendCooldown") - FrameTime()) end
	if (slasher:GetNW2Float("KillCooldown") > 0) then slasher:SetNW2Float("KillCooldown", slasher:GetNW2Float("KillCooldown") - FrameTime()) end
	slasher:SetNW2Bool("CanPass", slasher:GetNW2Float("PassCooldown") <= 0)
	slasher:SetNW2Bool("CanBend", slasher:GetNW2Float("BendCooldown") <= 0)
	slasher:SetNW2Bool("CanFreeze", slasher:GetNW2Float("FreezeCooldown") <= 0)
	slasher:SetNW2Bool("CanKill", slasher:GetNW2Float("KillCooldown") <= 0)

	-- Garry's power relies on his lenience, so it (the drain) has to be very slow
	SlashCo.AddSlasherAnger(slasher, SLASHER.AngerPassiveDrain)

	local anger = SlashCo.GetSlasherAnger(slasher)

	if slasher:GetNW2Int("GarryLenience") ~= math.floor(anger) then
		slasher:SetNW2Int("GarryLenience", math.floor(anger))
	end
	
	-- Have all of this happen whenever his lenience is 0
	if slasher:GetNW2Int("GarryLenience") <= 0 then
		slasher:SetNW2Bool("NoLenience", true)
		SLASHER.AngerPassiveDrain = -0.1

		if not slasher:GetNW2Bool("AlreadyReachedLenience") then
			SlashCo.AudioSystem.SetBackgroundMusic("slashco/slasher/garry/phase_2.ogg", 2.0)
			slasher:SlasherHudFunc("ShakeControl", "R")
			local voicelines = {
					"All good things come to an end",
					"My lenience has ran out",
					"No more holding back"
				}
			GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
			slasher:SetNW2Bool("AlreadyReachedLenience", true)
		end
	end

	local roundprog = SlashCo.CurRound.GameProgress or 0
	if roundprog ~= prevprog then
		if roundprog > prevprog then
			SlashCo.AddSlasherAnger(slasher, -10)
		end
		prevprog = roundprog
	end

	slasher:SetEyeSight(final_eyesight)
	slasher:SetPerception(final_perception)

	local garryclone = ents.FindByClass("sc_garryclone")
	for _, ent in ipairs(garryclone) do
		-- We also need an owner check here, we preferably don't want to control another person's abilities lmao
		local owner = ent:GetOwner()
		ent:CallOnRemove("GarryRemoved", function()
			-- Only do all of these if the Garry clone from the "pass" ability gets removed
			if ent:GetName() == "PassGarryClone" then
				SlashCo.AudioSystem.PlaySound({
				soundPath = "slashco/slasher/garry/teleport" .. math.random(1, 3) .. ".ogg",
				identifier = "GarryTeleport" .. math.random(1, 3),
				minDistance = 1000,
				maxDistance = 2000,
				entity = owner,
				volume = 2,
				fadeIn = 0,
				})
				owner:SetNW2Bool("GarryPassing", false)
				owner:SetImpervious(false)
				owner:DrawShadow(true)
				owner:SetVisible(true)
				owner:SetNW2Float("PassCooldown", SLASHER.Config.Pass.cooldown)
			end
		end)
	end
end

function SLASHER.OnPrimaryFire(slasher, target)
	if slasher:GetNW2Bool("GarryStunned") then return end
	if slasher:GetNW2Bool("GarryBending") then return end
	if slasher:GetNW2Bool("GarryPassing") then
		slasher:ChatPrint("I can't do that while incorporeal.")
		SlashCo.AudioSystem.PlaySound({
			soundPath = "friends/message" .. ".wav",
			identifier = "GarryNoKill",
			minDistance = 1000,
			maxDistance = 2000,
			entity = slasher,
			volume = 2,
			fadeIn = 0,
			sendToEntity = slasher
		})
	return end
	if not slasher:GetNW2Bool("CanKill") then return end
	if slasher.MainCooldown > 0.01 then return end

	if not IsValid(target) or not target:IsPlayer() then return end
	if target:Team() ~= TEAM_SURVIVOR then return end

	SlashCo.Jumpscare(slasher, target)
end

function SLASHER.OnSecondaryFire(slasher)
	if not slasher:GetNW2Bool("CanPass") then return end -- Used as a cooldown for Pass
	if slasher:GetNW2Bool("GarryStunned") then return end
	------------------------------------------------------ Obviously don't let players use Pass while using Timestop
	if slasher:GetNW2Bool("IsTimeStopping") then
		slasher:ChatPrint("I'm freezing time right now, I can't do that.")
			SlashCo.AudioSystem.PlaySound({
			soundPath = "friends/message" .. ".wav",
			identifier = "GarryPassFail",
			minDistance = 1000,
			maxDistance = 2000,
			entity = slasher,
			volume = 2,
			fadeIn = 0,
			sendToEntity = slasher
		})
	return end
		--------------------------------------------------
		slasher:SlasherHudFunc("ShakeControl", "RMB")
		-- Spawn Garry clone
		local garryclone = ents.Create("sc_garryclone")
		-- Check if we're Passing
		if not slasher:GetNW2Bool("GarryPassing") then
			CreateTeleportParticle(slasher)
			slasher:SetNW2Bool("GarryPassing", true)
			GarryPassing = true
			garryclone:SetPos(slasher:LocalToWorld(Vector(0, 0, 0)))
			garryclone:SetAngles(slasher:GetAngles())
			garryclone:SetOwner(slasher)
			garryclone:Spawn()
			garryclone:Activate()
			garryclone:SetName("PassGarryClone") -- VERY IMPORTANT TO GIVE IT A NAME, we need to differentiate it from other Garry clones
			-- Set player stuff
			slasher:SetImpervious(true)
			slasher:DrawShadow(false)
			slasher:SetVisible(false)
		local idx = math.random(1, 3)
		SlashCo.AudioSystem.PlaySound({
			soundPath = "slashco/slasher/garry/teleport" .. idx .. ".ogg",
			identifier = "GarryTeleport" .. idx,
			minDistance = 1000,
			maxDistance = 2000,
			entity = slasher,
			volume = 2,
			fadeIn = 0,
		})
		-- Check if we're getting out of Pass
		else if slasher:GetNW2Bool("GarryPassing") then
			for _, survivors in ipairs(team.GetPlayers(TEAM_SURVIVOR)) do
				-- If his lenience empties, buff his range
				if slasher:GetNW2Bool("NoLenience") then
					if slasher:GetPos():Distance(survivors:GetPos()) <= 350 then
						slasher:ChatPrint("I'm too close to a player, I need to move away.")
						SlashCo.AudioSystem.PlaySound({
						soundPath = "friends/message" .. ".wav",
						identifier = "GarryTooClose",
						minDistance = 1000,
						maxDistance = 2000,
						entity = slasher,
						volume = 2,
						fadeIn = 0,
						sendToEntity = slasher
					})
					return end
				-- If his lenience doesn't empty, use default range
				else
					if slasher:GetPos():Distance(survivors:GetPos()) <= 500 then
						slasher:ChatPrint("I'm too close to a player, I need to move away.")
						SlashCo.AudioSystem.PlaySound({
						soundPath = "friends/message" .. ".wav",
						identifier = "GarryTooClose",
						minDistance = 1000,
						maxDistance = 2000,
						entity = slasher,
						volume = 2,
						fadeIn = 0,
						sendToEntity = slasher
					})
					return end
				end
			end
			slasher:SetImpervious(false)
			slasher:DrawShadow(true)
			slasher:SetVisible(true)
			-- We only want to delete the clone that gets manually spawned by the player, anything else that spawns should have infinite lifetime unless it hits a player.
			for i, npc in ipairs( ents.FindByClass("sc_garryclone") ) do
				-- Normally you wouldn't need an owner check, however because duality exists, or hell, triality, you do have to check for the owner
				local owner = npc:GetOwner()
				if npc:GetName() == "PassGarryClone" and owner == slasher then -- Check by name given earlier AND by owner, so in the event that there's 2 garries, the clones are removed accordingly
					npc:Remove()
					SafeRemoveEntity(npc)
					for _, survivors in ipairs(team.GetPlayers(TEAM_SURVIVOR)) do
						survivors:Freeze(false)
					end
				end
			end
			slasher:SetNW2Bool("GarryPassing", false)
			GarryPassing = false
			slasher:SetNW2Float("PassCooldown", SLASHER.Config.Pass.cooldown) -- Set cooldown after ending ability
			slasher:SetNW2Float("KillCooldown", 1.5) -- Add a short kill cooldown
			slasher:SetNW2Float("FreezeCooldown", 0.5) -- Add a short freeze cooldown
			CreateTeleportParticle(slasher)
		end
	end

end

function SLASHER.OnMainAbilityFire(slasher)
	if slasher:GetNW2Bool("GarryStunned") then return end
	if not slasher:GetNW2Bool("CanFreeze") then return end -- Used as a cooldown for Freeze
	if slasher:GetNW2Bool("IsTimeStopping") then return end

	if not slasher:GetNW2Bool("GarryPassing") then

		local trace = util.TraceLine({
			start = slasher:GetShootPos(),
			endpos = slasher:GetShootPos() + slasher:GetAimVector() * 500,
			filter = slasher
		})
		local dumbass = false
		if not slasher:GetNW2Bool("NoLenience") then
			for _, survivors in ipairs(team.GetPlayers(TEAM_SURVIVOR)) do
				if not IsValid(survivors) then continue end

				if slasher:GetPos():DistToSqr(survivors:GetPos()) <= 500 * 500 then
					dumbass = true
					break
				end
			end
			if not dumbass then
				slasher:ChatPrint("I need to get closer to a player.")
					SlashCo.AudioSystem.PlaySound({
					soundPath = "friends/message" .. ".wav",
					identifier = "GarryNoFreeze",
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
					sendToEntity = slasher
				})
			end
			if IsValid(trace.Entity) and trace.Entity:IsPlayer() and trace.Entity:Team() == TEAM_SURVIVOR then
				local voicelines = {
					"... I see you",
					"You're always welcome in my frozen world",
					"Take your time, you won't have much soon"
				}
				GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] }, Color(255, 255, 255), " " .. trace.Entity:Nick()) -- Need an artificial space here
				slasher:SetNW2Float("FreezeCooldown", SLASHER.Config.Freeze.cooldown)
				slasher:SlasherHudFunc("ShakeControl", "R")
				slasher:SetNW2Bool("IsTimeStopping", true)
				slasher:SetNW2Bool("AnimStartTimeStop", true)
				slasher:SetNW2Bool("GarryThirdperson", true)
				timer.Simple(0.05, function()
					slasher:SetNW2Bool("AnimStartTimeStop", false)
				end)
				timer.Simple(2.0, function()
					slasher:SetNW2Bool("GarryThirdperson", false)
				end)
				timer.Simple(4.45, function()
					slasher:SetNW2Bool("AnimTimeStop", true)
					timer.Simple(0.05, function()
						slasher:SetNW2Bool("AnimTimeStop", false)
					end)
				end)

				SlashCo.AudioSystem.PlaySound({
				soundPath = "slashco/slasher/garry/timestoppre.ogg",
				identifier = "GarryTimestopPre",
				minDistance = 1000,
				maxDistance = 2000,
				entity = slasher,
				volume = 2,
				fadeIn = 0,
				})
				timer.Simple(5.0, function()
					local voicelines = {
						"Silence",
						"All the time in the world",
						"I'll take my time coming after you"
					}
					GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
					if IsValid(trace.Entity) then
						trace.Entity:SetLaggedMovementValue(0)
						trace.Entity:Freeze(true)
						GarryStartTimeStopEffect(trace.Entity)
						SlashCo.AudioSystem.PlaySound({
						soundPath = "slashco/slasher/garry/timestopplayer.ogg",
						identifier = "GarryTimestopPlayer",
						minDistance = 1000,
						maxDistance = 2000,
						entity = trace.Entity,
						volume = 2,
						fadeIn = 0,
						})
					end
				end)
				timer.Simple(10.0, function()
					local voicelines = {
						"And the world exhales",
						"And the game resumes",
						"Get back to where you belong"
					}
					GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
					slasher:SetNW2Bool("IsTimeStopping", false)
					slasher:SetNW2Bool("AnimResumeTimeStop", true)
					slasher:SetNW2Bool("GarryThirdperson", true)
					timer.Simple(0.05, function()
						slasher:SetNW2Bool("AnimResumeTimeStop", false)
					end)
					timer.Simple(2.0, function()
						slasher:SetNW2Bool("GarryThirdperson", false)
					end)
					if IsValid(trace.Entity) then
						trace.Entity:SetLaggedMovementValue(1)
						trace.Entity:Freeze(false)
						GarryStopTimeStopEffect(trace.Entity)
						SlashCo.AudioSystem.PlaySound({
						soundPath = "slashco/slasher/garry/timeresume.ogg",
						identifier = "GarryTimeResume",
						minDistance = 1000,
						maxDistance = 2000,
						entity = trace.Entity,
						volume = 2,
						fadeIn = 0,
						})
					end
				end)
			elseif IsValid(trace.Entity) and trace.Entity:IsPlayer() and trace.Entity:Team() == TEAM_SLASHER then
				slasher:ChatPrint("That's one of the freaks.")
				SlashCo.AudioSystem.PlaySound({
					soundPath = "friends/message" .. ".wav",
					identifier = "GarryNoFreeze",
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
					sendToEntity = slasher
				})
			return end
		else -- USING TIMESTOP
			slasher:SetNW2Float("FreezeCooldown", SLASHER.Config.Freeze.cooldown + SLASHER.GlobalTimeStopCooldown)
			slasher:SlasherHudFunc("ShakeControl", "R")
			slasher:SetNW2Bool("IsTimeStopping", true)
			slasher:SetNW2Bool("AnimStartTimeStop", true)
			slasher:SetNW2Bool("GarryThirdperson", true)
			local voicelines = {
				"Hold that thought",
				"In five seconds I will stop time for everyone but me",
				"Time waits for no one, except for me"
			}
			GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
			timer.Simple(0.05, function()
				slasher:SetNW2Bool("AnimStartTimeStop", false)
			end)
			timer.Simple(2.0, function()
				slasher:SetNW2Bool("GarryThirdperson", false)
			end)
			timer.Simple(4.45, function()
				slasher:SetNW2Bool("AnimTimeStop", true)
				timer.Simple(0.01, function()
					slasher:SetNW2Bool("AnimTimeStop", false)
				end)
			end)
			GarryStartTimeStopSound()
			timer.Simple(5.0, function()
				local voicelines = {
					"Time has stopped moving",
					"Everything stands still... except me",
					"Time has frozen, except for me"
				}
				GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
				local slashers = {}
				for _, groupedentities in ipairs({team.GetPlayers(TEAM_SURVIVOR), team.GetPlayers(TEAM_SLASHER), ents.FindByClass("sc_gascan"), ents.FindByClass("sc_helicopter")}) do
					for _, entities in ipairs(groupedentities) do
						if entities:GetNW2String("Slasher") ~= "Garry" then	
							table.insert(slashers, entities)
						end
						-- Check for specific entities to avoid errors
						if IsValid(entities) then
							-- Freeze players
							if entities:IsPlayer() then
								entities:SetLaggedMovementValue(0)
								entities:Freeze(true)
								GarryStartTimeStopEffect(entities)
								GarryTimeStopSound(entities)
							-- Freeze fuel
							elseif entities:GetClass() == "sc_gascan" then
								entities:GetPhysicsObject():EnableMotion(false)
							-- Freeze the helicopter
							elseif entities:GetClass() == "sc_helicopter" then
								entities:SetNW2Bool("FreezeHelicopter", true)
							end
							-- We obviously don't want the original slasher to be frozen during his own ability
							slasher:Freeze(false)
							slasher:SetLaggedMovementValue(1)
							GarryStopTimeStopEffect(slasher)
							-- Freeze other irrelevant physics objects by using this nifty little function
							physenv.SetPhysicsPaused(true)
						end
					end
				end
			end)
			timer.Simple(10.0, function()
				local voicelines = {
					"Time has resumed",
					"Time flows once more",
					"Like nothing ever happened"
				}
				GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
				slasher:SetNW2Bool("IsTimeStopping", false)
				slasher:SetNW2Bool("AnimResumeTimeStop", true)
				slasher:SetNW2Bool("GarryThirdperson", true)
				timer.Simple(0.01, function()
					slasher:SetNW2Bool("AnimResumeTimeStop", false)
				end)
				timer.Simple(2.0, function()
					slasher:SetNW2Bool("GarryThirdperson", false)
				end)
				for _, groupedentities in ipairs({team.GetPlayers(TEAM_SURVIVOR), team.GetPlayers(TEAM_SLASHER), ents.FindByClass("sc_gascan"), ents.FindByClass("sc_helicopter")}) do
					for _, entities in ipairs(groupedentities) do
						if IsValid(entities) then
							if entities:IsPlayer() then
								entities:SetLaggedMovementValue(1)
								entities:Freeze(false)
								GarryStopTimeStopEffect(entities)
								GarryResumeTimeStopSound(entities)
							elseif entities:GetClass() == "sc_gascan" then
								entities:GetPhysicsObject():EnableMotion(true)
							elseif entities:GetClass() == "sc_helicopter" then
								entities:SetNW2Bool("FreezeHelicopter", false)
							end
							-- Unfreeze other physics objects
							physenv.SetPhysicsPaused(false)
						end
					end
				end
			end)	
		end
	else
		slasher:ChatPrint("I can't do that while incorporeal.")
		SlashCo.AudioSystem.PlaySound({
			soundPath = "friends/message" .. ".wav",
			identifier = "GarryNoFreeze",
			minDistance = 1000,
			maxDistance = 2000,
			entity = slasher,
			volume = 2,
			fadeIn = 0,
			sendToEntity = slasher
		})
	end
end
	

function SLASHER.OnSpecialAbilityFire(slasher, target)
	if slasher:GetNW2Bool("GarryStunned") then return end
	if slasher:GetNW2Bool("GarryPassing") then
		slasher:ChatPrint("I can't do that while incorporeal.")
		SlashCo.AudioSystem.PlaySound({
			soundPath = "friends/message" .. ".wav",
			identifier = "GarryNoBend",
			minDistance = 1000,
			maxDistance = 2000,
			entity = slasher,
			volume = 2,
			fadeIn = 0,
			sendToEntity = slasher
		})
		return end
	if not slasher:GetNW2Bool("CanBend") then return end -- Used as a cooldown for Bend
	if slasher:GetPos():Distance(target:GetPos()) >= 80 then return end -- Distance too far, return
	if target:GetClass() ~= "sc_gascan" and target:GetClass() ~= "sc_generator" and target:GetClass() ~= "sc_helicopter" and not target:IsPlayer() then return end -- Only be allowed to bend these particular entities

	local trace = util.TraceLine({
			start = slasher:GetShootPos(),
			endpos = slasher:GetShootPos() + slasher:GetAimVector() * 500,
			filter = slasher
		})

	if IsValid(trace.Entity) and trace.Entity == target then
		slasher:SetNW2Bool("GarryBending", true)
		if trace.Entity:GetClass() == "sc_generator" then
			if slasher:GetNW2Int("GarryLenience") > 16 then -- Too much lenience, return
				slasher:ChatPrint("Not yet. I'm very lenient. I'll come back to this at 15% leniency.")
					SlashCo.AudioSystem.PlaySound({
					soundPath = "friends/message" .. ".wav",
					identifier = "GarryTooLenient",
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
					sendToEntity = slasher
				})
			return end
			-- Animation shenanigans
			slasher:SetNW2Float("BendCooldown", SLASHER.Config.Bend.cooldown + SLASHER.BendGeneratorCooldown)
			slasher:SetNW2Bool("AnimBendingGenerator", true)
			slasher:SetNW2Bool("GarryThirdperson", true)
			slasher:Freeze(true)
			timer.Simple(0.1, function()
				slasher:SetNW2Bool("AnimBendingGenerator", false)
			end)
			timer.Simple(3.0, function()
					local idx = math.random(1, 3)
					SlashCo.AudioSystem.PlaySound({
					soundPath = "slashco/slasher/garry/teleport" .. idx .. ".ogg",
					identifier = "GarryTeleport" .. idx,
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
				})
				CreateTeleportParticle(target)
				GarryBendGenerator(target) -- Teleport a generator to a different gen spot
				slasher:SetNW2Bool("GarryThirdperson", false)
				slasher:Freeze(false)
				slasher:SetNW2Bool("GarryBending", false)
				if not slasher:GetNW2Bool("NoLenience") then
					SlashCo.AddSlasherAnger(slasher, 25) -- Give lenience if we haven't reached 0 yet
				end
			end)
		end
		if trace.Entity:GetClass() == "sc_gascan" then
			if slasher:GetNW2Int("GarryLenience") > 70 then 
				slasher:ChatPrint("Not yet. I'm very lenient. I'll come back to this at 70% leniency.")
					SlashCo.AudioSystem.PlaySound({
					soundPath = "friends/message" .. ".wav",
					identifier = "GarryTooLenient",
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
					sendToEntity = slasher
				})
			return end
			slasher:SetNW2Float("BendCooldown", SLASHER.Config.Bend.cooldown + SLASHER.BendGasCooldown)
			slasher:SetNW2Bool("AnimBendingGas", true)
			slasher:SetNW2Bool("GarryThirdperson", true)
			slasher:Freeze(true)
			timer.Simple(0.1, function()
				slasher:SetNW2Bool("AnimBendingGas", false)
			end)
			timer.Simple(1.5, function()
					local idx = math.random(1, 3)
					SlashCo.AudioSystem.PlaySound({
					soundPath = "slashco/slasher/garry/teleport" .. idx .. ".ogg",
					identifier = "GarryTeleport" .. idx,
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
				})
				local startPos = trace.Entity:WorldSpaceCenter()
				local garrycan = SlashCo.CreateItem("sc_garrycan", startPos, Angle(0, 0, 0)) -- Spawn a "garrycan"
				if IsValid(trace.Entity) then
					trace.Entity:Remove()	-- Delet Gas
				end
				GarryManipulateProgress() -- Strip 1 progress from a random generator, can only happen twice
				slasher:SetNW2Bool("GarryThirdperson", false)
				slasher:Freeze(false)
				slasher:SetNW2Bool("GarryBending", false)
				if not slasher:GetNW2Bool("NoLenience") then
					SlashCo.AddSlasherAnger(slasher, 15)
				end
			end)
		end
		if trace.Entity:GetClass() == "sc_helicopter" then
			if slasher:GetNW2Bool("HelicopterUsed") then
				slasher:ChatPrint("I've done this once already.")
					SlashCo.AudioSystem.PlaySound({
					soundPath = "friends/message" .. ".wav",
					identifier = "GarryTooLenient",
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
					sendToEntity = slasher
				})
			return end
			slasher:SetNW2Float("BendCooldown", SLASHER.Config.Bend.cooldown)
			slasher:SetNW2Bool("AnimBendingGenerator", true)
			slasher:SetNW2Bool("GarryThirdperson", true)
			slasher:SetNW2Bool("HelicopterUsed", true)
			slasher:Freeze(true)
			timer.Simple(0.1, function()
				slasher:SetNW2Bool("AnimBendingGenerator", false)
			end)
			timer.Simple(3.0, function()
					local idx = math.random(1, 3)
					SlashCo.AudioSystem.PlaySound({
					soundPath = "slashco/slasher/garry/teleport" .. idx .. ".ogg",
					identifier = "GarryTeleport" .. idx,
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
				})
				CreateTeleportParticle(target)
				GarryBendHelicopter()
				slasher:SetNW2Bool("GarryThirdperson", false)
				slasher:SetNW2Bool("GarryBending", false)
				slasher:Freeze(false)
			end)
		end
		if trace.Entity:IsPlayer() then
			slasher:SetNW2Float("BendCooldown", SLASHER.Config.Bend.cooldown - 15)
			slasher:SetNW2Bool("AnimBendingRetard", true)
			slasher:SetNW2Bool("GarryThirdperson", true)
			slasher:Freeze(true)
			target:Freeze(true)
			timer.Simple(0.1, function()
				slasher:SetNW2Bool("AnimBendingRetard", false)
			end)
			timer.Simple(2.5, function()
					local idx = math.random(1, 3)
					SlashCo.AudioSystem.PlaySound({
					soundPath = "slashco/slasher/garry/teleport" .. idx .. ".ogg",
					identifier = "GarryTeleport" .. idx,
					minDistance = 1000,
					maxDistance = 2000,
					entity = slasher,
					volume = 2,
					fadeIn = 0,
				})
				local hpafter = target:Health() / 1.33
				target:SetHealth(hpafter)
				CreateTeleportParticle(target)
				target:RandomTeleport()
				slasher:SetNW2Bool("GarryThirdperson", false)
				slasher:SetNW2Bool("GarryBending", false)
				slasher:Freeze(false)
				target:Freeze(false)
			end)
			if target:Team() == TEAM_SURVIVOR then
				local randomdrain = math.random(1,5)
				SlashCo.AddSlasherAnger(slasher, -randomdrain)
				timer.Simple(3.0, function()
					local garryclone = ents.Create("sc_garryclone")
					garryclone:SetPos(slasher:LocalToWorld(Vector(0, 0, 0)))
					garryclone:SetAngles(slasher:GetAngles())
					garryclone:SetOwner(slasher)
					garryclone:Spawn()
					garryclone:Activate()
				end)
			end
		end
	end
end

function SLASHER.OnHitByPocketSand(slasher, ply)
	-- whoever made that one perk can shove it up their ass
	slasher.StunCount = slasher.StunCount + 1
	local StunTime = math.max(1, 9 - (slasher.StunCount))
	slasher:SetNW2Bool("GarryStunned", true)
	slasher:Freeze(true)
	if slasher.StunCount == 1 then
		local voicelines = {
			"You've bought yourself more time, for now",
			"I see how it is",
			"Don't do that"
		}
		GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
	elseif slasher.StunCount == 2 then
		local voicelines = {
			"If you keep doing that, you'll regret it",
			"If you keep breaking the rules of the game, I'll break the rules of the game",
			"My patience for you is waning"
		}
		GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
	elseif slasher.StunCount == 5 then
		local voicelines = {
			"Well, you've asked for it",
			"Alright, time to stop playing fair",
			"I warned you"
		}
		GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), { translationKey = voicelines[math.random(1, #voicelines)] })
		GarryMessage(Color(255, 255, 255), "Garry: ", Color(255, 255, 255), "!slashco_garry_lenience 0")
		SlashCo.AddSlasherAnger(slasher, -100)
	end
	timer.Simple(StunTime, function()
		if not IsValid(slasher) then return end

		SlashCo.AddSlasherAnger(slasher, -5)
		slasher:SetNW2Bool("GarryStunned", false)
		slasher:Freeze(false)
		slasher:SetSlasherBlinded(false)
	end)
end
SLASHER.OnHitByBeerKeg = SLASHER.OnHitByPocketSand
SLASHER.OnHitByTeslaCoil = SLASHER.OnHitByPocketSand
SLASHER.OnHitByCocaCola = SLASHER.OnHitByPocketSand

function SLASHER.Animator(ply)
	local garry_stun = ply:GetNW2Bool("GarryStunned")
	local garry_generator_bend = ply:GetNW2Bool("AnimBendingGenerator")
	local garry_idiot_bend = ply:GetNW2Bool("AnimBendingRetard")
	local garry_gas_bend = ply:GetNW2Bool("AnimBendingGas")
	local garry_start_timestop = ply:GetNW2Bool("AnimStartTimeStop")
	local garry_timestop = ply:GetNW2Bool("AnimTimeStop")
	local garry_resume_timestop = ply:GetNW2Bool("AnimResumeTimeStop")

	if not garry_stun then
		ply.anim_antispam = false
	end

	if ply:IsOnGround() then
		ply.CalcIdeal = ACT_HL2MP_WALK
		ply.CalcSeqOverride = ply:LookupSequence("walk_all")
	else
		-- PLEASE DO NOT RENAME THIS TO AN ACTUAL REAL JUMP ANIMATION NAME
		-- For some GOD FORSAKEN REASON, the real "relaxed jump" animation is nowhere to be fucking found, that is unless-
		-- you make up your own jump animation name, anyway I hate working with animations die die die
		ply.CalcIdeal = ACT_JUMP_THISLITERALLYDOESNTFUCKINGEXIST
	end

	ply:SetPoseParameter("move_x", ply:GetVelocity():Length() / 100)

	if garry_generator_bend and (not ply.anim_antispam) then
		ply:SetPlaybackRate(1)
		ply:AddVCDSequenceToGestureSlot(6, ply:LookupSequence("garry_bend_generator"), 0, true)
		ply.anim_antispam = true
	end

	if garry_idiot_bend and (not ply.anim_antispam) then
		ply:SetPlaybackRate(1)
		ply:AddVCDSequenceToGestureSlot(6, ply:LookupSequence("garry_bend_employee"), 0, true)
		ply.anim_antispam = true
	end

	if garry_gas_bend and (not ply.anim_antispam) then
		ply:SetPlaybackRate(1)
		ply:AddVCDSequenceToGestureSlot(6, ply:LookupSequence("garry_bend_gascan"), 0, true)
		ply.anim_antispam = true
	end

	if garry_start_timestop and (not ply.anim_antispam) then
		ply:SetPlaybackRate(1)
		ply:AddVCDSequenceToGestureSlot(6, ply:LookupSequence("garry_timestop_timer_start"), 0, true)
		ply.anim_antispam = true
	end

	if garry_timestop and (not ply.anim_antispam) then
		ply:SetPlaybackRate(1)
		ply:AddVCDSequenceToGestureSlot(6, ply:LookupSequence("garry_timestop_timer_stop"), 0, true)
		ply.anim_antispam = true
	end

	if garry_resume_timestop and (not ply.anim_antispam) then
		ply:SetPlaybackRate(1)
		ply:AddVCDSequenceToGestureSlot(6, ply:LookupSequence("garry_timestop_timer_resume"), 0, true)
		ply.anim_antispam = true
	end

	if garry_stun then
		ply.CalcSeqOverride = ply:LookupSequence("stun")
		if not ply.anim_antispam then
			ply:SetCycle(0)
			ply.anim_antispam = true
		end
	end

	return ply.CalcIdeal, ply.CalcSeqOverride
end

GM = GM or GAMEMODE

function GM:UpdateAnimation(ply, velocity, maxseqgroundspeed)
	if ply:GetNW2String("Slasher") ~= "Garry" then return end
	self.BaseClass.UpdateAnimation(self, ply, velocity, maxseqgroundspeed)

	if velocity:Length2D() > 5 or ply:IsOnGround() then
		ply:SetPlaybackRate(0.75)
	else
		ply:SetPlaybackRate(1)
	end
end

function SLASHER.Thirdperson(ply)
	-- Instead of checking for everything manually, just have one boolean that lets you flexibly control what needs to put you into thirdperson
	return ply:GetNW2Bool("GarryThirdperson")
end

function SLASHER.Footstep(ply)
	if not ply:GetNW2Bool("GarryPassing") then
		local idx = math.random(1, 6)
		SlashCo.AudioSystem.PlaySound({
			soundPath = "npc/footsteps/hardboot_generic" .. idx .. ".wav",
			identifier = "GarryFootstep" .. idx,
			group = "SlasherFootstep",
			minDistance = 200,
			maxDistance = 400,
			entity = ply,
			volume = 1,
			fadeIn = 0,
		})
	end

	return true
end

-- Garry's Jumpscare
hook.Add("SlashCo:DrawHUD", SLASHER.Name .. "_Jumpscare", function()
	if GameData.LocalPlayer:GetSurvivorJumpscare() == SLASHER.ID then
		if GameData.LocalPlayer.garry_f == nil then
			GameData.LocalPlayer.garry_f = 0
		end
		GameData.LocalPlayer.garry_f = GameData.LocalPlayer.garry_f + (FrameTime() * 27)
		if GameData.LocalPlayer.garry_f > 35 then
			return
		end

		local Overlay = Material("slashco/ui/overlays/jumpscare_garry")
		Overlay:SetInt("$frame", math.floor(GameData.LocalPlayer.garry_f))

		surface.SetDrawColor(255, 255, 255, 255)
		surface.SetMaterial(Overlay)
		surface.DrawTexturedRect(0, 0, ScrW(), ScrH())

	else
		GameData.LocalPlayer.garry_f = nil
	end
end)

-- All of the thanks and credit for having an actual functioning hud with cooldowns goes to Krazy
if CLIENT then
	function SLASHER.InitHud(_, hud)
	hud:SetAvatar(Material("slashco/ui/icons/slasher/garry"))
	hud:SetTitle("Garry")

	local iconTable = {
	old = Material("slashco/ui/icons/slasher/garry_freeze"),
	new = Material("slashco/ui/icons/slasher/garry_timestop"),
}

	local handleCooldowns = {
			{
				key = "F",
				controlName = "bend",
				netVarCD = "BendCooldown",
				netVarTie = "CanBend",
				icon = Material("slashco/ui/icons/slasher/garry_bend"),
			},
			{
				key = "R",
				controlName = "freeze",
				netVarCD = "FreezeCooldown",
				netVarTie = "CanFreeze",
				icon = Material("slashco/ui/icons/slasher/garry_freeze"),
			},
			{
				key = "RMB",
				controlName = "pass",
				netVarCD = "PassCooldown",
				netVarTie = "CanPass",
				icon = Material("slashco/ui/icons/slasher/garry_pass"),
			},
			{
				key = "LMB",
				controlName = "kill survivor",
				netVarCD = "KillCooldown",
				netVarTie = "CanKill",
				icon = Material("slashco/ui/icons/slasher/garry_generic"),
			}
		}

		for _, control in pairs(handleCooldowns) do
			hud:AddControl(control.key, "", control.icon)
			hud:TieControl(control.key, control.netVarTie, false, true, nil)
		end

		local slasher = GameData.LocalPlayer

		-- This is mainly used to update the hud for the cooldowns

		function hud.AlsoThink()
			for _, control in ipairs(handleCooldowns) do
				local cooldown = math.max(slasher:GetNW2Float(control.netVarCD, 0), slasher:GetNW2Float("globalCooldown", 0))

				hud:SetControlText(control.key, (cooldown <= 0) and SlashCo.LangTable[control.controlName] or string.format( "[ %.1f ] %s", cooldown, SlashCo.LangTable[control.controlName]))
				if slasher:GetNW2Bool("NoLenience") then
					handleCooldowns[2].controlName = "timestop"
					handleCooldowns[2].icon = Material("slashco/ui/icons/slasher/garry_timestop")
					hud:SetControlIcon(handleCooldowns[2].key, handleCooldowns[2].icon)
				end
			end
		end

		hud:AddMeter("lenience", 100, "", nil, true)
		hud:TieMeterInt("lenience", "GarryLenience")
		hud:SetMeterColors("lenience", Color(200, 200, 200), Color(200, 200, 200))

	end
end

function SLASHER.DrawHUD(localPly)
	local survivors = team.GetPlayers(TEAM_SURVIVOR)
	if #survivors <= 1 then return end
	for _, survivorsalive in ipairs(survivors) do
		if localPly:GetPos():Distance(survivorsalive:GetPos()) <= 200 then
			continue
		end

		targetPaint(survivorsalive)
	end
end

-- Every important hook should be down here, if possible
-- Add a fancy screen effect if you get timestopped
hook.Add("RenderScreenspaceEffects", "TimeStopEffect", function()
	if not TimeStopEffect then return end

	DrawColorModify({
		["$pp_colour_colour"] = 0,
		["$pp_colour_brightness"] = 0,
		["$pp_colour_contrast"] = 1.2,
		["$pp_colour_addr"] = 0,
		["$pp_colour_addg"] = 0,
		["$pp_colour_addb"] = 0,
		["$pp_colour_mulr"] = 0,
		["$pp_colour_mulg"] = 0,
		["$pp_colour_mulb"] = 0
	})
end)

-- Modify the footstep frequency to fit Garry's...and also don't be a fucking nitwit and don't forget to add a slasher string check
hook.Add("PlayerStepSoundTime", "SimpleCadence", function(ply, iType, walking)
	if ply:GetNW2String("Slasher") ~= "Garry" then return end
	return 750
end)


if CLIENT then
	hook.Add("Think", "GarryNearbyMusicVolume", function()
		local slasher = GameData.LocalPlayer

		if not IsValid(GarryNearby) then return end
		if not IsValid(slasher) then return end

		-- Mute music if you're team Garry- I mean team slasher
		if slasher:Team() == TEAM_SLASHER then
			GarryNearby:SetVolume(0)
			return
		end

		local closestDistance = math.huge

		for _, slashers in ipairs(team.GetPlayers(TEAM_SLASHER)) do
			if not IsValid(slashers) then continue end
			if slashers:GetNW2String("Slasher") ~= "Garry" then return end

			local distance = slasher:GetPos():Distance(slashers:GetPos())
			closestDistance = math.min(closestDistance, distance)
			if slashers:GetNW2Bool("GarryPassing", true) then
				GarryPassing = true
				break
			else
				GarryPassing = false
				break
			end
		end

		local maxDistance = 500

		local volume = math.Clamp(1 - (closestDistance / maxDistance), 0, 1)

		if GarryPassing then
			GarryNearby:SetVolume(0)
		else	
			GarryNearby:SetVolume(volume)
		end
	end)
end

-- Outline relevant items for Garry if he's close enough
function SLASHER.PreDrawHalos()
	local slasher = GameData.LocalPlayer
	local nearby = {}

	for _, ent in ipairs(ents.FindByClass("sc_gascan")) do
		if not IsValid(ent) or ent == slasher then continue end

		if slasher:GetPos():DistToSqr(ent:GetPos()) <= 200 * 200 then
			table.insert(nearby, ent)
		end
	end
	for _, ent in ipairs(ents.FindByClass("sc_generator")) do
		if not IsValid(ent) or ent == slasher then continue end

		if slasher:GetPos():DistToSqr(ent:GetPos()) <= 200 * 200 then
			table.insert(nearby, ent)
		end
	end
	for _, survivors in ipairs(team.GetPlayers(TEAM_SURVIVOR)) do
		if not IsValid(survivors) then continue end

		if slasher:GetPos():DistToSqr(survivors:GetPos()) <= 200 * 200 then
			table.insert(nearby, survivors)
		end
	end

	halo.Add(nearby, Color(200, 200, 200), 2, 2, 1, true, true)
end

SlashCo.RegisterSlasher(SLASHER, "Garry")