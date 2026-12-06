-- Works out a gun's numbers once an attachment is fitted. Both the server and the player's
-- device use this, so the ammo counter and recoil on screen match what the server allows.
local Weapons = require(script.Parent.WeaponConfig)
local Config = require(script.Parent.AttachmentConfig)
-- Fitted guns are worked out once and remembered here.
local Attachments = { Cache = {} }

-- The settings for an attachment, or nothing if there is no attachment with that id.
function Attachments.Get(id)
	return type(id) == "string" and Config.Attachments[id] or nil
end

-- True if a player of this level may fit the attachment.
function Attachments.Unlocked(id, level)
	local attachment = Attachments.Get(id)
	return attachment ~= nil and level >= attachment.Level
end

-- A gun's numbers with an attachment fitted. With no attachment (or an unknown one) this is
-- just the gun's own numbers. Returns nothing if the item is not a gun.
function Attachments.Apply(weaponId, attachmentId)
	local base = Weapons.Weapons[weaponId]
	local attachment = Attachments.Get(attachmentId)
	if not base or not attachment then return base end
	local key = weaponId .. "/" .. attachmentId
	local fitted = Attachments.Cache[key]
	if not fitted then
		fitted = table.clone(base)
		-- Base points back at the plain gun, for anything that needs to know which gun this is.
		fitted.Base, fitted.Attachment = base, attachmentId
		fitted.MagazineSize = math.max(1, math.floor(base.MagazineSize * (attachment.MagazineScale or 1) + 0.5))
		fitted.Recoil = base.Recoil * (attachment.RecoilScale or 1)
		fitted.Range = base.Range * (attachment.RangeScale or 1)
		fitted.FalloffStart = base.FalloffStart * (attachment.RangeScale or 1)
		Attachments.Cache[key] = fitted
	end
	return fitted
end

return Attachments
