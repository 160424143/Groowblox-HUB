-- =========================================================================
-- 🧪 AUTO HARVEST CHEMICAL (SCIENCE STATION) — GROWBLOX (v310 VERIFIED)
-- Fitur:
--   1. Khusus panen Science Station (ID 928, providerStage == 2) tanpa collect drop.
--   2. Range 4 kiri, 4 kanan, 4 atas, 4 bawah (mengikuti invUI.punchRange() live).
--   3. Lurus vertikal di shaft: panen area sekitar -> 1x Full Jump ke platform atas.
--   4. Otomatis deteksi Blue Portal (546 / doorZoom) estafet ke shaft berikutnya.
--   5. Selesai saat ready == 0: pilih Standby (diam) atau Auto Respawn (die()).
--   6. Pilihan jeda pukul lengkap di UI (preset + fine tune +/-), Anti-Staff Guard.
-- =========================================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local GROWBLOX_UNIVERSE_ID = 10773501077
local GROWBLOX_PLACE_IDS: { [number]: boolean } = {
    [112863874972771] = true,
    [113448687145837] = true,
}
if game.GameId ~= GROWBLOX_UNIVERSE_ID and not GROWBLOX_PLACE_IDS[game.PlaceId] then
    return
end

local set_id: any = setthreadidentity or setidentity or setthreadcaps or function(_: number) end
local function elevate()
    pcall(set_id, 8)
end
elevate()

local genv: any = (getgenv and getgenv()) or _G
if type(genv.AutoHarvestChem_Cleanup) == "function" then
    pcall(genv.AutoHarvestChem_Cleanup)
elseif type(shared) == "table" and type(shared.AutoHarvestChem_Cleanup) == "function" then
    pcall(shared.AutoHarvestChem_Cleanup)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local VirtualUser = game:GetService("VirtualUser")
local CoreGui = game:GetService("CoreGui")

local lp: Player? = Players.LocalPlayer or Players:GetPlayers()[1]
if not lp then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    lp = Players.LocalPlayer or Players:GetPlayers()[1]
end

local function clearOldGui()
    elevate()
    local pGui = lp and lp:FindFirstChild("PlayerGui")
    local hui: Instance? = nil
    pcall(function()
        if gethui then
            hui = gethui()
        end
    end)
    for _, parent in ipairs({ pGui, CoreGui, hui }) do
        if parent then
            elevate()
            pcall(function()
                for _, child in ipairs(parent:GetChildren()) do
                    if child:IsA("ScreenGui") and child.Name == "AutoHarvestChemGui" then
                        child:Destroy()
                    end
                end
            end)
        end
    end
end
clearOldGui()

-- =========================================================================
-- ⚙️ KONFIGURASI & KONSTANTA (SESUAI SOURCE GROWBLOX v310)
-- =========================================================================
local SCIENCE_STATION_ID = 928
local BLUE_PORTAL_ID = 546
local PROVIDER_COOLDOWN_CLIENT = 3.2 -- docId 227: client marks providerSent for 3s
local DEFAULT_PUNCH_EVERY = 0.22 -- docId 312: u183.PUNCH_EVERY = 0.22

local PRESET_DELAYS = {
    { label = "0.24s\nCepat", value = 0.24 },
    { label = "0.28s\nNormal", value = 0.28 },
    { label = "0.36s\nSantai", value = 0.36 },
    { label = "0.50s\nAman", value = 0.50 },
}

local State = {
    running = false,
    punchDelay = 0.28,
    finishMode = "standby", -- "standby" | "respawn"
    staffGuard = true,
    strictReach = true,
    harvestedCount = 0,
    jumpsCount = 0,
    portalsCount = 0,
    stopReason = "",
    lastStatus = "Siap memanen Science Station",
    minimized = false,
}

local activeThread: thread? = nil
local connections: { RBXScriptConnection } = {}
local recentlyHitAt: { [number]: number } = {}
local activeHeldJumpKey: Enum.KeyCode? = nil

-- =========================================================================
-- 🛡️ INPUT & ANTI-AFK HELPERS
-- =========================================================================
local function sendKeySafe(keyCode: Enum.KeyCode, isDown: boolean)
    elevate()
    if isDown then
        activeHeldJumpKey = keyCode
    elseif activeHeldJumpKey == keyCode then
        activeHeldJumpKey = nil
    end
    pcall(function()
        VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
    end)
end

local function releaseJumpKey()
    if activeHeldJumpKey then
        elevate()
        local kc = activeHeldJumpKey
        activeHeldJumpKey = nil
        pcall(function()
            VirtualInputManager:SendKeyEvent(false, kc, false, game)
        end)
    end
end

local function setupAntiAfk()
    if not lp then return end
    if getconnections then
        pcall(function()
            for _, conn in ipairs(getconnections((lp :: Player).Idled)) do
                if conn and conn.Disable then
                    conn:Disable()
                end
            end
        end)
    end
    local conn = (lp :: Player).Idled:Connect(function()
        elevate()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end)
    table.insert(connections, conn)
end
setupAntiAfk()

-- =========================================================================
-- 🔍 ENGINE RESOLVER (GameController, World, Roles, Hit)
-- =========================================================================
local GameController: any = nil
local World: any = nil
local Roles: any = nil

local function safeGetUpvalues(fn: any): { [any]: any }
    if typeof(fn) ~= "function" then return {} end
    if islclosure and not islclosure(fn) then return {} end
    local ok, ups = pcall(debug.getupvalues, fn)
    if ok and type(ups) == "table" then return ups end
    return {}
end

local function resolveEngines(): (any, any)
    elevate()
    if GameController and World and rawget(World, "fg") and type(GameController.hit) == "function" then
        return GameController, World
    end

    -- 1. Coba filtergc (paling cepat & ringan)
    if filtergc then
        pcall(function()
            local gcMatch = filtergc("table", { Keys = { "world", "hit", "px", "py", "inReach" } }, true)
            if type(gcMatch) == "table" and rawget(gcMatch, "world") and type(rawget(gcMatch, "hit")) == "function" then
                GameController = gcMatch
                World = rawget(gcMatch, "world")
            end
        end)
        if not World then
            pcall(function()
                local wMatch = filtergc("table", { Keys = { "fg", "bg", "providers", "providerStage" } }, true)
                if type(wMatch) == "table" and rawget(wMatch, "goTo") then
                    World = wMatch
                end
            end)
        end
    end

    -- 2. Ambil GameController dari upvalue World.goTo (docId 312)
    if World and not GameController and type(World.goTo) == "function" then
        for _, up in pairs(safeGetUpvalues(World.goTo)) do
            if type(up) == "table" and rawget(up, "world") == World and type(rawget(up, "hit")) == "function" then
                GameController = up
                break
            end
        end
    end

    -- 3. Fallback RenderStepped getconnections
    if (not GameController or not World) and getconnections then
        pcall(function()
            for _, c in ipairs(getconnections(RunService.RenderStepped)) do
                local fn = c.Function
                if fn then
                    for _, up in pairs(safeGetUpvalues(fn)) do
                        if type(up) == "table" then
                            if rawget(up, "world") and type(rawget(up, "hit")) == "function" then
                                GameController = up
                                World = rawget(up, "world")
                                return
                            elseif rawget(up, "fg") and rawget(up, "bg") and rawget(up, "providers") then
                                World = up
                            end
                        end
                    end
                end
            end
        end)
    end

    -- 4. Fallback getgc(true) terakhir
    if (not GameController or not World) and getgc then
        pcall(function()
            local list = getgc(true)
            for _, item in ipairs(list) do
                if type(item) == "table" then
                    if rawget(item, "world") and type(rawget(item, "hit")) == "function" and rawget(item, "px") ~= nil then
                        GameController = item
                        World = rawget(item, "world")
                        break
                    elseif not World and rawget(item, "fg") and rawget(item, "providers") and rawget(item, "goTo") then
                        World = item
                    end
                end
            end
        end)
    end

    if World and not GameController and type(World.goTo) == "function" then
        for _, up in pairs(safeGetUpvalues(World.goTo)) do
            if type(up) == "table" and rawget(up, "world") then
                GameController = up
                break
            end
        end
    end

    if not Roles then
        pcall(function()
            if type(shared) == "table" then
                for _, v in pairs(shared) do
                    if type(v) == "table" and rawget(v, "Roles") then
                        local ok, mod = pcall(require, rawget(v, "Roles"))
                        if ok and mod then Roles = mod; break end
                    end
                end
            end
            if not Roles and filtergc then
                local rMatch = filtergc("table", { Keys = { "isStaff", "isModerator", "isDeveloper" } }, true)
                if type(rMatch) == "table" then Roles = rMatch end
            end
        end)
    end

    elevate()
    return GameController, World
end

resolveEngines()

-- =========================================================================
-- 🛡️ STAFF GUARD (MOD / DEV DETECTOR)
-- =========================================================================
local function isStaffPlayer(p: Player?): boolean
    if not p then return false end
    local tag = p:GetAttribute("Tag")
    if tag ~= nil and tostring(tag) ~= "" then return true end
    local rank = p:GetAttribute("Rank")
    if rank ~= nil and tostring(rank) ~= "" then return true end
    if p:GetAttribute("StillTag") == true then return true end

    local pName = string.lower(p.Name)
    if string.find(pName, "^mod_") or string.find(pName, "^admin_") or string.find(pName, "^dev_") then
        return true
    end

    if Roles then
        local uid = p.UserId
        local ok1, r1 = pcall(Roles.isStaff, uid)
        if ok1 and r1 then elevate(); return true end
        local ok2, r2 = pcall(Roles.isModerator, uid)
        if ok2 and r2 then elevate(); return true end
        local ok3, r3 = pcall(Roles.isDeveloper, uid)
        if ok3 and r3 then elevate(); return true end
        if Roles.showsStaff then
            local ok4, r4 = pcall(Roles.showsStaff, uid)
            if ok4 and r4 then elevate(); return true end
        end
        elevate()
    end
    return false
end

local function checkStaffPresent(): (boolean, string?)
    if not State.staffGuard then return false, nil end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and isStaffPlayer(p) then
            return true, p.Name
        end
    end
    return false, nil
end

-- =========================================================================
-- 📊 LOGIKA SCAN & JANGKAUAN (RANGE & PROVIDER STAGE)
-- =========================================================================
local function keyCodeFromValue(val: any): Enum.KeyCode
    if typeof(val) == "EnumItem" and val.EnumType == Enum.KeyCode then
        return val :: Enum.KeyCode
    end
    if type(val) == "number" then
        for _, kc in ipairs(Enum.KeyCode:GetEnumItems()) do
            if kc.Value == val then
                return kc
            end
        end
    elseif type(val) == "string" then
        local ok, kc = pcall(function()
            return (Enum.KeyCode :: any)[val]
        end)
        if ok and typeof(kc) == "EnumItem" and kc.EnumType == Enum.KeyCode then
            return kc :: Enum.KeyCode
        end
    end
    return Enum.KeyCode.W
end

local function getJumpKeyCode(gc: any): Enum.KeyCode
    if gc and type(gc.settings) == "table" and gc.settings.keyJump then
        return keyCodeFromValue(gc.settings.keyJump)
    end
    return Enum.KeyCode.W
end

local function getPunchRangeLive(gc: any): number
    if gc and gc.invUI and type(gc.invUI.punchRange) == "function" then
        local ok, r = pcall(gc.invUI.punchRange)
        elevate()
        if ok and type(r) == "number" and r >= 2.0 then
            return r
        end
    end
    if gc and gc.RANGE then
        return tonumber(gc.RANGE) or 2.5
    end
    return 2.5
end

local function isStationReadyAt(
    gc: any,
    world: any,
    tx: number,
    ty: number,
    w: number,
    useNativeStage: boolean?,
    serverNow: number?
): boolean
    if not world or not world.fg or not world.fg[ty] then return false end
    if world.fg[ty][tx] ~= SCIENCE_STATION_ID then return false end

    local idx = ty * w + tx
    local lastLocalHit = recentlyHitAt[idx]
    if lastLocalHit and (os.clock() - lastLocalHit) < PROVIDER_COOLDOWN_CLIENT then
        return false
    end

    if world.providerSent and world.providerSent[idx] then
        if (os.clock() - world.providerSent[idx]) < 3.0 then
            return false
        end
    end

    if useNativeStage and type(world.providerStage) == "function" then
        local ok, stage = pcall(world.providerStage, tx, ty)
        elevate()
        if ok and type(stage) == "number" then
            return stage == 2
        end
    end

    local prov = world.providers and world.providers[idx]
    if not prov or type(prov.p) ~= "number" then return false end
    local every = 43200
    if gc and gc.Items and gc.Items[SCIENCE_STATION_ID] and gc.Items[SCIENCE_STATION_ID].provider then
        every = gc.Items[SCIENCE_STATION_ID].provider.every or 43200
    end
    local nowSec = serverNow or workspace:GetServerTimeNow()
    return (prov.p + every - 1) <= nowSec
end

local function scanWorldStations(gc: any, world: any)
    local stats = { total = 0, ready = 0, cooldown = 0 }
    if not world or not world.fg or (world.w or 0) <= 0 then
        return stats
    end
    local w = world.w or 100
    local h = world.h or 60
    local serverNow = workspace:GetServerTimeNow()
    for y = 0, h - 1 do
        local row = world.fg[y]
        if row then
            for x = 0, w - 1 do
                if row[x] == SCIENCE_STATION_ID then
                    stats.total += 1
                    if isStationReadyAt(gc, world, x, y, w, false, serverNow) then
                        stats.ready += 1
                    else
                        stats.cooldown += 1
                    end
                end
            end
        end
    end
    return stats
end

local function getReachableReadyStations(gc: any, world: any): ({ { x: number, y: number, d2: number } }, number, boolean)
    local list = {}
    local punchRange = getPunchRangeLive(gc)
    local effRange = if State.strictReach then punchRange else (punchRange + 0.18)
    local nearOutOfReach = false

    if not gc or not world or not world.fg or (world.w or 0) <= 0 then
        return list, punchRange, false
    end

    local w = world.w or 100
    local h = world.h or 60
    local px = gc.px or 0
    local py = gc.py or 0
    local cy = py - (gc.H or 0.95) * 0.5
    local serverNow = workspace:GetServerTimeNow()

    local cxTile = math.floor(px)
    local cyTile = math.floor(cy)

    local minX = math.max(0, cxTile - 5)
    local maxX = math.min(w - 1, cxTile + 5)
    local minY = math.max(0, cyTile - 5)
    local maxY = math.min(h - 1, cyTile + 5)

    for y = minY, maxY do
        local row = world.fg[y]
        if row then
            for x = minX, maxX do
                if row[x] == SCIENCE_STATION_ID and isStationReadyAt(gc, world, x, y, w, true, serverNow) then
                    local dx = math.abs((x + 0.5) - px)
                    local dy = math.abs((y + 0.5) - cy)
                    local inBox4x4 = (dx <= 4.55 and dy <= 4.55)
                    local inOfficial = (dx <= effRange and dy <= effRange)

                    -- Sinkron dengan gc.inReach jika strictReach ON
                    if inOfficial and State.strictReach and type(gc.inReach) == "function" then
                        local ok, r = pcall(gc.inReach, x, y, punchRange)
                        elevate()
                        if ok then inOfficial = (r == true) end
                    end

                    if inOfficial then
                        table.insert(list, { x = x, y = y, d2 = dx * dx + dy * dy })
                    elseif inBox4x4 then
                        nearOutOfReach = true
                    end
                end
            end
        end
    end

    table.sort(list, function(a, b)
        if math.abs(a.d2 - b.d2) > 0.01 then
            return a.d2 < b.d2
        end
        if a.y ~= b.y then return a.y > b.y end
        return a.x < b.x
    end)

    return list, punchRange, nearOutOfReach
end

-- =========================================================================
-- 🖥️ UI BUILDER
-- =========================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoHarvestChemGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
do
    local uiParent: Instance? = nil
    pcall(function()
        if lp then
            uiParent = (lp :: Player):WaitForChild("PlayerGui", 5)
        end
    end)
    if uiParent then
        screenGui.Parent = uiParent
    else
        elevate()
        screenGui.Parent = CoreGui
    end
end

local THEME = {
    bg = Color3.fromRGB(18, 20, 27),
    card = Color3.fromRGB(25, 29, 39),
    border = Color3.fromRGB(48, 56, 76),
    text = Color3.fromRGB(236, 240, 248),
    muted = Color3.fromRGB(152, 162, 184),
    accent = Color3.fromRGB(56, 189, 126),
    blue = Color3.fromRGB(59, 130, 246),
    amber = Color3.fromRGB(245, 158, 11),
    red = Color3.fromRGB(220, 68, 68),
    btnIdle = Color3.fromRGB(36, 42, 56),
}

local function addCorner(inst: GuiObject, radius: number)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = inst
end

local function addStroke(inst: GuiObject, color: Color3, thickness: number?)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
end

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.fromOffset(348, 434)
mainFrame.Position = UDim2.new(0, 24, 0.5, -217)
mainFrame.BackgroundColor3 = THEME.bg
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.Parent = screenGui
addCorner(mainFrame, 10)
addStroke(mainFrame, THEME.border, 1.2)

-- Mini Pill (saat di-minimize)
local miniFrame = Instance.new("Frame")
miniFrame.Name = "MiniFrame"
miniFrame.Size = UDim2.fromOffset(210, 36)
miniFrame.Position = mainFrame.Position
miniFrame.BackgroundColor3 = THEME.bg
miniFrame.BorderSizePixel = 0
miniFrame.Active = true
miniFrame.Draggable = true
miniFrame.Visible = false
miniFrame.Parent = screenGui
addCorner(miniFrame, 8)
addStroke(miniFrame, THEME.border, 1.2)

local miniStartBtn = Instance.new("TextButton", miniFrame)
miniStartBtn.Size = UDim2.new(1, -44, 1, -8)
miniStartBtn.Position = UDim2.fromOffset(6, 4)
miniStartBtn.BackgroundColor3 = THEME.accent
miniStartBtn.Text = "🧪 CHEM: ▶ MULAI"
miniStartBtn.TextColor3 = Color3.new(1, 1, 1)
miniStartBtn.Font = Enum.Font.GothamBold
miniStartBtn.TextSize = 11
addCorner(miniStartBtn, 6)

local miniExpandBtn = Instance.new("TextButton", miniFrame)
miniExpandBtn.Size = UDim2.fromOffset(28, 28)
miniExpandBtn.Position = UDim2.new(1, -34, 0, 4)
miniExpandBtn.BackgroundColor3 = THEME.btnIdle
miniExpandBtn.Text = "⤢"
miniExpandBtn.TextColor3 = THEME.text
miniExpandBtn.Font = Enum.Font.GothamBold
miniExpandBtn.TextSize = 13
addCorner(miniExpandBtn, 6)

-- Header Bar
local header = Instance.new("Frame", mainFrame)
header.Size = UDim2.new(1, 0, 0, 38)
header.BackgroundColor3 = THEME.card
header.BorderSizePixel = 0
addCorner(header, 10)

local headerCover = Instance.new("Frame", header)
headerCover.Size = UDim2.new(1, 0, 0, 10)
headerCover.Position = UDim2.new(0, 0, 1, -10)
headerCover.BackgroundColor3 = THEME.card
headerCover.BorderSizePixel = 0

local titleLbl = Instance.new("TextLabel", header)
titleLbl.Size = UDim2.new(1, -82, 1, 0)
titleLbl.Position = UDim2.fromOffset(12, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "🧪 AUTO HARVEST CHEM (v310)"
titleLbl.TextColor3 = THEME.text
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 13

local minBtn = Instance.new("TextButton", header)
minBtn.Size = UDim2.fromOffset(26, 24)
minBtn.Position = UDim2.new(1, -60, 0, 7)
minBtn.BackgroundColor3 = THEME.btnIdle
minBtn.Text = "—"
minBtn.TextColor3 = THEME.text
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 12
addCorner(minBtn, 5)

local closeBtn = Instance.new("TextButton", header)
closeBtn.Size = UDim2.fromOffset(26, 24)
closeBtn.Position = UDim2.new(1, -30, 0, 7)
closeBtn.BackgroundColor3 = Color3.fromRGB(165, 48, 48)
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 11
addCorner(closeBtn, 5)

-- Status & Radar Card
local statusCard = Instance.new("Frame", mainFrame)
statusCard.Size = UDim2.new(1, -20, 0, 100)
statusCard.Position = UDim2.fromOffset(10, 46)
statusCard.BackgroundColor3 = THEME.card
statusCard.BorderSizePixel = 0
addCorner(statusCard, 8)
addStroke(statusCard, THEME.border, 1)

local statusLbl = Instance.new("TextLabel", statusCard)
statusLbl.Size = UDim2.new(1, -16, 0, 20)
statusLbl.Position = UDim2.fromOffset(8, 6)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "Status: Siap memanen Science Station"
statusLbl.TextColor3 = THEME.accent
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11
statusLbl.TextTruncate = Enum.TextTruncate.AtEnd

local worldStatsLbl = Instance.new("TextLabel", statusCard)
worldStatsLbl.Size = UDim2.new(1, -16, 0, 18)
worldStatsLbl.Position = UDim2.fromOffset(8, 27)
worldStatsLbl.BackgroundTransparency = 1
worldStatsLbl.Text = "World: - | Ready: 0 | Cooldown: 0 | Panen: 0"
worldStatsLbl.TextColor3 = THEME.text
worldStatsLbl.TextXAlignment = Enum.TextXAlignment.Left
worldStatsLbl.Font = Enum.Font.Gotham
worldStatsLbl.TextSize = 11

local reachLbl = Instance.new("TextLabel", statusCard)
reachLbl.Size = UDim2.new(1, -16, 0, 44)
reachLbl.Position = UDim2.fromOffset(8, 48)
reachLbl.BackgroundTransparency = 1
reachLbl.TextWrapped = true
reachLbl.TextYAlignment = Enum.TextYAlignment.Top
reachLbl.Text = "Memeriksa jangkauan pukulan (punchRange)..."
reachLbl.TextColor3 = THEME.muted
reachLbl.TextXAlignment = Enum.TextXAlignment.Left
reachLbl.Font = Enum.Font.Gotham
reachLbl.TextSize = 10

-- Section: Pilihan Jeda Pukul (Spec 4)
local delayCard = Instance.new("Frame", mainFrame)
delayCard.Size = UDim2.new(1, -20, 0, 114)
delayCard.Position = UDim2.fromOffset(10, 154)
delayCard.BackgroundColor3 = THEME.card
delayCard.BorderSizePixel = 0
addCorner(delayCard, 8)
addStroke(delayCard, THEME.border, 1)

local delayTitle = Instance.new("TextLabel", delayCard)
delayTitle.Size = UDim2.new(1, -16, 0, 18)
delayTitle.Position = UDim2.fromOffset(8, 6)
delayTitle.BackgroundTransparency = 1
delayTitle.Text = "⏱️ PILIHAN JEDA PUKUL (PUNCH DELAY)"
delayTitle.TextColor3 = THEME.text
delayTitle.TextXAlignment = Enum.TextXAlignment.Left
delayTitle.Font = Enum.Font.GothamBold
delayTitle.TextSize = 11

local presetRow = Instance.new("Frame", delayCard)
presetRow.Size = UDim2.new(1, -16, 0, 38)
presetRow.Position = UDim2.fromOffset(8, 28)
presetRow.BackgroundTransparency = 1

local presetButtons: { { btn: TextButton, value: number } } = {}
for i, preset in ipairs(PRESET_DELAYS) do
    local wFrac = 1 / #PRESET_DELAYS
    local btn = Instance.new("TextButton", presetRow)
    btn.Size = UDim2.new(wFrac, -4, 1, 0)
    btn.Position = UDim2.new((i - 1) * wFrac, 2, 0, 0)
    btn.BackgroundColor3 = THEME.btnIdle
    btn.Text = preset.label
    btn.TextColor3 = THEME.text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 10
    addCorner(btn, 6)
    table.insert(presetButtons, { btn = btn, value = preset.value })
end

local fineRow = Instance.new("Frame", delayCard)
fineRow.Size = UDim2.new(1, -16, 0, 26)
fineRow.Position = UDim2.fromOffset(8, 70)
fineRow.BackgroundTransparency = 1

local delayMinusBtn = Instance.new("TextButton", fineRow)
delayMinusBtn.Size = UDim2.fromOffset(34, 24)
delayMinusBtn.Position = UDim2.fromOffset(0, 1)
delayMinusBtn.BackgroundColor3 = THEME.btnIdle
delayMinusBtn.Text = "−"
delayMinusBtn.TextColor3 = THEME.text
delayMinusBtn.Font = Enum.Font.GothamBold
delayMinusBtn.TextSize = 14
addCorner(delayMinusBtn, 5)

local delayValLbl = Instance.new("TextLabel", fineRow)
delayValLbl.Size = UDim2.new(1, -76, 1, 0)
delayValLbl.Position = UDim2.fromOffset(38, 0)
delayValLbl.BackgroundTransparency = 1
delayValLbl.Text = "Jeda Aktif: 0.28s"
delayValLbl.TextColor3 = THEME.amber
delayValLbl.Font = Enum.Font.GothamBold
delayValLbl.TextSize = 11

local delayPlusBtn = Instance.new("TextButton", fineRow)
delayPlusBtn.Size = UDim2.fromOffset(34, 24)
delayPlusBtn.Position = UDim2.new(1, -34, 0, 1)
delayPlusBtn.BackgroundColor3 = THEME.btnIdle
delayPlusBtn.Text = "+"
delayPlusBtn.TextColor3 = THEME.text
delayPlusBtn.Font = Enum.Font.GothamBold
delayPlusBtn.TextSize = 14
addCorner(delayPlusBtn, 5)

local delayNoteLbl = Instance.new("TextLabel", delayCard)
delayNoteLbl.Size = UDim2.new(1, -16, 0, 14)
delayNoteLbl.Position = UDim2.fromOffset(8, 97)
delayNoteLbl.BackgroundTransparency = 1
delayNoteLbl.Text = "Limit cooldown resmi game (PUNCH_EVERY): 0.22s"
delayNoteLbl.TextColor3 = THEME.muted
delayNoteLbl.TextXAlignment = Enum.TextXAlignment.Left
delayNoteLbl.Font = Enum.Font.Gotham
delayNoteLbl.TextSize = 9

-- Section: Aksi Selesai & Keamanan (Spec 3)
local optCard = Instance.new("Frame", mainFrame)
optCard.Size = UDim2.new(1, -20, 0, 96)
optCard.Position = UDim2.fromOffset(10, 276)
optCard.BackgroundColor3 = THEME.card
optCard.BorderSizePixel = 0
addCorner(optCard, 8)
addStroke(optCard, THEME.border, 1)

local finishTitle = Instance.new("TextLabel", optCard)
finishTitle.Size = UDim2.new(1, -16, 0, 16)
finishTitle.Position = UDim2.fromOffset(8, 6)
finishTitle.BackgroundTransparency = 1
finishTitle.Text = "🏁 JIKA SEMUA SCIENCE STATION SUDAH HABIS:"
finishTitle.TextColor3 = THEME.text
finishTitle.TextXAlignment = Enum.TextXAlignment.Left
finishTitle.Font = Enum.Font.GothamBold
finishTitle.TextSize = 10

local finishStandbyBtn = Instance.new("TextButton", optCard)
finishStandbyBtn.Size = UDim2.new(0.5, -11, 0, 28)
finishStandbyBtn.Position = UDim2.fromOffset(8, 26)
finishStandbyBtn.BackgroundColor3 = THEME.accent
finishStandbyBtn.Text = "🛑 Standby Diam"
finishStandbyBtn.TextColor3 = Color3.new(1, 1, 1)
finishStandbyBtn.Font = Enum.Font.GothamBold
finishStandbyBtn.TextSize = 10
addCorner(finishStandbyBtn, 6)

local finishRespawnBtn = Instance.new("TextButton", optCard)
finishRespawnBtn.Size = UDim2.new(0.5, -11, 0, 28)
finishRespawnBtn.Position = UDim2.new(0.5, 3, 0, 26)
finishRespawnBtn.BackgroundColor3 = THEME.btnIdle
finishRespawnBtn.Text = "💀 Auto Respawn"
finishRespawnBtn.TextColor3 = THEME.text
finishRespawnBtn.Font = Enum.Font.GothamBold
finishRespawnBtn.TextSize = 10
addCorner(finishRespawnBtn, 6)

local staffGuardBtn = Instance.new("TextButton", optCard)
staffGuardBtn.Size = UDim2.new(0.5, -11, 0, 26)
staffGuardBtn.Position = UDim2.fromOffset(8, 62)
staffGuardBtn.BackgroundColor3 = THEME.blue
staffGuardBtn.Text = "🛡️ Staff Guard: ON"
staffGuardBtn.TextColor3 = Color3.new(1, 1, 1)
staffGuardBtn.Font = Enum.Font.GothamBold
staffGuardBtn.TextSize = 10
addCorner(staffGuardBtn, 6)

local strictReachBtn = Instance.new("TextButton", optCard)
strictReachBtn.Size = UDim2.new(0.5, -11, 0, 26)
strictReachBtn.Position = UDim2.new(0.5, 3, 0, 62)
strictReachBtn.BackgroundColor3 = THEME.blue
strictReachBtn.Text = "📏 Strict Reach: ON"
strictReachBtn.TextColor3 = Color3.new(1, 1, 1)
strictReachBtn.Font = Enum.Font.GothamBold
strictReachBtn.TextSize = 10
addCorner(strictReachBtn, 6)

-- Bottom Controls
local startBtn = Instance.new("TextButton", mainFrame)
startBtn.Size = UDim2.new(0.65, -14, 0, 40)
startBtn.Position = UDim2.fromOffset(10, 382)
startBtn.BackgroundColor3 = THEME.accent
startBtn.Text = "▶ MULAI HARVEST CHEM"
startBtn.TextColor3 = Color3.new(1, 1, 1)
startBtn.Font = Enum.Font.GothamBold
startBtn.TextSize = 12
addCorner(startBtn, 8)

local scanBtn = Instance.new("TextButton", mainFrame)
scanBtn.Size = UDim2.new(0.35, -10, 0, 40)
scanBtn.Position = UDim2.new(0.65, 0, 0, 382)
scanBtn.BackgroundColor3 = THEME.blue
scanBtn.Text = "🔍 Scan Info"
scanBtn.TextColor3 = Color3.new(1, 1, 1)
scanBtn.Font = Enum.Font.GothamBold
scanBtn.TextSize = 11
addCorner(scanBtn, 8)

-- =========================================================================
-- 🔄 UI REFRESH FUNCTIONS
-- =========================================================================
local function refreshDelayUI()
    State.punchDelay = math.clamp(math.round(State.punchDelay * 100) / 100, 0.22, 1.50)
    local speedTag = if State.punchDelay <= 0.25 then "Cepat" elseif State.punchDelay <= 0.32 then "Normal" elseif State.punchDelay <= 0.42 then "Santai" else "Aman"
    delayValLbl.Text = string.format("Jeda Aktif: %.2fs (%s)", State.punchDelay, speedTag)

    for _, item in ipairs(presetButtons) do
        local isMatch = math.abs(item.value - State.punchDelay) < 0.005
        item.btn.BackgroundColor3 = if isMatch then THEME.amber else THEME.btnIdle
        item.btn.TextColor3 = if isMatch then Color3.fromRGB(20, 20, 20) else THEME.text
    end
end

local function refreshOptionsUI()
    if State.finishMode == "standby" then
        finishStandbyBtn.BackgroundColor3 = THEME.accent
        finishStandbyBtn.TextColor3 = Color3.new(1, 1, 1)
        finishRespawnBtn.BackgroundColor3 = THEME.btnIdle
        finishRespawnBtn.TextColor3 = THEME.text
    else
        finishStandbyBtn.BackgroundColor3 = THEME.btnIdle
        finishStandbyBtn.TextColor3 = THEME.text
        finishRespawnBtn.BackgroundColor3 = THEME.amber
        finishRespawnBtn.TextColor3 = Color3.fromRGB(20, 20, 20)
    end

    staffGuardBtn.Text = if State.staffGuard then "🛡️ Staff Guard: ON" else "🛡️ Staff Guard: OFF"
    staffGuardBtn.BackgroundColor3 = if State.staffGuard then THEME.blue else THEME.btnIdle

    strictReachBtn.Text = if State.strictReach then "📏 Strict Reach: ON" else "📏 Strict Reach: OFF"
    strictReachBtn.BackgroundColor3 = if State.strictReach then THEME.blue else THEME.btnIdle
end

local function setStatus(text: string, color: Color3?)
    State.lastStatus = text
    statusLbl.Text = "Status: " .. text
    statusLbl.TextColor3 = color or THEME.accent
end

local function refreshStatsAndReachUI()
    local gc, world = resolveEngines()
    local stats = scanWorldStations(gc, world)
    local wName = (world and world.name and world.name ~= "" and world.name) or "-"
    worldStatsLbl.Text = string.format(
        "World: %s | Siap: %d/%d | Dipanen: %d",
        tostring(wName),
        stats.ready,
        stats.total,
        State.harvestedCount
    )

    if not gc or not world then
        reachLbl.Text = "⏳ Menunggu masuk ke dalam World Growblox..."
        reachLbl.TextColor3 = THEME.muted
        return
    end

    local pr = getPunchRangeLive(gc)
    local tileSpan = math.floor(pr)
    if pr < 4.5 then
        reachLbl.Text = string.format(
            "⚠ Punch Range: %.1f tile (±%d tile)! Untuk ±4 tile, pakai 2 item +reach (mis. Farmer Aura + Cyclopean Visor / Demonic Crown).",
            pr,
            tileSpan
        )
        reachLbl.TextColor3 = THEME.amber
    else
        reachLbl.Text = string.format(
            "✅ Punch Range: %.1f tile (Jangkau ±%d kiri/kanan/atas/bawah) | Jarak platform OK (3 tile < 3.6 full jump).",
            pr,
            tileSpan
        )
        reachLbl.TextColor3 = THEME.accent
    end
end

local function refreshRunningButtons()
    if State.running then
        startBtn.Text = "⏹ STOP HARVEST"
        startBtn.BackgroundColor3 = THEME.red
        miniStartBtn.Text = "🧪 CHEM: ⏹ STOP"
        miniStartBtn.BackgroundColor3 = THEME.red
    else
        startBtn.Text = "▶ MULAI HARVEST CHEM"
        startBtn.BackgroundColor3 = THEME.accent
        miniStartBtn.Text = "🧪 CHEM: ▶ MULAI"
        miniStartBtn.BackgroundColor3 = THEME.accent
    end
end

-- =========================================================================
-- ⚡ CORE HARVEST, PORTAL & FULL-JUMP WORKER
-- =========================================================================
local function stopWorker(reasonMsg: string?, reasonColor: Color3?)
    elevate()
    State.running = false
    releaseJumpKey()
    if activeThread and activeThread ~= coroutine.running() then
        pcall(task.cancel, activeThread)
    end
    activeThread = nil
    pcall(refreshRunningButtons)
    if reasonMsg then
        pcall(setStatus, reasonMsg, reasonColor or THEME.muted)
    end
    pcall(refreshStatsAndReachUI)
end

local function performNaturalHarvestHit(gc: any, world: any, tx: number, ty: number): boolean
    if not gc or not world or type(gc.hit) ~= "function" then
        return false
    end
    local px = gc.px or 0
    local txCenter = tx + 0.5
    local tyCenter = ty + 0.5
    local newFacing = if txCenter < px then -1 else 1
    local now = os.clock()

    gc.facing = newFacing
    gc.action = {
        kind = "punch",
        t = now,
        x = txCenter,
        y = tyCenter,
        facing = newFacing,
    }
    if gc.stats and type(gc.stats.punches) == "number" then
        gc.stats.punches += 1
    end

    local ok = pcall(gc.hit, tx, ty)
    elevate()
    if ok then
        local idx = ty * (world.w or 100) + tx
        recentlyHitAt[idx] = now
        local cd = math.max(tonumber(gc.PUNCH_EVERY) or DEFAULT_PUNCH_EVERY, State.punchDelay)
        gc.nextAction = now + cd
        world.punchReady = now + cd
    end
    return ok
end

local function waitWhileBlockedOrPortal(gc: any, world: any): boolean
    while State.running do
        local hasStaff, staffName = checkStaffPresent()
        if hasStaff then
            stopWorker("🚨 STAFF TERDETEKSI: " .. tostring(staffName), THEME.red)
            return false
        end
        if not world or (world.w or 0) <= 0 or world.name == "" then
            stopWorker("⚠ Keluar dari world — bot berhenti", THEME.amber)
            return false
        end
        if gc.dead then
            setStatus("💀 Menunggu respawn...", THEME.amber)
            task.wait(0.25)
            continue
        end
        if world.doorZoom ~= nil then
            setStatus("🌀 Sedang warp via Blue Portal...", THEME.blue)
            task.wait(0.1)
            continue
        end
        if UserInputService:GetFocusedTextBox() ~= nil then
            setStatus("⏸ Pause: chat/textbox sedang aktif", THEME.amber)
            task.wait(0.15)
            continue
        end
        if gc.menuUI and type(gc.menuUI.blocking) == "function" then
            local okB, isBlocked = pcall(gc.menuUI.blocking)
            elevate()
            if okB and isBlocked then
                setStatus("⏸ Pause: tutup dialog/tas in-game", THEME.amber)
                task.wait(0.15)
                continue
            end
        end
        return true
    end
    return false
end

local function waitUntilGrounded(gc: any, world: any, timeoutSec: number): boolean
    local t0 = os.clock()
    local sawDoorZoom = world.doorZoom ~= nil
    while State.running and (os.clock() - t0) < timeoutSec do
        if world.doorZoom ~= nil then
            sawDoorZoom = true
            task.wait(0.05)
            continue
        end
        if gc.grounded and math.abs(gc.vy or 0) < 0.05 then
            return sawDoorZoom
        end
        RunService.Heartbeat:Wait()
    end
    return sawDoorZoom
end

local function performOneFullJumpUp(gc: any, world: any): (boolean, number, boolean)
    if not waitWhileBlockedOrPortal(gc, world) then
        return false, 0, false
    end

    waitUntilGrounded(gc, world, 1.4)
    if not State.running then return false, 0, false end

    local startPx = gc.px or 0
    local startPy = gc.py or 0
    local jumpKey = getJumpKeyCode(gc)

    setStatus("⬆️ 1x Full Jump ke platform atas...", THEME.blue)
    sendKeySafe(jumpKey, true)

    local enteredPortal = false
    local tStart = os.clock()
    local leftGround = false

    while State.running do
        RunService.Heartbeat:Wait()
        local elapsed = os.clock() - tStart
        local curPx = gc.px or startPx
        local curPy = gc.py or startPy
        local curVy = gc.vy or 0

        if world.doorZoom ~= nil or math.abs(curPx - startPx) >= 2.0 or math.abs(curPy - startPy) >= 4.2 then
            enteredPortal = true
            break
        end

        if not gc.grounded then
            leftGround = true
        end

        -- Tahan tombol lompat melewati puncak (vy >= 0) agar SHORT_JUMP_GRAV (2.6x) tidak aktif.
        if leftGround and elapsed >= 0.16 and curVy >= 0.2 and curPy < startPy - 0.5 then
            break
        end

        if elapsed >= 0.52 then
            break
        end
    end

    sendKeySafe(jumpKey, false)
    State.jumpsCount += 1

    if not State.running then
        return false, 0, enteredPortal
    end

    -- Tunggu selesai zoom portal (doorZoom = EXIT_TIME 0.45s) lalu tunggu server reply UseDoor -> goTo()
    if enteredPortal or world.doorZoom ~= nil then
        enteredPortal = true
        local zoomWaitStart = os.clock()
        while State.running and world.doorZoom ~= nil and (os.clock() - zoomWaitStart) < 1.5 do
            setStatus("🌀 Warp Blue Portal (zoom)...", THEME.blue)
            task.wait(0.04)
        end

        local tpWaitStart = os.clock()
        while State.running and (os.clock() - tpWaitStart) < 1.8 do
            local curPx = gc.px or startPx
            local curPy = gc.py or startPy
            if math.abs(curPx - startPx) >= 2.0 or math.abs(curPy - startPy) >= 3.0 then
                break
            end
            setStatus("🌀 Menunggu teleport portal dari server...", THEME.blue)
            task.wait(0.04)
        end
    end

    local latePortal = waitUntilGrounded(gc, world, 1.8)
    if latePortal then
        enteredPortal = true
        local tpWaitLate = os.clock()
        while State.running and (os.clock() - tpWaitLate) < 1.5 do
            if math.abs((gc.px or startPx) - startPx) >= 2.0 or math.abs((gc.py or startPy) - startPy) >= 3.0 then
                break
            end
            task.wait(0.04)
        end
        waitUntilGrounded(gc, world, 1.5)
    end

    if math.abs((gc.px or startPx) - startPx) >= 2.0 or math.abs((gc.py or startPy) - startPy) >= 4.2 then
        enteredPortal = true
    end

    if enteredPortal then
        State.portalsCount += 1
    end

    task.wait(0.10) -- jeda singkat stabil sebelum mulai scan/pukul platform baru
    local deltaUp = startPy - (gc.py or startPy)
    return true, deltaUp, enteredPortal
end

local function triggerFinishBehavior(gc: any)
    elevate()
    if State.finishMode == "respawn" then
        setStatus("💀 Semua terpanen! Menjalankan Auto Respawn...", THEME.amber)
        if gc then
            if type(gc.die) == "function" and not gc.dead then
                pcall(gc.die)
                elevate()
                local w0 = os.clock()
                while gc.dead and (os.clock() - w0) < 3.5 do
                    task.wait(0.1)
                end
            elseif type(gc.respawn) == "function" then
                pcall(gc.respawn)
                elevate()
            end
        end
        stopWorker(string.format("✅ Selesai (%d chem) & Respawn!", State.harvestedCount), THEME.accent)
    else
        stopWorker(string.format("✅ Selesai (%d chem) — Standby Diam!", State.harvestedCount), THEME.accent)
    end
end

local function startWorker()
    elevate()
    if State.running then return end
    local gc, world = resolveEngines()
    if not gc or not world or not world.fg or (world.w or 0) <= 0 or world.name == "" then
        setStatus("❌ Masuk ke world dulu sebelum mulai!", THEME.red)
        return
    end

    local hasStaff, staffName = checkStaffPresent()
    if hasStaff then
        setStatus("🚨 Ada Staff di world: " .. tostring(staffName), THEME.red)
        return
    end

    State.running = true
    State.stopReason = ""
    pcall(refreshRunningButtons)

    activeThread = task.spawn(function()
        elevate()
        local stagnantJumps = 0

        while State.running do
            elevate()
            gc, world = resolveEngines()
            if not waitWhileBlockedOrPortal(gc, world) then
                break
            end

            -- Pastikan sudah menapak dulu agar pukulan & koordinat konsisten
            waitUntilGrounded(gc, world, 1.2)
            if not State.running then break end

            local targets, punchRange, nearOutOfReach = getReachableReadyStations(gc, world)
            if #targets > 0 then
                stagnantJumps = 0
                local t = targets[1]

                -- Hormati cooldown native world.punchReady
                local now = os.clock()
                local readyAt = math.max(tonumber(world.punchReady) or 0, tonumber(gc.nextAction) or 0)
                if readyAt > now then
                    task.wait(readyAt - now)
                end
                if not State.running or not waitWhileBlockedOrPortal(gc, world) then
                    break
                end

                if isStationReadyAt(gc, world, t.x, t.y, world.w or 100, true) then
                    setStatus(string.format("🧪 Panen (%d, %d) | Sisa sekitar: %d", t.x, t.y, #targets), THEME.accent)
                    if performNaturalHarvestHit(gc, world, t.x, t.y) then
                        State.harvestedCount += 1
                    end
                    pcall(refreshStatsAndReachUI)

                    local waitDur = math.max(DEFAULT_PUNCH_EVERY, State.punchDelay)
                    task.wait(waitDur)
                else
                    task.wait(0.03)
                end
            else
                -- Tidak ada lagi yang ready di jangkauan lantai ini: cek total di seluruh world
                local wStats = scanWorldStations(gc, world)
                pcall(refreshStatsAndReachUI)

                if wStats.ready == 0 then
                    triggerFinishBehavior(gc)
                    break
                end

                if nearOutOfReach and punchRange < 4.5 then
                    setStatus(string.format("⚠ Reach %.1f: sisi ±4 terlewat, naik platform...", punchRange), THEME.amber)
                end

                -- Masih ada ready di world -> 1x Full Jump lurus ke atas (platform atas / Blue Portal)
                local okJump, deltaUp, enteredPortal = performOneFullJumpUp(gc, world)
                if not okJump or not State.running then
                    break
                end

                if enteredPortal or deltaUp >= 0.8 then
                    stagnantJumps = 0
                else
                    stagnantJumps += 1
                    if stagnantJumps >= 4 then
                        stopWorker("⚠️ 4x lompat tidak naik/portal — berhenti demi keamanan", THEME.amber)
                        break
                    end
                end
            end
        end

        releaseJumpKey()
    end)
end

-- =========================================================================
-- 🔗 UI EVENTS & STAFF LISTENER
-- =========================================================================
for _, preset in ipairs(presetButtons) do
    preset.btn.MouseButton1Click:Connect(function()
        elevate()
        State.punchDelay = preset.value
        refreshDelayUI()
    end)
end

delayMinusBtn.MouseButton1Click:Connect(function()
    elevate()
    State.punchDelay = math.max(0.22, State.punchDelay - 0.02)
    refreshDelayUI()
end)

delayPlusBtn.MouseButton1Click:Connect(function()
    elevate()
    State.punchDelay = math.min(1.50, State.punchDelay + 0.02)
    refreshDelayUI()
end)

finishStandbyBtn.MouseButton1Click:Connect(function()
    elevate()
    State.finishMode = "standby"
    refreshOptionsUI()
end)

finishRespawnBtn.MouseButton1Click:Connect(function()
    elevate()
    State.finishMode = "respawn"
    refreshOptionsUI()
end)

staffGuardBtn.MouseButton1Click:Connect(function()
    elevate()
    State.staffGuard = not State.staffGuard
    refreshOptionsUI()
end)

strictReachBtn.MouseButton1Click:Connect(function()
    elevate()
    State.strictReach = not State.strictReach
    refreshOptionsUI()
    refreshStatsAndReachUI()
end)

local function toggleRunning()
    elevate()
    if State.running then
        stopWorker("Dihentikan oleh pengguna", THEME.muted)
    else
        startWorker()
    end
end

startBtn.MouseButton1Click:Connect(toggleRunning)
miniStartBtn.MouseButton1Click:Connect(toggleRunning)

scanBtn.MouseButton1Click:Connect(function()
    elevate()
    refreshStatsAndReachUI()
    setStatus("Scan world selesai diperbarui", THEME.blue)
end)

local function setMinimized(minimized: boolean)
    elevate()
    State.minimized = minimized
    if minimized then
        miniFrame.Position = mainFrame.Position
        mainFrame.Visible = false
        miniFrame.Visible = true
    else
        mainFrame.Position = miniFrame.Position
        miniFrame.Visible = false
        mainFrame.Visible = true
    end
end

minBtn.MouseButton1Click:Connect(function() setMinimized(true) end)
miniExpandBtn.MouseButton1Click:Connect(function() setMinimized(false) end)

local function cleanupAll()
    elevate()
    State.running = false
    pcall(releaseJumpKey)
    pcall(stopWorker, nil, nil)
    for _, conn in ipairs(connections) do
        pcall(function() conn:Disconnect() end)
    end
    connections = {}
    if screenGui then
        pcall(function() screenGui:Destroy() end)
    end
end

closeBtn.MouseButton1Click:Connect(cleanupAll)
genv.AutoHarvestChem_Cleanup = cleanupAll
if type(shared) == "table" then
    shared.AutoHarvestChem_Cleanup = cleanupAll
end

-- Real-Time Staff Join Listener
local paConn = Players.PlayerAdded:Connect(function(player)
    elevate()
    task.wait(0.35)
    if State.running and State.staffGuard and isStaffPlayer(player) then
        stopWorker("🚨 STAFF MASUK WORLD: " .. player.Name, THEME.red)
    end
end)
table.insert(connections, paConn)

-- Periodic UI Radar Refresh saat Idle / Jalan
task.spawn(function()
    elevate()
    while screenGui and screenGui.Parent do
        elevate()
        pcall(refreshStatsAndReachUI)
        task.wait(2.0)
    end
end)

-- Init UI
elevate()
refreshDelayUI()
refreshOptionsUI()
refreshRunningButtons()
refreshStatsAndReachUI()
