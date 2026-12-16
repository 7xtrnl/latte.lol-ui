--!nonstrict
-- latte.lol bundled build. Load with:
-- local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/<you>/<repo>/main/Library.lua"))()
local __factories = {}
__factories["Utility"] = function()

--[[ latte.lol · Utility
	Instance factory, maid, math/format helpers, safe callbacks, GUI parenting. ]]
return function(Lib)
	local Players = game:GetService("Players")
	local CoreGui = game:GetService("CoreGui")
	local UserInputService = game:GetService("UserInputService")
	local HttpService = game:GetService("HttpService")

	local Utility = {}

	---------------------------------------------------------------- Maid
	local Maid = {}
	Maid.__index = Maid

	--- Creates a maid that tracks connections, instances, functions and objects with :Destroy().
	function Maid.new()
		return setmetatable({ _tasks = {} }, Maid)
	end

	--- Adds a task and returns it.
	function Maid:Give(task)
		table.insert(self._tasks, task)
		return task
	end

	--- Cleans every tracked task (reverse order).
	function Maid:Clean()
		local tasks = self._tasks
		self._tasks = {}
		for i = #tasks, 1, -1 do
			local t = tasks[i]
			local kind = typeof(t)
			pcall(function()
				if kind == "RBXScriptConnection" then
					t:Disconnect()
				elseif kind == "Instance" then
					t:Destroy()
				elseif kind == "function" then
					t()
				elseif kind == "table" then
					if t.Disconnect then t:Disconnect() elseif t.Destroy then t:Destroy() end
				end
			end)
		end
	end
	Maid.Destroy = Maid.Clean
	Utility.Maid = Maid

	---------------------------------------------------------------- Instances
	--- Creates an instance with properties; `Parent` is applied last.
	--- Children can be passed as array entries.
	function Utility.Create(className, props, children)
		local inst = Instance.new(className)
		local parent
		for k, v in pairs(props or {}) do
			if k == "Parent" then parent = v else inst[k] = v end
		end
		if className:find("Text") or className == "TextButton" or className == "TextBox" then
			if props == nil or (props.Font == nil and props.FontFace == nil) then
				pcall(function() inst.FontFace = Lib.Theme.FontFace or Font.fromEnum(Lib.Theme.Font) end)
				-- Keep following the theme font, so text made before the font finished loading is updated too.
				if Lib.Themed then pcall(function() Lib:Themed(inst, { FontFace = "FontFace" }) end) end
			end
			if Lib.Theme and (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox")) then
				if props == nil or props.TextSize == nil or props.TextSize == Lib.Theme.TextSize then
					inst.TextSize = Lib.Theme.TextSize
					if Lib.Themed then pcall(function() Lib:Themed(inst, { TextSize = "TextSize" }) end) end
				end
			end
		end
		if inst:IsA("GuiObject") then
			if props == nil or props.BorderSizePixel == nil then inst.BorderSizePixel = 0 end
			if inst:IsA("GuiButton") and (props == nil or props.AutoButtonColor == nil) then inst.AutoButtonColor = false end
		end
		if inst:IsA("TextButton") or inst:IsA("TextBox") then
			if props == nil or props.Text == nil then inst.Text = "" end
		end
		-- 1px black text shadow. Follows TextTransparency so fades never leave a ghost outline.
		if (inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox"))
			and Lib.Theme and Lib.Theme.TextShadow ~= false
			and (props == nil or props.TextStrokeTransparency == nil) then
			inst.TextStrokeColor3 = Color3.new(0, 0, 0)
			inst.TextStrokeTransparency = inst.TextTransparency
			inst:GetPropertyChangedSignal("TextTransparency"):Connect(function()
				inst.TextStrokeTransparency = inst.TextTransparency
			end)
		end
		for _, child in ipairs(children or {}) do child.Parent = inst end
		inst.Parent = parent
		return inst
	end
	local Create = Utility.Create

	--- 1px UIStroke helper.
	function Utility.Stroke(parent, token, thickness)
		local s = Create("UIStroke", {
			Thickness = thickness or 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Parent = parent,
		})
		Lib:Themed(s, { Color = token or "Outline" })
		return s
	end

	function Utility.Padding(parent, t, r, b, l)
		return Create("UIPadding", {
			PaddingTop = UDim.new(0, t or 0), PaddingRight = UDim.new(0, r or t or 0),
			PaddingBottom = UDim.new(0, b or t or 0), PaddingLeft = UDim.new(0, l or r or t or 0),
			Parent = parent,
		})
	end

	function Utility.List(parent, padding, direction, halign, valign)
		return Create("UIListLayout", {
			Padding = UDim.new(0, padding or 0),
			FillDirection = direction or Enum.FillDirection.Vertical,
			HorizontalAlignment = halign or Enum.HorizontalAlignment.Left,
			VerticalAlignment = valign or Enum.VerticalAlignment.Top,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = parent,
		})
	end

	--- Text label (or `className`) with theme colours applied and kept live.
	function Utility.Text(props, token, className)
		local base = {
			BackgroundTransparency = 1,
			TextSize = Lib.Theme.TextSize,
			TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			FontFace = Lib.Theme.FontFace or Font.fromEnum(Lib.Theme.Font),
		}
		for k, v in pairs(props) do base[k] = v end
		local l = Create(className or "TextLabel", base)
		Lib:Themed(l, { TextColor3 = token or "Text", FontFace = "FontFace" })
		return l
	end

	--- UICorner helper bound to Lib.Theme.CornerRadius (0 = sharp pixel corners).
	function Utility.Corner(parent, maxRadius)
		local c = Create("UICorner", { CornerRadius = UDim.new(0, 0), Parent = parent })
		Lib:Themed(c, {
			CornerRadius = function(t)
				local r = math.max(0, tonumber(t.CornerRadius) or 0)
				if maxRadius then r = math.min(r, maxRadius) end
				return UDim.new(0, r)
			end,
		})
		return c
	end

	--- Renders a pixel-art matrix (array of strings) with a palette into a Frame.
		function Utility.PixelArt(rows, palette, pixel, parent, zIndex)
		pixel = pixel or 2
		local w, h = #rows[1], #rows
		local holder = Create("Frame", {
				BackgroundTransparency = 1, Size = UDim2.fromOffset(w * pixel, h * pixel),
				ZIndex = zIndex or 1, Parent = parent,
		})
		for y, row in ipairs(rows) do
			local x = 1
			while x <= w do
				local ch = row:sub(x, x)
				-- merge horizontal runs of the same colour into one frame
				local run = 1
				while x + run <= w and row:sub(x + run, x + run) == ch do run += 1 end
				local col = palette[ch]
				if col then
					local px = Create("Frame", {
						Position = UDim2.fromOffset((x - 1) * pixel, (y - 1) * pixel),
						Size = UDim2.fromOffset(run * pixel, pixel),
							ZIndex = zIndex or 1,
						Parent = holder,
					})
					-- palette entries may be Color3 or a theme token name (kept live)
					if typeof(col) == "Color3" then px.BackgroundColor3 = col else Lib:Themed(px, { BackgroundColor3 = col }) end
				end
				x += run
			end
		end
		return holder
	end

	---------------------------------------------------------------- Math / format
	function Utility.Round(n, decimals)
		local m = 10 ^ (decimals or 0)
		return math.floor(n * m + 0.5) / m
	end

	function Utility.FormatNumber(n, decimals)
		decimals = decimals or 0
		if decimals <= 0 then return tostring(math.floor(n + 0.5)) end
		return string.format("%." .. decimals .. "f", n)
	end

	function Utility.ShallowEqual(a, b)
		if a == b then return true end
		if type(a) ~= "table" or type(b) ~= "table" then return false end
		for k, v in pairs(a) do if b[k] ~= v then return false end end
		for k, v in pairs(b) do if a[k] ~= v then return false end end
		return true
	end

	function Utility.RandomName()
		return HttpService:GenerateGUID(false):gsub("-", ""):sub(1, 16)
	end

	--- Runs a user callback protected; errors are logged to the console.
	function Utility.SafeCall(fn, ...)
		if type(fn) ~= "function" then return end
		local ok, err = pcall(fn, ...)
		if not ok then
			if Lib.Log then Lib:Log("Error", "callback error: " .. tostring(err)) else warn("[latte.lol]", err) end
		end
		return ok
	end

	---------------------------------------------------------------- Screen helpers
	function Utility.MousePos()
		return UserInputService:GetMouseLocation()
	end

	function Utility.ScreenSize()
		local cam = workspace.CurrentCamera
		return cam and cam.ViewportSize or Vector2.new(1920, 1080)
	end

	function Utility.IsInside(gui, pos)
		if not gui or not gui.Parent then return false end
		local p, s = gui.AbsolutePosition, gui.AbsoluteSize
		return pos.X >= p.X and pos.X <= p.X + s.X and pos.Y >= p.Y and pos.Y <= p.Y + s.Y
	end

	--- Returns the safest parent for the ScreenGui: gethui() → cloneref(CoreGui) → PlayerGui.
	function Utility.GetGuiParent()
		local ok, hui = pcall(function() return gethui and gethui() end)
		if ok and hui then return hui end
		local ok2, core = pcall(function()
			local ref = cloneref and cloneref(CoreGui) or CoreGui
			local probe = Instance.new("Folder")
			probe.Parent = ref -- throws without permission
			probe:Destroy()
			return ref
		end)
		if ok2 and core then return core end
		local lp = Players.LocalPlayer
		return lp and lp:WaitForChild("PlayerGui")
	end

	--- True for primary-click inputs (mouse or touch).
	function Utility.IsClick(input)
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end

	function Utility.IsMove(input)
		return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
	end

	--- Colour helpers
	function Utility.ToHex(c)
		return string.format("%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
	end

	function Utility.FromHex(hex)
		hex = tostring(hex):gsub("#", "")
		if #hex ~= 6 or not hex:match("^%x+$") then return nil end
		return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
	end

	function Utility.Lighten(c, amount)
		local h, s, v = c:ToHSV()
		return Color3.fromHSV(h, s, math.clamp(v + amount, 0, 1))
	end

	local WHITE = Color3.new(1, 1, 1)
	--- The colour accent surfaces fade towards, as a multiplier (white = no gradient).
	function Utility.GradientTint(t)
		if t.Gradients == false then return WHITE end
		local h, s = t.Accent:ToHSV()
		return Color3.fromHSV((h + (tonumber(t.GradientShift) or 0.08)) % 1, math.min(0.6, s * 0.9), 0.78)
	end

	--- Second accent colour (the far end of the accent gradient).
	function Utility.Accent2(t)
		local a, k = t.Accent, Utility.GradientTint(t)
		return Color3.new(a.R * k.R, a.G * k.G, a.B * k.B)
	end

	--- Adds the themed accent gradient to a frame or label that is already accent-coloured.
	--- `mirror` puts the bright part in the middle.
	function Utility.Gradient(inst, rotation, mirror)
		local g = Create("UIGradient", { Rotation = rotation or 0, Parent = inst })
		Lib:Themed(g, {
			Color = function(t)
				local k = Utility.GradientTint(t)
				if mirror then
					return ColorSequence.new({ ColorSequenceKeypoint.new(0, k), ColorSequenceKeypoint.new(0.5, WHITE), ColorSequenceKeypoint.new(1, k) })
				end
				return ColorSequence.new(WHITE, k)
			end,
		})
		return g
	end

	--- Soft top-to-bottom shading for panels and headers.
	function Utility.Shade(inst, amount)
		local g = Create("UIGradient", { Rotation = 90, Parent = inst })
		Lib:Themed(g, {
			Color = function(t)
				local v = 1 - (t.Gradients ~= false and (amount or 0.12) or 0)
				return ColorSequence.new(WHITE, Color3.new(v, v, v))
			end,
		})
		return g
	end

	return Utility
end

end
__factories["Signal"] = function()

--[[ latte.lol · Signal
	Tiny dependency-free signal. Handlers run in protected calls so one bad
	listener never breaks the others; errors are forwarded to Lib:Log. ]]
return function(Lib)
	local Signal = {}
	Signal.__index = Signal

	--- Creates a new signal.
	function Signal.new()
		return setmetatable({ _handlers = {} }, Signal)
	end

	--- Connects a handler. Returns a connection with :Disconnect().
	function Signal:Connect(fn)
		local handlers = self._handlers
		local conn = { Connected = true }
		function conn.Disconnect()
			conn.Connected = false
			local i = table.find(handlers, fn)
			if i then table.remove(handlers, i) end
		end
		conn.disconnect = conn.Disconnect
		table.insert(handlers, fn)
		return conn
	end

	--- Fires every handler with the given arguments.
	function Signal:Fire(...)
		for _, fn in ipairs(table.clone(self._handlers)) do
			Lib.Utility.SafeCall(fn, ...)
		end
	end

	--- Removes all handlers.
	function Signal:Destroy()
		table.clear(self._handlers)
	end

	return Signal
end

end
__factories["Theme"] = function()

--[[ latte.lol · Theme
	Central colour/typography tokens, built-in presets and a weak registry that
	re-themes every live instance when Lib:SetTheme() is called. ]]
return function(Lib)
	local Theme = {}

	--- Default "Latte" palette (warm caramel accent on espresso-dark surfaces).
	Theme.Defaults = {
		Accent = Color3.fromRGB(198, 149, 99),
		Background = Color3.fromRGB(14, 13, 13),        -- window body
		Main = Color3.fromRGB(19, 18, 18),              -- page / inner area
		SectionBackground = Color3.fromRGB(23, 22, 21), -- groupbox fill
		Element = Color3.fromRGB(30, 28, 27),           -- control fill
		ElementHover = Color3.fromRGB(38, 36, 34),
		Outline = Color3.fromRGB(44, 41, 39),           -- inner 1px stroke
		Border = Color3.fromRGB(0, 0, 0),               -- outer 1px stroke
		Text = Color3.fromRGB(222, 218, 212),
		DimText = Color3.fromRGB(122, 116, 110),
		Risky = Color3.fromRGB(222, 92, 84),
		Success = Color3.fromRGB(120, 200, 120),
		Warning = Color3.fromRGB(232, 190, 90),
		Error = Color3.fromRGB(222, 92, 84),
		Font = Enum.Font.Code,
		FontFace = Font.fromEnum(Enum.Font.Code),
		TextSize = 12,                                  -- base size; Library.FontSize changes it
		TextShadow = true,                              -- 1px black text shadow; set false before creating UI to disable
		-- Design & background customization tokens
		WindowTransparency = 0,
		SectionTransparency = 0,
		CornerRadius = 0,
		UiScale = 1,
		BackgroundPattern = "None",             -- "None" | "Dots" | "Grid" | "Scanlines" | "Checkers"
		BackgroundPatternTransparency = 0.9,
		BackgroundImage = "",                   -- "rbxassetid://..." or custom asset path
		BackgroundPreset = "None",              -- name registered with Lib:RegisterBackground
		BackgroundImageTransparency = 0.82,
		BackgroundImageScale = "Crop",          -- "Crop" | "Tile" | "Stretch" | "Fit"
		BackgroundTileSize = 128,
		RainbowAccent = false,
		RainbowSpeed = 0.25,
		Gradients = true,                       -- accent bars fade into a second colour
		GradientShift = 0.08,                   -- hue offset of that second colour (-0.5 .. 0.5)
		OutlineAnimation = "Rotate",            -- "None" | "Rotate" | "Sweep" | "Pulse"
		OutlineSpeed = 0.35,                    -- cycles per second
		CustomCursor = true,
		CursorScale = 2,
	}

	Theme.Presets = {
		Latte = {},
		Pink = { Accent = Color3.fromRGB(214, 110, 158), Background = Color3.fromRGB(16, 14, 15), Main = Color3.fromRGB(21, 19, 20), SectionBackground = Color3.fromRGB(26, 23, 25) },
		["Ice Blue"] = { Accent = Color3.fromRGB(56, 150, 230), Background = Color3.fromRGB(12, 13, 15), Main = Color3.fromRGB(17, 18, 20), SectionBackground = Color3.fromRGB(21, 22, 25), Outline = Color3.fromRGB(38, 41, 46) },
		Purple = { Accent = Color3.fromRGB(176, 170, 230), Background = Color3.fromRGB(14, 13, 16), Main = Color3.fromRGB(19, 18, 22), SectionBackground = Color3.fromRGB(24, 22, 28) },
		Green = { Accent = Color3.fromRGB(110, 200, 120), Background = Color3.fromRGB(12, 14, 12), Main = Color3.fromRGB(17, 19, 17), SectionBackground = Color3.fromRGB(21, 24, 21) },
		Red = { Accent = Color3.fromRGB(220, 80, 80), Background = Color3.fromRGB(15, 12, 12), Main = Color3.fromRGB(20, 17, 17), SectionBackground = Color3.fromRGB(25, 21, 21) },
		Mocha = { Accent = Color3.fromRGB(150, 105, 75), Background = Color3.fromRGB(18, 14, 12), Main = Color3.fromRGB(24, 19, 16), SectionBackground = Color3.fromRGB(30, 24, 20), Outline = Color3.fromRGB(52, 42, 36) },
		Matcha = { Accent = Color3.fromRGB(142, 196, 126), Background = Color3.fromRGB(14, 17, 14), Main = Color3.fromRGB(19, 23, 19), SectionBackground = Color3.fromRGB(24, 29, 24), Element = Color3.fromRGB(31, 37, 31), ElementHover = Color3.fromRGB(39, 46, 39), Outline = Color3.fromRGB(48, 58, 48) },
		Espresso = { Accent = Color3.fromRGB(218, 165, 92), Background = Color3.fromRGB(10, 9, 8), Main = Color3.fromRGB(15, 13, 12), SectionBackground = Color3.fromRGB(20, 17, 15), Element = Color3.fromRGB(27, 23, 20), ElementHover = Color3.fromRGB(35, 30, 26), Outline = Color3.fromRGB(46, 39, 34) },
		["Strawberry Milk"] = { Accent = Color3.fromRGB(242, 148, 176), Background = Color3.fromRGB(20, 15, 17), Main = Color3.fromRGB(26, 20, 22), SectionBackground = Color3.fromRGB(33, 25, 28), Element = Color3.fromRGB(42, 32, 36), ElementHover = Color3.fromRGB(52, 40, 45), Outline = Color3.fromRGB(64, 48, 54), Text = Color3.fromRGB(242, 228, 232), DimText = Color3.fromRGB(152, 126, 134) },
		Sakura = { Accent = Color3.fromRGB(244, 164, 194), Background = Color3.fromRGB(16, 13, 18), Main = Color3.fromRGB(22, 18, 25), SectionBackground = Color3.fromRGB(28, 23, 32), Element = Color3.fromRGB(36, 30, 41), ElementHover = Color3.fromRGB(46, 38, 52), Outline = Color3.fromRGB(58, 46, 66) },
		["Tokyo Night"] = { Accent = Color3.fromRGB(122, 162, 247), Background = Color3.fromRGB(16, 17, 26), Main = Color3.fromRGB(22, 24, 36), SectionBackground = Color3.fromRGB(28, 30, 45), Element = Color3.fromRGB(36, 39, 58), ElementHover = Color3.fromRGB(45, 49, 72), Outline = Color3.fromRGB(54, 60, 88), Text = Color3.fromRGB(198, 208, 245), DimText = Color3.fromRGB(115, 122, 162) },
		Dracula = { Accent = Color3.fromRGB(189, 147, 249), Background = Color3.fromRGB(20, 21, 29), Main = Color3.fromRGB(26, 28, 38), SectionBackground = Color3.fromRGB(33, 35, 48), Element = Color3.fromRGB(42, 45, 62), ElementHover = Color3.fromRGB(52, 56, 76), Outline = Color3.fromRGB(68, 71, 96), Text = Color3.fromRGB(244, 244, 240), DimText = Color3.fromRGB(128, 134, 168) },
		Nord = { Accent = Color3.fromRGB(136, 192, 208), Background = Color3.fromRGB(20, 24, 32), Main = Color3.fromRGB(26, 31, 41), SectionBackground = Color3.fromRGB(33, 39, 51), Element = Color3.fromRGB(42, 49, 64), ElementHover = Color3.fromRGB(52, 60, 78), Outline = Color3.fromRGB(67, 76, 94), Text = Color3.fromRGB(229, 233, 240), DimText = Color3.fromRGB(136, 146, 166) },
		Catppuccin = { Accent = Color3.fromRGB(203, 166, 247), Background = Color3.fromRGB(17, 17, 27), Main = Color3.fromRGB(24, 24, 37), SectionBackground = Color3.fromRGB(30, 30, 46), Element = Color3.fromRGB(40, 40, 60), ElementHover = Color3.fromRGB(49, 50, 74), Outline = Color3.fromRGB(69, 71, 90), Text = Color3.fromRGB(205, 214, 244), DimText = Color3.fromRGB(147, 153, 178) },
		Gruvbox = { Accent = Color3.fromRGB(250, 189, 47), Background = Color3.fromRGB(20, 20, 19), Main = Color3.fromRGB(29, 32, 33), SectionBackground = Color3.fromRGB(38, 37, 35), Element = Color3.fromRGB(50, 48, 47), ElementHover = Color3.fromRGB(60, 56, 54), Outline = Color3.fromRGB(80, 73, 69), Text = Color3.fromRGB(235, 219, 178), DimText = Color3.fromRGB(168, 153, 132) },
		Cyberpunk = { Accent = Color3.fromRGB(252, 222, 66), Background = Color3.fromRGB(13, 11, 20), Main = Color3.fromRGB(19, 16, 30), SectionBackground = Color3.fromRGB(25, 21, 40), Element = Color3.fromRGB(34, 28, 54), ElementHover = Color3.fromRGB(44, 36, 68), Outline = Color3.fromRGB(68, 44, 96), Risky = Color3.fromRGB(255, 64, 129) },
		Crimson = { Accent = Color3.fromRGB(232, 58, 78), Background = Color3.fromRGB(14, 10, 12), Main = Color3.fromRGB(20, 14, 16), SectionBackground = Color3.fromRGB(26, 18, 21), Element = Color3.fromRGB(35, 24, 28), ElementHover = Color3.fromRGB(45, 31, 36), Outline = Color3.fromRGB(62, 36, 44) },
		Ocean = { Accent = Color3.fromRGB(64, 208, 196), Background = Color3.fromRGB(10, 16, 20), Main = Color3.fromRGB(14, 22, 28), SectionBackground = Color3.fromRGB(18, 29, 36), Element = Color3.fromRGB(24, 38, 48), ElementHover = Color3.fromRGB(31, 49, 62), Outline = Color3.fromRGB(40, 64, 78) },
		Monochrome = { Accent = Color3.fromRGB(230, 230, 230), Background = Color3.fromRGB(12, 12, 12), Main = Color3.fromRGB(18, 18, 18), SectionBackground = Color3.fromRGB(24, 24, 24), Element = Color3.fromRGB(32, 32, 32), ElementHover = Color3.fromRGB(42, 42, 42), Outline = Color3.fromRGB(54, 54, 54), Text = Color3.fromRGB(235, 235, 235), DimText = Color3.fromRGB(130, 130, 130) },
		["Cream Light"] = { Accent = Color3.fromRGB(172, 112, 62), Background = Color3.fromRGB(244, 238, 229), Main = Color3.fromRGB(236, 229, 218), SectionBackground = Color3.fromRGB(248, 243, 236), Element = Color3.fromRGB(226, 218, 206), ElementHover = Color3.fromRGB(214, 204, 190), Outline = Color3.fromRGB(196, 184, 168), Border = Color3.fromRGB(148, 134, 118), Text = Color3.fromRGB(44, 36, 30), DimText = Color3.fromRGB(118, 104, 92) },
	}

	--- Registers a custom named theme preset at runtime.
	function Lib:RegisterTheme(name, tokens)
		assert(type(name) == "string" and type(tokens) == "table", "RegisterTheme(name, tokens) expects string and table")
		Theme.Presets[name] = tokens
		return Theme.Presets[name]
	end

	Theme.Current = table.clone(Theme.Defaults)
	-- Lib.Theme is the live token table; everything reads from it.
	Lib.Theme = Theme.Current
	Lib.ThemeModule = Theme

	-- instance -> { property = token | function(theme) }
	local registry = {}
	Theme.Registry = registry

	local function resolve(token)
		if type(token) == "function" then return token(Lib.Theme) end
		return Lib.Theme[token]
	end

	local function track(inst)
		local entry = registry[inst]
		if entry then return entry end
		entry = {}
		registry[inst] = entry
		pcall(function()
			inst.Destroying:Connect(function() registry[inst] = nil end)
		end)
		return entry
	end

	--- Applies theme tokens to `inst` and keeps them in sync with future SetTheme calls.
	--- `map` is { Property = "Token" } or { Property = function(theme) return value end }.
	function Lib:Themed(inst, map)
		local entry = track(inst)
		for prop, token in pairs(map) do
			entry[prop] = token
			local v = resolve(token)
			if v ~= nil then pcall(function() inst[prop] = v end) end
		end
		return inst
	end

	--- Like Themed, but animates to the new token values using the global tween settings.
	function Lib:ThemedTween(inst, map, mult)
		local entry = track(inst)
		local goal = {}
		for prop, token in pairs(map) do
			entry[prop] = token
			goal[prop] = resolve(token)
		end
		if Lib.Tween then Lib.Tween(inst, goal, mult) else for k, v in pairs(goal) do inst[k] = v end end
		return inst
	end

	--- Removes an instance (or a single property) from theme tracking.
	function Lib:Unthemed(inst, prop)
		if prop and registry[inst] then registry[inst][prop] = nil else registry[inst] = nil end
	end

	Theme.Changed = Lib.Signal.new()

	--- Sets theme tokens. Accepts a preset name or a partial token table.
	function Lib:SetTheme(tokens)
		local full = type(tokens) == "string"
		if type(tokens) == "string" then
			local preset = Theme.Presets[tokens]
			assert(preset, "unknown theme preset: " .. tokens)
			-- Preserve user's layout/background design settings when switching colour presets
			local keep = {
				WindowTransparency = Lib.Theme.WindowTransparency,
				SectionTransparency = Lib.Theme.SectionTransparency,
				CornerRadius = Lib.Theme.CornerRadius,
				UiScale = Lib.Theme.UiScale,
				BackgroundPattern = Lib.Theme.BackgroundPattern,
				BackgroundPatternTransparency = Lib.Theme.BackgroundPatternTransparency,
				BackgroundImage = Lib.Theme.BackgroundImage,
				BackgroundPreset = Lib.Theme.BackgroundPreset,
				BackgroundImageTransparency = Lib.Theme.BackgroundImageTransparency,
				BackgroundImageScale = Lib.Theme.BackgroundImageScale,
				BackgroundTileSize = Lib.Theme.BackgroundTileSize,
				RainbowAccent = Lib.Theme.RainbowAccent,
				RainbowSpeed = Lib.Theme.RainbowSpeed,
				Gradients = Lib.Theme.Gradients,
				GradientShift = Lib.Theme.GradientShift,
				OutlineAnimation = Lib.Theme.OutlineAnimation,
				OutlineSpeed = Lib.Theme.OutlineSpeed,
				TextSize = Lib.Theme.TextSize,
				CustomCursor = Lib.Theme.CustomCursor,
				CursorScale = Lib.Theme.CursorScale,
				Font = Lib.Theme.Font,
				FontFace = Lib.Theme.FontFace,
			}
			for k, v in pairs(Theme.Defaults) do Lib.Theme[k] = v end
			for k, v in pairs(keep) do Lib.Theme[k] = v end
			Lib.ThemeName = tokens
			tokens = preset
		end
		for k, v in pairs(tokens) do Lib.Theme[k] = v end
		for inst, map in pairs(registry) do
			if inst.Parent ~= nil or inst:IsA("ScreenGui") then
				for prop, token in pairs(map) do
					if full or type(token) == "function" or tokens[token] ~= nil then
						local v = resolve(token)
						if v ~= nil then pcall(function() inst[prop] = v end) end
					end
				end
			end
		end
		Theme.Changed:Fire(Lib.Theme)
	end

	--- Returns a serializable copy of the current theme.
	function Theme.Export()
		local out = {}
		for k, v in pairs(Lib.Theme) do
			if typeof(v) == "Color3" then out[k] = Lib.Utility.ToHex(v)
			elseif typeof(v) == "EnumItem" then out[k] = v.Name
			elseif typeof(v) == "Font" then -- omit Font userdata for JSON safety
			else out[k] = v end
		end
		return out
	end

	function Theme.Import(data)
		local t = {}
		for k, v in pairs(data) do
			local def = Theme.Defaults[k]
			if typeof(def) == "Color3" then t[k] = Lib.Utility.FromHex(v) or def
			elseif typeof(def) == "EnumItem" then
				local ok, e = pcall(function() return Enum.Font[v] end)
				t[k] = ok and e or def
			elseif def ~= nil then t[k] = v end
		end
		Lib:SetTheme(t)
	end

	Theme.CustomFonts = {
		["Bubblegum Sans"] = "Bubblegum-Sans.ttf",
		["Comfortaa"] = "Comfortaa-Regular.ttf",
		["Figtree Medium"] = "Figtree-Medium.ttf",
		["Figtree SemiBold"] = "Figtree-SemiBold.ttf",
		["Google Sans Flex"] = "GoogleSansFlex_24pt-SemiBold.ttf",
		["Hanken Grotesk"] = "HankenGrotesk-SemiBold.ttf",
		["Inter"] = "Inter.ttf",
		["Inter Bold"] = "InterBold.ttf",
		["Inter Medium"] = "InterMedium.ttf",
		["Inter SemiBold"] = "InterSemibold.ttf",
		["Lato Bold"] = "Lato-Bold.ttf",
		["Lexend Medium"] = "Lexend-Medium.ttf",
		["Medodica"] = "MedodicaRegular.ttf",
		["Minecraft"] = "MinecraftStandard.ttf",
		["Minecraftia"] = "minecraftia.ttf",
		["Monaco"] = "Monaco.ttf",
		["NDS12"] = "NDS12.ttf",
		["Outfit Medium"] = "Outfit-Medium.ttf",
		["Pixel Operator"] = "PixelOperator.ttf",
		["Poppins Medium"] = "Poppins-Medium.ttf",
		["Proggy Clean"] = "ProggyClean.ttf",
		["Proggy OTF"] = "ProggyOTF.otf",
		["Proggy Square"] = "proggy-square.ttf",
		["Proggy Tiny"] = "proggy-tiny.ttf",
		["Prompt"] = "Prompt-Regular.ttf",
		["Prompt Medium"] = "Prompt-Medium.ttf",
		["Reactor7"] = "Reactor7.ttf",
		["Roboto Mono"] = "RobotoMono-Regular.ttf",
		["Smallest Pixel-7"] = "smallest_pixel-7.ttf",
		["Tahoma"] = "tahoma.ttf",
		["Tahoma Bold"] = "tahomabd.ttf",
		["Tahoma 8px"] = "fs-tahoma-8px.ttf",
		["Verdana"] = "verdana.ttf",
		["Verdana Bold"] = "verdana-bold.ttf",
		["Windows XP Tahoma"] = "windows-xp-tahoma.ttf",
		["Basis33"] = "basis33.ttf",
		["Cozette Vector"] = "cozette-vector.ttf",
		["Lucida Console"] = "lucida-console.ttf",
		["Open Sans PX"] = "open-sans-px.ttf",
		["Tahoma 8pt Bold XP"] = "TAHOMA-8PT-BOLD-WINDOWS-XP.TTF",
		["Pixel Arial"] = "PIXEARG_.TTF",
		["SGK075"] = "SGK075.ttf",
		["Teachers Pet"] = "teachers-pet.ttf",
	}
	-- Size correction per font, measured from the font files so every font shows letters
	-- about as tall as Windows XP Tahoma does at the same Library.FontSize.
	Theme.FontScales = {
		["Basis33"] = 1.23,
		["Comfortaa"] = 0.9,
		["Figtree Medium"] = 1.08,
		["Figtree SemiBold"] = 1.08,
		["Google Sans Flex"] = 1.1,
		["Hanken Grotesk"] = 1.18,
		["Inter"] = 1.03,
		["Inter Bold"] = 1.03,
		["Inter Medium"] = 1.03,
		["Inter SemiBold"] = 1.03,
		["Lato Bold"] = 1.05,
		["Lexend Medium"] = 1.1,
		["Lucida Console"] = 0.93,
		["Medodica"] = 1.23,
		["Minecraft"] = 1.08,
		["Minecraftia"] = 0.99,
		["Monaco"] = 0.9,
		["NDS12"] = 0.86,
		["Open Sans PX"] = 1.08,
		["Outfit Medium"] = 1.15,
		["Pixel Arial"] = 0.85,
		["Pixel Operator"] = 1.08,
		["Poppins Medium"] = 1.21,
		["Proggy OTF"] = 1.23,
		["Proggy Square"] = 0.85,
		["Proggy Tiny"] = 0.9,
		["Prompt"] = 1.3,
		["Prompt Medium"] = 1.3,
		["Reactor7"] = 0.92,
		["Roboto Mono"] = 1.15,
		["SGK075"] = 1.3,
		["Smallest Pixel-7"] = 1.08,
		["Tahoma"] = 1.02,
		["Tahoma Bold"] = 1.02,
		["Teachers Pet"] = 1.22,
		["Verdana"] = 1.03,
		["Verdana Bold"] = 1.03,
	}
	-- Width fixes for pixel fonts, as { byte offset, old bytes, new bytes } per font file.
	-- Windows XP Tahoma and Tahoma 8px: the space is 2.5 pixels wide, which lands every second word on a
	-- half pixel and blurs it. This makes the space 3 pixels wide, as in real Tahoma.
	Theme.FontFixes = {
		["windows-xp-tahoma.ttf"] = { { 412, "\0\160", "\0\192" } },
		["fs-tahoma-8px.ttf"] = { { 412, "\0\160", "\0\192" } },
	}
	local function fontSize(name)
		local base = tonumber(Lib.FontSize) or 12
		return math.clamp(math.floor(base * (Theme.FontScales[name] or 1) + 0.5), base - 2, base + 3)
	end
	Theme.FontSizeFor = fontSize
	Theme.CustomFontNames = { "Default (Code)" }
	do
		local names = {}
		for k in pairs(Theme.CustomFonts) do table.insert(names, k) end
		table.sort(names)
		for _, k in ipairs(names) do table.insert(Theme.CustomFontNames, k) end
	end

	--- Downloads (if needed) and applies a custom font from sametexe001/luas.
	function Lib:SetCustomFont(name, silent)
		local previous = Lib.FontName
		Lib.FontName = name or "Default (Code)"
		if not name or name == "Default (Code)" then
			Lib:SetTheme({ Font = Enum.Font.Code, FontFace = Font.fromEnum(Enum.Font.Code), TextSize = fontSize("Default (Code)") })
			return true
		end
		local file = Theme.CustomFonts[name]
		if not file then Lib.FontName = previous; return false end
		local ok, err = pcall(function()
			local getAsset = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset) or nil
			assert(getAsset and type(writefile) == "function", "executor has no custom asset support")
			local HttpService = game:GetService("HttpService")
			-- A real font file starts with one of these four-byte marks. Some PC executors hand back
			-- cut-off or re-encoded data from game:HttpGet, which this catches.
			local function valid(data)
				if type(data) ~= "string" or #data < 2000 then return false end
				local head = data:sub(1, 4)
				return head == "\0\1\0\0" or head == "OTTO" or head == "true" or head == "ttcf"
			end
			local url = "https://raw.githubusercontent.com/sametexe001/luas/main/fonts/" .. file
			local function download()
				local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request)
					or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
					or (type(http) == "table" and type(http.request) == "function" and http.request) or nil
				local ways = {
					function() return game:HttpGet(url) end,
					function() local r = req and req({ Url = url, Method = "GET" }); return r and r.Body end,
					function() return game:HttpGet(url, true) end,
				}
				for attempt = 1, 2 do
					for _, way in ipairs(ways) do
						local got, body = pcall(way)
						if got and valid(body) then return body end
					end
					task.wait(0.4 * attempt)
				end
				error("could not download " .. file .. " (the download came back empty or damaged)")
			end
			local safe = name:gsub("[^%w]", ""):lower()
			-- Two file layouts: the folder one, then flat lower-case names in the executor's
			-- workspace for executors whose getcustomasset fails on folders or odd file names.
			local layouts = {
				{ dir = "latte-ui/fonts", font = "latte-ui/fonts/" .. file, family = "latte-ui/fonts/" .. name:gsub("[^%w%-_]", "_") .. ".json" },
				{ font = "latteui_" .. safe .. ".ttf", family = "latteui_" .. safe .. ".font" },
			}
			local data
			-- Applies Theme.FontFixes: swaps known bytes in the font file, only where the old bytes match.
			local function fixWidths(raw)
				local changed = false
				for _, fix in ipairs(Theme.FontFixes[file] or {}) do
					local at, was, now = fix[1], fix[2], fix[3]
					if raw:sub(at + 1, at + #was) == was then
						raw = raw:sub(1, at) .. now .. raw:sub(at + #was + 1)
						changed = true
					end
				end
				return raw, changed
			end
			local function build(layout)
				if layout.dir and isfolder and makefolder then
					if not isfolder("latte-ui") then makefolder("latte-ui") end
					if not isfolder(layout.dir) then makefolder(layout.dir) end
				end
				local cached = false
				if type(isfile) == "function" and type(readfile) == "function" then
					pcall(function()
						if not isfile(layout.font) then return end
						local have = readfile(layout.font)
						if not valid(have) then return end
						-- A file saved by an earlier version still has the unfixed widths: fix it in place.
						local fixed, changed = fixWidths(have)
						if changed then writefile(layout.font, fixed) end
						cached = true
					end)
				end
				if not cached then
					data = data or (fixWidths(download()))
					writefile(layout.font, data)
				end
				local id = getAsset(layout.font)
				assert(type(id) == "string" and #id > 0, "getcustomasset returned nothing for " .. layout.font)
				-- Rewritten on every load: the asset id from getcustomasset can change between sessions.
				writefile(layout.family, HttpService:JSONEncode({
					name = name,
					faces = { { name = "Regular", weight = 400, style = "normal", assetId = id } },
				}))
				local fid = getAsset(layout.family)
				assert(type(fid) == "string" and #fid > 0, "getcustomasset returned nothing for " .. layout.family)
				return Font.new(fid, Enum.FontWeight.Regular, Enum.FontStyle.Normal)
			end
			-- true = Roblox measured text with the font, false = Roblox refused it, nil = no answer in time.
			local function loads(face)
				local state, why = nil, nil
				task.spawn(function()
					local okp, e = pcall(function()
						local params = Instance.new("GetTextBoundsParams")
						params.Text = "latte"; params.Font = face; params.Size = 12; params.Width = 1000
						return game:GetService("TextService"):GetTextBoundsAsync(params)
					end)
					state, why = okp, e
				end)
				local t = os.clock()
				while state == nil and os.clock() - t < 3 do task.wait() end
				return state, why
			end
			local chosen, firstFace, problems = nil, nil, {}
			for i, layout in ipairs(layouts) do
				local built, face = pcall(build, layout)
				if built then
					firstFace = firstFace or face
					local state, why = loads(face)
					if state ~= false then chosen = face; break end
					table.insert(problems, "layout " .. i .. ": " .. tostring(why))
				else
					table.insert(problems, "layout " .. i .. ": " .. tostring(face))
				end
			end
			Lib.FontError = (#problems > 0) and table.concat(problems, " | ") or nil
			if not chosen then
				-- Nothing could be confirmed. Still apply a font that was built, as earlier versions did.
				assert(firstFace, Lib.FontError or "font could not be prepared")
				chosen = firstFace
				if Lib.Notify then pcall(function() Lib:Notify("Font may not show: " .. tostring(Lib.FontError), 6) end) end
			end
			Lib:SetTheme({ FontFace = chosen, TextSize = fontSize(name) })
		end)
		if not ok then
			-- Keep the font that was showing; with none yet, use the built-in one at the base size.
			Lib.FontName = previous or "Default (Code)"
			if not previous then pcall(function() Lib:SetTheme({ TextSize = fontSize("Default (Code)") }) end) end
		end
		if not ok then
			Lib.FontError = tostring(err)
			-- Shown even for the starting font, so a failed load says why instead of silently looking different.
			if Lib.Notify then pcall(function() Lib:Notify("Font load failed: " .. tostring(err), silent and 6 or 3) end) end
		end
		return ok
	end

	return Theme
end

end
__factories["Tween"] = function()

--[[ latte.lol · Tween
	One place for every animation, driven by user-configurable style, direction and speed. ]]
return function(Lib)
	local TweenService = game:GetService("TweenService")

	Lib.TweenSettings = {
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
		Speed = 0.15,
	}

	local running = setmetatable({}, { __mode = "k" })

	--- Tweens `inst` to `props`. `mult` scales the global speed (e.g. 2 for slower windows).
	local function Tween(inst, props, mult, style, direction)
		if not inst or not inst.Parent then
			for k, v in pairs(props) do pcall(function() inst[k] = v end) end
			return
		end
		local previous = running[inst]
		if previous then previous:Cancel() end
		local s = Lib.TweenSettings
		local info = TweenInfo.new(math.max(0, s.Speed * (mult or 1)), style or s.Style, direction or s.Direction)
		local t = TweenService:Create(inst, info, props)
		running[inst] = t
		t.Completed:Connect(function()
			if running[inst] == t then running[inst] = nil end
		end)
		t:Play()
		return t
	end

	return Tween
end

end
__factories["Input"] = function()

--[[ latte.lol · Input
	Dragging (mouse + touch), resize, game-input sinking and key naming. ]]
return function(Lib)
	local UserInputService = game:GetService("UserInputService")
	local ContextActionService = game:GetService("ContextActionService")
	local Utility = Lib.Utility

	local Input = {}
	local sinkReasons = {}
	local sinkName = "latte_sink_" .. Utility.RandomName()
	local sinking = false

	local function refreshSink()
		local want = next(sinkReasons) ~= nil
		if want == sinking then return end
		sinking = want
		if want then
			ContextActionService:BindActionAtPriority(sinkName, function()
				return Enum.ContextActionResult.Sink
			end, false, 3000,
				Enum.UserInputType.MouseWheel, Enum.UserInputType.MouseButton2, Enum.UserInputType.MouseMovement)
		else
			ContextActionService:UnbindAction(sinkName)
		end
	end

	--- Blocks camera / game input for a reason (e.g. "slider", "hover"); pass false to release.
	function Input.Sink(reason, on)
		sinkReasons[reason] = on and true or nil
		refreshSink()
	end

	function Input.ReleaseAll()
		table.clear(sinkReasons)
		refreshSink()
	end

	--- Starts a drag loop. `onMove(input)` runs on every move, `onEnd()` when released.
	function Input.BeginDrag(startInput, onMove, onEnd, reason)
		local moveConn, endConn
		Input.Sink(reason or "drag", true)
		moveConn = UserInputService.InputChanged:Connect(function(input)
			if Utility.IsMove(input) then onMove(input) end
		end)
		endConn = UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == startInput.UserInputType then
				moveConn:Disconnect()
				endConn:Disconnect()
				Input.Sink(reason or "drag", false)
				if onEnd then onEnd() end
			end
		end)
		Lib.Maid:Give(moveConn)
		Lib.Maid:Give(endConn)
	end

	--- Makes `frame` draggable by `handle`, clamped to the screen.
	function Input.MakeDraggable(handle, frame, enabled, maid)
		local conn = handle.InputBegan:Connect(function(input)
			if enabled and not enabled() then return end
			if not Utility.IsClick(input) then return end
			local start = Vector2.new(input.Position.X, input.Position.Y)
			local origin = frame.AbsolutePosition
			local anchorOffset = frame.AbsoluteSize * frame.AnchorPoint
			local parentPos = (frame.Parent and frame.Parent:IsA("GuiBase2d")) and frame.Parent.AbsolutePosition or Vector2.zero
			Input.BeginDrag(input, function(move)
				local delta = Vector2.new(move.Position.X, move.Position.Y) - start
				local screen = Utility.ScreenSize()
				local size = frame.AbsoluteSize
				local x = math.clamp(origin.X + delta.X, parentPos.X, math.max(parentPos.X, parentPos.X + screen.X - size.X))
				local y = math.clamp(origin.Y + delta.Y, parentPos.Y, math.max(parentPos.Y, parentPos.Y + screen.Y - size.Y))
				frame.Position = UDim2.fromOffset(math.floor(x - parentPos.X + anchorOffset.X), math.floor(y - parentPos.Y + anchorOffset.Y))
			end, nil, "drag")
		end)
		;(maid or Lib.Maid):Give(conn)
		return conn
	end

	--- Makes `frame` resizable by dragging `grip`.
	function Input.MakeResizable(grip, frame, minSize, maid)
		minSize = minSize or Vector2.new(400, 300)
		;(maid or Lib.Maid):Give(grip.InputBegan:Connect(function(input)
			if not Utility.IsClick(input) then return end
			local start = Vector2.new(input.Position.X, input.Position.Y)
			local origin = frame.AbsoluteSize
			Input.BeginDrag(input, function(move)
				local delta = Vector2.new(move.Position.X, move.Position.Y) - start
				local screen = Utility.ScreenSize()
				local w = math.clamp(origin.X + delta.X, minSize.X, screen.X)
				local h = math.clamp(origin.Y + delta.Y, minSize.Y, screen.Y)
				frame.Size = UDim2.fromOffset(math.floor(w), math.floor(h))
			end, nil, "resize")
		end))
	end

	local shortNames = {
		MouseButton1 = "MB1", MouseButton2 = "MB2", MouseButton3 = "MB3",
		LeftShift = "LShift", RightShift = "RShift", LeftControl = "LCtrl", RightControl = "RCtrl",
		LeftAlt = "LAlt", RightAlt = "RAlt", Return = "Enter", Space = "Space", CapsLock = "Caps",
		One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
		KeypadOne = "Num1", KeypadTwo = "Num2", KeypadThree = "Num3", KeypadFour = "Num4", KeypadFive = "Num5",
		KeypadSix = "Num6", KeypadSeven = "Num7", KeypadEight = "Num8", KeypadNine = "Num9", KeypadZero = "Num0",
		PageUp = "PgUp", PageDown = "PgDn", Insert = "Ins", Delete = "Del", Backspace = "Bksp", Escape = "Esc",
		LeftSuper = "LWin", RightSuper = "RWin", Backquote = "`", Minus = "-", Equals = "=", Comma = ",", Period = ".",
		Slash = "/", BackSlash = "\\", Semicolon = ";", Quote = "'", LeftBracket = "[", RightBracket = "]",
		ButtonA = "Pad A", ButtonB = "Pad B", ButtonX = "Pad X", ButtonY = "Pad Y", ButtonL1 = "LB", ButtonR1 = "RB",
		ButtonL2 = "LT", ButtonR2 = "RT", ButtonL3 = "LS", ButtonR3 = "RS", ButtonStart = "Start", ButtonSelect = "Select",
		DPadUp = "DPad Up", DPadDown = "DPad Down", DPadLeft = "DPad Left", DPadRight = "DPad Right",
	}

	local function isPadKey(name) return name:sub(1, 6) == "Button" or name:sub(1, 4) == "DPad" end

	--- Returns a short display name for a key name ("LeftShift" -> "LShift").
	function Input.KeyName(name)
		if not name or name == "None" then return "None" end
		return shortNames[name] or name
	end

	--- Converts an InputObject to a key name string, or nil if not bindable.
	function Input.InputToKey(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.Keyboard then
			return input.KeyCode.Name
		elseif t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3 then
			return t.Name
		elseif t.Name:sub(1, 7) == "Gamepad" and isPadKey(input.KeyCode.Name) then
			return input.KeyCode.Name
		end
		return nil
	end

	--- Converts a key name / Enum to a normalized key name string.
	function Input.NormalizeKey(key)
		if key == nil then return "None" end
		if typeof(key) == "EnumItem" then return key.Name end
		return tostring(key)
	end

	--- True if `keyName` is currently held.
	function Input.IsKeyDown(keyName)
		if keyName == "None" then return false end
		if keyName:sub(1, 11) == "MouseButton" then
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType[keyName])
		end
		local ok, code = pcall(function() return Enum.KeyCode[keyName] end)
		if not ok then return false end
		if isPadKey(keyName) then
			local down = false
			pcall(function() down = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, code) end)
			return down
		end
		return UserInputService:IsKeyDown(code)
	end

	return Input
end

end
__factories["Config"] = function()

--[[ latte.lol · Config
	Saving/loading flags with writefile/readfile (all wrapped in pcall).
	Every flagged element implements :Serialize() / :Deserialize(data), so Color3,
	keybinds (+modes), ranges and multi-selects round-trip losslessly. ]]
return function(Lib)
	local HttpService = game:GetService("HttpService")
	local Config = {}

	Lib.Folder = "latte.lol"
	local function folder() return Lib.Folder .. "/configs" end

	local fs = {}
	function fs.ok() return type(writefile) == "function" and type(readfile) == "function" end
	function fs.ensure()
		pcall(function()
			if isfolder and not isfolder(Lib.Folder) then makefolder(Lib.Folder) end
			if isfolder and not isfolder(folder()) then makefolder(folder()) end
		end)
	end

	local function sanitize(name)
		name = tostring(name or ""):gsub("[^%w%-_%s%.]", ""):gsub("^%s+", ""):gsub("%s+$", "")
		return name
	end

	--- Serializes every flag into a JSON-safe table.
	function Config.Serialize()
		local data = { Flags = {}, Theme = Lib.ThemeModule.Export(), Version = Lib.Version }
		for flag, el in pairs(Lib.Options) do
			if el.Serialize and not el.IgnoreConfig then
				local ok, v = pcall(el.Serialize, el)
				if ok and v ~= nil then data.Flags[flag] = v end
			end
		end
		return data
	end

	--- Applies a serialized table.
	function Config.Apply(data)
		if type(data) ~= "table" or (data.Flags ~= nil and type(data.Flags) ~= "table") then return false end
		for flag, v in pairs(data.Flags or {}) do
			local el = Lib.Options[flag]
			if el and el.Deserialize then
				local ok, err = pcall(el.Deserialize, el, v)
				if not ok then Lib:Log("Warning", "config: failed to load " .. flag .. ": " .. tostring(err)) end
			end
		end
		if type(data.Theme) == "table" then pcall(Lib.ThemeModule.Import, data.Theme) end
		return true
	end

	--- Saves the current state as `name`. Returns success, message.
	function Lib:SaveConfig(name)
		name = sanitize(name)
		if name == "" then return false, "invalid name" end
		if not fs.ok() then return false, "file system unavailable" end
		fs.ensure()
		local ok, err = pcall(function()
			writefile(folder() .. "/" .. name .. ".json", HttpService:JSONEncode(Config.Serialize()))
		end)
		return ok, ok and ("saved " .. name) or tostring(err)
	end

	--- Loads config `name`. Returns success, message.
	function Lib:LoadConfig(name)
		name = sanitize(name)
		if name == "" then return false, "invalid name" end
		if not fs.ok() then return false, "file system unavailable" end
		local ok, data = pcall(function()
			return HttpService:JSONDecode(readfile(folder() .. "/" .. name .. ".json"))
		end)
		if not ok then return false, "could not read " .. name end
		if not Config.Apply(data) then return false, "invalid config " .. name end
		Lib.CurrentConfig = name
		return true, "loaded " .. name
	end

	--- Deletes config `name`.
	function Lib:DeleteConfig(name)
		name = sanitize(name)
		if name == "" then return false, "invalid name" end
		local ok = pcall(function() delfile(folder() .. "/" .. name .. ".json") end)
		return ok, ok and ("deleted " .. name) or "could not delete"
	end

	--- Lists saved config names.
	function Lib:ListConfigs()
		local out = {}
		pcall(function()
			fs.ensure()
			for _, path in ipairs(listfiles(folder())) do
				local n = tostring(path):gsub("\\", "/"):match("([^/]+)%.json$")
				if n then table.insert(out, n) end
			end
		end)
		table.sort(out)
		return out
	end

	--- Marks `name` as the autoload config (or clears it with nil).
	function Lib:SetAutoload(name)
		if name ~= nil then
			name = sanitize(name)
			if name == "" then return false, "invalid name" end
		end
		if not fs.ok() then return false, "file system unavailable" end
		local ok, err = pcall(function()
			fs.ensure()
			if name then writefile(Lib.Folder .. "/autoload.txt", name)
			elseif isfile and isfile(Lib.Folder .. "/autoload.txt") then delfile(Lib.Folder .. "/autoload.txt") end
		end)
		return ok, ok and (name and ("autoload " .. name) or "autoload cleared") or tostring(err)
	end

	function Lib:GetAutoload()
		local ok, n = pcall(function()
			return isfile(Lib.Folder .. "/autoload.txt") and readfile(Lib.Folder .. "/autoload.txt") or nil
		end)
		return ok and n ~= "" and n or nil
	end

	--- Loads the autoload config if one is set. Call after building your UI.
	function Lib:LoadAutoloadConfig()
		local n = self:GetAutoload()
		if n then
			local ok, msg = self:LoadConfig(n)
			self:Notify(ok and ("autoloaded " .. n) or msg, 3, ok and "Success" or "Warning")
		end
	end

	return Config
end

end
__factories["Components/Base"] = function()

--[[ latte.lol · Base
	Container: anything elements can be added to (sections, tabbox tabs, settings popups).
	Element:   shared behaviour of every control — Set/Get/SetVisible/SetDisabled/
	           SetText/OnChanged/Destroy, flag registration, tooltips, inline addons. ]]
return function(Lib)
	local Utility, Create = Lib.Utility, Lib.Utility.Create
	local Signal = Lib.Signal

	---------------------------------------------------------------- Container
	local Container = {}
	Container.__index = Container

	function Container.new(holder, window)
		return setmetatable({ Holder = holder, Window = window, Elements = {}, _order = 0 }, Container)
	end

	function Container:_next()
		self._order += 1
		return self._order
	end

	--- Normalizes (flag, opts) | (opts) call styles.
	function Container.Args(a, b)
		if type(a) == "table" then return a.Flag, a end
		return a, b or {}
	end

	Lib.Container = Container

	---------------------------------------------------------------- Element
	local Element = {}
	Element.__index = Element
	Lib.Element = Element

	--- Builds a class that inherits Element.
	function Element.Extend(kind)
		local class = setmetatable({}, { __index = Element })
		class.__index = class
		class.Kind = kind
		return class
	end

	--- Creates the element root frame. frameProps overrides (used for inline addons).
	function Element.new(class, container, flag, opts, frameProps)
		opts = opts or {}
		local self = setmetatable({
			Type = class.Kind, Flag = flag, Options = opts, Container = container,
			Window = container and container.Window, Callback = opts.Callback,
			Changed = Signal.new(), Disabled = false, Visible = true,
			Risky = opts.Risky == true, Maid = Utility.Maid.new(), IgnoreConfig = opts.IgnoreConfig,
		}, class)
		local props = {
			Name = class.Kind, BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, opts.Height or 16),
			LayoutOrder = container and container:_next() or 0,
			Parent = container and container.Holder,
		}
		for k, v in pairs(frameProps or {}) do props[k] = v end
		self.Root = Create("Frame", props)
		self.Maid:Give(self.Root)
		if flag then
			if Lib.Options[flag] then Lib:Log("Warning", "duplicate flag '" .. flag .. "' overwritten") end
			Lib.Options[flag] = self
		end
		if container then table.insert(container.Elements, self) end
		-- DependsOn = "flag" | element | { Flag = "flag", Value = expected, Mode = "Hide" | "Disable" }
		if opts.DependsOn ~= nil then
			local d = opts.DependsOn
			task.defer(function()
				if self.Destroyed then return end
				if type(d) == "table" and not d.Root then
					local expected = d.Value
					if expected == nil then expected = d[2] end
					self:DependsOn(d.Flag or d[1], expected, d.Mode or d[3])
				else
					self:DependsOn(d)
				end
			end)
		end
		return self
	end

	--- Writes the value, updates flags, and (unless silent) fires callback + Changed once.
	function Element:_commit(value, silent)
		self.Value = value
		if self.Flag then Lib.Flags[self.Flag] = value end
		if not silent then
			Utility.SafeCall(self.Callback, value)
			self.Changed:Fire(value)
		end
	end

	--- Sets the value. Subclasses implement :_set(value, silent).
	function Element:Set(value, silent)
		if self._set then self:_set(value, silent) end
		return self
	end

	--- Returns the current value.
	function Element:Get()
		return self.Value
	end

	--- Connects to value changes. Returns the connection.
	function Element:OnChanged(fn)
		return self.Changed:Connect(fn)
	end

	--- Shows / hides the element (layout collapses).
	function Element:SetVisible(v)
		self.Visible = v and true or false
		self.Root.Visible = self.Visible and not self._depHidden
		return self
	end

	--- Disables input and dims the element.
	function Element:SetDisabled(v)
		self.Disabled = v and true or false
		self:_refreshText()
		if self._onDisabled then self:_onDisabled(self.Disabled) end
		for _, child in ipairs(self.Children or {}) do
			if child.SetDisabled then child:SetDisabled(self.Disabled) end
		end
		return self
	end

	--- Changes the label text.
	function Element:SetText(text)
		self.Text = tostring(text)
		if self.Label then self.Label.Text = self:_displayText() end
		return self
	end

	--- Changes the tooltip text.
	function Element:SetTooltip(text)
		self.TooltipText = text
		if not self._tip and self.Root then self._tip = Lib.Tooltip.Attach(self.Root, function() return self.TooltipText end) end
		if self.Label then self.Label.Text = self:_displayText() end
		return self
	end

	function Element:_displayText()
		local t = self.Text or ""
		if self.TooltipText and self.TooltipText ~= "" and self.Label and self.Label.RichText then
			return t .. ' <font transparency="0.55">(?)</font>'
		end
		return t
	end

	--- Text colour token for the main label.
	function Element:_textToken()
		if self.Disabled then return "DimText" end
		if self.Risky then return "Risky" end
		if self._dim then return "DimText" end
		return "Text"
	end

	function Element:_refreshText()
		if self.Label then
			local token = self:_textToken()
			Lib:ThemedTween(self.Label, { TextColor3 = token })
		end
	end

	--- Builds the standard label for a row. Returns the TextLabel.
	function Element:_makeLabel(props)
		local base = {
			Text = "", RichText = true, Size = UDim2.new(1, 0, 0, 16), Parent = self.Root,
		}
		for k, v in pairs(props or {}) do base[k] = v end
		self.Label = Utility.Text(base)
		self.Text = self.Options.Text or self.Flag or ""
		if self.Options.Tooltip then self:SetTooltip(self.Options.Tooltip) end
		self.Label.Text = self:_displayText()
		self:_refreshText()
		return self.Label
	end

	--- Creates the right-aligned inline addon strip (keybinds, colour pickers, settings cogs).
	function Element:_makeAddons(height)
		self.Addons = Create("Frame", {
			Name = "Addons", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(0, height or 16),
			AutomaticSize = Enum.AutomaticSize.X, ZIndex = 3, Parent = self.Root,
		})
		local list = Utility.List(self.Addons, 4, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		self._addonOrder = 0
		self.Addons:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if self._layoutLabel then self:_layoutLabel() end
		end)
		return self.Addons
	end

	function Element:_addonProps()
		if not self.Addons then self:_makeAddons() end
		self._addonOrder += 1
		return {
			Parent = self.Addons, LayoutOrder = self._addonOrder,
			Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X,
		}
	end

	--- Destroys the element and unregisters its flag.
	function Element:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		self.Visible = false
		if self.Flag and Lib.Options[self.Flag] == self then
			Lib.Options[self.Flag] = nil
			Lib.Toggles[self.Flag] = nil
			Lib.Flags[self.Flag] = nil
		end
		if self.Container then
			local i = table.find(self.Container.Elements, self)
			if i then table.remove(self.Container.Elements, i) end
		end
		for _, child in ipairs(table.clone(self.Children or {})) do child:Destroy() end
		if self._destroy then self:_destroy() end
		self.Changed:Destroy()
		self.Maid:Clean()
	end

	--- Default serializer (plain values).
	function Element:Serialize()
		return { Type = self.Type, Value = self.Value }
	end

	function Element:Deserialize(data)
		if type(data) == "table" and data.Value ~= nil then self:Set(data.Value) end
	end

	--- Registers a child element (addons) so it is destroyed with its parent.
	function Element:_adopt(child)
		self.Children = self.Children or {}
		table.insert(self.Children, child)
		child.Parent = self
		return child
	end

	--- Hover helper: tweens `gui` colour between two tokens.
	function Element.Hover(gui, prop, idle, hover, target)
		target = target or gui
		target.MouseEnter:Connect(function() Lib:ThemedTween(gui, { [prop] = hover }) end)
		target.MouseLeave:Connect(function() Lib:ThemedTween(gui, { [prop] = idle }) end)
	end

	---------------------------------------------------------------- Dependencies
	local function depValue(source)
		if source.GetState and source.StateChanged then return source:GetState() end
		if source.Get then return source:Get() end
		return source.Value
	end

	local function depPass(dep)
		local value, want = depValue(dep.Source), dep.Expected
		if type(want) == "function" then
			local ok, res = pcall(want, value)
			return ok and res and true or false
		end
		if want == nil then
			if type(value) == "table" then return next(value) ~= nil end
			return value ~= nil and value ~= false and value ~= ""
		end
		if type(value) == "table" then return value[want] == true or table.find(value, want) ~= nil end
		return value == want
	end

	--- Ties `target` (an element or a section) to another control.
	--- source:   a flag name or a control (toggle, dropdown, slider, keybind, ...)
	--- expected: nil = "source is on / not empty", a value = "source equals it" (or contains it,
	---           for multi dropdowns), or function(value) -> boolean
	--- mode:     "Hide" (default) collapses the target, "Disable" greys it out instead
	--- Several rules on one target must all pass.
	function Lib.Depend(target, source, expected, mode)
		if type(source) == "string" then
			local found = Lib.Options[source]
			if not found then Lib:Log("Warning", "DependsOn: unknown flag '" .. source .. "'") return target end
			source = found
		end
		if type(source) ~= "table" then return target end
		target._deps = target._deps or {}
		table.insert(target._deps, { Source = source, Expected = expected, Mode = mode == "Disable" and "Disable" or "Hide" })
		local function refresh()
			if target.Destroyed then return end
			local hide, disable = false, false
			for _, d in ipairs(target._deps) do
				if not depPass(d) then
					if d.Mode == "Disable" then disable = true else hide = true end
				end
			end
			if (target._depHidden or false) ~= hide then
				target._depHidden = hide
				target.Root.Visible = target.Visible ~= false and not hide
			end
			if (target._depDisabled or false) ~= disable then
				target._depDisabled = disable
				target:SetDisabled(disable)
			end
		end
		target.RefreshDependencies = refresh
		local conn
		if source.GetState and source.StateChanged then conn = source.StateChanged:Connect(refresh)
		elseif source.OnChanged then conn = source:OnChanged(refresh) end
		if conn and target.Maid then target.Maid:Give(conn) end
		refresh()
		return target
	end

	--- Shows this control only while another one passes:
	---   slider:DependsOn("esp_enabled")                 visible while the toggle is on
	---   slider:DependsOn("mode", "custom")              visible while the dropdown says "custom"
	---   slider:DependsOn("fov", function(v) return v > 90 end)
	---   slider:DependsOn("esp_enabled", nil, "Disable") greyed out instead of hidden
	function Element:DependsOn(source, expected, mode)
		return Lib.Depend(self, source, expected, mode)
	end

	return Element
end

end
__factories["Components/Popup"] = function()

--[[ latte.lol · Popup, ContextMenu, Tooltip
	Popup is the shared floating-panel primitive used by dropdowns, colour pickers,
	settings cogs and context menus. It clamps to the screen, flips upward when there
	is no room below, follows its anchor while scrolling/dragging, animates open, and
	stacks (a popup opened from inside another popup closes with its parent). ]]
return function(Lib)
	local UserInputService = game:GetService("UserInputService")
	local Utility, Create = Lib.Utility, Lib.Utility.Create
	local Tween = Lib.Tween

	---------------------------------------------------------------- Popup
	local Popup = {}
	Popup.__index = Popup
	Popup.Stack = {}

	--- Creates a (hidden) popup. opts: Width, Height (fixed, optional), Padding.
	function Popup.new(opts)
		opts = opts or {}
		local self = setmetatable({ Width = opts.Width or 200, FixedHeight = opts.Height, IsOpen = false, Closed = Lib.Signal.new(), _conns = {} }, Popup)
		self.Frame = Create("Frame", {
			Name = "Popup", Visible = false, Active = true, ClipsDescendants = true,
			Size = UDim2.fromOffset(self.Width, 0), ZIndex = 1, Parent = Lib.PopupGui,
		})
		Lib:Themed(self.Frame, { BackgroundColor3 = "Background" })
		Utility.Stroke(self.Frame, "Border")
		local inner = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = self.Frame })
		Utility.Stroke(inner, "Outline")
		local accent = Create("Frame", { Size = UDim2.new(1, 0, 0, 1), ZIndex = 5, Parent = self.Frame })
		Lib:Themed(accent, { BackgroundColor3 = "Accent" }); Utility.Gradient(accent)
		self.Content = Create("Frame", {
			Name = "Content", BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, self.FixedHeight or 0),
			AutomaticSize = self.FixedHeight and Enum.AutomaticSize.None or Enum.AutomaticSize.Y,
			Parent = self.Frame,
		})
		local pad = opts.Padding == nil and 6 or opts.Padding
		Utility.Padding(self.Content, pad)
		Lib.Maid:Give(self.Frame)
		self.Content:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if self.IsOpen then
				self.Frame.Size = UDim2.fromOffset(self.Width, self.Content.AbsoluteSize.Y)
				self:Reposition()
			end
		end)
		return self
	end

	function Popup:_height()
		return self.FixedHeight or self.Content.AbsoluteSize.Y
	end

	--- Places the popup under its anchor (or at a point), flipping and clamping to screen.
	function Popup:Reposition()
		local screen = Utility.ScreenSize()
		local h, w = self:_height(), self.Width
		local x, y
		if self.Anchor then
			local ap, as = self.Anchor.AbsolutePosition, self.Anchor.AbsoluteSize
			x = self.AlignRight and (ap.X + as.X - w) or ap.X
			y = ap.Y + as.Y + 3
			if y + h > screen.Y - 4 and ap.Y - h - 3 >= 4 then y = ap.Y - h - 3 end
			if self.Side then x, y = ap.X + as.X + 6, ap.Y end
		else
			x, y = self.Point.X, self.Point.Y
			if y + h > screen.Y - 4 then y = y - h end
		end
		x = math.clamp(x, 4, math.max(4, screen.X - w - 4))
		y = math.clamp(y, 4, math.max(4, screen.Y - h - 4))
		self.Frame.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	end

	--- Opens the popup. `target` is a GuiObject anchor or a Vector2 point.
	--- opts: AlignRight, Side (open to the right of the anchor).
	function Popup:Open(target, opts)
		opts = opts or {}
		if self.IsOpen then self:Reposition() return end
		if typeof(target) == "Vector2" then self.Anchor, self.Point = nil, target else self.Anchor = target end
		self.AlignRight, self.Side = opts.AlignRight, opts.Side
		-- parent popup = the open popup that contains our anchor
		self.ParentPopup = nil
		for i = #Popup.Stack, 1, -1 do
			local p = Popup.Stack[i]
			if self.Anchor and self.Anchor:IsDescendantOf(p.Frame) then self.ParentPopup = p break end
		end
		if not self.ParentPopup then
			-- a root popup closes every other root popup
			for i = #Popup.Stack, 1, -1 do Popup.Stack[i]:Close() end
		end
		self.IsOpen = true
		table.insert(Popup.Stack, self)
		self.Frame.ZIndex = #Popup.Stack
		self.Frame.Visible = true
		self.Frame.Size = UDim2.fromOffset(self.Width, 0)
		self:Reposition()
		Tween(self.Frame, { Size = UDim2.fromOffset(self.Width, self:_height()) })
		if self.Anchor then
			table.insert(self._conns, self.Anchor:GetPropertyChangedSignal("AbsolutePosition"):Connect(function() self:Reposition() end))
			table.insert(self._conns, self.Anchor:GetPropertyChangedSignal("Visible"):Connect(function()
				if not self.Anchor.Visible then self:Close() end
			end))
		end
	end

	--- Closes this popup and every popup opened from inside it.
	function Popup:Close()
		if not self.IsOpen then return end
		local idx = table.find(Popup.Stack, self)
		if idx then
			for i = #Popup.Stack, idx + 1, -1 do Popup.Stack[i]:Close() end
			table.remove(Popup.Stack, table.find(Popup.Stack, self))
		end
		self.IsOpen = false
		for _, c in ipairs(self._conns) do c:Disconnect() end
		table.clear(self._conns)
		local t = Tween(self.Frame, { Size = UDim2.fromOffset(self.Width, 0) }, 0.7)
		local token = {}
		self._closeToken = token
		local function hide() if self._closeToken == token and not self.IsOpen then self.Frame.Visible = false end end
		if t then t.Completed:Connect(hide) else hide() end
		self.Closed:Fire()
	end

	--- Changes the fixed content height (dropdowns resize as their rows change).
	function Popup:SetHeight(h)
		self.FixedHeight = h
		self.Content.Size = UDim2.new(1, 0, 0, h)
		if self.IsOpen then
			Tween(self.Frame, { Size = UDim2.fromOffset(self.Width, h) })
			self:Reposition()
		end
	end

	function Popup:Toggle(target, opts)
		if self.IsOpen then self:Close() else self:Open(target, opts) end
	end

	function Popup:Destroy()
		if self.Destroyed then return end
		self.Destroyed = true
		self:Close()
		self.Frame:Destroy()
		self.Closed:Destroy()
	end

	--- Closes every open popup.
	function Popup.CloseAll()
		for i = #Popup.Stack, 1, -1 do Popup.Stack[i]:Close() end
	end

	--- True if the point is over any open popup.
	function Popup.IsOverAny(pos)
		for _, p in ipairs(Popup.Stack) do if Utility.IsInside(p.Frame, pos) then return true end end
		return false
	end

	-- Outside click / Escape handling (one global listener).
	Lib.Maid:Give(UserInputService.InputBegan:Connect(function(input)
		if #Popup.Stack == 0 then return end
		if input.KeyCode == Enum.KeyCode.Escape then
			Popup.Stack[#Popup.Stack]:Close()
			return
		end
		if not (Utility.IsClick(input) or input.UserInputType == Enum.UserInputType.MouseButton2) then return end
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		for i = #Popup.Stack, 1, -1 do
			local p = Popup.Stack[i]
			if not p then break end
			if Utility.IsInside(p.Frame, pos) or (p.Anchor and Utility.IsInside(p.Anchor, pos)) then break end
			p:Close()
		end
	end))

	Lib.Popup = Popup

	---------------------------------------------------------------- Context menu
	local ContextMenu = {}
	local menu

	--- Shows a context menu. items = { { Text = "", Checked = bool?, Callback = fn } }.
	--- `target` may be an anchor GuiObject or a Vector2 (defaults to the mouse).
	function ContextMenu.Show(items, target, width)
		if menu then menu:Destroy() end
		menu = Popup.new({ Width = width or 110, Padding = 3 })
		Utility.List(menu.Content, 0)
		for i, item in ipairs(items) do
			local b = Create("TextButton", {
				Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = i, Parent = menu.Content,
			})
			local label = Utility.Text({ Text = item.Text, Size = UDim2.new(1, -8, 1, 0), Position = UDim2.fromOffset(6, 0), Parent = b },
				item.Checked and "Accent" or "Text")
			b.MouseEnter:Connect(function() Tween(label, { Position = UDim2.fromOffset(9, 0) }) end)
			b.MouseLeave:Connect(function() Tween(label, { Position = UDim2.fromOffset(6, 0) }) end)
			b.Activated:Connect(function()
				menu:Close()
				Utility.SafeCall(item.Callback)
			end)
		end
		menu:Open(target or Utility.MousePos())
		return menu
	end
	Lib.ContextMenu = ContextMenu

	---------------------------------------------------------------- Tooltip
	local Tooltip = {}
	local tipFrame = Create("Frame", {
		Name = "Tooltip", Visible = false, AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0), ZIndex = 10, Parent = Lib.TooltipGui,
	})
	Lib:Themed(tipFrame, { BackgroundColor3 = "Background" })
	Utility.Stroke(tipFrame, "Outline")
	Utility.Padding(tipFrame, 4, 6, 4, 6)
	local tipLine = Create("Frame", { Size = UDim2.new(0, 1, 1, 8), Position = UDim2.fromOffset(-6, -4), Parent = tipFrame })
	Lib:Themed(tipLine, { BackgroundColor3 = "Accent" })
	local tipText = Utility.Text({
		AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), TextWrapped = false,
		TextTruncate = Enum.TextTruncate.None, RichText = true, Parent = tipFrame,
	})
	Create("UISizeConstraint", { MaxSize = Vector2.new(320, 400), Parent = tipFrame })

	local token, hovering = nil, nil

	local function place()
		local m = Utility.MousePos()
		local screen, size = Utility.ScreenSize(), tipFrame.AbsoluteSize
		local x, y = m.X + 14, m.Y + 16
		if x + size.X > screen.X - 4 then x = m.X - size.X - 8 end
		if y + size.Y > screen.Y - 4 then y = m.Y - size.Y - 8 end
		tipFrame.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	end

	--- Attaches a tooltip to `gui`. `text` may be a string or a function returning one.
	function Tooltip.Attach(gui, text)
		local t = {}
		t.Text = text
		gui.MouseEnter:Connect(function()
			hovering = t
			local my = {}
			token = my
			task.delay(Lib.TooltipDelay or 0.35, function()
				if token ~= my or hovering ~= t then return end
				local str = type(t.Text) == "function" and t.Text() or t.Text
				if not str or str == "" then return end
				tipText.Text = str
				tipFrame.Visible = true
				place()
			end)
		end)
		gui.MouseMoved:Connect(function() if tipFrame.Visible and hovering == t then place() end end)
		gui.MouseLeave:Connect(function()
			if hovering == t then hovering, token = nil, nil tipFrame.Visible = false end
		end)
		return t
	end

	function Tooltip.Hide() hovering, token = nil, nil tipFrame.Visible = false end
	Lib.Tooltip = Tooltip

	return Popup
end

end
__factories["Components/Toggle"] = function()

--[[ latte.lol · Toggle
	Checkbox row with optional tooltip "(?)" hint, risky colour, disabled state and
	inline addons (keybinds, colour pickers, settings cog) on the right. ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Toggle = Element.Extend("Toggle")

	--- Section:AddToggle(flag, { Text, Default, Tooltip, Risky, Disabled, Callback })
	function Container:AddToggle(a, b)
		local flag, opts = Container.Args(a, b)
		local self = Element.new(Toggle, self, flag, opts)
		if flag then Lib.Toggles[flag] = self end

			self.Box = Create("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(0, 2), Parent = self.Root })
		Lib:Themed(self.Box, { BackgroundColor3 = "Element" })
		self.BoxStroke = Utility.Stroke(self.Box, "Border")
		self.Fill = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = self.Box })
		Lib:Themed(self.Fill, { BackgroundColor3 = "Accent" })
		Create("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)),
			Parent = self.Fill,
		})
		self:_makeLabel({ Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -18, 1, 0) })
		self._layoutLabel = function()
			local w = self.Addons and self.Addons.AbsoluteSize.X or 0
				self.Label.Size = UDim2.new(1, -(18 + w + (w > 0 and 6 or 0)), 1, 0)
		end

		local hit = Create("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = self.Root })
		hit.MouseEnter:Connect(function()
			if not self.Disabled then Lib:ThemedTween(self.BoxStroke, { Color = "Accent" }) end
		end)
		hit.MouseLeave:Connect(function() Lib:ThemedTween(self.BoxStroke, { Color = "Border" }) end)
		hit.Activated:Connect(function()
			if self.Disabled then return end
			self:Set(not self.Value)
		end)

		self.Value = nil
		self:_set(opts.Default == true, true)
		self:_commit(self.Value, true)
		if opts.Disabled then self:SetDisabled(true) end
		return self
	end

	function Toggle:_textToken()
		if self.Disabled then return "DimText" end
		if self.Risky then return "Risky" end
		return self.Value and "Text" or "DimText"
	end

	function Toggle:_set(v, silent)
		v = v and true or false
		if self.Value == v then return end
		Lib.Tween(self.Fill, { BackgroundTransparency = v and 0 or 1 })
		self:_commit(v, silent)
		self:_refreshText()
	end

	return Toggle
end

end
__factories["Components/Button"] = function()

--[[ latte.lol · Button
	Large / Medium / Small buttons, side-by-side sub-buttons in one row, and an
	optional double-click-to-confirm mode for destructive actions. ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Button = Element.Extend("Button")
	local heights = { Large = 20, Medium = 18, Small = 16 }

	local function makeFace(row, opts, owner)
		local b = Create("TextButton", { Size = UDim2.fromScale(1, 1), Parent = row })
		Lib:Themed(b, { BackgroundColor3 = "Element" })
		local stroke = Utility.Stroke(b, "Border")
		Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(215, 215, 215)), Parent = b })
		local label = Utility.Text({
			Text = opts.Text or "Button", TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1), Parent = b,
		})
		local face = { Button = b, Label = label, Stroke = stroke, Text = opts.Text or "Button", Callback = opts.Callback, DoubleClick = opts.DoubleClick, Owner = owner }
		if opts.Tooltip then Lib.Tooltip.Attach(b, opts.Tooltip) end
		b.MouseEnter:Connect(function()
			if owner.Disabled then return end
			Lib:ThemedTween(b, { BackgroundColor3 = "ElementHover" })
			Lib:ThemedTween(stroke, { Color = "Accent" })
		end)
		b.MouseLeave:Connect(function()
			Lib:ThemedTween(b, { BackgroundColor3 = "Element" })
			Lib:ThemedTween(stroke, { Color = "Border" })
		end)
		local armed = false
		b.MouseButton1Down:Connect(function()
			if owner.Disabled then return end
			Lib:ThemedTween(label, { TextColor3 = "Accent" }, 0.5)
		end)
		b.MouseButton1Up:Connect(function() Lib:ThemedTween(label, { TextColor3 = owner.Risky and "Risky" or "Text" }) end)
		b.Activated:Connect(function()
			if owner.Disabled then return end
			if face.DoubleClick and not armed then
				armed = true
				label.Text = "are you sure?"
				Lib:Themed(label, { TextColor3 = "Risky" })
				task.delay(2, function()
					if armed then armed = false label.Text = face.Text Lib:Themed(label, { TextColor3 = "Text" }) end
				end)
				return
			end
			if armed then armed = false label.Text = face.Text Lib:Themed(label, { TextColor3 = "Text" }) end
			Utility.SafeCall(face.Callback)
			owner.Changed:Fire()
		end)
		if owner.Risky then Lib:Themed(label, { TextColor3 = "Risky" }) end
		return face
	end

	local function layout(self)
		local n = #self.Faces
			local gap = 6
			local totalGap = gap * (n - 1)
		for i, f in ipairs(self.Faces) do
				local widthOffset = -totalGap / n
				local xOffset = (i - 1) * (gap + widthOffset)
				f.Button.Size = UDim2.new(1 / n, math.floor(widthOffset + 0.5), 1, 0)
				f.Button.Position = UDim2.new((i - 1) / n, math.floor(xOffset + 0.5), 0, 0)
		end
	end

	--- Section:AddButton({ Text, Callback, Size = "Large"|"Medium"|"Small", DoubleClick, Tooltip, Risky })
	--- Also accepts AddButton(text, callback).
	function Container:AddButton(a, b)
		local opts = type(a) == "table" and a or { Text = a, Callback = b }
		local self = Element.new(Button, self, nil, { Height = heights[opts.Size or "Large"] or 20, Risky = opts.Risky, Tooltip = opts.Tooltip, DependsOn = opts.DependsOn, Keywords = opts.Keywords })
		self.Faces = {}
		table.insert(self.Faces, makeFace(self.Root, opts, self))
		self.Label = self.Faces[1].Label
		self.Text = opts.Text
		layout(self)
		return self
	end

	--- Adds a side-by-side sub-button in the same row. Returns the parent button for chaining.
	function Button:AddButton(a, b)
		local opts = type(a) == "table" and a or { Text = a, Callback = b }
		table.insert(self.Faces, makeFace(self.Root, opts, self))
		layout(self)
		return self
	end

	function Button:SetText(text)
		self.Faces[1].Text = tostring(text)
		self.Faces[1].Label.Text = self.Faces[1].Text
		return self
	end

	function Button:_refreshText()
		for _, f in ipairs(self.Faces or {}) do
			Lib:ThemedTween(f.Label, { TextColor3 = self.Disabled and "DimText" or (self.Risky and "Risky" or "Text") })
		end
	end

	--- Programmatically presses the first button.
	function Button:Set()
		if self.Disabled then return self end
		Utility.SafeCall(self.Faces[1].Callback)
		self.Changed:Fire()
		return self
	end
	function Button:Get() return nil end
	function Button:Serialize() return nil end

	return Button
end

end
__factories["Components/Slider"] = function()

--[[ latte.lol · Slider
	Integer / float / decimal sliders with prefix, suffix, custom formatting
	(e.g. string-mapped values like "inf") and range mode with two handles.
	Click-drag, mouse-wheel fine adjust, double-click or right-click to type a value. ]]
return function(Lib)
	local UserInputService = game:GetService("UserInputService")
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Slider = Element.Extend("Slider")

	--- Section:AddSlider(flag, { Text, Min, Max, Default, Rounding, Increment, Prefix, Suffix,
	---   Format = function(value) -> string?, Range = bool, Compact = bool, Tooltip, Callback })
	--- Range sliders use Default = { min, max } and their value is { Min = n, Max = n }.
	function Container:AddSlider(a, b)
		local flag, opts = Container.Args(a, b)
			opts.Height = opts.Compact and 14 or 28
		local self = Element.new(Slider, self, flag, opts)
		self.Min, self.Max = opts.Min or 0, opts.Max or 100
		self.Rounding = opts.Rounding or 0
		self.Increment = opts.Increment
		self.Prefix, self.Suffix = opts.Prefix or "", opts.Suffix or ""
		self.Format = opts.Format
		self.IsRange = opts.Range == true

			local top = opts.Compact and 0 or 18
		if not opts.Compact then
				self:_makeLabel({ Size = UDim2.new(1, -72, 0, 14) })
		end
		self.ValueLabel = Utility.Text({
			Text = "", TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 120, 0, 14), ZIndex = 3,
			Parent = self.Root,
		}, "Text")
			self.Bar = Create("Frame", { Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, opts.Compact and 14 or 10), Parent = self.Root })
		Lib:Themed(self.Bar, { BackgroundColor3 = "Element" })
		self.BarStroke = Utility.Stroke(self.Bar, "Border")
		self.Fill = Create("Frame", { Size = UDim2.fromScale(0, 1), Parent = self.Bar })
		Lib:Themed(self.Fill, { BackgroundColor3 = "Accent" })
		Utility.Gradient(self.Fill)
		if opts.Compact then
			self.ValueLabel.Parent = self.Bar
			self.ValueLabel.AnchorPoint = Vector2.new(0.5, 0)
			self.ValueLabel.Position = UDim2.fromScale(0.5, 0)
			self.ValueLabel.Size = UDim2.fromScale(1, 1)
			self.ValueLabel.TextXAlignment = Enum.TextXAlignment.Center
			self.ValueLabel.TextSize = Lib.Theme.TextSize
		end

		-- inline value editor (double/right click)
		self.Input = Create("TextBox", {
			Visible = false, Size = UDim2.fromScale(1, 1), ZIndex = 5, ClearTextOnFocus = false,
			TextSize = Lib.Theme.TextSize, Parent = self.Bar,
		})
		Lib:Themed(self.Input, { BackgroundColor3 = "Element", TextColor3 = "Text", FontFace = "FontFace" })

		local hit = Create("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 1, 4), Position = UDim2.fromOffset(0, -2), ZIndex = 4, Parent = self.Bar })
		self.Hit = hit
		local hovering, lastClick = false, 0
		hit.MouseEnter:Connect(function()
			hovering = true
			Lib.Input.Sink("slider-hover", true)
			if not self.Disabled then Lib:ThemedTween(self.BarStroke, { Color = "Accent" }) end
		end)
		hit.MouseLeave:Connect(function()
			hovering = false
			Lib.Input.Sink("slider-hover", false)
			Lib:ThemedTween(self.BarStroke, { Color = "Border" })
		end)

		local function valueAt(x)
			local p = math.clamp((x - self.Bar.AbsolutePosition.X) / math.max(1, self.Bar.AbsoluteSize.X), 0, 1)
			return self.Min + (self.Max - self.Min) * p
		end

		hit.InputBegan:Connect(function(input)
			if self.Disabled then return end
			if input.UserInputType == Enum.UserInputType.MouseButton2 then self:_edit() return end
			if not Utility.IsClick(input) then return end
			local now = os.clock()
			if now - lastClick < 0.3 then lastClick = 0 self:_edit() return end
			lastClick = now
			local handle
			if self.IsRange then
				local v = valueAt(input.Position.X)
				handle = math.abs(v - self.Value.Min) <= math.abs(v - self.Value.Max) and "Min" or "Max"
				if self.Value.Min == self.Value.Max then handle = v < self.Value.Min and "Min" or "Max" end
			end
			local function apply(x)
				local v = valueAt(x)
				if self.IsRange then
					local nv = { Min = self.Value.Min, Max = self.Value.Max }
					nv[handle] = v
					if nv.Min > nv.Max then
						nv.Min, nv.Max = nv.Max, nv.Min
						handle = handle == "Min" and "Max" or "Min"
					end
					self:Set(nv)
				else
					self:Set(v)
				end
			end
			apply(input.Position.X)
			Lib.Input.BeginDrag(input, function(move) apply(move.Position.X) end, nil, "slider")
		end)

		-- mouse wheel fine adjust (one step per notch; hold Shift for 10 steps)
		Lib.Maid:Give(UserInputService.InputChanged:Connect(function(input)
			if not hovering or self.Disabled or input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
			local step = self:_step() * (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 10 or 1)
			local dir = input.Position.Z > 0 and 1 or -1
			if self.IsRange then
				self:Set({ Min = self.Value.Min, Max = self.Value.Max + dir * step })
			else
				self:Set(self.Value + dir * step)
			end
		end))

		self.Input.FocusLost:Connect(function()
			self.Input.Visible = false
			local text = self.Input.Text
			if self.IsRange then
				local lo, hi = text:match("([%-%d%.]+)%s*[%-,%s]%s*([%-%d%.]+)")
				if lo and hi then self:Set({ Min = tonumber(lo), Max = tonumber(hi) }) end
			else
				local n = tonumber((text:gsub("[^%-%d%.]", "")))
				if n then self:Set(n) end
			end
		end)

		local default = opts.Default
		if self.IsRange then
			default = type(default) == "table" and { Min = default.Min or default[1] or self.Min, Max = default.Max or default[2] or self.Max } or { Min = self.Min, Max = self.Max }
		else
			default = default or self.Min
		end
		self:_set(default, true, true)
		self:_commit(self.Value, true)
		return self
	end

	function Slider:_step()
		return self.Increment or (10 ^ -self.Rounding)
	end

	function Slider:_clean(v)
		v = math.clamp(tonumber(v) or self.Min, self.Min, self.Max)
		if self.Increment then v = self.Min + math.floor((v - self.Min) / self.Increment + 0.5) * self.Increment end
		return math.clamp(Utility.Round(v, self.Rounding), self.Min, self.Max)
	end

	--- Formats a single number using Format / prefix / suffix.
	function Slider:FormatValue(v)
		if self.Format then
			local ok, out = pcall(self.Format, v)
			if ok and out ~= nil then return tostring(out) end
		end
		return self.Prefix .. Utility.FormatNumber(v, self.Rounding) .. self.Suffix
	end

	function Slider:_render(instant)
		local a, b
		local span = math.max(1e-9, self.Max - self.Min)
		if self.IsRange then
			a, b = (self.Value.Min - self.Min) / span, (self.Value.Max - self.Min) / span
			self.ValueLabel.Text = self:FormatValue(self.Value.Min) .. " - " .. self:FormatValue(self.Value.Max)
		else
			a, b = 0, (self.Value - self.Min) / span
			self.ValueLabel.Text = self:FormatValue(self.Value)
		end
		local goal = { Position = UDim2.fromScale(a, 0), Size = UDim2.fromScale(b - a, 1) }
		if instant then self.Fill.Position, self.Fill.Size = goal.Position, goal.Size else Lib.Tween(self.Fill, goal, 0.5) end
	end

	function Slider:_set(v, silent, instant)
		if self.IsRange then
			if type(v) ~= "table" then return end
			local lo, hi = self:_clean(v.Min or v[1]), self:_clean(v.Max or v[2])
			if lo > hi then lo, hi = hi, lo end
			if self.Value and self.Value.Min == lo and self.Value.Max == hi then return end
			self:_commit({ Min = lo, Max = hi }, silent)
		else
			v = self:_clean(v)
			if self.Value == v then return end
			self:_commit(v, silent)
		end
		self:_render(instant)
	end

	--- Opens the inline value editor.
	function Slider:_edit()
		self.Input.Visible = true
		self.Input.Text = self.IsRange and (self.Value.Min .. " - " .. self.Value.Max) or tostring(self.Value)
		self.Input:CaptureFocus()
	end

	--- Changes bounds at runtime.
	function Slider:SetMinMax(min, max)
		self.Min, self.Max = min, max
		local v = self.Value
		self.Value = nil
		self:_set(v, true)
		return self
	end

	function Slider:_onDisabled(d)
		Lib:ThemedTween(self.Fill, { BackgroundColor3 = d and "DimText" or "Accent" })
	end

	function Slider:Serialize()
		if self.IsRange then return { Type = "Slider", Min = self.Value.Min, Max = self.Value.Max } end
		return { Type = "Slider", Value = self.Value }
	end

	function Slider:Deserialize(d)
		if self.IsRange and d.Min then self:Set({ Min = d.Min, Max = d.Max }) elseif d.Value then self:Set(d.Value) end
	end

	return Slider
end

end
__factories["Components/Dropdown"] = function()

--[[ latte.lol · Dropdown
	Single / multi select, searchable, virtualized scroll list with max visible rows,
	optional "none", dynamic values, flips upward when there is no room below. ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Dropdown = Element.Extend("Dropdown")
		local ROW = 20

	--- Section:AddDropdown(flag, { Text, Values, Default, Multi, Searchable, AllowNull,
	---   MaxVisible = 8, Placeholder, Tooltip, Callback })
	--- Single value: string | nil. Multi value: { [value] = true }.
	function Container:AddDropdown(a, b)
		local flag, opts = Container.Args(a, b)
		local hasLabel = opts.Text ~= nil and opts.Text ~= ""
			opts.Height = hasLabel and 38 or 20
		local self = Element.new(Dropdown, self, flag, opts)
		self.Values = table.clone(opts.Values or {})
		self.Multi = opts.Multi == true
		self.AllowNull = opts.AllowNull == true or self.Multi
		self.MaxVisible = opts.MaxVisible or 8
		self.Searchable = opts.Searchable == true
		self.Placeholder = opts.Placeholder or "--"
		self.Filter = ""

		if hasLabel then self:_makeLabel({ Size = UDim2.new(1, 0, 0, 14) }) end
			self.Box = Create("TextButton", { Position = UDim2.fromOffset(0, hasLabel and 18 or 0), Size = UDim2.new(1, 0, 0, 20), Parent = self.Root })
		Lib:Themed(self.Box, { BackgroundColor3 = "Element" })
		self.BoxStroke = Utility.Stroke(self.Box, "Border")
		self.Display = Utility.Text({ Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -24, 1, 0), Parent = self.Box }, "Text")
		self.Arrow = Utility.Text({
			Text = "+", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -1, 0, 0), Size = UDim2.fromOffset(18, 20), Parent = self.Box,
		}, "DimText")
		Element.Hover(self.BoxStroke, "Color", "Border", "Accent", self.Box)

		-- popup
		self.Popup = Lib.Popup.new({ Padding = 2 })
		local content = self.Popup.Content
		if self.Searchable then
			self.Search = Create("TextBox", {
					Size = UDim2.new(1, 0, 0, 20), PlaceholderText = "search...", ClearTextOnFocus = false,
					TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
					TextSize = Lib.Theme.TextSize, Parent = content,
			})
			Lib:Themed(self.Search, { BackgroundColor3 = "Element", TextColor3 = "Text", PlaceholderColor3 = "DimText", FontFace = "FontFace" })
			Utility.Padding(self.Search, 0, 4, 0, 6)
			Utility.Stroke(self.Search, "Border")
			local debounce
			self.Search:GetPropertyChangedSignal("Text"):Connect(function()
				local my = {}
				debounce = my
				task.delay(0.08, function()
					if debounce ~= my then return end
					self.Filter = self.Search.Text:lower()
					self:Refresh()
				end)
			end)
		end
		self.List = Create("ScrollingFrame", {
				Position = UDim2.fromOffset(0, self.Searchable and 23 or 0), Size = UDim2.new(1, 0, 0, ROW),
			BackgroundTransparency = 1, ScrollBarThickness = 2, CanvasSize = UDim2.new(),
			ScrollingDirection = Enum.ScrollingDirection.Y, Parent = content,
		})
		Lib:Themed(self.List, { ScrollBarImageColor3 = "Accent" })
		self.Rows = {}
		for i = 1, self.MaxVisible + 1 do
			local row = Create("TextButton", { Size = UDim2.new(1, -4, 0, ROW), BackgroundTransparency = 1, Visible = false, Parent = self.List })
			local label = Utility.Text({ Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -10, 1, 0), Parent = row }, "Text")
			local r = { Button = row, Label = label }
			row.MouseEnter:Connect(function() Lib.Tween(label, { Position = UDim2.fromOffset(9, 0) }) end)
			row.MouseLeave:Connect(function() Lib.Tween(label, { Position = UDim2.fromOffset(6, 0) }) end)
			row.Activated:Connect(function() if r.Value ~= nil then self:_pick(r.Value) end end)
			self.Rows[i] = r
		end
		self.List:GetPropertyChangedSignal("CanvasPosition"):Connect(function() self:_renderRows() end)
		self.Popup.Closed:Connect(function()
			Lib:ThemedTween(self.Arrow, { TextColor3 = "DimText" })
			self.Arrow.Text = "+"
		end)

		self.Box.Activated:Connect(function()
			if self.Disabled then return end
			self.Popup.Width = math.max(80, self.Box.AbsoluteSize.X)
			if self.Popup.IsOpen then self.Popup:Close() return end
			self:Refresh()
			self.Popup:Open(self.Box)
			self.Arrow.Text = "-"
			Lib:ThemedTween(self.Arrow, { TextColor3 = "Accent" })
			if self.Search then self.Search:CaptureFocus() end
		end)

		local default = opts.Default
		if self.Multi then
			local set = {}
			if type(default) == "table" then
				for k, v in pairs(default) do
					if type(k) == "number" then set[v] = true elseif v then set[k] = true end
				end
			elseif default ~= nil then set[default] = true end
			self.Value = set
		else
			if type(default) == "number" then default = self.Values[default] end
			if default == nil and not self.AllowNull then default = self.Values[1] end
			self.Value = default
		end
		self:_commit(self.Value, true)
		self:_display()
		return self
	end

	function Dropdown:_filtered()
		if self.Filter == "" then return self.Values end
		local out = {}
		for _, v in ipairs(self.Values) do
			if tostring(v):lower():find(self.Filter, 1, true) then table.insert(out, v) end
		end
		return out
	end

	function Dropdown:_isSelected(v)
		if self.Multi then return self.Value[v] == true end
		return self.Value == v
	end

	function Dropdown:_renderRows()
		local list = self._visible or {}
		local first = math.floor(self.List.CanvasPosition.Y / ROW)
		for i, r in ipairs(self.Rows) do
			local idx = first + i
			local v = list[idx]
			r.Value = v
			if v ~= nil then
				r.Button.Visible = true
				r.Button.Position = UDim2.fromOffset(0, (idx - 1) * ROW)
				r.Label.Text = tostring(v)
				Lib:Themed(r.Label, { TextColor3 = self:_isSelected(v) and "Accent" or "Text" })
			else
				r.Button.Visible = false
			end
		end
	end

	--- Rebuilds the visible list (call after mutating .Values directly).
	function Dropdown:Refresh()
		self._visible = self:_filtered()
		local n = #self._visible
		local shown = math.clamp(n, 1, self.MaxVisible)
		self.List.Size = UDim2.new(1, 0, 0, shown * ROW)
		self.List.CanvasSize = UDim2.fromOffset(0, n * ROW)
		self:_renderRows()
		self:_display()
		return self
	end

	function Dropdown:_display()
		local text
		if self.Multi then
			local parts = {}
			for _, v in ipairs(self.Values) do if self.Value[v] then table.insert(parts, tostring(v)) end end
			text = #parts > 0 and table.concat(parts, ", ") or nil
		else
			text = self.Value ~= nil and tostring(self.Value) or nil
		end
		self.Display.Text = text or self.Placeholder
		Lib:Themed(self.Display, { TextColor3 = text and "Text" or "DimText" })
	end

	function Dropdown:_pick(v)
		if self.Multi then
			local nv = table.clone(self.Value)
			nv[v] = (not nv[v]) or nil
			self:Set(nv)
		else
			if self.Value == v then
				if self.AllowNull then self:Set(nil) end
			else
				self:Set(v)
			end
			self.Popup:Close()
		end
		self:_renderRows()
	end

	function Dropdown:_set(v, silent)
		if self.Multi then
			local set = {}
			if type(v) == "table" then
				for k, x in pairs(v) do
					if type(k) == "number" then set[x] = true elseif x then set[k] = true end
				end
			end
			if Utility.ShallowEqual(set, self.Value) then return end
			self:_commit(set, silent)
		else
			if v ~= nil and not table.find(self.Values, v) then return end
			if v == nil and not self.AllowNull then return end
			if self.Value == v then return end
			self:_commit(v, silent)
		end
		self:_display()
		if self.Popup.IsOpen then self:_renderRows() end
	end

	--- Replaces all values. Keeps the selection when still valid.
	function Dropdown:SetValues(values)
		self.Values = table.clone(values or {})
		if self.Multi then
			local keep = {}
			for k in pairs(self.Value) do if table.find(self.Values, k) then keep[k] = true end end
			if not Utility.ShallowEqual(keep, self.Value) then self:_commit(keep) end
		elseif self.Value ~= nil and not table.find(self.Values, self.Value) then
			self:_commit(if self.AllowNull then nil else self.Values[1])
		end
		return self:Refresh()
	end

	--- Appends a value.
	function Dropdown:AddValue(v)
		if not table.find(self.Values, v) then table.insert(self.Values, v) end
		return self:Refresh()
	end

	--- Removes a value (deselecting it if needed).
	function Dropdown:RemoveValue(v)
		local i = table.find(self.Values, v)
		if i then table.remove(self.Values, i) end
		return self:SetValues(self.Values)
	end

	function Dropdown:_onDisabled(d)
		if d then self.Popup:Close() end
		Lib:Themed(self.Display, { TextColor3 = d and "DimText" or "Text" })
	end

	function Dropdown:_destroy() self.Popup:Destroy() end

	function Dropdown:Serialize()
		if self.Multi then
			local arr = {}
			for k in pairs(self.Value) do table.insert(arr, k) end
			return { Type = "Dropdown", Multi = true, Value = arr }
		end
		return { Type = "Dropdown", Value = self.Value }
	end

	function Dropdown:Deserialize(d)
		if self.Multi then self:Set(d.Value or {}) else
			if d.Value == nil and self.AllowNull then self:Set(nil) elseif d.Value ~= nil then self:Set(d.Value) end
		end
	end

	return Dropdown
end

end
__factories["Components/Textbox"] = function()

--[[ latte.lol · Textbox
	Text input with placeholder, numeric-only mode, finished-only callbacks and a clear button. ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Textbox = Element.Extend("Textbox")

	--- Section:AddInput(flag, { Text, Default, Placeholder, Numeric, Finished, ClearButton,
	---   MaxLength, Tooltip, Callback })
	function Container:AddInput(a, b)
		local flag, opts = Container.Args(a, b)
		local hasLabel = opts.Text ~= nil and opts.Text ~= ""
			opts.Height = hasLabel and 38 or 20
		local self = Element.new(Textbox, self, flag, opts)
		self.Numeric, self.Finished = opts.Numeric == true, opts.Finished == true
		if hasLabel then self:_makeLabel({ Size = UDim2.new(1, 0, 0, 14) }) end
			local frame = Create("Frame", { Position = UDim2.fromOffset(0, hasLabel and 18 or 0), Size = UDim2.new(1, 0, 0, 20), Parent = self.Root })
		Lib:Themed(frame, { BackgroundColor3 = "Element" })
		local stroke = Utility.Stroke(frame, "Border")
		local clear = opts.ClearButton ~= false
		self.Box = Create("TextBox", {
				Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, clear and -24 or -12, 1, 0), BackgroundTransparency = 1,
			PlaceholderText = opts.Placeholder or "...", ClearTextOnFocus = false, TextSize = Lib.Theme.TextSize,
				TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd, ClipsDescendants = true,
			Parent = frame,
		})
		Lib:Themed(self.Box, { TextColor3 = "Text", PlaceholderColor3 = "DimText", FontFace = "FontFace" })
		if clear then
			local x = Create("TextButton", {
					Text = "x", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -1, 0, 0), Size = UDim2.fromOffset(18, 20),
					BackgroundTransparency = 1, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center,
					TextSize = Lib.Theme.TextSize, Parent = frame,
			})
			Lib:Themed(x, { TextColor3 = "DimText", FontFace = "FontFace" })
			Element.Hover(x, "TextColor3", "DimText", "Accent")
			x.Activated:Connect(function() if not self.Disabled then self.Box.Text = "" self:Set("") end end)
		end
		self.Box.Focused:Connect(function() Lib:ThemedTween(stroke, { Color = "Accent" }) end)
		local maxLen = opts.MaxLength
		self.Box:GetPropertyChangedSignal("Text"):Connect(function()
			local t = self.Box.Text
			if self.Numeric then
				local clean = t:gsub("[^%-%d%.]", "")
				if clean ~= t then self.Box.Text = clean return end
			end
			if maxLen and #t > maxLen then self.Box.Text = t:sub(1, maxLen) return end
			if not self.Finished then self:Set(t) end
		end)
		self.Box.FocusLost:Connect(function(enter)
			Lib:ThemedTween(stroke, { Color = "Border" })
			if self.Finished and enter then self:Set(self.Box.Text) end
			if self.Finished and not enter then self.Box.Text = self.Value or "" end
		end)
		self.Value = ""
		self:_set(tostring(opts.Default or ""), true)
		return self
	end

	function Textbox:_set(v, silent)
		v = tostring(v or "")
		if self.Numeric and v ~= "" and v ~= "-" and not tonumber(v) then return end
		if self.Box.Text ~= v then self.Box.Text = v end
		if self.Value == v then return end
		self:_commit(v, silent)
	end

	--- Returns the value as a number for numeric inputs.
	function Textbox:GetNumber() return tonumber(self.Value) end

	function Textbox:_onDisabled(d) self.Box.TextEditable = not d end

	return Textbox
end

end
__factories["Components/Label"] = function()

--[[ latte.lol · Label, Paragraph, Divider, Spacer
	Labels support rich text, wrapping, and inline addons (colour pickers / keybinds). ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Label = Element.Extend("Label")

	--- Section:AddLabel(text | { Text, Wrap, Dim, Tooltip })
	function Container:AddLabel(a, wrap)
		local opts = type(a) == "table" and a or { Text = a, Wrap = wrap }
		local self = Element.new(Label, self, nil, opts, opts.Wrap and { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0) } or nil)
		self._dim = opts.Dim
		self:_makeLabel({
			Size = UDim2.new(1, 0, 0, opts.Wrap and 0 or 16), TextWrapped = opts.Wrap == true,
			AutomaticSize = opts.Wrap and Enum.AutomaticSize.Y or Enum.AutomaticSize.None,
			TextTruncate = opts.Wrap and Enum.TextTruncate.None or Enum.TextTruncate.AtEnd,
			LineHeight = 1.05,
		})
		self._layoutLabel = function()
			local w = self.Addons and self.Addons.AbsoluteSize.X or 0
			self.Label.Size = UDim2.new(1, -(w + (w > 0 and 6 or 0)), 0, opts.Wrap and 0 or 16)
		end
		return self
	end

	--- Section:AddParagraph(text) — wrapped multi-line text; "\n" breaks lines.
	function Container:AddParagraph(text)
		return self:AddLabel({ Text = text, Wrap = true, Dim = false })
	end

	function Label:Get() return self.Text end
	function Label:_set(v) self:SetText(v) end
	function Label:Serialize() return nil end

	--- Section:AddDivider([text])
	function Container:AddDivider(text)
		local d = Element.new(Element.Extend("Divider"), self, nil, { Height = text and 14 or 7 })
		if text then
			local t = Utility.Text({ Text = text, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 14),
				TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = d.Root }, "DimText")
			Utility.Padding(t, 0, 6, 0, 6)
			Lib:Themed(t, { BackgroundColor3 = "SectionBackground" })
			t.BackgroundTransparency = 0
			t.ZIndex = 2
		end
		local line = Create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0, 1), Parent = d.Root })
		Lib:Themed(line, { BackgroundColor3 = "Outline" })
		d.Serialize = function() return nil end
		return d
	end

	--- Section:AddSpacer(pixels)
	function Container:AddSpacer(px)
		local s = Element.new(Element.Extend("Spacer"), self, nil, { Height = px or 6 })
		s.Serialize = function() return nil end
		return s
	end

	return Label
end

end
__factories["Components/Keybind"] = function()

--[[ latte.lol · Keybind
	Key / mouse / gamepad picker rendered as a small pill.
	- click to listen, press any key; Escape cancels, Backspace / Delete clears
	- modifier combos (Ctrl + Shift + E); press and release a modifier alone to bind just it
	- listening times out after Lib.KeybindTimeout seconds
	- Toggle, Hold, Always and Off modes plus "clear bind" in the right-click menu
	- Blacklist = { "W", "A", "S", "D" } rejects keys, AllowMouse = false rejects mouse buttons
	- GetState(), GetDisplay(), state callback, OnClick, automatic Keybind List registration
	Inline on a toggle it drives the toggle. ]]
return function(Lib)
	local UserInputService = game:GetService("UserInputService")
	local Utility, Create, Element, Container, Input = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container, Lib.Input

	local Keybind = Element.Extend("Keybind")
	Keybind.Modes = { "Toggle", "Hold", "Always", "Off" }
	Lib.Keybinds = Lib.Keybinds or {}
	if Lib.KeybindTimeout == nil then Lib.KeybindTimeout = 6 end -- seconds; 0 disables
	if Lib.KeybindStyle == nil then Lib.KeybindStyle = "Pill" end -- "Pill" | "Bracket"

	---------------------------------------------------------------- Modifiers
	local MOD_ORDER = { "Ctrl", "Shift", "Alt" }
	local MOD_OF_KEY = {
		LeftControl = "Ctrl", RightControl = "Ctrl", LeftShift = "Shift", RightShift = "Shift",
		LeftAlt = "Alt", RightAlt = "Alt",
	}
	local MOD_ALIASES = { ctrl = "Ctrl", control = "Ctrl", shift = "Shift", alt = "Alt" }
	local MOD_KEYS = {
		Ctrl = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl },
		Shift = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
		Alt = { Enum.KeyCode.LeftAlt, Enum.KeyCode.RightAlt },
	}

	local function modDown(mod)
		for _, code in ipairs(MOD_KEYS[mod]) do
			if UserInputService:IsKeyDown(code) then return true end
		end
		return false
	end

	local function heldMods()
		local out = {}
		for _, mod in ipairs(MOD_ORDER) do if modDown(mod) then table.insert(out, mod) end end
		return out
	end

	--- Turns any list of modifier names into an ordered, de-duplicated { "Ctrl", "Shift", "Alt" } subset.
	local function normalizeMods(list, key)
		local set = {}
		if type(list) == "string" then list = { list } end
		for _, m in ipairs(type(list) == "table" and list or {}) do
			local name = Input.NormalizeKey(m)
			local mod = MOD_OF_KEY[name] or MOD_ALIASES[name:lower()]
			if mod then set[mod] = true end
		end
		if key == "None" then return {} end
		if key and MOD_OF_KEY[key] then set[MOD_OF_KEY[key]] = nil end -- LCtrl can't need Ctrl
		local out = {}
		for _, mod in ipairs(MOD_ORDER) do if set[mod] then table.insert(out, mod) end end
		return out
	end

	local function sameMods(a, b)
		if #a ~= #b then return false end
		for i = 1, #a do if a[i] ~= b[i] then return false end end
		return true
	end

	--- "Ctrl+Shift+E" -> "E", { "Ctrl", "Shift" }. Plain names and EnumItems pass through.
	local function parseKey(value)
		local name = Input.NormalizeKey(value)
		if #name > 1 and name:find("+", 2, true) then
			local parts = name:split("+")
			local key = parts[#parts]:gsub("^%s+", ""):gsub("%s+$", "")
			table.remove(parts)
			for i, p in ipairs(parts) do parts[i] = p:gsub("^%s+", ""):gsub("%s+$", "") end
			return key, parts
		end
		return name, nil
	end

	---------------------------------------------------------------- Build
	local function build(container, flag, opts, frameProps, parentElement)
		local self = Element.new(Keybind, container, flag, opts, frameProps)
		self.ParentElement = parentElement
		self.State = false
		self.Listening = false
		self.Clicked = Lib.Signal.new()
		self.StateChanged = Lib.Signal.new()
		self.Text = opts.Text or (parentElement and parentElement.Text) or flag or "keybind"
		self.NoUI = opts.NoUI == true -- hide from the keybind list
		self.SyncToggleState = opts.SyncToggleState ~= false
		self.Combos = opts.Combos ~= false
		self.Style = opts.Style or Lib.KeybindStyle
		self.Blacklist = {}
		for _, k in ipairs(opts.Blacklist or {}) do self.Blacklist[Input.NormalizeKey(k)] = true end

		local pill = self.Style ~= "Bracket"
		self.Button = Create("TextButton", {
			Size = UDim2.fromOffset(0, 16), AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = pill and 0 or 1,
			TextYAlignment = Enum.TextYAlignment.Center, TextSize = Lib.Theme.TextSize, ZIndex = 4, Parent = self.Root,
		})
		Lib:Themed(self.Button, { TextColor3 = "DimText", FontFace = "FontFace", BackgroundColor3 = "Element" })
		if pill then
			Utility.Padding(self.Button, 0, 5, 0, 5)
			Utility.Corner(self.Button, 4)
			self.Stroke = Utility.Stroke(self.Button, "Outline")
		end

		self.Maid:Give(self.Button.MouseEnter:Connect(function() self._hover = true; self:_render() end))
		self.Maid:Give(self.Button.MouseLeave:Connect(function() self._hover = false; self:_render() end))
		Lib.Tooltip.Attach(self.Button, function()
			if self.Listening then return "press a key - Esc cancels - Backspace clears" end
			return self.Value.Mode:lower() .. " - click to rebind, right-click for options"
		end)

		self.Maid:Give(self.Button.Activated:Connect(function()
			if self.Disabled or self.Listening then return end
			-- the click that just bound MouseButton1 must not start listening again
			if self._swallowClick then self._swallowClick = false return end
			self:_listen()
		end))
		self.Maid:Give(self.Button.MouseButton2Click:Connect(function()
			if self.Disabled or self.Listening then return end
			local items = {}
			for _, m in ipairs(Keybind.Modes) do
				table.insert(items, { Text = m:lower(), Checked = self.Value.Mode == m, Callback = function() self:SetMode(m) end })
			end
			table.insert(items, { Text = "clear bind", Callback = function() self:Set({ Key = "None", Mode = self.Value.Mode }) end })
			Lib.ContextMenu.Show(items, self.Button, 100)
		end))

		-- global key handling
		self.Maid:Give(UserInputService.InputBegan:Connect(function(input, gp)
			if self.Listening or self.Disabled or Lib.ListeningKeybind then return end
			if UserInputService:GetFocusedTextBox() then return end
			local key = Input.InputToKey(input)
			if not key or key ~= self.Value.Key then return end
			if gp and input.UserInputType == Enum.UserInputType.Keyboard and not opts.AllowGameProcessed then return end
			for _, mod in ipairs(self.Value.Modifiers) do if not modDown(mod) then return end end
			self.Clicked:Fire()
			local mode = self.Value.Mode
			if mode == "Toggle" then self:_setState(not self.State)
			elseif mode == "Hold" then self:_setState(true) end
		end))
		self.Maid:Give(UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 and self._swallowClick then
				task.defer(function() self._swallowClick = false end)
			end
			if self.Value.Mode ~= "Hold" then return end
			if Input.InputToKey(input) == self.Value.Key then self:_setState(false) end
		end))

		local mode = table.find(Keybind.Modes, opts.Mode) and opts.Mode or "Toggle"
		local key, mods = parseKey(opts.Default)
		self.Value = { Key = key, Mode = mode, Modifiers = normalizeMods(opts.Modifiers or mods, key) }
		self:_commit(self.Value, true)
		self:_render()
		if mode == "Always" then self:_setState(true, true) end
		Lib.Keybinds[self] = true
		if Lib.KeybindList then Lib.KeybindList:Refresh() end
		return self
	end

	--- Section:AddKeybind(flag, { Text, Default = Enum.KeyCode.E | "E" | "MouseButton2" | "Ctrl+E",
	---   Modifiers = { "Ctrl" }, Mode, Combos = true, Blacklist = { ... }, AllowMouse = true,
	---   Style = "Pill" | "Bracket", Callback = function(state),
	---   ChangedCallback = function(key, mode, modifiers), NoUI, Tooltip })
	function Container:AddKeybind(a, b)
		local flag, opts = Container.Args(a, b)
		local label = self:AddLabel({ Text = opts.Text or flag, Tooltip = opts.Tooltip })
		local kb = label:AddKeybind(flag, opts)
		kb.Row = label
		return kb
	end

	--- Inline keybind on any element row (toggle, label...).
	function Element:AddKeybind(a, b)
		local flag, opts = Container.Args(a, b)
		local kb = build(self.Container, flag, opts, self:_addonProps(), self)
		if self.Type == "Toggle" then
			-- keep the bind's state in sync when the toggle is clicked manually
			kb.State = self.Value == true
			kb:_render()
			self.Changed:Connect(function(v)
				if kb.SyncToggleState and kb.State ~= v then
					kb.State = v
					kb:_render()
					kb.StateChanged:Fire(v)
					if Lib.KeybindList then Lib.KeybindList:Refresh() end
				end
			end)
		end
		return self:_adopt(kb)
	end

	---------------------------------------------------------------- Display
	--- Returns the readable bind, e.g. "Ctrl + E", "MB2" or "None".
	function Keybind:GetDisplay()
		local v = self.Value
		if v.Key == "None" then return "None" end
		local parts = table.clone(v.Modifiers)
		table.insert(parts, Input.KeyName(v.Key))
		return table.concat(parts, " + ")
	end

	function Keybind:_render()
		if self.Destroyed then return end
		local text, token, stroke, fill
		if self._flash then
			text, token, stroke, fill = "blocked", "Error", "Error", "Element"
		elseif self.Listening then
			local held = self._pending and heldMods() or {}
			text = #held > 0 and (table.concat(held, " + ") .. " + ...") or "..."
			token, stroke, fill = "Accent", "Accent", "ElementHover"
		else
			text = self:GetDisplay()
			if self.Disabled then token = "DimText"
			elseif self.State then token = "Accent"
			else token = self._hover and "Text" or "DimText" end
			stroke, fill = "Outline", (self._hover and not self.Disabled) and "ElementHover" or "Element"
		end
		self.Button.Text = self.Stroke and text or ("[" .. text .. "]")
		Lib:Themed(self.Button, { TextColor3 = token, BackgroundColor3 = fill })
		if self.Stroke then Lib:Themed(self.Stroke, { Color = stroke }) end
	end

	---------------------------------------------------------------- Listening
	function Keybind:_stopListening(keepGlobal)
		for _, c in ipairs(self._listenConns or {}) do c:Disconnect() end
		self._listenConns, self._listenToken, self._pending = nil, nil, nil
		self.Listening = false
		if not keepGlobal and Lib.ListeningKeybind == self then Lib.ListeningKeybind = nil end
		if not self.Destroyed then
			self.Button.TextTransparency = 0
			self:_render()
		end
	end

	function Keybind:_reject()
		self._flash = true
		self:_render()
		task.delay(0.45, function()
			self._flash = nil
			self:_render()
		end)
	end

	function Keybind:_listen()
		if self.Listening or self.Destroyed then return end
		local other = Lib.ListeningKeybind
		if other and other ~= self then other:_stopListening() end
		Lib.Popup.CloseAll()
		self.Listening = true
		Lib.ListeningKeybind = self
		local token = {}
		local conns = {}
		self._listenToken, self._listenConns = token, conns
		self:_render()

		-- key == nil cancels and keeps the old bind
		local function finish(key, mods, viaClick)
			if self._listenToken ~= token then return end
			self:_stopListening(true)
			if viaClick then self._swallowClick = true end
			-- release the global lock one step later so this key press can't trigger any bind
			task.defer(function()
				if Lib.ListeningKeybind == self and not self.Listening then Lib.ListeningKeybind = nil end
				if self.Destroyed or key == nil then return end
				self:Set({ Key = key, Mode = self.Value.Mode, Modifiers = mods or {} })
			end)
		end

		task.defer(function()
			if self._listenToken ~= token then return end
			table.insert(conns, UserInputService.InputBegan:Connect(function(input)
				local code = input.KeyCode
				if code == Enum.KeyCode.Escape then return finish(nil) end
				if code == Enum.KeyCode.Backspace or code == Enum.KeyCode.Delete then return finish("None") end
				local key = Input.InputToKey(input)
				if not key then return end
				local isMouse = key:sub(1, 11) == "MouseButton"
				if self.Blacklist[key] or (isMouse and self.Options.AllowMouse == false) then return self:_reject() end
				if self.Combos and MOD_OF_KEY[key] then
					-- wait: either another key follows (combo) or the modifier is released (bind it alone)
					self._pending = key
					self:_render()
					return
				end
				finish(key, self.Combos and heldMods() or {}, key == "MouseButton1")
			end))
			table.insert(conns, UserInputService.InputEnded:Connect(function(input)
				local key = Input.InputToKey(input)
				if key and key == self._pending then finish(key, {}) end
			end))
			local timeout = tonumber(Lib.KeybindTimeout) or 0
			if timeout > 0 then task.delay(timeout, function() finish(nil) end) end
			-- soft blink while waiting
			task.spawn(function()
				local dim = false
				while self._listenToken == token and not self.Destroyed do
					dim = not dim
					Lib.Tween(self.Button, { TextTransparency = dim and 0.55 or 0 }, 2)
					task.wait(0.4)
				end
			end)
		end)
	end

	---------------------------------------------------------------- State / value
	function Keybind:_setState(s, silent)
		if self.Value.Mode == "Always" then s = true end
		if self.Value.Mode == "Off" then s = false end
		if self.State == s then return end
		self.State = s
		self:_render()
		if not silent then
			Utility.SafeCall(self.Callback, s)
			self.StateChanged:Fire(s)
		end
		local p = self.ParentElement
		if p and p.Type == "Toggle" and self.SyncToggleState and not self.Disabled then p:Set(s) end
		if Lib.KeybindList then Lib.KeybindList:Refresh() end
	end

	--- Accepts "E", Enum.KeyCode.E, "Ctrl+E" or { Key =, Mode =, Modifiers = }.
	function Keybind:_set(v, silent)
		local key, mode, mods
		if type(v) == "table" then
			local parsed
			key, parsed = parseKey(v.Key or v[1])
			mode = v.Mode or v[2] or self.Value.Mode
			mods = v.Modifiers or parsed
			-- a table without modifiers keeps them only while the key stays the same
			if mods == nil then mods = key == self.Value.Key and self.Value.Modifiers or {} end
		else
			key, mods = parseKey(v)
			mode = self.Value.Mode
		end
		if not table.find(Keybind.Modes, mode) then mode = "Toggle" end
		mods = normalizeMods(mods, key)
		if key == self.Value.Key and mode == self.Value.Mode and sameMods(mods, self.Value.Modifiers) then return end
		self:_commit({ Key = key, Mode = mode, Modifiers = mods }, true)
		if not silent then
			Utility.SafeCall(self.Options.ChangedCallback, key, mode, mods)
			self.Changed:Fire(self.Value)
		end
		if mode == "Always" then self:_setState(true) elseif mode == "Off" or key == "None" and mode == "Hold" then self:_setState(false) end
		self:_render()
		if Lib.KeybindList then Lib.KeybindList:Refresh() end
	end

	--- Changes the mode ("Toggle" | "Hold" | "Always" | "Off").
	function Keybind:SetMode(mode)
		return self:Set({ Key = self.Value.Key, Mode = mode, Modifiers = self.Value.Modifiers })
	end

	--- Returns whether the bind is currently active.
	function Keybind:GetState() return self.State end

	--- Connects a handler fired on every key press.
	function Keybind:OnClick(fn) return self.Clicked:Connect(fn) end

	--- Connects a handler fired when the active state changes.
	function Keybind:OnStateChanged(fn) return self.StateChanged:Connect(fn) end

	function Keybind:SetText(t)
		self.Text = t
		if Lib.KeybindList then Lib.KeybindList:Refresh() end
		return self
	end

	function Keybind:_onDisabled(disabled)
		if disabled then
			self:_stopListening()
			self:_setState(false)
		end
		self:_render()
	end

	function Keybind:_destroy()
		self:_stopListening()
		self.Clicked:Destroy()
		self.StateChanged:Destroy()
		Lib.Keybinds[self] = nil
		if Lib.KeybindList then Lib.KeybindList:Refresh() end
	end

	function Keybind:Serialize()
		return { Type = "Keybind", Key = self.Value.Key, Mode = self.Value.Mode, Modifiers = self.Value.Modifiers }
	end
	-- configs saved before modifiers existed have no Modifiers field and load as a plain key
	function Keybind:Deserialize(d) self:Set({ Key = d.Key, Mode = d.Mode, Modifiers = d.Modifiers or {} }) end

	return Keybind
end

end
__factories["Components/ColorPicker"] = function()

--[[ latte.lol · ColorPicker
	Swatch that opens a popup with an HSV square, hue bar, alpha (transparency) bar,
	hex + RGB inputs, copy/paste and a rainbow (chroma) mode. Several pickers can sit
	inline on one row. Value is a Color3; .Transparency holds 0..1. ]]
return function(Lib)
	local RunService = game:GetService("RunService")
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local ColorPicker = Element.Extend("ColorPicker")
	local clipboard -- shared copy/paste buffer: { Color, Transparency }
	local rainbows = {}
	local rainbowConn

	local function hueSequence()
		local kps = {}
		for i = 0, 6 do table.insert(kps, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV((i / 6) % 1, 1, 1))) end
		kps[#kps] = ColorSequenceKeypoint.new(1, Color3.fromHSV(0.999, 1, 1))
		return ColorSequence.new(kps)
	end

	local function updateRainbowLoop()
		if next(rainbows) and not rainbowConn then
			rainbowConn = RunService.Heartbeat:Connect(function()
				local h = (os.clock() * (Lib.RainbowSpeed or 0.2)) % 1
				for picker in pairs(rainbows) do
					picker:_setHSV(h, math.max(picker.S, 0.6), math.max(picker.V, 0.8), picker.Transparency, false, true)
				end
			end)
			Lib.Maid:Give(rainbowConn)
		elseif not next(rainbows) and rainbowConn then
			rainbowConn:Disconnect()
			rainbowConn = nil
		end
	end

	local function smallButton(parent, text, size)
		local b = Create("TextButton", { Size = size, Text = text, TextSize = Lib.Theme.TextSize, Parent = parent })
		Lib:Themed(b, { BackgroundColor3 = "Element", TextColor3 = "Text", FontFace = "FontFace" })
		local st = Utility.Stroke(b, "Border")
		Element.Hover(st, "Color", "Border", "Accent", b)
		return b
	end

	local function build(container, flag, opts, frameProps)
		local self = Element.new(ColorPicker, container, flag, opts, frameProps)
		self.Text = opts.Title or opts.Text or flag or "colour"
		self.Transparency = opts.Transparency or 0
		self.AllowAlpha = opts.Transparency ~= nil or opts.Alpha == true
		self.Rainbow = false
		local def = opts.Default or Color3.new(1, 1, 1)
		self.H, self.S, self.V = def:ToHSV()

			self.Swatch = Create("TextButton", { Size = UDim2.fromOffset(20, 12), Position = UDim2.fromOffset(0, 2), BackgroundColor3 = def, ZIndex = 4, Parent = self.Root })
		self.Root.Size = UDim2.fromOffset(20, 16)
		self.Root.AutomaticSize = Enum.AutomaticSize.None
		local swStroke = Utility.Stroke(self.Swatch, "Border")
		Create("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200)), Parent = self.Swatch })
		Element.Hover(swStroke, "Color", "Border", "Accent", self.Swatch)
		if opts.Tooltip then Lib.Tooltip.Attach(self.Swatch, opts.Tooltip) end

		-- popup
		local P = Lib.Popup.new({ Width = 196, Padding = 6 })
		self.Popup = P
		local c = P.Content
		Utility.List(c, 5)
		Utility.Text({ Text = self.Text, Size = UDim2.new(1, 0, 0, 14), LayoutOrder = 1, Parent = c }, "Text")

		local pickRow = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 150), LayoutOrder = 2, Parent = c })
		local sv = Create("TextButton", { Size = UDim2.new(1, self.AllowAlpha and -36 or -18, 1, 0), Parent = pickRow })
		self.SV = sv
		Utility.Stroke(sv, "Border")
		local white = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = sv })
		Create("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = white })
		local black = Create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 2, Parent = sv })
		Create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = black })
		self.SVCursor = Create("Frame", { Size = UDim2.fromOffset(4, 4), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = sv })
		Create("UIStroke", { Color = Color3.new(0, 0, 0), Parent = self.SVCursor })

		local hue = Create("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, self.AllowAlpha and -18 or 0, 0, 0), Size = UDim2.new(0, 12, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), Parent = pickRow })
		Utility.Stroke(hue, "Border")
		Create("UIGradient", { Rotation = 90, Color = hueSequence(), Parent = hue })
		self.HueCursor = Create("Frame", { Size = UDim2.new(1, 4, 0, 2), Position = UDim2.fromOffset(-2, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = hue })
		Create("UIStroke", { Color = Color3.new(0, 0, 0), Parent = self.HueCursor })

		local alpha
		if self.AllowAlpha then
			alpha = Create("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.new(0, 12, 1, 0), BackgroundColor3 = Color3.new(1, 1, 1), Parent = pickRow })
			Utility.Stroke(alpha, "Border")
			-- checker hint
			for i = 0, 18 do
				Create("Frame", { Size = UDim2.fromOffset(6, 6), Position = UDim2.fromOffset((i % 2) * 6, i * 8), BackgroundColor3 = Color3.fromRGB(190, 190, 190), Parent = alpha })
			end
			alpha.ClipsDescendants = true
			self.AlphaFill = Create("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = alpha })
			Create("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 1), Parent = self.AlphaFill })
			self.AlphaCursor = Create("Frame", { Size = UDim2.new(1, 4, 0, 2), Position = UDim2.fromOffset(-2, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 3, Parent = alpha })
			Create("UIStroke", { Color = Color3.new(0, 0, 0), Parent = self.AlphaCursor })
		end

		-- inputs row
		local inputs = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 3, Parent = c })
		local function field(pos, size, placeholder)
			local f = Create("TextBox", { Position = pos, Size = size, PlaceholderText = placeholder, ClearTextOnFocus = false, TextSize = Lib.Theme.TextSize, Parent = inputs })
			Lib:Themed(f, { BackgroundColor3 = "Element", TextColor3 = "Text", PlaceholderColor3 = "DimText", FontFace = "FontFace" })
			Utility.Stroke(f, "Border")
			return f
		end
		self.HexBox = field(UDim2.fromOffset(0, 0), UDim2.new(0.4, -2, 1, 0), "hex")
		self.RGBBox = field(UDim2.new(0.4, 2, 0, 0), UDim2.new(0.6, -2, 1, 0), "r, g, b")

		local actions = Create("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 18), LayoutOrder = 4, Parent = c })
		local copy = smallButton(actions, "copy", UDim2.new(1 / 3, -3, 1, 0))
		local paste = smallButton(actions, "paste", UDim2.new(1 / 3, -3, 1, 0))
		paste.Position = UDim2.new(1 / 3, 1, 0, 0)
		self.RainbowButton = smallButton(actions, "rainbow", UDim2.new(1 / 3, -2, 1, 0))
		self.RainbowButton.Position = UDim2.new(2 / 3, 2, 0, 0)

		copy.Activated:Connect(function()
			clipboard = { Color = self.Value, Transparency = self.Transparency }
			pcall(function() if setclipboard then setclipboard(Utility.ToHex(self.Value)) end end)
			Lib:Notify("copied #" .. Utility.ToHex(self.Value), 2, "Info")
		end)
		paste.Activated:Connect(function()
			if clipboard then self:SetValue(clipboard.Color, clipboard.Transparency) end
		end)
		self.RainbowButton.Activated:Connect(function() self:SetRainbow(not self.Rainbow) end)

		self.HexBox.FocusLost:Connect(function()
			local col = Utility.FromHex(self.HexBox.Text)
			if col then self:SetValue(col) else self:_renderUI() end
		end)
		self.RGBBox.FocusLost:Connect(function()
			local r, g, b = self.RGBBox.Text:match("(%d+)%D+(%d+)%D+(%d+)")
			if r then self:SetValue(Color3.fromRGB(math.clamp(tonumber(r), 0, 255), math.clamp(tonumber(g), 0, 255), math.clamp(tonumber(b), 0, 255)))
			else self:_renderUI() end
		end)

		-- dragging
		local function bindDrag(gui, fn)
			gui.InputBegan:Connect(function(input)
				if not Utility.IsClick(input) then return end
				if self.Rainbow then self:SetRainbow(false) end
				fn(input.Position)
				Lib.Input.BeginDrag(input, function(m) fn(m.Position) end, nil, "colorpicker")
			end)
		end
		bindDrag(sv, function(pos)
			local x = math.clamp((pos.X - sv.AbsolutePosition.X) / sv.AbsoluteSize.X, 0, 1)
			local y = math.clamp((pos.Y - sv.AbsolutePosition.Y) / sv.AbsoluteSize.Y, 0, 1)
			self:_setHSV(self.H, x, 1 - y, self.Transparency)
		end)
		bindDrag(hue, function(pos)
			local y = math.clamp((pos.Y - hue.AbsolutePosition.Y) / hue.AbsoluteSize.Y, 0, 0.999)
			self:_setHSV(y, self.S, self.V, self.Transparency)
		end)
		if alpha then
			bindDrag(alpha, function(pos)
				local y = math.clamp((pos.Y - alpha.AbsolutePosition.Y) / alpha.AbsoluteSize.Y, 0, 1)
				self:_setHSV(self.H, self.S, self.V, Utility.Round(y, 2))
			end)
		end

		self.Swatch.Activated:Connect(function()
			if self.Disabled then return end
			P:Toggle(self.Swatch, { AlignRight = true })
			self:_renderUI()
		end)
		self.Swatch.MouseButton2Click:Connect(function()
			if self.Disabled then return end
			Lib.ContextMenu.Show({
				{ Text = "copy", Callback = function() clipboard = { Color = self.Value, Transparency = self.Transparency } end },
				{ Text = "paste", Callback = function() if clipboard then self:SetValue(clipboard.Color, clipboard.Transparency) end end },
				{ Text = "rainbow", Checked = self.Rainbow, Callback = function() self:SetRainbow(not self.Rainbow) end },
			}, self.Swatch, 90)
		end)

		self.Value = def
		self:_commit(def, true)
		self:_renderUI()
		if opts.Rainbow then self:SetRainbow(true) end
		return self
	end

	--- Section:AddColorPicker(flag, { Text, Default = Color3, Transparency = 0..1, Rainbow, Callback(color, transparency) })
	function Container:AddColorPicker(a, b)
		local flag, opts = Container.Args(a, b)
		local label = self:AddLabel({ Text = opts.Text or flag, Tooltip = opts.Tooltip })
		local cp = label:AddColorPicker(flag, opts)
		cp.Row = label
		return cp
	end

	--- Inline colour picker on any row. Call repeatedly for several swatches.
	function Element:AddColorPicker(a, b)
		local flag, opts = Container.Args(a, b)
		if not opts.Title and not opts.Text then opts.Title = self.Text end
		local cp = build(self.Container, flag, opts, self:_addonProps())
		return self:_adopt(cp)
	end

	function ColorPicker:_renderUI()
		local col = self.Value
		self.Swatch.BackgroundColor3 = col
		self.Swatch.BackgroundTransparency = self.Transparency * 0.8
		if not self.Popup.IsOpen then return end
		self.SV.BackgroundColor3 = Color3.fromHSV(self.H, 1, 1)
		self.SVCursor.Position = UDim2.fromScale(self.S, 1 - self.V)
		self.HueCursor.Position = UDim2.new(0, -2, self.H, 0)
		if self.AlphaFill then
			self.AlphaFill.BackgroundColor3 = col
			self.AlphaCursor.Position = UDim2.new(0, -2, self.Transparency, 0)
		end
		if not self.HexBox:IsFocused() then self.HexBox.Text = "#" .. Utility.ToHex(col) end
		if not self.RGBBox:IsFocused() then
			self.RGBBox.Text = string.format("%d, %d, %d", math.floor(col.R * 255 + 0.5), math.floor(col.G * 255 + 0.5), math.floor(col.B * 255 + 0.5))
		end
		Lib:Themed(self.RainbowButton, { TextColor3 = self.Rainbow and "Accent" or "Text" })
	end

	function ColorPicker:_setHSV(h, s, v, t, silent, fromRainbow)
		local col = Color3.fromHSV(h, s, v)
		local changed = col ~= self.Value or t ~= self.Transparency
		self.H, self.S, self.V = h, s, v
		self.Transparency = t or self.Transparency
		if changed then
			self.Value = col
			if self.Flag then Lib.Flags[self.Flag] = col end
			if not silent then
				Utility.SafeCall(self.Callback, col, self.Transparency)
				self.Changed:Fire(col, self.Transparency)
			end
		end
		self:_renderUI()
	end

	--- Sets colour (and optionally transparency).
	function ColorPicker:SetValue(color, transparency, silent)
		if typeof(color) ~= "Color3" then return self end
		local h, s, v = color:ToHSV()
		self:_setHSV(h, s, v, transparency or self.Transparency, silent)
		return self
	end

	function ColorPicker:_set(v, silent)
		if typeof(v) == "Color3" then self:SetValue(v, nil, silent)
		elseif type(v) == "table" then self:SetValue(v.Color or v[1], v.Transparency or v[2], silent) end
	end

	--- Enables / disables rainbow (chroma) mode.
	function ColorPicker:SetRainbow(on)
		self.Rainbow = on and true or false
		rainbows[self] = self.Rainbow or nil
		updateRainbowLoop()
		self:_renderUI()
		return self
	end

	function ColorPicker:_onDisabled(d) if d then self.Popup:Close() end end
	function ColorPicker:_destroy()
		rainbows[self] = nil
		updateRainbowLoop()
		self.Popup:Destroy()
	end

	function ColorPicker:Serialize()
		return { Type = "ColorPicker", Color = Utility.ToHex(self.Value), Transparency = self.Transparency, Rainbow = self.Rainbow }
	end

	function ColorPicker:Deserialize(d)
		local col = Utility.FromHex(d.Color or "")
		if col then self:SetValue(col, d.Transparency) end
		self:SetRainbow(d.Rainbow == true)
	end

	return ColorPicker
end

end
__factories["Components/Segmented"] = function()

--[[ latte.lol · Segmented
	Two to five choices side by side; one is always selected. Faster than a dropdown
	when every option fits on one row. ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Segmented = Element.Extend("Segmented")

	--- Section:AddSegmented(flag, { Text, Values = { "head", "torso", "nearest" }, Default, Tooltip, Callback })
	function Container:AddSegmented(a, b)
		local flag, opts = Container.Args(a, b)
		local hasLabel = opts.Text ~= nil and opts.Text ~= ""
		opts.Height = hasLabel and 38 or 20
		local self = Element.new(Segmented, self, flag, opts)
		if hasLabel then self:_makeLabel({ Size = UDim2.new(1, 0, 0, 14) }) end
		self.Frame = Create("Frame", { Position = UDim2.fromOffset(0, hasLabel and 18 or 0), Size = UDim2.new(1, 0, 0, 20), ClipsDescendants = true, Parent = self.Root })
		Lib:Themed(self.Frame, { BackgroundColor3 = "Element" })
		Utility.Stroke(self.Frame, "Border")
		self.Segments = {}
		self.Values = {}
		self:SetValues(opts.Values or {}, true)
		local default = opts.Default
		if default == nil or not table.find(self.Values, default) then default = self.Values[1] end
		self:_set(default, true)
		return self
	end

	--- Replaces the choices. Keeps the selection when it is still one of them.
	function Segmented:SetValues(values, keepValue)
		for _, seg in ipairs(self.Segments) do seg.Button:Destroy() end
		table.clear(self.Segments)
		self.Values = table.clone(values)
		local n = math.max(1, #self.Values)
		for i, value in ipairs(self.Values) do
			local button = Utility.Text({
				Text = tostring(value), TextXAlignment = Enum.TextXAlignment.Center, BackgroundTransparency = 1,
				Position = UDim2.new((i - 1) / n, 0, 0, 0), Size = UDim2.new(1 / n, 0, 1, 0), Parent = self.Frame,
			}, "DimText", "TextButton")
			Lib:Themed(button, { BackgroundColor3 = "ElementHover" })
			if i > 1 then
				local line = Create("Frame", { Size = UDim2.new(0, 1, 1, 0), ZIndex = 2, Parent = button })
				Lib:Themed(line, { BackgroundColor3 = "Outline" })
			end
			local bar = Create("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = button })
			Lib:Themed(bar, { BackgroundColor3 = "Accent" }); Utility.Gradient(bar)
			local seg = { Button = button, Bar = bar, Value = value }
			button.MouseEnter:Connect(function()
				if not self.Disabled and self.Value ~= value then Lib:ThemedTween(button, { TextColor3 = "Text" }) end
			end)
			button.MouseLeave:Connect(function() self:_render() end)
			button.Activated:Connect(function() if not self.Disabled then self:Set(value) end end)
			table.insert(self.Segments, seg)
		end
		if not keepValue then
			if not table.find(self.Values, self.Value) then self:_set(self.Values[1]) else self:_render() end
		end
		return self
	end

	function Segmented:_render()
		for _, seg in ipairs(self.Segments) do
			local on = seg.Value == self.Value
			seg.Button.BackgroundTransparency = on and 0 or 1
			Lib.Tween(seg.Bar, { BackgroundTransparency = on and 0 or 1 })
			Lib:ThemedTween(seg.Button, { TextColor3 = self.Disabled and "DimText" or (on and "Accent" or "DimText") })
		end
	end

	function Segmented:_set(v, silent)
		if v == nil or not table.find(self.Values, v) then return end
		if self.Value == v then return end
		self:_commit(v, silent)
		self:_render()
	end

	function Segmented:_onDisabled() self:_render() end

	return Segmented
end

end
__factories["Components/Stepper"] = function()

--[[ latte.lol · Stepper
	Exact number entry: minus, an editable value, plus. Hold a button to keep stepping. ]]
return function(Lib)
	local Utility, Create, Element, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container

	local Stepper = Element.Extend("Stepper")
	local W, B = 96, 20

	--- Section:AddStepper(flag, { Text, Min, Max, Default, Increment = 1, Rounding, Prefix, Suffix, Tooltip, Callback })
	function Container:AddStepper(a, b)
		local flag, opts = Container.Args(a, b)
		opts.Height = 20
		local self = Element.new(Stepper, self, flag, opts)
		self.Min, self.Max = opts.Min, opts.Max
		self.Increment = math.abs(tonumber(opts.Increment) or 1)
		if self.Increment == 0 then self.Increment = 1 end
		local decimals = tostring(self.Increment):match("%.(%d+)")
		self.Rounding = opts.Rounding or (decimals and #decimals or 0)
		self.Prefix, self.Suffix = opts.Prefix or "", opts.Suffix or ""
		self:_makeLabel({ Size = UDim2.new(1, -(W + 8), 0, 20) })

		local frame = Create("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(W, 20), Parent = self.Root })
		Lib:Themed(frame, { BackgroundColor3 = "Element" })
		local stroke = Utility.Stroke(frame, "Border")

		local function side(text, x, anchor, direction)
			local button = Utility.Text({
				Text = text, TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(anchor, 0),
				Position = UDim2.new(anchor, x, 0, 0), Size = UDim2.fromOffset(B, 20), Parent = frame,
			}, "DimText", "TextButton")
			Element.Hover(button, "TextColor3", "DimText", "Accent")
			local line = Create("Frame", { Position = UDim2.new(1 - anchor, anchor == 0 and -1 or 0, 0, 0), Size = UDim2.new(0, 1, 1, 0), Parent = button })
			Lib:Themed(line, { BackgroundColor3 = "Outline" })
			local token
			local function stop() token = nil end
			button.MouseButton1Down:Connect(function()
				if self.Disabled then return end
				self:Step(direction)
				local mine = {}
				token = mine
				task.delay(0.4, function()
					while token == mine and not self.Destroyed and not self.Disabled do
						self:Step(direction)
						task.wait(0.06)
					end
				end)
			end)
			button.MouseButton1Up:Connect(stop)
			button.MouseLeave:Connect(stop)
			self.Maid:Give(stop)
			return button
		end
		side("-", 0, 0, -1)
		side("+", 0, 1, 1)

		self.Box = Create("TextBox", {
			Position = UDim2.fromOffset(B, 0), Size = UDim2.new(1, -B * 2, 1, 0), BackgroundTransparency = 1,
			ClearTextOnFocus = false, TextSize = Lib.Theme.TextSize, TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center, ClipsDescendants = true, Parent = frame,
		})
		Lib:Themed(self.Box, { TextColor3 = "Text", PlaceholderColor3 = "DimText", FontFace = "FontFace" })
		self.Box.Focused:Connect(function()
			if self.Disabled then self.Box:ReleaseFocus() return end
			Lib:ThemedTween(stroke, { Color = "Accent" })
			self.Box.Text = Utility.FormatNumber(self.Value, self.Rounding)
		end)
		self.Box.FocusLost:Connect(function()
			Lib:ThemedTween(stroke, { Color = "Border" })
			local typed = tonumber((self.Box.Text:gsub("[^%-%d%.]", "")))
			if typed then self:Set(typed) end
			self:_render()
		end)

		local default = tonumber(opts.Default) or self.Min or 0
		self:_commit(self:_clean(default), true)
		self:_render()
		return self
	end

	function Stepper:_clean(v)
		v = tonumber(v) or 0
		local base = self.Min or 0
		v = base + math.floor((v - base) / self.Increment + 0.5) * self.Increment
		if self.Min then v = math.max(self.Min, v) end
		if self.Max then v = math.min(self.Max, v) end
		return Utility.Round(v, self.Rounding)
	end

	function Stepper:_render()
		if not self.Box:IsFocused() then
			self.Box.Text = self.Prefix .. Utility.FormatNumber(self.Value, self.Rounding) .. self.Suffix
		end
	end

	--- Moves the value by `direction` increments (1 or -1).
	function Stepper:Step(direction)
		return self:Set(self.Value + (direction or 1) * self.Increment)
	end

	function Stepper:_set(v, silent)
		if tonumber(v) == nil then return end
		v = self:_clean(v)
		if self.Value == v then return end
		self:_commit(v, silent)
		self:_render()
	end

	--- Changes the allowed range and re-clamps the value.
	function Stepper:SetMinMax(min, max)
		self.Min, self.Max = min, max
		self:_set(self.Value)
		return self
	end

	function Stepper:_onDisabled(d) self.Box.TextEditable = not d end

	return Stepper
end

end
__factories["Components/List"] = function()

-- Fixed-size row pooling; only visible rows are rendered regardless of data size.
return function(Lib)
 local U, C, E, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container
 local List = E.Extend("List")
 local function rowValue(item) if type(item) == "table" then return item.Value ~= nil and item.Value or item.Id or item.Text end; return item end
 local function rowText(item) if type(item) == "table" then return tostring(item.Text or item.Name or item.Value or item.Id or "") end; return tostring(item) end
 --- Adds a searchable, virtualized listbox. Values are strings or {Value, Text, Columns} rows.
 function Container:AddList(a, b)
  local flag, opts = Container.Args(a, b); opts = table.clone(opts)
  local rowHeight, maxRows = math.max(18, opts.RowHeight or 22), math.max(1, opts.MaxVisible or 8)
  local heading = opts.Text and 18 or 0; local searchHeight = opts.Searchable and 24 or 0; local columnHeight = opts.Columns and 22 or 0
  opts.Height = heading + searchHeight + columnHeight + maxRows * rowHeight
  local self = E.new(List, self, flag, opts)
  self.Values = table.clone(opts.Values or {}); self.Multi = opts.Multi == true; self.Filter = ""; self.RowHeight = rowHeight; self.Rows = {}; self.ColumnDefinitions = opts.Columns
  if heading > 0 then self:_makeLabel({ Size = UDim2.new(1, 0, 0, 16) }) end
  if opts.Searchable then
   self.Search = U.Text({ Text = "", PlaceholderText = "search...", Position = UDim2.fromOffset(0, heading), Size = UDim2.new(1, 0, 0, 20), ClearTextOnFocus = false, Parent = self.Root }, "Text", "TextBox")
   Lib:Themed(self.Search, { BackgroundColor3 = "Element", PlaceholderColor3 = "DimText" }); self.Search.BackgroundTransparency = 0; U.Padding(self.Search, 0, 6)
   local revision = 0
   self.Maid:Give(self.Search:GetPropertyChangedSignal("Text"):Connect(function()
    revision += 1; local current = revision
    task.delay(0.08, function() if not self.Destroyed and revision == current then self.Filter = self.Search.Text:lower(); self:Refresh() end end)
   end))
  end
  local top = heading + searchHeight
  local function cells(parent, values, token)
   local labels = {}; local defs = self.ColumnDefinitions or { { Text = "", Width = 1 } }
   local x = 0
   for i, def in ipairs(defs) do
    local width = type(def) == "table" and def.Width or 1 / #defs; width = width or 1 / #defs
    local label = U.Text({ Text = tostring(values[i] or ""), Position = UDim2.new(x, 6, 0, 0), Size = UDim2.new(width, -12, 1, 0), Parent = parent }, token)
    labels[i] = label; x += width
   end
   return labels
  end
  if self.ColumnDefinitions then
   local header = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, columnHeight), Parent = self.Root })
   local texts = {}; for i, def in ipairs(self.ColumnDefinitions) do texts[i] = type(def) == "table" and def.Text or def end; cells(header, texts, "DimText")
  end
  self.List = C("ScrollingFrame", { Position = UDim2.fromOffset(0, top + columnHeight), Size = UDim2.new(1, 0, 0, maxRows * rowHeight), CanvasSize = UDim2.new(), ScrollBarThickness = 2, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = self.Root })
  Lib:Themed(self.List, { BackgroundColor3 = "Element", ScrollBarImageColor3 = "Accent" }); U.Stroke(self.List, "Border")
  for i = 1, maxRows + 1 do
   local button = C("TextButton", { BackgroundTransparency = 1, Visible = false, Size = UDim2.new(1, -3, 0, rowHeight), Parent = self.List })
   local row = { Button = button, Labels = cells(button, {}, "Text") }; row.Custom = C("Frame", { BackgroundTransparency = 1, Visible = opts.RenderRow ~= nil, Size = UDim2.fromScale(1, 1), Parent = button })
   self.Maid:Give(button.Activated:Connect(function()
    if self.Disabled or not row.Item then return end
    local value = rowValue(row.Item)
    if self.Multi then local nextValue = table.clone(self.Value); nextValue[value] = not nextValue[value] or nil; self:Set(nextValue) else self:Set(value) end
   end))
   self.Rows[i] = row
  end
  self.Maid:Give(self.List:GetPropertyChangedSignal("CanvasPosition"):Connect(function() self:_renderRows() end))
  self.Value = self.Multi and {} or nil
  self:_set(opts.Default, true); self:_commit(self.Value, true); self:Refresh()
  return self
 end
 Container.AddListbox = Container.AddList
 function List:_renderRows()
  local first = math.floor(self.List.CanvasPosition.Y / self.RowHeight)
  for i, row in ipairs(self.Rows) do
   local index = first + i; local item = self.Filtered[index]; row.Item = item; row.Button.Visible = item ~= nil
   if item ~= nil then
    row.Button.Position = UDim2.fromOffset(0, (index - 1) * self.RowHeight)
    local value = rowValue(item); local selected = self.Multi and self.Value[value] == true or self.Value == value
    local texts = type(item) == "table" and item.Columns or { rowText(item) }; texts = texts or { rowText(item) }
    for n, label in ipairs(row.Labels) do label.Visible = self.Options.RenderRow == nil; label.Text = tostring(texts[n] or ""); Lib:Themed(label, { TextColor3 = selected and "Accent" or "Text" }) end
    if self.Options.RenderRow then U.SafeCall(self.Options.RenderRow, row.Custom, item, selected, index) end
   end
  end
 end
 --- Refreshes filters and pooled visible rows.
 function List:Refresh()
  self.Filtered = {}
  for _, item in ipairs(self.Values) do
   local searchable = rowText(item)
   if type(item) == "table" and item.Columns then for _, col in ipairs(item.Columns) do searchable ..= " " .. tostring(col) end end
   if searchable:lower():find(self.Filter, 1, true) then table.insert(self.Filtered, item) end
  end
  self.List.CanvasSize = UDim2.fromOffset(0, #self.Filtered * self.RowHeight)
  self.List.CanvasPosition = Vector2.new(0, math.min(self.List.CanvasPosition.Y, math.max(0, #self.Filtered * self.RowHeight - self.List.AbsoluteSize.Y)))
  self:_renderRows(); return self
 end
 function List:_valid(value) for _, item in ipairs(self.Values) do if rowValue(item) == value then return true end end; return false end
 function List:_set(value, silent)
  if self.Multi then
   local selected = {}; for k, v in pairs(type(value) == "table" and value or {}) do local item = type(k) == "number" and v or k; if v and self:_valid(item) then selected[item] = true end end
   if U.ShallowEqual(selected, self.Value) then return end; self:_commit(selected, silent)
  else
   if value ~= nil and not self:_valid(value) then return end; if self.Value == value then return end; self:_commit(value, silent)
  end
  if self.Filtered then self:_renderRows() end
 end
 function List:SetValues(values)
  self.Values = table.clone(values or {})
  if self.Multi then self:_set(self.Value) elseif not self:_valid(self.Value) then self:_set(nil) end
  return self:Refresh()
 end
 function List:AddValue(value) table.insert(self.Values, value); return self:Refresh() end
 function List:RemoveValue(value) for i, item in ipairs(self.Values) do if rowValue(item) == value then table.remove(self.Values, i); break end end; return self:SetValues(self.Values) end
 function List:ScrollToEnd() self.List.CanvasPosition = Vector2.new(0, math.max(0, #self.Filtered * self.RowHeight - self.List.AbsoluteSize.Y)); return self end
 function List:Serialize() if self.Multi then local out = {}; for value in pairs(self.Value) do table.insert(out, value) end; return { Type = "List", Value = out } end; return { Type = "List", Value = self.Value } end
 function List:Deserialize(data) self:Set(data.Value or (self.Multi and {} or nil)) end
 Lib.List = List; return List
end

end
__factories["Components/Image"] = function()

return function(Lib)
 local U, C, E, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container
 local Preview = E.Extend("Image")
 --- Adds an image holder or a ViewportFrame for a cloned model.
 function Container:AddImage(a, b)
  local flag, opts = Container.Args(a, b); opts = table.clone(opts); opts.Height = opts.Height or 150
  local self = E.new(Preview, self, flag, opts)
  self.Viewport = opts.Model ~= nil or opts.Viewport == true
  self.Display = C(self.Viewport and "ViewportFrame" or "ImageLabel", { Size = UDim2.fromScale(1, 1), Parent = self.Root })
  Lib:Themed(self.Display, { BackgroundColor3 = "Element" }); U.Stroke(self.Display, "Border")
  if self.Viewport then
   self.Camera = C("Camera", { Parent = self.Display }); self.Display.CurrentCamera = self.Camera
   self.World = C("WorldModel", { Parent = self.Display })
   self.Display.Ambient = Color3.fromRGB(180, 180, 180); self.Display.LightColor = Color3.new(1, 1, 1); self.Display.LightDirection = Vector3.new(-1, -1, -1)
  else self.Display.ScaleType = opts.ScaleType or Enum.ScaleType.Fit end
  self:_set(opts.Model or opts.Image or opts.Default or "", true)
  if opts.Tooltip then self:SetTooltip(opts.Tooltip) end
  return self
 end
 Container.AddPreview = Container.AddImage
 function Preview:_set(value, silent)
  if self.Viewport then
   if typeof(value) ~= "Instance" or not (value:IsA("Model") or value:IsA("BasePart")) then return end
   local ok, clone = pcall(function() return value:Clone() end); if not ok or not clone then return end
   if self.Model then self.Model:Destroy() end
   clone.Parent = self.World; self.Model = clone
   local cf, size
   if clone:IsA("Model") then cf, size = clone:GetBoundingBox() else cf, size = clone.CFrame, clone.Size end
   local radius = size.Magnitude / 2; local distance = math.max(2, radius / math.tan(math.rad(self.Camera.FieldOfView / 2)) * 1.25)
   self.Camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(distance * 0.35, distance * 0.2, distance), cf.Position)
  else self.Display.Image = tostring(value or "") end
  if self.Value ~= value then self:_commit(value, silent) end
 end
 --- Fetches an avatar headshot without blocking the UI thread.
 function Preview:SetAvatar(userId)
  self._avatarRequest = (self._avatarRequest or 0) + 1; local request = self._avatarRequest
  task.spawn(function()
   local ok, image = pcall(function() return game:GetService("Players"):GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180) end)
   if ok and not self.Destroyed and request == self._avatarRequest and not self.Viewport then self:Set(image) end
  end); return self
 end
 function Preview:Serialize() return nil end
 return Preview
end

end
__factories["Components/Progress"] = function()

return function(Lib)
 local U, C, E, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container
 local Progress = E.Extend("Progress")
 --- Adds a bounded progress display; value defaults to 0..100.
 function Container:AddProgress(a, b)
	  local flag, opts = Container.Args(a, b); opts = table.clone(opts); opts.Height = opts.Text and 38 or 20
  local self = E.new(Progress, self, flag, opts); self.Min, self.Max = opts.Min or 0, opts.Max or 100
  assert(self.Max > self.Min, "progress Max must exceed Min")
	  if opts.Text then self:_makeLabel({ Size = UDim2.new(1, 0, 0, 14) }) end
	  self.Bar = C("Frame", { Position = UDim2.fromOffset(0, opts.Text and 18 or 0), Size = UDim2.new(1, 0, 0, 20), ClipsDescendants = true, Parent = self.Root })
  Lib:Themed(self.Bar, { BackgroundColor3 = "Element" }); U.Stroke(self.Bar, "Border")
  self.Fill = C("Frame", { Size = UDim2.fromScale(0, 1), Parent = self.Bar }); Lib:Themed(self.Fill, { BackgroundColor3 = "Accent" }); U.Gradient(self.Fill)
  self.Display = U.Text({ Text = "", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = self.Bar })
  self:_set(opts.Default or self.Min, true); return self
 end
 Container.AddProgressBar = Container.AddProgress
 function Progress:_set(value, silent)
  value = math.clamp(tonumber(value) or self.Min, self.Min, self.Max); if self.Value == value then return end
  local ratio = (value - self.Min) / (self.Max - self.Min)
  Lib.Tween(self.Fill, { Size = UDim2.fromScale(ratio, 1) })
  local text = U.FormatNumber(ratio * 100, 0) .. "%"
  if self.Options.Format then local ok, output = pcall(self.Options.Format, value, ratio); if ok then text = tostring(output) end end
  self.Display.Text = text; self:_commit(value, silent)
 end
 return Progress
end

end
__factories["Windows/Section"] = function()

-- Section containers and mini-tab groupboxes.
return function(Lib)
 local U, C, Container = Lib.Utility, Lib.Utility.Create, Lib.Container
 local Section = setmetatable({}, { __index = Container }); Section.__index = Section
 local I = Lib.Inset or 0
 local function frame(parent, title, order)
  local root = C("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = parent })
  Lib:Themed(root, { BackgroundColor3 = "SectionBackground", BackgroundTransparency = "SectionTransparency" }); U.Stroke(root, "Outline"); U.Corner(root, 8)
  local bar = C("Frame", { Size = UDim2.new(1, 0, 0, 1), Parent = root }); Lib:Themed(bar, { BackgroundColor3 = "Accent" }); U.Gradient(bar); U.Shade(root, 0.1)
	  local head = U.Text({ Text = title, Size = UDim2.new(1, -20 - I * 2, 0, 25), Position = UDim2.fromOffset(10 + I, 1), Parent = root })
	  local divider = C("Frame", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 1), Parent = root }); Lib:Themed(divider, { BackgroundColor3 = "Outline" })
	  local body = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 27), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = root })
	  U.Padding(body, 10 + I); U.List(body, 8)
  return root, head, body
 end
 --- Creates an auto-sizing section in Left, Right or Full column.
 function Section.new(page, title, side, opts)
  opts = opts or {}; side = side or "Left"
  assert(page.Columns[side], "section side must be Left, Right or Full")
  page._sectionOrder += 1
  local root, head, body = frame(page.Columns[side], tostring(title), page._sectionOrder)
  local self = setmetatable(Container.new(body, page.Window), Section)
  self.Root, self.Header, self.Page, self.Title, self.Maid = root, head, page, title, U.Maid.new()
  self.Maid:Give(root)
  self.Visible, self.Disabled, self.Collapsed = true, false, false
  if opts.Collapsible ~= false then
	   local hit = C("TextButton", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 27), Parent = root })
   hit.Activated:Connect(function() if not self.Disabled then self:SetCollapsed(not self.Collapsed) end end)
  end
  table.insert(page.Sections, self)
  return self
 end
 --- Collapses or restores a section's contents.
 function Section:SetCollapsed(v)
  self.Collapsed = v == true
  self.Holder.Visible = not self.Collapsed
  self.Root.AutomaticSize = self.Collapsed and Enum.AutomaticSize.None or Enum.AutomaticSize.Y
	  self.Root.Size = UDim2.new(1, 0, 0, self.Collapsed and 27 or 0)
  return self
 end
 function Section:SetVisible(v) self.Visible = v == true; self.Root.Visible = self.Visible and not self._depHidden; return self end
 --- Shows (or enables) the whole section only while another control passes. See Element:DependsOn.
 function Section:DependsOn(source, expected, mode) return Lib.Depend(self, source, expected, mode) end
 function Section:SetDisabled(v) self.Disabled = v == true; for _, el in ipairs(self.Elements) do el:SetDisabled(v) end; return self end
 function Section:SetText(t) self.Title = tostring(t); self.Header.Text = self.Title; return self end
 function Section:Get() return self.Title end
 function Section:Set(t) return self:SetText(t) end
 function Section:OnChanged(fn) self.Changed = self.Changed or Lib.Signal.new(); return self.Changed:Connect(fn) end
 function Section:Destroy()
  if self.Destroyed then return end; self.Destroyed = true
  for _, el in ipairs(table.clone(self.Elements)) do el:Destroy() end
  for _, tab in ipairs(table.clone(self.MiniTabs or {})) do tab:Destroy() end
  if self.Changed then self.Changed:Destroy() end
  self.Maid:Clean()
 end
 --- Creates a section with independently selectable mini-tabs.
 function Section.Tabbed(page, title, side)
  local self = Section.new(page, title, side, { Collapsible = false })
  self.MiniTabs = {}; self.Holder:Destroy()
	  self.TabBar = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10 + I, 27), Size = UDim2.new(1, -20 - I * 2, 0, 22), Parent = self.Root })
  U.List(self.TabBar, 6, Enum.FillDirection.Horizontal)
	  self.Pages = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 49), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self.Root })
  function self:AddTab(name)
   local holder = C("Frame", { Visible = false, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self.Pages })
	   U.Padding(holder, 8 + I, 10 + I, 10 + I, 10 + I); U.List(holder, 8)
   local tab = Container.new(holder, self.Window); tab.Root = holder
   tab.Button = U.Text({ Text = tostring(name), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22), Parent = self.TabBar }, "DimText", "TextButton"); U.Padding(tab.Button, 0, 6)
   function tab:Select()
    for _, other in ipairs(self.Owner.MiniTabs) do other.Holder.Visible = other == self; Lib:Themed(other.Button, { TextColor3 = other == self and "Accent" or "DimText" }) end
    self.Owner.ActiveTab = self; return self
   end
   function tab:Destroy()
    if self.Destroyed then return end
    self.Destroyed = true
    for _, el in ipairs(table.clone(self.Elements)) do el:Destroy() end
    local index = table.find(self.Owner.MiniTabs, self)
    if index then table.remove(self.Owner.MiniTabs, index) end
    self.Button:Destroy(); self.Holder:Destroy()
   end
   tab.Owner = self; table.insert(self.MiniTabs, tab); tab.Button.Activated:Connect(function() tab:Select() end)
   if #self.MiniTabs == 1 then tab:Select() end
   return tab
  end
  return self
 end
 Lib.Section = Section
 --- Adds a reusable inline settings popup containing ordinary controls.
 function Lib.Element:AddSettings(opts)
  opts = opts or {}; local popup = Lib.Popup.new({ Width = opts.Width or 220, Padding = 8 })
  U.List(popup.Content, 6)
  local settings = Container.new(popup.Content, self.Window)
  local cog = U.Text({ Text = "⚙", Size = UDim2.fromOffset(16, 16), ZIndex = 4, Parent = self:_makeSettingsAddon() }, "DimText", "TextButton")
  cog.Activated:Connect(function() if not self.Disabled then popup:Toggle(cog, { AlignRight = true }) end end)
  settings.Popup, settings.Root = popup, popup.Frame
  function settings:SetVisible(v) if not v then popup:Close() end; return self end
  function settings:SetDisabled(v) for _, el in ipairs(self.Elements) do el:SetDisabled(v) end; return self end
  function settings:Destroy()
   if self.Destroyed then return end
   self.Destroyed = true
   for _, el in ipairs(table.clone(self.Elements)) do el:Destroy() end
   popup:Destroy(); cog:Destroy()
  end
  self:_adopt(settings); return settings
 end
 function Lib.Element:_makeSettingsAddon() local props = self:_addonProps(); props.Size = UDim2.fromOffset(16, 16); props.AutomaticSize = Enum.AutomaticSize.None; return C("Frame", { BackgroundTransparency = 1, Size = props.Size, Parent = props.Parent, LayoutOrder = props.LayoutOrder }) end
 return Section
end

end
__factories["Windows/Tab"] = function()

-- Tabs share the same page/column machinery at every nesting level.
return function(Lib)
 local U, C = Lib.Utility, Lib.Utility.Create
 local Tab = {}; Tab.__index = Tab
 local function columns(self, parent)
  self.Scroll = C("ScrollingFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 2, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = parent })
  Lib:Themed(self.Scroll, { ScrollBarImageColor3 = "Accent" }); U.Padding(parent, 10 + (Lib.Inset or 0))
  local full = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = self.Scroll }); U.List(full, 10)
  local pair = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 100000, Parent = full })
  self.Columns = { Full = full }
  for i, side in ipairs({ "Left", "Right" }) do
   local col = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.5, -5, 0, 0), Position = UDim2.new((i - 1) * 0.5, (i - 1) * 5, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = pair })
   U.List(col, 10); self.Columns[side] = col
  end
  self.Maid:Give(self.Scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
   local narrow = self.Scroll.AbsoluteSize.X < 430
   self.Columns.Left.Size = UDim2.new(narrow and 1 or 0.5, narrow and 0 or -5, 0, 0)
   self.Columns.Right.Size = self.Columns.Left.Size
   self.Columns.Right.Position = narrow and UDim2.fromOffset(0, self.Columns.Left.AbsoluteSize.Y + 10) or UDim2.new(0.5, 5, 0, 0)
  end))
  self.Maid:Give(self.Columns.Left:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if self.Scroll.AbsoluteSize.X < 430 then self.Columns.Right.Position = UDim2.fromOffset(0, self.Columns.Left.AbsoluteSize.Y + 10) end end))
 end
 --- Constructs a page attached to a window or another page.
 function Tab.new(owner, name, opts)
  opts = opts or {}
  local self = setmetatable({ Owner = owner, Window = owner.Window or owner, Name = tostring(name), Sections = {}, Tabs = {}, _sectionOrder = 0, Maid = U.Maid.new(), Changed = Lib.Signal.new() }, Tab)
  self.Root = C("Frame", { Visible = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = owner.PageHolder }); self.Maid:Give(self.Root)
  local vertical = owner.TabStyle == "Vertical"
	  self.Button = U.Text({ Text = (opts.Icon and tostring(opts.Icon) .. "  " or "") .. self.Name, Size = vertical and UDim2.new(1, 0, 0, 28) or UDim2.fromOffset(0, 28), AutomaticSize = vertical and Enum.AutomaticSize.None or Enum.AutomaticSize.X, Parent = owner.TabBar }, "DimText", "TextButton")
	  U.Padding(self.Button, 0, 10); self.Maid:Give(self.Button)
	  self.Indicator = C("Frame", {
		   Position = vertical and UDim2.fromOffset(-10, 4) or UDim2.new(0, -10, 1, -1),
		   Size = vertical and UDim2.new(0, 2, 1, -8) or UDim2.new(1, 20, 0, 1),
		   BackgroundTransparency = 1, ZIndex = 3, Parent = self.Button,
	  })
	  Lib:Themed(self.Indicator, { BackgroundColor3 = "Accent" }); U.Gradient(self.Indicator, vertical and 90 or 0, true)
  self.Maid:Give(self.Button.Activated:Connect(function() self:Select() end)); columns(self, self.Root)
  table.insert(owner.Tabs, self); if #owner.Tabs == 1 then self:Select() end
  return self
 end
 --- Selects this tab and hides all siblings.
 function Tab:Select()
  if self.Disabled then return self end
  Lib.Popup.CloseAll(); Lib.Tooltip.Hide()
	  for _, tab in ipairs(self.Owner.Tabs) do
	   local active = tab == self
	   tab.Root.Visible = active
	   Lib:ThemedTween(tab.Button, { TextColor3 = active and "Accent" or "DimText" })
	   if tab.Indicator then Lib.Tween(tab.Indicator, { BackgroundTransparency = active and 0 or 1 }) end
	  end
  self.Owner.ActiveTab = self; self.Changed:Fire(self); return self
 end
 function Tab:AddSection(title, side, opts) return Lib.Section.new(self, title, side, opts) end
 function Tab:AddTabbedSection(title, side) return Lib.Section.Tabbed(self, title, side) end
 Tab.AddTabbox = Tab.AddTabbedSection
 --- Adds nested horizontal or vertical subtabs. Create subtabs before adding sections to this parent.
 function Tab:AddSubtab(name, opts)
  opts = opts or {}
  if not self.TabBar then
   assert(#self.Sections == 0, "add sections to subtabs, not their parent")
   self.Scroll:Destroy(); self.TabStyle = opts.Style or "Horizontal"
   local vertical = self.TabStyle == "Vertical"
   self.TabBar = C("Frame", { BackgroundTransparency = 1, Size = vertical and UDim2.new(0, 110, 1, 0) or UDim2.new(1, 0, 0, 26), Parent = self.Root })
   U.List(self.TabBar, 0, vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal)
   self.PageHolder = C("Frame", { BackgroundTransparency = 1, Position = vertical and UDim2.fromOffset(110, 0) or UDim2.fromOffset(0, 26), Size = vertical and UDim2.new(1, -110, 1, 0) or UDim2.new(1, 0, 1, -26), Parent = self.Root })
  end
  return Tab.new(self, name, opts)
 end
 Tab.AddTab = Tab.AddSubtab
 function Tab:SetVisible(v) self.Button.Visible = v == true; if not v then self.Root.Visible = false elseif self.Owner.ActiveTab == self then self.Root.Visible = true end; return self end
 function Tab:SetDisabled(v)
  self.Disabled = v == true
  Lib:Themed(self.Button, { TextColor3 = self.Disabled and "DimText" or (self.Owner.ActiveTab == self and "Accent" or "DimText") })
  for _, section in ipairs(self.Sections) do section:SetDisabled(self.Disabled) end
  return self
 end
 function Tab:SetText(t) self.Name = tostring(t); self.Button.Text = self.Name; return self end
 function Tab:Set(v) if v then self:Select() end; return self end
 function Tab:Get() return self.Owner.ActiveTab == self end
 function Tab:OnChanged(fn) return self.Changed:Connect(fn) end
 function Tab:Destroy()
  if self.Destroyed then return end; self.Destroyed = true
  for _, s in ipairs(table.clone(self.Sections)) do s:Destroy() end; for _, t in ipairs(table.clone(self.Tabs)) do t:Destroy() end
  local i = table.find(self.Owner.Tabs, self); if i then table.remove(self.Owner.Tabs, i) end
  self.Changed:Destroy(); self.Maid:Clean()
 end
 Lib.Tab = Tab; return Tab
end

end
__factories["Windows/Window"] = function()

return function(Lib)
 local U, C, UIS = Lib.Utility, Lib.Utility.Create, game:GetService("UserInputService")
 local Window = {}; Window.__index = Window
	 -- 14x12 pixel cup (interior cols 3..11, exact center col 7 -> symmetric 5px heart)
	 local cup = {
	  "    s   s     ",
	  "     s   s    ",
	  "    s   s     ",
	  "  fffffffff   ",
	  "  cfhhfhhfc   ",
	  "  cfhhhhhfc cc",
	  "  cffhhhffc  c",
	  "  cfffhfffc cc",
	  "  ccccccccc   ",
	  "   ccccccc    ",
	  "    ccccc     ",
	  " aaaaaaaaaaa  ",
	 }
 --- Creates a draggable, resizable menu with title icon and footer.
 function Lib:CreateWindow(opts)
  assert(not self.Unloaded, "library is unloaded"); opts = opts or {}
  local self = setmetatable({ Window = nil, Tabs = {}, Maid = U.Maid.new(), Changed = Lib.Signal.new(), Visible = opts.Visible ~= false, TabStyle = opts.TabStyle or "Horizontal", Keybind = Lib.Input.NormalizeKey(opts.Keybind or Enum.KeyCode.RightShift), Title = opts.Title or "latte.lol" }, Window)
  self.Window = self
  local screen = U.ScreenSize(); local size = opts.Size or UDim2.fromOffset(580, 440)
  local w = math.min(size.X.Offset > 0 and size.X.Offset or 580, screen.X - 12); local h = math.min(size.Y.Offset > 0 and size.Y.Offset or 440, screen.Y - 12)
  self.FullSize = UDim2.fromOffset(math.max(200, w), math.max(180, h))
  self.Root = C("Frame", { Name = U.RandomName(), Active = true, ClipsDescendants = true, Visible = self.Visible, Size = self.FullSize, Position = UDim2.fromOffset(math.max(6, (screen.X - w) / 2), math.max(6, (screen.Y - h) / 2)), Parent = Lib.ScreenGui })
  self.Maid:Give(self.Root); Lib:Themed(self.Root, { BackgroundColor3 = "Background", BackgroundTransparency = "WindowTransparency" }); U.Stroke(self.Root, "Border"); U.Corner(self.Root)
  -- Inner 1px outline ring. A gradient on its stroke carries the outline animation.
  do
   local WHITE = Color3.new(1, 1, 1)
   local ring = C("Frame", { Name = "Outline", BackgroundTransparency = 1, Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), ZIndex = 20, Parent = self.Root }); U.Corner(ring)
   local stroke = U.Stroke(ring, "Outline")
   Lib:Themed(stroke, { Color = function(t) return (t.OutlineAnimation or "None") ~= "None" and WHITE or t.Outline end })
   local gradient = C("UIGradient", { Enabled = false, Parent = stroke })
   self.OutlineStroke, self.OutlineGradient = stroke, gradient
   local mode, accent, outline, shift, gradients, clock = nil, nil, nil, nil, nil, 0
   local function key(at, color) return ColorSequenceKeypoint.new(at, color) end
   self.Maid:Give(game:GetService("RunService").RenderStepped:Connect(function(dt)
    if not self.Root.Visible then return end
    local t = Lib.Theme
    local now = t.OutlineAnimation or "None"
    if now ~= mode or t.Accent ~= accent or t.Outline ~= outline or t.GradientShift ~= shift or t.Gradients ~= gradients then
     mode, accent, outline, shift, gradients = now, t.Accent, t.Outline, t.GradientShift, t.Gradients
     gradient.Enabled = now ~= "None"
     gradient.Offset, gradient.Rotation = Vector2.zero, 0
     if now == "Rotate" then
      gradient.Color = ColorSequence.new({ key(0, accent), key(0.3, U.Accent2(t)), key(0.6, outline), key(1, outline) })
     elseif now == "Sweep" then
      gradient.Rotation = 25
      gradient.Color = ColorSequence.new({ key(0, outline), key(0.38, outline), key(0.5, accent), key(0.62, outline), key(1, outline) })
     end
    end
    if now == "None" then return end
    clock += dt * (tonumber(t.OutlineSpeed) or 0.35)
    if now == "Rotate" then gradient.Rotation = (clock * 360) % 360
    elseif now == "Sweep" then gradient.Offset = Vector2.new((clock % 1) * 1.8 - 0.9, 0)
    elseif now == "Pulse" then gradient.Color = ColorSequence.new(outline:Lerp(accent, 0.5 + 0.5 * math.sin(clock * math.pi * 2)))
    end
   end))
  end
  self.TitleBar = C("Frame", { Active = true, Size = UDim2.new(1, 0, 0, 32), Parent = self.Root }); Lib:Themed(self.TitleBar, { BackgroundColor3 = "Main" }); U.Shade(self.TitleBar, 0.16)
  local topLine = C("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, 1), ZIndex = 2, Parent = self.TitleBar }); Lib:Themed(topLine, { BackgroundColor3 = "Accent" }); U.Gradient(topLine, 0, true)
	  local titleLine = C("Frame", { Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), Parent = self.TitleBar }); Lib:Themed(titleLine, { BackgroundColor3 = "Outline" })
  if opts.Icon ~= false then
	   if type(opts.Icon) == "string" then C("ImageLabel", { BackgroundTransparency = 1, Image = opts.Icon, Position = UDim2.fromOffset(10, 4), Size = UDim2.fromOffset(24, 24), Parent = self.TitleBar })
	   else local icon = U.PixelArt(cup, { s = "DimText", f = "Text", h = "Risky", c = "Accent", a = "DimText" }, 2, self.TitleBar); icon.Position = UDim2.fromOffset(10, 4) end
  end
	  self.TitleLabel = U.Text({ Text = self.Title, Position = UDim2.fromOffset(opts.Icon == false and 10 or 44, 0), Size = UDim2.new(1, opts.Search ~= false and -250 or -110, 1, -1), Parent = self.TitleBar }, "Accent")
	  local titleGrad = U.Gradient(self.TitleLabel)
	  if opts.AnimatedTitle ~= false then
		  local titleClock = 0
		  local baseX = opts.Icon == false and 10 or 44
		  self.Maid:Give(game:GetService("RunService").RenderStepped:Connect(function(dt)
			  if not self.Root.Visible then return end
			  titleClock += dt
			  local t = Lib.Theme
			  local accent = t.Accent
			  local accent2 = U.Accent2(t)
			  local textCol = t.Text
			  titleGrad.Enabled = true
			  titleGrad.Rotation = 15
			  titleGrad.Color = ColorSequence.new({
				  ColorSequenceKeypoint.new(0, accent),
				  ColorSequenceKeypoint.new(0.35, accent2),
				  ColorSequenceKeypoint.new(0.5, textCol),
				  ColorSequenceKeypoint.new(0.65, accent2),
				  ColorSequenceKeypoint.new(1, accent),
			  })
			  local sweep = (titleClock * 0.55) % 2
			  if sweep > 1 then sweep = 2 - sweep end
			  titleGrad.Offset = Vector2.new(sweep * 1.4 - 0.7, 0)
			  self.TitleLabel.Position = UDim2.fromOffset(baseX, math.sin(titleClock * 2.4) * 1.2)
		  end))
	  end
  local function button(text, x, callback)
	   local b = U.Text({ Text = text, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, 0), Size = UDim2.fromOffset(28, 31), TextXAlignment = Enum.TextXAlignment.Center, Parent = self.TitleBar }, "DimText", "TextButton")
   self.Maid:Give(b.Activated:Connect(callback)); Lib.Tooltip.Attach(b, text == "−" and "Minimize" or "Hide menu"); return b
  end
	  button("−", -30, function() self:Minimize(not self.Minimized) end); button("×", -2, function() self:SetVisible(false) end)
  local vertical = self.TabStyle == "Vertical"
	  self.TabBar = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 32), Size = vertical and UDim2.new(0, 110, 1, -54) or UDim2.new(1, 0, 0, 28), ZIndex = 2, Parent = self.Root })
  U.List(self.TabBar, 0, vertical and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal)
	  local tabLine = C("Frame", { Position = vertical and UDim2.fromOffset(110, 32) or UDim2.fromOffset(0, 59), Size = vertical and UDim2.new(0, 1, 1, -54) or UDim2.new(1, 0, 0, 1), ZIndex = 1, Parent = self.Root }); Lib:Themed(tabLine, { BackgroundColor3 = "Outline" })
  self.PageHolder = C("Frame", { ClipsDescendants = true, BackgroundTransparency = 0, Position = vertical and UDim2.fromOffset(111, 32) or UDim2.fromOffset(0, 60), Size = vertical and UDim2.new(1, -111, 1, -54) or UDim2.new(1, 0, 1, -82), Parent = self.Root }); Lib:Themed(self.PageHolder, { BackgroundColor3 = "Main", BackgroundTransparency = "WindowTransparency" })
  -- Customizable page background layer (custom image + procedural pixel pattern)
  self.BackgroundLayer = C("Frame", { Name = "BackgroundLayer", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = self.PageHolder })
  self.BackgroundImage = C("ImageLabel", { Name = "BackgroundImage", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = "", ImageTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 0, Parent = self.BackgroundLayer })
  self.PatternLayer = C("Frame", { Name = "PatternLayer", BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = self.BackgroundLayer })
  local lastPattern, lastPatternW, lastPatternH, lastPatternTrans = nil, 0, 0, -1
  local function applyBackground()
   local t = Lib.Theme
   local img = tostring(t.BackgroundImage or "")
   self.BackgroundImage.Image = img
   self.BackgroundImage.Visible = img ~= ""
   self.BackgroundImage.ImageTransparency = math.clamp(tonumber(t.BackgroundImageTransparency) or 0.82, 0, 1)
   local st = t.BackgroundImageScale or "Crop"
   self.BackgroundImage.ScaleType = Enum.ScaleType[st] or Enum.ScaleType.Crop
   local ts = math.max(16, tonumber(t.BackgroundTileSize) or 128)
   self.BackgroundImage.TileSize = UDim2.fromOffset(ts, ts)
   local pat = t.BackgroundPattern or "None"
   local patTrans = math.clamp(tonumber(t.BackgroundPatternTransparency) or 0.9, 0, 1)
   local pw = math.max(200, math.floor(self.PageHolder.AbsoluteSize.X))
   local ph = math.max(200, math.floor(self.PageHolder.AbsoluteSize.Y))
   if pat ~= lastPattern or math.abs(pw - lastPatternW) > 32 or math.abs(ph - lastPatternH) > 32 then
    lastPattern, lastPatternW, lastPatternH, lastPatternTrans = pat, pw, ph, patTrans
    self.PatternLayer:ClearAllChildren()
    if pat == "Scanlines" then
     for y = 0, ph, 4 do
      local line = C("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, BackgroundTransparency = patTrans, ZIndex = 0, Parent = self.PatternLayer })
      Lib:Themed(line, { BackgroundColor3 = "Outline" })
     end
    elseif pat == "Grid" then
     for x = 0, pw, 20 do
      local line = C("Frame", { Position = UDim2.fromOffset(x, 0), Size = UDim2.new(0, 1, 1, 0), BorderSizePixel = 0, BackgroundTransparency = patTrans, ZIndex = 0, Parent = self.PatternLayer })
      Lib:Themed(line, { BackgroundColor3 = "Outline" })
     end
     for y = 0, ph, 20 do
      local line = C("Frame", { Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, BackgroundTransparency = patTrans, ZIndex = 0, Parent = self.PatternLayer })
      Lib:Themed(line, { BackgroundColor3 = "Outline" })
     end
    elseif pat == "Dots" then
     for y = 8, ph, 18 do
      for x = 8, pw, 18 do
       local dot = C("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(2, 2), BorderSizePixel = 0, BackgroundTransparency = patTrans, ZIndex = 0, Parent = self.PatternLayer })
       Lib:Themed(dot, { BackgroundColor3 = "Accent" })
      end
     end
    elseif pat == "Checkers" then
     local cell = 16
     for y = 0, ph, cell do
      local rowIdx = math.floor(y / cell)
      for x = 0, pw, cell do
       if (rowIdx + math.floor(x / cell)) % 2 == 0 then
        local sq = C("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(cell, cell), BorderSizePixel = 0, BackgroundTransparency = patTrans, ZIndex = 0, Parent = self.PatternLayer })
        Lib:Themed(sq, { BackgroundColor3 = "Outline" })
       end
      end
     end
    end
   elseif patTrans ~= lastPatternTrans then
    lastPatternTrans = patTrans
    for _, child in ipairs(self.PatternLayer:GetChildren()) do
     if child:IsA("Frame") then child.BackgroundTransparency = patTrans end
    end
   end
  end
  self._applyBackground = applyBackground
  self.Maid:Give(Lib.ThemeModule.Changed:Connect(applyBackground))
  self.Maid:Give(self.PageHolder:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyBackground))
  applyBackground()
	  local footerLine = C("Frame", { Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 1), Parent = self.Root }); Lib:Themed(footerLine, { BackgroundColor3 = "Outline" })
	  self.Footer = U.Text({ Text = opts.Status or "latte.lol  /  " .. Lib.Version, Position = UDim2.new(0, 10 + (Lib.Inset or 0), 1, -21), Size = UDim2.new(1, -30 - (Lib.Inset or 0), 0, 21), Parent = self.Root }, "DimText")
	  local grip = U.Text({ Text = "◢", TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(1, -18, 1, -19), Size = UDim2.fromOffset(16, 16), Parent = self.Root }, "DimText", "TextButton")
  if opts.Resizable ~= false then Lib.Input.MakeResizable(grip, self.Root, Vector2.new(math.min(400, w), math.min(300, h)), self.Maid) else grip.Visible = false end
  if opts.Draggable ~= false then Lib.Input.MakeDraggable(self.TitleBar, self.Root, function() return not self.Disabled end, self.Maid) end
  self.Maid:Give(self.Root.MouseEnter:Connect(function() Lib.Input.Sink(self, self.Visible) end)); self.Maid:Give(self.Root.MouseLeave:Connect(function() Lib.Input.Sink(self, false) end))
  self.Maid:Give(UIS.InputBegan:Connect(function(input, gp) if not self.Disabled and not gp and not UIS:GetFocusedTextBox() and not Lib.ListeningKeybind and Lib.Input.InputToKey(input) == self.Keybind then self:SetVisible(not self.Visible) end end))
  if UIS.TouchEnabled then
   local b = U.Text({ Text = "☕", Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 100), Parent = Lib.WidgetGui, TextXAlignment = Enum.TextXAlignment.Center }, "Accent", "TextButton")
   Lib:Themed(b, { BackgroundColor3 = "Background" }); U.Stroke(b); self.Maid:Give(b); self.Maid:Give(b.Activated:Connect(function() self:SetVisible(not self.Visible) end))
  end
  if opts.Search ~= false then self:_buildSearch(opts) end
  table.insert(Lib.Windows, self); Lib:RefreshMouse(); return self
 end
 function Window:AddTab(name, opts) return Lib.Tab.new(self, name, opts) end
 function Window:SetVisible(v)
  if self.Destroyed then return self end
  v = v == true
  if self.Visible == v and self.Root.Visible == v then return self end
  self.Visible = v
  Lib.Popup.CloseAll(); Lib.Tooltip.Hide(); Lib.Input.Sink(self, false)
  if self._visibilityTween then self._visibilityTween:Cancel() end
  if self.Visible then self.Root.Visible = true; Lib.Tween(self.Root, { Size = self.Minimized and UDim2.new(self.Root.Size.X.Scale, self.Root.Size.X.Offset, 0, 32) or self.FullSize }, 1.4)
  else
   self.FullSize = self.Minimized and self.FullSize or self.Root.Size
   self._visibilityTween = Lib.Tween(self.Root, { Size = UDim2.new(self.Root.Size.X.Scale, self.Root.Size.X.Offset, 0, 0) }, 1.4)
   if self._visibilityTween then self.Maid:Give(self._visibilityTween.Completed:Connect(function() if not self.Visible and not self.Destroyed then self.Root.Visible = false end end)) else self.Root.Visible = false end
  end
  self.Changed:Fire(self.Visible); Lib:RefreshMouse(); return self
 end
 function Window:Minimize(v)
  v = v == true; if self.Minimized == v then return self end
  if v then self.FullSize = self.Root.Size end; self.Minimized = v
  if self._hideSearch then self._hideSearch() end
  self.TabBar.Visible, self.PageHolder.Visible, self.Footer.Visible = not v, not v, not v
  Lib.Tween(self.Root, { Size = v and UDim2.new(self.FullSize.X.Scale, self.FullSize.X.Offset, 0, 32) or self.FullSize }); return self
 end
 ---------------------------------------------------------------- search
 local SEARCH_SKIP = { Label = true, Divider = true, Spacer = true, EspPreview = true }
 local function plain(text) return (tostring(text):gsub("<[^>]+>", "")) end
 local function keywords(el)
  local k = el.Options and el.Options.Keywords
  if type(k) == "table" then return table.concat(k, " ") end
  return type(k) == "string" and k or ""
 end
 --- Lists every searchable control in the window: { Element, Section, Mini, Path = { tab, subtab... }, Name, Where, Hay }.
 function Window:GetSearchIndex()
  local out = {}
  local function walk(owner, path)
   for _, tab in ipairs(owner.Tabs or {}) do
    if not tab.Destroyed and tab.Button.Visible then
     local p = table.clone(path); table.insert(p, tab)
     local names = {}
     for _, t in ipairs(p) do table.insert(names, plain(t.Name)) end
     for _, section in ipairs(tab.Sections or {}) do
      if not section.Destroyed and section.Visible ~= false and not section._depHidden then
       local function add(container, mini)
        for _, el in ipairs(container.Elements) do
         local text = el.Text
         if type(text) == "string" and text ~= "" and not SEARCH_SKIP[el.Type] and not el.Destroyed and el.Visible ~= false and not el._depHidden
          and not (el.Options and el.Options.NoSearch) then
          local name = plain(text)
          local where = table.concat(names, " / ") .. " / " .. plain(section.Title) .. (mini and (" / " .. plain(mini.Name or "")) or "")
          table.insert(out, {
           Element = el, Section = section, Mini = mini, Path = p, Name = name, Where = where,
           Hay = (name .. " " .. where .. " " .. keywords(el) .. " " .. tostring(el.TooltipText or "")):lower(),
          })
         end
        end
       end
       add(section)
       for _, mini in ipairs(section.MiniTabs or {}) do
        mini.Name = mini.Name or (mini.Button and mini.Button.Text)
        add(mini, mini)
       end
      end
     end
     walk(tab, p)
    end
   end
  end
  walk(self, {})
  return out
 end
 --- Returns up to `limit` index entries matching `query`, best match first.
 function Window:Search(query, limit)
  local q = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if q == "" then return {} end
  local hits = {}
  for _, item in ipairs(self:GetSearchIndex()) do
   local at = item.Name:lower():find(q, 1, true)
   local score = at == 1 and 1 or at and 2 or item.Hay:find(q, 1, true) and 3 or nil
   if score then item.Score = score; table.insert(hits, item) end
  end
  table.sort(hits, function(a, b)
   if a.Score ~= b.Score then return a.Score < b.Score end
   return a.Name:lower() < b.Name:lower()
  end)
  for i = #hits, (limit or 8) + 1, -1 do hits[i] = nil end
  return hits
 end
 --- Opens the tab that holds the control, scrolls to it and flashes it. Accepts a search hit, a control or a flag.
 function Window:Reveal(target)
  if type(target) == "string" then target = Lib.Options[target] end
  if type(target) ~= "table" then return self end
  local hit = target.Element and target.Path and target or nil
  if not hit then
   for _, item in ipairs(self:GetSearchIndex()) do if item.Element == target then hit = item; break end end
  end
  if not hit then return self end
  if self.Minimized then self:Minimize(false) end
  for _, tab in ipairs(hit.Path) do tab:Select() end
  if hit.Mini and hit.Mini.Select then hit.Mini:Select() end
  if hit.Section.Collapsed then hit.Section:SetCollapsed(false) end
  local el, scroll = hit.Element, hit.Path[#hit.Path].Scroll
  task.spawn(function()
   local RunService = game:GetService("RunService")
   RunService.Heartbeat:Wait(); RunService.Heartbeat:Wait()
   if self.Destroyed or el.Destroyed or not el.Root or not el.Root.Parent then return end
   if scroll and scroll.Parent then
    local scale = math.clamp(tonumber(Lib.Theme.UiScale) or 1, 0.75, 1.5)
    local y = (el.Root.AbsolutePosition.Y - scroll.AbsolutePosition.Y) / scale + scroll.CanvasPosition.Y
    local maxY = math.max(0, (scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y) / scale)
    scroll.CanvasPosition = Vector2.new(0, math.clamp(y - 40, 0, maxY))
   end
   local flash = C("Frame", { Name = "SearchFlash", Position = UDim2.fromOffset(-4, -2), Size = UDim2.new(1, 8, 1, 4), BackgroundTransparency = 0.72, ZIndex = 0, Parent = el.Root })
   Lib:Themed(flash, { BackgroundColor3 = "Accent" })
   local tween = game:GetService("TweenService"):Create(flash, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 1 })
   tween.Completed:Connect(function() flash:Destroy() end); tween:Play()
  end)
  return self
 end
 --- Puts the cursor in the search box.
 function Window:FocusSearch()
  if self.SearchBox and self.Visible and not self.Minimized then self.SearchBox:CaptureFocus() end
  return self
 end
 function Window:_buildSearch(opts)
  local SW, RW, RH, MAX = 132, 250, 22, opts.SearchResults or 8
  local box = C("Frame", { Name = "Search", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -62, 0, 7), Size = UDim2.fromOffset(SW, 18), ZIndex = 3, Parent = self.TitleBar })
  Lib:Themed(box, { BackgroundColor3 = "Element" }); local boxStroke = U.Stroke(box, "Outline")
  local input = C("TextBox", {
   BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0),
   PlaceholderText = opts.SearchPlaceholder or "search  (ctrl+f)", ClearTextOnFocus = false, TextSize = Lib.Theme.TextSize,
   TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
   TextTruncate = Enum.TextTruncate.AtEnd, ClipsDescendants = true, ZIndex = 4, Parent = box,
  })
  Lib:Themed(input, { TextColor3 = "Text", PlaceholderColor3 = "DimText", FontFace = "FontFace" })
  self.SearchBox = input
  local panel = C("Frame", { Name = "SearchResults", Visible = false, Active = true, ClipsDescendants = true, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 30), Size = UDim2.fromOffset(RW, 0), ZIndex = 60, Parent = self.Root })
  Lib:Themed(panel, { BackgroundColor3 = "Background" }); U.Stroke(panel, "Outline")
  local accent = C("Frame", { Size = UDim2.new(1, 0, 0, 1), ZIndex = 3, Parent = panel }); Lib:Themed(accent, { BackgroundColor3 = "Accent" }); U.Gradient(accent)
  local none = U.Text({ Text = "no results", Position = UDim2.fromOffset(8, 1), Size = UDim2.new(1, -16, 0, RH), Visible = false, ZIndex = 2, Parent = panel }, "DimText")
  local rows, hits, selected = {}, {}, 1
  local function paint()
   for i, r in ipairs(rows) do
    local on = i == selected and i <= #hits
    r.Root.BackgroundTransparency = on and 0 or 1
    Lib:Themed(r.Name, { TextColor3 = on and "Accent" or "Text" })
   end
  end
  local function hide()
   if panel.Visible then panel.Visible = false; panel.Size = UDim2.fromOffset(RW, 0) end
  end
  self._hideSearch = hide
  local function pick(i)
   local hit = hits[i]; if not hit then return end
   hide(); input:ReleaseFocus(); self:Reveal(hit)
  end
  local function row(i)
   local r = rows[i]; if r then return r end
   r = { Root = C("TextButton", { Position = UDim2.fromOffset(0, 1 + (i - 1) * RH), Size = UDim2.new(1, 0, 0, RH), BackgroundTransparency = 1, ZIndex = 2, Parent = panel }) }
   Lib:Themed(r.Root, { BackgroundColor3 = "ElementHover" })
   r.Name = U.Text({ Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0.5, -10, 1, 0), ZIndex = 3, Parent = r.Root }, "Text")
   r.Where = U.Text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 0), Size = UDim2.new(0.5, -6, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 3, Parent = r.Root }, "DimText")
   self.Maid:Give(r.Root.MouseEnter:Connect(function() selected = i; paint() end))
   self.Maid:Give(r.Root.Activated:Connect(function() pick(i) end))
   rows[i] = r; return r
  end
  local function update()
   if self.Minimized or not self.Visible then hide(); return end
   local q = input.Text:gsub("^%s+", "")
   if q == "" then hits = {}; hide(); return end
   hits = self:Search(q, MAX); selected = 1
   for i, hit in ipairs(hits) do
    local r = row(i)
    r.Name.Text, r.Where.Text, r.Root.Visible = hit.Name, hit.Where, true
   end
   for i = #hits + 1, #rows do rows[i].Root.Visible = false end
   none.Visible = #hits == 0
   paint()
   panel.Visible = true
   Lib.Tween(panel, { Size = UDim2.fromOffset(RW, math.max(1, #hits) * RH + 2) })
  end
  self.Maid:Give(input:GetPropertyChangedSignal("Text"):Connect(update))
  self.Maid:Give(input.Focused:Connect(function() Lib:ThemedTween(boxStroke, { Color = "Accent" }); Lib.Popup.CloseAll(); update() end))
  self.Maid:Give(input.FocusLost:Connect(function(enter)
   Lib:ThemedTween(boxStroke, { Color = "Outline" })
   if enter and hits[selected] then pick(selected); return end
   -- give a click on a result time to land before the list goes away
   task.delay(0.15, function() if not self.Destroyed and not input:IsFocused() then hide() end end)
  end))
  self.Maid:Give(UIS.InputBegan:Connect(function(inp)
   if self.Destroyed or self.Disabled or not self.Visible or self.Minimized then return end
   if input:IsFocused() then
    if inp.KeyCode == Enum.KeyCode.Down then selected = math.min(math.max(1, #hits), selected + 1); paint()
    elseif inp.KeyCode == Enum.KeyCode.Up then selected = math.max(1, selected - 1); paint()
    elseif inp.KeyCode == Enum.KeyCode.Escape then input.Text = ""; input:ReleaseFocus() end
    return
   end
   if inp.KeyCode == Enum.KeyCode.F and (UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl))
    and not UIS:GetFocusedTextBox() and not Lib.ListeningKeybind then
    local before = input.Text
    task.defer(function()
     input:CaptureFocus()
     game:GetService("RunService").Heartbeat:Wait()
     if input.Text ~= before then input.Text = before end -- drop the "f" the shortcut typed
    end)
   end
  end))
  -- hide the box on very narrow windows so it never covers the title
  local function fit() box.Visible = self.Root.AbsoluteSize.X >= 380; if not box.Visible then hide() end end
  self.Maid:Give(self.Root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)); fit()
 end
 function Window:SetStatus(text) self.Footer.Text = tostring(text); return self end
 function Window:SetText(text) self.Title = tostring(text); self.TitleLabel.Text = self.Title; return self end
 function Window:SetBackgroundImage(assetId, transparency, scale)
  Lib:SetTheme({
   BackgroundImage = tostring(assetId or ""),
   BackgroundImageTransparency = transparency ~= nil and transparency or Lib.Theme.BackgroundImageTransparency,
   BackgroundImageScale = scale or Lib.Theme.BackgroundImageScale,
  })
  return self
 end
 function Window:SetBackgroundPattern(pattern, transparency)
  Lib:SetTheme({
   BackgroundPattern = pattern or "None",
   BackgroundPatternTransparency = transparency ~= nil and transparency or Lib.Theme.BackgroundPatternTransparency,
  })
  return self
 end
 function Window:SetDisabled(v) self.Disabled = v == true; for _, t in ipairs(self.Tabs) do t:SetDisabled(v) end; return self end
 function Window:Set(v) return self:SetVisible(v) end
 function Window:Get() return self.Visible end
 function Window:OnChanged(fn) return self.Changed:Connect(fn) end
 function Window:Destroy()
  if self.Destroyed then return end; self.Destroyed = true; Lib.Popup.CloseAll(); Lib.Input.Sink(self, false)
  for _, tab in ipairs(table.clone(self.Tabs)) do tab:Destroy() end
  local i = table.find(Lib.Windows, self); if i then table.remove(Lib.Windows, i) end
  self.Changed:Destroy(); self.Maid:Clean(); Lib:RefreshMouse()
 end
 return Window
end

end
__factories["Windows/Widgets"] = function()

-- Shared draggable widget surface and common lifecycle.
return function(Lib)
 local U, C = Lib.Utility, Lib.Utility.Create
 local Widget = {}; Widget.__index = Widget
 function Widget.new(title, opts)
  opts = opts or {}; local self = setmetatable({ Maid = U.Maid.new(), Changed = Lib.Signal.new(), Visible = opts.Visible ~= false, Title = title }, Widget)
  self.Root = C("Frame", { Size = opts.Size or UDim2.fromOffset(230, 120), Position = opts.Position or UDim2.fromOffset(12, 12), Visible = self.Visible, Active = true, Parent = Lib.WidgetGui })
  self.Maid:Give(self.Root); Lib:Themed(self.Root, { BackgroundColor3 = "Background" }); U.Stroke(self.Root, "Outline"); U.Shade(self.Root, 0.1)
  local accent = C("Frame", { Size = UDim2.new(1, 0, 0, 1), Parent = self.Root }); Lib:Themed(accent, { BackgroundColor3 = "Accent" }); self.AccentLine = accent
  self.AccentGradient = U.Gradient(accent, 0, true)
  self.HeaderLine = C("Frame", { Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 1), Parent = self.Root }); Lib:Themed(self.HeaderLine, { BackgroundColor3 = "Outline" })
	  local I = Lib.Inset or 0
	  self.Header = U.Text({ Text = title, Position = UDim2.fromOffset(12 + I, 1), Size = UDim2.new(1, -24 - I * 2, 0, 25), Parent = self.Root }, "Text")
	  self.Holder = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(12 + I, 37 + I), Size = UDim2.new(1, -24 - I * 2, 1, -49 - I * 2), Parent = self.Root })
  Lib.Input.MakeDraggable(self.Header, self.Root, function() return not self.Disabled end, self.Maid)
  table.insert(Lib.Widgets, self); return self
 end
 function Widget:SetVisible(v) self.Visible = v == true; self.Root.Visible = self.Visible; if self._visibility then self:_visibility() end; self.Changed:Fire(self.Visible); return self end
 function Widget:SetText(t) self.Title = tostring(t); self.Header.Text = self.Title; return self end
 function Widget:SetDisabled(v) self.Disabled = v == true; if self.Container then for _, el in ipairs(self.Container.Elements) do el:SetDisabled(v) end end; return self end
 function Widget:Set(v) return self:SetVisible(v) end
 function Widget:Get() return self.Visible end
 function Widget:OnChanged(fn) return self.Changed:Connect(fn) end
 function Widget:Destroy()
  if self.Destroyed then return end; self.Destroyed = true
  if self._destroy then self:_destroy() end
  if self.Container then for _, el in ipairs(table.clone(self.Container.Elements)) do el:Destroy() end end
  local i = table.find(Lib.Widgets, self); if i then table.remove(Lib.Widgets, i) end
  self.Changed:Destroy(); self.Maid:Clean()
 end
 Lib.Widget = Widget; return Widget
end

end
__factories["Windows/Console"] = function()

return function(Lib)
 Lib.Logs = {}; Lib.LogLimit = 1000; Lib.LogAdded = Lib.Signal.new()
 local normal = { output = "Output", info = "Info", warning = "Warning", error = "Error" }
 --- Appends a protected, timestamped log entry; bounded even when no console is shown.
 function Lib:Log(kind, text)
  if self.Unloaded then return end
  kind = normal[tostring(kind or "Output"):lower()] or "Output"
  local entry = { Type = kind, Text = tostring(text), Time = os.date("%H:%M:%S"), Id = self._logId or 1 }
  self._logId = entry.Id + 1; table.insert(self.Logs, entry)
  if #self.Logs > self.LogLimit then table.remove(self.Logs, 1) end
  if not self._dispatchingLog then self._dispatchingLog = true; self.LogAdded:Fire(entry); self._dispatchingLog = false end
  return entry
 end
 --- Creates a searchable console with type filter, timestamps, clear and auto-scroll.
 function Lib:CreateConsole(opts)
  opts = table.clone(opts or {}); opts.Size = opts.Size or UDim2.fromOffset(480, 310); opts.Position = opts.Position or UDim2.fromOffset(12, 270)
  local widget = Lib.Widget.new(opts.Title or "console", opts); widget.Container = Lib.Container.new(widget.Holder); Lib.Utility.List(widget.Holder, 6)
  local filter = widget.Container:AddDropdown({ Text = "Filter", Values = { "All", "Output", "Info", "Warning", "Error" }, Default = "All" })
  widget.List = widget.Container:AddList({ Values = {}, Searchable = true, MaxVisible = opts.MaxVisible or 7, RowHeight = 20 })
  widget.Container:AddButton({ Text = "Clear", Callback = function() table.clear(Lib.Logs); widget:Refresh() end })
  function widget:Refresh()
   if self.Destroyed then return end
   local rows = {}; for _, entry in ipairs(Lib.Logs) do
    if filter:Get() == "All" or filter:Get() == entry.Type then table.insert(rows, { Value = entry.Id, Text = "[" .. entry.Time .. "] [" .. entry.Type .. "] " .. entry.Text }) end
   end
   local atEnd = self.List.List.CanvasPosition.Y >= math.max(0, #self.List.Filtered * self.List.RowHeight - self.List.List.AbsoluteSize.Y) - self.List.RowHeight
   self.List:SetValues(rows); if opts.AutoScroll ~= false and atEnd then self.List:ScrollToEnd() end
  end
  widget.Maid:Give(filter:OnChanged(function() widget:Refresh() end)); widget.Maid:Give(Lib.LogAdded:Connect(function() widget:Refresh() end))
  widget:Refresh(); Lib.Console = widget
  if opts.CaptureOutput then widget.Maid:Give(game:GetService("LogService").MessageOut:Connect(function(text, kind) Lib:Log(kind == Enum.MessageType.MessageWarning and "Warning" or kind == Enum.MessageType.MessageError and "Error" or "Output", text) end)) end
  return widget
 end
 Lib.Maid:Give(Lib.LogAdded); return true
end

end
__factories["Windows/Watermark"] = function()

--[[ latte.lol · Watermark
	Draggable one-line overlay made of fields: accent title, then any mix of built-in
	fields (Game, Build, User, DisplayName, FPS, Ping, Time, Date), plain text and your own
	functions. FPS and ping turn Warning / Error coloured when they get bad.
	Lib:CreateWatermark({ Title, Fields = { "Build", "User", "FPS", "Ping", "Time" }, Build, Game,
	  Separator = "|", Anchor = "TopRight", Offset = Vector2.new(12, 12), UpdateRate = 0.5,
	  ColorStats = true, Gradient = true, Draggable = true, TimeFormat = "%H:%M:%S" }) ]]
return function(Lib)
 local RunService, Players = game:GetService("RunService"), game:GetService("Players")
 local U = Lib.Utility
 local anchors = {
  TopLeft = { 0, 0 }, TopCenter = { 0.5, 0 }, TopRight = { 1, 0 },
  BottomLeft = { 0, 1 }, BottomCenter = { 0.5, 1 }, BottomRight = { 1, 1 },
 }
 local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
 local function paint(text, color) return '<font color="#' .. U.ToHex(color) .. '">' .. text .. "</font>" end
 local function readPing()
  local ping
  pcall(function() ping = game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
  if type(ping) ~= "number" then pcall(function() ping = Players.LocalPlayer:GetNetworkPing() * 2000 end) end
  return math.floor((tonumber(ping) or 0) + 0.5)
 end

 --- Creates the watermark. Returns a widget with :SetFields, :AddField, :SetField, :RemoveField,
 --- :SetAnchor, :SetText (title) and :Refresh on top of the usual widget methods.
 function Lib:CreateWatermark(opts)
  opts = table.clone(opts or {})
  if Lib.Watermark and not Lib.Watermark.Destroyed then Lib.Watermark:Destroy() end
  local autoWidth = opts.Size == nil
  local I = Lib.Inset or 0
  opts.Size = opts.Size or UDim2.fromOffset(0, 30 + I * 2)
  local self = Lib.Widget.new(opts.Title or "latte.lol", opts); self.Holder:Destroy(); self.HeaderLine:Destroy()
  local header = self.Header
  header.RichText = true
  if autoWidth then
   self.Root.AutomaticSize = Enum.AutomaticSize.X
   header.Position = UDim2.fromOffset(0, 1)
   header.Size = UDim2.new(0, 0, 1, -1)
   header.AutomaticSize = Enum.AutomaticSize.X
   header.TextTruncate = Enum.TextTruncate.None
   U.Padding(header, 0, 14 + I, 0, 14 + I)
  else
   header.Position = UDim2.fromOffset(14 + I, 1)
   header.Size = UDim2.new(1, -28 - I * 2, 1, -1)
  end
  if opts.Gradient == false and self.AccentGradient then self.AccentGradient:Destroy(); self.AccentGradient = nil end
  if opts.Draggable == false then self.Disabled = true end

  local stats = { FPS = 60, Ping = 0 }
  local colorStats = opts.ColorStats ~= false
  local player = Players.LocalPlayer
  self.Stats = stats
  self.Separator = opts.Separator or "|"
  self.Rate = math.clamp(tonumber(opts.UpdateRate) or 0.5, 0.1, 5)
  -- a provider is a plain value or function(stats) -> text, colour (theme token name or Color3)
  self.Providers = {
   Game = function() return opts.Game end,
   Build = function() return opts.Build end,
   User = function() return player and player.Name or "player" end,
   DisplayName = function() return player and player.DisplayName or "player" end,
   FPS = function(s) return s.FPS .. " fps", colorStats and (s.FPS < 30 and "Error" or s.FPS < 50 and "Warning") or nil end,
   Ping = function(s) return s.Ping .. " ms", colorStats and (s.Ping > 200 and "Error" or s.Ping > 120 and "Warning") or nil end,
   Time = function() return os.date(opts.TimeFormat or "%H:%M:%S") end,
   Date = function() return os.date(opts.DateFormat or "%d.%m.%Y") end,
  }
  self.Fields = opts.Fields and table.clone(opts.Fields) or { "Game", "Build", "User", "FPS", "Ping", "Time" }

  local dirty, animClock = true, 0
  local animatedTitle = opts.AnimatedTitle ~= false
  local function paintAnimatedTitle(text, theme)
   local s = tostring(text)
   if not animatedTitle or #s == 0 then return paint(esc(s), theme.Accent) end
   local accent, accent2, textCol = theme.Accent, U.Accent2(theme), theme.Text
   local out = table.create(#s)
   local len = math.max(1, #s)
   for i = 1, #s do
    local ch = s:sub(i, i)
    local phase = (animClock * 1.6 - (i - 1) / len * 1.2) % 2
    if phase > 1 then phase = 2 - phase end
    local col = phase < 0.5 and accent:Lerp(accent2, phase * 2) or accent2:Lerp(textCol, (phase - 0.5) * 2)
    out[i] = paint(esc(ch), col)
   end
   return table.concat(out)
  end
  local function render()
   local theme = Lib.Theme
   local parts = { paintAnimatedTitle(self.Title, theme) }
   for _, name in ipairs(self.Fields) do
    local provider, text, color = self.Providers[name], nil, nil
    if type(provider) == "function" then
     local ok, a, b = pcall(provider, stats)
     if ok then text, color = a, b end
    elseif provider ~= nil then text = provider
    else text = name end -- unknown names are shown as plain text
    if text ~= nil and text ~= false and tostring(text) ~= "" then
     if type(color) == "string" then color = theme[color] end
     text = esc(text)
     table.insert(parts, typeof(color) == "Color3" and paint(text, color) or text)
    end
   end
   header.Text = table.concat(parts, paint(" " .. esc(self.Separator) .. " ", theme.DimText))
  end

  --- Redraws on the next frame (or right now when hidden).
  function self:Refresh() dirty = true; if not self.Visible and not self.Destroyed then render() end; return self end
  --- Replaces the shown fields, in order.
  function self:SetFields(list) self.Fields = table.clone(list); return self:Refresh() end
  --- Adds a field. `provider` is a value or function(stats) -> text, colour. `index` is optional.
  function self:AddField(name, provider, index)
   if provider ~= nil then self.Providers[name] = provider end
   if not table.find(self.Fields, name) then
    if index then table.insert(self.Fields, math.clamp(index, 1, #self.Fields + 1), name) else table.insert(self.Fields, name) end
   end
   return self:Refresh()
  end
  --- Changes what a field shows without moving it.
  function self:SetField(name, provider) self.Providers[name] = provider; return self:Refresh() end
  function self:RemoveField(name)
   local i = table.find(self.Fields, name); if i then table.remove(self.Fields, i) end
   return self:Refresh()
  end
  function self:SetText(t) self.Title = tostring(t); return self:Refresh() end
  --- Pins the watermark to a screen corner or edge: TopLeft, TopCenter, TopRight, Bottom...
  function self:SetAnchor(name, offset)
   local a = anchors[name]; if not a then return self end
   offset = offset or self.Offset or Vector2.new(12, 12); self.Offset = offset
   local x = a[1] == 0 and offset.X or a[1] == 1 and -offset.X or 0
   local y = a[2] == 0 and offset.Y or -offset.Y
   self.Root.AnchorPoint = Vector2.new(a[1], a[2])
   self.Root.Position = UDim2.new(a[1], x, a[2], y)
   return self
  end
  if opts.Anchor then self:SetAnchor(opts.Anchor, opts.Offset) end

  local connection; local function stop() if connection then connection:Disconnect(); connection = nil end end
  function self:_visibility()
   stop(); if not self.Visible or self.Destroyed then return end
   local elapsed, frames = 0, 0
   dirty = true
   connection = RunService.RenderStepped:Connect(function(dt)
    elapsed += dt; frames += 1; animClock += dt
    if elapsed >= self.Rate then
     stats.FPS = math.floor(frames / elapsed + 0.5); frames, elapsed = 0, 0
     stats.Ping = readPing(); dirty = true
    end
    if animatedTitle or dirty then dirty = false; render() end
   end)
  end
  function self:_destroy() if Lib.Watermark == self then Lib.Watermark = nil end end
  self.Maid:Give(stop)
  self.Maid:Give(Lib.ThemeModule.Changed:Connect(function() dirty = true end))
  render(); self:_visibility(); Lib.Watermark = self; return self
 end
 return true
end

end
__factories["Windows/KeybindList"] = function()

--[[ latte.lol · Keybind List
	Compact widget that grows with its content: name and mode on the left, key on the right.
	Lib:CreateKeybindList({ Title, Width = 220, ShowInactive, ShowMode = true, HideWhenEmpty,
	  Position, Visible }) ]]
return function(Lib)
 local U, C = Lib.Utility, Lib.Utility.Create
 local I = Lib.Inset or 0
 local ROW, TOP, PAD, BOTTOM, GAP = 20, 27, 12 + I, 10 + I, 6 + I
 local function esc(s) return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")) end
 --- Creates the automatically updated list of active keybinds.
 function Lib:CreateKeybindList(opts)
  opts = table.clone(opts or {}); opts.Position = opts.Position or UDim2.fromOffset(12, 60)
  local width = opts.Width or (opts.Size and opts.Size.X.Offset) or 220
  opts.Size = UDim2.fromOffset(width, TOP + ROW + GAP + BOTTOM)
  if self.KeybindList then self.KeybindList:Destroy() end
  local widget = Lib.Widget.new(opts.Title or "keybinds", opts)
  widget.Holder.Position = UDim2.fromOffset(PAD, TOP + GAP)
  widget.Holder.Size = UDim2.new(1, -PAD * 2, 1, -(TOP + GAP + BOTTOM))
  widget.Rows = {}
  local empty = U.Text({ Text = opts.EmptyText or "nothing active", Size = UDim2.new(1, 0, 0, ROW), Visible = false, Parent = widget.Holder }, "DimText")
  local function row(i)
   local r = widget.Rows[i]; if r then return r end
   r = { Root = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, (i - 1) * ROW), Size = UDim2.new(1, 0, 0, ROW), Parent = widget.Holder }) }
   r.Name = U.Text({ RichText = true, Size = UDim2.new(1, -96, 1, 0), Parent = r.Root }, "Text")
   r.Key = U.Text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 92, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = r.Root }, "Accent")
   widget.Rows[i] = r; return r
  end
  function widget:_draw()
   local binds = {}
   for bind in pairs(Lib.Keybinds) do
    if not bind.Destroyed and not bind.NoUI and (bind.State or opts.ShowInactive) then table.insert(binds, bind) end
   end
   table.sort(binds, function(a, b) return tostring(a.Text) < tostring(b.Text) end)
   for i, bind in ipairs(binds) do
    local r = row(i)
    local mode = opts.ShowMode ~= false and (' <font transparency="0.55">' .. bind.Value.Mode:lower() .. "</font>") or ""
    r.Name.Text = esc(bind.Text) .. mode
    r.Key.Text = bind.GetDisplay and bind:GetDisplay() or Lib.Input.KeyName(bind.Value.Key)
    Lib:Themed(r.Name, { TextColor3 = bind.State and "Text" or "DimText" })
    Lib:Themed(r.Key, { TextColor3 = bind.State and "Accent" or "DimText" })
    r.Root.Visible = true
   end
   for i = #binds + 1, #self.Rows do self.Rows[i].Root.Visible = false end
   empty.Visible = #binds == 0
   self.Count = #binds
   self.Root.Size = UDim2.fromOffset(width, TOP + GAP + math.max(1, #binds) * ROW + BOTTOM)
   self.Root.Visible = self.Visible and not (opts.HideWhenEmpty and #binds == 0)
  end
  --- Queues one redraw; many state changes in the same frame cost a single update.
  function widget:Refresh()
   if self.Destroyed or self._queued then return self end
   self._queued = true
   task.defer(function() self._queued = false; if not self.Destroyed then self:_draw() end end)
   return self
  end
  function widget:_visibility() if not self.Destroyed then self:_draw() end end
  function widget:_destroy() if Lib.KeybindList == self then Lib.KeybindList = nil end end
  Lib.KeybindList = widget; widget:_draw(); return widget
 end
 return true
end

end
__factories["Windows/Notifications"] = function()

return function(Lib)
 local U, C = Lib.Utility, Lib.Utility.Create
 local notifications = {}; local types = { info = "Accent", success = "Success", warning = "Warning", error = "Error" }
 local function layout()
  local screen = U.ScreenSize(); local y = 12
  for _, n in ipairs(notifications) do
   Lib.Tween(n.Root, { Position = UDim2.fromOffset(math.max(4, screen.X - n.Root.AbsoluteSize.X - 12), y) }); y += n.Height + 6
  end
 end
 --- Stacks an animated notification; returns a dismissible notification object.
 function Lib:Notify(text, duration, kind)
  if self.Unloaded then return end
  local token = types[tostring(kind or "info"):lower()] or "Accent"
  duration = math.max(0.1, tonumber(duration) or 4)
  local screen = U.ScreenSize(); local width = math.min(300, screen.X - 16)
  local bounds = game:GetService("TextService"):GetTextSize(tostring(text), Lib.Theme.TextSize, Lib.Theme.Font, Vector2.new(width - 22, 1000))
  local height = math.max(42, bounds.Y + 18)
  local n = { Height = height, Maid = U.Maid.new(), Changed = Lib.Signal.new() }
  n.Root = C("TextButton", { Size = UDim2.fromOffset(width, height), Position = UDim2.fromOffset(screen.X + 8, 12), Parent = Lib.WidgetGui })
  Lib:Themed(n.Root, { BackgroundColor3 = "Background" }); U.Stroke(n.Root, "Outline"); n.Maid:Give(n.Root)
  n.Label = U.Text({ Text = tostring(text), TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Position = UDim2.fromOffset(10 + (Lib.Inset or 0), 4), Size = UDim2.new(1, -20 - (Lib.Inset or 0) * 2, 1, -9), Parent = n.Root })
  local line = C("Frame", { Size = UDim2.new(0, 2, 1, 0), Parent = n.Root }); Lib:Themed(line, { BackgroundColor3 = token })
  n.Progress = C("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), Parent = n.Root }); Lib:Themed(n.Progress, { BackgroundColor3 = token })
  function n:Destroy()
   if self.Destroyed then return end; self.Destroyed = true
   if self.Timer then pcall(task.cancel, self.Timer) end
   local i = table.find(notifications, self); if i then table.remove(notifications, i) end
   self.Maid:Clean(); self.Changed:Destroy(); layout()
  end
  function n:SetText(t) self.Label.Text = tostring(t); return self end
  function n:Get() return self.Label.Text end
  function n:Set(v) return self:SetText(v) end
  function n:SetVisible(v) self.Root.Visible = v == true; return self end
  function n:SetDisabled(v) self.Disabled = v == true; return self end
  function n:OnChanged(fn) return self.Changed:Connect(fn) end
  n.Maid:Give(n.Root.Activated:Connect(function() if not n.Disabled then n:Destroy() end end))
  table.insert(notifications, n); if #notifications > (Lib.MaxNotifications or 8) then notifications[1]:Destroy() end
  layout()
  local tween = game:GetService("TweenService"):Create(n.Progress, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }); tween:Play(); n.Maid:Give(function() tween:Cancel() end)
  n.Timer = task.delay(duration, function()
   n.Timer = nil; if n.Destroyed then return end
   local exit = Lib.Tween(n.Root, { Position = UDim2.fromOffset(U.ScreenSize().X + 8, n.Root.Position.Y.Offset) })
   if exit then n.Maid:Give(exit.Completed:Connect(function() n:Destroy() end)) else n:Destroy() end
  end)
  return n
 end
 Lib.Maid:Give(function() for _, n in ipairs(table.clone(notifications)) do n:Destroy() end end)
 return true
end

end
__factories["Windows/Dialog"] = function()

--[[ latte.lol · Dialog
	Centred modal over a dimmed screen: a title, a message, an optional text field and a
	row of buttons. Enter presses the default button, Escape cancels.
	Lib:Dialog({ Title, Text, Buttons = { { Text, Kind = "Primary"|"Danger"|"Success"|"Warning",
	  Default, Cancel, Callback = function(inputText) } }, Input = { Placeholder, Default },
	  Dismissible = true, Width = 300, OnClose = function(buttonIndex, inputText) })
	Lib:Confirm("delete this config?", onConfirm, onCancel)
	Lib:Prompt({ Title = "new config", Placeholder = "name" }, function(text) end) ]]
return function(Lib)
 local U, C = Lib.Utility, Lib.Utility.Create
 local TweenService, UIS = game:GetService("TweenService"), game:GetService("UserInputService")
 local kinds = { primary = "Accent", danger = "Error", error = "Error", success = "Success", warning = "Warning" }
 local open = {}

 --- Shows a modal dialog. Returns a handle with :Close(), :SetText(text) and .Closed.
 function Lib:Dialog(opts)
  assert(not self.Unloaded, "library is unloaded")
  if type(opts) == "string" then opts = { Text = opts } end
  opts = opts or {}
  local buttons = opts.Buttons or { { Text = "ok", Kind = "Primary", Default = true } }
  local dismissible = opts.Dismissible ~= false
  local maid = U.Maid.new()
  local d = { Maid = maid, Closed = false, Finished = Lib.Signal.new() }
  local screen = U.ScreenSize()
  local W = math.min(opts.Width or 300, screen.X - 24)
  local Z = 700
  Lib.Popup.CloseAll(); Lib.Tooltip.Hide()

  local overlay = maid:Give(C("TextButton", { Name = "Dialog", Text = "", Modal = true, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = Z, Parent = Lib.TooltipGui }))
  local panel = C("Frame", { Active = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 10), Size = UDim2.fromOffset(W, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = Z + 1, Parent = overlay })
  Lib:Themed(panel, { BackgroundColor3 = "Main" }); U.Stroke(panel, "Outline"); U.Corner(panel, 6)
  local top = C("Frame", { Size = UDim2.new(1, 0, 0, 2), ZIndex = Z + 3, Parent = panel }); Lib:Themed(top, { BackgroundColor3 = "Accent" }); U.Gradient(top, 0, true)
  local content = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = Z + 2, Parent = panel })
  U.Padding(content, 16, 14, 14, 14); U.List(content, 10)
  local scale = C("UIScale", { Scale = 0.94, Parent = panel })

  if opts.Title ~= nil and opts.Title ~= false and opts.Title ~= "" then
   U.Text({ Text = tostring(opts.Title), Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1, ZIndex = Z + 3, Parent = content }, "Accent")
  end
  local body = U.Text({
   Text = tostring(opts.Text or ""), RichText = opts.RichText == true, TextWrapped = true, TextTruncate = Enum.TextTruncate.None,
   TextYAlignment = Enum.TextYAlignment.Top, LineHeight = 1.1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
   Visible = opts.Text ~= nil and opts.Text ~= "", LayoutOrder = 2, ZIndex = Z + 3, Parent = content,
  }, "Text")
  d.Label = body

  local box
  if opts.Input then
   local io = type(opts.Input) == "table" and opts.Input or {}
   local field = C("Frame", { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 3, ZIndex = Z + 3, Parent = content })
   Lib:Themed(field, { BackgroundColor3 = "Element" }); local fieldStroke = U.Stroke(field, "Border")
   box = C("TextBox", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 1, 0), Text = tostring(io.Default or ""),
    PlaceholderText = io.Placeholder or "...", ClearTextOnFocus = false, TextSize = Lib.Theme.TextSize,
    TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, ClipsDescendants = true, ZIndex = Z + 4, Parent = field,
   })
   Lib:Themed(box, { TextColor3 = "Text", PlaceholderColor3 = "DimText", FontFace = "FontFace" })
   maid:Give(box.Focused:Connect(function() Lib:ThemedTween(fieldStroke, { Color = "Accent" }) end))
   d.Box = box
  end

  local function finish(index)
   if d.Closed then return end
   local text = box and box.Text or nil
   local button = index and buttons[index]
   d:Close()
   if button then U.SafeCall(button.Callback, text) end
   U.SafeCall(opts.OnClose, index, text)
   d.Finished:Fire(index, text); d.Finished:Destroy()
  end
  local function find(key)
   for i, b in ipairs(buttons) do if b[key] then return i end end
  end

  local n = #buttons
  if n > 0 then
   local rowFrame = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 4, ZIndex = Z + 3, Parent = content })
   local gap = 6
   for i, b in ipairs(buttons) do
    local token = kinds[tostring(b.Kind or ""):lower()]
    local face = C("TextButton", {
     Position = UDim2.new((i - 1) / n, math.floor((i - 1) * gap / n + 0.5), 0, 0),
     Size = UDim2.new(1 / n, -math.floor(gap * (n - 1) / n + 0.5), 1, 0), ZIndex = Z + 4, Parent = rowFrame,
    })
    Lib:Themed(face, { BackgroundColor3 = "Element" })
    local stroke = U.Stroke(face, token and b.Default and token or "Border")
    local label = U.Text({ Text = tostring(b.Text or "ok"), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), ZIndex = Z + 5, Parent = face }, token or "Text")
    maid:Give(face.MouseEnter:Connect(function()
     Lib:ThemedTween(face, { BackgroundColor3 = "ElementHover" }); Lib:ThemedTween(stroke, { Color = token or "Accent" })
    end))
    maid:Give(face.MouseLeave:Connect(function()
     Lib:ThemedTween(face, { BackgroundColor3 = "Element" }); Lib:ThemedTween(stroke, { Color = token and b.Default and token or "Border" })
    end))
    maid:Give(face.Activated:Connect(function() finish(i) end))
    b._label = label
   end
  end

  maid:Give(overlay.Activated:Connect(function() if dismissible then finish(find("Cancel")) end end))
  maid:Give(UIS.InputBegan:Connect(function(input)
   if d.Closed or open[#open] ~= d then return end
   if input.KeyCode == Enum.KeyCode.Escape then
    if dismissible then finish(find("Cancel")) end
   elseif (input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter) and not UIS:GetFocusedTextBox() then
    finish(find("Default") or (n == 1 and 1 or nil))
   end
  end))
  if box then
   maid:Give(box.FocusLost:Connect(function(enter)
    if enter and not d.Closed then finish(find("Default") or (n == 1 and 1 or nil)) end
   end))
   task.defer(function() if not d.Closed then box:CaptureFocus() end end)
  end

  Lib.Input.Sink(d, true)
  TweenService:Create(overlay, TweenInfo.new(0.2), { BackgroundTransparency = opts.Dim == false and 1 or 0.45 }):Play()
  TweenService:Create(panel, TweenInfo.new(0.3, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
  TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()

  function d:SetText(t) body.Text = tostring(t); body.Visible = body.Text ~= ""; return self end
  --- Closes without pressing a button (no callbacks run).
  function d:Close()
   if self.Closed then return end; self.Closed = true
   local i = table.find(open, self); if i then table.remove(open, i) end
   Lib.Input.Sink(self, false)
   if box then pcall(function() box:ReleaseFocus() end) end
   overlay.Modal = false; overlay.Active = false
   TweenService:Create(overlay, TweenInfo.new(0.15), { BackgroundTransparency = 1 }):Play()
   TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 0.94 }):Play()
   panel.Visible = false
   task.delay(0.16, function() maid:Clean() end)
  end
  table.insert(open, d)
  return d
 end

 --- Two-button question. Lib:Confirm(text | { Title, Text, ConfirmText, CancelText, Danger }, onConfirm, onCancel)
 function Lib:Confirm(a, onConfirm, onCancel)
  local o = type(a) == "table" and table.clone(a) or { Text = a }
  if o.Title == nil then o.Title = "confirm" end
  o.Buttons = {
   { Text = o.CancelText or "cancel", Cancel = true, Callback = onCancel or o.OnCancel },
   { Text = o.ConfirmText or "confirm", Kind = o.Danger and "Danger" or "Primary", Default = true, Callback = onConfirm or o.OnConfirm },
  }
  return self:Dialog(o)
 end

 --- Asks for a line of text. Lib:Prompt(text | { Title, Text, Placeholder, Default, ConfirmText }, function(text) end, onCancel)
 function Lib:Prompt(a, onSubmit, onCancel)
  local o = type(a) == "table" and table.clone(a) or { Text = a }
  o.Input = { Placeholder = o.Placeholder, Default = o.Default }
  o.Buttons = {
   { Text = o.CancelText or "cancel", Cancel = true, Callback = onCancel or o.OnCancel },
   { Text = o.ConfirmText or "ok", Kind = "Primary", Default = true, Callback = onSubmit or o.OnSubmit },
  }
  return self:Dialog(o)
 end

 Lib.Maid:Give(function() for _, d in ipairs(table.clone(open)) do d.Closed = true; Lib.Input.Sink(d, false); d.Maid:Clean() end; table.clear(open) end)
 return true
end

end
__factories["Windows/Playerlist"] = function()

return function(Lib)
 local Players = game:GetService("Players")
 --- Creates a live, searchable player table and detail/actions panel.
 --- Teleport and Spectate are caller-provided callbacks; the library never performs game actions.
 function Lib:CreatePlayerList(parent, opts)
  if not parent or not parent.AddSection then opts = parent or opts; parent = nil end
  opts = opts or {}; local widget, section
  if parent then section = parent:AddSection(opts.Title or "Players", opts.Side or "Full")
  else widget = Lib.Widget.new(opts.Title or "players", { Size = opts.Size or UDim2.fromOffset(390, 520), Position = opts.Position or UDim2.fromOffset(360, 12), Visible = opts.Visible ~= false }); section = Lib.Container.new(widget.Holder); widget.Container = section; Lib.Utility.List(widget.Holder, 6) end
  local self = { Maid = Lib.Utility.Maid.new(), Priorities = {}, Selected = nil, Changed = Lib.Signal.new(), Section = section, Widget = widget, PlayerMaids = {} }
  self.List = section:AddList({ Values = {}, Searchable = true, MaxVisible = opts.MaxVisible or 6, Columns = { { Text = "Name", Width = 0.5 }, { Text = "Team", Width = 0.3 }, { Text = "Priority", Width = 0.2 } } })
  self.Info = section:AddLabel("No player selected")
  self.Avatar = section:AddImage({ Height = 90 })
  self.Priority = section:AddDropdown({ Text = "Priority", Values = opts.Priorities or { "Default", "Friendly", "Priority", "Ignored" }, Default = 1 })
  local buttons = section:AddButton({ Text = "Teleport", Callback = function() if self.Selected then Lib.Utility.SafeCall(opts.Teleport, self.Selected) end end })
  buttons:AddButton({ Text = "Spectate", Callback = function() if self.Selected then Lib.Utility.SafeCall(opts.Spectate, self.Selected) end end })
  local function details(player)
   self.Selected = player; buttons:SetDisabled(player == nil); self.Priority:SetDisabled(player == nil)
   self.Info:SetText(player and (player.DisplayName .. " (" .. player.Name .. ")\nID: " .. player.UserId) or "No player selected")
   self.Info.Label.TextWrapped = true; self.Info.Root.Size = UDim2.new(1, 0, 0, 32); self.Info.Label.Size = UDim2.fromScale(1, 1)
   if player then self.Avatar:SetAvatar(player.UserId); self.Priority:Set(self.Priorities[player.UserId] or self.Priority.Values[1], true) else self.Avatar:Set("") end
  end
  function self:Refresh()
   if self.Destroyed then return self end
   local rows = {}; for _, player in ipairs(Players:GetPlayers()) do table.insert(rows, { Value = player.UserId, Text = player.Name, Columns = { player.Name, player.Team and player.Team.Name or "—", self.Priorities[player.UserId] or self.Priority.Values[1] } }) end
   table.sort(rows, function(a, b) return a.Text:lower() < b.Text:lower() end); self.List:SetValues(rows); return self
  end
  self.Maid:Give(self.List:OnChanged(function(id) details(id and Players:GetPlayerByUserId(id) or nil); self.Changed:Fire(self.Selected); Lib.Utility.SafeCall(opts.Callback, self.Selected) end))
  self.Maid:Give(self.Priority:OnChanged(function(priority) if self.Selected then self.Priorities[self.Selected.UserId] = priority; self:Refresh() end end))
  local function watch(player)
   local maid = Lib.Utility.Maid.new(); self.PlayerMaids[player] = maid
   maid:Give(player:GetPropertyChangedSignal("Team"):Connect(function() self:Refresh() end))
   maid:Give(player:GetPropertyChangedSignal("DisplayName"):Connect(function() if self.Selected == player then details(player) end; self:Refresh() end))
   self:Refresh()
  end
  self.Maid:Give(Players.PlayerAdded:Connect(watch)); self.Maid:Give(Players.PlayerRemoving:Connect(function(player)
   local maid = self.PlayerMaids[player]; if maid then maid:Clean(); self.PlayerMaids[player] = nil end
   self.Priorities[player.UserId] = nil
   if self.Selected == player then details(nil) end
   task.defer(function() if not self.Destroyed then self:Refresh() end end)
  end))
  for _, player in ipairs(Players:GetPlayers()) do watch(player) end; details(nil)
  function self:Get() return self.Selected end
  function self:Set(player) self.List:Set(typeof(player) == "Instance" and player.UserId or player); return self end
  function self:SetVisible(v) if widget then widget:SetVisible(v) else section:SetVisible(v) end; return self end
  function self:SetDisabled(v) self.List:SetDisabled(v); self.Priority:SetDisabled(v or self.Selected == nil); buttons:SetDisabled(v or self.Selected == nil); return self end
  function self:SetText(t) if widget then widget:SetText(t) else section:SetText(t) end; return self end
  function self:OnChanged(fn) return self.Changed:Connect(fn) end
  function self:Destroy()
   if self.Destroyed then return end; self.Destroyed = true; self.Maid:Clean(); for _, maid in pairs(self.PlayerMaids) do maid:Clean() end; self.Changed:Destroy()
   if Lib.PlayerList == self then Lib.PlayerList = nil end
   if widget then widget:Destroy() else section:Destroy() end
  end
  -- Tie listeners to the containing section/widget even if the caller destroys the window.
  local lifecycle = widget and widget.Root or section.Root
  self.Maid:Give(lifecycle.Destroying:Connect(function() self:Destroy() end)); Lib.Maid:Give(self)
  self:Refresh(); Lib.PlayerList = self; return self
 end
 return true
end

end
__factories["Windows/Visuals"] = function()

--[[ latte.lol · Visuals
	Web images (download once, cached in the workspace), named background presets,
	a GUI-based player ESP and a live ESP preview for the menu. ]]
return function(Lib)
	local U, C = Lib.Utility, Lib.Utility.Create
	local Players = game:GetService("Players")
	local RunService = game:GetService("RunService")
	local LocalPlayer = Players.LocalPlayer

	---------------------------------------------------------------- Web images
	local imageCache = {}
	local function assetFolder() return Lib.Folder .. "/assets" end
	local function fileNameFor(url)
		local hash = 5381
		for i = 1, #url do hash = (hash * 33 + url:byte(i)) % 4294967296 end
		local base = (url:gsub("[?#].*$", "")):match("([^/]+)$") or "image"
		base = base:gsub("[^%w%-_%.]", "")
		if base == "" then base = "image" end
		if not base:find("%.") then base = base .. ".png" end
		return string.format("%08x-%s", hash, base)
	end
	local function download(url)
		local ok, body = pcall(function() return game:HttpGet(url) end)
		if ok and type(body) == "string" and #body > 0 then return body end
		local req = (type(request) == "function" and request) or (type(http_request) == "function" and http_request) or (type(syn) == "table" and syn.request) or nil
		if req then
			local ok2, res = pcall(req, { Url = url, Method = "GET" })
			if ok2 and type(res) == "table" and (res.StatusCode == nil or res.StatusCode == 200) and type(res.Body) == "string" then return res.Body end
		end
		return nil
	end

	--- Downloads an image once, stores it in the executor workspace and returns a loadable asset string.
	--- Yields. Returns nil, reason when the executor cannot do it or the download fails.
	function Lib:WebImage(url, fileName)
		url = tostring(url or "")
		if url == "" then return "" end
		if not url:match("^https?://") then return url end -- rbxassetid:// and friends pass through
		if imageCache[url] then return imageCache[url] end
		local getAsset = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset) or nil
		if not getAsset or type(writefile) ~= "function" then return nil, "this executor has no getcustomasset" end
		pcall(function()
			if isfolder and not isfolder(Lib.Folder) then makefolder(Lib.Folder) end
			if isfolder and not isfolder(assetFolder()) then makefolder(assetFolder()) end
		end)
		local path = assetFolder() .. "/" .. (fileName or fileNameFor(url))
		local exists = false
		pcall(function() exists = type(isfile) == "function" and isfile(path) end)
		if not exists then
			local body = download(url)
			if not body or #body < 64 or body:sub(1, 1) == "<" or body:sub(1, 3) == "404" then return nil, "could not download " .. url end
			local ok, err = pcall(writefile, path, body)
			if not ok then return nil, "could not save image: " .. tostring(err) end
		end
		local ok, asset = pcall(getAsset, path)
		if not ok or type(asset) ~= "string" or asset == "" then return nil, "could not load saved image" end
		imageCache[url] = asset
		return asset
	end

	---------------------------------------------------------------- Background presets
	local assetBase = "https://raw.githubusercontent.com/7xtrnl/latte.lol-ui/main/assets/"
	Lib.Backgrounds = { None = "" }
	Lib.BackgroundNames = { "None" }
	local appliedBackground, backgroundRequest = "None", 0

	--- Adds (or replaces) a named background. `url` may be a web link or a Roblox asset id string.
	function Lib:RegisterBackground(name, url)
		assert(type(name) == "string" and name ~= "" and type(url) == "string", "RegisterBackground(name, url) expects two strings")
		if Lib.Backgrounds[name] == nil then table.insert(Lib.BackgroundNames, name) end
		Lib.Backgrounds[name] = url
		if Lib._backgroundDropdowns then
			for _, dropdown in ipairs(Lib._backgroundDropdowns) do pcall(function() dropdown:SetValues(Lib.BackgroundNames) end) end
		end
		return name
	end

	--- Switches the window background to a registered preset ("None" clears it).
	function Lib:SetBackground(name)
		name = name or "None"
		local url = Lib.Backgrounds[name]
		if url == nil then Lib:Notify("unknown background: " .. tostring(name), 3, "warning"); return false end
		appliedBackground = name
		backgroundRequest += 1
		local request = backgroundRequest
		if url == "" then Lib:SetTheme({ BackgroundPreset = name, BackgroundImage = "" }); return true end
		if Lib.Theme.BackgroundPreset ~= name then Lib:SetTheme({ BackgroundPreset = name }) end
		task.spawn(function()
			local asset, reason = Lib:WebImage(url)
			if Lib.Unloaded or request ~= backgroundRequest then return end
			if asset then Lib:SetTheme({ BackgroundImage = asset })
			else Lib:Notify("background failed: " .. tostring(reason), 4, "warning") end
		end)
		return true
	end

	Lib:RegisterBackground("Clean Espresso", assetBase .. "clean-espresso.png")
	Lib:RegisterBackground("Anime Spill", assetBase .. "anime-spill.png")
	Lib:RegisterBackground("Smug Cat", assetBase .. "smug-cat.png")
	Lib:RegisterBackground("Lofi Rooftop", assetBase .. "lofi-rooftop.png")

	-- A loaded config only stores the preset name; fetch its image again when it changes.
	Lib.Maid:Give(Lib.ThemeModule.Changed:Connect(function(theme)
		local name = theme.BackgroundPreset or "None"
		if name ~= appliedBackground and Lib.Backgrounds[name] ~= nil then Lib:SetBackground(name) end
	end))

	---------------------------------------------------------------- ESP
	local ESP = {
		Objects = {}, Changed = Lib.Signal.new(), Maid = U.Maid.new(), Created = false, Version = 0,
		Settings = {
			Enabled = false, Box = true, Name = true, HealthBar = true, Distance = false,
			Tracer = false, Chams = false, TeamCheck = false, MaxDistance = 2000,
			Glow = true, Gradient = true, Fill = true, FillImage = nil, FillTransparency = 0.75,
			GlowSize = 14, GlowOpacity = 0.65, GlowAnimation = "None", AnimationSpeed = 0.7,
			FillStyle = "Gradient", DistanceFade = false, FadeStart = 1200, FadeEnd = 2000,
			OffscreenArrows = false, ArrowSize = 18, ArrowMargin = 36,
			ArrowColor = Color3.fromRGB(65, 185, 255), ArrowDistance = true,
			ChamsStyle = "Static", ChamsOutlineColor = Color3.fromRGB(65, 185, 255),
			ChamsOutlineTransparency = 0.15, ChamsDepthMode = "AlwaysOnTop",
			BoxColor = Color3.fromRGB(255, 120, 120), BoxColor2 = Color3.fromRGB(255, 196, 120),
			ChamsColor = Color3.fromRGB(198, 149, 99),
			TextColor = Color3.fromRGB(255, 255, 255), ChamsTransparency = 0.6,
		},
	}
	Lib.ESP = ESP
	-- Pure helpers shared by the live renderer and preview. Opacity is 0..1.
	local function fadeOpacity(s, distance)
		if not s.DistanceFade then return 1 end
		local start = math.max(0, tonumber(s.FadeStart) or 1200)
		local finish = math.max(start + 1, tonumber(s.FadeEnd) or 2000)
		return 1 - math.clamp((distance - start) / (finish - start), 0, 1)
	end
	local function pulseAt(now, speed)
		return 0.5 + 0.5 * math.sin(now * math.clamp(tonumber(speed) or 0.7, 0.05, 5) * math.pi * 2)
	end
	local function arrowPlacement(dx, dy, width, height, margin)
		local length = math.sqrt(dx * dx + dy * dy)
		if length < 0.001 then dx, dy, length = 0, 1, 1 end
		dx, dy = dx / length, dy / length
		local mx = math.clamp(margin, 0, math.max(0, width / 2 - 1))
		local my = math.clamp(margin, 0, math.max(0, height / 2 - 1))
		local reachX = math.abs(dx) > 0.001 and (width / 2 - mx) / math.abs(dx) or math.huge
		local reachY = math.abs(dy) > 0.001 and (height / 2 - my) / math.abs(dy) or math.huge
		local reach = math.min(reachX, reachY)
		return width / 2 + dx * reach, height / 2 + dy * reach, (math.deg(math.atan2(dy, dx)) + 90) % 360
	end
	ESP.Math = { FadeOpacity = fadeOpacity, PulseAt = pulseAt, ArrowPlacement = arrowPlacement }
	local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
	local LOW, MID, HIGH = Color3.fromRGB(235, 87, 87), Color3.fromRGB(240, 200, 90), Color3.fromRGB(110, 220, 140)

	local function espText(parent, size)
		local label = C("TextLabel", {
			BackgroundTransparency = 1, Text = "", TextSize = size or Lib.Theme.TextSize, TextColor3 = WHITE,
			TextStrokeTransparency = 1, Size = UDim2.fromOffset(220, 14),
			AnchorPoint = Vector2.new(0.5, 0), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = parent,
		})
		Lib:Themed(label, { FontFace = "FontFace" })
		C("UIStroke", { Color = BLACK, Thickness = 1, Transparency = 0.35, LineJoinMode = Enum.LineJoinMode.Round, Parent = label })
		return label
	end
	-- Box fill is a pre-made gradient texture (white, transparent at the top -> opaque at the bottom),
	-- tinted with ImageColor3. Two copies (one flipped) give the two-colour gradient without UIGradient.
	-- Override with Lib:SetESP("FillImage", "rbxassetid://..." or a web link).
	local FILL_PNG = "\137\80\78\71\13\10\26\10\0\0\0\13\73\72\68\82\0\0\0\2\0\0\0\128\8\6\0\0\0\33\206\184\247\0\0\1\57\73\68\65\84\120\218\85\198\107\68\29\0\0\128\209\219\251\161\135\74\165\148\82\82\82\146\146\100\74\146\36\73\146\36\145\36\137\36\137\36\50\35\137\204\72\100\34\145\200\152\72\68\34\17\137\72\68\34\18\17\137\136\68\220\156\126\117\63\14\95\32\24\12\6\8\124\159\48\66\38\28\19\129\137\36\100\162\48\209\152\24\76\44\38\14\19\143\73\192\36\98\146\48\201\152\20\76\42\38\13\147\142\201\192\100\98\178\48\217\152\28\76\46\38\15\147\143\41\192\20\98\138\48\197\152\18\76\41\166\12\83\142\169\192\84\98\170\48\213\152\26\76\45\166\14\243\3\83\143\105\192\52\98\154\48\205\152\22\76\43\166\13\211\142\233\192\116\98\186\48\221\152\30\76\47\166\15\211\143\25\192\12\98\134\48\195\152\17\204\40\102\12\51\142\153\192\76\98\166\48\211\152\25\204\44\102\14\243\19\243\11\51\143\89\192\44\98\150\48\191\49\127\48\203\152\21\204\42\230\47\102\13\179\142\217\192\108\98\182\48\219\152\127\152\255\152\29\204\46\102\15\179\143\57\192\28\98\142\48\199\152\19\204\41\230\12\115\142\185\192\92\98\174\48\215\152\27\204\45\230\14\115\143\121\192\60\98\158\48\207\152\23\204\43\230\13\243\142\249\192\124\245\9\208\6\103\150\51\17\243\39\0\0\0\0\73\69\78\68\174\66\96\130"
	local FILL_FALLBACK = "rbxassetid://4155801252"
	local fillImage
	local function getFillImage()
		local custom = ESP.Settings.FillImage
		if type(custom) == "string" and custom ~= "" and not custom:match("^https?://") then return custom end
		if fillImage then return fillImage end
		fillImage = FILL_FALLBACK
		pcall(function()
			local getAsset = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset) or nil
			if not getAsset or type(writefile) ~= "function" then return end
			if isfolder and not isfolder(Lib.Folder) then makefolder(Lib.Folder) end
			if isfolder and not isfolder(assetFolder()) then makefolder(assetFolder()) end
			local path = assetFolder() .. "/esp-fill.png"
			writefile(path, FILL_PNG)
			local asset = getAsset(path)
			if type(asset) == "string" and asset ~= "" then fillImage = asset end
		end)
		return fillImage
	end
	local function fillLayer(parent, flipped)
		local img = C("ImageLabel", {
			BackgroundTransparency = 1, Image = "", ImageColor3 = WHITE, ScaleType = Enum.ScaleType.Stretch,
			Size = UDim2.fromScale(1, 1), Rotation = flipped and 180 or 0, Parent = parent,
		})
		C("UICorner", { CornerRadius = UDim.new(0, 3), Parent = img })
		return img
	end

	--- Builds the 2D pieces shared by the in-game ESP and the menu preview.
	local function buildParts(parent)
		local o = { Version = -1 }
		o.Box = C("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 1, Visible = false, Parent = parent })
		C("UICorner", { CornerRadius = UDim.new(0, 3), Parent = o.Box })
		-- Nested, low-opacity strokes approximate a soft halo without external textures.
		-- These are siblings of the box: clipping fill animations never cuts off the glow.
		o.GlowLayers = {}
		for i = 1, 10 do
			local frame = C("Frame", { BackgroundTransparency = 1, Visible = false, Parent = parent })
			C("UICorner", { CornerRadius = UDim.new(0, 3), Parent = frame })
			local stroke = C("UIStroke", { Color = WHITE, Thickness = 2, Transparency = 1, Parent = frame })
			local gradient = C("UIGradient", { Rotation = 90, Parent = stroke })
			o.GlowLayers[i] = { Frame = frame, Stroke = stroke, Gradient = gradient }
		end
		o.FillCanvas = C("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, Size = UDim2.fromScale(1, 1), Parent = o.Box })
		o.FillSolid = C("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = o.FillCanvas })
		o.FillGradient = C("UIGradient", { Rotation = 90, Parent = o.FillSolid })
		o.Scanline = C("Frame", { BackgroundColor3 = WHITE, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.18, 0), Parent = o.FillCanvas })
		o.ScanGradient = C("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.3), NumberSequenceKeypoint.new(1, 1) }), Parent = o.Scanline })
		o.FillBottom = fillLayer(o.Box, false) -- second colour, strongest at the feet
		o.FillTop = fillLayer(o.Box, true)     -- first colour, strongest at the head
		o.BoxStroke = C("UIStroke", { Color = WHITE, Thickness = 1.5, LineJoinMode = Enum.LineJoinMode.Round, Parent = o.Box })
		o.BoxGradient = C("UIGradient", { Rotation = 90, Parent = o.BoxStroke })
		o.HealthBack = C("Frame", { BackgroundColor3 = BLACK, BackgroundTransparency = 0.35, Visible = false, Parent = parent })
		C("UICorner", { CornerRadius = UDim.new(0, 2), Parent = o.HealthBack })
		o.HealthGlow = C("UIStroke", { Color = HIGH, Thickness = 2, Transparency = 0.8, Parent = o.HealthBack })
		o.HealthClip = C("Frame", { BackgroundTransparency = 1, ClipsDescendants = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 1, 1, -1), Size = UDim2.new(1, -2, 0, 0), Parent = o.HealthBack })
		o.HealthFill = C("Frame", { BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), Parent = o.HealthClip })
		C("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, HIGH), ColorSequenceKeypoint.new(0.55, MID), ColorSequenceKeypoint.new(1, LOW) }), Parent = o.HealthFill })
		o.Tracer = C("Frame", { BackgroundColor3 = WHITE, AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = parent })
		o.TracerGradient = C("UIGradient", { Transparency = NumberSequence.new(1, 0.1), Parent = o.Tracer })
		o.NameLabel = espText(parent, 12)
		o.NameGradient = C("UIGradient", { Parent = o.NameLabel })
		o.DistanceLabel = espText(parent, 11)
		o.Arrow = C("TextLabel", { Text = "▲", Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = WHITE,
			BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(32, 32), Visible = false, Parent = parent })
		o.ArrowStroke = C("UIStroke", { Color = BLACK, Thickness = 1, Transparency = 0.3, Parent = o.Arrow })
		o.ArrowLabel = espText(parent, 11)
		return o
	end
	--- Pushes colours into the pieces; only does work after a setting changed.
	local function applyStyle(o, s)
		if o.Version == ESP.Version then return end
		o.Version = ESP.Version
		local first = s.BoxColor
		local second = s.Gradient and (s.BoxColor2 or first) or first
		local colors = ColorSequence.new(first, second)
		o.BoxGradient.Color = colors; o.TracerGradient.Color = colors
		for _, layer in ipairs(o.GlowLayers) do layer.Gradient.Color = colors end
		o.FillGradient.Color = colors
		local image = s.Fill and getFillImage() or ""
		if type(s.FillImage) == "string" and s.FillImage:match("^https?://") and s.Fill then
			task.spawn(function()
				local asset = Lib:WebImage(s.FillImage)
				if asset and o.FillBottom.Parent then o.FillBottom.Image = asset; o.FillTop.Image = asset end
			end)
		end
		o.FillBottom.Image = image; o.FillTop.Image = image
		o.FillBottom.ImageColor3 = second; o.FillTop.ImageColor3 = first
		local strength = math.clamp(tonumber(s.FillTransparency) or 0.75, 0, 1)
		o.FillBottom.ImageTransparency = strength
		o.FillTop.ImageTransparency = math.min(1, strength + 0.12)
		o.FillBottom.Visible = s.Fill and (s.FillStyle or "Gradient") == "Gradient"; o.FillTop.Visible = o.FillBottom.Visible
		o.NameGradient.Color = s.Gradient and ColorSequence.new(WHITE:Lerp(first, 0.35), WHITE:Lerp(second, 0.75)) or ColorSequence.new(s.TextColor)
		o.Box.BackgroundTransparency = 1
		o.HealthGlow.Enabled = false
		o.DistanceLabel.TextColor3 = s.TextColor; o.DistanceLabel.TextTransparency = 0.25
	end
	local function chamsAppearance(s, now, distance)
		local color = s.ChamsColor
		local opacity = 1 - math.clamp(tonumber(s.ChamsTransparency) or 0.6, 0, 1)
		if s.ChamsStyle == "Rainbow" then
			color = Color3.fromHSV((now * math.clamp(tonumber(s.AnimationSpeed) or 0.7, 0.05, 5) * 0.2) % 1, 0.75, 1)
		elseif s.ChamsStyle == "Breathe" then
			opacity *= 0.35 + 0.65 * pulseAt(now, s.AnimationSpeed)
		elseif s.ChamsStyle == "Color shift" then
			color = color:Lerp(s.ChamsOutlineColor or color, pulseAt(now, s.AnimationSpeed))
		end
		local outline = s.ChamsOutlineColor or color
		local outlineOpacity = 1 - math.clamp(tonumber(s.ChamsOutlineTransparency) or 0.15, 0, 1)
		if s.ChamsStyle == "Outline only" then opacity = 0 end
		local alpha = fadeOpacity(s, distance)
		return color, 1 - opacity * alpha, outline, 1 - outlineOpacity * alpha
	end
	local function animateParts(o, s, x, y, w, h, distance)
		local now = os.clock()
		local alpha = fadeOpacity(s, distance)
		local glow = math.clamp(tonumber(s.GlowOpacity) or 0.65, 0, 1)
		if s.GlowAnimation == "Pulse" then glow *= 0.4 + 0.6 * pulseAt(now, s.AnimationSpeed) end
		o.BoxStroke.Transparency = 1 - alpha
		local spread = math.clamp(tonumber(s.GlowSize) or 14, 2, 40)
		for i, layer in ipairs(o.GlowLayers) do
			local t = i / #o.GlowLayers
			local pad = spread * t
			layer.Frame.Visible = s.Box and s.Glow and alpha > 0
			layer.Frame.Position = UDim2.fromOffset(x - pad, y - pad)
			layer.Frame.Size = UDim2.fromOffset(w + pad * 2, h + pad * 2)
			layer.Stroke.Thickness = spread / #o.GlowLayers + 1
			layer.Stroke.Transparency = 1 - (1 - t) ^ 1.7 * glow * alpha * 0.42
			layer.Gradient.Rotation = s.GlowAnimation == "Rotate" and (now * (tonumber(s.AnimationSpeed) or 0.7) * 90) % 360 or 90
		end
		local style = s.FillStyle or "Gradient"
		local fillOpacity = (1 - math.clamp(tonumber(s.FillTransparency) or 0.75, 0, 1)) * alpha
		o.FillBottom.ImageTransparency = 1 - fillOpacity
		o.FillTop.ImageTransparency = 1 - math.max(0, fillOpacity - 0.12 * alpha)
		o.FillSolid.Visible = s.Fill and style ~= "Gradient"
		o.FillGradient.Enabled = style ~= "Solid"
		if style == "Pulse" then fillOpacity *= 0.25 + 0.75 * pulseAt(now, s.AnimationSpeed) end
		o.FillSolid.BackgroundColor3 = s.BoxColor
		o.FillSolid.BackgroundTransparency = 1 - fillOpacity
		if style == "Rainbow" then
			local hue = (now * (tonumber(s.AnimationSpeed) or 0.7) * 0.2) % 1
			o.FillSolid.BackgroundColor3 = WHITE
			o.FillGradient.Color = ColorSequence.new(Color3.fromHSV(hue, 0.7, 1), Color3.fromHSV((hue + 0.18) % 1, 0.7, 1))
		else
			o.FillSolid.BackgroundColor3 = style == "Solid" and s.BoxColor or WHITE
		end
		o.Scanline.Visible = s.Fill and style == "Scanline"
		o.Scanline.BackgroundColor3 = s.BoxColor2 or s.BoxColor
		o.Scanline.BackgroundTransparency = 1 - math.min(1, fillOpacity * 2)
		o.Scanline.Position = UDim2.fromScale(0, (now * (tonumber(s.AnimationSpeed) or 0.7)) % 1.18 - 0.18)
		o.HealthBack.BackgroundTransparency = 1 - 0.65 * alpha
		o.HealthFill.BackgroundTransparency = 1 - alpha
		o.HealthGlow.Enabled = s.Glow and s.HealthBar
		o.HealthGlow.Transparency = 1 - 0.2 * glow * alpha
		o.Tracer.BackgroundTransparency = 1 - alpha
		for _, label in ipairs({ o.NameLabel, o.DistanceLabel }) do
			label.TextTransparency = 1 - alpha * (label == o.DistanceLabel and 0.75 or 1)
			for _, child in ipairs(label:GetChildren()) do
				if child:IsA("UIStroke") then child.Transparency = 1 - 0.65 * alpha end
			end
		end
	end
	--- Lays the pieces out around a screen rectangle (x, y = top-left corner in pixels).
	local function layoutParts(o, s, x, y, w, h, name, health, distance)
		applyStyle(o, s)
		o.Box.Visible = s.Box
		if s.Box then
			o.Box.Position = UDim2.fromOffset(x, y); o.Box.Size = UDim2.fromOffset(w, h)
		end
		o.HealthBack.Visible = s.HealthBar
		if s.HealthBar then
			health = math.clamp(health or 1, 0, 1)
			o.HealthBack.Position = UDim2.fromOffset(x - 9, y); o.HealthBack.Size = UDim2.fromOffset(4, h)
			o.HealthClip.Size = UDim2.new(1, -2, 0, math.floor((h - 2) * health + 0.5))
			o.HealthFill.Size = UDim2.new(1, 0, 0, h - 2)
			if s.Glow then o.HealthGlow.Color = health < 0.5 and LOW:Lerp(MID, health * 2) or MID:Lerp(HIGH, (health - 0.5) * 2) end
		end
		o.NameLabel.Visible = s.Name
		if s.Name then
			o.NameLabel.Text = name or ""
			o.NameLabel.Position = UDim2.fromOffset(x + w / 2, y - 18)
		end
		o.DistanceLabel.Visible = s.Distance
		if s.Distance then
			o.DistanceLabel.Text = tostring(math.floor((distance or 0) + 0.5)) .. "m"
			o.DistanceLabel.Position = UDim2.fromOffset(x + w / 2, y + h + 4)
		end
	end
	--- Draws the tracer as a line that fades in from its start point.
	local function layoutTracer(o, s, fromX, fromY, toX, toY)
		o.Tracer.Visible = s.Tracer
		if not s.Tracer then return end
		local dx, dy = toX - fromX, toY - fromY
		o.Tracer.Position = UDim2.fromOffset((fromX + toX) / 2, (fromY + toY) / 2)
		o.Tracer.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), s.Glow and 2 or 1)
		o.Tracer.Rotation = math.deg(math.atan2(dy, dx))
	end
	local function hideParts(o)
		o.Box.Visible = false; o.HealthBack.Visible = false
		o.Tracer.Visible = false; o.NameLabel.Visible = false; o.DistanceLabel.Visible = false
		o.Arrow.Visible = false; o.ArrowLabel.Visible = false
		for _, layer in ipairs(o.GlowLayers) do layer.Frame.Visible = false end
	end

	local function drawArrow(o, s, cam, position, distance)
		if not s.OffscreenArrows then return end
		local view = cam.ViewportSize
		local projected = cam:WorldToViewportPoint(position)
		local dx, dy = projected.X - view.X / 2, projected.Y - view.Y / 2
		if projected.Z <= 0 then dx, dy = -dx, -dy end
		local size = math.clamp(tonumber(s.ArrowSize) or 18, 8, 36)
		local margin = math.max(size + 18, tonumber(s.ArrowMargin) or 36)
		local x, y, rotation = arrowPlacement(dx, dy, view.X, view.Y, margin)
		local alpha = fadeOpacity(s, distance)
		o.Arrow.Visible = alpha > 0
		o.Arrow.Position = UDim2.fromOffset(x, y); o.Arrow.Rotation = rotation
		o.Arrow.TextSize = size; o.Arrow.TextColor3 = s.ArrowColor or s.BoxColor
		o.Arrow.TextTransparency = 1 - alpha; o.ArrowStroke.Transparency = 1 - 0.7 * alpha
		o.ArrowLabel.Visible = s.ArrowDistance and alpha > 0
		o.ArrowLabel.Text = tostring(math.floor(distance + 0.5)) .. "m"
		-- Offset inward, not past the viewport edge; label remains upright.
		local ux, uy = x - view.X / 2, y - view.Y / 2
		local length = math.max(1, math.sqrt(ux * ux + uy * uy))
		o.ArrowLabel.Position = UDim2.fromOffset(x - ux / length * 30, y - uy / length * 30 - 7)
		o.ArrowLabel.Size = UDim2.fromOffset(60, 14)
		o.ArrowLabel.TextTransparency = 1 - alpha
		for _, child in ipairs(o.ArrowLabel:GetChildren()) do
			if child:IsA("UIStroke") then child.Transparency = 1 - 0.65 * alpha end
		end
	end

	local function rebuildParts(o)
		local parts = {}
		local char = o.Character
		if char then
			for _, d in ipairs(char:GetDescendants()) do
				if d:IsA("BasePart") then parts[#parts + 1] = d end
			end
		end
		o.Parts = parts
		o.Dirty = false
	end
	local function setCharacter(o, char)
		for _, c in ipairs(o.CharConns) do c:Disconnect() end
		o.CharConns = {}
		o.Character = char
		o.Humanoid = nil
		o.Dirty = true
		if not char then return end
		local function dirty() o.Dirty = true end
		o.CharConns[1] = char.DescendantAdded:Connect(dirty)
		o.CharConns[2] = char.DescendantRemoving:Connect(dirty)
	end
	local function addPlayer(player)
		if player == LocalPlayer or ESP.Objects[player] or not ESP.Gui then return end
		local holder = C("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = ESP.Gui })
		local o = buildParts(holder)
		o.Holder = holder
		o.Parts = {}; o.CharConns = {}; o.Dirty = true
		o.Highlight = C("Highlight", {
			Enabled = false, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
			OutlineTransparency = 0, Parent = ESP.Gui,
		})
		o.AddedConn = player.CharacterAdded:Connect(function(char) setCharacter(o, char) end)
		o.RemovingConn = player.CharacterRemoving:Connect(function() setCharacter(o, nil) end)
		setCharacter(o, player.Character)
		ESP.Objects[player] = o
	end
	local function removePlayer(player)
		local o = ESP.Objects[player]
		if not o then return end
		ESP.Objects[player] = nil
		if o.AddedConn then o.AddedConn:Disconnect() end
		if o.RemovingConn then o.RemovingConn:Disconnect() end
		for _, c in ipairs(o.CharConns) do c:Disconnect() end
		pcall(function() o.Holder:Destroy() end); pcall(function() o.Highlight:Destroy() end)
	end

	local wasActive = false
	local function step()
		local s = ESP.Settings
		if not s.Enabled then
			if wasActive then
				wasActive = false
				for _, o in pairs(ESP.Objects) do hideParts(o); o.Highlight.Enabled = false; o.Highlight.Adornee = nil end
			end
			return
		end
		wasActive = true
		local cam = workspace.CurrentCamera
		if not cam then
			for _, o in pairs(ESP.Objects) do hideParts(o); o.Highlight.Enabled = false; o.Highlight.Adornee = nil end
			return
		end
		local view = cam.ViewportSize
		local vw, vh = view.X, view.Y
		local camPos = cam.CFrame.Position
		local myTeam = LocalPlayer and LocalPlayer.Team
		local includeTools = s.IncludeTools ~= false
		local maxDist = tonumber(s.MaxDistance) or 2000
		local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
		for player, o in pairs(ESP.Objects) do
			local char = o.Character
			local show = char ~= nil and char.Parent ~= nil
			if show and s.TeamCheck and myTeam ~= nil and player.Team == myTeam then show = false end
			local hum = o.Humanoid
			if show then
				if not hum or hum.Parent ~= char then
					hum = char:FindFirstChildOfClass("Humanoid")
					o.Humanoid = hum
				end
				if not hum or hum.Health <= 0 then show = false end
			end
			local distance = 0
			if show then
				distance = (char:GetPivot().Position - camPos).Magnitude
				if maxDist > 0 and distance > maxDist then show = false end
			end
			local chams = show and s.Chams
			o.Highlight.Enabled = chams
			o.Highlight.Adornee = chams and char or nil
			if chams then
				local color, transparency, outline, outlineTransparency = chamsAppearance(s, os.clock(), distance)
				o.Highlight.FillColor = color; o.Highlight.FillTransparency = transparency
				o.Highlight.OutlineColor = outline; o.Highlight.OutlineTransparency = outlineTransparency
				o.Highlight.DepthMode = s.ChamsDepthMode == "Occluded" and Enum.HighlightDepthMode.Occluded or Enum.HighlightDepthMode.AlwaysOnTop
			end
			o.Arrow.Visible = false; o.ArrowLabel.Visible = false
			local drawn = false
			if show then
				if o.Dirty then rebuildParts(o) end
				local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
				local any = false
				for _, part in ipairs(o.Parts) do
					if part.Transparency < 1 and part.Parent then
						if includeTools or not part:FindFirstAncestorOfClass("Tool") then
							local cf = part.CFrame
							local half = part.Size * 0.5
							local p = cf.Position
							local rx = cf.RightVector * half.X
							local uy = cf.UpVector * half.Y
							local lz = cf.LookVector * half.Z
							for sx = -1, 1, 2 do
								local a = p + rx * sx
								for sy = -1, 1, 2 do
									local b = a + uy * sy
									for sz = -1, 1, 2 do
										local pt = cam:WorldToViewportPoint(b + lz * sz)
										if pt.Z > 0.05 then
											any = true
											local px, py = pt.X, pt.Y
											if px < minX then minX = px end
											if px > maxX then maxX = px end
											if py < minY then minY = py end
											if py > maxY then maxY = py end
										end
									end
								end
							end
						end
					end
				end
				if any and maxX >= 0 and maxY >= 0 and minX <= vw and minY <= vh then
					local x0 = max(floor(minX), -4)
					local y0 = max(floor(minY), -4)
					local x1 = min(ceil(maxX), vw + 4)
					local y1 = min(ceil(maxY), vh + 4)
					if x1 - x0 < 3 then x1 = x0 + 3 end
					if y1 - y0 < 3 then y1 = y0 + 3 end
					drawn = true
					local w, h = x1 - x0, y1 - y0
					layoutParts(o, s, x0, y0, w, h, player.DisplayName, hum.MaxHealth > 0 and hum.Health / hum.MaxHealth or 1, distance)
					layoutTracer(o, s, vw / 2, vh, (x0 + x1) / 2, y1)
					animateParts(o, s, x0, y0, w, h, distance)
				end
			end
			if not drawn then
				hideParts(o)
				if show then drawArrow(o, s, cam, char:GetPivot().Position, distance) end
			end
		end
	end

	function ESP:Set(a, b)
		local changes = type(a) == "table" and a or { [a] = b }
		for key, value in pairs(changes) do
			self.Settings[key] = value
		end
		self.Version += 1
		self.Changed:Fire(self.Settings)
		return self
	end
	function ESP:Get(key) if key then return self.Settings[key] end; return self.Settings end
	function ESP:OnChanged(fn) return self.Changed:Connect(fn) end
	function ESP:Destroy()
		if not self.Created then return end
		self.Created = false; self.Settings.Enabled = false
		for player in pairs(table.clone(self.Objects)) do removePlayer(player) end
		self.Maid:Clean(); self.Gui = nil; wasActive = false
	end

	--- Creates the player ESP (box, name, health bar, distance, tracer, chams). Safe to call twice.
	--- Nothing is drawn until Enabled is true.
	function Lib:CreateESP(settings)
		assert(not self.Unloaded, "library is unloaded")
		if not ESP.Created then
			ESP.Created = true
			ESP.Gui = C("ScreenGui", { Name = U.RandomName(), ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 50, Parent = Lib.ScreenGui.Parent })
			pcall(function() ESP.Gui.ScreenInsets = Enum.ScreenInsets.None end)
			ESP.Maid:Give(ESP.Gui)
			ESP.Maid:Give(Players.PlayerAdded:Connect(addPlayer))
			ESP.Maid:Give(Players.PlayerRemoving:Connect(removePlayer))
			local bindName = "LatteESP_" .. U.RandomName()
			local bound = pcall(function() RunService:BindToRenderStep(bindName, Enum.RenderPriority.Camera.Value + 1, step) end)
			if bound then
				ESP.Maid:Give(function() pcall(function() RunService:UnbindFromRenderStep(bindName) end) end)
			else
				ESP.Maid:Give(RunService.RenderStepped:Connect(step))
			end
			for _, player in ipairs(Players:GetPlayers()) do addPlayer(player) end
		end
		if type(settings) == "table" then ESP:Set(settings) end
		return ESP
	end

	--- Changes ESP settings: Lib:SetESP({ Enabled = true, Chams = false }) or Lib:SetESP("Box", true).
	function Lib:SetESP(a, b)
		if not ESP.Created then Lib:CreateESP() end
		return ESP:Set(a, b)
	end
	Lib.Maid:Give(function() ESP:Destroy(); ESP.Changed:Destroy() end)

	---------------------------------------------------------------- ESP preview
	local function isShown(gui)
		local current = gui
		while current do
			if current:IsA("GuiObject") and not current.Visible then return false end
			if current:IsA("ScreenGui") then return current.Enabled end
			current = current.Parent
		end
		return false
	end

	--- Adds a live ESP preview card to a section: a slowly turning copy of your character with the
	--- current ESP settings drawn on it. Drag its title bar to pull it out of the menu as a floating
	--- window; drop it back on its slot (or press "dock") to return it.
	function Lib:CreateESPPreview(section, opts)
		opts = opts or {}
		local height = opts.Height or 260
		local element = Lib.Element.new(Lib.Element.Extend("EspPreview"), section, nil, { Height = height, IgnoreConfig = true })
		local dock = element.Root
		local self = { Element = element, Maid = U.Maid.new(), Detached = false }

		local placeholder = U.Text({ Text = "preview is popped out · click to dock", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = dock }, "DimText", "TextButton")
		local float = C("Frame", { BackgroundTransparency = 1, Visible = false, Size = UDim2.fromOffset(240, height), Parent = Lib.WidgetGui })
		self.Maid:Give(float)

		local card = C("Frame", { Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = dock })
		self.Maid:Give(card)
		Lib:Themed(card, { BackgroundColor3 = "Background" }); U.Stroke(card, "Outline"); U.Corner(card, 6)
		local HEAD, PADDING, FOOT = 26, 8, 20
		local header = C("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.new(1, 0, 0, HEAD), Parent = card })
		local dot = C("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), Size = UDim2.fromOffset(6, 6), Parent = header })
		Lib:Themed(dot, { BackgroundColor3 = "Accent" }); C("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
		U.Text({ Text = "esp preview", Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -96, 1, 0), Parent = header }, "Text")
		local dockButton = U.Text({ Text = "pop out", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), Size = UDim2.new(0, 60, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = header }, "DimText", "TextButton")
		local line = C("Frame", { BackgroundColor3 = WHITE, Position = UDim2.fromOffset(0, HEAD), Size = UDim2.new(1, 0, 0, 1), Parent = card })
		Lib:Themed(C("UIGradient", { Parent = line }), { Color = function(t) return ColorSequence.new(t.Accent, t.Background) end })

		-- inset stage with its own rounded border, so the drawings never touch the card edges
		local stage = C("Frame", { BackgroundColor3 = WHITE, ClipsDescendants = true, Position = UDim2.fromOffset(PADDING, HEAD + 1 + PADDING), Size = UDim2.new(1, -PADDING * 2, 1, -(HEAD + 1 + PADDING * 2 + FOOT)), Parent = card })
		Lib:Themed(C("UIGradient", { Rotation = 90, Parent = stage }), { Color = function(t) return ColorSequence.new(t.Main, t.Background) end })
		U.Stroke(stage, "Outline"); U.Corner(stage, 4)
		-- faint grid and a floor shadow under the character
		for i = 1, 5 do
			local gx = C("Frame", { BorderSizePixel = 0, BackgroundTransparency = 0.965, BackgroundColor3 = WHITE, Position = UDim2.fromScale(i / 6, 0), Size = UDim2.new(0, 1, 1, 0), Parent = stage })
			local gy = C("Frame", { BorderSizePixel = 0, BackgroundTransparency = 0.965, BackgroundColor3 = WHITE, Position = UDim2.fromScale(0, i / 6), Size = UDim2.new(1, 0, 0, 1), Parent = stage })
			gx.ZIndex, gy.ZIndex = 1, 1
		end
		local floor = C("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.9), Size = UDim2.fromScale(0.5, 0.06), BackgroundColor3 = BLACK, BackgroundTransparency = 0.55, Parent = stage })
		C("UICorner", { CornerRadius = UDim.new(1, 0), Parent = floor })
		local footer = U.Text({ Text = "", RichText = true, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -2), Size = UDim2.new(1, -24, 0, FOOT), Parent = card }, "DimText")
		local function updateFooter(s)
			local on = {}
			for _, k in ipairs({ "Box", "Fill", "Glow", "Name", "HealthBar", "Distance", "Tracer", "Chams" }) do
				if s[k] then table.insert(on, (k == "HealthBar" and "health" or k:lower())) end
			end
			footer.Text = (#on > 0 and table.concat(on, "  ·  ") or "nothing enabled") .. '  <font transparency="0.5">· drag to rotate</font>'
		end
		local viewport = C("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Ambient = Color3.fromRGB(190, 190, 190), LightColor = WHITE, LightDirection = Vector3.new(-1, -1, -1), Parent = stage })
		local camera = C("Camera", { Parent = viewport }); viewport.CurrentCamera = camera
		local world = C("WorldModel", { Parent = viewport })
		local chamsViewport = C("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2, Ambient = WHITE, LightColor = WHITE, LightDirection = Vector3.new(-1, -1, -1), Visible = false, Parent = stage })
		chamsViewport.CurrentCamera = camera
		local chamsWorld = C("WorldModel", { Parent = chamsViewport })
		local overlay = C("TextButton", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = stage })
		local parts = buildParts(overlay)
		local empty = U.Text({ Text = "no character to preview", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = overlay }, "DimText")

		local model, chamsModel, center, front, distance, modelSize
		local angle, rotating, clock = 0, false, 0
		local lastChams, lastChamsColor = nil, nil

		local function draw()
			if self.Destroyed then return end
			local s = ESP.Settings
			updateFooter(s)
			floor.Visible = model ~= nil
			empty.Visible = model == nil
			chamsViewport.Visible = s.Chams == true and chamsModel ~= nil
			if chamsViewport.Visible then
				local color, transparency = chamsAppearance(s, os.clock(), 25)
				chamsViewport.ImageColor3 = color
				chamsViewport.ImageTransparency = transparency
			end
			if not model or not modelSize then hideParts(parts); return end
			local area = overlay.AbsoluteSize
			local vs = camera.ViewportSize
			local sx, sy = (vs.X <= 1 and area.X or area.X / vs.X), (vs.Y <= 1 and area.Y or area.Y / vs.Y)
			local minX, minY = math.huge, math.huge
			local maxX, maxY = -math.huge, -math.huge
			local anyInFront = false
			for _, part in ipairs(model:GetChildren()) do
				if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 1 then
					local cf, half = part.CFrame, part.Size * 0.5
					for ix = -1, 1, 2 do
						for iy = -1, 1, 2 do
							for iz = -1, 1, 2 do
								local p = camera:WorldToViewportPoint(cf:PointToWorldSpace(Vector3.new(half.X * ix, half.Y * iy, half.Z * iz)))
								if p.Z > 0 then
									anyInFront = true
									local px, py = p.X * sx, p.Y * sy
									if px < minX then minX = px end
									if py < minY then minY = py end
									if px > maxX then maxX = px end
									if py > maxY then maxY = py end
								end
							end
						end
					end
				end
			end
			if not anyInFront or maxX <= minX or maxY <= minY then hideParts(parts); return end
			local x, y = math.floor(minX), math.floor(minY)
			local w, h = math.floor(maxX - minX), math.floor(maxY - minY)
			local cx = (minX + maxX) / 2
			local health = 0.65 + 0.35 * math.sin(clock * 0.8)
			layoutParts(parts, s, x, y, w, h, LocalPlayer and LocalPlayer.DisplayName or "Player", health, 25)
			layoutTracer(parts, s, area.X / 2, area.Y, cx, y + h)
			animateParts(parts, s, x, y, w, h, 25)
		end

		--- Takes a fresh copy of the character (or opts.Model) and redraws.
		function self:Refresh()
			if self.Destroyed then return self end
			if model then model:Destroy(); model = nil end
			if chamsModel then chamsModel:Destroy(); chamsModel = nil end
			local source = opts.Model or (LocalPlayer and LocalPlayer.Character)
			local s = ESP.Settings
			pcall(function()
				if typeof(source) ~= "Instance" then return end
				local was = source.Archivable
				source.Archivable = true
				local clone = source:Clone()
				source.Archivable = was
				if not clone then return end
				for _, d in ipairs(clone:GetDescendants()) do
					if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") then d:Destroy() end
				end
				clone.Parent = world
				local chamsClone = clone:Clone()
				for _, d in ipairs(chamsClone:GetDescendants()) do
					if d:IsA("BasePart") then
						d.Color = WHITE; d.Material = Enum.Material.SmoothPlastic
						if d:IsA("MeshPart") then d.TextureID = "" end
					elseif d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("Decal") or d:IsA("SurfaceAppearance") then d:Destroy()
					elseif d:IsA("SpecialMesh") then d.TextureId = "" end
				end
				chamsClone.Parent = chamsWorld
				chamsModel = chamsClone
				local cf, size
				if clone:IsA("Model") then cf, size = clone:GetBoundingBox() else cf, size = clone.CFrame, clone.Size end
				local root = clone:IsA("Model") and clone:FindFirstChild("HumanoidRootPart")
				local look = root and root.CFrame.LookVector or cf.LookVector
				look = Vector3.new(look.X, 0, look.Z)
				front = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
				center, modelSize = cf.Position, size
				distance = (size.Y / 2) / math.tan(math.rad(camera.FieldOfView / 2)) * 1.4 + math.max(size.X, size.Z) / 2
				model = clone
			end)
			lastChams, lastChamsColor = s.Chams, s.ChamsColor
			draw()
			return self
		end

		--- Pulls the preview out of the menu into a floating window. `position` is optional (Vector2, pixels).
		function self:Detach(position)
			if self.Destroyed or self.Detached then return self end
			local at, size = position or card.AbsolutePosition, card.AbsoluteSize
			self.Detached = true
			float.Size = UDim2.fromOffset(math.max(180, size.X), math.max(160, size.Y))
			float.Position = UDim2.fromOffset(at.X, at.Y); float.Visible = true
			card.Parent = float
			dock.Size = UDim2.new(1, 0, 0, 26); placeholder.Visible = true; dockButton.Text = "dock"
			return self
		end
		--- Puts the preview back into its section.
		function self:Dock()
			if self.Destroyed or not self.Detached then return self end
			self.Detached = false
			card.Parent = dock; float.Visible = false
			dock.Size = UDim2.new(1, 0, 0, height); placeholder.Visible = false; dockButton.Text = "pop out"
			return self
		end
		function self:Destroy()
			if self.Destroyed then return end
			self.Destroyed = true; self.Maid:Clean()
			pcall(function() element:Destroy() end)
		end

		-- Title bar: drag to pull out, drag to move, drop on the empty slot to dock again.
		self.Maid:Give(header.InputBegan:Connect(function(input)
			if not U.IsClick(input) then return end
			local start = Vector2.new(input.Position.X, input.Position.Y)
			local origin = self.Detached and float.AbsolutePosition or nil
			Lib.Input.BeginDrag(input, function(move)
				if self.Destroyed then return end
				local delta = Vector2.new(move.Position.X, move.Position.Y) - start
				if not self.Detached then
					if delta.Magnitude < 10 then return end
					origin = card.AbsolutePosition
					self:Detach(origin)
				end
				local screen, size = U.ScreenSize(), float.AbsoluteSize
				float.Position = UDim2.fromOffset(
					math.floor(math.clamp(origin.X + delta.X, 0, math.max(0, screen.X - size.X))),
					math.floor(math.clamp(origin.Y + delta.Y, 0, math.max(0, screen.Y - size.Y))))
			end, function()
				if self.Detached and not self.Destroyed and isShown(dock) and U.IsInside(dock, U.MousePos()) then self:Dock() end
			end, "drag")
		end))
		self.Maid:Give(dockButton.Activated:Connect(function()
			if self.Detached then self:Dock() else
				local at = card.AbsolutePosition
				self:Detach(Vector2.new(at.X + card.AbsoluteSize.X + 24, at.Y))
			end
		end))
		self.Maid:Give(placeholder.Activated:Connect(function() self:Dock() end))
		-- Drag on the character to turn it yourself.
		self.Maid:Give(overlay.InputBegan:Connect(function(input)
			if not U.IsClick(input) then return end
			local startX, startAngle = input.Position.X, angle
			rotating = true
			Lib.Input.BeginDrag(input, function(move) angle = startAngle - (move.Position.X - startX) * 0.012 end, function() rotating = false end, "drag")
		end))
		self.Maid:Give(RunService.RenderStepped:Connect(function(dt)
			if self.Destroyed or not model or not center then return end
			if not self.Detached and not isShown(dock) then return end
			clock += dt
			if not rotating and opts.Spin ~= false then angle += dt * 0.45 end
			local direction = CFrame.Angles(0, angle, 0):VectorToWorldSpace(front)
			camera.CFrame = CFrame.lookAt(center + direction * distance + Vector3.new(0, modelSize.Y * 0.06, 0), center)
			draw()
		end))
		self.Maid:Give(ESP.Changed:Connect(function(s)
			if s.Chams ~= lastChams or (s.Chams and s.ChamsColor ~= lastChamsColor) then self:Refresh() else draw() end
		end))
		if LocalPlayer and not opts.Model then
			self.Maid:Give(LocalPlayer.CharacterAdded:Connect(function()
				task.delay(1.5, function() self:Refresh() end)
			end))
		end
		self.Maid:Give(dock.Destroying:Connect(function() self.Destroyed = true; self.Maid:Clean() end))
		Lib.Maid:Give(self)
		task.defer(function() self:Refresh() end)
		return self
	end

	return true
end

end
__factories["Windows/Presets"] = function()

return function(Lib)
 --- Adds the complete saved-config management section.
 function Lib:CreateConfigSection(tab, side)
  local section = tab:AddSection("Configurations", side or "Left")
  local list = section:AddDropdown({ Text = "Saved configs", Values = Lib:ListConfigs(), AllowNull = true, Searchable = true, IgnoreConfig = true })
  local name = section:AddInput({ Text = "Name", Default = "default", Finished = true, IgnoreConfig = true })
  local function report(ok, message) Lib:Notify(message, 3, ok and "success" or "warning"); list:SetValues(Lib:ListConfigs()) end
  section:AddButton({ Text = "Load", Callback = function() report(Lib:LoadConfig(list:Get())) end }):AddButton({ Text = "Save", Callback = function() report(Lib:SaveConfig(list:Get() or name:Get())) end })
  section:AddButton({ Text = "Create", Callback = function()
   if table.find(Lib:ListConfigs(), name:Get()) then report(false, "config already exists"); return end
   local ok, message = Lib:SaveConfig(name:Get()); report(ok, message); if ok then list:Set(name:Get()) end
  end }):AddButton({ Text = "Remove", DoubleClick = true, Callback = function() report(Lib:DeleteConfig(list:Get())) end })
  section:AddButton({ Text = "Refresh", Callback = function() list:SetValues(Lib:ListConfigs()) end })
  section:AddButton({ Text = "Set autoload", Callback = function() report(Lib:SetAutoload(list:Get())) end }):AddButton({ Text = "Clear autoload", Callback = function() report(Lib:SetAutoload(nil)) end })
  return section
 end
 --- Adds live palette controls, menu binding and actual global tween settings.
 function Lib:CreateThemeSection(tab, side)
  local section = tab:AddSection("Appearance", side or "Right")
  local names = {}; for name in pairs(Lib.ThemeModule.Presets) do table.insert(names, name) end; table.sort(names)
  section:AddDropdown({ Text = "Theme", Values = names, Default = Lib.ThemeName, Searchable = true, Callback = function(name) Lib:SetTheme(name) end })
  section:AddDropdown({ Text = "Font", Values = Lib.ThemeModule.CustomFontNames, Default = Lib.FontName or Lib.DefaultFont or "Default (Code)", Searchable = true, IgnoreConfig = true, Callback = function(name) if name ~= Lib.FontName then Lib:SetCustomFont(name) end end })
  local pickers = {}
  for _, token in ipairs({ "Accent", "Background", "Main", "SectionBackground", "Outline", "Text" }) do
   pickers[token] = section:AddColorPicker({ Text = token, Default = Lib.Theme[token], Callback = function(color) Lib:SetTheme({ [token] = color }) end })
  end
  section.Maid:Give(Lib.ThemeModule.Changed:Connect(function(theme) for token, picker in pairs(pickers) do picker:Set(theme[token], true) end end))
  section:AddToggle({ Text = "Rainbow accent", Default = Lib.Theme.RainbowAccent, Callback = function(v) Lib:SetTheme({ RainbowAccent = v }) end })
  section:AddSlider({ Text = "Rainbow speed", Min = 0.05, Max = 1, Default = Lib.Theme.RainbowSpeed, Rounding = 2, Increment = 0.05, Callback = function(v) Lib:SetTheme({ RainbowSpeed = v }) end })
  section:AddToggle({ Text = "Accent gradients", Default = Lib.Theme.Gradients ~= false, Callback = function(v) Lib:SetTheme({ Gradients = v }) end })
  section:AddSlider({ Text = "Gradient hue shift", Min = -0.5, Max = 0.5, Default = Lib.Theme.GradientShift, Rounding = 2, Increment = 0.01, Callback = function(v) Lib:SetTheme({ GradientShift = v }) end })
  section:AddDropdown({ Text = "Outline animation", Values = { "None", "Rotate", "Sweep", "Pulse" }, Default = Lib.Theme.OutlineAnimation or "None", Callback = function(v) Lib:SetTheme({ OutlineAnimation = v }) end })
  section:AddSlider({ Text = "Outline speed", Min = 0.05, Max = 2, Default = Lib.Theme.OutlineSpeed, Rounding = 2, Increment = 0.05, Callback = function(v) Lib:SetTheme({ OutlineSpeed = v }) end })
  section:AddDropdown({ Text = "Background pattern", Values = { "None", "Dots", "Grid", "Scanlines", "Checkers" }, Default = Lib.Theme.BackgroundPattern, Callback = function(v) Lib:SetTheme({ BackgroundPattern = v }) end })
  section:AddSlider({ Text = "Pattern opacity", Min = 0, Max = 1, Default = 1 - Lib.Theme.BackgroundPatternTransparency, Rounding = 2, Increment = 0.02, Callback = function(v) Lib:SetTheme({ BackgroundPatternTransparency = 1 - v }) end })
  local backgrounds = section:AddDropdown({ Text = "Background preset", Values = Lib.BackgroundNames, Default = Lib.Theme.BackgroundPreset or "None", IgnoreConfig = true, Callback = function(name) Lib:SetBackground(name) end })
  Lib._backgroundDropdowns = Lib._backgroundDropdowns or {}; table.insert(Lib._backgroundDropdowns, backgrounds)
  section.Maid:Give(Lib.ThemeModule.Changed:Connect(function(theme) local name = theme.BackgroundPreset or "None"; if backgrounds:Get() ~= name then backgrounds:Set(name, true) end end))
  section.Maid:Give(function() local i = table.find(Lib._backgroundDropdowns, backgrounds); if i then table.remove(Lib._backgroundDropdowns, i) end end)
  section:AddInput({ Text = "Background image", Default = Lib.Theme.BackgroundImage, Placeholder = "rbxassetid://...", Finished = true, Callback = function(v) Lib:SetTheme({ BackgroundImage = v }) end })
  section:AddDropdown({ Text = "Image scale", Values = { "Crop", "Tile", "Stretch", "Fit" }, Default = Lib.Theme.BackgroundImageScale, Callback = function(v) Lib:SetTheme({ BackgroundImageScale = v }) end })
  section:AddSlider({ Text = "Image opacity", Min = 0, Max = 1, Default = 1 - Lib.Theme.BackgroundImageTransparency, Rounding = 2, Increment = 0.02, Callback = function(v) Lib:SetTheme({ BackgroundImageTransparency = 1 - v }) end })
  section:AddSlider({ Text = "Window transparency", Min = 0, Max = 0.65, Default = Lib.Theme.WindowTransparency, Rounding = 2, Increment = 0.02, Callback = function(v) Lib:SetTheme({ WindowTransparency = v }) end })
  section:AddSlider({ Text = "Section transparency", Min = 0, Max = 0.65, Default = Lib.Theme.SectionTransparency, Rounding = 2, Increment = 0.02, Callback = function(v) Lib:SetTheme({ SectionTransparency = v }) end })
  section:AddSlider({ Text = "Corner radius", Min = 0, Max = 10, Default = Lib.Theme.CornerRadius, Rounding = 0, Increment = 1, Suffix = "px", Callback = function(v) Lib:SetTheme({ CornerRadius = v }) end })
  section:AddSlider({ Text = "UI scale", Min = 0.75, Max = 1.5, Default = Lib.Theme.UiScale, Rounding = 2, Increment = 0.05, Suffix = "x", Callback = function(v) Lib:SetTheme({ UiScale = v }) end })
  section:AddToggle({ Text = "Custom pixel cursor", Default = Lib.Theme.CustomCursor, Callback = function(v) Lib:SetTheme({ CustomCursor = v }); Lib:RefreshMouse() end })
  section:AddSlider({ Text = "Cursor scale", Min = 1, Max = 3, Default = Lib.Theme.CursorScale, Rounding = 0, Increment = 1, Suffix = "x", Callback = function(v) Lib:SetTheme({ CursorScale = v }) end })
  local bind = section:AddKeybind({ Text = "Menu bind", Default = tab.Window.Keybind, NoUI = true, Mode = "Off", ChangedCallback = function(key) for _, window in ipairs(Lib.Windows) do window.Keybind = key end end })
  bind.SyncToggleState = false
  local function enums(enum) local names = {}; for _, item in ipairs(enum:GetEnumItems()) do table.insert(names, item.Name) end; return names end
  section:AddDropdown({ Text = "Easing style", Values = enums(Enum.EasingStyle), Default = Lib.TweenSettings.Style.Name, Callback = function(name) Lib.TweenSettings.Style = Enum.EasingStyle[name] end })
  section:AddDropdown({ Text = "Easing direction", Values = enums(Enum.EasingDirection), Default = Lib.TweenSettings.Direction.Name, Callback = function(name) Lib.TweenSettings.Direction = Enum.EasingDirection[name] end })
  section:AddSlider({ Text = "Tween seconds", Min = 0, Max = 1, Default = Lib.TweenSettings.Speed, Rounding = 2, Increment = 0.01, Callback = function(value) Lib.TweenSettings.Speed = value end })
  section:AddToggle({ Text = "Unlock mouse", Default = Lib.UnlockMouse, Callback = function(value) Lib.UnlockMouse = value; Lib:RefreshMouse() end })
  section:AddButton({ Text = "Unload", DoubleClick = true, Callback = function() Lib:Unload() end })
  return section
 end
 return true
end

end
return (function()

__factories["Windows/Intro"] = function()

--[[ latte.lol · Intro
	Boot splash in the library's visual language: sharp corners, 1px Border/Outline
	double stroke, Accent top line, Code font, pixel-art mark. Fully theme-driven.
	Lib:PlayIntro({ Title, Subtitle, Steps = { "..." }, Duration, Blur, Yield = true }) ]]
return function(Lib)
 local Create, Text, Stroke = Lib.Utility.Create, Lib.Utility.Text, Lib.Utility.Stroke
 local Lighting = game:GetService("Lighting")
 local TweenService = game:GetService("TweenService")
 local function tw(inst, props, t, style, dir)
  local tween = TweenService:Create(inst, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
  tween:Play(); return tween
 end
 -- 10x10 latte cup (b = border, o = outline, a = accent foam, t = text steam, c = cup body)
 local cupArt = {
  "  t  t    ",
  "   t  t   ",
  "  t  t    ",
  "bbbbbbbb  ",
  "baaaaaabbb",
  "bccccccb b",
  "bccccccb b",
  "bccccccbbb",
  " bccccb   ",
  "  bbbb    ",
 }

 --- Plays the boot splash. Yields until finished unless opts.Yield == false. Returns a handle with :Skip().
 function Lib:PlayIntro(opts)
  opts = opts or {}
  local steps = opts.Steps or { "loading modules", "applying theme", "reading configs", "ready" }
  local duration = math.max(0.4, tonumber(opts.Duration) or 2.2)
  local W, H = 284, 96
  local maid = Lib.Utility.Maid.new()
  local done, skipped = false, false

  local overlay = maid:Give(Create("Frame", {
   Name = "Intro", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 900, Parent = Lib.TooltipGui,
  }))
  Lib:Themed(overlay, { BackgroundColor3 = "Background" })

  local blur
  if opts.Blur ~= false then
   blur = maid:Give(Create("BlurEffect", { Size = 0, Parent = Lighting }))
   tw(blur, { Size = 14 }, 0.5)
  end
  tw(overlay, { BackgroundTransparency = 0.45 }, 0.5)

  -- outer box (Border stroke) -> inner body (Outline stroke), same as windows
  local root = Create("CanvasGroup", {
   AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 8),
   Size = UDim2.fromOffset(W, H), GroupTransparency = 1, ZIndex = 901, Parent = overlay,
  })
  Lib:Themed(root, { BackgroundColor3 = "Background" })
  Stroke(root, "Border")
  local inner = Create("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundTransparency = 1, ZIndex = 902, Parent = root })
  Stroke(inner, "Outline")
  local accent = Create("Frame", { Size = UDim2.new(0, 0, 0, 1), Position = UDim2.fromOffset(1, 1), ZIndex = 905, Parent = root })
  Lib:Themed(accent, { BackgroundColor3 = "Accent" }); Lib.Utility.Gradient(accent)

  local cup = Lib.Utility.PixelArt(cupArt, { b = "Border", a = "Accent", t = "DimText", c = "Text" }, 3, inner, 903)
  cup.Position = UDim2.fromOffset(14, 14)

  local title = Text({ Text = "", Position = UDim2.fromOffset(60, 14), Size = UDim2.new(1, -74, 0, 16), ZIndex = 903, Parent = inner }, "Text")
  local sub = Text({ Text = opts.Subtitle or ("v" .. tostring(Lib.Version)), Position = UDim2.fromOffset(60, 31), Size = UDim2.new(1, -74, 0, 14), TextTransparency = 1, ZIndex = 903, Parent = inner }, "DimText")
  local status = Text({ Text = "", Position = UDim2.fromOffset(14, 52), Size = UDim2.new(1, -80, 0, 14), ZIndex = 903, Parent = inner }, "DimText")
  local pct = Text({ Text = "0%", Position = UDim2.new(1, -60, 0, 52), Size = UDim2.fromOffset(46, 14), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 903, Parent = inner }, "Accent")

  local bar = Create("Frame", { Position = UDim2.new(0, 14, 1, -20), Size = UDim2.new(1, -28, 0, 6), ZIndex = 903, Parent = inner })
  Lib:Themed(bar, { BackgroundColor3 = "Element" }); Stroke(bar, "Border")
  local fill = Create("Frame", { Size = UDim2.fromScale(0, 1), ZIndex = 904, Parent = bar })
  Lib:Themed(fill, { BackgroundColor3 = "Accent" }); Lib.Utility.Gradient(fill)

  local handle = {}
  function handle:Skip() skipped = true end
  function handle:IsDone() return done end

  local function run()
   tw(root, { GroupTransparency = 0, Position = UDim2.fromScale(0.5, 0.5) }, 0.45)
   tw(accent, { Size = UDim2.new(1, -2, 0, 1) }, 0.6, Enum.EasingStyle.Quart)
   task.wait(0.15)
   -- typewriter title with accent block caret
   local name = tostring(opts.Title or "latte.lol")
   for i = 1, #name do
    if skipped then break end
    title.Text = name:sub(1, i) .. "_"; task.wait(0.035)
   end
   title.Text = name
   tw(sub, { TextTransparency = 0 }, 0.3)
   -- steps
   local per = duration / #steps
   for i, s in ipairs(steps) do
    if skipped then break end
    status.Text = "> " .. s
    local p = i / #steps
    tw(fill, { Size = UDim2.fromScale(p, 1) }, per * 0.9, Enum.EasingStyle.Quad)
    local t0, from = os.clock(), (i - 1) / #steps
    while os.clock() - t0 < per and not skipped do
     local a = math.clamp((os.clock() - t0) / (per * 0.9), 0, 1)
     pct.Text = string.format("%d%%", math.floor((from + (p - from) * a) * 100))
     task.wait()
    end
   end
   fill.Size = UDim2.fromScale(1, 1); pct.Text = "100%"; status.Text = "> " .. steps[#steps]
   task.wait(skipped and 0 or 0.25)
   -- out
   tw(root, { GroupTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, -8) }, 0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
   tw(overlay, { BackgroundTransparency = 1 }, 0.4)
   if blur then tw(blur, { Size = 0 }, 0.4) end
   task.wait(0.42)
   maid:Clean(); done = true
   if opts.Callback then pcall(opts.Callback) end
  end

  Lib.Maid:Give(function() maid:Clean() end)
  if opts.Yield == false then task.spawn(run) else run() end
  return handle
 end
 return true
end

end
__factories["Windows/Hud"] = function()

--[[ latte.lol · Hud
	Overlay widgets for gameplay state: an indicator list and a target HUD. ]]
return function(Lib)
 local U, C = Lib.Utility, Lib.Utility.Create
 local Players, RunService = game:GetService("Players"), game:GetService("RunService")
 local I = Lib.Inset or 0
 local TOP, PAD, ROW, BOTTOM, GAP = 27, 12 + I, 20, 10 + I, 6 + I
 local LOW, MID, HIGH = Color3.fromRGB(235, 87, 87), Color3.fromRGB(240, 200, 90), Color3.fromRGB(110, 220, 140)
 local function healthColor(k)
  if k < 0.5 then return LOW:Lerp(MID, k * 2) end
  return MID:Lerp(HIGH, (k - 0.5) * 2)
 end
 -- `value` is a theme token name ("Accent", "Success", ...) or a Color3
 local function paint(inst, prop, value)
  if typeof(value) == "Color3" then Lib:Unthemed(inst, prop); inst[prop] = value
  else Lib:Themed(inst, { [prop] = value or "Accent" }) end
 end
 local function queue(widget)
  if widget.Destroyed or widget._queued then return widget end
  widget._queued = true
  task.defer(function() widget._queued = false; if not widget.Destroyed then widget:_draw() end end)
  return widget
 end

 ---------------------------------------------------------------- indicators
 --- Creates the indicator list: short "name  value" rows with an optional thin bar.
 --- local row = Indicators:Add("charge", { Max = 100 })   row:Set(40)
 --- Indicators:Bind("zoom", Library.Options.zoom_bind)     shown while the bind / toggle is on
 function Lib:CreateIndicators(opts)
  assert(not self.Unloaded, "library is unloaded")
  opts = table.clone(opts or {}); opts.Position = opts.Position or UDim2.fromOffset(12, 200)
  local width = opts.Width or (opts.Size and opts.Size.X.Offset) or 200
  opts.Size = UDim2.fromOffset(width, TOP + ROW + GAP + BOTTOM)
  if Lib.Indicators and not Lib.Indicators.Destroyed then Lib.Indicators:Destroy() end
  local widget = Lib.Widget.new(opts.Title or "indicators", opts)
  widget.Holder.Position = UDim2.fromOffset(PAD, TOP + GAP)
  widget.Holder.Size = UDim2.new(1, -PAD * 2, 1, -(TOP + GAP + BOTTOM))
  widget.Items, widget.Order = {}, {}
  local empty = U.Text({ Text = opts.EmptyText or "nothing active", Size = UDim2.new(1, 0, 0, ROW), Visible = false, Parent = widget.Holder }, "DimText")

  function widget:_draw()
   local y, shown = 0, 0
   for _, item in ipairs(self.Order) do
    item.Root.Visible = item.Visible
    if item.Visible then item.Root.Position = UDim2.fromOffset(0, y); y += item.Height; shown += 1 end
   end
   empty.Visible = shown == 0
   self.Count = shown
   self.Root.Size = UDim2.fromOffset(width, TOP + GAP + math.max(ROW, y) + BOTTOM)
   self.Root.Visible = self.Visible and not (opts.HideWhenEmpty and shown == 0)
  end
  --- Queues one redraw; many changes in the same frame cost a single update.
  function widget:Refresh() return queue(self) end
  function widget:_visibility() if not self.Destroyed then self:_draw() end end
  function widget:_destroy()
   if Lib.Indicators == self then Lib.Indicators = nil end
   for _, item in ipairs(self.Order) do if item._conn then item._conn:Disconnect(); item._conn = nil end end
  end

  --- Adds a row. Options: Text, Value, Min, Max (gives the row a bar), Bar, Color (theme token or Color3),
  --- Format = function(value) -> text, Visible. Adding a name twice replaces the old row.
  function widget:Add(name, o)
   name = tostring(name); o = o or {}
   if self.Items[name] then self.Items[name]:Remove() end
   local hasBar = o.Bar == true or (o.Bar ~= false and o.Max ~= nil)
   local item = {
    Name = name, Visible = o.Visible ~= false, Min = tonumber(o.Min) or 0, Max = tonumber(o.Max) or 1,
    Height = hasBar and ROW + 8 or ROW, Format = o.Format,
   }
   item.Root = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, item.Height), Parent = self.Holder })
   item.Label = U.Text({ Text = tostring(o.Text or name), Size = UDim2.new(1, -84, 0, ROW), Parent = item.Root }, "Text")
   item.ValueLabel = U.Text({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0, 80, 0, ROW), TextXAlignment = Enum.TextXAlignment.Right, Parent = item.Root })
   paint(item.ValueLabel, "TextColor3", o.Color)
   if hasBar then
    item.Bar = C("Frame", { Position = UDim2.fromOffset(0, ROW + 1), Size = UDim2.new(1, 0, 0, 3), Parent = item.Root })
    U.Corner(item.Bar, 2)
    Lib:Themed(item.Bar, { BackgroundColor3 = "Element" })
    item.Fill = C("Frame", { Size = UDim2.fromScale(0, 1), Parent = item.Bar })
    paint(item.Fill, "BackgroundColor3", o.Color); U.Gradient(item.Fill)
   end
   --- Sets the value. `text` overrides what is written on the right.
   function item:Set(value, text)
    self.Value = value
    if text == nil then
     if self.Format then
      local ok, result = pcall(self.Format, value)
      text = ok and result or ""
     elseif type(value) == "number" then text = U.Round(value, 1)
     elseif type(value) == "boolean" then text = value and "on" or "off"
     elseif value ~= nil then text = value
     else text = "" end
    end
    self.ValueLabel.Text = tostring(text)
    if self.Fill and type(value) == "number" then
     local k = self.Max > self.Min and math.clamp((value - self.Min) / (self.Max - self.Min), 0, 1) or 0
     Lib.Tween(self.Fill, { Size = UDim2.fromScale(k, 1) })
    end
    return self
   end
   function item:Get() return self.Value end
   function item:SetText(t) self.Label.Text = tostring(t); return self end
   function item:SetColor(c)
    paint(self.ValueLabel, "TextColor3", c)
    if self.Fill then paint(self.Fill, "BackgroundColor3", c) end
    return self
   end
   function item:SetVisible(v)
    v = v == true
    if self.Visible ~= v then self.Visible = v; widget:Refresh() end
    return self
   end
   function item:Remove()
    if self.Removed then return end
    self.Removed = true
    if self._conn then self._conn:Disconnect(); self._conn = nil end
    if widget.Items[self.Name] == self then widget.Items[self.Name] = nil end
    local i = table.find(widget.Order, self); if i then table.remove(widget.Order, i) end
    self.Root:Destroy(); widget:Refresh()
   end
   self.Items[name] = item; table.insert(self.Order, item)
   if o.Value ~= nil then item:Set(o.Value) end
   self:Refresh()
   return item
  end

  --- Shows a row while a toggle or keybind is on. Options: Text, Color, ActiveText, ShowInactive.
  function widget:Bind(name, source, o)
   assert(type(source) == "table" and (source.GetState or source.Get), "Bind expects a toggle or keybind")
   o = table.clone(o or {}); o.Max, o.Bar, o.Value = nil, false, nil
   local isBind = type(source.GetState) == "function"
   local item = self:Add(name, o)
   local function sync()
    if item.Removed then return end
    local on
    if isBind then on = source:GetState() == true else on = source:Get() == true end
    local text = o.ActiveText or (isBind and source.GetDisplay and source:GetDisplay()) or "on"
    item:Set(on, on and text or "off")
    item:SetVisible(on or o.ShowInactive == true)
   end
   if isBind then item._conn = source:OnStateChanged(sync) else item._conn = source:OnChanged(sync) end
   sync()
   return item
  end
  function widget:GetItem(name) return self.Items[tostring(name)] end
  function widget:Remove(name) local item = self.Items[tostring(name)]; if item then item:Remove() end; return self end
  function widget:Clear() for _, item in ipairs(table.clone(self.Order)) do item:Remove() end; return self end

  Lib.Indicators = widget; widget:_draw(); return widget
 end

 ---------------------------------------------------------------- target hud
 --- Creates the target HUD: avatar, name, health bar with a damage trail, distance and extra info rows.
 --- TargetHUD:SetTarget(player | character model | { Name, Subtitle, Health, MaxHealth, UserId, Image, Character } | nil)
 function Lib:CreateTargetHUD(opts)
  assert(not self.Unloaded, "library is unloaded")
  opts = table.clone(opts or {})
  local width = opts.Width or (opts.Size and opts.Size.X.Offset) or 230
  local AV = 44
  local showAvatar = opts.Avatar ~= false
  local left = showAvatar and AV + PAD or 0
  local screen = U.ScreenSize()
  opts.Position = opts.Position or UDim2.fromOffset(math.floor((screen.X - width) / 2), math.floor(screen.Y * 0.68))
  opts.Size = UDim2.fromOffset(width, TOP + PAD * 2 + AV)
  if Lib.TargetHUD and not Lib.TargetHUD.Destroyed then Lib.TargetHUD:Destroy() end
  local widget = Lib.Widget.new(opts.Title or "target", opts)
  widget.TargetChanged = Lib.Signal.new()
  widget.Info, widget.InfoRows = {}, {}
  local holder = widget.Holder
  holder.Position = UDim2.fromOffset(PAD, TOP + PAD)
  holder.Size = UDim2.new(1, -PAD * 2, 1, -(TOP + PAD * 2))
  local empty = U.Text({ Text = opts.EmptyText or "no target", Size = UDim2.new(1, 0, 0, AV), TextXAlignment = Enum.TextXAlignment.Center, Visible = false, Parent = holder }, "DimText")
  local body = C("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = holder })

  local avatar = C("ImageLabel", { Size = UDim2.fromOffset(AV, AV), Visible = showAvatar, Parent = body })
  Lib:Themed(avatar, { BackgroundColor3 = "Element" }); U.Stroke(avatar, "Border")
  local nameLabel = U.Text({ Text = "", Position = UDim2.fromOffset(left, 0), Size = UDim2.new(1, -left - 64, 0, 14), Parent = body }, "Text")
  local healthLabel = U.Text({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(60, 14), TextXAlignment = Enum.TextXAlignment.Right, Parent = body }, "Text")
  local subLabel = U.Text({ Text = "", Position = UDim2.fromOffset(left, 16), Size = UDim2.new(1, -left, 0, 14), Parent = body }, "DimText")
  local bar = C("Frame", { Position = UDim2.fromOffset(left, AV - 6), Size = UDim2.new(1, -left, 0, 6), Parent = body })
  Lib:Themed(bar, { BackgroundColor3 = "Element" }); U.Stroke(bar, "Border")
  local trail = C("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0.5, Parent = bar })
  Lib:Themed(trail, { BackgroundColor3 = "Text" })
  local fill = C("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = HIGH, ZIndex = 2, Parent = bar })
  C("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(205, 205, 205), Color3.new(1, 1, 1)), Parent = fill })
  local infoHolder = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, AV + 6), Size = UDim2.new(1, 0, 0, 0), Parent = body })

  local target, lastRatio = nil, nil
  local function resolve(t)
   if typeof(t) == "Instance" then
    if t:IsA("Player") then return t.DisplayName, "@" .. t.Name, t.UserId, t.Character end
    if t:IsA("Model") then
     local player = Players:GetPlayerFromCharacter(t)
     if player then return player.DisplayName, "@" .. player.Name, player.UserId, t end
     return t.Name, nil, nil, t
    end
   elseif type(t) == "table" then
    return tostring(t.Name or "target"), t.Subtitle, t.UserId, t.Character
   end
   return nil
  end
  local function apply()
   local has = target ~= nil
   body.Visible, empty.Visible = has, not has
   local rows = #widget.Info
   widget.Root.Size = UDim2.fromOffset(width, TOP + PAD * 2 + AV + ((has and rows > 0) and (6 + rows * 16) or 0))
   widget.Root.Visible = widget.Visible and (has or opts.HideWhenEmpty == false)
  end
  local function update()
   if not target then return end
   if typeof(target) == "Instance" and not target:IsDescendantOf(game) then widget:SetTarget(nil); return end
   local name, sub, _, character = resolve(target)
   local health, maxHealth
   if type(target) == "table" and target.Health ~= nil then
    health, maxHealth = tonumber(target.Health), tonumber(target.MaxHealth)
   elseif typeof(character) == "Instance" then
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then health, maxHealth = humanoid.Health, humanoid.MaxHealth end
   end
   health = health or 0
   if not maxHealth or maxHealth <= 0 then maxHealth = 100 end
   local ratio = math.clamp(health / maxHealth, 0, 1)
   local parts = {}
   if sub then table.insert(parts, tostring(sub)) end
   if opts.Distance ~= false and typeof(character) == "Instance" then
    local mine = Players.LocalPlayer and Players.LocalPlayer.Character
    local a = mine and mine:FindFirstChild("HumanoidRootPart")
    local b = character:FindFirstChild("HumanoidRootPart") or (character:IsA("Model") and character.PrimaryPart)
    if a and b and a ~= b then table.insert(parts, ("%d studs"):format(math.floor((a.Position - b.Position).Magnitude + 0.5))) end
   end
   nameLabel.Text = tostring(name)
   subLabel.Text = table.concat(parts, "  /  ")
   healthLabel.Text = ("%d hp"):format(math.floor(health + 0.5))
   if ratio ~= lastRatio then
    local first = lastRatio == nil
    lastRatio = ratio
    local goal = UDim2.fromScale(ratio, 1)
    fill.BackgroundColor3 = healthColor(ratio)
    if first then fill.Size, trail.Size = goal, goal
    else Lib.Tween(fill, { Size = goal }); Lib.Tween(trail, { Size = goal }, 5) end
   end
  end

  --- Sets or clears (nil) the target. Fires TargetChanged.
  function widget:SetTarget(t)
   if self.Destroyed then return self end
   if t ~= nil and resolve(t) == nil then t = nil end
   if t == target then return self end
   target, lastRatio, self.Target = t, nil, t
   if t then
    local _, _, userId = resolve(t)
    if userId then avatar.Image = ("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150"):format(userId)
    else avatar.Image = type(t) == "table" and tostring(t.Image or "") or "" end
    update()
   end
   apply(); self.TargetChanged:Fire(t)
   return self
  end
  function widget:GetTarget() return target end
  --- Adds, changes or removes (value = nil) an extra "key  value" row under the health bar.
  function widget:SetInfo(key, value)
   key = tostring(key)
   local row = self.InfoRows[key]
   if value == nil then
    if row then
     row.Root:Destroy(); self.InfoRows[key] = nil
     local i = table.find(self.Info, key); if i then table.remove(self.Info, i) end
    end
   else
    if not row then
     row = { Root = C("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), Parent = infoHolder }) }
     row.Key = U.Text({ Text = key, Size = UDim2.new(0.5, 0, 1, 0), Parent = row.Root }, "DimText")
     row.Value = U.Text({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = row.Root }, "Text")
     self.InfoRows[key] = row; table.insert(self.Info, key)
    end
    row.Value.Text = tostring(value)
   end
   for i, name in ipairs(self.Info) do self.InfoRows[name].Root.Position = UDim2.fromOffset(0, (i - 1) * 16) end
   apply()
   return self
  end
  function widget:ClearInfo() for _, key in ipairs(table.clone(self.Info)) do self:SetInfo(key, nil) end; return self end
  --- Re-reads health, distance and names right now.
  function widget:Refresh() update(); return self end
  function widget:_visibility() if not self.Destroyed then apply() end end
  function widget:_destroy()
   if Lib.TargetHUD == self then Lib.TargetHUD = nil end
   target = nil; self.TargetChanged:Destroy()
  end

  local rate, elapsed = math.clamp(tonumber(opts.UpdateRate) or 0.05, 0.016, 1), 0
  widget.Maid:Give(RunService.Heartbeat:Connect(function(dt)
   elapsed += dt
   if elapsed < rate then return end
   elapsed = 0
   if target and widget.Visible then update() end
  end))
  Lib.TargetHUD = widget; apply()
  if opts.Target then widget:SetTarget(opts.Target) end
  return widget
 end
 return true
end

end
__factories["Components/Loader"] = function()

--[[ latte.lol · Loader
	Animated loading indicators in the library's pixel style.
	Inline:  Section:AddLoader(flag?, { Text, Style = "Spinner" | "Dots" | "Bar" | "Pulse" | "Cup", Running = true })
	         loader:Start() / :Stop() / :SetText(t) / :SetStyle(s) / :IsRunning()
	Overlay: Lib:ShowLoader({ Title, Text, Style, Progress, Blur, Cancellable, OnCancel })
	         handle:SetText(t) / :SetProgress(0..1 | nil) / :Done(text?, delay?) / :Close()
	Helper:  Lib:WithLoader(text | opts, fn, ...) -> runs fn behind an overlay, returns its results. ]]
return function(Lib)
 local U, C, E, Container = Lib.Utility, Lib.Utility.Create, Lib.Element, Lib.Container
 local RunService = game:GetService("RunService")
 local TweenService = game:GetService("TweenService")
 local Styles = { Spinner = true, Dots = true, Bar = true, Pulse = true, Cup = true }
 Lib.LoaderStyles = { "Spinner", "Dots", "Bar", "Pulse", "Cup" }

 ---------------------------------------------------------------- indicator
 -- Builds an animated indicator inside `parent`. Returns { Root, Step(t), Destroy() }.
 local function square(parent, size, token, z)
  local f = C("Frame", { Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = z or 1, Parent = parent })
  Lib:Themed(f, { BackgroundColor3 = token or "Accent" }); return f
 end
 local function buildIndicator(style, parent, scale, z)
  scale = scale or 1; z = z or 1
  local ind = { Style = style }
  if style == "Bar" then
   local w, h = math.floor(56 * scale), math.max(3, math.floor(4 * scale))
   ind.Root = C("Frame", { Size = UDim2.fromOffset(w, h), ClipsDescendants = true, ZIndex = z, Parent = parent })
   Lib:Themed(ind.Root, { BackgroundColor3 = "Element" }); U.Stroke(ind.Root, "Border")
   local fill = C("Frame", { Size = UDim2.new(0.35, 0, 1, 0), ZIndex = z + 1, Parent = ind.Root }); Lib:Themed(fill, { BackgroundColor3 = "Accent" })
   function ind.Step(t)
    local p = (t * 0.9) % 1
    local eased = p < 0.5 and 2 * p * p or 1 - ((-2 * p + 2) ^ 2) / 2
    fill.Position = UDim2.fromScale(-0.35 + eased * 1.35, 0)
   end
  elseif style == "Dots" then
   local s = math.floor(4 * scale); local gap = math.floor(4 * scale)
   ind.Root = C("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(s * 3 + gap * 2, s * 3), ZIndex = z, Parent = parent })
   local dots = {}
   for i = 1, 3 do dots[i] = square(ind.Root, s, "Accent", z + 1) end
   function ind.Step(t)
    for i, d in ipairs(dots) do
     local phase = (t * 2.2 - (i - 1) * 0.18) % 1
     local lift = phase < 0.4 and math.sin(phase / 0.4 * math.pi) or 0
     d.Position = UDim2.fromOffset((i - 1) * (s + gap) + s / 2, s * 2 - math.floor(lift * s * 1.5))
     d.BackgroundTransparency = 0.55 - lift * 0.55
    end
   end
  elseif style == "Pulse" then
   local s = math.floor(14 * scale)
   ind.Root = C("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(s * 2, s * 2), ZIndex = z, Parent = parent })
   local core = square(ind.Root, math.floor(s * 0.5), "Accent", z + 2); core.Position = UDim2.fromScale(0.5, 0.5)
   local ring = C("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = z + 1, Parent = ind.Root })
   local stroke = U.Stroke(ring, "Accent")
   function ind.Step(t)
    local p = (t * 1.1) % 1
    local size = math.floor(s * 0.5 + p * s * 1.4)
    ring.Size = UDim2.fromOffset(size, size)
    stroke.Transparency = p
    core.Rotation = math.floor(t * 180) % 360
   end
  elseif style == "Cup" then
   -- tiny latte cup whose steam drifts upward; drawn from squares so it stays theme-driven
   local p = math.max(1, math.floor(2 * scale))
   ind.Root = C("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(10 * p, 12 * p), ZIndex = z, Parent = parent })
   local body = { "bbbbbbbb  ", "baaaaaabbb", "bccccccb b", "bccccccb b", "bccccccbbb", " bccccb   ", "  bbbb    " }
   local tokens = { b = "Border", a = "Accent", c = "Element" }
   for y, row in ipairs(body) do
    for x = 1, #row do
     local ch = row:sub(x, x)
     if tokens[ch] then
      local px = C("Frame", { Size = UDim2.fromOffset(p, p), Position = UDim2.fromOffset((x - 1) * p, (y + 4) * p), ZIndex = z + 1, Parent = ind.Root })
      Lib:Themed(px, { BackgroundColor3 = tokens[ch] })
     end
    end
   end
   local steam = {}
   for i = 1, 3 do
    local s = C("Frame", { Size = UDim2.fromOffset(p, p), ZIndex = z + 2, Parent = ind.Root }); Lib:Themed(s, { BackgroundColor3 = "Text" })
    steam[i] = s
   end
   function ind.Step(t)
    for i, s in ipairs(steam) do
     local ph = (t * 0.8 + i / 3) % 1
     local wiggle = math.floor(math.sin(ph * math.pi * 2 + i) + 0.5)
     s.Position = UDim2.fromOffset((1 + i * 2 + wiggle) * p, math.floor((4 - ph * 4)) * p)
     s.BackgroundTransparency = ph
    end
   end
  else -- Spinner: 8 squares around a ring with a fading tail
   local r = math.floor(8 * scale); local s = math.max(2, math.floor(3 * scale))
   ind.Root = C("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(r * 2 + s, r * 2 + s), ZIndex = z, Parent = parent })
   local dots = {}
   for i = 1, 8 do
    local a = (i - 1) / 8 * math.pi * 2
    local d = square(ind.Root, s, "Accent", z + 1)
    d.Position = UDim2.new(0.5, math.floor(math.cos(a) * r + 0.5), 0.5, math.floor(math.sin(a) * r + 0.5))
    dots[i] = d
   end
   function ind.Step(t)
    local head = math.floor(t * 12) % 8
    for i, d in ipairs(dots) do
     local dist = (head - (i - 1)) % 8
     d.BackgroundTransparency = math.min(0.85, dist * 0.14)
    end
   end
  end
  function ind.Destroy() if ind.Root then ind.Root:Destroy(); ind.Root = nil end end
  ind.Step(0)
  return ind
 end
 Lib.BuildLoaderIndicator = buildIndicator

 ---------------------------------------------------------------- inline element
 local Loader = E.Extend("Loader")
 --- Section:AddLoader(flag?, { Text, Style, Running = true, Tooltip })
 function Container:AddLoader(a, b)
  local flag, opts = Container.Args(a, b); opts = table.clone(opts); opts.Height = 20
  local self = E.new(Loader, self, flag, opts)
  self.Style = Styles[opts.Style] and opts.Style or "Spinner"
  self:_makeLabel({ Size = UDim2.new(1, -70, 0, 16), Position = UDim2.fromOffset(0, 2) })
  self.Slot = C("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(64, 20), Parent = self.Root })
  self.Status = U.Text({ Text = "done", Visible = false, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.fromScale(1, 1), Parent = self.Slot }, "Success")
  self:_rebuild()
  self.Maid:Give(function() if self.Indicator then self.Indicator.Destroy() end end)
  if opts.Running ~= false then self:Start() else self:Stop(opts.DoneText) end
  return self
 end
 function Loader:_rebuild()
  if self.Indicator then self.Indicator.Destroy() end
  self.Indicator = buildIndicator(self.Style, self.Slot, 0.75)
  self.Indicator.Root.AnchorPoint = Vector2.new(1, 0.5); self.Indicator.Root.Position = UDim2.new(1, 0, 0.5, 0)
  self.Indicator.Root.Visible = self.Running == true
 end
 function Loader:Start(text)
  if text then self:SetText(text) end
  if self.Running then return self end
  self.Running = true; self.Status.Visible = false; self.Indicator.Root.Visible = true
  local t0 = os.clock()
  self._conn = RunService.RenderStepped:Connect(function()
   if self.Root.Visible and self.Indicator then self.Indicator.Step(os.clock() - t0) end
  end)
  self.Maid:Give(self._conn); self:_commit(true)
  return self
 end
 --- Stops the animation; shows `doneText` (default "done") in the Success colour, or nothing when false.
 function Loader:Stop(doneText)
  if self._conn then self._conn:Disconnect(); self._conn = nil end
  local was = self.Running; self.Running = false
  if self.Indicator then self.Indicator.Root.Visible = false end
  Lib:Themed(self.Status, { TextColor3 = "Success" })
  self.Status.Visible = doneText ~= false
  self.Status.Text = type(doneText) == "string" and doneText or "done"
  if was then self:_commit(false) end
  return self
 end
 --- Stops with an error message in the Error colour.
 function Loader:Fail(text)
  self:Stop(text or "failed"); Lib:Themed(self.Status, { TextColor3 = "Error" })
  return self
 end
 function Loader:SetStyle(style) if Styles[style] then self.Style = style; self:_rebuild() end; return self end
 function Loader:IsRunning() return self.Running == true end
 function Loader:_set(v, silent) if v then self:Start() else self:Stop() end end
 function Loader:Serialize() return nil end

 ---------------------------------------------------------------- overlay
 local active = {}
 --- Shows a centred loading panel over the screen. Returns a handle.
 function Lib:ShowLoader(opts)
  if type(opts) == "string" then opts = { Text = opts } end
  opts = opts or {}
  local maid = U.Maid.new(); local h = { Maid = maid, Closed = false }
  local style = Styles[opts.Style] and opts.Style or "Spinner"
  local W, H = 260, opts.Title == false and 92 or 112
  local overlay = maid:Give(C("TextButton", { Name = "Loader", Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 800, Parent = Lib.TooltipGui }))
  Lib:Themed(overlay, { BackgroundColor3 = "Background" })
  local panel = C("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 12), Size = UDim2.fromOffset(W, H), ZIndex = 801, Parent = overlay })
  Lib:Themed(panel, { BackgroundColor3 = "Main" }); U.Stroke(panel, "Border"); U.Corner(panel, 6)
  local inner = C("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundTransparency = 1, ZIndex = 801, Parent = panel }); U.Stroke(inner, "Outline")
  local top = C("Frame", { Size = UDim2.new(1, 0, 0, 2), ZIndex = 803, Parent = panel }); Lib:Themed(top, { BackgroundColor3 = "Accent" }); U.Gradient(top, 0, true)
  local y = 12
  if opts.Title ~= false then
   U.Text({ Text = tostring(opts.Title or "latte.lol"), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 16), ZIndex = 803, Parent = panel }, "Accent")
   y += 20
  end
  local holder = C("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 30), ZIndex = 802, Parent = panel })
  local ind = buildIndicator(style, holder, 1.1, 803)
  ind.Root.AnchorPoint = Vector2.new(0.5, 0.5); ind.Root.Position = UDim2.fromScale(0.5, 0.5)
  maid:Give(ind.Destroy)
  h.Label = U.Text({ Text = tostring(opts.Text or "loading"), TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(8, y + 36), Size = UDim2.new(1, -16, 0, 16), ZIndex = 803, Parent = panel }, "DimText")
  local bar = C("Frame", { Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 3), Visible = false, ZIndex = 803, Parent = panel }); Lib:Themed(bar, { BackgroundColor3 = "Element" })
  local fill = C("Frame", { Size = UDim2.fromScale(0, 1), ZIndex = 804, Parent = bar }); Lib:Themed(fill, { BackgroundColor3 = "Accent" }); U.Gradient(fill)
  local scale = C("UIScale", { Scale = 0.94, Parent = panel })

  local blur
  if opts.Blur ~= false then
   blur = maid:Give(C("BlurEffect", { Size = 0, Parent = game:GetService("Lighting") }))
   TweenService:Create(blur, TweenInfo.new(0.3), { Size = 12 }):Play()
  end
  TweenService:Create(overlay, TweenInfo.new(0.25), { BackgroundTransparency = 0.35 }):Play()
  TweenService:Create(panel, TweenInfo.new(0.35, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0.5, 0.5) }):Play()
  TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()

  local t0, dots = os.clock(), 0
  local base = h.Label.Text
  maid:Give(RunService.RenderStepped:Connect(function()
   local t = os.clock() - t0
   ind.Step(t)
   local d = math.floor(t * 3) % 4
   if d ~= dots and not h.Finished then dots = d; h.Label.Text = base .. string.rep(".", d) end
  end))
  if opts.Cancellable then
   maid:Give(overlay.Activated:Connect(function() U.SafeCall(opts.OnCancel); h:Close() end))
  end

  function h:SetText(t) base = tostring(t); self.Label.Text = base; return self end
  --- 0..1 shows a determinate bar along the bottom; nil hides it.
  function h:SetProgress(p)
   if p == nil then bar.Visible = false; return self end
   bar.Visible = true; Lib.Tween(fill, { Size = UDim2.fromScale(math.clamp(tonumber(p) or 0, 0, 1), 1) })
   return self
  end
  function h:Close()
   if self.Closed then return end; self.Closed = true
   local i = table.find(active, self); if i then table.remove(active, i) end
   TweenService:Create(overlay, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
   TweenService:Create(scale, TweenInfo.new(0.2), { Scale = 0.94 }):Play()
   if blur then TweenService:Create(blur, TweenInfo.new(0.2), { Size = 0 }):Play() end
   for _, o in ipairs(panel:GetDescendants()) do
    pcall(function() TweenService:Create(o, TweenInfo.new(0.18), o:IsA("TextLabel") and { TextTransparency = 1 } or o:IsA("UIStroke") and { Transparency = 1 } or { BackgroundTransparency = 1 }):Play() end)
   end
   TweenService:Create(panel, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
   task.delay(0.22, function() maid:Clean() end)
  end
  --- Shows a success line, fills the bar, then closes after `delay` seconds (default 0.6).
  function h:Done(text, delay)
   if self.Closed then return end; self.Finished = true
   self.Label.Text = tostring(text or "done"); Lib:Themed(self.Label, { TextColor3 = "Success" })
   if bar.Visible then self:SetProgress(1) end
   task.delay(tonumber(delay) or 0.6, function() self:Close() end)
  end
  function h:Fail(text, delay)
   if self.Closed then return end; self.Finished = true
   self.Label.Text = tostring(text or "failed"); Lib:Themed(self.Label, { TextColor3 = "Error" })
   task.delay(tonumber(delay) or 1.2, function() self:Close() end)
  end
  if opts.Progress then h:SetProgress(opts.Progress) end
  table.insert(active, h)
  return h
 end

 --- Runs fn(handle, ...) behind a loader overlay; closes it with Done or Fail. Returns fn's results.
 function Lib:WithLoader(opts, fn, ...)
  local h = self:ShowLoader(opts)
  local res = table.pack(pcall(fn, h, ...))
  if res[1] then h:Done(); return table.unpack(res, 2, res.n) end
  h:Fail("failed: " .. tostring(res[2])); Lib:Log("Error", tostring(res[2]))
 end

 Lib.Maid:Give(function() for _, h in ipairs(table.clone(active)) do h.Closed = true; h.Maid:Clean() end; table.clear(active) end)
 return Loader
end

end
-- latte.lol entry point. Factories are evaluated in explicit dependency order.
-- In Studio put this directory in a ModuleScript named latte, with child ModuleScripts/folders.
local factories = {
 "Utility", "Signal", "Theme", "Tween", "Input", "Config", "Components/Base",
 "Components/Popup", "Components/Toggle", "Components/Button", "Components/Slider",
 "Components/Dropdown", "Components/Textbox", "Components/Label", "Components/Keybind",
 "Components/ColorPicker", "Components/Segmented", "Components/Stepper", "Components/List", "Components/Image", "Components/Progress", "Components/Loader",
 "Windows/Section", "Windows/Tab", "Windows/Window", "Windows/Widgets", "Windows/Console",
 "Windows/Watermark", "Windows/KeybindList", "Windows/Notifications", "Windows/Dialog", "Windows/Playerlist", "Windows/Visuals", "Windows/Presets", "Windows/Intro", "Windows/Hud",
}
local function resolve(path)
 local f = __factories[path]; assert(f, "latte: missing module "..path); return f()
end
-- BUNDLE_RESOLVER: Build.lua replaces resolve with its private factory map.
local Lib = { Version = "1.3.3", Inset = 1, FontSize = 12, Flags = {}, Options = {}, Toggles = {}, Keybinds = {}, Windows = {}, Widgets = {}, UnlockMouse = true, ThemeName = "Latte", TooltipDelay = 0.35, DefaultFont = "Windows XP Tahoma" }
Lib.Utility = resolve("Utility")(Lib); Lib.Maid = Lib.Utility.Maid.new()
Lib.Signal = resolve("Signal")(Lib); resolve("Theme")(Lib)
Lib.Tween = resolve("Tween")(Lib); Lib.Input = resolve("Input")(Lib)
local parent = Lib.Utility.GetGuiParent(); assert(parent, "latte.lol must run on the Roblox client")
local function gui(order)
 local screen = Lib.Utility.Create("ScreenGui", { Name = Lib.Utility.RandomName(), ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = order, Parent = parent })
 Lib.Maid:Give(screen); return screen
end
Lib.ScreenGui, Lib.PopupGui, Lib.TooltipGui, Lib.WidgetGui = gui(100), gui(200), gui(300), gui(150)
-- Popup input overlays stay above widgets; tooltip remains above both.
for i = 6, #factories do local name = factories[i]; local result = resolve(name)(Lib); if name == "Config" then Lib.Config = result end end
local UIS, RunService = game:GetService("UserInputService"), game:GetService("RunService")
local originalBehavior, originalIcon = UIS.MouseBehavior, UIS.MouseIconEnabled
local mouseCapture = Lib.Utility.Create("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1), Visible = false, Modal = true, Parent = Lib.ScreenGui })
-- Latte pixel-art pointer cursor (8x11 @ 2px = 16x22px, hotspot at top-left tip 0,0)
local cursorArt = {
 "b       ",
 "bb      ",
 "bfb     ",
 "bffb    ",
 "bffab   ",
 "bfffab  ",
 "bffffab ",
 "bfffbbb ",
 "bfbbab  ",
 "bb  bab ",
 "     bb ",
}
local cursor = Lib.Utility.PixelArt(cursorArt, { b = "Border", f = "Text", a = "Accent" }, 2, Lib.TooltipGui, 1000)
cursor.Visible = false
local cursorScale = Lib.Theme.CursorScale or 2
local function rebuildCursor(scale)
 scale = math.clamp(math.floor((tonumber(scale) or 2) + 0.5), 1, 3)
 if scale == cursorScale then return end
 cursorScale = scale
 local vis = cursor.Visible
 cursor:Destroy()
 cursor = Lib.Utility.PixelArt(cursorArt, { b = "Border", f = "Text", a = "Accent" }, scale, Lib.TooltipGui, 1000)
 cursor.Visible = vis
end
-- Global UI scale across ScreenGui & PopupGui
local screenScale = Lib.Utility.Create("UIScale", { Scale = Lib.Theme.UiScale or 1, Parent = Lib.ScreenGui })
local popupScale = Lib.Utility.Create("UIScale", { Scale = Lib.Theme.UiScale or 1, Parent = Lib.PopupGui })
Lib:Themed(screenScale, { Scale = function(t) return math.clamp(tonumber(t.UiScale) or 1, 0.75, 1.5) end })
Lib:Themed(popupScale, { Scale = function(t) return math.clamp(tonumber(t.UiScale) or 1, 0.75, 1.5) end })
Lib.Maid:Give(Lib.ThemeModule.Changed:Connect(function(t)
 rebuildCursor(t.CursorScale)
end))
local cursorPressed = false
local rainbowHue = 0
Lib.Maid:Give(UIS.InputBegan:Connect(function(input)
 if input.UserInputType == Enum.UserInputType.MouseButton1 then cursorPressed = true end
end))
Lib.Maid:Give(UIS.InputEnded:Connect(function(input)
 if input.UserInputType == Enum.UserInputType.MouseButton1 then cursorPressed = false end
end))
Lib.Maid:Give(RunService.RenderStepped:Connect(function(dt)
 if cursor.Visible then
  local pos = UIS:GetMouseLocation()
  local offset = cursorPressed and 1 or 0
  cursor.Position = UDim2.fromOffset(math.floor(pos.X) + offset, math.floor(pos.Y) + offset)
 end
 if Lib.Theme.RainbowAccent then
  rainbowHue = (rainbowHue + (dt or 0.016) * (tonumber(Lib.Theme.RainbowSpeed) or 0.25)) % 1
  Lib:SetTheme({ Accent = Color3.fromHSV(rainbowHue, 0.65, 0.95) })
 end
end))
--- Refreshes Roblox's modal mouse override and custom cursor without per-frame writes.
function Lib:RefreshMouse()
 local open = false; for _, window in ipairs(self.Windows) do if window.Visible and not window.Destroyed then open = true; break end end
 local active = open and self.UnlockMouse
 local useCustom = active and (self.Theme.CustomCursor ~= false)
 mouseCapture.Visible = active
 cursor.Visible = useCustom
 if active then UIS.MouseBehavior = Enum.MouseBehavior.Default; UIS.MouseIconEnabled = not useCustom
 else UIS.MouseBehavior = originalBehavior; UIS.MouseIconEnabled = originalIcon end
end
-- Default font: runs after the calling script's first lines, so `Library.DefaultFont = false`
-- (or another font name) right after loading still applies. Falls back to Code when it cannot load.
task.defer(function()
 if Lib.Unloaded or Lib.FontName ~= nil or not Lib.DefaultFont then return end
 Lib:SetCustomFont(Lib.DefaultFont, true)
end)
--- Returns a reusable context menu object.
function Lib:CreateContextMenu(items, target, width) return self.ContextMenu.Show(items, target, width) end
--- Releases every listener, window, widget, popup, signal and flag. Idempotent.
function Lib:Unload()
 if self.Unloaded then return end; self.Unloaded = true; self.ListeningKeybind = nil
 self.Popup.CloseAll(); self.Tooltip.Hide(); self.Input.ReleaseAll()
 for _, window in ipairs(table.clone(self.Windows)) do window:Destroy() end
 for _, widget in ipairs(table.clone(self.Widgets)) do widget:Destroy() end
 for _, element in pairs(table.clone(self.Options)) do element:Destroy() end
 self.Maid:Clean(); self.ThemeModule.Changed:Destroy(); table.clear(self.ThemeModule.Registry)
 for _, collection in ipairs({ self.Flags, self.Options, self.Toggles, self.Keybinds, self.Logs }) do table.clear(collection) end
 UIS.MouseBehavior, UIS.MouseIconEnabled = originalBehavior, originalIcon
end
return Lib

end)()
