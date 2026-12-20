--[[
	latte.lol · example script (library 1.3: search bar, DependsOn, dialogs, segmented, stepper)
	Walks through every control in the library. Nothing here touches the game except the
	camera FOV demo and the player ESP on the visuals tab (off until you switch it on);
	every other callback only logs, so swap them for your own code.

	Read a value anywhere with Library.Flags.<flag>, or grab the control itself with
	Library.Options.<flag> (:Set, :Get, :OnChanged, :SetVisible, :SetDisabled).
]]

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/7xtrnl/latte.lol-ui/refs/heads/main/Library.lua?t=" .. os.time()))()
local Flags = Library.Flags

Library.Folder = "latte.lol"   -- configs are saved in <executor workspace>/latte.lol/configs
Library.KeybindTimeout = 6     -- seconds a keybind waits for a key before giving up (0 = forever)
-- The font is Windows XP Tahoma at size 12 with a 1px black shadow by default (Library.Theme.TextShadow = false turns it off). Library.FontSize = 13 changes the size; other fonts from the list are resized to match.
-- Library.DefaultFont = "Proggy Clean"

-- Look: animated outline around the menu and two-colour accent bars.
Library:SetTheme({
	DoubleBorder = true,          -- outer dark stroke + inner outline on framed surfaces
	DoubleBorderInset = 2,        -- pixel gap between the two strokes (1..4)
	OutlineAnimation = "Rotate", -- "None" | "Rotate" | "Sweep" | "Pulse"
	OutlineSpeed = 0.35,         -- turns per second
	Gradients = true,
	GradientShift = 0.08,        -- how far the second accent colour moves around the colour wheel
})

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local function log(text) Library:Log("Info", text) end

---------------------------------------------------------------------- intro
Library:PlayIntro({
	Title = "latte.lol",
	Subtitle = "example script",
	Steps = { "loading modules", "building menu", "reading configs", "ready" },
	Duration = 1.6,
})

---------------------------------------------------------------------- window
local Window = Library:CreateWindow({
	Title = "latte.lol",
	Size = UDim2.fromOffset(600, 470),
	Keybind = Enum.KeyCode.RightShift, -- shows / hides the menu
	Status = "latte.lol  /  example  /  " .. Library.Version,
})

local Tabs = {
	Main = Window:AddTab("main"),
	Visuals = Window:AddTab("visuals"),
	Controls = Window:AddTab("controls"),
	Widgets = Window:AddTab("widgets"),
	Settings = Window:AddTab("settings"),
}

---------------------------------------------------------------------- overlay widgets
-- Fields are shown in order. Built in: Game, Build, User, DisplayName, FPS, Ping, Time, Date.
-- Any other name is shown as plain text unless you give it a function with :AddField.
local Watermark = Library:CreateWatermark({
	Title = "latte.lol",
	Build = "dev",
	Fields = { "Build", "User", "FPS", "Ping", "Time" },
	Anchor = "TopRight",
	Offset = Vector2.new(12, 12),
	UpdateRate = 0.5,
})

local KeybindList = Library:CreateKeybindList({
	Title = "keybinds",
	Position = UDim2.fromOffset(12, 12),
	ShowInactive = false,  -- true lists every bind, not just the active ones
	HideWhenEmpty = false,
})

-- Indicator list: rows are added by hand (:Add) or follow a toggle / keybind (:Bind, further down).
local Indicators = Library:CreateIndicators({
	Title = "indicators",
	Position = UDim2.fromOffset(12, 110),
	Width = 220,
	HideWhenEmpty = false,
})

-- Target HUD: hidden until it has a target.
local TargetHUD = Library:CreateTargetHUD({
	Title = "target",
	Width = 240,
	HideWhenEmpty = true,
})

---------------------------------------------------------------------- main · camera
do
	local Camera = Tabs.Main:AddSection("camera", "Left")
	local camera = workspace.CurrentCamera
	local defaultFov = camera and camera.FieldOfView or 70

	local function applyFov()
		camera = workspace.CurrentCamera
		if not camera then return end
		if Library.Options.zoom_bind:GetState() then
			camera.FieldOfView = Flags.zoom_fov
		elseif Flags.fov_enabled then
			camera.FieldOfView = Flags.fov_value
		else
			camera.FieldOfView = defaultFov
		end
	end

	Camera:AddToggle("fov_enabled", { Text = "custom field of view", Tooltip = "Overrides the camera FOV while on" })
	Camera:AddSlider("fov_value", { Text = "field of view", Min = 40, Max = 120, Default = 90, Suffix = "°" })

	Camera:AddDivider("zoom")
	-- Hold mode: active only while the key is down. Right-click the pill to switch modes.
	Camera:AddKeybind("zoom_bind", {
		Text = "zoom",
		Default = Enum.KeyCode.C,
		Mode = "Hold",
		Blacklist = { "W", "A", "S", "D", "Space" }, -- keys the picker refuses
		Callback = function(active) log("zoom " .. (active and "on" or "off")) end,
	})
	Camera:AddSlider("zoom_fov", { Text = "zoom field of view", Min = 10, Max = 60, Default = 25, Suffix = "°" })

	for _, flag in ipairs({ "fov_enabled", "fov_value", "zoom_fov" }) do
		Library.Options[flag]:OnChanged(applyFov)
	end
	Library.Options.zoom_bind:OnStateChanged(applyFov)

	-- Shown in the indicator list while zoom is held, with the bound key on the right.
	Indicators:Bind("zoom", Library.Options.zoom_bind)
end

---------------------------------------------------------------------- main · keybinds
do
	local Binds = Tabs.Main:AddSection("keybind picker", "Right")

	Binds:AddParagraph("click a pill and press a key. esc cancels, backspace clears, right-click picks the mode. hold ctrl / shift / alt first to make a combo.")

	-- A keybind attached to a toggle flips the toggle.
	Binds:AddToggle("demo_toggle", {
		Text = "toggle with a combo",
		Callback = function(on) log("demo toggle: " .. tostring(on)) end,
	}):AddKeybind("demo_toggle_bind", { Default = "Ctrl+E", Mode = "Toggle" })
	Indicators:Bind("combo toggle", Library.Options.demo_toggle, { Color = "Success", ActiveText = "active" })

	-- OnClick fires on every press, whatever the mode.
	local ping = Binds:AddKeybind("demo_click_bind", {
		Text = "notify on press",
		Default = Enum.KeyCode.N,
		NoUI = true, -- keep it out of the keybind list
	})
	ping:OnClick(function() Library:Notify("pressed " .. ping:GetDisplay(), 2) end)

	-- ChangedCallback reports every rebind.
	local last = Binds:AddLabel({ Text = "last rebind: none", Dim = true })
	Binds:AddKeybind("demo_keyboard_only", {
		Text = "keyboard only, no combos",
		Default = "None",
		AllowMouse = false,
		Combos = false,
		ChangedCallback = function(key, mode, modifiers)
			last:SetText("last rebind: " .. key .. " (" .. mode:lower() .. ")")
		end,
	})

	Binds:AddKeybind("demo_bracket", { Text = "old bracket look", Default = Enum.UserInputType.MouseButton3, Style = "Bracket" })
end

---------------------------------------------------------------------- visuals · esp
do
	local Esp = Tabs.Visuals:AddSection("player esp", "Left")
	local function esp(key) return function(value) Library:SetESP(key, value) end end

	Esp:AddToggle("esp_enabled", { Text = "enabled", Callback = esp("Enabled") })
	Esp:AddToggle("esp_box", { Text = "box", Default = true, Callback = esp("Box") })
		:AddColorPicker("esp_box_color", { Default = Color3.fromRGB(255, 120, 120), Callback = esp("BoxColor") })
	Esp:AddDropdown("esp_box_style", { Text = "box style", Values = { "Full", "Corner", "3D" }, Default = "Full", Callback = esp("BoxStyle") })
	Esp:AddToggle("esp_gradient", { Text = "box gradient", Default = true, Callback = esp("Gradient") })
		:AddColorPicker("esp_box_color2", { Default = Color3.fromRGB(255, 196, 120), Callback = esp("BoxColor2") })
	Esp:AddToggle("esp_fill", { Text = "box fill", Default = true, Callback = esp("Fill") })
	Esp:AddSlider("esp_fill_strength", { Text = "fill transparency", Min = 0, Max = 100, Default = 75, Increment = 1, Suffix = "%", Callback = function(v) Library:SetESP("FillTransparency", v / 100) end })
	Esp:AddToggle("esp_glow", { Text = "soft glow", Default = true, Callback = esp("Glow") })
	Esp:AddSlider("esp_glow_radius", { Text = "glow radius", Min = 2, Max = 48, Default = 18, Increment = 1, Suffix = " px", Callback = esp("GlowRadius") })
	Esp:AddSlider("esp_glow_intensity", { Text = "glow intensity", Min = 0, Max = 100, Default = 95, Suffix = "%", Callback = function(v) Library:SetESP("GlowIntensity", v / 100) end })
	Esp:AddToggle("esp_skeleton", { Text = "skeleton", Callback = esp("Skeleton") })
	Esp:AddToggle("esp_head_dot", { Text = "head dot", Callback = esp("HeadDot") })
	Esp:AddToggle("esp_name", { Text = "name", Default = true, Callback = esp("Name") })
	Esp:AddToggle("esp_health", { Text = "health bar", Default = true, Callback = esp("HealthBar") })
	Esp:AddToggle("esp_distance", { Text = "distance", Callback = esp("Distance") })
	Esp:AddToggle("esp_weapon", { Text = "held tool & flags", Callback = esp("Weapon") })
	Esp:AddToggle("esp_tracer", { Text = "tracer", Callback = esp("Tracer") })
	Esp:AddToggle("esp_arrows", { Text = "off-screen arrows", Callback = esp("OffscreenArrows") })
	local Cham = Tabs.Visuals:AddSection("chams effects", "Left")
	Cham:AddToggle("esp_chams", { Text = "chams", Callback = esp("Chams") })
		:AddColorPicker("esp_chams_color", { Default = Color3.fromRGB(139, 103, 255), Callback = esp("ChamsColor") })
	Cham:AddSegmented("esp_chams_mode", {
		Text = "mode",
		Values = { "Textured", "Fast" },
		Default = "Textured",
		Callback = esp("ChamsMode"),
	})
	Cham:AddToggle("esp_self_chams", { Text = "self chams", Callback = esp("SelfChams") })
	Cham:AddToggle("esp_chams_top", { Text = "always on top", Default = true, Callback = esp("ChamsAlwaysOnTop") })
	local swatchItems = {}
	for _, presetName in ipairs(Library.ChamsPresetNames or {}) do
		local preset = Library.ChamsPresets and Library.ChamsPresets[presetName]
		if preset then
			table.insert(swatchItems, { Name = presetName, Color = preset.Tint, Url = preset.Url })
		end
	end
	Cham:AddSwatchGrid("esp_chams_preset", {
		Text = "texture preset",
		Items = swatchItems,
		Columns = 4,
		CellHeight = 28,
		Default = "Violet Plasma",
		DependsOn = { Flag = "esp_chams_mode", Value = "Textured" },
		Callback = function(v)
			Library:SetChamsPreset(v)
			local preset = Library.ChamsPresets and Library.ChamsPresets[v]
			if preset and Library.Options.esp_chams_color then
				Library.Options.esp_chams_color:SetValue(preset.Tint)
			end
		end,
	})
	Cham:AddSlider("esp_chams_alpha", { Text = "body transparency", Min = 0, Max = 100, Default = 18, Suffix = "%", Callback = function(v) Library:SetESP("ChamsTransparency", v / 100) end })
	Cham:AddSlider("esp_chams_outline_alpha", { Text = "outline transparency", Min = 0, Max = 100, Default = 15, Suffix = "%", DependsOn = { Flag = "esp_chams_mode", Value = "Fast" }, Callback = function(v) Library:SetESP("ChamsOutlineTransparency", v / 100) end })
	Cham:AddSlider("esp_chams_tex_alpha", { Text = "texture transparency", Min = 0, Max = 100, Default = 12, Suffix = "%", DependsOn = { Flag = "esp_chams_mode", Value = "Textured" }, Callback = function(v) Library:SetESP("ChamsTextureTransparency", v / 100) end })
	Cham:AddSlider("esp_chams_studs", { Text = "texture tile size", Min = 0.5, Max = 5, Default = 1.5, Rounding = 1, Increment = 0.1, DependsOn = { Flag = "esp_chams_mode", Value = "Textured" }, Callback = esp("ChamsTextureStuds") })
	Cham:AddToggle("esp_chams_scroll_on", { Text = "scroll texture", Default = true, DependsOn = { Flag = "esp_chams_mode", Value = "Textured" }, Callback = esp("ChamsScroll") })
	Cham:AddSlider("esp_chams_scroll", { Text = "scroll speed", Min = 0, Max = 3, Default = 0.65, Rounding = 2, Increment = 0.05, Callback = esp("ChamsScrollSpeed") })
		:DependsOn("esp_chams_mode", "Textured")
		:DependsOn("esp_chams_scroll_on")
	Cham:AddSlider("esp_chams_pulse_speed", { Text = "pulse speed", Min = 0, Max = 4, Default = 1.35, Rounding = 2, Increment = 0.05, Callback = esp("ChamsPulseSpeed") })
	Cham:AddSlider("esp_chams_pulse_amt", { Text = "pulse amount", Min = 0, Max = 30, Default = 5.5, Rounding = 1, Increment = 0.5, Suffix = "%", Callback = function(v) Library:SetESP("ChamsPulseAmount", v / 100) end })
	Cham:AddSlider("esp_chams_dist", { Text = "chams max distance", Min = 0, Max = 1000, Default = 300, Increment = 25, Suffix = " studs", Callback = esp("ChamsMaxDistance") })
	Cham:AddToggle("esp_chams_accessories", { Text = "include accessories", DependsOn = { Flag = "esp_chams_mode", Value = "Textured" }, Callback = esp("ChamsAccessories") })
	Cham:AddSlider("esp_chams_res", { Text = "viewport resolution", Min = 40, Max = 100, Default = 50, Suffix = "%", DependsOn = { Flag = "esp_chams_mode", Value = "Textured" }, Callback = function(v) Library:SetESP("ChamsResolution", v / 100) end })
	Cham:AddSlider("esp_chams_hz", { Text = "update rate", Min = 0, Max = 60, Default = 30, Suffix = " hz", Callback = esp("ChamsUpdateHz") })
	Cham:AddToggle("esp_chams_frustum", { Text = "frustum cull", Default = true, DependsOn = { Flag = "esp_chams_mode", Value = "Textured" }, Callback = esp("ChamsFrustumCull") })
	Esp:AddDivider("filters")
	Esp:AddToggle("esp_team", { Text = "skip teammates", Callback = esp("TeamCheck") })
	Esp:AddSlider("esp_range", { Text = "max distance", Min = 100, Max = 5000, Default = 2000, Increment = 50, Suffix = " studs", Callback = esp("MaxDistance") })

	-- Live preview of the settings above on your own character. Drag its title bar to pop it out.
	local Preview = Tabs.Visuals:AddSection("esp preview", "Right")
	Library:CreateESPPreview(Preview, { Height = 250 })
end

---------------------------------------------------------------------- visuals · target hud
do
	local Hud = Tabs.Visuals:AddSection("target hud", "Right")
	local dummy = { Name = "training dummy", Subtitle = "demo target", Health = 100, MaxHealth = 100 }

	local function nearestPlayer()
		local mine = LocalPlayer and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
		if not mine then return nil end
		local best, bestDistance = nil, math.huge
		for _, player in ipairs(Players:GetPlayers()) do
			local root = player ~= LocalPlayer and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				local distance = (root.Position - mine.Position).Magnitude
				if distance < bestDistance then best, bestDistance = player, distance end
			end
		end
		return best
	end

	local function pickTarget()
		local source = Flags.hud_source or "dummy"
		if not Flags.hud_enabled then TargetHUD:SetTarget(nil)
		elseif source == "myself" then TargetHUD:SetTarget(LocalPlayer)
		elseif source == "nearest player" then TargetHUD:SetTarget(nearestPlayer())
		else TargetHUD:SetTarget(dummy) end
	end

	Hud:AddToggle("hud_enabled", { Text = "show target hud", Callback = pickTarget })
	Hud:AddDropdown("hud_source", { Text = "target", Values = { "dummy", "myself", "nearest player" }, Default = "dummy", Callback = pickTarget })
	-- A plain table works as a target too; the HUD reads Health from it on every update.
	Hud:AddSlider("hud_dummy_health", { Text = "dummy health", Min = 0, Max = 100, Default = 100, Suffix = " hp",
		Callback = function(value) dummy.Health = value end })
	-- Extra rows under the health bar. Pass nil as the value to remove a row.
	Hud:AddToggle("hud_info", { Text = "extra info rows", Callback = function(on)
		TargetHUD:SetInfo("weapon", on and "none" or nil)
		TargetHUD:SetInfo("priority", on and "default" or nil)
	end })

	TargetHUD.TargetChanged:Connect(function(target)
		log("target: " .. (target and tostring(type(target) == "table" and target.Name or target) or "none"))
	end)

	-- Keep following the closest player while that source is picked.
	task.spawn(function()
		while not Library.Unloaded do
			if Flags.hud_enabled and Flags.hud_source == "nearest player" then pickTarget() end
			task.wait(0.25)
		end
	end)
end

---------------------------------------------------------------------- controls · left
do
	local Basics = Tabs.Controls:AddSection("basics", "Left")

	local master = Basics:AddToggle("ctl_master", { Text = "master switch", Default = true })
	local risky = Basics:AddToggle("ctl_risky", { Text = "risky option", Risky = true, Tooltip = "Risky options are tinted" })
	master:OnChanged(function(on) risky:SetDisabled(not on) end)

	-- Extra options tucked behind a cog.
	local extra = Basics:AddToggle("ctl_extra", { Text = "toggle with settings" }):AddSettings({ Width = 220 })
	extra:AddSlider("ctl_extra_amount", { Text = "amount", Min = 0, Max = 100, Default = 50, Suffix = "%" })
	extra:AddDropdown("ctl_extra_mode", { Text = "mode", Values = { "soft", "normal", "hard" }, Default = "normal" })

	-- Colour swatches sit on the same row as a toggle or label.
	Basics:AddToggle("ctl_colored", { Text = "toggle with colours" })
		:AddColorPicker("ctl_color_a", { Default = Color3.fromRGB(198, 149, 99) })
	Basics:AddColorPicker("ctl_color_b", { Text = "colour with transparency", Default = Color3.fromRGB(120, 200, 120), Transparency = 0.25,
		Callback = function(color, transparency) log(("colour #%s at %d%%"):format(Library.Utility.ToHex(color), (1 - transparency) * 100)) end })

	Basics:AddDivider("sliders")
	Basics:AddSlider("ctl_slider", { Text = "slider", Min = 0, Max = 100, Default = 40 })
	Basics:AddSlider("ctl_decimal", { Text = "decimal", Min = 0, Max = 1, Default = 0.35, Rounding = 2, Increment = 0.05 })
	Basics:AddSlider("ctl_range", { Text = "range", Min = 0, Max = 500, Default = { 100, 300 }, Range = true, Suffix = " studs" })
	Basics:AddSlider("ctl_format", { Text = "custom text", Min = 0, Max = 10, Default = 0,
		Format = function(v) return v == 0 and "off" or (v .. " x") end })
end

---------------------------------------------------------------------- controls · right
do
	local Pickers = Tabs.Controls:AddSection("pickers and text", "Right")

	Pickers:AddDropdown("ctl_single", { Text = "dropdown", Values = { "head", "torso", "legs" }, Default = "head" })
	Pickers:AddDropdown("ctl_multi", { Text = "multi dropdown", Values = { "box", "name", "health", "distance" }, Multi = true, Default = { "box", "name" } })
	Pickers:AddDropdown("ctl_search", { Text = "searchable", Searchable = true, AllowNull = true, Placeholder = "pick a theme",
		Values = { "Latte", "Mocha", "Matcha", "Espresso", "Sakura", "Tokyo Night", "Dracula", "Nord", "Catppuccin", "Gruvbox" },
		Callback = function(name) if name then Library:SetTheme(name) end end })

	Pickers:AddInput("ctl_text", { Text = "text input", Placeholder = "type here", ClearButton = true, Finished = true,
		Callback = function(text) log("input: " .. text) end })
	Pickers:AddInput("ctl_number", { Text = "numbers only", Numeric = true, Default = "16", MaxLength = 4 })

	Pickers:AddDivider("buttons")
	Pickers:AddButton({ Text = "notify", Callback = function() Library:Notify("hello from latte.lol", 3, "success") end })
		:AddButton({ Text = "warn", Callback = function() Library:Notify("something looks off", 3, "warning") end })
	Pickers:AddButton({ Text = "double click to confirm", DoubleClick = true, Risky = true,
		Callback = function() Library:Notify("confirmed", 2, "error") end })

	-- Tabbed section: several small pages in one box.
	local Tabbed = Tabs.Controls:AddTabbedSection("progress and loaders", "Right")
	local progressPage = Tabbed:AddTab("progress")
	local loaderPage = Tabbed:AddTab("loader")

	local bar = progressPage:AddProgress("ctl_progress", { Text = "download", Default = 0 })
	progressPage:AddButton({ Text = "run", Callback = function()
		for i = 0, 100, 5 do bar:Set(i); task.wait(0.03) end
	end })

	local loader = loaderPage:AddLoader({ Text = "idle", Style = "Dots", Running = false })
	loaderPage:AddDropdown({ Text = "style", Values = { "Spinner", "Dots", "Bar", "Pulse", "Cup" }, Default = "Dots",
		Callback = function(style) loader:SetStyle(style) end })
	loaderPage:AddButton({ Text = "start", Callback = function()
		loader:Start("working")
		task.delay(2, function() loader:Stop("done") end)
	end }):AddButton({ Text = "fail", Callback = function() loader:Fail("timed out") end })
end

---------------------------------------------------------------------- widgets · watermark
do
	local Mark = Tabs.Widgets:AddSection("watermark", "Left")
	local started = os.clock()

	Mark:AddToggle("wm_visible", { Text = "show watermark", Default = true, Callback = function(on) Watermark:SetVisible(on) end })
	Mark:AddInput("wm_title", { Text = "title", Default = "latte.lol", Finished = true, Callback = function(text) Watermark:SetText(text) end })

	local order = { "Build", "User", "DisplayName", "Game", "FPS", "Ping", "Time", "Date", "Session" }
	Mark:AddDropdown("wm_fields", { Text = "fields", Values = order, Multi = true, Default = { "Build", "User", "FPS", "Ping", "Time" },
		Callback = function(selected)
			local fields = {}
			for _, name in ipairs(order) do if selected[name] then table.insert(fields, name) end end
			Watermark:SetFields(fields)
		end })
	-- A custom field: any function that returns text (and optionally a colour).
	Watermark:SetField("Session", function()
		local seconds = math.floor(os.clock() - started)
		return ("%02d:%02d"):format(seconds // 60, seconds % 60)
	end)
	Watermark:SetField("Game", "example place")

	Mark:AddDropdown("wm_anchor", { Text = "position", Values = { "TopLeft", "TopCenter", "TopRight", "BottomLeft", "BottomCenter", "BottomRight" },
		Default = "TopRight", Callback = function(anchor) Watermark:SetAnchor(anchor) end })
	Mark:AddDropdown("wm_separator", { Text = "separator", Values = { "|", "/", "-", "::" }, Default = "|",
		Callback = function(separator) Watermark.Separator = separator; Watermark:Refresh() end })

	-- Indicators: a row with Max gets a bar, Format writes the text on the right.
	local Ind = Tabs.Widgets:AddSection("indicators", "Left")
	Ind:AddToggle("ind_visible", { Text = "show indicators", Default = true, Callback = function(on) Indicators:SetVisible(on) end })
	local charge = Indicators:Add("charge", { Max = 100, Value = 35, Color = "Warning", Format = function(value) return value .. "%" end })
	Ind:AddSlider("ind_charge", { Text = "charge", Min = 0, Max = 100, Default = 35, Suffix = "%", Callback = function(value) charge:Set(value) end })
	local speed = Indicators:Add("speed", { Max = 50, Value = 0, Format = function(value) return math.floor(value) .. " studs/s" end })
	task.spawn(function()
		while not Library.Unloaded do
			local root = LocalPlayer and LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
			speed:Set(root and root.AssemblyLinearVelocity.Magnitude or 0)
			task.wait(0.1)
		end
	end)

	local List = Tabs.Widgets:AddSection("keybind list", "Left")
	List:AddToggle("kl_visible", { Text = "show keybind list", Default = true, Callback = function(on) KeybindList:SetVisible(on) end })
	List:AddLabel({ Text = "lists every active bind and grows with them", Dim = true, Wrap = true })
end

---------------------------------------------------------------------- widgets · notifications, console, loader
do
	local Notes = Tabs.Widgets:AddSection("notifications", "Right")
	local kinds = { "info", "success", "warning", "error" }
	Notes:AddDropdown("note_kind", { Text = "kind", Values = kinds, Default = "info" })
	Notes:AddSlider("note_time", { Text = "seconds", Min = 1, Max = 10, Default = 4 })
	Notes:AddButton({ Text = "send", Callback = function()
		Library:Notify("this is a " .. Flags.note_kind .. " notification", Flags.note_time, Flags.note_kind)
	end })

	local Tools = Tabs.Widgets:AddSection("console and loader", "Right")
	local console
	Tools:AddToggle("console_visible", { Text = "show console", Callback = function(on)
		if not console then console = Library:CreateConsole({ Title = "console", Visible = false }) end
		console:SetVisible(on)
	end })
	Tools:AddButton({ Text = "write a log line", Callback = function() log("button pressed at " .. os.date("%H:%M:%S")) end })
	Tools:AddButton({ Text = "full screen loader", Callback = function()
		task.spawn(function()
			local handle = Library:ShowLoader({ Title = "latte.lol", Text = "loading", Style = "Cup" })
			for i = 1, 20 do handle:SetProgress(i / 20); task.wait(0.05) end
			handle:Done("ready")
		end)
	end })
end

---------------------------------------------------------------------- controls · new in 1.3
-- The search box in the title bar (ctrl+f) finds every control below by name, section or Keywords.
do
	local New = Tabs.Controls:AddSection("new in 1.3", "Left")

	-- Segmented: a few choices side by side.
	New:AddSegmented("aim_part", { Text = "target part", Values = { "head", "torso", "nearest" }, Default = "head",
		Callback = function(v) log("target part: " .. v) end })

	-- Stepper: exact numbers. Hold - or + to keep stepping, or click the value and type.
	New:AddStepper("burst_count", { Text = "burst count", Min = 1, Max = 12, Default = 3, Keywords = "shots amount" })
	New:AddStepper("delay_s", { Text = "delay", Min = 0, Max = 2, Increment = 0.05, Default = 0.25, Suffix = "s" })

	New:AddDivider("dependency rules")
	-- DependsOn: the control is only shown (or only enabled) while another one passes.
	New:AddToggle("smooth_enabled", { Text = "smoothing" })
	New:AddSlider("smooth_amount", { Text = "amount", Min = 1, Max = 100, Default = 40, Suffix = "%", DependsOn = "smooth_enabled" })
	New:AddDropdown("smooth_curve", { Text = "curve", Values = { "linear", "ease", "custom" }, Default = "linear",
		DependsOn = { Flag = "smooth_enabled", Mode = "Disable" } }) -- greyed out instead of hidden
	New:AddInput("smooth_custom", { Text = "custom curve", Placeholder = "0, 0.4, 1" })
		:DependsOn("smooth_enabled")
		:DependsOn("smooth_curve", "custom") -- both rules must pass

	New:AddDivider("dialogs")
	New:AddButton({ Text = "confirm", Callback = function()
		Library:Confirm({ Title = "reset settings", Text = "this puts every option on this tab back to its default.", ConfirmText = "reset", Danger = true },
			function() Library:Notify("confirmed", 2, "success") end,
			function() Library:Notify("cancelled", 2) end)
	end }):AddButton({ Text = "prompt", Callback = function()
		Library:Prompt({ Title = "new config", Text = "name it:", Placeholder = "legit" }, function(text)
			Library:Notify("you typed: " .. text, 3)
		end)
	end }):AddButton({ Text = "custom", Callback = function()
		Library:Dialog({
			Title = "unsaved changes", Text = "save before closing?",
			Buttons = {
				{ Text = "discard", Kind = "Danger", Callback = function() log("discarded") end },
				{ Text = "cancel", Cancel = true },
				{ Text = "save", Kind = "Primary", Default = true, Callback = function() log("saved") end },
			},
		})
	end })
	New:AddButton({ Text = "jump to the esp box toggle", Callback = function() Window:Reveal("esp_box") end })
end

---------------------------------------------------------------------- settings
Library:CreateConfigSection(Tabs.Settings, "Left")  -- save / load / autoload
Library:CreateThemeSection(Tabs.Settings, "Right")  -- themes, fonts, menu key, unload

Library:LoadAutoloadConfig()
Library:Notify("latte.lol loaded - press RightShift to hide the menu", 5, "success")
