function Create(self)
	self.keyConfig = require("Scripts.KeyConfig");
	self.controlSchemes = { NONE = -1, KEYBOARDANDMOUSE = 0, KEYBOARDONLY = 1, GAMEPAD = 2 };

	self.healTimer = Timer()
	self.healTime = 2000

	self.slashSpeed = 50
	self.slash = nil
	self.slashOffset = Vector(0, -3)
	self.slashStartDistZero = 15
	self.slashStartDistOne = 28
	self.slashDist = 15
	self.slashAnimTimer = Timer()
	self.slashAnimTime = 30

	self.doubleTapTime = 250
	self.doubleTapTimer = Timer()
	self.doubleTapSide = false

	self.shockEnergyFactor = 8
	self.shockPower = 4000
	self.discharge = false

	self.checkWidth = 20
	self.checkHeight = 10

	self.clingPos = Vector(0, 0)
	self.clingOffset = 10
	self.minClingAltitude = 40

	self.phase = 0

	self.gravTester = CreateMOPixel("Grav Tester")
	self.gravTester.Pos = Vector(self.Pos.X, self.Pos.Y - 3)
	self.gravTester.Vel = Vector(0, 0)
	MovableMan:AddParticle(self.gravTester)
	self.gravAcc = 0

	self.activeCamo = false
	self.maxCamoEnergy = 2000
	self.curCamoEnergy = self.maxCamoEnergy
	self.camoEnergyLoss = 2
	self.camoEnergyGain = 1
	self.camoSwitchTimer = Timer()
	self.camoSwitchTime = 250

	self.iconOffset = Vector(-6, -32)
	self.icon = nil
	self.icon = CreateMOSParticle("D6Yuurei Energy Icon")
	self.icon.Pos = self.Pos + self.iconOffset
	MovableMan:AddParticle(self.icon)

	self.meterOffset = Vector(10, -32)
	self.meter = nil
	self.meter = CreateMOSParticle("Meter")
	self.meter.Pos = self.Pos + self.meterOffset
	self.meter.Frame = self.meter.FrameCount - 1
	MovableMan:AddParticle(self.meter)

	self.jumpSpeed = 15
	self.shortJumpFactor = 0.65
	self.shortJumpTime = 100
	self.shortJumpTimer = Timer()
	self.jump = false
	self.jumpVel = Vector(0, 0)
	self.maxJumpAltitude = 25
	self.runJumpAngle = math.pi / 3
end

function Update(self)
	if not self:IsDead() then
		--get gravity acceleration
		if self.gravAcc == 0 and MovableMan:ValidMO(self.gravTester) then
			if self.gravTester.Vel.Y > 0 then
				self.gravAcc = self.gravTester.Vel.Y
			end
		end

		--get the current controller
		local cont = self:GetController()

		--get melee key
		meleeKeyNum = -1;
		controlScheme = self.controlSchemes.NONE;
		gamepadID = -1;
		playerNum = cont.Player;
		if playerNum > Activity.PLAYER_NONE then
			if cont:IsMouseControlled() then
				meleeKeyNum = self.keyConfig["KeyboardAndMouse-ActorMelee"];
				controlScheme = self.controlSchemes.KEYBOARDANDMOUSE;
			elseif cont:IsKeyboardOnlyControlled() then
				meleeKeyNum = self.keyConfig["KeyboardOnly-ActorMelee"];
				controlScheme = self.controlSchemes.KEYBOARDONLY;
			elseif cont:IsGamepadControlled() then
				gamepadID = UInputMan:GetInputDevice(playerNum) - InputDevice.DEVICE_GAMEPAD_1;
				meleeKeyNum = self.keyConfig["GamePad" .. (gamepadID + 1) .. "-ActorMelee"];
				controlScheme = self.controlSchemes.GAMEPAD;
			end
		end

		--healz!
		if self.healTimer:IsPastSimMS(self.healTime) then
			self.Health = self.Health + 1
			if self.Health > self.MaxHealth then
				self.Health = self.MaxHealth
			end
			self.healTimer = Timer()
		end

		--handle camo activate/deactivate (when double-tap down)
		if cont:IsState(Controller.PRESS_DOWN) then
			if self.camoSwitchTimer:IsPastSimMS(self.camoSwitchTime) then
				self.camoSwitchTimer:Reset()
			else
				if self.activeCamo then
					self.activeCamo = false

					for i = 0, MovableMan:GetMOIDCount() do
						if MovableMan:GetRootMOID(i) == self.ID and MovableMan:GetMOFromID(i).Scale ~= nil then
							local object = MovableMan:GetMOFromID(i)
							if
								not (object:IsDevice())
								or (
									object:IsDevice()
									and (
										object.PresetName == "D35-S Assault Rifle"
										or object.PresetName == "D37-S Pistol"
									)
								)
							then
								object.Scale = 1
							end
						end
					end

					local offSound = CreateAEmitter("D6Yuurei Camo Off Sound Emitter")
					offSound.Pos = self.Pos
					MovableMan:AddParticle(offSound)
				else
					self.activeCamo = true

					for i = 0, MovableMan:GetMOIDCount() do
						if MovableMan:GetRootMOID(i) == self.ID and MovableMan:GetMOFromID(i).Scale ~= nil then
							local object = MovableMan:GetMOFromID(i)
							if
								not (object:IsDevice())
								or (
									object:IsDevice()
									and (
										object.PresetName == "D35-S Assault Rifle"
										or object.PresetName == "D37-S Pistol"
									)
								)
							then
								object.Scale = 0
							end
						end
					end

					local onSound = CreateAEmitter("D6Yuurei Camo On Sound Emitter")
					onSound.Pos = self.Pos
					MovableMan:AddParticle(onSound)
				end
			end
		end

		--handle double-tap sides
		if cont:IsState(Controller.PRESS_LEFT) or cont:IsState(Controller.PRESS_RIGHT) then
			if not (self.doubleTapTimer:IsPastSimMS(self.doubleTapTime)) then
				self.doubleTapSide = true
			end
			self.doubleTapTimer:Reset()
		end

		--handle camo energy and camo icon animation
		if self.activeCamo then
			self.curCamoEnergy = self.curCamoEnergy - self.camoEnergyLoss
			if self.curCamoEnergy <= 0 then
				self.curCamoEnergy = 0
				self.activeCamo = false
				self.GetsHitByMOs = true

				local offSound = CreateAEmitter("D6Yuurei Camo Off Sound Emitter")
				offSound.Pos = self.Pos
				MovableMan:AddParticle(offSound)
			end
		else
			self.curCamoEnergy = self.curCamoEnergy + self.camoEnergyGain
			if self.curCamoEnergy > self.maxCamoEnergy then
				self.curCamoEnergy = self.maxCamoEnergy
			end
		end

		--update energy icon
		if MovableMan:ValidMO(self.icon) then
			self.icon.Pos = self.Pos + self.iconOffset
			self.icon:NotResting()
			self.icon.Age = 0
			self.icon.ToSettle = false
			self.icon.ToDelete = false
		end

		--animate camo energy meter
		if MovableMan:ValidMO(self.meter) then
			self.meter.Pos = self.Pos + self.meterOffset
			self.meter.Frame = (self.curCamoEnergy / self.maxCamoEnergy) * (self.meter.FrameCount - 1)
			self.meter:NotResting()
			self.meter.Age = 0
			self.meter.ToSettle = false
			self.meter.ToDelete = false
		end

		--handle jumping
		if self.jump then
			if
				not (self.shortJumpTimer:IsPastSimMS(self.shortJumpTime)) and not (
					cont:IsState(Controller.BODY_JUMP)
				)
			then
				--short jump
				self.Vel = self.jumpVel * self.shortJumpFactor
				self.jump = false
			elseif self.shortJumpTimer:IsPastSimMS(self.shortJumpTime) then
				--big jump
				self.Vel = self.jumpVel
				self.jump = false
			end
		elseif cont:IsState(Controller.BODY_JUMPSTART) then
			local aimAngle = self:GetAimAngle(true)
			local checkVect = Vector(0, 0)
			checkVect.X = math.cos(aimAngle) * self.maxJumpAltitude
			checkVect.Y = math.sin(aimAngle) * self.maxJumpAltitude * -1
			local strikePoint = Vector(0, 0)
			local lastPoint = Vector(0, 0)
			if SceneMan:CastObstacleRay(self.Pos, checkVect, strikePoint, lastPoint, self.ID, self.Team, -1, 0) < 0 then
				--no obstruction
				checkVect = checkVect * -1
				if self:GetAltitude(0, 0) <= self.maxJumpAltitude then
					--jump normally
					if cont:IsState(Controller.MOVE_LEFT) then
						local jumpAngle = math.pi - self.runJumpAngle
						self.jumpVel.X = math.cos(jumpAngle) * self.jumpSpeed
						self.jumpVel.Y = math.sin(jumpAngle) * self.jumpSpeed * -1
					elseif cont:IsState(Controller.MOVE_RIGHT) then
						self.jumpVel.X = math.cos(self.runJumpAngle) * self.jumpSpeed
						self.jumpVel.Y = math.sin(self.runJumpAngle) * self.jumpSpeed * -1
					else
						self.jumpVel.X = 0
						self.jumpVel.Y = -self.jumpSpeed
					end
					self.jump = true
					self.shortJumpTimer:Reset()
				elseif
					self.phase == 2
					or SceneMan:CastObstacleRay(self.Pos, checkVect, strikePoint, lastPoint, self.ID, self.Team, -1, 0) >= 0
				then
					--wall-bounce in aim direction
					self.jumpVel.X = math.cos(self:GetAimAngle(true)) * self.jumpSpeed
					self.jumpVel.Y = math.sin(self:GetAimAngle(true)) * self.jumpSpeed * -1
					self.jump = true
					self.shortJumpTimer:Reset()
				end
			end
		end

		--handle melee attacks and wall clinging
		if self.phase == 0 then
			if
				(
					(
						controlScheme == self.controlSchemes.GAMEPAD
						and UInputMan:JoyButtonHeld(meleeKeyNum, gamepadID)
					)
					or
					(
						controlScheme ~= self.controlSchemes.GAMEPAD
						and UInputMan:KeyHeld(meleeKeyNum)
					)
				)
				and not cont:IsState(Controller.WEAPON_RELOAD)
			then
				self.slash = CreateMOSRotating("D94CombatKnife Slash")
				self.slash.Pos = self.Pos + self.slashOffset
				self.slash.RotAngle = self:GetAimAngle(true)
				self.slash:SetWhichMOToNotHit(self, -1)
				MovableMan:AddParticle(self.slash)

				local slashSound = CreateAEmitter("D94CombatKnife Slash Sound Emitter")
				slashSound.Pos = self.Pos + self.slashOffset
				MovableMan:AddParticle(slashSound)

				if self.doubleTapSide and not (self.doubleTapTimer:IsPastSimMS(self.doubleTapTime)) then
					self.discharge = true
				end

				self.doubleTapSide = false
				self.slashAnimTimer:Reset()
				self.phase = 1
			end
		elseif self.phase == 1 then
			if MovableMan:ValidMO(self.slash) then
				self.slash.Pos = self.Pos + self.slashOffset

				--handle slash
				if self.slashAnimTimer:IsPastSimMS(self.slashAnimTime) then
					--find slash check starting distance
					local slashStartDist = self.slashStartDistZero
					if self.slash.Frame == 1 then
						slashStartDist = self.slashStartDistOne
					end

					--calculate hit
					local checkVect = Vector(
						math.cos(self.slash.RotAngle) * self.slashDist,
						-math.sin(self.slash.RotAngle) * self.slashDist
					)
					local checkPos = self.Pos
						+ Vector(
							math.cos(self.slash.RotAngle) * slashStartDist,
							-math.sin(self.slash.RotAngle) * slashStartDist
						)
					local targetID = SceneMan:CastMORay(checkPos, checkVect, self.ID, self.Team, 0, false, 0)
					local targetBaseID = MovableMan:GetRootMOID(targetID)
					local target = MovableMan:GetMOFromID(targetBaseID)
					if targetID ~= 255 and target.GetsHitByMOs and target:IsActor() then
						--target found
						local strikePoint = Vector(0, 0)
						if SceneMan:CastFindMORay(checkPos, checkVect, targetBaseID, strikePoint, -1, false, 0) then
							local flash = nil
							local flashNo = math.random(0, 2)
							if flashNo == 0 then
								flash = CreateMOPixel("D94CombatKnife Stab Flash A")
							elseif flashNo == 1 then
								flash = CreateMOPixel("D94CombatKnife Stab Flash B")
							elseif flashNo == 2 then
								flash = CreateMOPixel("D94CombatKnife Stab Flash C")
							end
							flash.Pos = strikePoint
							MovableMan:AddParticle(flash)

							local sound = CreateAEmitter("D94CombatKnife Stab Sound Emitter")
							sound.Pos = strikePoint
							MovableMan:AddParticle(sound)

							local stab = CreateMOPixel("D94CombatKnife Stab")
							stab.Pos = strikePoint
							stab.Vel = self.Vel
								+ Vector(
									math.cos(self.slash.RotAngle) * self.slashSpeed,
									-math.sin(self.slash.RotAngle) * self.slashSpeed
								)
							stab:SetWhichMOToNotHit(self, -1)
							MovableMan:AddParticle(stab)
							local stabTwo = CreateMOPixel("D94CombatKnife Stab")
							stabTwo.Pos = strikePoint
							stabTwo.Vel = self.Vel
								+ Vector(
									math.cos(self.slash.RotAngle) * self.slashSpeed,
									-math.sin(self.slash.RotAngle) * self.slashSpeed
								)
							stabTwo:SetWhichMOToNotHit(self, -1)
							MovableMan:AddParticle(stabTwo)

							--handle discharge
							if self.discharge then
								local damage = 0
								local scale = 1
								if self.curCamoEnergy < self.maxCamoEnergy / self.shockEnergyFactor then
									scale = self.curCamoEnergy / (self.maxCamoEnergy / self.shockEnergyFactor)
								end

								if target.Mass ~= 0 then
									damage = (self.shockPower * scale) / target.Mass
								else
									damage = self.shockPower * scale
								end

								ToActor(target).Health = ToActor(target).Health - damage

								local shock = CreateMOPixel("EMP Disruption")
								shock.Pos = target.Pos
								shock.Mass = self.shockPower * scale
								MovableMan:AddParticle(shock)

								local shockSound = CreateAEmitter("D94CombatKnife Discharge Sound Emitter")
								shockSound.Pos = strikePoint
								MovableMan:AddParticle(shockSound)

								local shockEffect = CreateMOSParticle("D94CombatKnife Discharge")
								shockEffect.Pos = strikePoint
								MovableMan:AddParticle(shockEffect)

								self.curCamoEnergy = self.curCamoEnergy
									- ((self.maxCamoEnergy / self.shockEnergyFactor) * scale)

								self.discharge = false
							end

							self.slash.Frame = self.slash.FrameCount - 1
						end
					else
						--no target, but handle striking terrain
						local strikePoint = Vector(0, 0)
						local lastPoint = Vector(0, 0)
						if
							SceneMan:CastObstacleRay(checkPos, checkVect, strikePoint, lastPoint, self.ID, self.Team, -1, 0) >= 0
						then
							--terrain struck
							if self:GetAltitude(0, 0) > self.minClingAltitude then
								--actor is high enough off the ground to cling
								local diffVect = self.Pos - strikePoint
								local diffAngle = math.atan2(-diffVect.Y, diffVect.X)
								local offsetVect = Vector(
									math.cos(diffAngle) * self.clingOffset,
									-math.sin(diffAngle) * self.clingOffset
								)
								self.Pos = strikePoint + offsetVect
								self.Vel = Vector(0, -self.gravAcc)

								local sound = CreateAEmitter("D94CombatKnife Cling Sound Emitter")
								sound.Pos = strikePoint
								MovableMan:AddParticle(sound)

								self.slash.Frame = self.slash.FrameCount - 1
								self.phase = 2
							else
								--actor is not high enough off the ground to cling, damage terrain
								local flash = nil
								local flashNo = math.random(0, 2)
								if flashNo == 0 then
									flash = CreateMOPixel("D94CombatKnife Stab Flash A")
								elseif flashNo == 1 then
									flash = CreateMOPixel("D94CombatKnife Stab Flash B")
								elseif flashNo == 2 then
									flash = CreateMOPixel("D94CombatKnife Stab Flash C")
								end
								flash.Pos = strikePoint
								MovableMan:AddParticle(flash)

								local sound = CreateAEmitter("D94CombatKnife Stab Sound Emitter")
								sound.Pos = strikePoint
								MovableMan:AddParticle(sound)

								local stab = CreateMOPixel("D94CombatKnife Stab")
								stab.Pos = strikePoint
								stab.Vel = self.Vel
									+ Vector(
										math.cos(self.slash.RotAngle) * self.slashSpeed,
										-math.sin(self.slash.RotAngle) * self.slashSpeed
									)
								stab:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(stab)
								local stabTwo = CreateMOPixel("D94CombatKnife Stab")
								stabTwo.Pos = strikePoint
								stabTwo.Vel = self.Vel
									+ Vector(
										math.cos(self.slash.RotAngle) * self.slashSpeed,
										-math.sin(self.slash.RotAngle) * self.slashSpeed
									)
								stabTwo:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(stabTwo)

								self.slash.Frame = self.slash.FrameCount - 1
							end
						end
					end

					if self.slash.Frame < self.slash.FrameCount - 1 then
						self.slash.Frame = self.slash.Frame + 1
					else
						self.slash:GibThis()
						if self.phase ~= 2 then
							self.phase = 0
						end
					end

					self.slashAnimTimer:Reset()
				end
			else
				self.phase = 0
			end
		elseif self.phase == 2 then
			if
				(UInputMan:KeyPressed(meleeKeyNum) and cont.Player ~= -1)
				or cont:IsState(Controller.BODY_JUMPSTART)
				or cont:IsState(Controller.WEAPON_RELOAD)
			then
				self.phase = 0
			else
				self.Vel = Vector(0, -self.gravAcc)
			end
		end

		if self.phase ~= 0 then
			cont:SetState(Controller.MOVE_LEFT, false)
			cont:SetState(Controller.MOVE_RIGHT, false)
		end
	else
		if MovableMan:ValidMO(self.stab) then
			self.stab.Lifetime = 1
		end
		if MovableMan:ValidMO(self.stabGraphic) then
			self.stabGraphic.Lifetime = 1
		end
		if MovableMan:ValidMO(self.icon) then
			self.icon.Lifetime = 1
		end
		if MovableMan:ValidMO(self.meter) then
			self.meter.Lifetime = 1
		end
	end
end

function Destroy(self)
	if MovableMan:ValidMO(self.stab) then
		self.stab.Lifetime = 1
	end
	if MovableMan:ValidMO(self.stabGraphic) then
		self.stabGraphic.Lifetime = 1
	end
	if MovableMan:ValidMO(self.icon) then
		self.icon.Lifetime = 1
	end
	if MovableMan:ValidMO(self.meter) then
		self.meter.Lifetime = 1
	end
end
