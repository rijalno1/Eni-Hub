--[[
    ╔═══════════════════════════════════════════════════════╗
    ║   ENI HUB v3.0  |  UNIFIED AUTO FARMER (ROBLOX)       ║
    ║   Auto Geode Cracker + Auto Glacier Farmer            ║
    ╚═══════════════════════════════════════════════════════╝
--]]

local CS = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local plr = Players.LocalPlayer

-- ════════════════════════════════════════════════════════════
--  SAFE GUI PARENT & CLEANUP
-- ════════════════════════════════════════════════════════════
local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, res = pcall(gethui)
        if ok and res then return res end
    end
    local ok = pcall(function() return CoreGui.Name end)
    if ok then return CoreGui end
    return plr:WaitForChild("PlayerGui")
end

local GuiParent = getGuiParent()
for _, name in ipairs({"ENI_UnifiedHub", "ENI_GeodeCrackUI", "ENI_GlacierUI"}) do
    local old = GuiParent:FindFirstChild(name)
    if old then old:Destroy() end
    if GuiParent ~= CoreGui then
        pcall(function()
            local oldCore = CoreGui:FindFirstChild(name)
            if oldCore then oldCore:Destroy() end
        end)
    end
end

-- ════════════════════════════════════════════════════════════
--  THEME & CONSTANTS
-- ════════════════════════════════════════════════════════════
local THEME = {
    BgMain      = Color3.fromRGB(15, 17, 26),
    BgHeader    = Color3.fromRGB(20, 23, 35),
    BgCard      = Color3.fromRGB(24, 28, 42),
    BgCardDark  = Color3.fromRGB(18, 21, 32),
    BgControl   = Color3.fromRGB(34, 40, 58),
    Stroke      = Color3.fromRGB(46, 53, 78),
    TextPrimary = Color3.fromRGB(240, 244, 255),
    TextMuted   = Color3.fromRGB(148, 158, 184),
    Success     = Color3.fromRGB(74, 222, 128),
    Warning     = Color3.fromRGB(251, 191, 36),
    Danger      = Color3.fromRGB(239, 68, 68),
    GeodeAccent = Color3.fromRGB(168, 85, 247),
    GlacierAcc  = Color3.fromRGB(56, 189, 248),
}

local GEODE_TYPES = {"Amethyst", "Ember", "Prismatic"}
local GEODE_COLORS = {
    Amethyst  = Color3.fromRGB(192, 132, 252),
    Ember     = Color3.fromRGB(251, 146, 60),
    Prismatic = Color3.fromRGB(248, 250, 252),
}
local SNOW_TAG = "GlacierSnowPile"

-- ════════════════════════════════════════════════════════════
--  STATES
-- ════════════════════════════════════════════════════════════
local GeodeState = {
    TypeFilter   = { Amethyst = true, Ember = true, Prismatic = true },
    DelayBetween = 0.3,
    HitInterval  = 0.15,
    Continuous   = false,
    PollDelay    = 2.0,
    Running      = false,
    StopFlag     = false,
    Cracked      = 0,
    Failed       = 0,
    Cycle        = 0,
    CurrentGeode = "-",
}

local GlacierState = {
    DoSnow        = true,
    DoFrozen      = true,
    Continuous    = true,
    DelayBetween  = 0.3,
    PollDelay     = 2.0,
    Running       = false,
    StopFlag      = false,
    SnowDone      = 0,
    FrozenDone    = 0,
    Failed        = 0,
    Cycle         = 0,
    CurrentTarget = "-",
}

local ActiveTab = "Geode"
local Unloaded = false

-- ════════════════════════════════════════════════════════════
--  LOGGING HELPERS
-- ════════════════════════════════════════════════════════════
local function createLogger(filename)
    local buf = {}
    return {
        Add = function(line) buf[#buf + 1] = line or "" end,
        Sep = function(c, n) buf[#buf + 1] = string.rep(c or "=", n or 60) end,
        Stamp = function() return os.date("%H:%M:%S") end,
        Flush = function()
            pcall(function()
                if typeof(writefile) == "function" then
                    writefile(filename, table.concat(buf, "\n"))
                end
            end)
        end,
    }
end

local GeodeLog = createLogger("geodecracklog.txt")
local GlacierLog = createLogger("glacierlog.txt")

-- ════════════════════════════════════════════════════════════
--  SHARED GAMEPLAY HELPERS
-- ════════════════════════════════════════════════════════════
local function getHRP()
    local c = plr.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

local function getAnchor(inst)
    if inst:IsA("Model") then
        return inst:FindFirstChild("Root")
            or inst:FindFirstChild("PromptPart")
            or inst.PrimaryPart
            or inst:FindFirstChildWhichIsA("BasePart")
    end
    return inst
end

local function distTo(inst)
    local hrp = getHRP()
    local a = getAnchor(inst)
    if not hrp or not a then return math.huge end
    return (hrp.Position - a.Position).Magnitude
end

-- ════════════════════════════════════════════════════════════
--  GEODE CORE LOGIC
-- ════════════════════════════════════════════════════════════
local function teleportNearGeode(g)
    local hrp = getHRP()
    if not hrp then return false end
    local ground = g:GetAttribute("Ground")
    local anchor = getAnchor(g)
    if not anchor then return false end
    local basePos = ground or anchor.Position
    local offsets = {
        Vector3.new(0, 5, 0),
        Vector3.new(3, 5, 3),
        Vector3.new(-3, 6, -3),
        Vector3.new(0, 8, 0),
    }
    for _, offset in ipairs(offsets) do
        hrp.CFrame = CFrame.new(basePos + offset)
        task.wait(0.35)
        if distTo(g) <= 14 then return true end
    end
    return false
end

local function scanGeodes()
    local list = {}
    for _, g in ipairs(CS:GetTagged("VolcanoGeode")) do
        local t = g:GetAttribute("Type")
        local hp = g:GetAttribute("Health") or 0
        if t and GeodeState.TypeFilter[t] and hp > 0 then
            table.insert(list, g)
        end
    end
    local priority = { Prismatic = 1, Ember = 2, Amethyst = 3 }
    table.sort(list, function(a, b)
        local pa = priority[a:GetAttribute("Type")] or 99
        local pb = priority[b:GetAttribute("Type")] or 99
        return pa < pb
    end)
    return list
end

local function crackOneGeode(g)
    if not g.Parent then return false, "hilang" end
    local gtype = g:GetAttribute("Type") or "?"
    local health = g:GetAttribute("Health") or 3
    if health <= 0 then return false, "already cracked" end

    local d = distTo(g)
    if d > 14 then
        if not teleportNearGeode(g) then
            GeodeLog.Add(string.format("[%s] CRACK %s ✗ teleport gagal", GeodeLog.Stamp(), gtype))
            return false, "teleport gagal"
        end
        d = distTo(g)
    end

    local promptPart = g:FindFirstChild("PromptPart")
    if not promptPart then return false, "no prompt part" end
    local prompt = promptPart:FindFirstChild("VolcanoPrompt")
    if not prompt or not prompt:IsA("ProximityPrompt") then return false, "no prompt" end

    GeodeLog.Add(string.format("[%s] CRACK %s (HP=%d) dist=%.1f", GeodeLog.Stamp(), gtype, health, d))

    local hits = 0
    local maxHits = health + 3
    for i = 1, maxHits do
        if GeodeState.StopFlag or Unloaded then return false, "stopped" end
        if not g.Parent then break end
        local hp = g:GetAttribute("Health") or 0
        if hp <= 0 then break end

        local cd = distTo(g)
        if cd > 15 then
            GeodeLog.Add(string.format("  Jarak jauh (%.1f), teleport ulang", cd))
            if not teleportNearGeode(g) then
                GeodeLog.Add("  Teleport ulang gagal")
                break
            end
        end

        local ok1 = pcall(function() prompt:InputHoldBegin() end)
        if not ok1 then
            GeodeLog.Add("  InputHoldBegin gagal")
            break
        end
        task.wait(math.max(prompt.HoldDuration, 0.1) + 0.05)
        local ok2 = pcall(function() prompt:InputHoldEnd() end)
        if not ok2 then
            GeodeLog.Add("  InputHoldEnd gagal")
            break
        end

        task.wait(GeodeState.HitInterval)
        hits = hits + 1
        GeodeLog.Add(string.format("  Hit #%d → HP=%s", i, tostring(g:GetAttribute("Health"))))
    end

    local finalHp = g:GetAttribute("Health")
    if finalHp == 0 or not g.Parent then
        GeodeLog.Add("  ✓ CRACKED (" .. hits .. " hits)")
        return true, "ok"
    end
    GeodeLog.Add("  ✗ masih HP=" .. tostring(finalHp))
    return false, "incomplete"
end

-- ════════════════════════════════════════════════════════════
--  GLACIER CORE LOGIC
-- ════════════════════════════════════════════════════════════
local function teleportNearGlacier(inst)
    local hrp = getHRP()
    local a = getAnchor(inst)
    if not hrp or not a then return false end
    local offsets = {
        Vector3.new(0, 5, 0),
        Vector3.new(3, 5, 3),
        Vector3.new(-3, 5, -3),
        Vector3.new(0, 7, 0),
    }
    for _, off in ipairs(offsets) do
        hrp.CFrame = CFrame.new(a.Position + off)
        task.wait(0.3)
        if distTo(inst) <= 10 then return true end
    end
    return false
end

local function findGlacierPrompt(inst)
    local pp = inst:FindFirstChild("PromptPart", true)
    if pp then
        local p = pp:FindFirstChild("GlacierPrompt")
        if p and p:IsA("ProximityPrompt") then return p end
    end
    for _, d in ipairs(inst:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            if d.ActionText == "Dig" or d.ActionText == "Warm" then
                return d
            end
        end
    end
    return nil
end

local function scanSnowPiles()
    local list = {}
    for _, s in ipairs(CS:GetTagged(SNOW_TAG)) do
        if s:IsA("Model") and s.Parent then
            local prompt = findGlacierPrompt(s)
            if prompt and prompt.Enabled then
                table.insert(list, s)
            end
        end
    end
    return list
end

local function scanIceBlocks()
    local list = {}
    local map = workspace:FindFirstChild("Map")
    if not map then return list end
    local glacier = map:FindFirstChild("Glacier")
    if not glacier then return list end
    local iceFolder = glacier:FindFirstChild("IceBlocks")
    if not iceFolder then return list end
    for _, ice in ipairs(iceFolder:GetChildren()) do
        if ice:IsA("Model") then
            local prompt = findGlacierPrompt(ice)
            if prompt and prompt.Enabled then
                table.insert(list, ice)
            end
        end
    end
    return list
end

local function performGlacierPrompt(inst, actionLabel)
    if not inst.Parent then return false, "hilang" end
    if distTo(inst) > 10 then
        if not teleportNearGlacier(inst) then
            GlacierLog.Add(string.format("[%s] %s ✗ teleport gagal", GlacierLog.Stamp(), actionLabel))
            return false, "teleport"
        end
    end
    local prompt = findGlacierPrompt(inst)
    if not prompt then
        GlacierLog.Add(string.format("[%s] %s ✗ prompt gak ketemu", GlacierLog.Stamp(), actionLabel))
        return false, "no prompt"
    end
    local ok1 = pcall(function() prompt:InputHoldBegin() end)
    if not ok1 then return false, "input" end
    task.wait(math.max(prompt.HoldDuration, 0.1) + 0.1)
    local ok2 = pcall(function() prompt:InputHoldEnd() end)
    if not ok2 then return false, "input" end
    task.wait(0.3)
    return true, "ok"
end

-- ════════════════════════════════════════════════════════════
--  UI HELPERS
-- ════════════════════════════════════════════════════════════
local function tween(obj, props, dur)
    local t = TweenService:Create(
        obj,
        TweenInfo.new(dur or 0.18, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
        props
    )
    t:Play()
    return t
end

local function addCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 8)
    c.Parent = parent
    return c
end

local function addStroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or THEME.Stroke
    s.Thickness = thickness or 1
    s.Transparency = transparency or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function addPadding(parent, t, b, l, r)
    local p = Instance.new("UIPadding")
    p.PaddingTop = UDim.new(0, t or 8)
    p.PaddingBottom = UDim.new(0, b or t or 8)
    p.PaddingLeft = UDim.new(0, l or t or 8)
    p.PaddingRight = UDim.new(0, r or l or t or 8)
    p.Parent = parent
    return p
end

local function makeDraggable(handle, target, onTap)
    local dragging = false
    local moved = false
    local dragStart, startPos

    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            moved = false
            dragStart = input.Position
            startPos = target.Position
        end
    end)

    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            if delta.Magnitude > 6 then moved = true end
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)

    UIS.InputEnded:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if not moved and onTap then
                onTap()
            end
        end
    end)
end

-- ════════════════════════════════════════════════════════════
--  BUILD MAIN GUI
-- ════════════════════════════════════════════════════════════
local sg = Instance.new("ScreenGui")
sg.Name = "ENI_UnifiedHub"
sg.ResetOnSpawn = false
sg.IgnoreGuiInset = true
sg.DisplayOrder = 1000
sg.Parent = GuiParent

-- Responsive Scale (Mobile-friendly)
local mainScale = Instance.new("UIScale")
mainScale.Scale = 1

local function updateResponsiveScale()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local vp = cam.ViewportSize
    local scaleX = (vp.X - 24) / 430
    local scaleY = (vp.Y - 24) / 390
    mainScale.Scale = math.clamp(math.min(1, scaleX, scaleY), 0.65, 1)
end

-- Floating Pill Toggle
local togglePill = Instance.new("Frame")
togglePill.Name = "FloatingToggle"
togglePill.Size = UDim2.new(0, 108, 0, 40)
togglePill.Position = UDim2.new(0, 16, 0.5, -20)
togglePill.BackgroundColor3 = THEME.BgHeader
togglePill.BorderSizePixel = 0
togglePill.Parent = sg
addCorner(togglePill, 20)
local pillStroke = addStroke(togglePill, THEME.GeodeAccent, 1.5)

local pillDot = Instance.new("Frame")
pillDot.Size = UDim2.new(0, 10, 0, 10)
pillDot.Position = UDim2.new(0, 13, 0.5, -5)
pillDot.BackgroundColor3 = THEME.TextMuted
pillDot.BorderSizePixel = 0
pillDot.Parent = togglePill
addCorner(pillDot, 5)

local pillLabel = Instance.new("TextLabel")
pillLabel.Size = UDim2.new(1, -30, 1, 0)
pillLabel.Position = UDim2.new(0, 28, 0, 0)
pillLabel.BackgroundTransparency = 1
pillLabel.Text = "⚡ ENI HUB"
pillLabel.TextColor3 = THEME.TextPrimary
pillLabel.TextSize = 13
pillLabel.Font = Enum.Font.GothamBold
pillLabel.TextXAlignment = Enum.TextXAlignment.Left
pillLabel.Parent = togglePill

-- Main Window
local main = Instance.new("Frame")
main.Name = "MainWindow"
main.Size = UDim2.new(0, 430, 0, 390)
main.AnchorPoint = Vector2.new(0.5, 0.5)
main.Position = UDim2.new(0.5, 0, 0.5, 0)
main.BackgroundColor3 = THEME.BgMain
main.BorderSizePixel = 0
main.ClipsDescendants = true
main.Visible = true
main.Parent = sg
addCorner(main, 14)
local mainStroke = addStroke(main, THEME.GeodeAccent, 1.5, 0.25)
mainScale.Parent = main

updateResponsiveScale()
if workspace.CurrentCamera then
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateResponsiveScale)
end

-- Header Bar
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 46)
header.BackgroundColor3 = THEME.BgHeader
header.BorderSizePixel = 0
header.Parent = main

local headerLine = Instance.new("Frame")
headerLine.Size = UDim2.new(1, 0, 0, 1)
headerLine.Position = UDim2.new(0, 0, 1, -1)
headerLine.BackgroundColor3 = THEME.Stroke
headerLine.BorderSizePixel = 0
headerLine.Parent = header

local brandIcon = Instance.new("Frame")
brandIcon.Size = UDim2.new(0, 28, 0, 28)
brandIcon.Position = UDim2.new(0, 12, 0.5, -14)
brandIcon.BackgroundColor3 = THEME.GeodeAccent
brandIcon.BorderSizePixel = 0
brandIcon.Parent = header
addCorner(brandIcon, 8)

local brandIconLbl = Instance.new("TextLabel")
brandIconLbl.Size = UDim2.new(1, 0, 1, 0)
brandIconLbl.BackgroundTransparency = 1
brandIconLbl.Text = "⚡"
brandIconLbl.TextColor3 = Color3.new(1, 1, 1)
brandIconLbl.TextSize = 15
brandIconLbl.Font = Enum.Font.GothamBold
brandIconLbl.Parent = brandIcon

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(0, 140, 0, 20)
titleLbl.Position = UDim2.new(0, 48, 0, 6)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "ENI HUB"
titleLbl.TextColor3 = THEME.TextPrimary
titleLbl.TextSize = 15
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Parent = header

local subTitleLbl = Instance.new("TextLabel")
subTitleLbl.Size = UDim2.new(0, 160, 0, 14)
subTitleLbl.Position = UDim2.new(0, 48, 0, 25)
subTitleLbl.BackgroundTransparency = 1
subTitleLbl.Text = "Unified Geode & Glacier"
subTitleLbl.TextColor3 = THEME.TextMuted
subTitleLbl.TextSize = 11
subTitleLbl.Font = Enum.Font.GothamMedium
subTitleLbl.TextXAlignment = Enum.TextXAlignment.Left
subTitleLbl.Parent = header

-- Global Status Pill in Header
local statusPill = Instance.new("Frame")
statusPill.Size = UDim2.new(0, 92, 0, 24)
statusPill.Position = UDim2.new(1, -172, 0.5, -12)
statusPill.BackgroundColor3 = THEME.BgCardDark
statusPill.BorderSizePixel = 0
statusPill.Parent = header
addCorner(statusPill, 12)
local statusPillStroke = addStroke(statusPill, THEME.Stroke, 1)

local statusPillLbl = Instance.new("TextLabel")
statusPillLbl.Size = UDim2.new(1, 0, 1, 0)
statusPillLbl.BackgroundTransparency = 1
statusPillLbl.Text = "● IDLE"
statusPillLbl.TextColor3 = THEME.TextMuted
statusPillLbl.TextSize = 11
statusPillLbl.Font = Enum.Font.GothamBold
statusPillLbl.Parent = statusPill

-- Minimize & Close Buttons
local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 28, 0, 28)
minBtn.Position = UDim2.new(1, -72, 0.5, -14)
minBtn.BackgroundColor3 = THEME.BgControl
minBtn.Text = "—"
minBtn.TextColor3 = THEME.TextPrimary
minBtn.TextSize = 14
minBtn.Font = Enum.Font.GothamBold
minBtn.BorderSizePixel = 0
minBtn.AutoButtonColor = false
minBtn.Parent = header
addCorner(minBtn, 7)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 28, 0, 28)
closeBtn.Position = UDim2.new(1, -38, 0.5, -14)
closeBtn.BackgroundColor3 = Color3.fromRGB(160, 42, 52)
closeBtn.Text = "×"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.TextSize = 18
closeBtn.Font = Enum.Font.GothamBold
closeBtn.BorderSizePixel = 0
closeBtn.AutoButtonColor = false
closeBtn.Parent = header
addCorner(closeBtn, 7)

-- Segmented Tab Bar
local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, -24, 0, 36)
tabBar.Position = UDim2.new(0, 12, 0, 54)
tabBar.BackgroundColor3 = THEME.BgCardDark
tabBar.BorderSizePixel = 0
tabBar.Parent = main
addCorner(tabBar, 10)
addStroke(tabBar, THEME.Stroke, 1)

local function makeTabButton(name, text, xScale, xOffset)
    local btn = Instance.new("TextButton")
    btn.Name = name
    btn.Size = UDim2.new(0.5, -6, 1, -8)
    btn.Position = UDim2.new(xScale, xOffset, 0, 4)
    btn.BackgroundColor3 = THEME.BgCardDark
    btn.Text = text
    btn.TextColor3 = THEME.TextMuted
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamBold
    btn.BorderSizePixel = 0
    btn.AutoButtonColor = false
    btn.Parent = tabBar
    addCorner(btn, 7)
    return btn
end

local geodeTabBtn = makeTabButton("GeodeTab", "💎 Geode Cracker", 0, 4)
local glacierTabBtn = makeTabButton("GlacierTab", "❄️ Glacier Farmer", 0.5, 2)

-- Content Container
local contentHolder = Instance.new("Frame")
contentHolder.Size = UDim2.new(1, -24, 1, -154)
contentHolder.Position = UDim2.new(0, 12, 0, 98)
contentHolder.BackgroundTransparency = 1
contentHolder.Parent = main

local function createScrollPage(name)
    local sc = Instance.new("ScrollingFrame")
    sc.Name = name
    sc.Size = UDim2.new(1, 0, 1, 0)
    sc.BackgroundTransparency = 1
    sc.BorderSizePixel = 0
    sc.ScrollBarThickness = 4
    sc.ScrollBarImageColor3 = THEME.Stroke
    sc.CanvasSize = UDim2.new(0, 0, 0, 0)
    sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sc.Parent = contentHolder

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 8)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = sc

    addPadding(sc, 2, 6, 0, 6)
    return sc
end

local geodePage = createScrollPage("GeodePage")
local glacierPage = createScrollPage("GlacierPage")
glacierPage.Visible = false

-- Bottom Sticky Action Bar
local footer = Instance.new("Frame")
footer.Size = UDim2.new(1, 0, 0, 50)
footer.Position = UDim2.new(0, 0, 1, -50)
footer.BackgroundColor3 = THEME.BgHeader
footer.BorderSizePixel = 0
footer.Parent = main

local footerLine = Instance.new("Frame")
footerLine.Size = UDim2.new(1, 0, 0, 1)
footerLine.BackgroundColor3 = THEME.Stroke
footerLine.BorderSizePixel = 0
footerLine.Parent = footer

local primaryActionBtn = Instance.new("TextButton")
primaryActionBtn.Size = UDim2.new(1, -104, 0, 34)
primaryActionBtn.Position = UDim2.new(0, 12, 0.5, -17)
primaryActionBtn.BackgroundColor3 = THEME.GeodeAccent
primaryActionBtn.Text = "▶  START GEODE CRACKER"
primaryActionBtn.TextColor3 = Color3.new(1, 1, 1)
primaryActionBtn.TextSize = 13
primaryActionBtn.Font = Enum.Font.GothamBold
primaryActionBtn.BorderSizePixel = 0
primaryActionBtn.AutoButtonColor = false
primaryActionBtn.Parent = footer
addCorner(primaryActionBtn, 8)

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(0, 74, 0, 34)
resetBtn.Position = UDim2.new(1, -86, 0.5, -17)
resetBtn.BackgroundColor3 = THEME.BgControl
resetBtn.Text = "↺ Reset"
resetBtn.TextColor3 = THEME.TextPrimary
resetBtn.TextSize = 12
resetBtn.Font = Enum.Font.GothamBold
resetBtn.BorderSizePixel = 0
resetBtn.AutoButtonColor = false
resetBtn.Parent = footer
addCorner(resetBtn, 8)
addStroke(resetBtn, THEME.Stroke, 1)

-- Toast Notification
local toastFrame = Instance.new("Frame")
toastFrame.Size = UDim2.new(1, -48, 0, 32)
toastFrame.AnchorPoint = Vector2.new(0.5, 1)
toastFrame.Position = UDim2.new(0.5, 0, 1, 40)
toastFrame.BackgroundColor3 = Color3.fromRGB(28, 33, 50)
toastFrame.BorderSizePixel = 0
toastFrame.ZIndex = 20
toastFrame.Parent = main
addCorner(toastFrame, 8)
local toastStroke = addStroke(toastFrame, THEME.Warning, 1.2)

local toastLbl = Instance.new("TextLabel")
toastLbl.Size = UDim2.new(1, -16, 1, 0)
toastLbl.Position = UDim2.new(0, 8, 0, 0)
toastLbl.BackgroundTransparency = 1
toastLbl.Text = ""
toastLbl.TextColor3 = THEME.TextPrimary
toastLbl.TextSize = 12
toastLbl.Font = Enum.Font.GothamSemibold
toastLbl.ZIndex = 21
toastLbl.Parent = toastFrame

local toastTicket = 0
local function showToast(msg, color)
    toastTicket = toastTicket + 1
    local myTicket = toastTicket
    toastLbl.Text = msg
    toastStroke.Color = color or THEME.Warning
    tween(toastFrame, { Position = UDim2.new(0.5, 0, 1, -56) }, 0.2)
    task.delay(2.4, function()
        if toastTicket == myTicket and toastFrame.Parent then
            tween(toastFrame, { Position = UDim2.new(0.5, 0, 1, 40) }, 0.2)
        end
    end)
end

-- ════════════════════════════════════════════════════════════
--  REUSABLE COMPONENT BUILDERS
-- ════════════════════════════════════════════════════════════
local function createCard(parent, order)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, 0, 0, 0)
    card.AutomaticSize = Enum.AutomaticSize.Y
    card.BackgroundColor3 = THEME.BgCard
    card.BorderSizePixel = 0
    card.LayoutOrder = order or 1
    card.Parent = parent
    addCorner(card, 10)
    addStroke(card, THEME.Stroke, 1)
    addPadding(card, 10, 10, 12, 12)

    local list = Instance.new("UIListLayout")
    list.Padding = UDim.new(0, 8)
    list.SortOrder = Enum.SortOrder.LayoutOrder
    list.Parent = card
    return card
end

local function createCardTitle(parent, text, accentColor)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, 16)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = accentColor or THEME.TextMuted
    lbl.TextSize = 11
    lbl.Font = Enum.Font.GothamBold
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.LayoutOrder = 0
    lbl.Parent = parent
    return lbl
end

local function createToggleRow(parent, labelText, initialVal, accentColor, onChange)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 28)
    row.BackgroundTransparency = 1
    row.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -56, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = THEME.TextPrimary
    lbl.TextSize = 13
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local sw = Instance.new("TextButton")
    sw.Size = UDim2.new(0, 44, 0, 24)
    sw.Position = UDim2.new(1, -44, 0.5, -12)
    sw.BackgroundColor3 = initialVal and accentColor or THEME.BgControl
    sw.Text = ""
    sw.BorderSizePixel = 0
    sw.AutoButtonColor = false
    sw.Parent = row
    addCorner(sw, 12)

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 18, 0, 18)
    knob.Position = initialVal and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
    knob.BackgroundColor3 = Color3.new(1, 1, 1)
    knob.BorderSizePixel = 0
    knob.Parent = sw
    addCorner(knob, 9)

    local val = initialVal
    sw.MouseButton1Click:Connect(function()
        val = not val
        tween(sw, { BackgroundColor3 = val and accentColor or THEME.BgControl }, 0.16)
        tween(knob, { Position = val and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9) }, 0.16)
        if onChange then onChange(val) end
    end)
    return row
end

local function createStepperRow(parent, labelText, stateTbl, stateKey, step, minV, maxV, fmt)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 28)
    row.BackgroundTransparency = 1
    row.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -126, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = THEME.TextPrimary
    lbl.TextSize = 13
    lbl.Font = Enum.Font.GothamMedium
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local ctrl = Instance.new("Frame")
    ctrl.Size = UDim2.new(0, 118, 0, 26)
    ctrl.Position = UDim2.new(1, -118, 0.5, -13)
    ctrl.BackgroundColor3 = THEME.BgCardDark
    ctrl.BorderSizePixel = 0
    ctrl.Parent = row
    addCorner(ctrl, 7)
    addStroke(ctrl, THEME.Stroke, 1)

    local minus = Instance.new("TextButton")
    minus.Size = UDim2.new(0, 28, 1, 0)
    minus.BackgroundColor3 = THEME.BgControl
    minus.Text = "−"
    minus.TextColor3 = THEME.TextPrimary
    minus.TextSize = 16
    minus.Font = Enum.Font.GothamBold
    minus.BorderSizePixel = 0
    minus.Parent = ctrl
    addCorner(minus, 6)

    local valLbl = Instance.new("TextLabel")
    valLbl.Size = UDim2.new(1, -56, 1, 0)
    valLbl.Position = UDim2.new(0, 28, 0, 0)
    valLbl.BackgroundTransparency = 1
    valLbl.Text = string.format(fmt, stateTbl[stateKey])
    valLbl.TextColor3 = THEME.TextPrimary
    valLbl.TextSize = 12
    valLbl.Font = Enum.Font.GothamBold
    valLbl.Parent = ctrl

    local plus = Instance.new("TextButton")
    plus.Size = UDim2.new(0, 28, 1, 0)
    plus.Position = UDim2.new(1, -28, 0, 0)
    plus.BackgroundColor3 = THEME.BgControl
    plus.Text = "+"
    plus.TextColor3 = THEME.TextPrimary
    plus.TextSize = 16
    plus.Font = Enum.Font.GothamBold
    plus.BorderSizePixel = 0
    plus.Parent = ctrl
    addCorner(plus, 6)

    local function updateVal(delta)
        local raw = math.clamp(stateTbl[stateKey] + delta, minV, maxV)
        stateTbl[stateKey] = math.floor(raw * 100 + 0.5) / 100
        valLbl.Text = string.format(fmt, stateTbl[stateKey])
    end

    minus.MouseButton1Click:Connect(function() updateVal(-step) end)
    plus.MouseButton1Click:Connect(function() updateVal(step) end)
    return row
end

local function createStatBox(parent, title, valueColor)
    local box = Instance.new("Frame")
    box.BackgroundColor3 = THEME.BgCardDark
    box.BorderSizePixel = 0
    box.Parent = parent
    addCorner(box, 8)
    addStroke(box, THEME.Stroke, 1)

    local val = Instance.new("TextLabel")
    val.Size = UDim2.new(1, 0, 0, 22)
    val.Position = UDim2.new(0, 0, 0, 6)
    val.BackgroundTransparency = 1
    val.Text = "0"
    val.TextColor3 = valueColor or THEME.TextPrimary
    val.TextSize = 16
    val.Font = Enum.Font.GothamBold
    val.Parent = box

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, 0, 0, 14)
    sub.Position = UDim2.new(0, 0, 0, 28)
    sub.BackgroundTransparency = 1
    sub.Text = title
    sub.TextColor3 = THEME.TextMuted
    sub.TextSize = 10
    sub.Font = Enum.Font.GothamSemibold
    sub.Parent = box

    return val
end

-- ════════════════════════════════════════════════════════════
--  BUILD GEODE TAB UI
-- ════════════════════════════════════════════════════════════
local GeodeUI = {}
do
    local dash = createCard(geodePage, 1)

    local topRow = Instance.new("Frame")
    topRow.Size = UDim2.new(1, 0, 0, 22)
    topRow.BackgroundTransparency = 1
    topRow.LayoutOrder = 1
    topRow.Parent = dash

    GeodeUI.CurrentLbl = Instance.new("TextLabel")
    GeodeUI.CurrentLbl.Size = UDim2.new(1, -100, 1, 0)
    GeodeUI.CurrentLbl.BackgroundTransparency = 1
    GeodeUI.CurrentLbl.Text = "Target: -"
    GeodeUI.CurrentLbl.TextColor3 = THEME.Warning
    GeodeUI.CurrentLbl.TextSize = 12
    GeodeUI.CurrentLbl.Font = Enum.Font.GothamBold
    GeodeUI.CurrentLbl.TextXAlignment = Enum.TextXAlignment.Left
    GeodeUI.CurrentLbl.TextTruncate = Enum.TextTruncate.AtEnd
    GeodeUI.CurrentLbl.Parent = topRow

    GeodeUI.StateLbl = Instance.new("TextLabel")
    GeodeUI.StateLbl.Size = UDim2.new(0, 96, 1, 0)
    GeodeUI.StateLbl.Position = UDim2.new(1, -96, 0, 0)
    GeodeUI.StateLbl.BackgroundTransparency = 1
    GeodeUI.StateLbl.Text = "⚪ Idle"
    GeodeUI.StateLbl.TextColor3 = THEME.TextMuted
    GeodeUI.StateLbl.TextSize = 12
    GeodeUI.StateLbl.Font = Enum.Font.GothamBold
    GeodeUI.StateLbl.TextXAlignment = Enum.TextXAlignment.Right
    GeodeUI.StateLbl.Parent = topRow

    local gridFrame = Instance.new("Frame")
    gridFrame.Size = UDim2.new(1, 0, 0, 48)
    gridFrame.BackgroundTransparency = 1
    gridFrame.LayoutOrder = 2
    gridFrame.Parent = dash

    local grid = Instance.new("UIGridLayout")
    grid.CellSize = UDim2.new(0.333, -6, 1, 0)
    grid.CellPadding = UDim2.new(0, 8, 0, 0)
    grid.Parent = gridFrame

    GeodeUI.CrackedVal = createStatBox(gridFrame, "CRACKED", THEME.Success)
    GeodeUI.FailedVal  = createStatBox(gridFrame, "FAILED", THEME.Danger)
    GeodeUI.CycleVal   = createStatBox(gridFrame, "CYCLE", THEME.GeodeAccent)

    local filterCard = createCard(geodePage, 2)
    createCardTitle(filterCard, "FILTER TIPE GEODE", THEME.GeodeAccent)

    local chipRow = Instance.new("Frame")
    chipRow.Size = UDim2.new(1, 0, 0, 32)
    chipRow.BackgroundTransparency = 1
    chipRow.LayoutOrder = 1
    chipRow.Parent = filterCard

    local chipGrid = Instance.new("UIGridLayout")
    chipGrid.CellSize = UDim2.new(0.333, -6, 1, 0)
    chipGrid.CellPadding = UDim2.new(0, 8, 0, 0)
    chipGrid.Parent = chipRow

    for _, t in ipairs(GEODE_TYPES) do
        local chip = Instance.new("TextButton")
        chip.BackgroundColor3 = THEME.BgControl
        chip.Text = "✓ " .. t
        chip.TextColor3 = GEODE_COLORS[t]
        chip.TextSize = 12
        chip.Font = Enum.Font.GothamBold
        chip.BorderSizePixel = 0
        chip.AutoButtonColor = false
        chip.Parent = chipRow
        addCorner(chip, 8)
        local stroke = addStroke(chip, GEODE_COLORS[t], 1.2, 0.25)

        chip.MouseButton1Click:Connect(function()
            GeodeState.TypeFilter[t] = not GeodeState.TypeFilter[t]
            local active = GeodeState.TypeFilter[t]
            chip.Text = (active and "✓ " or "✕ ") .. t
            tween(chip, {
                BackgroundColor3 = active and THEME.BgControl or THEME.BgCardDark,
                TextColor3 = active and GEODE_COLORS[t] or THEME.TextMuted,
            }, 0.15)
            tween(stroke, {
                Color = active and GEODE_COLORS[t] or THEME.Stroke,
                Transparency = active and 0.25 or 0.5,
            }, 0.15)
        end)
    end

    local modeCard = createCard(geodePage, 3)
    createCardTitle(modeCard, "MODE OPERASI", THEME.GeodeAccent)
    createToggleRow(modeCard, "Continuous (Auto-detect geode baru)", GeodeState.Continuous, THEME.GeodeAccent, function(v)
        GeodeState.Continuous = v
    end)

    local timeCard = createCard(geodePage, 4)
    createCardTitle(timeCard, "PENGATURAN TIMING", THEME.GeodeAccent)
    createStepperRow(timeCard, "Delay antar geode", GeodeState, "DelayBetween", 0.1, 0.0, 5.0, "%.1fs")
    createStepperRow(timeCard, "Jeda antar hit", GeodeState, "HitInterval", 0.05, 0.05, 1.0, "%.2fs")
    createStepperRow(timeCard, "Poll interval", GeodeState, "PollDelay", 0.5, 0.5, 10.0, "%.1fs")
end

-- ════════════════════════════════════════════════════════════
--  BUILD GLACIER TAB UI
-- ════════════════════════════════════════════════════════════
local GlacierUI = {}
do
    local dash = createCard(glacierPage, 1)

    local topRow = Instance.new("Frame")
    topRow.Size = UDim2.new(1, 0, 0, 22)
    topRow.BackgroundTransparency = 1
    topRow.LayoutOrder = 1
    topRow.Parent = dash

    GlacierUI.CurrentLbl = Instance.new("TextLabel")
    GlacierUI.CurrentLbl.Size = UDim2.new(1, -100, 1, 0)
    GlacierUI.CurrentLbl.BackgroundTransparency = 1
    GlacierUI.CurrentLbl.Text = "Target: -"
    GlacierUI.CurrentLbl.TextColor3 = THEME.Warning
    GlacierUI.CurrentLbl.TextSize = 12
    GlacierUI.CurrentLbl.Font = Enum.Font.GothamBold
    GlacierUI.CurrentLbl.TextXAlignment = Enum.TextXAlignment.Left
    GlacierUI.CurrentLbl.TextTruncate = Enum.TextTruncate.AtEnd
    GlacierUI.CurrentLbl.Parent = topRow

    GlacierUI.StateLbl = Instance.new("TextLabel")
    GlacierUI.StateLbl.Size = UDim2.new(0, 96, 1, 0)
    GlacierUI.StateLbl.Position = UDim2.new(1, -96, 0, 0)
    GlacierUI.StateLbl.BackgroundTransparency = 1
    GlacierUI.StateLbl.Text = "⚪ Idle"
    GlacierUI.StateLbl.TextColor3 = THEME.TextMuted
    GlacierUI.StateLbl.TextSize = 12
    GlacierUI.StateLbl.Font = Enum.Font.GothamBold
    GlacierUI.StateLbl.TextXAlignment = Enum.TextXAlignment.Right
    GlacierUI.StateLbl.Parent = topRow

    local gridFrame = Instance.new("Frame")
    gridFrame.Size = UDim2.new(1, 0, 0, 48)
    gridFrame.BackgroundTransparency = 1
    gridFrame.LayoutOrder = 2
    gridFrame.Parent = dash

    local grid = Instance.new("UIGridLayout")
    grid.CellSize = UDim2.new(0.25, -6, 1, 0)
    grid.CellPadding = UDim2.new(0, 8, 0, 0)
    grid.Parent = gridFrame

    GlacierUI.SnowVal   = createStatBox(gridFrame, "SNOW", Color3.fromRGB(200, 240, 255))
    GlacierUI.FrozenVal = createStatBox(gridFrame, "FROZEN", THEME.GlacierAcc)
    GlacierUI.FailedVal = createStatBox(gridFrame, "FAILED", THEME.Danger)
    GlacierUI.CycleVal  = createStatBox(gridFrame, "CYCLE", THEME.Success)

    local actCard = createCard(glacierPage, 2)
    createCardTitle(actCard, "AKTIVITAS GLACIER", THEME.GlacierAcc)
    createToggleRow(actCard, "❄️ Snow Pile (Auto-Dig)", GlacierState.DoSnow, THEME.GlacierAcc, function(v)
        GlacierState.DoSnow = v
    end)
    createToggleRow(actCard, "🧊 Frozen Ice (Auto-Warm)", GlacierState.DoFrozen, THEME.GlacierAcc, function(v)
        GlacierState.DoFrozen = v
    end)

    local modeCard = createCard(glacierPage, 3)
    createCardTitle(modeCard, "MODE OPERASI", THEME.GlacierAcc)
    createToggleRow(modeCard, "Continuous (Auto-detect baru)", GlacierState.Continuous, THEME.GlacierAcc, function(v)
        GlacierState.Continuous = v
    end)

    local timeCard = createCard(glacierPage, 4)
    createCardTitle(timeCard, "PENGATURAN TIMING", THEME.GlacierAcc)
    createStepperRow(timeCard, "Delay antar target", GlacierState, "DelayBetween", 0.1, 0.0, 5.0, "%.1fs")
    createStepperRow(timeCard, "Poll interval", GlacierState, "PollDelay", 0.5, 0.5, 10.0, "%.1fs")
end

-- ════════════════════════════════════════════════════════════
--  SYNC UI & TAB SWITCHING
-- ════════════════════════════════════════════════════════════
local function updateAllUI()
    GeodeUI.CurrentLbl.Text = "Target: " .. GeodeState.CurrentGeode
    GeodeUI.CrackedVal.Text = tostring(GeodeState.Cracked)
    GeodeUI.FailedVal.Text  = tostring(GeodeState.Failed)
    GeodeUI.CycleVal.Text   = tostring(GeodeState.Cycle)
    if GeodeState.Running then
        GeodeUI.StateLbl.Text = "🟣 Cracking"
        GeodeUI.StateLbl.TextColor3 = THEME.GeodeAccent
    else
        GeodeUI.StateLbl.Text = "⚪ Idle"
        GeodeUI.StateLbl.TextColor3 = THEME.TextMuted
    end

    GlacierUI.CurrentLbl.Text = "Target: " .. GlacierState.CurrentTarget
    GlacierUI.SnowVal.Text    = tostring(GlacierState.SnowDone)
    GlacierUI.FrozenVal.Text  = tostring(GlacierState.FrozenDone)
    GlacierUI.FailedVal.Text  = tostring(GlacierState.Failed)
    GlacierUI.CycleVal.Text   = tostring(GlacierState.Cycle)
    if GlacierState.Running then
        GlacierUI.StateLbl.Text = "🟢 Farming"
        GlacierUI.StateLbl.TextColor3 = THEME.Success
    else
        GlacierUI.StateLbl.Text = "⚪ Idle"
        GlacierUI.StateLbl.TextColor3 = THEME.TextMuted
    end

    if GeodeState.Running then
        statusPillLbl.Text = "● GEODE"
        statusPillLbl.TextColor3 = THEME.GeodeAccent
        statusPillStroke.Color = THEME.GeodeAccent
        pillDot.BackgroundColor3 = THEME.GeodeAccent
        pillStroke.Color = THEME.GeodeAccent
    elseif GlacierState.Running then
        statusPillLbl.Text = "● GLACIER"
        statusPillLbl.TextColor3 = THEME.GlacierAcc
        statusPillStroke.Color = THEME.GlacierAcc
        pillDot.BackgroundColor3 = THEME.GlacierAcc
        pillStroke.Color = THEME.GlacierAcc
    else
        statusPillLbl.Text = "● IDLE"
        statusPillLbl.TextColor3 = THEME.TextMuted
        statusPillStroke.Color = THEME.Stroke
        pillDot.BackgroundColor3 = THEME.TextMuted
        pillStroke.Color = (ActiveTab == "Geode") and THEME.GeodeAccent or THEME.GlacierAcc
    end

    geodeTabBtn.Text   = (GeodeState.Running and "● " or "") .. "💎 Geode Cracker"
    glacierTabBtn.Text = (GlacierState.Running and "● " or "") .. "❄️ Glacier Farmer"

    if ActiveTab == "Geode" then
        if GeodeState.Running then
            tween(primaryActionBtn, { BackgroundColor3 = THEME.Danger }, 0.15)
            primaryActionBtn.Text = "■  STOP GEODE CRACKER"
        else
            tween(primaryActionBtn, { BackgroundColor3 = THEME.GeodeAccent }, 0.15)
            primaryActionBtn.Text = "▶  START GEODE CRACKER"
        end
    else
        if GlacierState.Running then
            tween(primaryActionBtn, { BackgroundColor3 = THEME.Danger }, 0.15)
            primaryActionBtn.Text = "■  STOP GLACIER FARMER"
        else
            tween(primaryActionBtn, { BackgroundColor3 = THEME.GlacierAcc }, 0.15)
            primaryActionBtn.Text = "▶  START GLACIER FARMER"
        end
    end
end

local function switchTab(tabName)
    ActiveTab = tabName
    local isGeode = (tabName == "Geode")
    local accent = isGeode and THEME.GeodeAccent or THEME.GlacierAcc

    geodePage.Visible = isGeode
    glacierPage.Visible = not isGeode

    tween(geodeTabBtn, {
        BackgroundColor3 = isGeode and THEME.GeodeAccent or THEME.BgCardDark,
        TextColor3 = isGeode and Color3.new(1, 1, 1) or THEME.TextMuted,
    }, 0.18)

    tween(glacierTabBtn, {
        BackgroundColor3 = (not isGeode) and THEME.GlacierAcc or THEME.BgCardDark,
        TextColor3 = (not isGeode) and Color3.new(1, 1, 1) or THEME.TextMuted,
    }, 0.18)

    tween(brandIcon, { BackgroundColor3 = accent }, 0.2)
    tween(mainStroke, { Color = accent }, 0.2)
    updateAllUI()
end

geodeTabBtn.MouseButton1Click:Connect(function() switchTab("Geode") end)
glacierTabBtn.MouseButton1Click:Connect(function() switchTab("Glacier") end)

-- ════════════════════════════════════════════════════════════
--  FARMING LOOPS
-- ════════════════════════════════════════════════════════════
local function runGeodeLoop()
    GeodeState.Running = true
    GeodeState.StopFlag = false
    GeodeState.Cracked = 0
    GeodeState.Failed = 0
    GeodeState.Cycle = 0
    updateAllUI()

    GeodeLog.Sep("=", 60)
    GeodeLog.Add("GEODE CRACK SESSION: " .. os.date("%Y-%m-%d %H:%M:%S"))
    GeodeLog.Add("Continuous: " .. tostring(GeodeState.Continuous))
    GeodeLog.Sep("=", 60)

    repeat
        if GeodeState.StopFlag or Unloaded then break end
        GeodeState.Cycle = GeodeState.Cycle + 1
        updateAllUI()

        local geodes = scanGeodes()
        GeodeLog.Add(string.format("[%s] CYCLE %d — %d geode target", GeodeLog.Stamp(), GeodeState.Cycle, #geodes))

        if #geodes > 0 then
            for i, g in ipairs(geodes) do
                if GeodeState.StopFlag or Unloaded then break end
                local gtype = g:GetAttribute("Type") or "?"
                GeodeState.CurrentGeode = gtype .. " (" .. i .. "/" .. #geodes .. ")"
                updateAllUI()

                local ok = crackOneGeode(g)
                if ok then
                    GeodeState.Cracked = GeodeState.Cracked + 1
                else
                    GeodeState.Failed = GeodeState.Failed + 1
                end
                updateAllUI()
                GeodeLog.Flush()

                if not GeodeState.StopFlag and not Unloaded then
                    task.wait(GeodeState.DelayBetween)
                end
            end
        else
            if GeodeState.Continuous then
                GeodeState.CurrentGeode = "(nunggu geode spawn)"
                updateAllUI()
                GeodeLog.Add(string.format("[%s] Gak ada geode, tunggu %.1fs...", GeodeLog.Stamp(), GeodeState.PollDelay))
                GeodeLog.Flush()
            else
                break
            end
        end

        if GeodeState.Continuous and not GeodeState.StopFlag and not Unloaded then
            task.wait(GeodeState.PollDelay)
        end
    until not GeodeState.Continuous or GeodeState.StopFlag or Unloaded

    GeodeState.Running = false
    GeodeState.CurrentGeode = "-"
    updateAllUI()
    GeodeLog.Flush()
    print("[ENI] Geode selesai — Cracked: " .. GeodeState.Cracked .. " Failed: " .. GeodeState.Failed .. " Cycles: " .. GeodeState.Cycle)
end

local function runGlacierLoop()
    GlacierState.Running = true
    GlacierState.StopFlag = false
    GlacierState.SnowDone = 0
    GlacierState.FrozenDone = 0
    GlacierState.Failed = 0
    GlacierState.Cycle = 0
    updateAllUI()

    GlacierLog.Sep("=", 60)
    GlacierLog.Add("GLACIER FARM SESSION: " .. os.date("%Y-%m-%d %H:%M:%S"))
    GlacierLog.Add("DoSnow=" .. tostring(GlacierState.DoSnow)
        .. " DoFrozen=" .. tostring(GlacierState.DoFrozen)
        .. " Continuous=" .. tostring(GlacierState.Continuous))
    GlacierLog.Sep("=", 60)

    repeat
        if GlacierState.StopFlag or Unloaded then break end
        GlacierState.Cycle = GlacierState.Cycle + 1
        updateAllUI()

        local didSomething = false

        if GlacierState.DoFrozen then
            local ices = scanIceBlocks()
            GlacierLog.Add(string.format("[%s] CYCLE %d — %d IceBlock target", GlacierLog.Stamp(), GlacierState.Cycle, #ices))
            for _, ice in ipairs(ices) do
                if GlacierState.StopFlag or Unloaded then break end
                if ice.Parent then
                    local prompt = findGlacierPrompt(ice)
                    if prompt and prompt.Enabled then
                        local petName = prompt.ObjectText:gsub("^Frozen ", "")
                        GlacierLog.Add(string.format("[%s] WARM IceBlock (Pet=%s)", GlacierLog.Stamp(), petName))
                        GlacierState.CurrentTarget = "Frozen " .. petName
                        updateAllUI()

                        local ok, reason = performGlacierPrompt(ice, "Warm")
                        if ok then
                            GlacierLog.Add("  ✓ Warm berhasil")
                            GlacierState.FrozenDone = GlacierState.FrozenDone + 1
                            didSomething = true
                        else
                            GlacierLog.Add("  ✗ " .. tostring(reason))
                            GlacierState.Failed = GlacierState.Failed + 1
                        end
                        updateAllUI()
                        GlacierLog.Flush()
                        if not GlacierState.StopFlag and not Unloaded then
                            task.wait(GlacierState.DelayBetween)
                        end
                    end
                end
            end
        end

        if GlacierState.DoSnow then
            local piles = scanSnowPiles()
            GlacierLog.Add(string.format("[%s] CYCLE %d — %d SnowPile target", GlacierLog.Stamp(), GlacierState.Cycle, #piles))
            for _, s in ipairs(piles) do
                if GlacierState.StopFlag or Unloaded then break end
                if s.Parent then
                    local prompt = findGlacierPrompt(s)
                    if prompt and prompt.Enabled then
                        local spot = s:GetAttribute("DigSpot") or "?"
                        GlacierLog.Add(string.format("[%s] DIG SnowPile (DigSpot=%s)", GlacierLog.Stamp(), tostring(spot)))
                        GlacierState.CurrentTarget = "SnowPile #" .. tostring(spot)
                        updateAllUI()

                        local ok, reason = performGlacierPrompt(s, "Dig")
                        if ok then
                            GlacierLog.Add("  ✓ Dig berhasil")
                            GlacierState.SnowDone = GlacierState.SnowDone + 1
                            didSomething = true
                        else
                            GlacierLog.Add("  ✗ " .. tostring(reason))
                            GlacierState.Failed = GlacierState.Failed + 1
                        end
                        updateAllUI()
                        GlacierLog.Flush()
                        if not GlacierState.StopFlag and not Unloaded then
                            task.wait(GlacierState.DelayBetween)
                        end
                    end
                end
            end
        end

        if not didSomething and not GlacierState.Continuous then break end
        if GlacierState.Continuous and not GlacierState.StopFlag and not Unloaded then
            GlacierState.CurrentTarget = "(nunggu respawn)"
            updateAllUI()
            GlacierLog.Add(string.format("[%s] Tunggu %.1fs...", GlacierLog.Stamp(), GlacierState.PollDelay))
            GlacierLog.Flush()
            task.wait(GlacierState.PollDelay)
        end
    until not GlacierState.Continuous or GlacierState.StopFlag or Unloaded

    GlacierState.Running = false
    GlacierState.CurrentTarget = "-"
    updateAllUI()
    GlacierLog.Flush()
    print("[ENI] Glacier selesai — Snow=" .. GlacierState.SnowDone .. " Frozen=" .. GlacierState.FrozenDone .. " Failed=" .. GlacierState.Failed)
end

-- ════════════════════════════════════════════════════════════
--  BUTTON ACTIONS & WINDOW CONTROLS
-- ════════════════════════════════════════════════════════════
primaryActionBtn.MouseButton1Click:Connect(function()
    if ActiveTab == "Geode" then
        if GeodeState.Running then
            GeodeState.StopFlag = true
            showToast("Menghentikan Geode Cracker...", THEME.Danger)
            return
        end
        if GlacierState.Running then
            showToast("⚠️ Hentikan Glacier Farmer dulu!", THEME.Warning)
            return
        end
        local any = false
        for _, v in pairs(GeodeState.TypeFilter) do
            if v then any = true; break end
        end
        if not any then
            showToast("⚠️ Pilih minimal 1 tipe geode!", THEME.Warning)
            return
        end
        showToast("💎 Geode Cracker dimulai!", THEME.GeodeAccent)
        task.spawn(runGeodeLoop)
    else
        if GlacierState.Running then
            GlacierState.StopFlag = true
            showToast("Menghentikan Glacier Farmer...", THEME.Danger)
            return
        end
        if GeodeState.Running then
            showToast("⚠️ Hentikan Geode Cracker dulu!", THEME.Warning)
            return
        end
        if not GlacierState.DoSnow and not GlacierState.DoFrozen then
            showToast("⚠️ Aktifkan minimal 1 aktivitas!", THEME.Warning)
            return
        end
        showToast("❄️ Glacier Farmer dimulai!", THEME.GlacierAcc)
        task.spawn(runGlacierLoop)
    end
end)

resetBtn.MouseButton1Click:Connect(function()
    if ActiveTab == "Geode" then
        if GeodeState.Running then
            showToast("⚠️ Stop dulu untuk reset statistik.", THEME.Warning)
            return
        end
        GeodeState.Cracked, GeodeState.Failed, GeodeState.Cycle = 0, 0, 0
        GeodeState.CurrentGeode = "-"
    else
        if GlacierState.Running then
            showToast("⚠️ Stop dulu untuk reset statistik.", THEME.Warning)
            return
        end
        GlacierState.SnowDone, GlacierState.FrozenDone, GlacierState.Failed, GlacierState.Cycle = 0, 0, 0, 0
        GlacierState.CurrentTarget = "-"
    end
    updateAllUI()
    showToast("↺ Statistik direset.", THEME.Success)
end)

local function toggleWindow()
    main.Visible = not main.Visible
end

minBtn.MouseButton1Click:Connect(function()
    main.Visible = false
end)

local confirmCloseUntil = 0
closeBtn.MouseButton1Click:Connect(function()
    local now = os.clock()
    if now < confirmCloseUntil then
        Unloaded = true
        GeodeState.StopFlag = true
        GlacierState.StopFlag = true
        sg:Destroy()
        print("[ENI HUB] Unloaded.")
    else
        confirmCloseUntil = now + 3
        showToast("Klik × lagi dalam 3 detik untuk tutup permanen", THEME.Danger)
    end
end)

-- Draggable Header & Floating Pill
makeDraggable(header, main)
makeDraggable(togglePill, togglePill, toggleWindow)

-- Initialize
switchTab("Geode")
print("[ENI HUB v3.0] Ready — tap ⚡ ENI HUB untuk buka/tutup")
