-- How each gun looks when aiming down its sights.
-- Height and EyeRelief place the camera behind the sight, Fov is the zoom (smaller is closer),
-- and Style picks the shape of the sight.
return {
	Pistol = { Height = 0.36, EyeRelief = 0.95, Style = "Pistol", Fov = 76, Width = 0.9, Accent = Color3.fromRGB(225, 230, 217) },
	Deagle = { Height = 0.42, EyeRelief = 0.86, Style = "HeavyPistol", Fov = 64, Width = 1.12, Accent = Color3.fromRGB(225, 228, 228) },
	BalancedAR = { Height = 0.62, EyeRelief = 0.82, Style = "OpenIron", Fov = 67, Zoom = 1.22, Width = 1, Accent = Color3.fromRGB(201, 217, 194) },
	FastAR = { Height = 0.66, EyeRelief = 0.82, Style = "OpenIron", Fov = 69, Zoom = 1.18, Width = 0.92, Accent = Color3.fromRGB(189, 210, 221) },
	HeavyAR = { Height = 0.44, EyeRelief = 0.82, Style = "Notch", Fov = 65, Width = 1.08, Accent = Color3.fromRGB(217, 202, 177) },
	ReliableSMG = { Height = 0.57, EyeRelief = 0.86, Style = "OpenIron", Fov = 84, Zoom = 1.06, Width = 1, Accent = Color3.fromRGB(188, 221, 209) },
	CloseSMG = { Height = 0.57, EyeRelief = 0.86, Style = "OpenIron", Fov = 86, Zoom = 1.03, Width = 1.12, Accent = Color3.fromRGB(219, 204, 191) },
	Shotgun = { Height = 0.32, EyeRelief = 0.88, Style = "Bead", Fov = 77, Width = 1, Accent = Color3.fromRGB(234, 225, 201) },
	Sniper = { Height = 0.52, EyeRelief = 0.4, Style = "Sniper", Fov = 28, Width = 1, Accent = Color3.fromRGB(220, 220, 220) },
}
