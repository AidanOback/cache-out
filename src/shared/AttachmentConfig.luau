-- Gun attachments. A player fits one at a time in the lobby (Weapons), and it goes on the gun
-- they start each raid with. Attachments unlock by level, like the guns do.
return {
	-- The order they are shown in.
	Order = { "ExtendedMag", "Compensator", "LongBarrel" },
	-- Level is the level needed to fit it. The Scale values multiply the gun's own numbers:
	-- MagazineScale changes rounds per magazine, RecoilScale changes kick (below 1 is less),
	-- and RangeScale changes both how far shots reach and how far they keep full damage.
	Attachments = {
		ExtendedMag = { DisplayName = "Extended Magazine", ShortName = "EXT MAG", Level = 1,
			Description = "25% more rounds in every magazine.", MagazineScale = 1.25 },
		Compensator = { DisplayName = "Compensator", ShortName = "COMPENSATOR", Level = 3,
			Description = "20% less recoil on every shot.", RecoilScale = 0.8 },
		LongBarrel = { DisplayName = "Long Barrel", ShortName = "LONG BARREL", Level = 5,
			Description = "25% more range, and damage holds up further out.", RangeScale = 1.25 },
	},
}
