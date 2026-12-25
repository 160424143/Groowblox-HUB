-- =========================================================================
-- CLEAR WORLD (Growblox) v3
-- Auto break dirt, rock, lava + cave background, baris demi baris sampai dasar.
-- 3 MODE:  Clear (turun 1)  |  Dirt Farm (turun 2 + Wooden Platform di ujung)  |  Dirt Farm Atas (tanam -> panen -> pasang dirt -> naik)
-- Berdiri di baris PALING ATAS yang mau dibersihkan, lalu tekan MULAI.
-- UI: 4 tab (Utama / Blok / Atur / Log), bisa minimize, geser, resize, skala.
-- Console Delta tidak jalan -> semua pesan masuk tab Log (ada tombol Salin).
-- =========================================================================

local CFG = {
    DIRECTION      = 1,      -- 1 kanan, -1 kiri (arah baris pertama)
    ROWS           = 0,      -- 0 = sampai dasar world (UI: ∞)
    MODE           = 1,      -- 1 = Clear (turun 1), 2 = Dirt Farm (turun 2 + Wooden Platform di ujung)
    ROW_STEP       = 1,      -- otomatis dari MODE (1 atau 2)
    PLATFORM_ID    = 0,      -- ID Wooden Platform (0 = cari otomatis dari nama)
    BREAK          = {dirt = true, rock = true, lava = true, bg = true, other = false},
    SPEED          = 2,      -- 1 pelan, 2 normal, 3 cepat
    REST           = true,   -- istirahat acak
    STOP_ON_STAFF  = true,
    STOP_ON_PLAYER = false,
    RING           = false,  -- Dirt Farm Atas: true = pakai jangkauan Ring of Range
    LAVA_GUARD     = true,   -- cek PIJAKAN: kalau lava -> break -> taruh dirt
    UI_SCALE       = 1,
    ACCENT         = 1,
}
local EXTRA_IDS: {[number]: boolean} = {}      -- ID tambahan manual (tab Blok)

local SPEEDS = {
    {name = "Pelan",  hit = {0.14, 0.26}, step = {0.07, 0.18}},
    {name = "Normal", hit = {0.09, 0.19}, step = {0.04, 0.14}},
    {name = "Cepat",  hit = {0.06, 0.12}, step = {0.02, 0.08}},
}
local REST_EVERY = {12, 30}
local REST_TIME  = {0.6, 1.8}
local BLACKLIST  = {"bedrock", "door", "lock", "portal", "sign", "checkpoint", "entrance", "exit"}
local ACCENTS = {
    {"Ungu",   Color3.fromRGB(99, 102, 241)},
    {"Biru",   Color3.fromRGB(59, 130, 246)},
    {"Hijau",  Color3.fromRGB(34, 197, 94)},
    {"Oranye", Color3.fromRGB(249, 115, 22)},
    {"Pink",   Color3.fromRGB(236, 72, 153)},
}
local CFG_FILE = "ClearWorld_cfg.json"

if not game:IsLoaded() then game.Loaded:Wait() end

local set_id = (setthreadidentity or setidentity or function(_) end) :: any
local function elevate() pcall(set_id, 7) end
elevate()

local genv = getgenv() :: any
if genv.ClearWorld_Cleanup then pcall(genv.ClearWorld_Cleanup) end

local Players = game:GetService("Players")
local VIM = game:GetService("VirtualInputManager")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local StarterGui = game:GetService("StarterGui")
local lp = Players.LocalPlayer
local getconns = (getconnections :: any)

-- state
local running, paused = false, false
local winW, winH = 300, 360
local conns: {RBXScriptConnection} = {}
local function bind(sig: any, fn: any)
    local c = sig:Connect(fn)
    table.insert(conns, c)
    return c
end

local ID_GROUP: {[number]: string} = {[2] = "dirt"}
local ID_NAME: {[number]: string} = {[2] = "dirt"}
local Farm: any = {platformId = 0, pid = 0, enabled = false, warnedStock = false}
local Up: any = {seedId = 0, dirtId = 0, platId = 0, trees = nil, ripeFn = nil, plantedAt = {}, fails = {}, skipUntil = {}, dead = {},
    planted = 0, harvested = 0, placed = 0, platPlaced = 0, growing = 0, seeds = 0, dirt = 0, plat = 0,
    floorsDone = 0, floorsTotal = 0, dirRight = true, phaseText = "", guardMsg = nil}
local stats = {total = 0, dirt = 0, rock = 0, lava = 0, other = 0, bg = 0,
    rows = 0, rowsDone = 0, elapsed = 0, startY = 0, finished = false}

local function key(k: Enum.KeyCode, down: boolean)
    elevate()
    pcall(function() VIM:SendKeyEvent(down, k, false, game) end)
end
local function rnd(a: number, b: number) return a + math.random() * (b - a) end

-- =========================================================================
-- Simpan / muat config
-- =========================================================================
local function clampCfg()
    CFG.SPEED = math.clamp(math.floor(CFG.SPEED), 1, 3)
    CFG.MODE = math.clamp(math.floor(CFG.MODE or 1), 1, 3)
    CFG.ROW_STEP = (CFG.MODE == 2) and 2 or 1
    CFG.PLATFORM_ID = math.clamp(math.floor(CFG.PLATFORM_ID or 0), 0, 1000000)
    CFG.ROWS = math.clamp(math.floor(CFG.ROWS), 0, 60)
    CFG.UI_SCALE = math.clamp(CFG.UI_SCALE, 0.7, 1.4)
    CFG.ACCENT = math.clamp(math.floor(CFG.ACCENT), 1, #ACCENTS)
    CFG.DIRECTION = CFG.DIRECTION >= 0 and 1 or -1
    winW = math.clamp(winW, 250, 560)
    winH = math.clamp(winH, 280, 640)
end

local function loadCfg(): boolean
    local okF, exists = pcall(function() return isfile and isfile(CFG_FILE) end)
    if not (okF and exists) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CFG_FILE)) end)
    if not ok or type(data) ~= "table" then return false end
    for _, k in ipairs({"DIRECTION", "ROWS", "ROW_STEP", "SPEED", "UI_SCALE", "ACCENT", "MODE", "PLATFORM_ID"}) do
        if type(data[k]) == "number" then CFG[k] = data[k] end
    end
    -- config lama (tanpa MODE): ROW_STEP 2 = Dirt Farm, selain itu Clear
    if type(data.MODE) ~= "number" then
        CFG.MODE = (type(data.ROW_STEP) == "number" and data.ROW_STEP == 2) and 2 or 1
    end
    for _, k in ipairs({"REST", "STOP_ON_STAFF", "STOP_ON_PLAYER", "LAVA_GUARD", "RING"}) do
        if type(data[k]) == "boolean" then CFG[k] = data[k] end
    end
    if type(data.BREAK) == "table" then
        for k in pairs(CFG.BREAK) do
            if type(data.BREAK[k]) == "boolean" then CFG.BREAK[k] = data.BREAK[k] end
        end
    end
    if type(data.W) == "number" then winW = data.W end
    if type(data.H) == "number" then winH = data.H end
    if type(data.EXTRA) == "table" then
        for _, id in ipairs(data.EXTRA) do
            if type(id) == "number" then EXTRA_IDS[id] = true end
        end
    end
    clampCfg()
    return true
end

local function saveCfg(): boolean
    local extra = {}
    for id in pairs(EXTRA_IDS) do table.insert(extra, id) end
    local payload = {
        DIRECTION = CFG.DIRECTION, ROWS = CFG.ROWS, ROW_STEP = CFG.ROW_STEP, SPEED = CFG.SPEED, MODE = CFG.MODE, PLATFORM_ID = CFG.PLATFORM_ID,
        UI_SCALE = CFG.UI_SCALE, ACCENT = CFG.ACCENT, REST = CFG.REST,
        STOP_ON_STAFF = CFG.STOP_ON_STAFF, STOP_ON_PLAYER = CFG.STOP_ON_PLAYER, LAVA_GUARD = CFG.LAVA_GUARD, RING = CFG.RING,
        BREAK = CFG.BREAK, W = winW, H = winH, EXTRA = extra,
    }
    local ok = pcall(function() writefile(CFG_FILE, HttpService:JSONEncode(payload)) end)
    return ok
end

loadCfg()

-- =========================================================================
-- UI
-- =========================================================================
local C = {
    bg     = Color3.fromRGB(18, 20, 28),
    panel  = Color3.fromRGB(30, 33, 46),
    panel2 = Color3.fromRGB(40, 44, 60),
    text   = Color3.fromRGB(235, 237, 245),
    sub    = Color3.fromRGB(150, 156, 175),
    accent = ACCENTS[CFG.ACCENT][2],
    green  = Color3.fromRGB(34, 197, 94),
    red    = Color3.fromRGB(239, 68, 68),
    amber  = Color3.fromRGB(245, 158, 11),
}

local okH, hui = pcall(function() return (gethui :: any)() end)
local guiParent = (okH and hui) or lp:WaitForChild("PlayerGui")

local orderN: {[Instance]: number} = {}
local function make(class: string, props: any, parent: Instance?): any
    local o = Instance.new(class)
    for k, v in pairs(props) do (o :: any)[k] = v end
    if parent then
        if o:IsA("GuiObject") and parent:IsA("ScrollingFrame") then
            orderN[parent] = (orderN[parent] or 0) + 1
            local oa: any = o
            oa.LayoutOrder = orderN[parent]
        end
        o.Parent = parent
    end
    return o
end
local function round(o: Instance, r: number) make("UICorner", {CornerRadius = UDim.new(0, r)}, o) end

local refreshers: {() -> ()} = {}
local function refreshAll() for _, f in ipairs(refreshers) do f() end end

local startJob: any, stopJob: any, togglePause: any
local applyAccent: any
local runDiag: any
local logList: any

local gui = make("ScreenGui", {Name = "ClearWorldUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, guiParent)

local main = make("Frame", {
    Size = UDim2.fromOffset(winW, winH), Position = UDim2.fromOffset(24, 90),
    BackgroundColor3 = C.bg, BorderSizePixel = 0, ClipsDescendants = true,
}, gui)
round(main, 12)
local mainStroke = make("UIStroke", {Color = C.accent, Thickness = 1.2, Transparency = 0.35}, main)
local uiScale = make("UIScale", {Scale = CFG.UI_SCALE}, main)

-- ---------- header ----------
local header = make("Frame", {Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = C.panel, BorderSizePixel = 0}, main)
round(header, 12)
make("Frame", {Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12), BackgroundColor3 = C.panel, BorderSizePixel = 0}, header)
local hdot = make("Frame", {Size = UDim2.fromOffset(10, 10), Position = UDim2.new(0, 12, 0.5, -5), BackgroundColor3 = C.sub, BorderSizePixel = 0}, header)
round(hdot, 5)
make("TextLabel", {
    Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(30, 3), BackgroundTransparency = 1,
    Text = "⛏  Clear World", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
}, header)
local headSub = make("TextLabel", {
    Size = UDim2.new(1, -150, 0, 14), Position = UDim2.fromOffset(30, 20), BackgroundTransparency = 1,
    Text = "Siap", TextColor3 = C.sub, Font = Enum.Font.Gotham, TextSize = 10,
    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
}, header)

local function headBtn(txt: string, x: number, bg: Color3?)
    local b = make("TextButton", {
        Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, x, 0, 7), BackgroundColor3 = bg or C.panel2,
        Text = txt, TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true,
    }, header)
    round(b, 6)
    return b
end
local miniBtn = headBtn("▶", -88, C.green)
local minBtn = headBtn("–", -58)
local closeBtn = headBtn("✕", -30)

-- ---------- content ----------
local content = make("Frame", {Size = UDim2.new(1, 0, 1, -38), Position = UDim2.fromOffset(0, 38), BackgroundTransparency = 1}, main)

local tabbar = make("Frame", {Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 6), BackgroundColor3 = C.panel, BorderSizePixel = 0}, content)
round(tabbar, 8)
local pageHolder = make("Frame", {Size = UDim2.new(1, 0, 1, -96), Position = UDim2.fromOffset(0, 38), BackgroundTransparency = 1}, content)

local pages: {[string]: GuiObject} = {}
local tabBtns: {[string]: TextButton} = {}
local currentTab = "main"
local function showTab(name: string)
    currentTab = name
    for k, p in pairs(pages) do p.Visible = (k == name) end
    for k, b in pairs(tabBtns) do
        b.BackgroundColor3 = (k == name) and C.accent or C.panel
        b.TextColor3 = (k == name) and Color3.fromRGB(255, 255, 255) or C.sub
    end
end

local function newPage(name: string, label: string, idx: number, scroll: boolean): any
    local b = make("TextButton", {
        Size = UDim2.new(0.25, -4, 1, -6), Position = UDim2.new((idx - 1) * 0.25, 2, 0, 3),
        BackgroundColor3 = C.panel, Text = label, TextColor3 = C.sub, Font = Enum.Font.GothamBold,
        TextSize = 11, AutoButtonColor = false,
    }, tabbar)
    round(b, 6)
    tabBtns[name] = b
    b.MouseButton1Click:Connect(function() showTab(name) end)

    local p: any
    if scroll then
        p = make("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
            ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
        }, pageHolder)
        make("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, p)
        make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, p)
    else
        p = make("Frame", {Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false}, pageHolder)
    end
    pages[name] = p
    return p
end

local pMain = newPage("main", "Utama", 1, true)
local pBlocks = newPage("blocks", "Blok", 2, true)
local pSet = newPage("set", "Atur", 3, true)
local pLog = newPage("log", "Log", 4, false)

-- ---------- komponen ----------
local function card(parent: Instance, h: number): any
    local f = make("Frame", {Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.panel, BorderSizePixel = 0}, parent)
    round(f, 8)
    return f
end

local function label(parent: Instance, text: string, x: number, y: number, w: any, h: number, size: number, color: Color3, font: Enum.Font?): any
    return make("TextLabel", {
        Size = w, Position = UDim2.fromOffset(x, y), BackgroundTransparency = 1, Text = text,
        TextColor3 = color, Font = font or Enum.Font.GothamMedium, TextSize = size,
        TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd,
    }, parent)
end

local function button(parent: Instance, text: string, bg: Color3, h: number, cb: () -> ()): any
    local b = make("TextButton", {
        Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = bg, Text = text, TextColor3 = Color3.fromRGB(255, 255, 255),
        Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true,
    }, parent)
    round(b, 8)
    b.MouseButton1Click:Connect(cb)
    return b
end

local function toggleRow(parent: Instance, title: string, sub: string?, get: () -> boolean, set: (boolean) -> ()): any
    local row = card(parent, sub and 42 or 32)
    label(row, title, 10, sub and 5 or 8, UDim2.new(1, -62, 0, 16), 16, 12, C.text)
    local s: any = nil
    if sub then s = label(row, sub, 10, 23, UDim2.new(1, -62, 0, 13), 13, 10, C.sub, Enum.Font.Gotham) end
    local track = make("TextButton", {
        Size = UDim2.fromOffset(38, 20), Position = UDim2.new(1, -48, 0.5, -10), BackgroundColor3 = C.panel2,
        Text = "", AutoButtonColor = false,
    }, row)
    round(track, 10)
    local knob = make("Frame", {Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.text, BorderSizePixel = 0}, track)
    round(knob, 7)
    local function refresh()
        local on = get()
        TweenService:Create(track, TweenInfo.new(0.12), {BackgroundColor3 = on and C.accent or C.panel2}):Play()
        TweenService:Create(knob, TweenInfo.new(0.12), {Position = on and UDim2.fromOffset(21, 3) or UDim2.fromOffset(3, 3)}):Play()
    end
    track.MouseButton1Click:Connect(function() set(not get()); refresh() end)
    table.insert(refreshers, refresh)
    refresh()
    return {refresh = refresh, setSub = function(t: string) if s then s.Text = t end end}
end

local function segmented(parent: Instance, title: string, options: {string}, get: () -> number, set: (number) -> ())
    local c = card(parent, 54)
    label(c, title, 10, 5, UDim2.new(1, -20, 0, 16), 16, 12, C.text)
    local holder = make("Frame", {Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 24), BackgroundTransparency = 1}, c)
    make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, holder)
    local btns = {}
    local n = #options
    local function refresh()
        for i, b in ipairs(btns) do
            local sel = (get() == i)
            b.BackgroundColor3 = sel and C.accent or C.panel2
            b.TextColor3 = sel and Color3.fromRGB(255, 255, 255) or C.sub
        end
    end
    for i, opt in ipairs(options) do
        local b = make("TextButton", {
            Size = UDim2.new(1 / n, -math.ceil(4 * (n - 1) / n), 1, 0), BackgroundColor3 = C.panel2,
            Text = opt, TextColor3 = C.sub, Font = Enum.Font.GothamMedium, TextSize = 11, AutoButtonColor = false,
        }, holder)
        round(b, 6)
        btns[i] = b
        b.MouseButton1Click:Connect(function() set(i); refresh() end)
    end
    table.insert(refreshers, refresh)
    refresh()
end

local function slider(parent: Instance, title: string, min: number, max: number, get: () -> number, set: (number) -> (), fmt: ((number) -> string)?, onRelease: (() -> ())?)
    local c = card(parent, 50)
    label(c, title, 10, 5, UDim2.new(0.6, 0, 0, 16), 16, 12, C.text)
    local val = make("TextLabel", {
        Size = UDim2.new(0.4, -10, 0, 16), Position = UDim2.new(0.6, 0, 0, 5), BackgroundTransparency = 1, Text = "",
        TextColor3 = C.accent, Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
    }, c)
    local track = make("Frame", {Size = UDim2.new(1, -28, 0, 6), Position = UDim2.fromOffset(14, 34), BackgroundColor3 = C.panel2, BorderSizePixel = 0}, c)
    round(track, 3)
    local fill = make("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.accent, BorderSizePixel = 0}, track)
    round(fill, 3)
    local knob = make("Frame", {
        Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0),
        BackgroundColor3 = C.text, BorderSizePixel = 0, ZIndex = 2,
    }, track)
    round(knob, 7)
    local hit = make("TextButton", {Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0.5, -13), BackgroundTransparency = 1, Text = ""}, track)

    local function refresh()
        local v = get()
        local a = math.clamp((v - min) / (max - min), 0, 1)
        fill.BackgroundColor3 = C.accent
        val.TextColor3 = C.accent
        fill.Size = UDim2.new(a, 0, 1, 0)
        knob.Position = UDim2.new(a, 0, 0.5, 0)
        val.Text = fmt and fmt(v) or tostring(v)
    end
    local dragging = false
    local function setFromX(x: number)
        local a = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        set(math.floor(min + a * (max - min) + 0.5))
        refresh()
    end
    hit.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(i.Position.X)
        end
    end)
    bind(UIS.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            setFromX(i.Position.X)
        end
    end)
    bind(UIS.InputEnded, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
            dragging = false
            if onRelease then onRelease() end
        end
    end)
    table.insert(refreshers, refresh)
    refresh()
end

-- ---------- drag helper ----------
local function dragify(handle: GuiObject, onStart: () -> any, onMove: (Vector3, any) -> ())
    local active, startPos, state = false, Vector3.zero, nil :: any
    handle.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            active, startPos, state = true, i.Position, onStart()
        end
    end)
    bind(UIS.InputChanged, function(i)
        if active and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            onMove(i.Position - startPos, state)
        end
    end)
    bind(UIS.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            active = false
        end
    end)
end

local function clampWin()
    local vp = gui.AbsoluteSize
    if vp.X <= 0 or vp.Y <= 0 then return end
    local w = main.AbsoluteSize.X
    local x = math.clamp(main.Position.X.Offset, -w + 80, vp.X - 80)
    local y = math.clamp(main.Position.Y.Offset, 0, vp.Y - 40)
    main.Position = UDim2.fromOffset(x, y)
end

dragify(header, function() return main.Position end, function(d, startPos)
    main.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
    clampWin()
end)

-- ---------- bottom bar (MULAI / JEDA) + resize grip ----------
local bar = make("Frame", {Size = UDim2.new(1, -20, 0, 38), Position = UDim2.new(0, 10, 1, -52), BackgroundTransparency = 1}, content)
local startBtn = make("TextButton", {
    Size = UDim2.new(0.62, -3, 1, 0), BackgroundColor3 = C.green, Text = "▶  MULAI", TextColor3 = Color3.fromRGB(255, 255, 255),
    Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = true,
}, bar)
round(startBtn, 10)
local pauseBtn = make("TextButton", {
    Size = UDim2.new(0.38, -3, 1, 0), Position = UDim2.new(0.62, 3, 0, 0), BackgroundColor3 = C.panel2, Text = "JEDA",
    TextColor3 = C.sub, Font = Enum.Font.GothamBold, TextSize = 12, AutoButtonColor = true,
}, bar)
round(pauseBtn, 10)

local grip = make("TextButton", {
    Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -17, 1, -17), BackgroundTransparency = 1,
    Text = "◢", TextColor3 = C.sub, Font = Enum.Font.GothamBold, TextSize = 12, ZIndex = 5,
}, content)
dragify(grip, function() return {w = winW, h = winH} end, function(d, s)
    local sc = uiScale.Scale
    local vp = gui.AbsoluteSize
    local maxW = math.max(250, math.min(560, vp.X / sc - 20))
    local maxH = math.max(280, math.min(640, vp.Y / sc - 20))
    winW = math.clamp(s.w + d.X / sc, 250, maxW)
    winH = math.clamp(s.h + d.Y / sc, 280, maxH)
    main.Size = UDim2.fromOffset(winW, winH)
end)

-- ---------- minimize ----------
local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        content.Visible = false
        TweenService:Create(main, TweenInfo.new(0.18), {Size = UDim2.fromOffset(winW, 38)}):Play()
    else
        TweenService:Create(main, TweenInfo.new(0.18), {Size = UDim2.fromOffset(winW, winH)}):Play()
        task.delay(0.12, function() if not minimized then content.Visible = true end end)
    end
    minBtn.Text = minimized and "+" or "–"
end)

-- =========================================================================
-- Tab UTAMA
-- =========================================================================
local statusCard = card(pMain, 52)
local dot = make("Frame", {Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(10, 11), BackgroundColor3 = C.sub, BorderSizePixel = 0}, statusCard)
round(dot, 5)
local statusLbl = label(statusCard, "Siap", 26, 6, UDim2.new(1, -36, 0, 18), 18, 12, C.text)
local infoLbl = label(statusCard, "Baris 0/∞  •  00:00", 10, 29, UDim2.new(1, -20, 0, 16), 16, 11, C.sub, Enum.Font.Gotham)

local progCard = card(pMain, 38)
label(progCard, "Progres", 10, 4, UDim2.new(0.5, 0, 0, 14), 14, 11, C.sub, Enum.Font.Gotham)
local progPct = make("TextLabel", {
    Size = UDim2.new(0.5, -10, 0, 14), Position = UDim2.new(0.5, 0, 0, 4), BackgroundTransparency = 1, Text = "0%",
    TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right,
}, progCard)
local progTrack = make("Frame", {Size = UDim2.new(1, -20, 0, 8), Position = UDim2.fromOffset(10, 22), BackgroundColor3 = C.panel2, BorderSizePixel = 0}, progCard)
round(progTrack, 4)
local progFill = make("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = C.accent, BorderSizePixel = 0}, progTrack)
round(progFill, 4)

local statCard = card(pMain, 100)
make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 8)}, statCard)
make("UIGridLayout", {CellSize = UDim2.new(0.5, -4, 0, 20), CellPadding = UDim2.fromOffset(4, 2), SortOrder = Enum.SortOrder.LayoutOrder}, statCard)
local cells: {[string]: any} = {}
for i, name in ipairs({"total", "rate", "dirt", "rock", "lava", "bg", "other", "rows"}) do
    cells[name] = make("TextLabel", {
        BackgroundTransparency = 1, Text = "", RichText = true, TextColor3 = C.text, Font = Enum.Font.Gotham,
        TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = i,
    }, statCard)
end

local function rowsText(): string
    return CFG.ROWS == 0 and "∞" or tostring(CFG.ROWS)
end

segmented(pMain, "Arah baris pertama", {"◀  Kiri", "Kanan  ▶"},
    function() return CFG.DIRECTION > 0 and 2 or 1 end,
    function(i) if running then return end CFG.DIRECTION = (i == 2) and 1 or -1 end)

slider(pMain, "Jumlah baris", 0, 60,
    function() return CFG.ROWS end,
    function(v) if running then return end CFG.ROWS = v end,
    function(v) return v == 0 and "∞ (sampai dasar)" or tostring(v) end)

segmented(pMain, "Mode", {"Clear", "Dirt Farm", "Dirt Farm Atas"},
    function() return CFG.MODE end,
    function(i) if running then return end CFG.MODE = i; CFG.ROW_STEP = (i == 2) and 2 or 1 end)

make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 78), BackgroundTransparency = 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
    Text = "Clear = bersihkan semua baris. Dirt Farm = baris selang-seling + Wooden Platform di tile ke-2 tiap ujung. Dirt Farm Atas = berdiri di dalam farm; script menanam dirt seed di koridor atas baris dirt teratas, memanen, memasang dirt (jeda 1 tile) + platform, lalu naik lantai sampai y=1. RightShift = sembunyi/tampil UI.",
    TextColor3 = C.sub, Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
}, pMain)

-- =========================================================================
-- Tab BLOK
-- =========================================================================
local function idsText(group: string): string
    local t = {}
    for id, g in pairs(ID_GROUP) do
        if g == group then table.insert(t, id) end
    end
    table.sort(t)
    return #t > 0 and ("ID " .. table.concat(t, ", ")) or "ID belum ketemu"
end

local blockToggles: {[string]: any} = {}
local function addBlockToggle(k: string, title: string, subFn: () -> string, onChange: ((boolean) -> ())?)
    local t = toggleRow(pBlocks, title, subFn(),
        function() return CFG.BREAK[k] end,
        function(v) CFG.BREAK[k] = v; if onChange then onChange(v) end end)
    blockToggles[k] = {t = t, subFn = subFn}
end
local function refreshBlockSubs()
    for _, b in pairs(blockToggles) do b.t.setSub(b.subFn()) end
end

addBlockToggle("dirt", "Dirt", function() return idsText("dirt") end)
addBlockToggle("rock", "Rock", function() return idsText("rock") end)
addBlockToggle("lava", "Lava", function() return idsText("lava") end)
addBlockToggle("bg", "Cave Background", function() return "layer belakang (gua)" end)
addBlockToggle("other", "Blok lain  (hati-hati)", function() return "semua blok kecuali bedrock, door, lock, dll" end)

local idCard = card(pBlocks, 62)
label(idCard, "ID tambahan (pisah koma)", 10, 5, UDim2.new(1, -20, 0, 16), 16, 12, C.text)
local idBox = make("TextBox", {
    Size = UDim2.new(1, -96, 0, 24), Position = UDim2.fromOffset(10, 28), BackgroundColor3 = C.panel2, Text = "",
    PlaceholderText = "contoh: 10, 11", PlaceholderColor3 = C.sub, TextColor3 = C.text, Font = Enum.Font.Gotham,
    TextSize = 12, ClearTextOnFocus = false,
}, idCard)
round(idBox, 6)
local idAdd = make("TextButton", {
    Size = UDim2.fromOffset(76, 24), Position = UDim2.new(1, -86, 0, 28), BackgroundColor3 = C.accent, Text = "Tambah",
    TextColor3 = Color3.fromRGB(255, 255, 255), Font = Enum.Font.GothamBold, TextSize = 11,
}, idCard)
round(idAdd, 6)

local platCard = card(pBlocks, 62)
label(platCard, "Wooden Platform (Dirt Farm)  ·  0 = otomatis", 10, 5, UDim2.new(1, -20, 0, 16), 16, 12, C.text)
local platBox = make("TextBox", {
    Size = UDim2.new(1, -96, 0, 24), Position = UDim2.fromOffset(10, 28), BackgroundColor3 = C.panel2,
    Text = CFG.PLATFORM_ID > 0 and tostring(CFG.PLATFORM_ID) or "",
    PlaceholderText = "kosong = cari otomatis dari nama", PlaceholderColor3 = C.sub, TextColor3 = C.text, Font = Enum.Font.Gotham,
    TextSize = 12, ClearTextOnFocus = false,
}, platCard)
round(platBox, 6)
local platSet = make("TextButton", {
    Size = UDim2.fromOffset(76, 24), Position = UDim2.new(1, -86, 0, 28), BackgroundColor3 = C.accent, Text = "Atur",
    TextColor3 = Color3.fromRGB(255, 255, 255), Font = Enum.Font.GothamBold, TextSize = 11,
}, platCard)
round(platSet, 6)

-- =========================================================================
-- Tab ATUR
-- =========================================================================
segmented(pSet, "Kecepatan", {"Pelan", "Normal", "Cepat (risiko)"},
    function() return CFG.SPEED end,
    function(i) CFG.SPEED = i end)

toggleRow(pSet, "Istirahat acak", "jeda singkat tiap beberapa tile", function() return CFG.REST end, function(v) CFG.REST = v end)
toggleRow(pSet, "Stop kalau ada staff", "cek tiap 1,5 detik", function() return CFG.STOP_ON_STAFF end, function(v) CFG.STOP_ON_STAFF = v end)
toggleRow(pSet, "Stop kalau ada pemain lain", "berhenti kalau world tidak sepi", function() return CFG.STOP_ON_PLAYER end, function(v) CFG.STOP_ON_PLAYER = v end)
toggleRow(pSet, "Lava guard", "pijakan lava: break lalu taruh dirt", function() return CFG.LAVA_GUARD end, function(v) CFG.LAVA_GUARD = v end)
toggleRow(pSet, "Ring of Range", "Dirt Farm Atas: jangkauan luas (baca punchRange game)", function() return CFG.RING end, function(v) CFG.RING = v end)

slider(pSet, "Skala UI", 70, 140,
    function() return math.floor(CFG.UI_SCALE * 100 + 0.5) end,
    function(v) CFG.UI_SCALE = v / 100 end,
    function(v) return v .. "%" end,
    function() uiScale.Scale = CFG.UI_SCALE; clampWin() end)

local accCard = card(pSet, 56)
label(accCard, "Warna tema", 10, 5, UDim2.new(1, -20, 0, 16), 16, 12, C.text)
local swHolder = make("Frame", {Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 24), BackgroundTransparency = 1}, accCard)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, swHolder)
for i, a in ipairs(ACCENTS) do
    local sw = make("TextButton", {Size = UDim2.fromOffset(26, 26), BackgroundColor3 = a[2], Text = "", AutoButtonColor = true}, swHolder)
    round(sw, 13)
    sw.MouseButton1Click:Connect(function() CFG.ACCENT = i; applyAccent() end)
end

local cfgRow = make("Frame", {Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1}, pSet)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, cfgRow)
local function smallBtn(txt: string, cb: () -> ())
    local b = make("TextButton", {
        Size = UDim2.new(1 / 3, -3, 1, 0), BackgroundColor3 = C.panel2, Text = txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = true,
    }, cfgRow)
    round(b, 8)
    b.MouseButton1Click:Connect(cb)
end

-- =========================================================================
-- Tab LOG
-- =========================================================================
local logLines: {string} = {}
local logTop = make("Frame", {Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 4), BackgroundTransparency = 1}, pLog)
make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, logTop)
local function logBtn(txt: string, cb: () -> ())
    local b = make("TextButton", {
        Size = UDim2.new(1 / 3, -3, 1, 0), BackgroundColor3 = C.panel2, Text = txt, TextColor3 = C.text,
        Font = Enum.Font.GothamBold, TextSize = 11, AutoButtonColor = true,
    }, logTop)
    round(b, 8)
    b.MouseButton1Click:Connect(cb)
end
logList = make("ScrollingFrame", {
    Size = UDim2.new(1, -20, 1, -38), Position = UDim2.fromOffset(10, 34), BackgroundColor3 = C.panel, BorderSizePixel = 0,
    ScrollBarThickness = 3, ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, pLog)
round(logList, 8)
make("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder}, logList)
make("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6)}, logList)

local function log(msg: string, color: Color3?)
    elevate()
    local line = os.date("%H:%M:%S") .. "  " .. msg
    table.insert(logLines, line)
    if #logLines > 200 then table.remove(logLines, 1) end
    if not logList or not logList.Parent then return end
    make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Text = line,
        TextColor3 = color or C.text, Font = Enum.Font.Code, TextSize = 11, TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
    }, logList)
    local kids = {}
    for _, ch in ipairs(logList:GetChildren()) do
        if ch:IsA("TextLabel") then table.insert(kids, ch) end
    end
    if #kids > 120 then kids[1]:Destroy() end
    task.defer(function()
        if logList and logList.Parent then logList.CanvasPosition = Vector2.new(0, 1e6) end
    end)
end

logBtn("Salin log", function()
    local ok = pcall(function() (setclipboard :: any)(table.concat(logLines, "\n")) end)
    log(ok and "Log disalin ke clipboard" or "setclipboard tidak tersedia di executor ini", ok and C.green or C.red)
end)
logBtn("Hapus log", function()
    table.clear(logLines)
    for _, ch in ipairs(logList:GetChildren()) do
        if ch:IsA("TextLabel") then ch:Destroy() end
    end
end)
logBtn("Diagnosa", function() if runDiag then task.spawn(runDiag) end end)

-- =========================================================================
-- Status helper + tombol start
-- =========================================================================
local curStatus = "Siap"
local function setStatus(text: string, color: Color3?)
    elevate()
    curStatus = text
    statusLbl.Text = text
    dot.BackgroundColor3 = color or C.sub
    hdot.BackgroundColor3 = color or C.sub
end

local function setRunUI()
    if running then
        startBtn.Text = "■  STOP"
        startBtn.BackgroundColor3 = C.red
        miniBtn.Text = "■"
        miniBtn.BackgroundColor3 = C.red
        pauseBtn.Text = paused and "LANJUT" or "JEDA"
        pauseBtn.BackgroundColor3 = paused and C.amber or C.panel2
        pauseBtn.TextColor3 = paused and Color3.fromRGB(255, 255, 255) or C.text
    else
        startBtn.Text = "▶  MULAI"
        startBtn.BackgroundColor3 = C.green
        miniBtn.Text = "▶"
        miniBtn.BackgroundColor3 = C.green
        pauseBtn.Text = "JEDA"
        pauseBtn.BackgroundColor3 = C.panel2
        pauseBtn.TextColor3 = C.sub
    end
end


pauseBtn.MouseButton1Click:Connect(function() togglePause() end)

applyAccent = function()
    C.accent = ACCENTS[CFG.ACCENT][2]
    mainStroke.Color = C.accent
    progFill.BackgroundColor3 = C.accent
    idAdd.BackgroundColor3 = C.accent
    logList.ScrollBarImageColor3 = C.accent
    for _, p in pairs(pages) do
        if p:IsA("ScrollingFrame") then p.ScrollBarImageColor3 = C.accent end
    end
    refreshAll()
    showTab(currentTab)
end

smallBtn("Simpan", function()
    log(saveCfg() and "Config disimpan (" .. CFG_FILE .. ")" or "Gagal simpan: writefile tidak tersedia", C.sub)
end)
smallBtn("Muat", function()
    if loadCfg() then
        main.Size = UDim2.fromOffset(winW, winH)
        uiScale.Scale = CFG.UI_SCALE
        clampWin()
        applyAccent()
        refreshBlockSubs()
        log("Config dimuat", C.sub)
    else
        log("Tidak ada config tersimpan", C.amber)
    end
end)
smallBtn("Reset UI", function()
    CFG.UI_SCALE, winW, winH = 1, 300, 360
    uiScale.Scale = 1
    if not minimized then main.Size = UDim2.fromOffset(winW, winH) end
    main.Position = UDim2.fromOffset(24, 90)
    refreshAll()
    log("Ukuran & posisi UI direset", C.sub)
end)

showTab("main")

-- =========================================================================
-- Cari World, hit, backpack
-- =========================================================================
local World: any, hitFn: any, backpack: any
local App: any, Net: any, ItemDB: any = nil, nil, nil
local rq = require :: any
local islc = (islclosure :: any)

-- pembaca upvalue anti-error (C-closure / islclosure hilang), sama seperti PnB
local function safeGetUpvalue(fn: any, index: number): any
    if typeof(fn) ~= "function" then return nil end
    if islc and not islc(fn) then return nil end
    local ok, val = pcall(debug.getupvalue, fn, index)
    if ok then return val end
    return nil
end

local function safeGetUpvalues(fn: any): {[any]: any}
    if typeof(fn) ~= "function" then return {} end
    if islc and not islc(fn) then return {} end
    local ok, val = pcall(debug.getupvalues, fn)
    if ok and type(val) == "table" then return val end
    return {}
end

local function nupsOf(fn: any): number
    local ok, info = pcall(debug.getinfo, fn)
    return (ok and info and info.nups) or 0
end

local function hasKeys(t: any): boolean
    return type(t) == "table" and rawget(t, "fg") and rawget(t, "bg") and rawget(t, "goTo") and true or false
end

-- World: getgc(true) -> RenderStepped -> WorldRemotes
local function findWorld(): any
    if getgc then
        local ok, gcList = pcall(getgc, true)
        if ok and type(gcList) == "table" then
            for _, v in ipairs(gcList) do
                if type(v) == "table" and rawget(v, "fg") and rawget(v, "bg") and rawget(v, "goTo") and rawget(v, "touchBlocks") then
                    return v
                end
            end
        end
    end
    if getconns then
        local ok, rConns = pcall(getconns, RunService.RenderStepped)
        if ok and type(rConns) == "table" then
            for _, c in ipairs(rConns) do
                local fn = c.Function
                if fn and typeof(fn) == "function" and (islc == nil or islc(fn)) then
                    for i = 1, nupsOf(fn) do
                        local up = safeGetUpvalue(fn, i)
                        if hasKeys(up) then return up end
                        if typeof(up) == "function" and (islc == nil or islc(up)) then
                            for j = 1, nupsOf(up) do
                                local inUp = safeGetUpvalue(up, j)
                                if hasKeys(inUp) then return inUp end
                            end
                        end
                    end
                end
            end
        end
    end
    local WR = ReplicatedStorage:FindFirstChild("WorldRemotes") :: any
    if WR and getconns then
        for _, child in ipairs(WR:GetChildren()) do
            if child:IsA("RemoteEvent") then
                local ok, conns2 = pcall(getconns, child.OnClientEvent)
                if ok and type(conns2) == "table" then
                    for _, c in ipairs(conns2) do
                        local fn = c.Function
                        if fn and typeof(fn) == "function" and (islc == nil or islc(fn)) then
                            for i = 1, nupsOf(fn) do
                                local up = safeGetUpvalue(fn, i)
                                if hasKeys(up) then return up end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

-- App context: upvalue 1 dari method World (goTo, backpackNow, takeDrop, dll).
-- Isinya: .inv (tas), .Items (ItemDB), .px/.py (posisi live), .world
local function looksApp(u: any): boolean
    if type(u) ~= "table" then return false end
    local ok, r = pcall(function() return u.inv or u.Items or u.world end)
    return ok and r ~= nil and r ~= false
end

local APP_PROBES = {"backpackNow", "takeDrop", "drawWeather", "spliceSeed", "displayPut", "displayHere",
    "useDoor", "providerStage", "dropArrived", "touchBlocks", "hit", "place", "goTo"}

local function resolveApp(): any
    if App and looksApp(App) then return App end
    if World then
        for _, nm in ipairs(APP_PROBES) do
            local okF, fn = pcall(function() return World[nm] end)
            if okF and type(fn) == "function" and (islc == nil or islc(fn)) then
                for i = 1, 10 do
                    local u = safeGetUpvalue(fn, i)
                    if looksApp(u) then App = u return App end
                end
            end
        end
    end
    if getgc then
        local ok, objs = pcall(getgc, true)
        if ok and type(objs) == "table" then
            for _, v in ipairs(objs) do
                if type(v) == "table" and rawget(v, "px") and rawget(v, "py") and rawget(v, "inv") and rawget(v, "world") then
                    App = v
                    return App
                end
            end
        end
    end
    return nil
end

-- hit(): World.hit -> App.hit -> World.ride -> getgc(false) (nups >= 20) -> RenderStepped
local function isMainState(t: any): boolean
    if type(t) ~= "table" then return false end
    if rawget(t, "exitWorld") ~= nil and rawget(t, "playerView") ~= nil then return true end
    if rawget(t, "fg") ~= nil and rawget(t, "bg") ~= nil then return true end
    if rawget(t, "px") ~= nil and rawget(t, "py") ~= nil and rawget(t, "drops") ~= nil then return true end
    return false
end

local function findHit()
    if World then
        local h = rawget(World, "hit")
        if type(h) == "function" then hitFn = h return end
        local app = resolveApp()
        if app then
            local okA, ah = pcall(function() return app.hit end)
            if okA and type(ah) == "function" then hitFn = ah return end
        end
        local okR, ride = pcall(function() return World.ride end)
        if okR and type(ride) == "function" then
            for i = 1, nupsOf(ride) do
                local u = safeGetUpvalue(ride, i)
                if typeof(u) == "function" then
                    local okN, nm = pcall(function() return debug.getinfo(u).name end)
                    if okN and nm == "hit" then hitFn = u return end
                elseif type(u) == "table" then
                    local h2 = rawget(u, "hit")
                    if type(h2) == "function" then hitFn = h2 return end
                end
            end
        end
    end
    if getgc then
        local ok, funcs = pcall(getgc, false)
        if ok and type(funcs) == "table" then
            for _, fn in ipairs(funcs) do
                if typeof(fn) == "function" and (islc == nil or islc(fn)) then
                    local okI, info = pcall(debug.getinfo, fn)
                    if okI and info and info.name == "hit" then
                        if (info.nups or 0) >= 20 then hitFn = fn return end
                        for _, up in pairs(safeGetUpvalues(fn)) do
                            if isMainState(up) then
                                hitFn = fn
                                if not World and type(up) == "table" and rawget(up, "fg") then World = up end
                                return
                            end
                        end
                    end
                end
            end
        end
    end
    if getconns then
        local ok, rConns = pcall(getconns, RunService.RenderStepped)
        if ok and type(rConns) == "table" then
            for _, c in ipairs(rConns) do
                local f = c.Function
                if f and typeof(f) == "function" and (islc == nil or islc(f)) then
                    local isMain = false
                    for i = 1, nupsOf(f) do
                        if isMainState(safeGetUpvalue(f, i)) then isMain = true break end
                    end
                    if isMain then
                        for i = 1, nupsOf(f) do
                            local up = safeGetUpvalue(f, i)
                            if typeof(up) == "function" then
                                for j = 1, nupsOf(up) do
                                    local inUp = safeGetUpvalue(up, j)
                                    if typeof(inUp) == "function" then
                                        local okN, nm = pcall(function() return debug.getinfo(inUp).name end)
                                        if okN and nm == "hit" then hitFn = inUp return end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- Net (cadangan kalau hit tidak ketemu: Net.act.send)
local function findNet()
    if Net and type(rawget(Net, "act")) == "table" then return end
    if getgc then
        local ok, list = pcall(getgc, true)
        if ok and type(list) == "table" then
            for _, v in ipairs(list) do
                if type(v) == "table" and rawget(v, "treeChanged") and rawget(v, "tileChanged") and rawget(v, "drop") then
                    Net = v
                    return
                end
            end
        end
    end
    local sf = ReplicatedStorage:FindFirstChild("Shared")
    local mod = sf and sf:FindFirstChild("Net")
    if mod then pcall(function() Net = rq(mod) end) end
end

local function isBackpack(u: any): boolean
    return type(u) == "table" and type(rawget(u, "slots")) == "table" and type(rawget(u, "capacity")) == "number"
end

-- backpack: App.inv -> World.backpackNow upvalue 1 -> goTo -> hit upvalue -> World.inv -> getgc
local function findBackpack()
    local app = resolveApp()
    if app then
        local okI, inv = pcall(function() return app.inv end)
        if okI and type(inv) == "table" and type(inv.slots) == "table" then backpack = inv return end
    end
    if World and World.backpackNow then
        local bp = safeGetUpvalue(World.backpackNow, 1)
        if type(bp) == "table" and type(rawget(bp, "slots")) == "table" then backpack = bp return end
    end
    if World and World.goTo then
        local gc = safeGetUpvalue(World.goTo, 1)
        if type(gc) == "table" and type(gc.inv) == "table" and type(gc.inv.slots) == "table" then backpack = gc.inv return end
    end
    if hitFn then
        for _, up in pairs(safeGetUpvalues(hitFn)) do
            if isBackpack(up) then backpack = up return end
        end
    end
    if World and type(rawget(World, "inv")) == "table" and type(rawget(World.inv, "slots")) == "table" then
        backpack = World.inv
        return
    end
    if getgc then
        local ok, list = pcall(getgc, true)
        if ok and type(list) == "table" then
            for _, v in ipairs(list) do
                if isBackpack(v) and (rawget(v, "selected") ~= nil or v.select ~= nil) then
                    backpack = v
                    return
                end
            end
        end
    end
end

-- ItemDB: App.Items -> Shared.ItemDB -> hit upvalue -> getgc
local function isDB(u: any): boolean
    if type(u) ~= "table" then return false end
    local d = rawget(u, 2)
    return type(d) == "table" and rawget(d, "name") == "Dirt"
end

local function findItemDB()
    if isDB(ItemDB) then return end
    local app = resolveApp()
    if app then
        local okI, it = pcall(function() return app.Items end)
        if okI and isDB(it) then ItemDB = it return end
    end
    local sf = ReplicatedStorage:FindFirstChild("Shared")
    local mod = sf and sf:FindFirstChild("ItemDB")
    if mod then
        local okR, t = pcall(function() return rq(mod) end)
        if okR and isDB(t) then ItemDB = t return end
    end
    if hitFn then
        for _, up in pairs(safeGetUpvalues(hitFn)) do
            if isDB(up) then ItemDB = up return end
        end
    end
    if getgc then
        local ok, list = pcall(getgc, true)
        if ok and type(list) == "table" then
            for _, v in ipairs(list) do
                if isDB(v) then ItemDB = v return end
            end
        end
    end
end

local function cleanName(n: any): string
    return string.lower((string.gsub(tostring(n or ""), "`(%S)", "")))
end

local GROUP_WORDS = {dirt = "dirt", rock = "rock", lava = "lava"}
local function buildBreakIds()
    if not isDB(ItemDB) then findItemDB() end
    if not ItemDB then return end
    for id, item in pairs(ItemDB) do
        if type(id) == "number" and type(item) == "table" and item.name and not item.background then
            local nm = cleanName(item.name)
            ID_NAME[id] = nm
            if GROUP_WORDS[nm] then ID_GROUP[id] = GROUP_WORDS[nm] end
        end
    end
end

-- isi yang belum ketemu; return daftar yang masih hilang
local errSeen: {[string]: boolean} = {}
local warnedBackpack = false
local function resolve(): {string}
    elevate()
    local function try(name: string, f: () -> ())
        local ok, err = pcall(f)
        if not ok then
            local k = name .. tostring(err)
            if not errSeen[k] then
                errSeen[k] = true
                log("ERR " .. name .. ": " .. tostring(err), C.red)
            end
        end
    end
    if not World then try("findWorld", function() World = findWorld() end) end
    if World then try("resolveApp", function() resolveApp() end) end
    if not hitFn then try("findHit", findHit) end
    if not backpack then try("findBackpack", findBackpack) end
    if not hitFn and not (Net and Net.act) then try("findNet", findNet) end
    try("buildBreakIds", buildBreakIds)
    local missing = {}
    if not World then table.insert(missing, "World") end
    if not hitFn and not (Net and Net.act and Net.act.send) then table.insert(missing, "hit") end
    if World and not backpack and not warnedBackpack then
        warnedBackpack = true
        log("backpack tidak ketemu: pastikan Fist terpilih di hotbar", C.amber)
    end
    return missing
end

-- coba berulang (getgc di Delta kadang kosong di panggilan pertama)
local function resolveRetry(tries: number, onTry: ((number) -> ())?): {string}
    local missing = resolve()
    for i = 2, tries do
        if #missing == 0 then break end
        if onTry then onTry(i) end
        task.wait(1)
        missing = resolve()
    end
    return missing
end

-- boleh dibreak?
local function allowed(id: number): boolean
    if id == 0 then return true end
    local g = ID_GROUP[id]
    if g then return CFG.BREAK[g] == true end
    if EXTRA_IDS[id] then return true end
    if CFG.BREAK.other then
        local nm = ID_NAME[id]
        if not nm then return false end
        for _, bad in ipairs(BLACKLIST) do
            if string.find(nm, "%f[%a]" .. bad .. "%f[%A]") then return false end
        end
        return true
    end
    return false
end

local function tileName(id: number): string
    return ID_NAME[id] or "?"
end

-- tombol Blok: tambah ID + (log saat toggle "lain")
idAdd.MouseButton1Click:Connect(function()
    local added = {}
    for n in string.gmatch(idBox.Text, "%d+") do
        local id = tonumber(n)
        if id then
            EXTRA_IDS[id] = true
            table.insert(added, tostring(id))
        end
    end
    idBox.Text = ""
    log(#added > 0 and ("ID tambahan: " .. table.concat(added, ", ")) or "Isi ID dulu (angka)", #added > 0 and C.green or C.amber)
end)

platSet.MouseButton1Click:Connect(function()
    local n = tonumber(string.match(platBox.Text, "%d+")) or 0
    CFG.PLATFORM_ID = n
    Farm.platformId = 0
    if n > 0 then
        log("Wooden Platform: pakai ID " .. n, C.green)
    else
        local auto = Farm.resolveId()
        log(auto > 0 and ("Wooden Platform: otomatis ID " .. auto) or "Wooden Platform: belum ketemu di ItemDB, isi ID manual", auto > 0 and C.green or C.amber)
    end
end)

button(pBlocks, "Scan ulang ID item", C.panel2, 30, function()
    ItemDB = nil
    Farm.platformId = 0
    local missing = resolve()
    refreshBlockSubs()
    log("Scan: dirt=" .. idsText("dirt") .. " | rock=" .. idsText("rock") .. " | lava=" .. idsText("lava"), C.sub)
    if #missing > 0 then log("Belum ketemu: " .. table.concat(missing, ", "), C.amber) end
end)
make("TextLabel", {
    Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
    Text = "Kalau script mentok di blok tertentu, lihat nama + ID di tab Log, lalu masukkan ID-nya di kotak atas.",
    TextColor3 = C.sub, Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
}, pBlocks)

-- =========================================================================
-- Helper game
-- =========================================================================
-- posisi live: App.px/py (game baru); fallback upvalue goTo (game lama)
local function myPos(): (number, number)
    local app = resolveApp()
    if app then
        local okP, px, py = pcall(function() return app.px, app.py end)
        if okP and type(px) == "number" and type(py) == "number" then return px, py end
    end
    if World and World.goTo then
        local a = safeGetUpvalue(World.goTo, 1)
        if type(a) == "number" then
            local b = safeGetUpvalue(World.goTo, 2)
            if type(b) == "number" then return a, b end
        elseif type(a) == "table" then
            local x, y = rawget(a, "px"), rawget(a, "py")
            if type(x) == "number" and type(y) == "number" then return x, y end
        end
    end
    return 0, 0
end

local function canBreak(tx: number, ty: number): boolean
    if tx < 0 or tx >= (World.w or 100) or ty < 0 or ty >= (World.h or 60) then return false end
    if World.punchLocked then
        local ok, locked = pcall(World.punchLocked, tx, ty)
        elevate()
        if ok and locked then return false end
    end
    if World.areas and type(World.areas.canEdit) == "function" then
        local okA, canEd = pcall(World.areas.canEdit, tx, ty)
        elevate()
        if okA and canEd == false then return false end
    end
    if type(World.builderOk) == "function" then
        local okB, bOk = pcall(World.builderOk, tx, ty, true)
        elevate()
        if okB and bOk == false then return false end
    end
    elevate()
    return true
end

-- reset debounce engine supaya pukulan tidak ditolak
local function resetDebounce()
    if not World then return end
    pcall(function()
        if World.placedAt then
            if World.placedAt.fg then table.clear(World.placedAt.fg) end
            if World.placedAt.bg then table.clear(World.placedAt.bg) end
        end
        World.actAt = 0
        World.punchReady = 0
    end)
end

local hitErrSeen = false
local function safeHit(tx: number, ty: number): boolean
    elevate()
    resetDebounce()
    local cx = math.clamp(math.floor(tx), 0, 65535)
    local cy = math.clamp(math.floor(ty), 0, 65535)
    if hitFn then
        task.spawn(function()
            elevate()
            local ok, err = pcall(hitFn, cx, cy, true)
            if not ok then
                if not hitErrSeen then
                    hitErrSeen = true
                    log("hit ERROR: " .. tostring(err), C.red)
                end
                if Net and Net.act and Net.act.send then
                    pcall(function() Net.act.send({kind = 6, x = cx + 0.5, y = cy + 0.5}) end)
                end
            end
        end)
        return true
    end
    if not (Net and Net.act) then pcall(findNet) end
    if Net and Net.act and Net.act.send then
        local ok = pcall(function() Net.act.send({kind = 6, x = cx + 0.5, y = cy + 0.5}) end)
        if ok then return true end
    end
    return false
end

local function selectItem(id: number)
    if backpack and type(backpack.select) == "function" then
        pcall(function() backpack:select(id) end)
    end
    local app = resolveApp()
    if app then
        pcall(function()
            if app.inv and type(app.inv.select) == "function" and app.inv ~= backpack then app.inv:select(id) end
        end)
    end
end

local rankCache: {[Player]: number} = {}
local rankPending: {[Player]: boolean} = {}
local function staffPresent(): string?
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp then
            local r = rankCache[p]
            if r == nil and not rankPending[p] then
                rankPending[p] = true
                task.spawn(function()
                    local okR, rank = pcall(function() return p:GetRankInGroup(5796263) end)
                    rankCache[p] = (okR and rank) or 0
                end)
            end
            if (r and r >= 200)
                or (p:GetAttribute("Tag") ~= nil and tostring(p:GetAttribute("Tag")) ~= "")
                or (p:GetAttribute("Rank") ~= nil and tostring(p:GetAttribute("Rank")) ~= "")
                or p:GetAttribute("IsMod") == true then
                return p.Name
            end
        end
    end
    return nil
end

local lastGuard, guardMsg = 0, nil :: string?
local function guardCheck(): string?
    if os.clock() - lastGuard < 1.5 then return guardMsg end
    lastGuard = os.clock()
    guardMsg = nil
    if CFG.STOP_ON_STAFF then
        local s = staffPresent()
        if s then guardMsg = "Staff terdeteksi: " .. s end
    end
    if not guardMsg and CFG.STOP_ON_PLAYER then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp then guardMsg = "Ada pemain lain: " .. p.Name break end
        end
    end
    return guardMsg
end

local function layerId(layer: string, tx: number, ty: number): number
    local t = (layer == "bg") and World.bg or World.fg
    return t[ty] and t[ty][tx] or 0
end

local function spd() return SPEEDS[CFG.SPEED] end

local function gate()
    while paused and running do task.wait(0.1) end
end

-- pukul satu layer sampai kosong. maxHits membatasi percobaan.
local function breakLayer(layer: string, tx: number, ty: number, maxHits: number): boolean
    if not canBreak(tx, ty) then return false end
    elevate()
    selectItem(18) -- Fist
    local hitFails = 0
    for _ = 1, maxHits do
        gate()
        if not running then return false end
        if layerId(layer, tx, ty) == 0 then return true end
        if safeHit(tx, ty) then
            hitFails = 0
        else
            hitFails += 1
            if hitFails >= 6 then return false end
        end
        local h = spd().hit
        task.wait(rnd(h[1], h[2]))
    end
    return layerId(layer, tx, ty) == 0
end

local function stepOne(dir: number): boolean
    local sx = myPos()
    local startTile = math.floor(sx)
    local moveKey = dir > 0 and Enum.KeyCode.D or Enum.KeyCode.A
    local t0 = os.clock()
    key(moveKey, true)
    while running and os.clock() - t0 < 1.2 do
        task.wait(0.02)
        local cx = myPos()
        if math.floor(cx) ~= startTile then break end
    end
    key(moveKey, false)
    local s = spd().step
    task.wait(rnd(s[1], s[2]))
    local ex = myPos()
    return math.floor(ex) ~= startTile
end

local function feetNow(): number
    local _, cy = myPos()
    return math.floor(cy - 0.05)
end

-- tunggu sampai posisi Y stabil (selesai jatuh/lompat)
local function settle(maxSec: number)
    local last, since = feetNow(), os.clock()
    local t0 = os.clock()
    while running and os.clock() - t0 < maxSec do
        task.wait(0.06)
        local f = feetNow()
        if f ~= last then last, since = f, os.clock() end
        if os.clock() - since > 0.4 then return end
    end
end

-- rapikan posisi ke tengah tile col (jalan pendek-pendek)
local function centerOn(col: number)
    local want = col + 0.5
    local t0 = os.clock()
    local still = 0
    while running and os.clock() - t0 < 4 do
        local cx = myPos()
        local d = want - cx
        if math.abs(d) <= 0.18 then break end
        local k = d > 0 and Enum.KeyCode.D or Enum.KeyCode.A
        key(k, true)
        task.wait(math.abs(d) > 1 and 0.12 or 0.04)
        key(k, false)
        task.wait(0.06)
        local nx = myPos()
        if math.abs(nx - cx) < 0.01 then still += 1 else still = 0 end
        if still >= 3 then break end
    end
end

local function countTile(id: number)
    local g = ID_GROUP[id] or "other"
    stats[g] += 1
    stats.total += 1
end

local bgFails, ownBgWarned = 0, false

-- break cave background di tile tempat berdiri (supaya bersih total)
local function clearOwnBg()
    if not CFG.BREAK.bg then return end
    local cx, cy = myPos()
        local tx, ty = math.floor(cx), math.floor(cy - 0.05)
    if layerId("bg", tx, ty) == 0 then return end
    setStatus("Break cave BG  X=" .. tx, C.amber)
    if breakLayer("bg", tx, ty, 14) then
        stats.bg += 1
        stats.total += 1
    elseif running and not ownBgWarned then
        ownBgWarned = true
        log("BG di tile sendiri tidak pecah, dilewati", C.amber)
    end
end

-- =========================================================================
-- LAVA GUARD
-- Cek HANYA pijakan (tile di bawah kaki = y+1). Blok setinggi badan di depan TIDAK dicek.
-- Pijakan lava -> dibreak dulu -> bekasnya diisi dirt (ID 2) supaya aman diinjak.
-- Dipanggil sebelum melangkah (carveRow) dan sebelum jatuh (digDown).
-- =========================================================================
local Lava = {dirt = 2, setTile = nil :: any}

function Lava.isLava(tx: number, ty: number): boolean
    local id = layerId("fg", tx, ty)
    return id ~= 0 and ID_GROUP[id] == "lava"
end

-- setTile engine: World.setTile -> App.setTile -> World.ride upvalue -> getgc
function Lava.findSetTile()
    if Lava.setTile then return end
    if World then
        local okS, s = pcall(function() return rawget(World, "setTile") end)
        if okS and type(s) == "function" then Lava.setTile = s return end
        local app = resolveApp()
        if app then
            local okA, a = pcall(function() return app.setTile end)
            if okA and type(a) == "function" then Lava.setTile = a return end
        end
        local okR, ride = pcall(function() return World.ride end)
        if okR and type(ride) == "function" then
            for i = 1, nupsOf(ride) do
                local u = safeGetUpvalue(ride, i)
                if typeof(u) == "function" then
                    local okN, nm = pcall(function() return debug.getinfo(u).name end)
                    if okN and nm == "setTile" then Lava.setTile = u return end
                elseif type(u) == "table" then
                    local h = rawget(u, "setTile")
                    if type(h) == "function" then Lava.setTile = h return end
                end
            end
        end
    end
    if getgc then
        local ok, funcs = pcall(getgc, false)
        if ok and type(funcs) == "table" then
            for _, fn in ipairs(funcs) do
                if typeof(fn) == "function" and (islc == nil or islc(fn)) then
                    local okI, info = pcall(debug.getinfo, fn)
                    if okI and info and info.name == "setTile" then
                        for _, up in pairs(safeGetUpvalues(fn)) do
                            if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") then
                                Lava.setTile = fn
                                return
                            end
                        end
                    end
                end
            end
        end
    end
end

-- jumlah item di tas; -1 = tidak bisa dibaca (jangan dianggap habis)
function Lava.count(id: number): number
    local ok, n = pcall(function()
        local app = resolveApp()
        local inv = (app and app.inv) or backpack
        if not inv then return -1 end
        if type(inv.count) == "function" then
            local c = inv:count(id)
            if type(c) == "number" then return c end
        end
        if type(inv.slots) == "table" then
            local total = 0
            for _, s in pairs(inv.slots) do
                if type(s) == "table" and (s.id or s[1]) == id then
                    total += (s.n or s.count or s[2] or 0)
                end
            end
            return total
        end
        return -1
    end)
    return (ok and type(n) == "number") and n or -1
end

-- taruh 1 blok id di (tx,ty) lewat setTile engine (dipakai dirt Lava Guard & Wooden Platform)
function Lava.placeId(id: number, tx: number, ty: number): boolean
    elevate()
    if layerId("fg", tx, ty) ~= 0 then return layerId("fg", tx, ty) == id end
    if not canBreak(tx, ty) then return false end -- cek batas world, lock, builder
    local have = Lava.count(id)
    if have == 0 then return false end

    Lava.findSetTile()
    resetDebounce()
    selectItem(id)
    task.wait(0.05)

    local placed = false
    if Lava.setTile then
        placed = pcall(Lava.setTile, "fg", tx, ty, id, false, false)
    end
    if not placed then
        if not (Net and Net.tile) then pcall(findNet) end
        if Net and Net.tile and Net.tile.send then
            placed = pcall(function()
                Net.tile.send({layer = 1, x = tx, y = ty, id = id, flip = false})
            end)
        end
    end
    task.wait(0.08)

    -- sinkron data lokal + tas (sama seperti script Put&Break)
    pcall(function()
        if World.fg[ty] and World.fg[ty][tx] ~= id then World.fg[ty][tx] = id end
        if have > 0 and Lava.count(id) >= have then
            local app = resolveApp()
            local inv = (app and app.inv) or backpack
            if inv and type(inv.remove) == "function" then inv:remove(id, 1) end
        end
    end)
    selectItem(18) -- balik ke Fist
    return layerId("fg", tx, ty) == id
end

function Lava.placeDirt(tx: number, ty: number): boolean
    return Lava.placeId(Lava.dirt, tx, ty)
end

-- return true = pijakan aman (bukan lava / sudah diganti dirt). false = JANGAN melangkah.
function Lava.guard(col: number, footY: number): boolean
    if not CFG.LAVA_GUARD then return true end
    if not Lava.isLava(col, footY) then return true end
    local lid = layerId("fg", col, footY)
    setStatus(("Lava di pijakan X=%d Y=%d"):format(col, footY), C.red)
    log(("LAVA GUARD: pijakan X=%d Y=%d adalah lava (ID %d). Break dulu, lalu taruh dirt."):format(col, footY, lid), C.amber)

    if not breakLayer("fg", col, footY, 50) then
        if running then
            setStatus("Gagal break lava pijakan", C.red)
            log("LAVA GUARD: lava tidak pecah (lock/terlalu banyak hit). Berhenti supaya tidak mati.", C.red)
        end
        return false
    end
    countTile(lid)

    if not Lava.placeDirt(col, footY) then
        if running then
            local have = Lava.count(Lava.dirt)
            setStatus(have == 0 and "Dirt habis, berhenti" or "Gagal taruh dirt", C.red)
            log(("LAVA GUARD: gagal taruh dirt di X=%d Y=%d (dirt di tas: %s). Berhenti supaya tidak jatuh/mati."):format(
                col, footY, have >= 0 and tostring(have) or "?"), C.red)
        end
        return false
    end
    log(("LAVA GUARD: X=%d Y=%d lava -> dirt OK."):format(col, footY), C.green)
    return true
end

-- =========================================================================
-- DIRT FARM: ujung kiri & kanan baris tanah
--   tile paling ujung  = lubang kosong (jalan turun)
--   tile ke-2 dari ujung = Wooden Platform (jalan naik, sekali lompat)
-- Dipanggil di ujung tiap baris: baris tanah di ATAS dan di BAWAH baris yang baru selesai
-- sama-sama diperlakukan, jadi kedua ujung tiap baris tanah akhirnya sama-sama jadi.
-- =========================================================================
function Farm.resolveId(): number
    if CFG.PLATFORM_ID > 0 then return CFG.PLATFORM_ID end
    if Farm.platformId > 0 then return Farm.platformId end
    local exact, loose = 0, 0
    for id, nm in pairs(ID_NAME) do
        if type(id) == "number" and type(nm) == "string" then
            if nm == "wooden platform" then
                exact = id
                break
            elseif loose == 0 and string.find(nm, "wooden platform", 1, true) then
                loose = id
            end
        end
    end
    Farm.platformId = exact > 0 and exact or loose
    return Farm.platformId
end

-- shaftToo = true : break tile ujung + tile ke-2 (baris tanah di ATAS, pemain tidak jatuh)
-- shaftToo = false: hanya tile ke-2 + platform; tile ujung dibiarkan untuk digDown (baris tanah di BAWAH)
function Farm.edge(edgeX: number, dirtY: number, shaftToo: boolean, tag: string): boolean
    local W = World.w or 100
    if W < 4 then return false end
    local inner = (edgeX == 0) and 1 or (W - 2)
    local pid = Farm.pid

    -- sudah jadi (platform di tile ke-2, ujung kosong)?
    if layerId("fg", inner, dirtY) == pid and (not shaftToo or layerId("fg", edgeX, dirtY) == 0) then
        return true
    end

    -- 1) validasi tile yang mau dibreak
    local cols = shaftToo and {edgeX, inner} or {inner}
    for _, tx in ipairs(cols) do
        local id = layerId("fg", tx, dirtY)
        if id ~= 0 and (not allowed(id) or not canBreak(tx, dirtY)) then
            log(("Ujung %s: X=%d Y=%d %s (ID %d) tidak boleh dibreak -> platform dilewati"):format(tag, tx, dirtY, tileName(id), id), C.amber)
            return false
        end
    end

    -- 2) stok platform
    if Lava.count(pid) == 0 then
        if not Farm.warnedStock then
            Farm.warnedStock = true
            setStatus("Wooden Platform di tas habis", C.red)
            log("Wooden Platform di tas habis: ujung baris tidak diberi platform lagi. Isi tas lalu jalankan ulang.", C.red)
        end
        return false
    end

    -- 3) break tile ujung (fg, lalu cave bg)
    for _, tx in ipairs(cols) do
        local id = layerId("fg", tx, dirtY)
        if id ~= 0 then
            setStatus(("Break %s  X=%d (ujung %s)"):format(tileName(id), tx, tag), C.amber)
            if not breakLayer("fg", tx, dirtY, 50) then
                if running then log(("Ujung %s: gagal break X=%d Y=%d"):format(tag, tx, dirtY), C.red) end
                return false
            end
            countTile(id)
        end
        if CFG.BREAK.bg and layerId("bg", tx, dirtY) ~= 0 then
            if breakLayer("bg", tx, dirtY, 14) then
                stats.bg += 1
                stats.total += 1
            end
        end
    end

    -- 4) Wooden Platform di tile ke-2
    setStatus(("Pasang platform  X=%d Y=%d"):format(inner, dirtY), C.accent)
    if Lava.placeId(pid, inner, dirtY) then
        log(("Platform terpasang di X=%d Y=%d (ujung %s)"):format(inner, dirtY, tag), C.green)
        return true
    end
    log(("Gagal taruh platform di X=%d Y=%d (ujung %s)"):format(inner, dirtY, tag), C.red)
    return false
end

-- di akhir baris (berdiri di tile ujung world)
function Farm.atRowEnd(row: number, willDescend: boolean)
    if not Farm.enabled then return end
    local cx, cy = myPos()
    local tx, feetY = math.floor(cx), math.floor(cy - 0.05)
    local W = World.w or 100
    if tx ~= 0 and tx ~= W - 1 then return end -- bukan di ujung world
    if row > 1 then Farm.edge(tx, feetY - 1, true, "atas") end
    if running and willDescend then Farm.edge(tx, feetY + 1, false, "bawah") end
end

-- setelah turun lewat lubang ujung: bersihkan cave BG di tile lubang (berada tepat di atas kepala)
function Farm.shaftBg(edgeX: number, dirtY: number)
    if not Farm.enabled or not CFG.BREAK.bg then return end
    if layerId("fg", edgeX, dirtY) == 0 and layerId("bg", edgeX, dirtY) ~= 0 then
        if breakLayer("bg", edgeX, dirtY, 14) then
            stats.bg += 1
            stats.total += 1
        end
    end
end

-- Turun ROW_STEP tile dengan menggali lantai di bawah kaki (karakter jatuh sendiri).
-- return ok, alasan ("floor" = lantai tidak bisa digali / dasar world)
local function digDown(dir: number): (boolean, string)
    local cx, cy = myPos()
    local tx, feetY = math.floor(cx), math.floor(cy - 0.05)
    local target = feetY + CFG.ROW_STEP
    log(("digDown: pos=%.2f,%.2f feet=%d target=%d lantai id=%d"):format(cx, cy, feetY, target, layerId("fg", tx, feetY + 1)), C.sub)

    local col = tx
    local found = false
    for _ = 0, 8 do
        local fid = layerId("fg", col, feetY + 1)
        -- Dirt Farm: lantai di tile ujung boleh sudah terbuka (dipasang oleh Farm.edge) -> langsung jatuh
        if CFG.MODE == 2 and fid == 0 and col == tx and canBreak(col, feetY + 2) then
            found = true
            break
        end
        if fid ~= 0 and allowed(fid) and canBreak(col, feetY + 1) and canBreak(col, feetY + 2) then
            found = true
            break
        end
        col -= dir
        if col < 0 or col >= (World.w or 100) then break end
    end
    if not found then
        local fid = layerId("fg", tx, feetY + 1)
        setStatus("Lantai tidak bisa digali", C.amber)
        log(("Lantai di bawah X=%d: %s (ID %d). Dasar world atau blok tidak diizinkan."):format(tx, tileName(fid), fid), C.amber)
        return false, "floor"
    end

    setStatus("Gali ke bawah  X=" .. col, C.accent)
    centerOn(col)
    if not running then return false, "stop" end
    local ax, ay = myPos()
    log(("A centerOn selesai: x=%.2f y=%.2f kolom=%d"):format(ax, ay, col), C.sub)

    local stuck = 0
    for iter = 1, 8 do
        gate()
        if not running then return false, "stop" end
        local f = feetNow()
        if f >= target then break end
        local below = layerId("fg", col, f + 1)
        log(("B iter=%d feet=%d bawah=%s (id %d)"):format(iter, f, tileName(below), below), C.sub)
        -- LAVA GUARD: pijakan tempat mendarat (di bawah lantai yang mau digali)
        if not Lava.guard(col, f + 2) then return false, "fail" end
        if below ~= 0 then
            if not allowed(below) then
                setStatus("Blok menghalangi di bawah", C.amber)
                log(("Mentok: %s (ID %d) di bawah X=%d, tidak diizinkan"):format(tileName(below), below, col), C.amber)
                return false, "floor"
            end
            setStatus("Break " .. tileName(below) .. "  (lantai)", C.amber)
            local okBelow = breakLayer("fg", col, f + 1, 12)
            log(("C pukul bawah: %s, id sekarang=%d"):format(tostring(okBelow), layerId("fg", col, f + 1)), okBelow and C.sub or C.amber)
            if okBelow then
                countTile(below)
            else
                local dc = col - dir
                local did = (dc >= 0 and dc < (World.w or 100)) and layerId("fg", dc, f + 1) or -1
                log(("D diagonal X=%d id=%d"):format(dc, did), C.amber)
                if did < 0 or (did ~= 0 and not allowed(did)) then return false, "fail" end
                if did ~= 0 then
                    if not breakLayer("fg", dc, f + 1, 30) then
                        log("Diagonal gagal juga", C.red)
                        return false, "fail"
                    end
                    countTile(did)
                end
                if not stepOne(-dir) then
                    log("Gagal melangkah ke lubang diagonal", C.red)
                    return false, "fail"
                end
                col = dc
            end
        else
            stuck += 1
            if stuck >= 3 then return false, "fail" end
        end
        settle(1.2)
        log(("E setelah settle: feet=%d"):format(feetNow()), C.sub)
    end
    if feetNow() >= target then return true, "ok" end
    return false, "fail"
end

-- =========================================================================
-- Logika baris
-- =========================================================================
local function carveRow(dir: number, rowNo: number): string
    local sinceRest = 0
    local nextRest = math.random(REST_EVERY[1], REST_EVERY[2])
    while running do
        gate()
        if not running then break end
        local g = guardCheck()
        if g then
            setStatus(g, C.red)
            log(g .. " -> berhenti", C.red)
            return "stop"
        end

        local cx, cy = myPos()
        local tx, feetY = math.floor(cx), math.floor(cy - 0.05)
        local nx = tx + dir
        if nx < 0 or nx >= (World.w or 100) then return "end" end

        -- 0) LAVA GUARD: cek pijakan tile berikutnya (y+1). Blok depan setinggi badan tidak dicek.
        if not Lava.guard(nx, feetY + 1) then return "stop" end

        -- 1) foreground (dirt / rock / lava / dll)
        local fg = layerId("fg", nx, feetY)
        if fg ~= 0 then
            if not allowed(fg) then
                setStatus(tileName(fg) .. " (ID " .. fg .. ") tidak diizinkan", C.amber)
                log(("Mentok: %s (ID %d) di X=%d. Aktifkan di tab Blok atau tambah ID kalau mau dibreak."):format(tileName(fg), fg, nx), C.amber)
                return "end"
            end
            setStatus(("Break %s  X=%d"):format(tileName(fg), nx), C.amber)
            if not breakLayer("fg", nx, feetY, 50) then
                if running then
                    setStatus("Gagal break X=" .. nx .. " (lock?)", C.red)
                    log("Gagal break " .. tileName(fg) .. " di X=" .. nx .. " (kena lock / kebanyakan hit)", C.red)
                end
                return "stop"
            end
            countTile(fg)
            sinceRest += 1
        end

        -- 2) background (cave)
        if CFG.BREAK.bg and layerId("bg", nx, feetY) ~= 0 then
            setStatus("Break cave BG  X=" .. nx, C.amber)
            if breakLayer("bg", nx, feetY, 14) then
                bgFails = 0
                stats.bg += 1
                stats.total += 1
            elseif running then
                bgFails += 1
                if bgFails >= 3 then
                    CFG.BREAK.bg = false
                    refreshAll()
                    log("Cave BG tidak pecah 3x berturut-turut. BG dimatikan untuk sisa proses.", C.amber)
                end
            end
        end

        if not stepOne(dir) then
            task.wait(0.2)
            if not stepOne(dir) then
                setStatus("Terhalang di X=" .. nx, C.amber)
                log("Terhalang di X=" .. nx .. " (tidak bisa maju)", C.amber)
                return "end"
            end
        end

        if CFG.REST and sinceRest >= nextRest then
            sinceRest = 0
            nextRest = math.random(REST_EVERY[1], REST_EVERY[2])
            setStatus("Istirahat sebentar…", C.sub)
            task.wait(rnd(REST_TIME[1], REST_TIME[2]))
        end
    end
    return "stop"
end

-- =========================================================================
-- Statistik
-- =========================================================================
local function fmtTime(s: number): string
    return string.format("%02d:%02d", math.floor(s / 60), math.floor(s % 60))
end

local function kv(k: string, v: any): string
    return ('<font color="#969caf">%s</font>  <b>%s</b>'):format(k, tostring(v))
end

local lastProg = 0
local function progress(): number
    if stats.finished then lastProg = 1 return 1 end
    if CFG.MODE == 3 then lastProg = Up.progress() return lastProg end
    if CFG.ROWS > 0 then
        lastProg = math.clamp(stats.rowsDone / CFG.ROWS, 0, 1)
        return lastProg
    end
    if running and World and World.h then
        local ok, f = pcall(feetNow)
        if ok then
            local span = (World.h - 1) - stats.startY
            if span > 0 then lastProg = math.clamp((f - stats.startY) / span, 0, 1) end
        end
    end
    return lastProg
end

local function updateStats()
    if CFG.MODE == 3 then
        pcall(Up.updateStats)
        return
    end
    local e = stats.elapsed
    local rate = e >= 5 and math.floor(stats.total / (e / 60)) or 0
    cells.total.Text = kv("Total", stats.total)
    cells.rate.Text = kv("Tile/mnt", rate)
    cells.dirt.Text = kv("Dirt", stats.dirt)
    cells.rock.Text = kv("Rock", stats.rock)
    cells.lava.Text = kv("Lava", stats.lava)
    cells.bg.Text = kv("Cave BG", stats.bg)
    cells.other.Text = kv("Lain", stats.other)
    cells.rows.Text = kv("Baris", stats.rowsDone)
    infoLbl.Text = ("Baris %d/%s  •  %s"):format(stats.rows, rowsText(), fmtTime(e))
    headSub.Text = curStatus .. "  •  " .. stats.total .. " tile"
    local p = progress()
    progFill.Size = UDim2.new(p, 0, 1, 0)
    progPct.Text = math.floor(p * 100) .. "%"
end

task.spawn(function()
    local last = os.clock()
    while gui.Parent do
        local now = os.clock()
        if running and not paused then stats.elapsed += now - last end
        last = now
        pcall(updateStats)
        task.wait(0.25)
    end
end)

-- =========================================================================
-- Job
-- =========================================================================
local jobThread: thread? = nil
local jobAlive = false

local function notify(msg: string)
    pcall(function()
        StarterGui:SetCore("SendNotification", {Title = "Clear World", Text = msg, Duration = 5})
    end)
end

-- =========================================================================
-- MODE 3: DIRT FARM ATAS  (tanam dirt seed -> panen -> pasang dirt -> naik lantai)
-- Indeks script: x=0 & x=W-1 lajur turun (kosong), x=1 & x=W-2 Wooden Platform, x=2..W-3 dirt.
-- Antar baris dirt ada 1 tile kosong (koridor). Pohon ditanam di koridor di atas baris dirt teratas;
-- dirt hasil panen / tas dipasang di baris tepat di atas koridor itu, lalu naik lewat platform terdekat.
-- =========================================================================
local function keyFromValue(v: any): Enum.KeyCode?
    if typeof(v) == "EnumItem" then return v :: any end
    if type(v) == "string" then
        local ok, kc = pcall(function() return (Enum.KeyCode :: any)[v] end)
        if ok and kc then return kc end
    elseif type(v) == "number" then
        for _, kc in ipairs(Enum.KeyCode:GetEnumItems()) do
            if kc.Value == v then return kc end
        end
    end
    return nil
end

function Up.resolveIds(): (boolean, string)
    Up.dirtId = Lava.dirt or 2
    local seed = 0
    if ItemDB then
        for id, it in pairs(ItemDB) do
            if type(id) == "number" and type(it) == "table" and type(it.name) == "string" and cleanName(it.name) == "dirt seed" then
                seed = id
                break
            end
        end
    end
    if seed == 0 then
        for id, nm in pairs(ID_NAME) do
            if type(id) == "number" and nm == "dirt seed" then seed = id break end
        end
    end
    Up.seedId = seed
    Up.platId = Farm.resolveId()
    if Up.seedId == 0 then return false, "Dirt Seed tidak ketemu di ItemDB" end
    if Up.platId == 0 then return false, "Wooden Platform tidak ketemu (isi ID di tab Blok)" end
    return true, ""
end

-- tabel pohon + fungsi "matang" milik engine (sama seperti script Harvest)
function Up.resolveTrees()
    Up.trees, Up.ripeFn = nil, nil
    local app = resolveApp()
    if app then
        if type(app.trees) == "table" then Up.trees = app.trees end
        if type(app.treeRipe) == "function" then Up.ripeFn = app.treeRipe end
    end
    if (not Up.trees or not Up.ripeFn) and hitFn and debug and debug.getinfo then
        pcall(function()
            local nups = debug.getinfo(hitFn).nups
            for i = 1, nups do
                local okU, u = pcall(debug.getupvalue, hitFn, i)
                if okU then
                    if type(u) == "function" then
                        local n = debug.getinfo(u).name
                        if n == "treeRipe" and not Up.ripeFn then
                            Up.ripeFn = u
                        elseif n == "setTree" and not Up.trees then
                            local okS, ups = pcall(debug.getupvalues, u)
                            if okS and type(ups) == "table" and type(ups[2]) == "table" then Up.trees = ups[2] end
                        end
                    elseif type(u) == "table" and not Up.trees then
                        for k, v in pairs(u) do
                            if type(k) == "number" and type(v) == "table" and rawget(v, "p") ~= nil then
                                Up.trees = u
                                break
                            end
                        end
                    end
                end
            end
        end)
    end
end

function Up.isRipe(x: number, y: number): boolean
    local fg = layerId("fg", x, y)
    if fg ~= Up.seedId then return false end
    local W = World.w or 100
    local k = y * W + x
    local data = Up.trees and Up.trees[k]
    if data then
        if Up.ripeFn then
            local ok, r = pcall(Up.ripeFn, fg, data)
            if ok and type(r) == "boolean" then return r end
            local ok2, r2 = pcall(Up.ripeFn, data)
            if ok2 and type(r2) == "boolean" then return r2 end
        end
        if type(data.p) == "number" then
            local grow = (ItemDB and ItemDB[fg] and ItemDB[fg].grow) or 0
            return (data.p + grow) <= workspace:GetServerTimeNow()
        end
    end
    -- cadangan: hitung sendiri sejak ditanam / pertama terlihat (dirt tree ±30 detik)
    local t = Up.plantedAt[k]
    if not t then
        Up.plantedAt[k] = os.clock()
        return false
    end
    return os.clock() - t >= 34
end

function Up.findTopDirtRow(): number
    local W, H = World.w or 100, World.h or 60
    local need = math.floor((W - 4) * 0.6)
    for y = 0, H - 1 do
        local n = 0
        for x = 2, W - 3 do
            if layerId("fg", x, y) == Up.dirtId then n += 1 end
        end
        if n >= need then return y end
    end
    return -1
end

-- jangkauan: Normal 2.4 tile, Ring = jangkauan pukul asli dari game (maks 5.4)
function Up.reach(): number
    if CFG.RING then
        local r = 0
        pcall(function()
            local app = resolveApp()
            if app and app.invUI and type(app.invUI.punchRange) == "function" then r = app.invUI.punchRange() end
        end)
        elevate()
        if type(r) == "number" and r >= 2.4 then return math.min(r, 5.4) end
        return 5.4
    end
    return 2.4
end

function Up.inReach(x: number, y: number, reach: number): boolean
    local px, py = myPos()
    return math.abs((x + 0.5) - px) <= reach - 0.05 and math.abs((y + 0.5) - (py - 0.475)) <= reach - 0.05
end

function Up.refresh()
    local function cnt(id: number): number
        local n = Lava.count(id)
        return n < 0 and 999999 or n
    end
    Up.seeds, Up.dirt, Up.plat = cnt(Up.seedId), cnt(Up.dirtId), cnt(Up.platId)
end

function Up.growCount(yc: number)
    local W = World.w or 100
    local n = 0
    for x = 2, W - 3 do
        if layerId("fg", x, yc) == Up.seedId then
            n += 1
            local k = yc * W + x
            if not Up.plantedAt[k] then Up.plantedAt[k] = os.clock() end
        end
    end
    Up.growing = n
end

function Up.phase(text: string, color: Color3?)
    Up.phaseText = text
    setStatus(("Lantai %d/%d  •  %s"):format(Up.floorsDone + 1, math.max(Up.floorsTotal, Up.floorsDone + 1), text), color or C.accent)
end

-- ---------- lompat & navigasi ----------
function Up.jumpKey(): Enum.KeyCode
    local app = resolveApp()
    if app and type(app.settings) == "table" and app.settings.keyJump then
        local kc = keyFromValue(app.settings.keyJump)
        if kc then return kc end
    end
    return Enum.KeyCode.W
end

function Up.waitGrounded(timeout: number)
    local app = resolveApp()
    local t0 = os.clock()
    while running and os.clock() - t0 < timeout do
        if not app or app.grounded == nil then
            task.wait(0.25)
            return
        end
        if app.grounded and math.abs(app.vy or 0) < 0.05 then return end
        RunService.Heartbeat:Wait()
    end
end

-- 1x lompat penuh: tombol lompat ditahan melewati puncak supaya tidak terpotong lompat pendek
function Up.fullJump(): boolean
    local app = resolveApp()
    Up.waitGrounded(1.4)
    if not running then return false end
    local jk = Up.jumpKey()
    local _, curPy = myPos()
    local startPy = (app and app.py) or curPy
    key(jk, true)
    if app and app.grounded ~= nil and app.vy ~= nil then
        local t0, left = os.clock(), false
        while running do
            RunService.Heartbeat:Wait()
            local el = os.clock() - t0
            if not app.grounded then left = true end
            if left and el >= 0.16 and (app.vy or 0) >= 0.2 and (app.py or startPy) < startPy - 0.5 then break end
            if el >= 0.52 then break end
        end
    else
        task.wait(0.30)
    end
    key(jk, false)
    Up.waitGrounded(1.8)
    task.wait(0.1)
    return running
end

-- jalan pelan di koridor (jangan pernah masuk lajur turun x=0 / x=W-1)
function Up.walkToCol(col: number)
    local W = World.w or 100
    col = math.clamp(col, 1, W - 2)
    local stuck, guard = 0, 0
    while running and guard < 160 do
        gate()
        local cx = myPos()
        local cur = math.floor(cx)
        if cur == col then break end
        local dir = (col > cur) and 1 or -1
        local nxt = cur + dir
        if nxt < 1 or nxt > W - 2 then break end
        if stepOne(dir) then
            stuck = 0
        else
            stuck += 1
            if stuck >= 2 then
                Up.fullJump() -- tersangkut rintangan: lompat lalu lanjut
                stuck = 0
            end
        end
        guard += 1
    end
    if running then centerOn(col) end
end

-- naik lewat platform terdekat (x=1 atau x=W-2), 1 lompat = 1 platform, ulangi sampai feetY <= targetFeet
function Up.climbTo(targetFeet: number): boolean
    local W = World.w or 100
    local tries = 0
    while running and feetNow() > targetFeet and tries < 10 do
        gate()
        local cx = myPos()
        local col = (math.abs(cx - 1.5) <= math.abs(cx - (W - 1.5))) and 1 or (W - 2)
        Up.walkToCol(col)
        local f0 = feetNow()
        Up.fullJump()
        settle(1.0)
        if feetNow() >= f0 then tries += 1 else tries = 0 end
    end
    return feetNow() <= targetFeet
end

-- ---------- tanam / panen / pasang ----------
function Up.canPlantAt(x: number, y: number): boolean
    local W, H = World.w or 100, World.h or 60
    if x < 0 or x >= W or y < 0 or y >= H - 1 then return false end
    if layerId("fg", x, y) ~= 0 then return false end
    if not canBreak(x, y) then return false end
    local below = layerId("fg", x, y + 1)
    if below == 0 then return false end
    local it = ItemDB and ItemDB[below]
    return type(it) == "table" and (it.solid == true or it.platform == true)
end

function Up.tileFailed(k: number, what: string, x: number, y: number)
    Up.fails[k] = (Up.fails[k] or 0) + 1
    Up.skipUntil[k] = os.clock() + 6
    if Up.fails[k] >= 4 then
        Up.dead[k] = true
        log(("Tile X=%d Y=%d (%s) gagal 4x, dilewati"):format(x, y, what), C.amber)
    end
end

function Up.plant(x: number, y: number): boolean
    local W = World.w or 100
    local k = y * W + x
    if Lava.placeId(Up.seedId, x, y) then
        Up.planted += 1
        Up.seeds = math.max(0, Up.seeds - 1)
        Up.plantedAt[k] = os.clock()
        task.wait(rnd(0.05, 0.10))
        return true
    end
    Up.tileFailed(k, "tanam", x, y)
    return false
end

function Up.harvest(x: number, y: number): boolean
    elevate()
    selectItem(18)
    resetDebounce()
    local hits = 0
    while running and hits < 3 and Up.isRipe(x, y) do
        safeHit(x, y)
        hits += 1
        task.wait(0.14)
    end
    task.wait(0.12)
    if not Up.isRipe(x, y) then
        Up.harvested += 1
        return true
    end
    return false
end

-- ---------- ambil drop sendiri (dipinjam dari PnB: World.takeDrop) ----------
function Up.dropList(): any
    local app = resolveApp()
    if app and type(app.drops) == "table" then return app.drops end
    if World and type(World.dropList) == "function" then
        local ok, res = pcall(World.dropList)
        if ok and type(res) == "table" then return res end
    end
    return World and rawget(World, "drops") or nil
end

function Up.takeDrop(d: any): boolean
    if type(d) ~= "table" or d.taking or d.taken or type(d.uid) ~= "number" or (d.n or 0) <= 0 then return false end
    local now = os.clock()
    if (d.failedUntil and now < d.failedUntil) or (d.readyAt and now < d.readyAt) then return false end
    if type(World.takeDrop) ~= "function" then return false end
    local app = resolveApp()
    local inv = (app and app.inv) or backpack
    local n = d.n
    if inv and type(inv.room) == "function" then
        local okR, room = pcall(function() return inv:room(d.id) end)
        if okR and type(room) == "number" then n = math.min(n, room) end
    end
    if n <= 0 then
        d.failedUntil = now + 3
        return false
    end
    d.taking = true
    elevate()
    local ok, got = pcall(World.takeDrop, math.clamp(math.floor(d.uid), 0, 4294967295), math.clamp(math.floor(n), 1, 65535))
    d.taking = false
    if ok and type(got) == "number" and got > 0 then
        pcall(function()
            if inv and type(inv.add) == "function" then inv:add(d.id, got) end
            if app and app.inv and app.inv.changed then app.inv.changed:Fire() end
            if app and app.invUI and type(app.invUI.refresh) == "function" then app.invUI.refresh() end
        end)
        pcall(function()
            local remaining = (d.n or got) - got
            if app and type(app.setDropCount) == "function" then pcall(app.setDropCount, d, remaining) end
            if remaining <= 0 then
                local list = Up.dropList()
                local idx = list and table.find(list, d)
                if idx then table.remove(list, idx) end
                d.n = 0
                d.taken = true
                if d.frame then
                    pcall(function() d.frame:Destroy() end)
                    d.frame = nil
                end
            else
                d.n = remaining
            end
        end)
        return true
    end
    d.failCount = (d.failCount or 0) + 1
    d.failedUntil = os.clock() + (d.failCount >= 3 and 8 or 0.3)
    if d.failCount >= 3 then d.failCount = 0 end
    return false
end

local function wantedDrop(d: any): boolean
    return type(d) == "table" and (d.id == Up.seedId or d.id == Up.dirtId) and not d.taken and (d.n or 0) > 0
end

-- ambil drop seed/dirt dalam jangkauan ambil dari posisi berdiri
function Up.collectNear(yc: number): boolean
    local list = Up.dropList()
    if not list then return false end
    local px, py = myPos()
    local snap = {}
    for _, d in ipairs(list) do snap[#snap + 1] = d end
    local got = false
    for _, d in ipairs(snap) do
        if not running then break end
        if wantedDrop(d) and math.abs((d.x or 0) - px) <= 2.1 and math.abs((d.y or 0) - py) <= 2.5 then
            if Up.takeDrop(d) then got = true end
        end
    end
    return got
end

-- jalan ke drop yang masih tertinggal di koridor lalu ambil (batas waktu maxSec)
function Up.collectAll(yc: number, maxSec: number)
    local t0 = os.clock()
    while running and os.clock() - t0 < maxSec do
        gate()
        local list = Up.dropList()
        local px = myPos()
        local target, best = nil, math.huge
        if list then
            for _, d in ipairs(list) do
                if wantedDrop(d) and not (d.failedUntil and os.clock() < d.failedUntil)
                    and math.abs((d.y or 0) - (yc + 0.5)) <= 1.8 then
                    local dx = math.abs((d.x or 0) - px)
                    if dx < best then best, target = dx, d end
                end
            end
        end
        if not target then break end
        target.upTries = (target.upTries or 0) + 1
        if target.upTries > 8 then
            target.failedUntil = os.clock() + 30
            target.upTries = 0
        else
            if best > 1.8 then Up.walkToCol(math.floor(target.x or px)) end
            if not Up.collectNear(yc) then task.wait(0.25) end
        end
    end
end

-- ---------- 1 putaran kerja di satu titik berdiri ----------
function Up.work(c: number, yc: number, rowY: number, opts: any): boolean
    local W = World.w or 100
    local reach = Up.reach()
    local R = math.floor(reach)
    local lo, hi = math.max(1, c - R), math.min(W - 2, c + R)
    local did = false

    if opts.harvest then
        for x = math.max(2, lo), math.min(W - 3, hi) do
            gate()
            if not running then return did end
            if Up.isRipe(x, yc) and Up.inReach(x, yc, reach) then
                if Up.harvest(x, yc) then did = true end
            end
        end
        if Up.collectNear(yc) then did = true end
    end

    if opts.plant then
        for x = math.max(2, lo), math.min(W - 3, hi) do
            gate()
            if not running then return did end
            local k = yc * W + x
            if Up.seeds > 0 and not Up.dead[k] and os.clock() >= (Up.skipUntil[k] or 0)
                and Up.canPlantAt(x, yc) and Up.inReach(x, yc, reach) then
                if Up.plant(x, yc) then did = true end
            end
        end
    end

    if opts.build then
        for x = lo, hi do
            gate()
            if not running then return did end
            local want: number? = nil
            if x == 1 or x == W - 2 then want = Up.platId elseif x >= 2 and x <= W - 3 then want = Up.dirtId end
            local k = rowY * W + x
            if want and not Up.dead[k] and os.clock() >= (Up.skipUntil[k] or 0)
                and layerId("fg", x, rowY) == 0 and canBreak(x, rowY) and Up.inReach(x, rowY, reach) then
                local have = (want == Up.platId) and Up.plat or Up.dirt
                if have > 0 then
                    if Lava.placeId(want, x, rowY) then
                        did = true
                        if want == Up.platId then
                            Up.plat -= 1
                            Up.platPlaced += 1
                        else
                            Up.dirt -= 1
                            Up.placed += 1
                        end
                        task.wait(rnd(0.05, 0.10))
                    else
                        Up.tileFailed(k, want == Up.platId and "platform" or "dirt", x, rowY)
                    end
                end
            end
        end
    end
    return did
end

function Up.sweep(yc: number, rowY: number, opts: any): boolean
    local W = World.w or 100
    local reach = Up.reach()
    local R = math.floor(reach)
    local step = math.max(1, 2 * R - 1)
    local first, last = 1 + R, (W - 2) - R
    local stops = {}
    local c = first
    while c < last do
        table.insert(stops, c)
        c += step
    end
    table.insert(stops, math.max(first, last))
    if not Up.dirRight then
        local rev = {}
        for i = #stops, 1, -1 do rev[#rev + 1] = stops[i] end
        stops = rev
    end
    Up.dirRight = not Up.dirRight

    local did = false
    for _, col in ipairs(stops) do
        if not running then break end
        gate()
        local g = guardCheck()
        if g then
            Up.guardMsg = g
            running = false
            break
        end
        Up.walkToCol(col)
        Up.refresh()
        Up.growCount(yc)
        local label = opts.plant and "Tanam • Panen • Pasang dirt" or "Panen akhir"
        Up.phase(("%s  •  tumbuh %d  •  seed %d  •  dirt %d"):format(label, Up.growing, Up.seeds, Up.dirt))
        if Up.work(col, yc, rowY, opts) then did = true end
    end
    return did
end

function Up.rowMissing(rowY: number): (number, number)
    local W = World.w or 100
    local dm, pm = 0, 0
    for x = 2, W - 3 do
        if not Up.dead[rowY * W + x] and layerId("fg", x, rowY) == 0 and canBreak(x, rowY) then dm += 1 end
    end
    for _, x in ipairs({1, W - 2}) do
        if not Up.dead[rowY * W + x] and layerId("fg", x, rowY) == 0 and canBreak(x, rowY) then pm += 1 end
    end
    return dm, pm
end

-- ---------- tampilan status mode 3 ----------
function Up.progress(): number
    if stats.finished then return 1 end
    if Up.floorsTotal <= 0 then return 0 end
    return math.clamp(Up.floorsDone / Up.floorsTotal, 0, 1)
end

function Up.updateStats()
    cells.total.Text = kv("Tanam", Up.planted)
    cells.rate.Text = kv("Panen", Up.harvested)
    cells.dirt.Text = kv("Dirt pasang", Up.placed)
    cells.rock.Text = kv("Platform", Up.platPlaced)
    cells.lava.Text = kv("Tumbuh", Up.growing)
    cells.bg.Text = kv("Seed tas", Up.seeds)
    cells.other.Text = kv("Dirt tas", Up.dirt)
    cells.rows.Text = kv("Lantai", Up.floorsDone)
    infoLbl.Text = ("Lantai %d/%d  •  %s"):format(Up.floorsDone, Up.floorsTotal, fmtTime(stats.elapsed))
    headSub.Text = curStatus
    local p = Up.progress()
    progFill.Size = UDim2.new(p, 0, 1, 0)
    progPct.Text = math.floor(p * 100) .. "%"
end

-- ---------- job utama mode 3 ----------
function Up.run()
    for _, k in ipairs({"total", "dirt", "rock", "lava", "other", "bg", "rows", "rowsDone", "elapsed"}) do stats[k] = 0 end
    stats.finished = false
    lastProg = 0
    lastGuard, guardMsg = 0, nil
    Up.planted, Up.harvested, Up.placed, Up.platPlaced = 0, 0, 0, 0
    Up.floorsDone, Up.floorsTotal, Up.growing, Up.seeds, Up.dirt, Up.plat = 0, 0, 0, 0, 0, 0
    Up.plantedAt, Up.fails, Up.skipUntil, Up.dead = {}, {}, {}, {}
    Up.dirRight, Up.guardMsg = true, nil
    stats.startY = feetNow()

    local finalMsg, finalColor = "Selesai", C.green
    local function done(msg: string, col: Color3) finalMsg, finalColor = msg, col end

    log(("Mulai Dirt Farm Atas  •  jangkauan %s"):format(CFG.RING and "Ring" or "Normal"), C.green)
    repeat
        Up.phase("Menyiapkan…")
        local ok, why = Up.resolveIds()
        if not ok then done(why, C.red) break end
        Up.resolveTrees()
        log(("ID: dirt %d, dirt seed %d, wooden platform %d  •  data pohon: %s"):format(
            Up.dirtId, Up.seedId, Up.platId, Up.trees and "engine" or "timer 34 dtk"), C.sub)

        local W = World.w or 100
        local top = Up.findTopDirtRow()
        if top < 0 then done("Baris dirt tidak ketemu (x=2.." .. (W - 3) .. ")", C.red) break end
        local yc, rowY = top - 1, top - 2
        Up.floorsTotal = math.max(0, math.floor((top - 1) / 2))
        log(("Baris dirt teratas Y=%d  •  koridor kerja Y=%d  •  sisa lantai maks %d"):format(top, yc, Up.floorsTotal), C.sub)
        if rowY < 1 then done("Selesai: baris dirt paling atas (y=1) sudah tercapai", C.green) break end

        local f = feetNow()
        if f < yc then done("Berdiri di dalam farm (koridor di atas baris dirt teratas, atau lantai bawahnya)", C.red) break end
        if f > yc then
            Up.phase("Naik ke koridor kerja…")
            if not Up.climbTo(yc) then done("Gagal naik ke koridor kerja lewat platform", C.red) break end
        end

        while running do
            gate()
            Up.refresh()
            local did = Up.sweep(yc, rowY, {harvest = true, plant = true, build = true})
            if not running then break end
            Up.refresh()
            local dm, pm = Up.rowMissing(rowY)
            if dm == 0 and pm == 0 then
                Up.phase("Panen akhir & ambil drop")
                Up.sweep(yc, rowY, {harvest = true})
                Up.collectAll(yc, 12)
                if not running then break end
                Up.floorsDone += 1
                stats.rowsDone = Up.floorsDone
                log(("Lantai %d selesai: baris dirt Y=%d  •  platform + dirt terpasang"):format(Up.floorsDone, rowY), C.green)
                if rowY - 2 < 1 then
                    done("Selesai: baris dirt paling atas (y=1) tercapai", C.green)
                    break
                end
                Up.phase("Naik ke lantai berikutnya…")
                if not Up.climbTo(rowY - 1) then done("Gagal naik lewat platform", C.red) break end
                yc, rowY = rowY - 1, rowY - 2
            else
                if pm > 0 and Up.plat <= 0 then
                    done("Wooden Platform di tas habis (butuh 2 per baris)", C.red)
                    break
                end
                if not did then
                    Up.growCount(yc)
                    if Up.seeds <= 0 and Up.growing <= 0 and Up.dirt <= 0 then
                        done("Berhenti: seed, dirt, dan pohon tumbuh sudah habis", C.amber)
                        break
                    end
                    Up.phase(("Menunggu pohon matang  •  tumbuh %d  •  dirt kurang %d"):format(Up.growing, dm))
                    Up.collectAll(yc, 3)
                    task.wait(1.2)
                end
            end
        end
    until true

    if Up.guardMsg then done(Up.guardMsg, C.red) end
    key(Enum.KeyCode.A, false)
    key(Enum.KeyCode.D, false)
    key(Enum.KeyCode.Space, false)
    key(Up.jumpKey(), false)
    if finalColor == C.green then stats.finished = true end
    paused = false
    running = false
    jobAlive = false
    setStatus(finalMsg, finalColor)
    log(("%s | tanam %d, panen %d, dirt %d, platform %d | lantai %d | %s"):format(
        finalMsg, Up.planted, Up.harvested, Up.placed, Up.platPlaced, Up.floorsDone, fmtTime(stats.elapsed)), finalColor)
    setRunUI()
    notify(finalMsg)
end

local function runJob()
    if CFG.MODE == 3 then return Up.run() end
    for _, k in ipairs({"total", "dirt", "rock", "lava", "other", "bg", "rows", "rowsDone", "elapsed"}) do
        stats[k] = 0
    end
    stats.finished = false
    lastProg = 0
    bgFails, ownBgWarned = 0, false
    lastGuard, guardMsg = 0, nil

    local dir = CFG.DIRECTION >= 0 and 1 or -1
    local finalMsg, finalColor = "Selesai", C.green
    local maxRows = (CFG.ROWS == 0) and math.huge or CFG.ROWS
    stats.startY = feetNow()
    log(("Mulai: arah %s, baris %s, mode %s, kecepatan %s"):format(dir > 0 and "kanan" or "kiri", rowsText(),
        CFG.MODE == 2 and "Dirt Farm (turun 2)" or "Clear (turun 1)", spd().name), C.green)

    -- Dirt Farm: cari ID Wooden Platform & cek stok
    Farm.enabled, Farm.pid, Farm.warnedStock = false, 0, false
    if CFG.MODE == 2 then
        Farm.pid = Farm.resolveId()
        if Farm.pid > 0 then
            Farm.enabled = true
            local have = Lava.count(Farm.pid)
            log(("Dirt Farm: Wooden Platform ID %d, di tas: %s"):format(Farm.pid, have >= 0 and tostring(have) or "?"), have == 0 and C.red or C.green)
            if have == 0 then setStatus("Wooden Platform di tas 0 (platform tidak dipasang)", C.amber) end
        else
            log("Dirt Farm: Wooden Platform TIDAK ketemu di ItemDB. Isi ID di tab Blok. Lanjut tanpa platform.", C.red)
            setStatus("Wooden Platform tidak ketemu", C.amber)
        end
    end

    local row = 0
    while row < maxRows do
        row += 1
        stats.rows = row
        if not running then finalMsg, finalColor = "Dihentikan", C.sub break end

        clearOwnBg()
        local res = carveRow(dir, row)
        log(("Baris %d selesai: %s"):format(row, tostring(res)), C.sub)
        if res == "stop" or not running then
            if running then finalMsg, finalColor = curStatus, C.red else finalMsg, finalColor = "Dihentikan", C.sub end
            break
        end
        stats.rowsDone = row
        if CFG.MODE == 2 and Farm.enabled then
            local okF, errF = pcall(Farm.atRowEnd, row, row < maxRows)
            if not okF then log("Farm error: " .. tostring(errF), C.red) end
            if not running then finalMsg, finalColor = "Dihentikan", C.sub break end
        end
        if row >= maxRows then break end

        -- ujung baris: gali lantai -> jatuh ke baris bawah
        task.wait(rnd(0.3, 0.8))
        setStatus("Turun ke baris berikut…", C.accent)
        local edgeX0, edgeFeet0 = (function() local ex, ey = myPos() return math.floor(ex), math.floor(ey - 0.05) end)()
        local ok, why = digDown(dir)
        if ok and CFG.MODE == 2 and Farm.enabled then
            pcall(Farm.shaftBg, edgeX0, edgeFeet0 + 1)
        end
        if not ok then
            if not running then
                finalMsg, finalColor = "Dihentikan", C.sub
            elseif why == "floor" then
                finalMsg, finalColor = "Selesai: mentok dasar / blok tidak diizinkan", C.green
            else
                finalMsg, finalColor = curStatus, C.red
            end
            break
        end

        dir = -dir
        task.wait(rnd(0.3, 0.8))
    end

    key(Enum.KeyCode.A, false)
    key(Enum.KeyCode.D, false)
    key(Enum.KeyCode.Space, false)
    if finalColor == C.green then stats.finished = true end
    paused = false
    running = false
    jobAlive = false
    setStatus(finalMsg, finalColor)
    log(("%s | tile %d (dirt %d, rock %d, lava %d, lain %d, BG %d) | %s"):format(
        finalMsg, stats.total, stats.dirt, stats.rock, stats.lava, stats.other, stats.bg, fmtTime(stats.elapsed)), finalColor)
    setRunUI()
    notify(finalMsg)
end

startJob = function()
    if running or jobAlive then return end
    jobAlive = true
    jobThread = task.spawn(function()
        setStatus("Mencari World…", C.accent)
        local missing = resolveRetry(10, function(i)
            setStatus(("Mencari World… (%d/10)"):format(i), C.accent)
        end)
        if #missing > 0 then
            setStatus("Tidak ketemu: " .. table.concat(missing, ", "), C.red)
            log("Tidak ketemu: " .. table.concat(missing, ", ") .. ". Tekan Diagnosa di tab Log.", C.red)
            jobAlive = false
            return
        end
        refreshBlockSubs()
        running, paused = true, false
        setRunUI()
        local okRun, errRun = xpcall(runJob, debug.traceback)
        if not okRun then
            log("ERROR runJob: " .. tostring(errRun), C.red)
            key(Enum.KeyCode.A, false)
            key(Enum.KeyCode.D, false)
            running, paused, jobAlive = false, false, false
            setStatus("Error, lihat Log", C.red)
            setRunUI()
        end
    end)
end

stopJob = function()
    if not running and not jobAlive then return end
    running, paused = false, false
    if jobThread then pcall(task.cancel, jobThread) jobThread = nil end
    key(Enum.KeyCode.A, false)
    key(Enum.KeyCode.D, false)
    key(Enum.KeyCode.Space, false)
    jobAlive = false
    setStatus("Dihentikan", C.sub)
    setRunUI()
    log("Dihentikan", C.sub)
end

local function toggleRun() if running or jobAlive then stopJob() else startJob() end end
startBtn.MouseButton1Click:Connect(toggleRun)
miniBtn.MouseButton1Click:Connect(toggleRun)

togglePause = function()
    if not running then return end
    paused = not paused
    setStatus(paused and "Dijeda" or "Lanjut…", paused and C.amber or C.accent)
    log(paused and "Dijeda" or "Dilanjutkan", C.sub)
    setRunUI()
end

-- =========================================================================
-- Cleanup, hotkey, status awal
-- =========================================================================
genv.ClearWorld_Cleanup = function()
    running, paused = false, false
    key(Enum.KeyCode.A, false)
    key(Enum.KeyCode.D, false)
    key(Enum.KeyCode.Space, false)
    for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
    table.clear(conns)
    if gui and gui.Parent then gui:Destroy() end
    genv.ClearWorld_Cleanup = nil
end
closeBtn.MouseButton1Click:Connect(function() genv.ClearWorld_Cleanup() end)

bind(UIS.InputBegan, function(i)
    if i.KeyCode == Enum.KeyCode.RightShift then gui.Enabled = not gui.Enabled end
end)

runDiag = function()
    local function yn(v: any): string return v and "ya" or "tidak" end
    log(("Executor: getgc=%s getconnections=%s islclosure=%s identity=%s"):format(
        yn(getgc), yn(getconnections), yn(islclosure), yn(setthreadidentity or setidentity)), C.sub)
    local pg = lp:FindFirstChild("PlayerGui")
    local gg: any = pg and pg:FindFirstChild("GameGui")
    log("GameGui: " .. (gg and tostring(gg.Enabled) or "tidak ada"), C.sub)
    if getgc then
        local ok, list = pcall(getgc, true)
        log(("getgc(true): %s, %d objek"):format(ok and "ok" or "ERROR", (ok and type(list) == "table") and #list or 0), C.sub)
    end
    local okW, w = pcall(findWorld)
    log("findWorld: " .. (okW and (w and "ketemu" or "nil") or ("ERROR " .. tostring(w))), (okW and w) and C.green or C.amber)
    if okW and w and not World then World = w end
    local app = nil
    if World then app = resolveApp() end
    log(("World=%s App=%s hit=%s backpack=%s ItemDB=%s Net=%s"):format(
        yn(World), yn(app), yn(hitFn), yn(backpack), yn(ItemDB), yn(Net)), C.sub)
    if World then
        local okP, px, py = pcall(myPos)
        if okP then
            log(("Posisi: %.2f, %.2f"):format(px, py), C.sub)
        else
            log("myPos ERROR " .. tostring(px), C.red)
        end
    end
end

refreshBlockSubs()
setStatus("Mencari World…", C.accent)
updateStats()
task.spawn(function()
    local missing = resolveRetry(15, function(i)
        setStatus(("Mencari World… (%d/15)"):format(i), C.accent)
    end)
    if not gui.Parent then return end
    refreshBlockSubs()
    if #missing == 0 then
        setStatus("Siap", C.green)
        log("Siap. dirt=" .. idsText("dirt") .. " | rock=" .. idsText("rock") .. " | lava=" .. idsText("lava"), C.green)
    else
        setStatus("Belum siap (" .. table.concat(missing, ", ") .. ")", C.amber)
        log("Belum ketemu: " .. table.concat(missing, ", ") .. ". Tekan Diagnosa di tab Log, lalu kirim hasilnya.", C.amber)
    end
end)