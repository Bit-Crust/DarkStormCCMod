function Create(self)
	self.target = nil

	self.damageTimer = Timer()
	self.baseDamageTime = 250
	self.Lifetime = 4000
	self.damageTime = 0
	self.referenceMass = 150
	self.damage = 1
	self.ageTimer = Timer()

	local closest = 10
	for actor in MovableMan.Actors do
		local distVect = SceneMan:ShortestDistance(self.Pos, actor.Pos, true)
		local dist = distVect.Magnitude
		if dist <= closest and actor.PresetName ~= "Pyro Oni" then
			closest = dist
			self.target = actor
		end
	end

	if self.target ~= nil then
		self.damageTime = self.baseDamageTime * (math.abs(self.target.Mass) / self.referenceMass)
	end
end

function Update(self)
	if not (self.ageTimer:IsPastSimMS(self.Lifetime)) then
		self:NotResting()
		self.Age = 0
		self.ToSettle = false
		self.ToDelete = false

		if MovableMan:ValidMO(self.target) then
			self.Pos = self.target.Pos

			if self.damageTimer:IsPastSimMS(self.damageTime) then
				self.damageTimer = Timer()
				self.target.Health = self.target.Health - self.damage
			end
		end
	else
		self.target = nil
		self.Lifetime = 1
	end
end
