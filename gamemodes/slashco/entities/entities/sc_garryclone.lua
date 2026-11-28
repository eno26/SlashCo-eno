AddCSLuaFile()

local SlashCo = SlashCo

ENT.Base = "base_nextbot"
ENT.Type = "nextbot"
ENT.ClassName = "sc_garryclone"
ENT.Spawnable = true
ENT.PingType = "SLASHER"
ENT.PingExpiryTime = 5

function ENT:Initialize()
	self:SetModel("models/slashco/slashers/garry/garry.mdl")
	self:SetCollisionGroup(COLLISION_GROUP_PASSABLE_DOOR)
	local owner = self:GetOwner()

	if SERVER then
		self:StartActivity(ACT_HL2MP_IDLE) -- Don't T-Pose for a frame
	end

	self.CollideSwitch = 3
	self.AttackEngage = false
	self.LoseTargetDist = 1000	-- How far the enemy has to be before we lose them
	self.SearchRadius = 1000	-- How far to search for enemies
end

----------------------------------------------------
-- ENT:Get/SetEnemy()
-- Simple functions used in keeping our enemy saved
----------------------------------------------------
function ENT:SetEnemy(ent)
	self.Enemy = ent
end
function ENT:GetEnemy()
	return self.Enemy
end

----------------------------------------------------
-- ENT:HaveEnemy()
-- Returns true if we have an enemy
----------------------------------------------------
function ENT:HaveEnemy()
	local enemy = self:GetEnemy()

	if not IsValid(enemy) then
		return self:FindEnemy()
	end

	if not enemy:Alive() or enemy:Team() ~= TEAM_SURVIVOR then
		return self:FindEnemy()
	end

	return true
end

----------------------------------------------------
-- ENT:FindEnemy()
-- Returns true and sets our enemy if we find one
----------------------------------------------------
function ENT:FindEnemy()
	-- We don't want the normal search because the clones are always supposed to know your location...
	local closestEnemy
	local closestDistance = math.huge

	for _, v in ipairs(team.GetPlayers(TEAM_SURVIVOR)) do
		if v:IsPlayer() and v:Team() == TEAM_SURVIVOR then
			
			-- Gey distance
			local distance = self:GetPos():DistToSqr(v:GetPos())

			-- Check distance
			if distance < closestDistance then
				closestDistance = distance
				closestEnemy = v
			end
		end
	end
		-- ok
		self:SetEnemy(closestEnemy)

		return IsValid(closestEnemy)
	end

function ENT:RunBehaviour()
	while true do
		local owner = self:GetOwner()
		self:StartActivity(ACT_HL2MP_WALK)
		-- Lets use the above mentioned functions to see if we have/can find a enemy
		if not IsValid(self.AttackedPlayer) then
			if self:HaveEnemy() then
				-- Now that we have a enemy, the code in this block will run
				--self:SetSequence(self:LookupSequence("walk_all"))
				self.loco:FaceTowards(self:GetEnemy():GetPos())	-- Face our enemy
				--self:StartActivity(ACT_HL2MP_WALK)			-- Set the animation
				self.loco:SetDesiredSpeed(125)		-- Set the speed that we will be moving at. Don't worry, the animation will speed up/slow down to match
				local result = self:ChaseEnemy()

				if result == "failed" or result == "stuck" then
					self:SetEnemy(nil)
					self.GotStuck = true
					coroutine.wait(0.5)
				end					-- The new function like MoveToPos that will be looked at soon.
				--self:StartActivity( ACT_HL2MP_IDLE )			--We are done so go back to idle
				-- Now once the above function is finished doing what it needs to do, the code will loop back to the start
				-- unless you put stuff after the if statement. Then that will be run before it loops
			else
				-- Since we can't find an enemy, lets wander
				-- Its the same code used in Garry's test bot
				--self:SetSequence(self:LookupSequence("walk_all"))
				self:StartActivity( ACT_HL2MP_WALK )			-- Walk anmimation
				self.loco:SetDesiredSpeed(125)		-- Walk speed

				local pos = SlashCo.LocalizedTraceHullLocatorAdvanced(self, 100, 200, self.GotStuck and -20 or 150)
				self.GotStuck = nil
				if pos then
					local result = self:MoveToPos(pos, {
						draw = g_SlashCoDebug and GetConVar("developer"):GetBool(),
						maxage = 10,
						tolerance = 50,
						lookahead = 600
					}) -- Walk to a random place
					if result == "failed" then
						-- Needs to be delayed, otherwise the default cooldown will override this.
						-- We don't want to punish the player for shit map design or something out of their control, so we restore their cooldown
						timer.Simple(0.1, function()
							if IsValid(owner) then
								owner:SetNW2Float("PassCooldown", 1)
							end
						end)
						SlashCo.AudioSystem.EmitSound(self:GetPos(), "physics/body/body_medium_break" .. math.random(2, 4) .. ".wav")
						self:Remove()
					elseif result == "timeout" then
						self.GotStuck = true
					end

					coroutine.wait(0.05)
				else
					coroutine.wait(4)
				end -- Walk to a random place
				self:StartActivity( ACT_HL2MP_IDLE )
			end
		else
			--self:SetSequence(self:LookupSequence("attack"))
			self.loco:FaceTowards(self.AttackedPlayer:GetPos())	-- Face our enemy
			coroutine.wait(math.Rand(4, 12))
		end
		-- At this point in the code the bot has stopped chasing the player or finished walking to a random spot
		-- Using this next function we are going to wait 2 seconds until we go ahead and repeat it 
		--coroutine.wait(math.Rand( 0, 1 ))
	end
end

function ENT:ChaseEnemy(options)
	local options1 = options or {}
	local path = Path("Follow")
	local owner = self:GetOwner()
	path:SetMinLookAheadDistance(options1.lookahead or 300)
	path:SetGoalTolerance(options1.tolerance or 20)
	path:Compute(self, self:GetEnemy():GetPos())		-- Compute the path towards the enemy's position

	if not path:IsValid() then

	-- Needs to be delayed, otherwise the default cooldown will override this.
	timer.Simple(0.1, function()
		if IsValid(owner) then
			owner:SetNW2Float("PassCooldown", 1)
		end
	end)

	self:SetEnemy(nil)
	self.GotStuck = true
	self:Remove()

	return "failed"
end

	while path:IsValid() and self:HaveEnemy() do
		if path:GetAge() > 0.1 then
			-- Since we are following the player we have to constantly remake the path
			path:Compute(self, self:GetEnemy():GetPos()) -- Compute the path towards the enemy's position again
		end
		path:Update(self)								-- This function moves the bot along the path

		if options1.draw then
			path:Draw()
		end
		-- If we're stuck then call the HandleStuck function and abandon
		if self.loco:IsStuck() then
			self:HandleStuck()
			return "stuck"
		end

		coroutine.yield()
	end

	if IsValid(self.AttackedPlayer) then
		coroutine.yield()
	end

	return "ok"
end

function ENT:HandleStuck()
	self.GotStuck = true
	local lim = 1
	while true do
		if not self.loco:IsStuck() then
			self.loco:ClearStuck()
			return
		end

		local pos = VectorRand(-lim, lim)
		pos.z = math.random(45)
		local mins, maxs = self:GetCollisionBounds()

		local hullTrace = util.TraceHull({
			start = pos + self:GetPos(),
			endpos = pos + self:GetPos(),
			mins = mins,
			maxs = maxs,
			filter = self,
			mask = MASK_NPCSOLID
		})

		if g_SlashCoDebug then
			debugoverlay.Box(pos, mins, maxs, 1, Color(255, 0, 0))
			debugoverlay.Cross(pos + self:GetPos(), 40, 1, color_white, true)
		end

		if not hullTrace.Hit then
			self:SetPos(pos + self:GetPos())
			if self:IsInWorld() then
				break
			end
			lim = 0
		end

		--be less specific if it's not working out
		if lim == 40 and not hullTrace.HitNonWorld then
			self:SetPos(pos + self:GetPos())
			if self:IsInWorld() then
				break
			end
		end

		--[[
		if lim == 120 then
			self:EmitSound("physics/body/body_medium_break" .. math.random(2, 4) .. ".wav")
			self:Remove()
		end
		--]]

		coroutine.wait(0.05)
		lim = math.Clamp(lim + 0.5, 1, 120)
	end

	--SlashCo.AudioSystem.EmitSound(self, "physics/water/water_impact_hard" .. math.random(2) .. ".wav", 75, 0.1)
	self.loco:ClearStuck()
end

if CLIENT then
	function ENT:Draw()
		self:DrawModel()
	end

	return
end

function ENT:UpdateTransmitState()
	return TRANSMIT_ALWAYS
end

function ENT:Think()
	if self.CollideSwitch > 0 then
		self:SetNotSolid(true)
		self.CollideSwitch = self.CollideSwitch - FrameTime()
	elseif not self.SolidCooldown or CurTime() - self.SolidCooldown > 0.5 then
		local notSolid = false
		for _, v in ipairs(ents.FindInSphere(self:WorldSpaceCenter(), 40)) do
			if v ~= self and v.Smiley then
				notSolid = true
				break
			end
		end
		self:SetNotSolid(notSolid)
		self.SolidCooldown = CurTime()
	end

	local tr = util.TraceLine({
		start = self:GetPos() + Vector(0, 0, 50),
		endpos = self:GetPos() + self:GetForward() * 10000,
		filter = self
	})

	if IsValid(tr.Entity) and SlashCo.IsValidDoor(tr.Entity) and self:GetPos():Distance(tr.Entity:GetPos()) < 100 and
			not SlashCo.IsDoorOpen(tr.Entity) and (not self.UseCooldown or CurTime() - self.UseCooldown > 2) then

		tr.Entity:Use(self)
		self.UseCooldown = CurTime()
	end

	if not IsValid(self.AttackedPlayer) then
		if not self:HaveEnemy() then
			self:FindEnemy()
		end

		for _, v in ipairs(ents.FindInSphere(self:GetPos(), self.SearchRadius)) do
			if v:IsPlayer() and v:Team() == TEAM_SURVIVOR and v:GetPos():Distance(self:GetPos()) < 50 and tr.Entity == v then
				self.AttackedPlayer = v
				self.Enemy = nil
				v:TakeDamage(50, self, nil)
			end
		end
	else
		local attacked = self.AttackedPlayer
		attacked:Freeze(true)
		for _, slasher in ipairs(team.GetPlayers(TEAM_SLASHER)) do
			if not IsValid(slasher) then continue end
			if slasher:GetNW2String("Slasher") ~= "Garry" then continue end
			if not slasher:GetNW2Bool("GarryPassing") then
				attacked:Freeze(false)
			end
		end

		if self.AttackEngage == false then
			SlashCo.AudioSystem.PlaySound({
				soundPath = "slashco/slasher/garry/jumpscare" .. ".ogg",
				identifier = "GarryCloneAttack",
				minDistance = 700,
				maxDistance = 1240,
				looping = false,
				entity = self,
				volume = 1,
				fadeIn = 0,
			})

			timer.Simple(5, function()
				if not IsValid(attacked) then
					return
				end

				attacked:Freeze(false)
				if IsValid(self) then
					self:Remove()
				end
			end)

			self.AttackEngage = true
		end
	end
end

-- IMPORTANT DOGSHIT
function ENT:BodyUpdate()
	self:SetPlaybackRate(0.75)
	self:BodyMoveXY()
end