function Create(self)
	self.target = nil

	self.baseLifetime = 100
	self.Lifetime = 1
	self.referenceMass = 150
	self.damage = 5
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
		self.target.Health = self.target.Health - self.damage
		self.Lifetime = self.baseLifetime * (math.abs(self.target.Mass) / self.referenceMass)
	end
end

function Update(self)
	if MovableMan:ValidMO(self.target) then
		self.Pos = self.target.Pos
		self:NotResting()
		self.Age = 0
		self.ToSettle = false
		self.ToDelete = false

		if self.ageTimer:IsPastSimMS(self.Lifetime) then
			self.target = nil
			self.Lifetime = 1
		end
	else
		self.Lifetime = 1
	end
end
