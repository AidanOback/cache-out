-- The plain grey "test map" look used on the castle arena, and the red line around extraction zones.
return {
	-- The checker pattern is taken from the imported castle model when it has one.
	-- If it does not, put the Roblox id of the uploaded GB_Checker.png image here.
	CheckerTexture = "",
	-- How many studs one checker tile covers.
	TileSize = 8,
	Color = Color3.fromRGB(195, 195, 195),
	Material = Enum.Material.Concrete,
	-- The line drawn around an extraction zone: its colour, width and height above the floor.
	BorderColor = Color3.fromRGB(238, 55, 62),
	BorderWidth = 0.14,
	BorderLift = 0.12,
}
