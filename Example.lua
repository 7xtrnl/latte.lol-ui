-- latte.lol example. Replace the URL with your own GitHub raw link.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/YOURNAME/latte-ui/main/Library.lua"))()

local Window = Library:CreateWindow({ Title = "latte.lol", Keybind = Enum.KeyCode.RightShift })
local Main = Window:AddTab("Main")
local Left = Main:AddSection("Combat", "Left")
local Right = Main:AddSection("Visuals", "Right")

Left:AddToggle("AutoFarm", { Text = "Auto farm", Default = false, Callback = function(v) print("AutoFarm", v) end })
Left:AddSlider("WalkSpeed", { Text = "Walk speed", Min = 16, Max = 100, Default = 16, Rounding = 0,
	Callback = function(v)
		local hum = game.Players.LocalPlayer.Character and game.Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if hum then hum.WalkSpeed = v end
	end })
Left:AddDropdown("Mode", { Text = "Mode", Values = { "Legit", "Rage" }, Default = "Legit" })
Left:AddInput("Name", { Text = "Name", Placeholder = "type here" })
Left:AddKeybind("PanicKey", { Text = "Panic", Default = Enum.KeyCode.End, Callback = function() Library:Unload() end })
Left:AddButton("Say hi", function() Library:Notify("Hello from latte.lol!", 3) end)

Right:AddColorPicker("EspColor", { Text = "ESP colour", Default = Color3.fromRGB(255, 120, 120) })
Right:AddLabel("Rich <b>text</b> works")

local PlayersTab = Window:AddTab("Players")
Library:CreatePlayerList(PlayersTab, { Title = "Players", Side = "Full" })

local Settings = Window:AddTab("Settings")
Library:CreateConfigSection(Settings, "Left")
Library:CreateThemeSection(Settings, "Right")
Library:CreateWatermark({ Title = "latte.lol" })
Library:LoadAutoloadConfig()
