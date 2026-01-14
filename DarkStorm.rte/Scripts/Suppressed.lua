function Create(self)
	self.velFactor = GetPPM() * TimerMan.DeltaTimeSecs
end

function Update(self)
	if not self.HitsMOs then
		local targetID = SceneMan:CastMORay(self.Pos, self.Vel * self.velFactor, -1, -1, false, 0)
		if targetID ~= 255 and MovableMan:GetMOFromID(targetID).GetsHitByMOs then
			self.HitsMOs = true
		end
	end
end
