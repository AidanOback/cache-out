-- Plays short local cues and positional gunshots using a bounded set of voices.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.AudioConfig)
local Audio = {}
local random = Random.new()
local localVoices, worldVoices = {}, {}
local group

-- Warms the audio cache without holding up the rest of the client startup.
function Audio.Start()
	if group then return end
	group = Instance.new("SoundGroup")
	group.Name = "CacheOutEffects"
	group.Parent = SoundService
	local templates, added = {}, {}
	local function queue(clip)
		if added[clip.SoundId] then return end
		added[clip.SoundId] = true
		local sound = Instance.new("Sound")
		sound.SoundId = clip.SoundId
		table.insert(templates, sound)
	end
	for _, profile in Config.Gunshots do queue(profile.Clip) end
	for _, clip in Config.Cues do queue(clip) end
	task.spawn(function()
		ContentProvider:PreloadAsync(templates)
		for _, sound in templates do sound:Destroy() end
	end)
end

-- Finds an idle voice or reuses the oldest one when the pool is full.
local function takeVoice(voices, limit, positional, now)
	local oldest
	for _, voice in voices do
		if now - voice.StartedAt > 0.12 and not voice.Sound.IsPlaying then return voice end
		if not oldest or voice.StartedAt < oldest.StartedAt then oldest = voice end
	end
	if #voices == limit then return oldest end
	local sound = Instance.new("Sound")
	sound.Name = "CacheOutVoice"
	sound.SoundGroup = group
	local emitter
	if positional then
		emitter = Instance.new("Attachment")
		emitter.Name = "CacheOutShotAudio"
		emitter.Parent = Workspace.Terrain
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 14
	end
	sound.Parent = emitter or SoundService
	local voice = { Sound = sound, Emitter = emitter }
	table.insert(voices, voice)
	return voice
end

-- Plays one clip, optionally from a point in the world.
local function play(clip, pitch, origin, distance)
	if not group then Audio.Start() end
	local now = os.clock()
	local voice = origin and takeVoice(worldVoices, 20, true, now) or takeVoice(localVoices, 12, false, now)
	local sound = voice.Sound
	sound:Stop()
	voice.StartedAt = now
	if origin then
		voice.Emitter.WorldPosition = origin
		sound.RollOffMaxDistance = distance
	end
	sound.SoundId = clip.SoundId
	sound.Volume = clip.Volume
	sound.PlaybackSpeed = pitch
	local startTime = clip.StartTime or 0
	sound.PlaybackRegionsEnabled = clip.EndTime ~= nil
	if clip.EndTime then sound.PlaybackRegion = NumberRange.new(startTime, clip.EndTime) end
	sound.TimePosition = startTime
	sound:Play()
end

-- Plays a weapon report. An origin is present only for other players and bots.
function Audio.Shot(weaponId, origin)
	local profile = Config.Gunshots[weaponId] or Config.Gunshots.Pistol
	if origin then
		local camera = Workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - origin).Magnitude > profile.Distance then return end
	end
	play(profile.Clip, profile.Pitch * random:NextNumber(0.97, 1.03), origin, profile.Distance)
end

-- Plays a short confirmation heard only by this player.
function Audio.Cue(name, pitch)
	play(Config.Cues[name], pitch or 1)
end

return Audio
