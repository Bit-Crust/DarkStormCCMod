function Create(self)
	self.checkRange = 50
	self.target = null
	self.disruptPower = self.Mass --mass is set by whatever creates the disruption
	self.disruptTime = 0
	self.disruptTimer = Timer()
	self.isDisrupting = true

	for actor in MovableMan.Actors do
		local avgx = actor.Pos.X - self.Pos.X
		local avgy = actor.Pos.Y - self.Pos.Y
		local dist = math.sqrt(avgx ^ 2 + avgy ^ 2)
		if dist <= self.checkRange then
			self.checkRange = dist
			self.target = actor
		end
	end

	if MovableMan:ValidMO(self.target) then
		if self.target.Mass > 0 then
			self.disruptTime = (self.disruptPower / self.target.Mass) * 1000
		else
			self.disruptTime = self.disruptPower
		end
	end
end

function Update(self)
	if MovableMan:ValidMO(self.target) and self.isDisrupting then
		if self.disruptTimer:IsPastSimMS(self.disruptTime) then
			self.target:SetControllerMode(Controller.CIM_AI, -1)
			self.Pos = self.target.Pos
			self.Lifetime = 1
			self.isDisrupting = false
		else
			self.target:SetAimAngle(math.random(math.pi / -2, math.pi / 2))
			self.target:SetControllerMode(Controller.CIM_DISABLED, -1)
			self.Age = 1
			self:NotResting()
			self.ToSettle = false
			self.ToDelete = false
		end
	end
end
