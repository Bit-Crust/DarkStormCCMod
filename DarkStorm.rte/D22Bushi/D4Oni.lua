function Create(self)
	if MovableMan:ValidMO(self.punch) then
		self.punch.Lifetime = 1
	end
	if MovableMan:ValidMO(self.icon) then
		self.icon.Lifetime = 1
	end
	if MovableMan:ValidMO(self.chargeMeter) then
		self.chargeMeter.Lifetime = 1
	end
	if MovableMan:ValidMO(self.cooldownMeter) then
		self.cooldownMeter.Lifetime = 1
	end

	self.keyConfig = require("Scripts.KeyConfig");
	self.controlSchemes = { NONE = -1, KEYBOARDANDMOUSE = 0, KEYBOARDONLY = 1, GAMEPAD = 2 };

	self.healFact = 1

	self.activity = ActivityMan:GetActivity()

	self.minForce = 0
	self.maxForce = 50000
	self.punchForce = self.minForce
	self.chargeFactor = 20
	self.punch = nil
	self.checkPunch = false
	self.lightPunchRange = 37
	self.mediumPunchRange = 40
	self.heavyPunchRange = 48
	self.punchRange = self.mediumPunchRange
	self.normalOffset = Vector(0, -5)
	self.punchOffset = self.normalOffset

	self.iconOffset = Vector(-6, -27)
	self.icon = nil

	self.meterOffset = Vector(10, -27)
	self.chargeMeter = nil
	self.cooldownMeter = nil

	self.punchAnimTime = 30
	self.punchAnimTimer = Timer()

	self.doubleTapTime = 250
	self.doubleTapTimer = Timer()
	self.doubleTapSide = false

	self.grappleTarget = nil
	self.grappleOffset = 20
	self.liftStrength = 500

	self.gravTester = CreateMOPixel("Grav Tester")
	self.gravTester.Pos = Vector(self.Pos.X, self.Pos.Y - 3)
	self.gravTester.Vel = Vector(0, 0)
	MovableMan:AddParticle(self.gravTester)
	self.gravAcc = 0

	self.strikeMaxVel = 400

	self.phase = 0
end

function Update(self)
	if not self:IsDead() then
		local armToUse = self.FGArm or self.BGArm
		if
			self.pickedUpObject
			and IsMOSRotating(self.pickedUpObject)
			and self.Status == Actor.STABLE
			and armToUse
			and self.EquippedItem
			and self.EquippedItem.PresetName == self.pickedUpObjectName
			and (not IsActor(self.pickedUpObject) or (IsACrab(self.pickedUpObject) or (IsAHuman(self.pickedUpObject) and (not ToAHuman(self.pickedUpObject).FGLeg) and (not ToAHuman(self.pickedUpObject).BGLeg) or self.pickedUpObject.Status ~= Actor.STABLE)))
		then
			--TODO: Transfer impulse forces?
			self.pickedUpObject:NotResting()
			self.pickedUpObject.Pos = armToUse.HandPos
			self.pickedUpObject.RotAngle = math.sin(armToUse.RotAngle) * (1 - self.SharpAimProgress)
			self.pickedUpObject.AngularVel = self.AngularVel
			self.pickedUpObject.Vel = self.Vel
			self.EquippedItem.Mass = self.pickedUpObject.Mass
			self.pickedUpObject:SetWhichMOToNotHit(self, 10)
			self:SetWhichMOToNotHit(self.pickedUpObject, 10)
			if self:GetController():IsState(Controller.WEAPON_DROP) then
				local tossVec = Vector(
					1.0
						+ math.sqrt(math.abs(armToUse.ThrowStrength) - self.AngularVel * 0.5 * self.FlipFactor)
							/ math.sqrt(math.abs(self.pickedUpObject.Mass) + 1.0),
					RangeRand(-1, 1)
				):RadRotate(self:GetAimAngle(true))
				self.pickedUpObject.Vel = self.Vel * 0.5 + tossVec
				self.pickedUpObject.AngularVel = self.AngularVel * 0.5 + 3.0 * RangeRand(-1, 1)

				armToUse.HandPos = armToUse.HandPos + tossVec
				self.pickedUpObject.Pos = armToUse.HandPos

				self:RemoveInventoryItem(self.pickedUpObjectName)
				self.pickedUpObject = nil
			end
		else
			--Remove any dummy items that might have been left over
			if self.pickedUpObjectName then
				self:RemoveInventoryItem(self.pickedUpObjectName)
				if self.EquippedItem and self.EquippedItem.PresetName == self.pickedUpObjectName then
					self.EquippedItem.ToDelete = true
				end
				self.pickedUpObjectName = nil
				self:SetWhichMOToNotHit(nil, -1)
			end
			self.pickedUpObject = nil
			if self:IsPlayerControlled() and self.Status == Actor.STABLE then
				if self.ItemInReach then
					self.objectInReach = nil
				elseif armToUse then
					local adjustedAimAngle = self:GetAimAngle(false) * self.FlipFactor

					local reach = armToUse.MaxLength * 1.5
					local reachPoint = armToUse.JointPos

					local itemMOID = SceneMan:CastMORay(
						reachPoint,
						Vector(reach * RangeRand(0.5, 1.0) * self.FlipFactor, 0):RadRotate(
							self.ItemInReach and adjustedAimAngle
								or RangeRand(
										-(math.pi * 0.5 + math.pi * 0.125),
										self:GetAimAngle(false) * 0.75 + math.pi * 0.125
									)
									* self.FlipFactor
						),
						self.ID,
						Activity.NOTEAM,
						rte.grassID,
						true,
						3
					)
					local foundMO = MovableMan:GetMOFromID(itemMOID)
					if foundMO and IsMOSRotating(foundMO) then
						if
							IsAttachable(foundMO)
							and ToAttachable(foundMO):NumberValueExists("Carriable")
						then
							foundMO = ToAttachable(foundMO)
						else
							foundMO = ToMOSRotating(foundMO:GetRootParent())
						end

						local radius = IsActor(foundMO) and foundMO.IndividualRadius + 1 or foundMO.Radius

						if
							(IsActor(foundMO) or foundMO:NumberValueExists("Carriable"))
							and SceneMan
								:ShortestDistance(reachPoint, foundMO.Pos, SceneMan.SceneWrapsX)
								:MagnitudeIsLessThan(reach + radius)
						then
							self.objectInReach = foundMO
						end
					end

					if self.objectInReach then
						if
							not IsMOSRotating(self.objectInReach)
							or (IsActor(self.objectInReach) and not IsACrab(self.objectInReach) and not (IsAHuman(self.objectInReach) and (not ToAHuman(self.objectInReach).FGLeg) and (not ToAHuman(self.objectInReach).BGLeg)) and ToActor(self.objectInReach).Status == Actor.STABLE)
							or self.objectInReach.ID == self.ID
							or SceneMan
								:ShortestDistance(reachPoint, self.objectInReach.Pos, SceneMan.SceneWrapsX)
								:MagnitudeIsGreaterThan(
									reach
										+ (IsActor(self.objectInReach) and self.objectInReach.IndividualRadius or self.objectInReach.Radius)
										+ 5
								)
						then
							self.objectInReach = nil
						else
							self.ItemInReach = nil
							local displayName = self.objectInReach:GetStringValue("VW_Name") == ""
									and self.objectInReach.PresetName
								or self.objectInReach:GetStringValue("VW_Name")
							local screen = self.activity:ScreenOfPlayer(self:GetController().Player)

							if screen ~= -1 then
								local drawPos = self.AboveHUDPos
									+ Vector(
										1
											+ (
													8
													- FrameMan:CalculateTextWidth(displayName, true)
												)
												* 0.5,
										-3
									)
								PrimitiveMan:DrawBitmapPrimitive(
									screen,
									drawPos + Vector(-6, 5),
									"DarkStorm.rte/UI/Pickup.png",
									0,
									false,
									false
								)
								PrimitiveMan:DrawTextPrimitive(screen, drawPos, displayName, true, 0)
							end

							if self:GetController():IsState(Controller.WEAPON_PICKUP) then
								self.pickedUpObject = self.objectInReach
								self.pickedUpObjectName = displayName
								self.objectInReach = nil
								local actorItem = CreateHeldDevice("Null Item", "Base.rte")
								self.pickedUpObject.Team = self.Team

								if IsActor(self.pickedUpObject) then
									self.pickedUpObject = ToActor(self.pickedUpObject)
									local sound = self.pickedUpObject.AlarmSound or self.pickedUpObject.PainSound
									if sound and self.pickedUpObject.Status < Actor.INACTIVE then
										sound:Play(self.pickedUpObject.Pos)
									end
									actorItem.StanceOffset = Vector(armToUse.MaxLength * 0.5, armToUse.MaxLength * 0.5)
								else
									if
										IsAttachable(self.pickedUpObject) and ToAttachable(self.pickedUpObject):GetParent()
									then
										ToAttachable(self.pickedUpObject)
											:GetParent()
											:RemoveAttachable(ToAttachable(self.pickedUpObject), true, true)
									end
									self.pickedUpObject:SetNumberValue(
										"Carriable",
										self.pickedUpObject:GetNumberValue("Carriable") + 1
									)
									self.pickedUpObject.IgnoresTeamHits = true
									actorItem.StanceOffset = Vector(armToUse.MaxLength * 0.66, armToUse.MaxLength * 0.33)
								end

								local totalMass = self.pickedUpObject.Mass + self.Mass

								if totalMass >= 1 then
									self.Vel = self.Vel * (self.pickedUpObject.Mass / totalMass)
										+ self.pickedUpObject.Vel * (self.Mass / totalMass)
								end

								local massRatio = self.pickedUpObject.Mass > 1 and math.min((self.Mass - self.InventoryMass) / self.pickedUpObject.Mass, 2) or 1
								actorItem.SharpStanceOffset = Vector(armToUse.MaxLength * 0.75, 1)
								actorItem.Lifetime = -1
								actorItem.SharpLength = 1
								actorItem.PresetName = self.pickedUpObjectName
								actorItem.DeleteWhenRemovedFromParent = true

								self:AddInventoryItem(actorItem)
								self:EquipNamedDevice(self.pickedUpObjectName, true)
								armToUse.HandPos = self.pickedUpObject.Pos
							end
						end
					end
				end
			end
		end

		--get gravity acceleration
		if self.gravAcc == 0 and MovableMan:ValidMO(self.gravTester) then
			if self.gravTester.Vel.Y > 0 then
				self.gravAcc = self.gravTester.Vel.Y
			end
		end

		--get velocity factor
		local velFactor = GetPPM() * TimerMan.DeltaTimeSecs * 3

		--get controller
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
		self.Health = math.min(self.MaxHealth, self.Health + TimerMan.DeltaTimeSecs * self.healFact)

		--handle double taps
		if cont:IsState(Controller.PRESS_LEFT) or cont:IsState(Controller.PRESS_RIGHT) then
			if not (self.doubleTapTimer:IsPastSimMS(self.doubleTapTime)) then
				self.doubleTapSide = true
			end
			self.doubleTapTimer:Reset()
		end

		if self.phase == 0 then
			--melee key pressed, make chage meter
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
				self.icon = CreateMOSParticle("D4Punch Icon")
				self.icon.Pos = self.Pos + self.iconOffset
				self.icon.Frame = 0
				MovableMan:AddParticle(self.icon)

				self.chargeMeter = CreateMOSParticle("Charge Meter")
				self.chargeMeter.Pos = self.Pos + self.meterOffset
				self.chargeMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
					* (self.chargeMeter.FrameCount - 1)
				MovableMan:AddParticle(self.chargeMeter)

				self.phase = 1
			end
		elseif self.phase == 1 then
			--keep charging punch until melee key released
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
				self.punchForce = self.punchForce + ((self.maxForce - self.minForce) / self.chargeFactor)
				if self.punchForce > self.maxForce then
					self.punchForce = self.maxForce
				end
			else
				if MovableMan:ValidMO(self.grappleTarget) then
					--if currently grappling, just throw whatever is held
					local throwSpeed = math.sqrt(self.punchForce / self.grappleTarget.Mass) / velFactor
					local throwVel = Vector(0, 0)
					throwVel.X = math.cos(self:GetAimAngle(true)) * throwSpeed
					throwVel.Y = math.sin(self:GetAimAngle(true)) * throwSpeed * -1
					self.grappleTarget.Vel = self.Vel + throwVel
					self.grappleTarget.AngularVel = self.AngularVel + throwVel.Magnitude

					--release target
					self.grappleTarget:SetWhichMOToNotHit(self, 1)
					self:SetWhichMOToNotHit(self.grappleTarget, 1)
					if self.grappleTarget:HasScript("DarkStorm.rte/Scripts/TempProjectile.lua") then
						self.grappleTarget:EnableScript("DarkStorm.rte/Scripts/TempProjectile.lua")
					else
						self.grappleTarget:AddScript("DarkStorm.rte/Scripts/TempProjectile.lua")
					end
					self.grappleTarget = nil

					--switch to cooldown meter
					if MovableMan:ValidMO(self.icon) then
						self.icon.Frame = 1
						self.icon.Pos = self.Pos + self.iconOffset
						self.icon:NotResting()
						self.icon.Age = 0
						self.icon.ToSettle = false
						self.icon.ToDelete = false
					end
					if MovableMan:ValidMO(self.chargeMeter) then
						self.chargeMeter.Lifetime = 1
						self.chargeMeter = nil
					end

					self.cooldownMeter = CreateMOSParticle("Cooldown Meter")
					self.cooldownMeter.Pos = self.Pos + self.meterOffset
					self.cooldownMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
						* (self.cooldownMeter.FrameCount - 1)
					MovableMan:AddParticle(self.cooldownMeter)

					self.phase = 3
				else
					--if a direction was double-tapped, grapple. Otherwise, punch in the direction the actor is aiming
					if self.doubleTapSide and not (self.doubleTapTimer:IsPastSimMS(self.doubleTapTime)) then
						--double tap, so try to grapple
						local checkVect = Vector(0, 0)
						checkVect.X = math.cos(self:GetAimAngle(true)) * self.mediumPunchRange
						checkVect.Y = math.sin(self:GetAimAngle(true)) * self.mediumPunchRange * -1
						local targetID = SceneMan:CastMORay(
							self.Pos + self.normalOffset,
							checkVect,
							self.ID,
							self.Team,
							-1,
							false,
							0
						)
						if targetID ~= 255 then
							--found something
							local targetBaseID = MovableMan:GetRootMOID(targetID)
							local target = MovableMan:GetMOFromID(targetBaseID)
							if target.Mass <= self.liftStrength and target.PinStrength <= 0 then
								--it's loose, and light enough to lift, grab it
								self.grappleTarget = target
								self.grappleTarget:SetWhichMOToNotHit(self, -1)
								self:SetWhichMOToNotHit(self.grappleTarget, -1)
							end
						end

						--ditch the charge meter since it didn't do anything
						if MovableMan:ValidMO(self.icon) then
							self.icon.Lifetime = 1
							self.icon = nil
						end
						if MovableMan:ValidMO(self.chargeMeter) then
							self.chargeMeter.Lifetime = 1
							self.chargeMeter = nil
						end

						self.punchForce = 0

						self.phase = 0
					else
						--no double tap, set up punch
						local punchSound = nil
						if self.punchForce > (self.maxForce - self.minForce) * (2 / 3) then
							self.punch = CreateMOSRotating("D4Punch Heavy")
							punchSound = CreateAEmitter("D4Punch Heavy Sound Emitter")
						elseif self.punchForce > (self.maxForce - self.minForce) / 3 then
							self.punch = CreateMOSRotating("D4Punch Medium")
							punchSound = CreateAEmitter("D4Punch Medium Sound Emitter")
						else
							self.punch = CreateMOSRotating("D4Punch Light")
							punchSound = CreateAEmitter("D4Punch Light Sound Emitter")
							self.checkPunch = true
							self.punchRange = self.lightPunchRange
						end

						self.punchAngle = self:GetAimAngle(true)
						self.punchOffset = self.normalOffset
						self.punch.RotAngle = self.punchAngle
						self.punch.Pos = self.Pos + self.punchOffset
						self.punch:SetWhichMOToNotHit(self, -1)
						MovableMan:AddParticle(self.punch)

						punchSound.Pos = self.punch.Pos
						MovableMan:AddParticle(punchSound)

						self.punchAnimTimer:Reset()
						self.phase = 2
					end
				end

				self.doubleTapSide = false
			end

			--update meter
			if MovableMan:ValidMO(self.icon) then
				self.icon.Pos = self.Pos + self.iconOffset
				self.icon:NotResting()
				self.icon.Age = 0
				self.icon.ToSettle = false
				self.icon.ToDelete = false
			end
			if MovableMan:ValidMO(self.chargeMeter) then
				self.chargeMeter.Pos = self.Pos + self.meterOffset
				self.chargeMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
					* (self.chargeMeter.FrameCount - 1)
				self.chargeMeter:NotResting()
				self.chargeMeter.Age = 0
				self.chargeMeter.ToSettle = false
				self.chargeMeter.ToDelete = false
			end
		elseif self.phase == 2 then
			if MovableMan:ValidMO(self.punch) then
				--update meter
				if MovableMan:ValidMO(self.icon) then
					self.icon.Pos = self.Pos + self.iconOffset
					self.icon:NotResting()
					self.icon.Age = 0
					self.icon.ToSettle = false
					self.icon.ToDelete = false
				end
				if MovableMan:ValidMO(self.chargeMeter) then
					self.chargeMeter.Pos = self.Pos + self.meterOffset
					self.chargeMeter:NotResting()
					self.chargeMeter.Age = 0
					self.chargeMeter.ToSettle = false
					self.chargeMeter.ToDelete = false
				end

				self.punch.Pos = self.Pos + self.punchOffset

				--animate punch
				if self.punchAnimTimer:IsPastSimMS(self.punchAnimTime) then
					if self.punch.PresetName == "D4Punch Light" then
						self.punch:GibThis()
					elseif self.punch.PresetName == "D4Punch Medium" then
						if self.punch.Frame < self.punch.FrameCount - 1 then
							self.punch.Frame = self.punch.Frame + 1
						else
							self.punch:GibThis()
						end
						if self.punch.Frame == 1 then
							self.checkPunch = true
							self.punchRange = self.mediumPunchRange
						end
					else
						if self.punch.Frame < self.punch.FrameCount - 1 then
							self.punch.Frame = self.punch.Frame + 1
						else
							self.punch:GibThis()
						end
						if self.punch.Frame == 2 then
							self.checkPunch = true
							self.punchRange = self.heavyPunchRange
						end
					end
					self.punchAnimTimer:Reset()
				end

				--calculate hit
				if self.checkPunch then
					local checkVect = Vector(0, 0)
					checkVect.X = math.cos(self.punchAngle) * self.punchRange
					checkVect.Y = math.sin(self.punchAngle) * self.punchRange * -1
					local checkPos = self.Pos + self.punchOffset
					local targetID = SceneMan:CastMORay(checkPos, checkVect, self.ID, self.Team, 0, false, 0)
					local target = MovableMan:GetMOFromID(targetID)
					local targetBaseID = MovableMan:GetRootMOID(targetID)
					if targetID ~= 255 and target.GetsHitByMOs then
						--target found, find where they were struck and apply force to that point
						local strikePoint = Vector(0, 0)
						if SceneMan:CastFindMORay(checkPos, checkVect, targetBaseID, strikePoint, -1, false, 0) then
							local forceVect = Vector(0, 0)
							forceVect.X = (math.cos(self.punchAngle) * self.punchForce) + (self.Mass * self.Vel.X)
							forceVect.Y = (math.sin(self.punchAngle) * self.punchForce * -1) + (self.Mass * self.Vel.Y)
							target:AddAbsForce(forceVect, strikePoint)

							local flash = nil
							local sound = nil
							local strikeOne = nil
							local strikeTwo = nil
							local strikeThree = nil
							local strikeVel = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
								* self.strikeMaxVel
							if self.punch.PresetName == "D4Punch Light" then
								flash = CreateMOPixel("D4Punch Light Flash")
								sound = CreateAEmitter("D4Punch Light Hit Sound Emitter")
								strikeOne = CreateMOPixel("D4Punch Strike")
							elseif self.punch.PresetName == "D4Punch Medium" then
								flash = CreateMOPixel("D4Punch Medium Flash")
								sound = CreateAEmitter("D4Punch Medium Hit Sound Emitter")
								strikeOne = CreateMOPixel("D4Punch Strike")
								strikeTwo = CreateMOPixel("D4Punch Strike")
								strikeTwo.Pos = strikePoint
								strikeTwo.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
								strikeTwo.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
								strikeTwo:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(strikeTwo)
							else
								flash = CreateMOPixel("D4Punch Heavy Flash")
								sound = CreateAEmitter("D4Punch Heavy Hit Sound Emitter")
								strikeOne = CreateMOPixel("D4Punch Strike")
								strikeTwo = CreateMOPixel("D4Punch Strike")
								strikeThree = CreateMOPixel("D4Punch Strike")
								strikeTwo.Pos = strikePoint
								strikeTwo.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
								strikeTwo.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
								strikeTwo:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(strikeTwo)
								strikeThree.Pos = strikePoint
								strikeThree.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
								strikeThree.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
								strikeThree:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(strikeThree)
							end
							flash.Pos = strikePoint
							MovableMan:AddParticle(flash)
							sound.Pos = strikePoint
							MovableMan:AddParticle(sound)
							strikeOne.Pos = strikePoint
							strikeOne.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
							strikeOne.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
							strikeOne:SetWhichMOToNotHit(self, -1)
							MovableMan:AddParticle(strikeOne)
						end
					else
						--no target, but make effects if it hits terrain
						local strikePoint = Vector(0, 0)
						local lastPoint = Vector(0, 0)
						if
							SceneMan:CastObstacleRay(checkPos, checkVect, strikePoint, lastPoint, self.ID, self.Team, -1, 0) >= 0
						then
							local flash = nil
							local sound = nil
							local strikeOne = nil
							local strikeTwo = nil
							local strikeThree = nil
							local strikeVel = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
								* self.strikeMaxVel
							if self.punch.PresetName == "D4Punch Light" then
								flash = CreateMOPixel("D4Punch Light Flash")
								sound = CreateAEmitter("D4Punch Light Hit Sound Emitter")
								strikeOne = CreateMOPixel("D4Punch Strike")
							elseif self.punch.PresetName == "D4Punch Medium" then
								flash = CreateMOPixel("D4Punch Medium Flash")
								sound = CreateAEmitter("D4Punch Medium Hit Sound Emitter")
								strikeOne = CreateMOPixel("D4Punch Strike")
								strikeTwo = CreateMOPixel("D4Punch Strike")
								strikeTwo.Pos = strikePoint
								strikeTwo.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
								strikeTwo.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
								strikeTwo:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(strikeTwo)
							else
								flash = CreateMOPixel("D4Punch Heavy Flash")
								sound = CreateAEmitter("D4Punch Heavy Hit Sound Emitter")
								strikeOne = CreateMOPixel("D4Punch Strike")
								strikeTwo = CreateMOPixel("D4Punch Strike")
								strikeThree = CreateMOPixel("D4Punch Strike")
								strikeTwo.Pos = strikePoint
								strikeTwo.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
								strikeTwo.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
								strikeTwo:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(strikeTwo)
								strikeThree.Pos = strikePoint
								strikeThree.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
								strikeThree.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
								strikeThree:SetWhichMOToNotHit(self, -1)
								MovableMan:AddParticle(strikeThree)
							end
							flash.Pos = strikePoint
							MovableMan:AddParticle(flash)
							sound.Pos = strikePoint
							MovableMan:AddParticle(sound)
							strikeOne.Pos = strikePoint
							strikeOne.Vel.X = self.Vel.X + math.cos(self.punchAngle) * strikeVel
							strikeOne.Vel.Y = self.Vel.Y + math.sin(self.punchAngle) * strikeVel * -1
							strikeOne:SetWhichMOToNotHit(self, -1)
							MovableMan:AddParticle(strikeOne)
						end
					end
					self.checkPunch = false
				end
			else
				--switch to cooldown meter
				if MovableMan:ValidMO(self.icon) then
					self.icon.Frame = 1
					self.icon.Pos = self.Pos + self.iconOffset
					self.icon:NotResting()
					self.icon.Age = 0
					self.icon.ToSettle = false
					self.icon.ToDelete = false
				end
				if MovableMan:ValidMO(self.chargeMeter) then
					self.chargeMeter.Lifetime = 1
					self.chargeMeter = nil
				end

				self.cooldownMeter = CreateMOSParticle("Cooldown Meter")
				self.cooldownMeter.Pos = self.Pos + self.meterOffset
				self.cooldownMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
					* (self.cooldownMeter.FrameCount - 1)
				MovableMan:AddParticle(self.cooldownMeter)

				self.phase = 3
			end
		elseif self.phase == 3 then
			if self.punchForce <= self.minForce then
				if MovableMan:ValidMO(self.icon) then
					self.icon.Lifetime = 1
					self.icon = nil
				end
				if MovableMan:ValidMO(self.cooldownMeter) then
					self.cooldownMeter.Lifetime = 1
					self.cooldownMeter = nil
				end

				self.punchForce = self.minForce

				self.phase = 0
			else
				self.punchForce = self.punchForce - ((self.maxForce - self.minForce) / self.chargeFactor)

				if MovableMan:ValidMO(self.icon) then
					self.icon.Pos = self.Pos + self.iconOffset
					self.icon:NotResting()
					self.icon.Age = 0
					self.icon.ToSettle = false
					self.icon.ToDelete = false
				end
				if MovableMan:ValidMO(self.cooldownMeter) then
					self.cooldownMeter.Pos = self.Pos + self.meterOffset
					self.cooldownMeter.Frame = ((self.punchForce - self.minForce) / (self.maxForce - self.minForce))
						* (self.cooldownMeter.FrameCount - 1)
					self.cooldownMeter:NotResting()
					self.cooldownMeter.Age = 0
					self.cooldownMeter.ToSettle = false
					self.cooldownMeter.ToDelete = false
				end
			end
		end

		if MovableMan:ValidMO(self.grappleTarget) then
			--can't shoot while holding something
			cont:SetState(Controller.WEAPON_FIRE, false)

			--update target position
			local holdOffset = Vector(self.normalOffset.X, self.normalOffset.Y)
			local holdVect = Vector(0, 0)
			holdVect.X = math.cos(self:GetAimAngle(true)) * self.grappleOffset
			holdVect.Y = math.sin(self:GetAimAngle(true)) * self.grappleOffset * -1
			self.grappleTarget.Pos = self.Pos + holdOffset + holdVect
			self.grappleTarget.Vel = Vector(0, 0)

			--keep target face away from grappler
			targetCont = nil
			if self.grappleTarget:IsActor() then
				local target = ToActor(self.grappleTarget)
				targetCont = target:GetController()
				targetCont:SetState(Controller.MOVE_LEFT, false)
				targetCont:SetState(Controller.MOVE_RIGHT, false)

				if self:GetAimAngle(true) <= math.pi / 2 then
					if target:GetAimAngle(true) > math.pi / 2 then
						targetCont:SetState(Controller.MOVE_RIGHT, true)
					end
					self.grappleTarget.RotAngle = self:GetAimAngle(false)
				elseif self:GetAimAngle(true) > math.pi / 2 then
					if target:GetAimAngle(true) <= math.pi / 2 then
						targetCont:SetState(Controller.MOVE_LEFT, true)
					end
					self.grappleTarget.RotAngle = -self:GetAimAngle(false)
				end
			else
				--keep target faced away from grappler
				if self.HFlipped then
					if self.grappleTarget.HFlipped ~= nil then
						self.grappleTarget.HFlipped = true
					end
					self.grappleTarget.RotAngle = -self:GetAimAngle(false)
				else
					if self.grappleTarget.HFlipped ~= nil then
						self.grappleTarget.HFlipped = false
					end
					self.grappleTarget.RotAngle = self:GetAimAngle(false)
				end
			end

			--simulate effects of extra weight on grappler
			local weightVect = Vector(0, 0)
			weightVect.Y = self.grappleTarget.Mass * (self.gravAcc / velFactor)
			self:AddAbsForce(weightVect, self.Pos + holdOffset)
		end

		if self.phase ~= 0 then
			cont:SetState(Controller.WEAPON_FIRE, false)
			cont:SetState(Controller.MOVE_LEFT, false)
			cont:SetState(Controller.MOVE_RIGHT, false)
		end
	else
		if MovableMan:ValidMO(self.punch) then
			self.punch.Lifetime = 1
		end
		if MovableMan:ValidMO(self.icon) then
			self.icon.Lifetime = 1
		end
		if MovableMan:ValidMO(self.chargeMeter) then
			self.chargeMeter.Lifetime = 1
		end
		if MovableMan:ValidMO(self.cooldownMeter) then
			self.cooldownMeter.Lifetime = 1
		end
	end
end

function Destroy(self)
	if MovableMan:ValidMO(self.punch) then
		self.punch.Lifetime = 1
	end
	if MovableMan:ValidMO(self.icon) then
		self.icon.Lifetime = 1
	end
	if MovableMan:ValidMO(self.chargeMeter) then
		self.chargeMeter.Lifetime = 1
	end
	if MovableMan:ValidMO(self.cooldownMeter) then
		self.cooldownMeter.Lifetime = 1
	end
end
