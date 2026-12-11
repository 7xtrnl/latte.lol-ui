# latte.lol UI

1. Make a public GitHub repo (e.g. `latte-ui`) and upload `Library.lua`.
2. Open the file on GitHub, click **Raw**, copy the URL.
3. In your script:
```lua
local Library = loadstring(game:HttpGet("PASTE_RAW_URL"))()
```
See `Example.lua` for every control. `src/` holds the separate modules; after editing them run
`python3 build.py src Library.lua` to rebuild the single file.**latte.lol UI Library – Complete Usage Documentary**

**latte.lol** is a modern, themeable Roblox UI library (v1.0.0) with a warm espresso/caramel aesthetic, sharp pixel-art details, live theming, config saving, ESP, loaders, and a full suite of controls. It’s designed for exploit scripts and client-side GUIs.

### 1. Loading the Library

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/7xtrnl/latte.lol-ui/main/Library.lua"))()
```

That’s it. The library auto-parents itself to the safest GUI parent (`gethui()` → CoreGui → PlayerGui).

### 2. Creating a Window

```lua
local Window = Library:CreateWindow({
    Title = "My Script",           -- window title
    Size = UDim2.fromOffset(580, 440), -- optional
    Keybind = Enum.KeyCode.RightShift, -- toggle visibility
    TabStyle = "Horizontal",       -- or "Vertical"
    Visible = true,
    Status = "v1.0  |  latte.lol"  -- footer text
})
```

Features of the window:
- Draggable + resizable (bottom-right grip)
- Pixel-art latte cup icon
- Theme-aware borders, shadows, and gradients
- Toggle keybind (default RightShift)

### 3. Tabs & Sections

```lua
local Tab1 = Window:AddTab("Main")
local Tab2 = Window:AddTab("Visuals")
local Tab3 = Window:AddTab("Settings")

-- Sections go into Left / Right / Full columns
local Left = Tab1:AddSection("Combat", "Left")
local Right = Tab1:AddSection("Misc", "Right")
local Full = Tab1:AddSection("Info", "Full")

-- Tabbed section (mini-tabs inside a section)
local Tabbed = Tab1:AddTabbedSection("Advanced", "Left")
local Sub1 = Tabbed:AddTab("Page 1")
local Sub2 = Tabbed:AddTab("Page 2")
```

You can also add nested subtabs:

```lua
local SubTab = Tab1:AddSubtab("Nested", { Style = "Horizontal" })
```

### 4. Core Components

All elements support a **flag** (string) for config saving + `Library.Toggles` / `Library.Options` access.

#### Toggle
```lua
Left:AddToggle("AutoFarm", {
    Text = "Auto Farm",
    Default = false,
    Tooltip = "Farms for you",
    Risky = false,          -- turns text red
    Disabled = false,
    Callback = function(Value)
        print("AutoFarm:", Value)
    end
})
```

#### Button
```lua
Left:AddButton({
    Text = "Kill All",
    Size = "Large",         -- Large / Medium / Small
    Risky = true,           -- red styling
    DoubleClick = true,     -- requires double-click
    Callback = function()
        print("Killed all")
    end
}):AddButton("Secondary", function() end)  -- side-by-side buttons
```

#### Slider
```lua
Left:AddSlider("WalkSpeed", {
    Text = "Walk Speed",
    Min = 16,
    Max = 200,
    Default = 16,
    Rounding = 0,           -- decimals
    Increment = 1,
    Prefix = "",
    Suffix = " studs",
    Compact = false,
    Callback = function(Value)
        -- Value is number
    end
})

-- Range slider
Left:AddSlider("Range", {
    Text = "Damage Range",
    Min = 0, Max = 100,
    Default = {10, 50},
    Range = true            -- returns {Min=, Max=}
})
```

#### Dropdown
```lua
Left:AddDropdown("Mode", {
    Text = "Farm Mode",
    Values = {"Normal", "Fast", "Safe"},
    Default = "Normal",
    Multi = false,          -- true = multi-select table
    Searchable = true,
    AllowNull = false,
    MaxVisible = 8,
    Callback = function(Value)
        print(Value)
    end
})
```

#### Textbox / Input
```lua
Left:AddTextbox("Webhook", {
    Text = "Webhook URL",
    Default = "",
    Placeholder = "https://...",
    Numeric = false,
    Callback = function(Text) end
})
```

#### Keybind
```lua
Left:AddKeybind("Panic", {
    Text = "Panic Key",
    Default = Enum.KeyCode.P,
    Mode = "Toggle",        -- Toggle / Hold / Always / Off
    Callback = function(State) end
})
```

#### Color Picker
```lua
Left:AddColorPicker("ESPColor", {
    Text = "ESP Color",
    Default = Color3.fromRGB(255, 0, 0),
    Transparency = 0,       -- optional alpha
    Rainbow = false,
    Callback = function(Color, Transparency) end
})
```

#### Label / Paragraph / Divider / Spacer
```lua
Left:AddLabel("Welcome to the script!")
Left:AddLabel({ Text = "Supports <b>rich text</b>", Wrap = true, Dim = true })
Left:AddParagraph("Long description text that wraps...")
Left:AddDivider()
Left:AddSpacer(8)           -- pixels of space
```

#### List (virtualized)
```lua
Left:AddList("PlayerList", {
    Text = "Players",
    Values = {"Player1", "Player2"},  -- or {Value=, Text=, Columns=}
    MaxVisible = 8,
    Searchable = true
})
```

#### Loader (animated)
```lua
local Loader = Left:AddLoader("Status", {
    Text = "Loading assets...",
    Style = "Cup",          -- Spinner / Dots / Bar / Pulse / Cup
    Running = true
})
-- Loader:Start() / :Stop("done") / :Fail("error") / :SetStyle("Dots")
```

### 5. Extra Windows & Widgets

```lua
-- Watermark (FPS + Ping)
Library:CreateWatermark({
    Title = "My Script",
    -- auto size
})

-- Target HUD
local HUD = Library:CreateTargetHUD({
    -- shows name, health, distance, avatar
})
HUD:SetTarget(player)

-- Player List window
Library:CreatePlayerList({
    -- searchable player table + actions
})

-- Intro splash
Library:ShowIntro({
    Title = "My Script",
    Duration = 3
})
```

### 6. Notifications

```lua
Library:Notify("Hello!", 3, "Success")   -- Success / Warning / Error / Info
Library:Notify("Something went wrong", 5, "Error")
```

### 7. Themes

Built-in presets: `Latte` (default), `Pink`, `Ice Blue`, `Purple`, `Green`, `Red`.

```lua
Library:SetTheme("Pink")

-- or custom tokens
Library:SetTheme({
    Accent = Color3.fromRGB(255, 100, 150),
    Background = Color3.fromRGB(20, 15, 18),
    CornerRadius = 4,           -- 0 = sharp pixel look
    UiScale = 1,
    RainbowAccent = true,
    BackgroundPreset = "Clean Espresso",  -- registered backgrounds
    BackgroundImage = "rbxassetid://...",
})
```

Custom fonts are also supported via `Library:SetCustomFont("Inter")`.

### 8. Config System

Every flagged element automatically serializes.

```lua
Library:SaveConfig("MyConfig")
Library:LoadConfig("MyConfig")
Library:LoadAutoloadConfig()   -- loads the last set autoload config
Library:SetAutoload("MyConfig")
```

Configs are saved as JSON under the `latte.lol` folder.

### 9. Visuals / ESP / Backgrounds

```lua
-- Register custom backgrounds
Library:RegisterBackground("My BG", "https://...")

-- Built-in ESP system (box, name, health, distance, etc.)
-- Controlled via the Visuals tab / settings in Example.lua
```

### 10. Cleanup

```lua
Library:Unload()   -- destroys everything cleanly
-- or Window:Destroy()
```

### Quick Starter Template

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/7xtrnl/latte.lol-ui/main/Library.lua"))()

local Window = Library:CreateWindow({ Title = "Demo Script" })

local Tab = Window:AddTab("Main")
local Section = Tab:AddSection("Controls", "Left")

Section:AddToggle("Enabled", {
    Text = "Enable Feature",
    Default = false,
    Callback = function(v) print(v) end
})

Section:AddSlider("Speed", {
    Text = "Speed",
    Min = 1, Max = 50, Default = 16,
    Callback = function(v) end
})

Section:AddButton({
    Text = "Do Something",
    Callback = function()
        Library:Notify("Done!", 2, "Success")
    end
})

Library:LoadAutoloadConfig()
```

The official `Example.lua` in the repo demonstrates **every** control, addon (inline keybinds/color pickers on toggles), settings cog, and advanced feature.

That’s the complete practical guide to building polished UIs with **latte.lol**.
