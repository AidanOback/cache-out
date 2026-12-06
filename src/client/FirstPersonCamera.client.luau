-- The starting point for everything that runs on the player's own device.
-- It creates each part of the game's controls and screens, in the order they depend on each other.
local Players = game:GetService("Players")
require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").EnvironmentLighting).Start()

local CameraController = require(script.Parent.CameraController)
local localPlayer = Players.LocalPlayer
localPlayer.CameraMode = Enum.CameraMode.Classic
local cameraController = CameraController.new()

local InputController = require(script.Parent.InputController)
local inputController = InputController.new(cameraController)
require(script.Parent.GlassController).Start()
require(script.Parent.MenuState).Bind(inputController, cameraController)

local HUDController = require(script.Parent.HUDController)
HUDController.new(inputController)

local SlideAnimationController = require(script.Parent.SlideAnimationController)
SlideAnimationController.new(inputController)

local InventoryController = require(script.Parent.InventoryController)
local inventoryController = InventoryController.new(inputController, cameraController)
require(script.Parent.RangePracticeController).new(inputController, inventoryController)

local WeaponController = require(script.Parent.WeaponController)
WeaponController.new(inputController, cameraController, inventoryController)

local RoundController = require(script.Parent.RoundController)
RoundController.new(inventoryController)

local SettingsMenu = require(script.Parent.SettingsMenu)
SettingsMenu.new(inputController, cameraController, inventoryController)

local LobbyController = require(script.Parent.LobbyController)
local lobbyController = LobbyController.new(inventoryController, cameraController)
task.spawn(function() require(script.Parent.MapVoteController).new() end)
local helpScreen = require(script.Parent.HelpScreen).new(inputController)
lobbyController:SetHelp(helpScreen)
require(script.Parent.TitleScreen).new(helpScreen)
require(script.Parent.InterfaceVisibility).Start()
require(script.Parent.GuideController).Start()
