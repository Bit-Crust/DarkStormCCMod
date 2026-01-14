function Create(self)
	self.target = nil
	self.shockTimer = Timer()
	self.shockPower = 5000
	self.shockTime = 0

	local checkDist = 10
	for actor in MovableMan.Actors do
		local avgx = actor.Pos.X - self.Pos.X
		local avgy = actor.Pos.Y - self.Pos.Y
		local dist = math.sqrt(avgx ^ 2 + avgy ^ 2)
		if dist < checkDist then
			checkDist = dist
			self.target = actor
		end
	end

	if self.target ~= nil and self.target.Mass ~= 0 then
		self.shockTime = (self.referenceMass / math.abs(self.target.Mass)) * self.baseShockTime
	end
end

function Update(self)
	if not (self.shockTimer:IsPastSimMS(self.shockTime)) and MovableMan:ValidMO(self.target) then
		self.target:SetAimAngle(math.random(math.pi / -2, math.pi / 2))
		self.target:SetControllerMode(Controller.CIM_DISABLED, -1)
		self.Pos = self.target.Pos
		self:NotResting()
		self.Age = 0
		self.ToSettle = false
		self.ToDelete = false
	else
		self.Lifetime = 1
		if MovableMan:ValidMO(self.target) then
			self.target:SetControllerMode(Controller.CIM_AI, -1)
		end
	end
end
