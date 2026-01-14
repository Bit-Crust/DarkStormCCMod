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
end

function Update(self)
	if not self:IsDead() then
		--get gravity acceleration
		if self.gravAcc == 0 and MovableMan:ValidMO(self.gravTester) then
			if self.gravTester.Vel.Y > 0 then
				self.gravAcc = self.gravTester.Vel.Y;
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

		--handle melee attacks and wall clinging
		if self.phase == 0 then
			if
				(
					(
						controlScheme == self.controlSchemes.GAMEPAD
						and UInputMan:JoyButtonPressed(meleeKeyNum, gamepadID)
					)
					or
					(
						controlScheme ~= self.controlSchemes.GAMEPAD
						and UInputMan:KeyPressed(meleeKeyNum)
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
				or cont:IsState(Controller.BODY_JUMP)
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
	end
end

function Destroy(self)
	if MovableMan:ValidMO(self.stab) then
		self.stab.Lifetime = 1
	end
	if MovableMan:ValidMO(self.stabGraphic) then
		self.stabGraphic.Lifetime = 1
	end
end
