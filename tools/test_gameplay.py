"""Run actual inventory/storage modules in Luau with mocked Roblox services.

Usage: python tools/test_gameplay.py tools/luau/luau.exe
This checks data behavior; use Studio for physics, remotes and UI testing.
"""
from pathlib import Path
import subprocess
import sys
import json
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]

def source(path):
    return (ROOT / path).read_text(encoding="utf-8")

prelude = r'''
local Vector3 = {}
local vectorMeta = {}
function Vector3.new(x, y, z) return setmetatable({X = x, Y = y, Z = z}, vectorMeta) end
function vectorMeta.__index(v, key)
    if key == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
    if key == "Unit" then return v / v.Magnitude end
    if key == "Lerp" then return function(a, b, t) return a + (b - a) * t end end
    if key == "Dot" then return function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end end
    if key == "Cross" then return function(a, b)
        return Vector3.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X)
    end end
end
function vectorMeta.__add(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function vectorMeta.__sub(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function vectorMeta.__unm(a) return Vector3.new(-a.X, -a.Y, -a.Z) end
function vectorMeta.__mul(a, b)
    if type(a) == "number" then return b * a end
    if type(b) == "number" then return Vector3.new(a.X * b, a.Y * b, a.Z * b) end
    return Vector3.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
function vectorMeta.__div(a, b) return Vector3.new(a.X / b, a.Y / b, a.Z / b) end
Vector3.zero, Vector3.yAxis = Vector3.new(0, 0, 0), Vector3.new(0, 1, 0)
Vector3.xAxis = Vector3.new(1, 0, 0)
Vector3.one = Vector3.new(1, 1, 1)
Vector3.zAxis = Vector3.new(0, 0, 1)
local function typeof(value) return getmetatable(value) == vectorMeta and "Vector3" or (type(value) == "table" and value.ClassName and "Instance") or type(value) end
local Vector2 = {new = function(x, y) return Vector3.new(x, y, 0) end}
Vector2.zero = Vector2.new(0, 0)
local Color3 = {fromRGB = function(...) return setmetatable({...}, {__index = {ToHSV = function() return 0, 0.3, 0.6 end, Lerp = function(a, b, t) return setmetatable({a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t, a[3]+(b[3]-a[3])*t}, getmetatable(a)) end}}) end}
Color3.new = Color3.fromRGB
local UDim2 = {fromOffset = function(...) return {...} end, fromScale = function(...) return {...} end}
UDim2.new = function(x, xo, y, yo) return {x, xo, y, yo, X = {Scale = x or 0, Offset = xo or 0}, Y = {Scale = y or 0, Offset = yo or 0}} end
UDim2.fromOffset = function(x, y) local value = UDim2.new(0, x, 0, y); value[1], value[2] = x, y; return value end
UDim2.fromScale = function(x, y) local value = UDim2.new(x, 0, y, 0); value[1], value[2] = x, y; return value end
local UDim = {new = function(scale, offset) return {Scale = scale, Offset = offset} end}
local modules = {}
local function require(name) return assert(modules[name], "Missing test dependency: " .. tostring(name)) end
local script = {Parent = {ScopeBlur = "ScopeBlur", CityCollision = "CityCollision", CityCollisionData = "CityCollisionData", PracticalLighting = "PracticalLighting", Lobby2Appearance = "Lobby2Appearance", RangeConnection = "RangeConnection", LobbyHeldItem = "LobbyHeldItem", CustomizeService = "CustomizeService", MenuState = "MenuState", ProgressionConfig = "ProgressionConfig", ProgressionRules = "ProgressionRules", ProgressionService = "ProgressionService", MarketBackend = "MarketBackend", RaidDeployment = "RaidDeployment", LightingPresets = "LightingPresets", RangeTargets = "RangeTargets", ShootingRangeAppearance = "ShootingRangeAppearance", CaptureHold = "CaptureHold", ShootingRangeService = "ShootingRangeService", ShootingRangeDisplay = "ShootingRangeDisplay", WeaponConfig = "WeaponConfig", StorageService = "StorageService", MovementConfig = "MovementConfig",
	FirearmGeometry = "FirearmGeometry", WeaponVisualConfig = "WeaponVisualConfig", WeaponSightConfig = "WeaponSightConfig", AbilityConfig = "AbilityConfig", SensorConfig = "SensorConfig", SensorService = "SensorService", CharacterViewport = "CharacterViewport",
	RoundConfig = "RoundConfig", CombatConfig = "CombatConfig", ExtractionCatalog = "ExtractionCatalog", ExtractionOdds = "ExtractionOdds", HealthService = "HealthService",
	ChestService = "ChestService", ExtractionRng = "ExtractionRng", MapRegistry = "MapRegistry", RaidQueue = "RaidQueue",
	MomentumMotor = "MomentumMotor", ArenaService = "ArenaService", GroundItemService = "GroundItemService",
    ExtractionBorder = "ExtractionBorder", LobbyDecor = "LobbyDecor", ArenaAppearance = "ArenaAppearance", InventoryStore = "InventoryStore", MeleeCombat = "MeleeCombat", AbilityService = "AbilityService"}}
script.Parent.RebirthTestPanel = "RebirthTestPanel"
script.Parent.UITheme, script.Parent.UIIcons = "UITheme", "UIIcons"
script.Parent.ResultToast = "ResultToast"
for _, name in {"CosmeticConfig", "CosmeticModels", "CosmeticService", "PlayerListStats", "EventConfig", "EventSchedule", "EventService", "BotConfig", "BotBrain", "BotRig", "BotService", "WeaponBallistics"} do script.Parent[name] = name end
-- Minimal value types used by worn cosmetic effects.
-- Globals, not locals: the generated chunk is already near Luau's 200-local limit.
do
    local function valueType() return {new = function(...) return {...} end} end
    ColorSequence, ColorSequenceKeypoint, NumberSequence, NumberSequenceKeypoint, NumberRange = valueType(), valueType(), valueType(), valueType(), valueType()
end
for _, name in {"CityAppearance", "RangeCollision", "MapPreviewService", "MapVote", "RailCollision", "RailCollisionData", "BreakableGlass", "CityLoot", "CityCrane", "CityDetailData", "CityDetails", "WeaponRecoilConfig", "ItemInspect"} do script.Parent[name] = name end
for _, name in {"BuffConfig", "AttachmentConfig", "WeaponAttachments", "BuffService", "RaidRules", "HelpScreen", "TitleScreen"} do script.Parent[name] = name end
'''

mocks = r'''
local database = {}
local failRead, failAfterWrite = false, false
local dataStore = {}
function dataStore:GetAsync(key)
    if failRead then error("Simulated read outage") end
    return database[key]
end
function dataStore:UpdateAsync(key, transform)
    database[key] = transform(database[key])
    if failAfterWrite then error("Simulated lost write acknowledgement") end
    return database[key]
end
local sequence = 0
local function signal()
    local callbacks = {}
    return {Connect = function(_, callback) table.insert(callbacks, callback) end,
        Fire = function(_, ...) for _, callback in callbacks do callback(...) end end}
end
local services = {
    GuiService = {MenuOpened = signal(), MenuClosed = signal()},
    PathfindingService = {},
    ServerStorage = {},
    DataStoreService = {GetDataStore = function() return dataStore end},
    HttpService = {GenerateGUID = function() sequence += 1; return "award-" .. sequence end},
    Players = {PlayerRemoving = signal(), PlayerAdded = signal(), LocalPlayer = {CharacterAdded = signal(), GetAttribute = function() end}},
    ReplicatedStorage = {Shared = {ChestConfig = "ChestConfig", RoundConfig = "RoundConfig", ItemConfig = "ItemConfig", WeaponConfig = "WeaponConfig", ArenaLayout = "ArenaLayout", MovementConfig = "MovementConfig", MovementRules = "MovementRules", AbilityConfig = "AbilityConfig"}},
    RunService = {IsStudio = function() return false end, BindToRenderStep = function() end, Heartbeat = signal()},
    ContextActionService = {BindActionAtPriority = function() end, UnbindAction = function() end},
    UserInputService = {WindowFocusReleased = signal(), WindowFocused = signal(), InputChanged = signal(), InputEnded = signal(),
        GetFocusedTextBox = function() end, IsMouseButtonPressed = function() return false end},
    Workspace = {GetDescendants = function() return {} end, SetAttribute = function(self, name, value) self[name] = value end, GetAttribute = function(self, name) return self[name] end, Blockcast = function() end,
        GetAttributeChangedSignal = function() return signal() end},
    TweenService = {Create = function(_, object, _, goal) return {Play = function() for key, value in goal do object[key] = value end end} end},
}
math.randomseed(123)
local Random = {new = function() return {NextInteger = function(_, minimum, maximum) return math.random(minimum, maximum) end,
    NextNumber = function(_, minimum, maximum) return minimum + (maximum - minimum) * math.random() end} end}
local RaycastParams = {new = function() return {} end}
local DateTime = {now = function() return {ToLocalTime = function() return {Hour = 21, Minute = 30, Second = 0} end} end}
local Enum = {
    HumanoidDisplayDistanceType = {None = "None"}, HumanoidHealthDisplayType = {AlwaysOff = "AlwaysOff"},ScreenInsets = {DeviceSafeInsets = "DeviceSafeInsets"}, RaycastFilterType = {Include = "Include", Exclude = "Exclude"}, Material = {Air = "Air"}}
Enum.SurfaceType = {Smooth = "Smooth"}
Enum.Font = {GothamBold = "GothamBold", Code = "Code"}
Enum.NormalId = {Bottom = "Bottom", Front = "Front", Back = "Back", Top = "Top", Left = "Left", Right = "Right", GetEnumItems = function() return {"Front", "Back", "Top", "Bottom", "Left", "Right"} end}
Enum.SurfaceGuiSizingMode = {PixelsPerStud = "PixelsPerStud", FixedSize = "FixedSize"}
setmetatable(Enum.Material, {__index = function(self, key) rawset(self, key, key); return key end})
Enum.KeyCode = setmetatable({}, {__index = function(self, key)
    local value = {Name = key, EnumType = self}; rawset(self, key, value); return value
end})
Enum.UserInputType = {MouseButton1 = "MouseButton1", MouseButton2 = "MouseButton2"}
Enum.UserInputState = {Begin = "Begin", End = "End", Cancel = "Cancel"}
Enum.ContextActionResult = {Sink = "Sink", Pass = "Pass"}
Enum.ContextActionPriority = {High = {Value = 2000}}
Enum.RenderPriority = {Input = {Value = 100}}
Enum.MouseBehavior = {Default = "Default", LockCenter = "LockCenter"}
Enum.ActuatorRelativeTo = {World = "World"}
Enum.VelocityConstraintMode = {Vector = "Vector", Plane = "Plane"}
Enum.Material.Metal, Enum.Material.Neon = "Metal", "Neon"
Enum.HighlightDepthMode = {Occluded = "Occluded"}
for _, name in {"Font", "TextXAlignment", "TextYAlignment", "ApplyStrokeMode", "ZIndexBehavior", "FillDirection", "HorizontalAlignment", "SortOrder", "AutomaticSize"} do
    Enum[name] = Enum[name] or {}
    setmetatable(Enum[name], {__index = function(self, key) rawset(self, key, key); return key end})
end
Enum.HumanoidStateType = {Climbing = "Climbing", Running = "Running", Freefall = "Freefall"}
Enum.PartType = {Ball = "Ball", Block = "Block", Cylinder = "Cylinder"}
Enum.CollisionFidelity = {Box = "Box", PreciseConvexDecomposition = "PreciseConvexDecomposition"}
Enum.ModelStreamingMode = {Nonatomic = "Nonatomic", Atomic = "Atomic"}
Enum.PathStatus = {Success = "Success", NoPath = "NoPath"}
local objects, networkEvents = {}, {}
local function object(class)
    local part = {Name = class, ClassName = class, ZIndex = 1, TextSize = 14, Text = "", Visible = true, Enabled = true, AbsoluteSize = Vector2.new(1280, 720), AbsolutePosition = Vector2.zero, CanQuery = true, CanTouch = true, Attributes = {}, Transparency = 0, MaterialVariant = "", Anchored = true, CanCollide = true}
    if class == "Part" or class == "MeshPart" or class == "WedgePart" then part.Touched = signal() end
    part.InputBegan, part.InputEnded = signal(), signal()
    if class == "TextButton" then
        part.SelectionGained, part.SelectionLost = signal(), signal()
        part.Activated, part.MouseButton1Down, part.MouseEnter, part.MouseLeave = signal(), signal(), signal(), signal()
    end
    if class == "TextBox" then part.FocusLost = signal() end
    local propertySignals, attributeSignals = {}, {}
    function part:GetPropertyChangedSignal(name) propertySignals[name] = propertySignals[name] or signal(); return propertySignals[name] end
    function part:GetAttributeChangedSignal(name) attributeSignals[name] = attributeSignals[name] or signal(); return attributeSignals[name] end
    function part:WaitForChild(name) return assert(self:FindFirstChild(name), "Missing child " .. name) end
    if class == "ProximityPrompt" then part.Triggered = signal() end
    if class == "Humanoid" then
        part.Died = signal()
        function part:TakeDamage(amount)
            local previous = self.Health
            self.Health = math.max(0, previous - amount)
            if previous > 0 and self.Health <= 0 then self.Died:Fire() end
        end
    end
    if class == "RemoteEvent" then
		part.OnServerEvent = signal()
        function part:FireClient(who, action, value) table.insert(networkEvents, {Player = who, Action = action, Value = value}) end
        function part:FireAllClients(action, value) table.insert(networkEvents, {Action = action, Value = value}) end
    end
    function part:SetAttribute(key, value) self.Attributes[key] = value end
    function part:GetAttribute(key) return self.Attributes[key] end
    function part:IsA(name) return name == class or name == "GuiObject" and table.find({"Frame", "TextLabel", "TextButton", "TextBox", "ScrollingFrame", "ViewportFrame"}, class) ~= nil or name == "Light" and table.find({"PointLight", "SpotLight", "SurfaceLight"}, class) ~= nil or name == "BasePart" and (class == "Part" or class == "WedgePart" or class == "MeshPart" or class == "TrussPart" or class == "SpawnLocation") end
    function part:IsDescendantOf(ancestor)
        local parent = self.Parent
        while type(parent) == "table" do if parent == ancestor then return true end; parent = parent.Parent end
        return false
    end
    function part:GetChildren()
        local children = {}
        for _, child in objects do if child.Parent == self then table.insert(children, child) end end
        return children
    end
    function part:GetDescendants()
        local result = {}
        -- A global scan for every child makes large map fixtures quadratic.
        -- Roblox does not promise descendant ordering, so one ancestry scan suffices.
        for _, child in objects do if child:IsDescendantOf(self) then table.insert(result, child) end end
        return result
    end
    function part:FindFirstChild(name)
        for _, child in self:GetChildren() do if child.Name == name then return child end end
    end
    function part:FindFirstChildOfClass(class)
        for _, child in self:GetChildren() do if child:IsA(class) then return child end end
    end
    function part:Clone()
        local copy = object(class)
        for key, value in self do
            if type(value) ~= "function" and key ~= "Parent" then copy[key] = value end
        end
        copy.Attributes = table.clone(self.Attributes)
        for _, child in self:GetChildren() do child:Clone().Parent = copy end
        return copy
    end
    function part:ClearAllChildren() for _, child in self:GetChildren() do child:Destroy() end end
    function part:Destroy() self:ClearAllChildren(); self.Destroyed = true; self.Parent = nil end
    setmetatable(part, {__index = function(self, key) if key == "Position" then return self.CFrame and self.CFrame.Position end; if key == "Caption" then return self:FindFirstChild(key) end end})
    table.insert(objects, part)
    return part
end
local Instance = {new = function(class)
    if class == "Attachment" or class == "LinearVelocity" then
        return {Destroy = function(self) self.Destroyed = true; self.Parent = nil end}
    end
    if class ~= "BindableEvent" then return object(class) end
    local event = signal()
    return {Event = event, Fire = function(_, ...) event:Fire(...) end}
end}
local CFrame = {}
local frameMeta = {}
local frameMethods = {}
function frameMethods:PointToWorldSpace(p)
    return self.Position + self.RightVector * p.X + self.UpVector * p.Y - self.LookVector * p.Z
end
function frameMethods:PointToObjectSpace(p)
    local offset = p - self.Position
    return Vector3.new(offset:Dot(self.RightVector), offset:Dot(self.UpVector), -offset:Dot(self.LookVector))
end
function frameMethods:VectorToObjectSpace(p)
    return Vector3.new(p:Dot(self.RightVector), p:Dot(self.UpVector), -p:Dot(self.LookVector))
end
function frameMethods:VectorToWorldSpace(p)
    return self.RightVector * p.X + self.UpVector * p.Y - self.LookVector * p.Z
end
function frameMethods:ToOrientation() return 0, math.atan2(-self.LookVector.X, -self.LookVector.Z), 0 end
frameMeta.__index = frameMethods
frameMeta.__add = function(a, b)
    return setmetatable({Position = a.Position + b, RightVector = a.RightVector, UpVector = a.UpVector, LookVector = a.LookVector}, frameMeta)
end
frameMeta.__mul = function(a, b)
    local result = a + (a:PointToWorldSpace(b.Position) - a.Position)
    result.RightVector = a:PointToWorldSpace(b.RightVector) - a.Position
    result.UpVector = a:PointToWorldSpace(b.UpVector) - a.Position
    result.LookVector = a:PointToWorldSpace(b.LookVector) - a.Position
    return result
end
function CFrame.new(x, y, z)
    return setmetatable({Position = typeof(x) == "Vector3" and x or Vector3.new(x or 0, y or 0, z or 0),
        RightVector = Vector3.xAxis, UpVector = Vector3.yAxis, LookVector = -Vector3.zAxis}, frameMeta)
end
function CFrame.lookAt(position, target, up)
    local look = (target - position).Unit
    local right = look:Cross(up or Vector3.yAxis).Unit
    return setmetatable({Position = position, RightVector = right, UpVector = right:Cross(look), LookVector = look}, frameMeta)
end
frameMeta.__sub = function(frame, offset) return frame + -offset end
function CFrame.Angles(_, yaw)
    return CFrame.lookAt(Vector3.zero, Vector3.new(-math.sin(yaw or 0), 0, -math.cos(yaw or 0)))
end
function CFrame.fromMatrix(position, right, up, back)
    return setmetatable({Position = position, RightVector = right, UpVector = up, LookVector = -(back or right:Cross(up))}, frameMeta)
end
function frameMethods:ToObjectSpace(other)
    return CFrame.fromMatrix(self:PointToObjectSpace(other.Position),
        self:PointToObjectSpace(self.Position + other.RightVector),
        self:PointToObjectSpace(self.Position + other.UpVector),
        self:PointToObjectSpace(self.Position - other.LookVector))
end
function frameMethods:Lerp(other, alpha)
    if alpha <= 0 then return self end
    if alpha >= 1 then return other end
    return CFrame.fromMatrix(self.Position:Lerp(other.Position, alpha), self.RightVector:Lerp(other.RightVector, alpha).Unit,
        self.UpVector:Lerp(other.UpVector, alpha).Unit)
end
-- Model pivots transform all descendant parts, including cosmetic impact marks.
local basicObject = object
object = function(class)
    local instance = basicObject(class)
    if class == "Model" then
        function instance:GetBoundingBox()
            local low, high
            for _, child in self:GetDescendants() do
                if child:IsA("BasePart") then
                    local a, b = modules.MapGeometry.Bounds(child)
                    low = low and Vector3.new(math.min(low.X,a.X),math.min(low.Y,a.Y),math.min(low.Z,a.Z)) or a
                    high = high and Vector3.new(math.max(high.X,b.X),math.max(high.Y,b.Y),math.max(high.Z,b.Z)) or b
                end
            end
            return CFrame.new((low + high) / 2), high - low
        end
        function instance:GetPivot() return self.PrimaryPart and self.PrimaryPart.CFrame or self.WorldPivot or CFrame.new() end
        function instance:GetScale() return self.Scale or 1 end
        function instance:ScaleTo(scale)
            local ratio, origin = scale / self:GetScale(), self:GetPivot()
            for _, child in self:GetDescendants() do
                if child:IsA("BasePart") then
                    local cf = origin:ToObjectSpace(child.CFrame)
                    child.Size *= ratio
                    child.CFrame = origin * (cf + cf.Position * (ratio - 1))
                end
            end
            self.Scale = scale
        end
        function instance:PivotTo(destination)
            local origin = self:GetPivot()
            for _, child in self:GetDescendants() do
                if child:IsA("BasePart") and child.CFrame then
                    local cf = child.CFrame
                    local localFrame = CFrame.fromMatrix(origin:PointToObjectSpace(cf.Position),
                        origin:PointToObjectSpace(origin.Position + cf.RightVector),
                        origin:PointToObjectSpace(origin.Position + cf.UpVector),
                        origin:PointToObjectSpace(origin.Position - cf.LookVector))
                    child.CFrame = destination * localFrame
                end
            end
            self.WorldPivot = destination
        end
    end
    return instance
end
local TweenInfo = {new = function() return {} end}
modules.GroundItemService = {Create = function() end, Scatter = function(origin, count)
    local positions = {}
    for index = 1, count do positions[index] = origin end
    return positions
end}
local now = 100
local weaponRemote = {OnServerEvent = signal(), IsA = function(_, class) return class == "RemoteEvent" end,
    FireClient = function(_, who, action, value) table.insert(networkEvents, {Player = who, Action = action, Value = value}) end,
    FireAllClients = function(_, action, value) table.insert(networkEvents, {Action = action, Value = value}) end}
services.ReplicatedStorage.FindFirstChild = function(_, name) return name == "WeaponRequest" and weaponRemote or nil end
services.Workspace.FindFirstChild = function() return nil end
services.ServerStorage.FindFirstChild = function() return nil end
services.Workspace.GetServerTimeNow = function() return now end
services.ReplicatedStorage.Shared.ItemStats = "ItemStats"
services.Players.GetPlayerFromCharacter = function(_, character) return character.Player end
services.Players.GetPlayers = function() return {} end
for _, name in {"RecoilProfile", "ProgressionConfig", "ProgressionRules", "ExtractionCatalog", "ExtractionOdds", "CombatConfig", "ExtractionRules", "LightingPresets", "EnvironmentLighting", "ShootingRangeAppearanceConfig", "NewRangeAppearanceConfig", "ShootingRangeConfig", "GreyboxConfig", "WeaponSightConfig", "WeaponVisualConfig", "WeaponModels", "SensorConfig", "ScanSweep", "MapConfig", "MapGeometry", "LobbyDecorConfig", "LobbyAppearanceConfig", "CosmeticConfig", "CosmeticModels", "EventConfig", "EventSchedule", "BotConfig", "WeaponBallistics", "BuffConfig", "AttachmentConfig", "WeaponAttachments", "RoundConfig"} do services.ReplicatedStorage.Shared[name] = name end
local os = setmetatable({clock = function() return now end}, {__index = os})
local game = {GameId = 123, GetService = function(_, name) return services[name] end, BindToClose = function() end}
-- Explicitly drive Save below so asynchronous failure/retry boundaries are reproducible.
local delayed = {}
local task = {spawn = function() end, defer = function() end, wait = function() end,
    delay = function(duration, callback) table.insert(delayed, {At = now + duration, Callback = callback}) end}
local function runDelayed()
    for index = #delayed, 1, -1 do
        if delayed[index].At <= now then local job = table.remove(delayed, index); job.Callback() end
    end
end
services.Lighting = object("Lighting")
services.Debris = {AddItem = function(_, instance, duration) task.delay(duration, function() instance:Destroy() end) end}
local warn = function() end
local function player(id)
    local attributes = {InRound = false}
    return {UserId = id, Parent = true,
        SetAttribute = function(_, key, value) attributes[key] = value end,
        GetAttribute = function(_, key) return attributes[key] end}
end
local function record(id, odds)
    return {Uid = id, RarityOdds = odds, DisplayName = "Golden Cache", ExtractedAt = 1}
end
local function itemCount(items)
    local count = 0
    for _, item in items do if item then count += 1 end end
    return count
end
local checks = 0
local function check(condition, message)
    assert(condition, message)
    checks += 1
    print("PASS: " .. message)
end
'''

tests = (ROOT / "tools" / "gameplay_cases.luau").read_text(encoding="utf-8")

parts = [prelude]
for name, path in [("WeaponConfig", "src/shared/WeaponConfig.luau"),
                   ("WeaponRecoilConfig", "src/shared/WeaponRecoilConfig.luau"),
                   ("RecoilProfile", "src/shared/RecoilProfile.luau"),
                   ("ItemConfig", "src/shared/ItemConfig.luau"),
                   ("RoundConfig", "src/shared/RoundConfig.luau"),
                   ("MapConfig", "src/shared/MapConfig.luau"),
                   ("SensorConfig", "src/shared/SensorConfig.luau"),
                   ("WeaponSightConfig", "src/shared/WeaponSightConfig.luau"),
                   ("ScanSweep", "src/shared/ScanSweep.luau"),
                   ("CosmeticConfig", "src/shared/CosmeticConfig.luau"),
                   ("ExtractionCatalog", "src/shared/ExtractionCatalog.luau"),
                   ("ExtractionOdds", "src/shared/ExtractionOdds.luau"),
                   ("ExtractionRules", "src/shared/ExtractionRules.luau"),
                   ("CombatConfig", "src/shared/CombatConfig.luau"),
                   ("MovementConfig", "src/shared/MovementConfig.luau"),
                   ("MovementRules", "src/shared/MovementRules.luau"),
                   ("AbilityConfig", "src/shared/AbilityConfig.luau"),
                   ("ItemStats", "src/shared/ItemStats.luau"),
                   ("ChestConfig", "src/shared/ChestConfig.luau"),
                   ("ArenaLayout", "src/shared/ArenaLayout.luau"),
                   ("BotConfig", "src/shared/BotConfig.luau"),
                   ("WeaponBallistics", "src/shared/WeaponBallistics.luau"),
                   ("BuffConfig", "src/shared/BuffConfig.luau"),
                   ("AttachmentConfig", "src/shared/AttachmentConfig.luau"),
                   ("WeaponAttachments", "src/shared/WeaponAttachments.luau")]:
    parts.append(f"modules.{name} = (function()\n{source(path)}\nend)()\n")
parts.append(mocks)
parts.append('services.ReplicatedStorage.Shared.CityAppearanceConfig = "CityAppearanceConfig"\nservices.ReplicatedStorage.Shared.RangeCollisionConfig = "RangeCollisionConfig"')
for name in ['GlassConfig', 'CityAppearanceConfig', 'RangeCollisionConfig', 'GuideConfig']:
    parts.append(f'services.ReplicatedStorage.Shared.{name} = "{name}"')
    parts.append(f"modules.{name} = (function()\n{source('src/shared/' + name + '.luau')}\nend)()\n")
parts.append(f"modules.LobbyAppearanceConfig = (function()\n{source('src/shared/LobbyAppearanceConfig.luau')}\nend)()\n")
for name in ["GreyboxConfig", "ProgressionConfig", "ProgressionRules", "LightingPresets", "EnvironmentLighting", "ShootingRangeAppearanceConfig", "NewRangeAppearanceConfig", "ShootingRangeConfig", "MapGeometry", "LobbyDecorConfig", "WeaponVisualConfig", "FirearmGeometry", "WeaponModels", "CosmeticModels", "EventConfig", "EventSchedule"]:
    parts.append(f"modules.{name} = (function()\n{source('src/shared/' + name + '.luau')}\nend)()\n")
for name in ["StorageService", "ProgressionService", "CosmeticService", "PlayerListStats", "EventService", "MarketBackend", "MarketService", "InventoryStore", "SensorService", "MapRegistry", "CityCollisionData", "RailCollisionData", "RailCollision", "BreakableGlass", "CityCrane", "CityDetailData", "CityDetails", "CityCollision", "CityLoot", "CityAppearance", "RangeCollision", "MapPreviewService", "MapVote", "PracticalLighting", "RaidQueue", "RaidDeployment", "Lobby2Appearance", "ArenaAppearance", "CharacterAppearance", "LobbyDecor", "ExtractionBorder", "ArenaService", "CaptureHold", "MeleeCombat", "AbilityService", "RaidRules", "BuffService", "ChestService", "HealthService", "BotBrain", "BotRig", "BotService", "ExtractionDisplay", "ExtractionRng", "ShootingRangeAppearance", "RangeTargets", "ShootingRangeDisplay", "RangeConnection", "ShootingRangeService", "CustomizeService"]:
    parts.append(f"modules.{name} = (function()\n{source('src/server/' + name + '.luau')}\nend)()\n")
# Existing cases must not depend on the weekday they run on: the Unix epoch falls between events.
parts.append("modules.EventService.Now = function() return 0 end\n")
# Existing cases describe four-player raids. Bots are switched on only inside bot_cases.
parts.append("modules.BotConfig.Enabled = false\n")
parts.append(f"modules.MenuState = (function()\n{source('src/client/MenuState.luau')}\nend)()\n")
parts.append('Enum.RenderFidelity = {Automatic = "Automatic"}\n')
for name in ["PompeiiVastRuntimeData", "ImportedMapPreparation"]:
    parts.append(f'script.Parent.{name} = "{name}"')
    parts.append(f"modules.{name} = (function()\n{source('src/server/' + name + '.luau')}\nend)()\n")
for name in ["GuideController", "GlassController", "UIIcons", "UITheme", "CombatFeedback", "HUDController", "MapVoteController", "RangePracticeController", "ResultToast", "SettingsMenu", "RebirthTestPanel", "InventoryController"]:
    parts.append(f"modules.{name} = (function()\n{source('src/client/' + name + '.luau')}\nend)()\n")
parts.append(f"modules.LobbyHeldItem = (function()\n{source('src/client/LobbyHeldItem.luau')}\nend)()\n")
parts.append(f"modules.LobbyController = (function()\n{source('src/client/LobbyController.luau')}\nend)()\n")
parts.append(f"modules.InterfaceVisibility = (function()\n{source('src/client/InterfaceVisibility.luau')}\nend)()\n")
parts.append(f"modules.MomentumMotor = (function()\n{source('src/client/MomentumMotor.luau')}\nend)()\n")
parts.append(f"modules.InputController = (function()\n{source('src/client/InputController.luau')}\nend)()\n")
parts.append(f"modules.CameraController = (function()\n{source('src/client/CameraController.luau')}\nend)()\n")
for name in ["HelpScreen", "TitleScreen"]:
    parts.append(f"modules.{name} = (function()\n{source('src/client/' + name + '.luau')}\nend)()\n")
parts.append('services.ReplicatedStorage.Shared.AudioConfig = "AudioConfig"')
parts.append(f"modules.AudioConfig = (function()\n{source('src/shared/AudioConfig.luau')}\nend)()\n")
for name in ["ItemInspect", "CharacterViewport", "SensorController", "IronSightController", "ScopeBlur", "ScopeController", "CombatFeedback", "TracerController", "GameAudio", "WeaponController"]:
    parts.append(f'script.Parent.{name} = "{name}"')
    parts.append(f"modules.{name} = (function()\n{source('src/client/' + name + '.luau')}\nend)()\n")
parts.append(f"modules.WeaponService = (function()\n{source('src/server/WeaponService.server.luau')}\nend)()\n")
parts.append(f"local function loadRoundService()\n{source('src/server/RoundService.server.luau')}\nend\n")
parts.append('script.Parent.CharacterAppearance = "CharacterAppearance"\nEnum.HumanoidRigType = {R15 = "R15"}\n')
parts.append(f"function modules.LoadAvatarController()\n{source('src/server/AvatarController.server.luau')}\nend\n")
parts.append(f"modules.RoundController = (function()\n{source('src/client/RoundController.luau')}\nend)()\n")
parts.append(f"local function loadInventoryService()\n{source('src/server/InventoryService.server.luau')}\nend\n")
parts.append(f"local function loadRebirthTesting()\n{source('src/server/RebirthTesting.server.luau')}\nend\n")
core_parts = parts.copy()
parts.append(tests)
parts.append("do\nlocal function runBotCases()\n" + source("tools/bot_cases.luau") + "\nend\nrunBotCases()\nend")
parts.append(source("tools/map_cases.luau"))
parts.append("do\nlocal function runImportedMapCases()\n" + source("tools/imported_map_cases.luau") + "\nend\nrunImportedMapCases()\nend")
parts.append("do\nlocal function runFeedbackCases()\n" + source("tools/feedback_cases.luau") + "\nend\nrunFeedbackCases()\nend")
parts.append("do\nlocal function runTuningCases()\n" + source("tools/tuning_cases.luau") + "\nend\nrunTuningCases()\nend")
parts.append("do\nlocal function runSightCases()\n" + source("tools/sight_cases.luau") + "\nend\nrunSightCases()\nend")
parts.append("do\nlocal function runRangeCases()\n" + source("tools/range_cases.luau") + "\nend\nrunRangeCases()\nend")
parts.append("do\nlocal function runEnvironmentCases()\n" + source("tools/environment_cases.luau") + "\nend\nrunEnvironmentCases()\nend")
parts.append("do\nlocal function runProgressionCases()\n" + source("tools/progression_cases.luau") + "\nend\nrunProgressionCases()\nend")
parts.append("do\nlocal function runCosmeticCases()\n" + source("tools/cosmetic_cases.luau") + "\nend\nrunCosmeticCases()\nend")
parts.append("do\nlocal function runEventCases()\n" + source("tools/event_cases.luau") + "\nend\nrunEventCases()\nend")
# Exercise the supplied native lobby itself, including its nested room groups.
fixture = ["local function importLobby2(transform, scale)", "local nodes = {}"]
def native_item(item, parent=None):
    index = len(native_ids) + 1
    native_ids.append(index)
    props = item.find("Properties")
    name = props.find('string[@name="Name"]').text
    fixture.append(f'nodes[{index}] = object({json.dumps(item.attrib["class"])})')
    fixture.append(f'nodes[{index}].Name = {json.dumps(name)}')
    if parent:
        fixture.append(f'nodes[{index}].Parent = nodes[{parent}]')
    cf, size = props.find('CoordinateFrame'), props.find('Vector3')
    def vec(values):
        return "Vector3.new(" + ",".join(str(float(v)) for v in values) + ")"
    if cf is not None and size is not None:
        pos = vec([cf.find(k).text for k in ("X", "Y", "Z")])
        columns = [vec([cf.find(f"R{i}{j}").text for i in range(3)]) for j in range(3)]
        fixture.append(f'nodes[{index}].CFrame = transform * CFrame.fromMatrix({pos} * scale, {", ".join(columns)})')
        fixture.append(f'nodes[{index}].Size = {vec([size.find(k).text for k in ("X", "Y", "Z")])} * scale')
        shape = props.find('token[@name="shape"]')
        fixture.append(f'nodes[{index}].Shape = Enum.PartType.{"Cylinder" if shape is not None and shape.text == "2" else "Block"}')
    for key in ("CanCollide", "CanTouch", "CanQuery"):
        value = props.find(f'bool[@name="{key}"]')
        if value is not None: fixture.append(f'nodes[{index}].{key} = {value.text}')
    for key in ("Transparency",):
        value = props.find(f'float[@name="{key}"]')
        if value is not None: fixture.append(f'nodes[{index}].{key} = {value.text}')
    value = props.find('string[@name="Text"]')
    if value is not None: fixture.append(f'nodes[{index}].Text = {json.dumps(value.text)}')
    for child in item.findall("Item"): native_item(child, index)
native_ids = []
native_item(ET.parse(ROOT / "assets/CacheOut_Lobby2.rbxmx").getroot().find("Item"))
fixture.append("return nodes[1]\nend")
parts.append("\n".join(fixture))
parts.append("do\nlocal function runLobby2Cases()\n" + source("tools/lobby2_cases.luau") + "\nend\nrunLobby2Cases()\nend")
parts.append("do\nlocal function runGearCases()\n" + source("tools/gear_cases.luau") + "\nend\nrunGearCases()\nend")
parts.append("do\nlocal function runUICases()\n" + source("tools/ui_cases.luau") + "\nend\nrunUICases()\nend")
parts.append("do\nlocal function runRubricCases()\n" + source("tools/rubric_cases.luau") + "\nend\nrunRubricCases()\nend")
parts.append("do\nlocal function runOverhaulCases()\n" + source("tools/overhaul_cases.luau") + "\nend\nrunOverhaulCases()\nend")
parts.append("do\nlocal function runWeaponHandlingCases()\n" + source("tools/weapon_handling_cases.luau") + "\nend\nrunWeaponHandlingCases()\nend")
for builder, model_name, inspection in [('importNewRange', 'ShootingRangeNew_Prepared', 'prepared-range-inspection.json'),
                                        ('importWideRange', 'ShootingRangeNew_Roblox_WideStairs', 'wide-range-inspection.json')]:
    fixture = [f'local function {builder}(transform, scale)', f'local root = object("Model"); root.Name = "{model_name}"']
    for entry in json.loads(source('tools/' + inspection)):
        name = entry['name']
        base_name = name.split('__')[0]
        if not (name.startswith(('ENTRY_', 'L1_Empty_bot_placement_zone', 'L2_Long_lane_firing_threshold', 'L4_Blank_recoil_panel'))
                or base_name in ('L1_Circular_foundation_80_unit_diameter', 'L2_Stepped_open_atrium_deck', 'L3_Stepped_open_atrium_deck')
                or 'Glass' in name or 'glass' in name):
            continue
        low, high = entry['min'], entry['max']
        center = [(a+b)/2 for a,b in zip(low,high)]
        size = [b-a for a,b in zip(low,high)]
        fixture.append(f'do local p = object("MeshPart"); p.Name = {json.dumps(name)}; p.Parent = root; '
                       f'p.CFrame = transform * CFrame.new({center[0]} * scale, {center[2]} * scale, {-center[1]} * scale); '
                       f'p.Size = Vector3.new({size[0]}, {size[2]}, {size[1]}) * scale end')
    # Full collision topology is checked separately; avoid thousands of mock nodes in unrelated UI tests.
    fixture.append('local collision = object("Folder"); collision.Name, collision.Parent = "RangeSurfaceCollision", root')
    fixture.append('local rails = object("Folder"); rails.Name, rails.Parent = "RailCollision", root; rails:SetAttribute("Version", 3)')
    fixture.append('return root\nend')
    parts.append('\n'.join(fixture))
parts.append("do\nlocal function runNewRangeCases()\n" + source("tools/new_range_cases.luau") + "\nend\nrunNewRangeCases()\nend")
city_fixture = ['local function importOptimizedCity(transform, scale)', 'local root = object("Model"); root.Name = "city1"', 'local geometry = object("Folder"); geometry.Name, geometry.Parent = "Geometry", root']
for entry in json.loads(source('tools/optimized-city-inspection.json')):
    pos, size = entry['center'], entry['size']
    def vector(values): return 'Vector3.new(' + ','.join(str(x) for x in values) + ')'
    city_fixture.append('do local p = object("MeshPart"); p.Name = ' + json.dumps(entry['name']) + '; p.Parent = geometry; '
        + 'p.CFrame = transform * CFrame.new(' + vector(pos) + ' * scale); p.Size = ' + vector(size) + ' * scale; '
        + 'p.TextureID = "rbxassetid://vertex-palette" end')
city_fixture.append('return root\nend')
city_fixture = '\n'.join(city_fixture)
city_cases = "do\nlocal function runCityCases()\n" + source("tools/city_cases.luau") + "\nend\nrunCityCases()\nend"
if "--city-only" in sys.argv:
    parts = core_parts + [city_fixture, city_cases]
elif "--sights-only" in sys.argv:
    parts = core_parts + ["do\nlocal function runSightCases()\n" + source("tools/sight_cases.luau") + "\nend\nrunSightCases()\nend"]
else:
    parts.extend([city_fixture, city_cases])
parts.append('print("All " .. checks .. " gameplay checks passed.")')
generated = ROOT / "tools" / "gameplay-test.generated.luau"
generated.write_text("\n".join(parts), encoding="utf-8")
subprocess.run([str(Path(sys.argv[1]).resolve()), str(generated)], check=True, cwd=ROOT)
