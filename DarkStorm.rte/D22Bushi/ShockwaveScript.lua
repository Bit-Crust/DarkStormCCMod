function Create(self)
	self.animTimer = Timer()
	self.animTime = 0
end

function Update(self)
	if self.animTimer:IsPastSimMS(self.animTime) then
		if self.Frame < self.FrameCount - 1 then
			self.Frame = self.Frame + 1
			self.animTimer = Timer()
		else
			self.Lifetime = 1
		end
	end
end
