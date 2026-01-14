function Create(self)
	self.IgnoresTeamHits = false;
	self.Status = Actor.UNSTABLE;
	if self.EquippedItem then
		local removedItem = self:RemoveInventoryItem(self.EquippedItem.PresetName);
		MovableMan:AddItem(ToHeldDevice(removedItem));
	end
	if self.EquippedBGItem then
		local removedItem = self:RemoveInventoryItem(self.EquippedBGItem.PresetName);
		MovableMan:AddItem(ToHeldDevice(removedItem));
	end
end

function Update(self)
	if self.Vel.Magnitude <= 2 then
		local ref = ToAHuman(PresetMan:GetPreset(self.ClassName, self.PresetName, self.ModuleName));
		self.IgnoresTeamHits = ref.IgnoresTeamHits;
		self:DisableScript("DarkStorm.rte/Scripts/TempProjectile.lua");
	else
		self.IgnoresTeamHits = false;
		self.Status = Actor.UNSTABLE;
	end
end