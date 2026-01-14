function Update(self)
	local crystalNum = math.random(0, 3)
	local impactLocation = Vector(0, 0)
	local velFactor = GetPPM() * TimerMan.DeltaTimeSecs
	local targetID = SceneMan:CastMORay(self.Pos, self.Vel * velFactor, self.ID, 0, true, 0)
	local target = MovableMan:GetMOFromID(MovableMan:GetRootMOID(targetID))
	local crystal = nil
	if targetID ~= 255 and target:IsActor() then
		SceneMan:CastFindMORay(self.Pos, self.Vel * velFactor, targetID, impactLocation, 0, true, 0)
		if target.PresetName ~= "Cryo Oni" then
			if crystalNum == 0 then
				crystal = CreateMOSParticle("D74CryoGun Actor Crystal A")
			elseif crystalNum == 1 then
				crystal = CreateMOSParticle("D74CryoGun Actor Crystal B")
			elseif crystalNum == 2 then
				crystal = CreateMOSParticle("D74CryoGun Actor Crystal C")
			elseif crystalNum == 3 then
				crystal = CreateMOSParticle("D74CryoGun Actor Crystal D")
			end
		else
			if crystalNum == 0 then
				crystal = CreateMOSRotating("D74CryoGun Midair Crystal A")
			elseif crystalNum == 1 then
				crystal = CreateMOSRotating("D74CryoGun Midair Crystal B")
			elseif crystalNum == 2 then
				crystal = CreateMOSRotating("D74CryoGun Midair Crystal C")
			elseif crystalNum == 3 then
				crystal = CreateMOSRotating("D74CryoGun Midair Crystal D")
			end
		end
		crystal.Pos = impactLocation
		local fog = CreateMOSParticle("D74CryoGun Fog Particle")
		fog.Pos = crystal.Pos
		fog.Vel = Vector(0, -2)
		MovableMan:AddParticle(fog)
		MovableMan:AddParticle(crystal)
		self:GibThis()
	else
		if SceneMan:CastStrengthRay(self.Pos, self.Vel * velFactor, 0, impactLocation, 0, 0, true) then
			if crystalNum == 0 then
				crystal = CreateMOSRotating("D74CryoGun Terrain Crystal A")
			elseif crystalNum == 1 then
				crystal = CreateMOSRotating("D74CryoGun Terrain Crystal B")
			elseif crystalNum == 2 then
				crystal = CreateMOSRotating("D74CryoGun Terrain Crystal C")
			elseif crystalNum == 3 then
				crystal = CreateMOSRotating("D74CryoGun Terrain Crystal D")
			end
			crystal.Pos = impactLocation
			local fog = CreateMOSParticle("D74CryoGun Fog Particle")
			fog.Pos = crystal.Pos
			fog.Vel = Vector(0, -2)
			MovableMan:AddParticle(fog)
			MovableMan:AddParticle(crystal)
			self:GibThis()
		end
	end
end
