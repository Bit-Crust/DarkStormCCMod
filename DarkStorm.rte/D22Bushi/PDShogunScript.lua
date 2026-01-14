function Create(self)
	self.defaultMeleeKeyNum = 26
	self.meleeKey = nil
	for particle in MovableMan.Particles do
		if particle.PresetName == "DarkStorm Melee Key" then
			self.meleeKey = particle
		end
	end
	if not (MovableMan:ValidMO(self.meleeKey)) then
		self.meleeKey = CreateMOPixel("DarkStorm Melee Key")
		self.meleeKey.Pos = Vector(self.Pos.X, -10)
		MovableMan:AddParticle(self.meleeKey)
		print(
			"Melee Key Activated. Currently set to: "
				.. self.meleeKey.Mass
				.. '. Input this line to change key, replacing the * mark with the desired key number: for particle in MovableMan.Particles do if particle.PresetName == "DarkStorm Melee Key" then particle.Mass = *; end end'
		)
	end

	self.healTimer = Timer()
	self.healTime = 2000
	self.maxHealth = 100

	self.punchSpeed = 50
	self.minForce = 0
	self.maxForce = 3000
	self.punchForce = self.minForce
	self.chargeFactor = 20
	self.punch = nil
	self.punchOffset = Vector(0, -5)

	self.punchMeterOffset = Vector(6, -26)
	self.punchMeter = nil
	self.noPunchMeter = nil

	self.phase = 0

	self.maxPower = 50000
	self.currentPower = 50000
	self.powerRecharge = 75
	self.force = 50000

	self.momentumThreshold = 1000000
	self.threatThreshold = 75000
	self.angleThreshold = 45
	self.fieldRange = 100

	--create power meter
	self.meterOffset = Vector(6, -36)
	self.meter = CreateMOSParticle("D9PDS Power Meter")
	self.meter.Pos = self.Pos + self.meterOffset
	self.meter.Frame = self.meter.FrameCount - 1
	MovableMan:AddParticle(self.meter)
	--create area marker
	self.area = CreateMOSParticle("D9PDS Shogun Area Marker")
	self.area.Pos = self.Pos
	MovableMan:AddParticle(self.area)
end

function Update(self)
	if not (self:IsDead()) then
		--recharge
		if self.currentPower < self.maxPower then
			self.currentPower = self.currentPower + self.powerRecharge
			if self.currentPower > self.maxPower then
				self.currentPower = self.maxPower
			end
		end

		if self.healTimer:IsPastSimMS(self.healTime) then
			self.Health = self.Health + 1
			if self.Health > self.maxHealth then
				self.Health = self.maxHealth
			end
			self.healTimer = Timer()
		end

		--find every particle within the field's range and apply opposite force to it
		for particle in MovableMan.Particles do
			if
				particle.HitsMOs
				and particle.PresetName ~= "D4Punch Light"
				and particle.PresetName ~= "D4Punch Medium"
				and particle.PresetName ~= "D4Punch Heavy"
				and particle.PresetName ~= "D94CombatKnife Stab Graphic"
				and particle.PresetName ~= "D94CombatKnife Stab"
			then
				local avgx = particle.Pos.X - self.Pos.X
				local avgy = particle.Pos.Y - self.Pos.Y
				local dist = math.sqrt(avgx ^ 2 + avgy ^ 2)

				if dist <= self.fieldRange then
					local speed = math.sqrt(particle.Vel.X ^ 2 + particle.Vel.Y ^ 2)
					local particleMass = particle.Mass * 1000
					local momentum = speed * particleMass
					local threat = momentum * particle.Sharpness

					if threat > self.threatThreshold or momentum > self.momentumThreshold then
						local particleVel = Vector(particle.Vel.X * 2, particle.Vel.Y * 2)

						local targetID = SceneMan:CastMORay(particle.Pos, particleVel, -1, -1, false, 0)
						local targetRootID = MovableMan:GetRootMOID(targetID)
						local shouldDefend = false

						for actor in MovableMan.Actors do
							if actor.Team == self.Team then
								if targetRootID == actor.ID then
									shouldDefend = true
								end
							end
						end

						if shouldDefend then
							local appliedForce = 0
							if self.force > self.currentPower then
								appliedForce = self.currentPower
							else
								appliedForce = self.force
							end
							local newMomentum = momentum - appliedForce
							if newMomentum < 0 then
								newMomentum = 0
							end
							local newSpeed = newMomentum / particleMass
							particle.Vel.X = particle.Vel.X * (newSpeed / speed)
							particle.Vel.Y = particle.Vel.Y * (newSpeed / speed)

							local usedPower = momentum - newMomentum
							self.currentPower = self.currentPower - usedPower
							if self.currentPower < 0 then
								self.currentPower = 0
							end

							local spark = CreateAEmitter("D9PDS Spark Emitter")
							spark.Pos = particle.Pos
							MovableMan:AddParticle(spark)
						end
					end
				end
			end
		end
		for particle in MovableMan.Actors do
			if particle.HitsMOs then
				local avgx = particle.Pos.X - self.Pos.X
				local avgy = particle.Pos.Y - self.Pos.Y
				local dist = math.sqrt(avgx ^ 2 + avgy ^ 2)

				if dist <= self.fieldRange and particle.Team ~= self.Team then
					local speed = math.sqrt(particle.Vel.X ^ 2 + particle.Vel.Y ^ 2)
					local particleMass = particle.Mass * 1000
					local momentum = speed * particleMass
					local threat = momentum * particle.Sharpness

					if threat > self.threatThreshold or momentum > self.momentumThreshold then
						local particleVel = Vector(particle.Vel.X * 2, particle.Vel.Y * 2)

						local targetID = SceneMan:CastMORay(particle.Pos, particleVel, -1, -1, false, 0)
						local targetRootID = MovableMan:GetRootMOID(targetID)
						local shouldDefend = false

						for actor in MovableMan.Actors do
							if actor.Team == self.Team then
								if targetRootID == actor.ID then
									shouldDefend = true
								end
							end
						end

						if shouldDefend then
							local appliedForce = 0
							if self.force > self.currentPower then
								appliedForce = self.currentPower
							else
								appliedForce = self.force
							end
							local newMomentum = momentum - appliedForce
							if newMomentum < 0 then
								newMomentum = 0
							end
							local newSpeed = newMomentum / particleMass
							particle.Vel.X = particle.Vel.X * (newSpeed / speed)
							particle.Vel.Y = particle.Vel.Y * (newSpeed / speed)

							local usedPower = momentum - newMomentum
							self.currentPower = self.currentPower - usedPower
							if self.currentPower < 0 then
								self.currentPower = 0
							end

							local spark = CreateAEmitter("D9PDS Spark Emitter")
							spark.Pos = particle.Pos
							MovableMan:AddParticle(spark)
						end
					end
				end
			end
		end

		--output current power meter and marker AND MAKE DAMN SURE THEY STICK AROUND JESUS CHRIST
		if MovableMan:ValidMO(self.meter) then
			self.meter.Pos = self.Pos + self.meterOffset
			self.meter.Frame = (self.currentPower / self.maxPower) * (self.meter.FrameCount - 1)
			self.meter:NotResting()
			self.meter.Age = 0
			self.meter.ToSettle = false
			self.meter.ToDelete = false
		end
		if MovableMan:ValidMO(self.area) then
			self.area.Pos = self.Pos
			self.area:NotResting()
			self.area.Age = 0
			self.area.ToSettle = false
			self.area.ToDelete = false
		end

		local ownCont = self:GetController()
		local meleeKeyNum = self.defaultMeleeKeyNum
		if MovableMan:ValidMO(self.meleeKey) then
			meleeKeyNum = self.meleeKey.Mass
		end

		if self.phase == 0 then
			if
				UInputMan:KeyHeld(meleeKeyNum)
				and ownCont.Player ~= -1
				and not (ownCont:IsState(Controller.WEAPON_RELOAD))
			then
				self.punchMeter = CreateMOSParticle("D4Shogun Punch Meter")
				self.punchMeter.Pos = self.Pos + self.punchMeterOffset
				self.punchMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
					* (self.punchMeter.FrameCount - 1)
				MovableMan:AddParticle(self.punchMeter)

				self.phase = 1
			end
		elseif self.phase == 1 then
			if
				UInputMan:KeyHeld(meleeKeyNum)
				and ownCont.Player ~= -1
				and not (ownCont:IsState(Controller.WEAPON_RELOAD))
			then
				self.punchForce = self.punchForce + ((self.maxForce - self.minForce) / self.chargeFactor)
				if self.punchForce > self.maxForce then
					self.punchForce = self.maxForce
				end
			else
				local punchSound = nil
				local grunt = nil
				if self.punchForce > (self.maxForce - self.minForce) * (2 / 3) then
					self.punch = CreateMOSRotating("D4Punch Heavy")
					punchSound = CreateAEmitter("D4Punch Heavy Sound Emitter")
				elseif self.punchForce > (self.maxForce - self.minForce) / 3 then
					self.punch = CreateMOSRotating("D4Punch Medium")
					punchSound = CreateAEmitter("D4Punch Medium Sound Emitter")
				else
					self.punch = CreateMOSRotating("D4Punch Light")
					punchSound = CreateAEmitter("D4Punch Light Sound Emitter")
				end

				self.punch.RotAngle = self:GetAimAngle(true)
				self.punch.Vel = Vector(
					math.cos(self.punch.RotAngle) * self.punchSpeed,
					-math.sin(self.punch.RotAngle) * self.punchSpeed
				) + self.Vel
				self.punch.Pos = self.Pos + self.punchOffset
				self.punch.Mass = self.punchForce / self.punchSpeed
				self.punch:SetWhichMOToNotHit(self, -1)
				MovableMan:AddParticle(self.punch)

				punchSound.Pos = self.punch.Pos
				MovableMan:AddParticle(punchSound)

				self.phase = 2
			end

			if MovableMan:ValidMO(self.punchMeter) then
				self.punchMeter.Pos = self.Pos + self.punchMeterOffset
				self.punchMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
					* (self.punchMeter.FrameCount - 1)
				self.punchMeter:NotResting()
				self.punchMeter.Age = 0
				self.punchMeter.ToSettle = false
				self.punchMeter.ToDelete = false
			end
		elseif self.phase == 2 then
			if MovableMan:ValidMO(self.punch) then
				if MovableMan:ValidMO(self.punchMeter) then
					self.punchMeter.Pos = self.Pos + self.punchMeterOffset
					self.punchMeter:NotResting()
					self.punchMeter.Age = 0
					self.punchMeter.ToSettle = false
					self.punchMeter.ToDelete = false
				end

				if self.punch.PresetName == "D4Punch Heavy" then
					local wave = CreateMOSRotating("D4Punch Heavy Shockwave")
					wave.Pos = self.punch.Pos
					wave.RotAngle = self.punch.RotAngle
					MovableMan:AddParticle(wave)
				end
			else
				if MovableMan:ValidMO(self.punchMeter) then
					self.punchMeter.Lifetime = 1
					self.punchMeter = nil
				end

				self.noPunchMeter = CreateMOSParticle("D4Shogun No Punch Meter")
				self.noPunchMeter.Pos = self.Pos + self.punchMeterOffset
				self.noPunchMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
					* (self.noPunchMeter.FrameCount - 1)
				MovableMan:AddParticle(self.noPunchMeter)

				self.phase = 3
			end
		elseif self.phase == 3 then
			if self.punchForce <= self.minForce then
				if MovableMan:ValidMO(self.noPunchMeter) then
					self.noPunchMeter.Lifetime = 1
					self.noPunchMeter = nil
				end

				self.punchForce = self.minForce

				self.phase = 0
			else
				self.punchForce = self.punchForce - ((self.maxForce - self.minForce) / self.chargeFactor)

				if MovableMan:ValidMO(self.noPunchMeter) then
					self.noPunchMeter.Pos = self.Pos + self.punchMeterOffset
					self.noPunchMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
						* (self.noPunchMeter.FrameCount - 1)
					self.noPunchMeter:NotResting()
					self.noPunchMeter.Age = 0
					self.noPunchMeter.ToSettle = false
					self.noPunchMeter.ToDelete = false
				end
			end
		end

		if self.phase ~= 0 then
			ownCont:SetState(Controller.WEAPON_FIRE, false)
			ownCont:SetState(Controller.MOVE_LEFT, false)
			ownCont:SetState(Controller.MOVE_RIGHT, false)
		end
	else
		if MovableMan:ValidMO(self.punchMeter) then
			self.punchMeter.Lifetime = 1
		end
		if MovableMan:ValidMO(self.noPunchMeter) then
			self.noPunchMeter.Lifetime = 1
		end
		if MovableMan:ValidMO(self.meter) then
			self.meter.Lifetime = 1
		end
		if MovableMan:ValidMO(self.area) then
			self.area.Lifetime = 1
		end
	end
end

function Destroy(self)
	if MovableMan:ValidMO(self.punchMeter) then
		self.punchMeter.Lifetime = 1
	end
	if MovableMan:ValidMO(self.noPunchMeter) then
		self.noPunchMeter.Lifetime = 1
	end
	if MovableMan:ValidMO(self.meter) then
		self.meter.Lifetime = 1
	end
	if MovableMan:ValidMO(self.area) then
		self.area.Lifetime = 1
	end
end
