-- latte.lol example.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/7xtrnl/latte.lol-ui/main/Library.lua"))()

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

Right:AddLabel("Rich <b>text</b> works")
Right:AddButton("Smug Cat background", function() Library:SetBackground("Smug Cat") end)
-- Your own background: Library:RegisterBackground("My pic", "https://example.com/pic.png")
-- Any image from a link (needs getcustomasset): local asset = Library:WebImage("https://example.com/pic.png")

-- ESP: every control just forwards its value to Library:SetESP.
Library:CreateESP()
local function esp(key) return function(value) Library:SetESP({ [key] = value }) end end

local Visuals = Window:AddTab("Visuals")
local Esp = Visuals:AddSection("ESP", "Left")
Esp:AddToggle("EspEnabled", { Text = "Enabled", Default = false, Callback = esp("Enabled") })
Esp:AddToggle("EspBox", { Text = "Box", Default = true, Callback = esp("Box") })
Esp:AddToggle("EspName", { Text = "Name", Default = true, Callback = esp("Name") })
Esp:AddToggle("EspHealth", { Text = "Health bar", Default = true, Callback = esp("HealthBar") })
Esp:AddToggle("EspDistance", { Text = "Distance", Default = false, Callback = esp("Distance") })
Esp:AddToggle("EspTracer", { Text = "Tracer", Default = false, Callback = esp("Tracer") })
Esp:AddToggle("EspChams", { Text = "Chams", Default = false, Callback = esp("Chams") })
Esp:AddToggle("EspGlow", { Text = "Glow", Default = true, Callback = esp("Glow") })
Esp:AddToggle("EspGradient", { Text = "Gradient colours", Default = true, Callback = esp("Gradient") })
Esp:AddToggle("EspFill", { Text = "Box fill", Default = true, Callback = esp("Fill") })
Esp:AddToggle("EspTeamCheck", { Text = "Hide teammates", Default = false, Callback = esp("TeamCheck") })
Esp:AddSlider("EspMaxDistance", { Text = "Max distance", Min = 100, Max = 5000, Default = 2000, Rounding = 0, Callback = esp("MaxDistance") })
Esp:AddColorPicker("EspColor", { Text = "Box colour", Default = Color3.fromRGB(255, 120, 120), Callback = esp("BoxColor") })
Esp:AddColorPicker("EspColor2", { Text = "Gradient colour", Default = Color3.fromRGB(255, 196, 120), Callback = esp("BoxColor2") })
Esp:AddColorPicker("ChamsColor", { Text = "Chams colour", Default = Color3.fromRGB(198, 149, 99), Callback = esp("ChamsColor") })

-- Drag the preview's title bar to pull it out of the menu; drop it back on its slot to dock it.
local PreviewSection = Visuals:AddSection("Preview", "Right")
Library:CreateESPPreview(PreviewSection)

local PlayersTab = Window:AddTab("Players")
Library:CreatePlayerList(PlayersTab, { Title = "Players", Side = "Full" })

local Settings = Window:AddTab("Settings")
Library:CreateConfigSection(Settings, "Left")
Library:CreateThemeSection(Settings, "Right")
Library:CreateWatermark({ Title = "latte.lol" })
Library:LoadAutoloadConfig()
