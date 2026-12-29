-- =========================================================================
-- CHEM HUB : Auto Harvest + Auto Collect & Deposit Chemical (Growblox)
-- Tab 1 = Panen (auto harvest), Tab 2 = Collect (collect & deposit).
-- Hanya satu fitur yang bisa berjalan pada satu waktu.
-- =========================================================================
if not game:IsLoaded() then
    game.Loaded:Wait()
end

local UNIVERSE = { [10773501077] = true, [10793936695] = true }
local PLACE = { [112863874972771] = true, [113448687145837] = true }
if not UNIVERSE[game.GameId] and not PLACE[game.PlaceId] then
    return
end

-- ===================== MODUL 1: AUTO HARVEST =====================
local function loadHarvest(hub)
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
    bg = Color3.fromRGB(15, 19, 28),
    card = Color3.fromRGB(22, 28, 40),
    border = Color3.fromRGB(48, 61, 86),
    text = Color3.fromRGB(236, 240, 248),
    muted = Color3.fromRGB(152, 162, 184),
    accent = Color3.fromRGB(56, 189, 126),
    blue = Color3.fromRGB(59, 130, 246),
    amber = Color3.fromRGB(245, 158, 11),
    red = Color3.fromRGB(220, 68, 68),
    btnIdle = Color3.fromRGB(38, 47, 66),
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

    hub.stopOthers("harvest")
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

return {
    gui = screenGui, main = mainFrame, mini = miniFrame, header = header,
    toggle = toggleRunning, cleanup = cleanupAll,
    isRunning = function() return State.running end,
    stop = function() stopWorker("Dihentikan: fitur lain dijalankan", THEME.muted) end,
}
end

-- ===================== MODUL 2: AUTO COLLECT =====================
local function loadCollect(hub)
-- collect_chem.luau
-- Auto Collect & Deposit Chemical (Science Station) untuk Growblox
-- Fitur utama:
--   1. Display Box Auto-Take Guard: wrap World.displayTake + shield d.tried agar isi box tidak tersedot balik saat lewat.
--   2. Velocity-Braked Antigravity Movement: baca gc.vx/vy & AIR_DECEL agar gerak presisi tanpa licin / overshoot.
--   3. Vertical Lane Sweep (default Top-Down, opsi Snake): sapu bersih 3 tile per pass dari atas ke bawah, skip kolom kosong.
--   4. Trigger Drop All: begitu 1 chem >= 200, respawn -> setor semua R/G/B/Y/P (bawah->atas, selesai tepat di bawah Air Vent) -> BP 0 -> lanjut lane terakhir.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local VALID_UNIVERSE: { [number]: boolean } = {
	[10773501077] = true,
	[10793936695] = true,
}
local VALID_PLACE: { [number]: boolean } = {
	[112863874972771] = true,
	[113448687145837] = true,
}
if not VALID_UNIVERSE[game.GameId] and not VALID_PLACE[game.PlaceId] then
	return
end

local genv: { [string]: any } = if type(getgenv) == "function" then getgenv() else _G
local setIdFn: any = if type(setthreadidentity) == "function"
	then setthreadidentity
	elseif type(setidentity) == "function" then setidentity
	elseif type(setthreadcaps) == "function" then setthreadcaps
	else nil

local function elevate()
	if setIdFn then
		pcall(setIdFn, 8)
	end
end
elevate()

if type(genv._collectChemCleanup) == "function" then
	pcall(genv._collectChemCleanup)
elseif type(shared) == "table" and type(shared._collectChemCleanup) == "function" then
	pcall(shared._collectChemCleanup)
end

local filterGcFn: any = if type(filtergc) == "function" then filtergc else nil
local getGcFn: any = if type(getgc) == "function" then getgc else nil
local getConnsFn: any = if type(getconnections) == "function" then getconnections else nil
local getHuiFn: any = if type(gethui) == "function" then gethui else nil
local isLClosureFn: any = if type(islclosure) == "function" then islclosure else nil
local dbgTbl: any = debug
local getUpvalsFn: any = (dbgTbl and dbgTbl.getupvalues) or rawget(genv, "getupvalues")
local getInfoFn: any = (dbgTbl and dbgTbl.getinfo) or rawget(genv, "getinfo")

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local okVim, VirtualInputManager: any = pcall(function()
	return game:GetService("VirtualInputManager")
end)
if not okVim then
	VirtualInputManager = nil
end

local okVu, VirtualUser: any = pcall(function()
	return game:GetService("VirtualUser")
end)
if not okVu then
	VirtualUser = nil
end

local okCg, CoreGui: any = pcall(function()
	return game:GetService("CoreGui")
end)
if not okCg then
	CoreGui = nil
end

local lp: Player? = Players.LocalPlayer or Players:GetPlayers()[1]
while not lp do
	Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
	lp = Players.LocalPlayer or Players:GetPlayers()[1]
end

local function clearOldGui()
	elevate()
	local roots: { Instance } = {}
	if getHuiFn then
		local okH, hui = pcall(getHuiFn)
		if okH and typeof(hui) == "Instance" then
			table.insert(roots, hui)
		end
	end
	local pGui = lp and lp:FindFirstChild("PlayerGui")
	if pGui then
		table.insert(roots, pGui)
	end
	if CoreGui then
		table.insert(roots, CoreGui)
	end
	for _, parent in ipairs(roots) do
		pcall(function()
			for _, ch in ipairs(parent:GetChildren()) do
				if ch:IsA("ScreenGui") and ch.Name == "CollectChemGui" then
					ch:Destroy()
				end
			end
		end)
	end
end
clearOldGui()

-- Konstanta item & parameter sweep
local DISPLAY_BOX_ID = 1422
local ANTIGRAV_ID = 4992
local AIR_VENT_ID = 2810
local CHECKPOINT_ID = 410
local MAX_STACK = 200
local MAX_TAKE_DIST = 1.85 -- Aman di bawah batas magnet server (1.95 tile di put_and_break)
local MAX_INFLIGHT_TAKES = 16
local TAKE_RETRY_COOLDOWN = 0.20

local BASE_CHEMS = {
	{ id = 916, short = "R", name = "Chemical R", color = Color3.fromRGB(239, 68, 68) },
	{ id = 914, short = "G", name = "Chemical G", color = Color3.fromRGB(34, 197, 94) },
	{ id = 920, short = "B", name = "Chemical B", color = Color3.fromRGB(59, 130, 246) },
	{ id = 924, short = "Y", name = "Chemical Y", color = Color3.fromRGB(245, 188, 36) },
	{ id = 918, short = "P", name = "Chemical P", color = Color3.fromRGB(236, 72, 153) },
}

local BASE_CHEM_SET: { [number]: boolean } = {}
for _, info in ipairs(BASE_CHEMS) do
	BASE_CHEM_SET[info.id] = true
end

type SpotInfo = {
	x: number,
	y: number,
	manual: boolean,
}

local cfg = {
	running = false,
	phase = "IDLE",
	dropTrigger = 200,
	sweepMode = "topdown", -- "topdown" (selalu atas->bawah) | "snake" (atas->bawah lalu bawah->atas)
	laneWidth = 3, -- 3 tile per pass (x-1, x, x+1) | 2 tile untuk overlap ekstra rapat
	assistTake = true,
	skipStorageRoom = true,
	requireAntiGrav = true,
	modGuard = true,
	dropCycles = 0,
	collectedTotal = 0,
	droppedTotal = 0,
	resumeLaneIdx = nil :: number?,
	lastDirDown = true,
	minimized = false,
}

local scriptAlive = true
local activeThread: thread? = nil
local conns: { RBXScriptConnection } = {}
local playerWatchConns: { [Player]: { RBXScriptConnection } } = {}
local dropSpots: { [number]: SpotInfo } = {}
local lastWorldName = ""
local spotUiRefs: { [number]: { posLbl: TextLabel, setBtn: TextButton } } = {}
local chemPillRefs: { [number]: TextLabel } = {}
local takeCooldown: { [number]: number } = {}
local inFlightTakes = 0
local heldKeys: { [Enum.KeyCode]: boolean } = {}

local cachedRoom = {
	valid = false,
	minX = 0,
	maxX = 8,
	minY = 43,
	maxY = 53,
	exitX = 4,
	exitY = 43,
	upVentX = 4,
	upVentY = 49,
	cpX = 4,
	cpY = 45,
}

local function trackConn(c: RBXScriptConnection): RBXScriptConnection
	table.insert(conns, c)
	return c
end

local function isTrackedChem(id: any): boolean
	return type(id) == "number" and BASE_CHEM_SET[id] == true
end

local function getTrackedChemList(): { number }
	local list: { number } = {}
	for _, info in ipairs(BASE_CHEMS) do
		table.insert(list, info.id)
	end
	return list
end

local lastKeyPulseAt: { [Enum.KeyCode]: number } = {}

-- Input keyboard helper (sinkron dgn UIS:IsKeyDown agar tidak nyangkut saat alt-tab / focus berubah)
local function setKey(kc: Enum.KeyCode, isDown: boolean)
	local actualDown = UserInputService:IsKeyDown(kc)
	if isDown then
		if heldKeys[kc] == true and actualDown then
			return
		end
		local now = os.clock()
		if heldKeys[kc] == true and not actualDown and (now - (lastKeyPulseAt[kc] or 0)) < 0.06 then
			return
		end
		elevate()
		heldKeys[kc] = true
		lastKeyPulseAt[kc] = now
		if VirtualInputManager then
			pcall(function()
				VirtualInputManager:SendKeyEvent(true, kc, false, game)
			end)
		end
	else
		if heldKeys[kc] ~= true and not actualDown then
			return
		end
		elevate()
		heldKeys[kc] = nil
		lastKeyPulseAt[kc] = nil
		if VirtualInputManager then
			pcall(function()
				VirtualInputManager:SendKeyEvent(false, kc, false, game)
			end)
		end
	end
end

local function releaseAllKeys()
	local toRelease: { Enum.KeyCode } = {}
	for kc, active in pairs(heldKeys) do
		if active then
			table.insert(toRelease, kc)
		end
	end
	for _, kc in ipairs(toRelease) do
		setKey(kc, false)
	end
end

trackConn(UserInputService.WindowFocusReleased:Connect(function()
	table.clear(heldKeys)
	table.clear(lastKeyPulseAt)
end))
trackConn(UserInputService.WindowFocused:Connect(function()
	table.clear(heldKeys)
	table.clear(lastKeyPulseAt)
end))

local function keyCodeFromSetting(val: any, fallback: Enum.KeyCode): Enum.KeyCode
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
	return fallback
end

local function getMoveKeys(gc: any): (Enum.KeyCode, Enum.KeyCode, Enum.KeyCode, Enum.KeyCode)
	local s = gc and type(gc.settings) == "table" and gc.settings or nil
	local kL = keyCodeFromSetting(s and s.keyLeft, Enum.KeyCode.A)
	local kR = keyCodeFromSetting(s and s.keyRight, Enum.KeyCode.D)
	local kJ = keyCodeFromSetting(s and s.keyJump, Enum.KeyCode.W)
	local kD = keyCodeFromSetting(s and s.keyDown, Enum.KeyCode.S)
	return kL, kR, kJ, kD
end

local function setupAntiAfk()
	if not lp then
		return
	end
	if getConnsFn then
		pcall(function()
			for _, c in ipairs(getConnsFn((lp :: Player).Idled)) do
				if c and c.Disable then
					c:Disable()
				elseif c and c.Disconnect then
					c:Disconnect()
				end
			end
		end)
	end
	trackConn((lp :: Player).Idled:Connect(function()
		elevate()
		if VirtualUser then
			pcall(function()
				VirtualUser:CaptureController()
				local cam = Workspace.CurrentCamera
				local cf = cam and cam.CFrame or CFrame.new()
				VirtualUser:Button2Down(Vector2.new(0, 0), cf)
				task.wait(0.04)
				VirtualUser:Button2Up(Vector2.new(0, 0), cf)
			end)
		end
	end))
end
setupAntiAfk()

-- Engine resolver (cross-executor fallback)
local GameController: any = nil
local World: any = nil
local Roles: any = nil
local lastFallbackGcAt = 0

local function safeUpvalues(fn: any): { [any]: any }
	if type(fn) ~= "function" or not getUpvalsFn then
		return {}
	end
	if isLClosureFn and not isLClosureFn(fn) then
		return {}
	end
	local ok, ups = pcall(getUpvalsFn, fn)
	if ok and type(ups) == "table" then
		return ups
	end
	return {}
end

local function scanFromConns(): (any, any)
	if not getConnsFn then
		return nil, nil
	end
	local fGc, fW = nil, nil
	pcall(function()
		for _, c in ipairs(getConnsFn(RunService.RenderStepped)) do
			local fn = c and c.Function
			if type(fn) == "function" then
				for _, up in pairs(safeUpvalues(fn)) do
					if type(up) == "table" then
						if rawget(up, "world") and rawget(up, "inv") and rawget(up, "Items") then
							fGc = up
							fW = rawget(up, "world")
							return
						elseif rawget(up, "fg") and rawget(up, "bg") and rawget(up, "takeDrop") then
							fW = up
						end
					elseif type(up) == "function" then
						for _, sub in pairs(safeUpvalues(up)) do
							if type(sub) == "table" and rawget(sub, "world") and rawget(sub, "inv") then
								fGc = sub
								fW = rawget(sub, "world")
								return
							end
						end
					end
				end
			end
		end
	end)
	return fGc, fW
end

local function resolveEngines(): (any, any)
	elevate()
	if GameController and World and rawget(World, "fg") and rawget(GameController, "inv") and Roles then
		return GameController, World
	end

	if filterGcFn then
		if not GameController then
			pcall(function()
				local m = filterGcFn("table", { Keys = { "world", "hit", "px", "py", "inv" } }, true)
				if type(m) == "table" and rawget(m, "world") and rawget(m, "inv") then
					GameController = m
					World = rawget(m, "world")
				end
			end)
		end
		if not World then
			pcall(function()
				local m = filterGcFn("table", { Keys = { "fg", "bg", "displays", "takeDrop" } }, true)
				if type(m) == "table" and rawget(m, "fg") then
					World = m
				end
			end)
		end
		if not Roles then
			pcall(function()
				local m = filterGcFn("table", { Keys = { "isStaff", "isModerator", "isDeveloper" } }, true)
				if type(m) == "table" then
					Roles = m
				end
			end)
		end
	end

	if not GameController or not World then
		local cGc, cW = scanFromConns()
		if cGc and not GameController then
			GameController = cGc
		end
		if cW and not World then
			World = cW
		elseif cGc and rawget(cGc, "world") and not World then
			World = rawget(cGc, "world")
		end
	end

	if not Roles and GameController and type(rawget(GameController, "others")) == "table" then
		local tagFn = rawget(GameController.others, "tagOf")
		for _, up in pairs(safeUpvalues(tagFn)) do
			if type(up) == "table" and type(rawget(up, "isStaff")) == "function" then
				Roles = up
				break
			end
		end
	end

	if not Roles and type(shared) == "table" then
		pcall(function()
			for _, v in pairs(shared) do
				if type(v) == "table" and rawget(v, "Roles") then
					local ok, mod = pcall(require, rawget(v, "Roles"))
					if ok and type(mod) == "table" then
						Roles = mod
						break
					end
				end
			end
		end)
	end

	if not filterGcFn and getGcFn and (not GameController or not Roles) then
		local now = os.clock()
		if (now - lastFallbackGcAt) >= 8.0 then
			lastFallbackGcAt = now
			local okF, fns = pcall(getGcFn, false)
			if okF and type(fns) == "table" then
				for _, fn in ipairs(fns) do
					if type(fn) == "function" and (not isLClosureFn or isLClosureFn(fn)) then
						local fnName = nil
						if getInfoFn then
							local okI, info = pcall(getInfoFn, fn)
							fnName = okI and type(info) == "table" and info.name
						end
						if fnName == "hit" or fnName == "act" or fnName == "tagOf" or fnName == "respawn" then
							for _, up in pairs(safeUpvalues(fn)) do
								if type(up) == "table" then
									if not GameController and rawget(up, "world") and rawget(up, "inv") and rawget(up, "Items") then
										GameController = up
										World = rawget(up, "world")
									elseif not Roles and type(rawget(up, "isStaff")) == "function" and type(rawget(up, "isModerator")) == "function" then
										Roles = up
									end
								end
							end
						end
					end
					if GameController and Roles then
						break
					end
				end
			end
		end
	end

	elevate()
	return GameController, World
end

resolveEngines()

-- Display Box Auto-Take Guard
-- UpdateDrops (qlv9WaM6l) memanggil World.displayTake(x, y, true) saat menyentuh Display Box!
-- Wrench manual oleh pemain memanggil displayTake(x, y) tanpa argumen ke-3 (nil), jadi tetap aman berjalan normal.
local hookedWorldTbl: any = nil
local origDisplayTakeFn: any = nil

local function installDisplayTakeGuard(world: any)
	if not world then
		return
	end
	if hookedWorldTbl == world and type(origDisplayTakeFn) == "function" then
		return
	end
	if hookedWorldTbl and hookedWorldTbl ~= world and type(origDisplayTakeFn) == "function" then
		pcall(function()
			hookedWorldTbl.displayTake = origDisplayTakeFn
		end)
	end
	local curFn = rawget(world, "displayTake")
	if type(curFn) ~= "function" then
		return
	end
	local savedOrig = rawget(genv, "_CollectChem_DisplayTakeOrig")
	local savedWrap = rawget(genv, "_CollectChem_DisplayTakeWrapper")
	if type(savedOrig) == "function" and curFn == savedWrap then
		origDisplayTakeFn = savedOrig
	else
		origDisplayTakeFn = curFn
		genv._CollectChem_DisplayTakeOrig = curFn
	end
	hookedWorldTbl = world

	local wrapper = function(tx: any, ty: any, autoFromTouch: any)
		if autoFromTouch and scriptAlive and cfg.running then
			return
		end
		return origDisplayTakeFn(tx, ty, autoFromTouch)
	end
	genv._CollectChem_DisplayTakeWrapper = wrapper
	world.displayTake = wrapper
end

local function uninstallDisplayTakeGuard()
	if hookedWorldTbl and type(origDisplayTakeFn) == "function" then
		pcall(function()
			if hookedWorldTbl.displayTake == rawget(genv, "_CollectChem_DisplayTakeWrapper") then
				hookedWorldTbl.displayTake = origDisplayTakeFn
			end
		end)
	end
	hookedWorldTbl = nil
	origDisplayTakeFn = nil
	genv._CollectChem_DisplayTakeOrig = nil
	genv._CollectChem_DisplayTakeWrapper = nil
end

local function shieldDisplayBoxes(gc: any, enable: boolean)
	if not gc or type(gc.drops) ~= "table" then
		return
	end
	for _, d in ipairs(gc.drops) do
		if type(d) == "table" and d.display then
			d.tried = if enable then true else nil
		end
	end
end

-- Real-time Mod Guard
local function isStaffAttrValue(val: any): boolean
	if val == nil then
		return false
	end
	if val == true then
		return true
	end
	local s = string.lower(tostring(val))
	if s == "" or s == "false" or s == "none" or s == "nil" or s == "0" then
		return false
	end
	return true
end

local function isModTitle(val: any): boolean
	if type(val) ~= "string" then
		return false
	end
	local s = string.lower(val)
	return s == "mod" or s == "moderator" or s == "dev" or s == "developer" or s == "admin" or s == "staff" or s == "guardian"
end

local function checkPlayerIsMod(p: Player?): boolean
	if not p or p == lp then
		return false
	end
	if isStaffAttrValue(p:GetAttribute("Tag"))
		or isStaffAttrValue(p:GetAttribute("Rank"))
		or p:GetAttribute("StillTag") == true
		or isStaffAttrValue(p:GetAttribute("Staff"))
		or isStaffAttrValue(p:GetAttribute("IsStaff"))
		or isStaffAttrValue(p:GetAttribute("Mod"))
		or isModTitle(p:GetAttribute("OwnTitle"))
	then
		return true
	end

	local pName = string.lower(p.Name)
	local gName = string.lower(tostring(p:GetAttribute("GameName") or ""))
	for _, nm in ipairs({ pName, gName }) do
		if string.find(nm, "^mod_") or string.find(nm, "^admin_") or string.find(nm, "^dev_") or string.find(nm, "^guardian_") then
			return true
		end
	end

	if Roles then
		local uid = p.UserId
		local ok1, r1 = pcall(Roles.isStaff, uid)
		if ok1 and r1 then
			elevate()
			return true
		end
		local ok2, r2 = pcall(Roles.isModerator, uid)
		if ok2 and r2 then
			elevate()
			return true
		end
		local ok3, r3 = pcall(Roles.isDeveloper, uid)
		if ok3 and r3 then
			elevate()
			return true
		end
		if type(Roles.showsStaff) == "function" then
			local ok4, r4 = pcall(Roles.showsStaff, uid)
			if ok4 and r4 then
				elevate()
				return true
			end
		end
		elevate()
	end
	return false
end

local function checkModPresent(): (boolean, string?)
	if not cfg.modGuard then
		return false, nil
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= lp and checkPlayerIsMod(p) then
			return true, p.Name
		end
	end
	if GameController and type(rawget(GameController, "others")) == "table" then
		local listFn = rawget(GameController.others, "list")
		if type(listFn) == "function" then
			local okL, listRes = pcall(listFn)
			elevate()
			if okL and type(listRes) == "table" then
				for _, entry in ipairs(listRes) do
					if type(entry) == "table" and not entry.npc and type(entry.userId) == "number" then
						if not lp or entry.userId ~= (lp :: Player).UserId then
							if Roles then
								local uid = entry.userId
								local okS, rS = pcall(Roles.isStaff, uid)
								if okS and rS then
									elevate()
									return true, tostring(entry.name or uid)
								end
								if type(Roles.showsStaff) == "function" then
									local okSh, rSh = pcall(Roles.showsStaff, uid)
									if okSh and rSh then
										elevate()
										return true, tostring(entry.name or uid)
									end
								end
								elevate()
							end
						end
					end
				end
			end
		end
	end
	return false, nil
end

-- Helper inventory, tile & layout ruang storage
local function getItemName(gc: any, id: number): string
	if gc and gc.Items and gc.Items[id] and gc.Items[id].name then
		return tostring(gc.Items[id].name)
	end
	return "ID " .. tostring(id)
end

local function getChemCount(gc: any, id: number): number
	if not gc or not gc.inv or type(gc.inv.count) ~= "function" then
		return 0
	end
	local ok, n = pcall(gc.inv.count, gc.inv, id)
	return if ok and type(n) == "number" then n else 0
end

local function getTotalChemInInv(gc: any): number
	local total = 0
	for _, id in ipairs(getTrackedChemList()) do
		total += getChemCount(gc, id)
	end
	return total
end

local function getFullChem(gc: any): number?
	for _, id in ipairs(getTrackedChemList()) do
		if getChemCount(gc, id) >= cfg.dropTrigger then
			return id
		end
	end
	return nil
end

local function getTileItem(gc: any, world: any, tx: number, ty: number): any
	if not world or not world.fg then
		return nil
	end
	local w = world.w or 100
	local h = world.h or 60
	if tx < 0 or tx >= w or ty < 0 or ty >= h then
		return nil
	end
	local row = world.fg[ty]
	local id = row and row[tx] or 0
	if id == 0 then
		return nil
	end
	return gc and gc.Items and gc.Items[id] or nil
end

local function isSolidTile(gc: any, world: any, tx: number, ty: number): boolean
	if not world or not world.fg then
		return false
	end
	local w = world.w or 100
	local h = world.h or 60
	if tx < 0 or tx >= w or ty < 0 or ty >= h then
		return true
	end
	if type(gc.solidAt) == "function" then
		local okS, resS = pcall(gc.solidAt, tx, ty)
		if okS and type(resS) == "boolean" then
			return resS
		end
	end
	local row = world.fg[ty]
	local id = row and row[tx] or 0
	if id == 0 or id == AIR_VENT_ID or id == CHECKPOINT_ID then
		return false
	end
	local it = gc and gc.Items and gc.Items[id]
	return it ~= nil and it.solid == true
end

local function isPlatformTile(gc: any, world: any, tx: number, ty: number): boolean
	local it = getTileItem(gc, world, tx, ty)
	return it ~= nil and it.platform == true
end

local function isSolidOrPlatform(gc: any, world: any, tx: number, ty: number): boolean
	return isSolidTile(gc, world, tx, ty) or isPlatformTile(gc, world, tx, ty)
end

local function isSpanVerticallyClear(gc: any, world: any, centerX: number, yStartRow: number, yEndRow: number, checkPlatforms: boolean): boolean
	local w = world and world.w or 100
	local h = world and world.h or 60
	local hw = gc and gc.HW or 0.30
	if (centerX - hw) < 0 or (centerX + hw) > w then
		return false
	end
	local c0 = math.floor(centerX - hw)
	local c1 = math.floor(centerX + hw - 0.0001)
	local rLo = math.max(0, math.min(yStartRow, yEndRow))
	local rHi = math.min(h - 1, math.max(yStartRow, yEndRow))
	for r = rLo, rHi do
		for c = c0, c1 do
			if checkPlatforms then
				if isSolidOrPlatform(gc, world, c, r) then
					return false
				end
			else
				if isSolidTile(gc, world, c, r) then
					return false
				end
			end
		end
	end
	return true
end

-- Hindari 102 Wooden Platform / 998 Fire Escape saat turun (tombol S tidak tembus platform di Growblox)
local function avoidPlatformsForDescent(gc: any, world: any, px: number, py: number, desiredTx: number, targetY: number, avoidTargetRow: boolean?): number
	if not world or not world.fg or targetY <= py + 0.30 then
		return desiredTx
	end
	local w = world.w or 100
	local hw = gc and gc.HW or 0.30
	local rStart = math.max(0, math.floor(py + 0.02))
	local rTarget = if avoidTargetRow then math.floor(targetY + 0.65) else (math.floor(targetY - 0.05) - 1)
	if rTarget < rStart then
		return desiredTx
	end
	local rEnd = math.min((world.h or 60) - 2, math.min(rTarget, rStart + 4))
	if isSpanVerticallyClear(gc, world, desiredTx, rStart, rEnd, true) then
		return desiredTx
	end

	local c0 = math.floor(desiredTx - hw)
	local c1 = math.floor(desiredTx + hw - 0.0001)
	local blockCol: number? = nil
	for r = rStart, rEnd do
		for c = c0, c1 do
			if isSolidOrPlatform(gc, world, c, r) then
				blockCol = c
				break
			end
		end
		if blockCol then
			break
		end
	end
	if not blockCol then
		return desiredTx
	end

	local margin = hw + 0.14
	local candidates = {
		blockCol - margin,
		blockCol + 1 + margin,
		blockCol - 1 - margin,
		blockCol + 2 + margin,
	}
	local bestX: number? = nil
	local bestCost = math.huge
	for _, cx in ipairs(candidates) do
		if cx >= hw and cx <= (w - hw) and isSpanVerticallyClear(gc, world, cx, rStart, rEnd, true) then
			local cost = math.abs(cx - desiredTx) + math.abs(cx - px) * 0.15
			if cost < bestCost then
				bestCost = cost
				bestX = cx
			end
		end
	end
	return bestX or desiredTx
end

-- Cari kolom lorong bebas solid & platform di dalam ruang Display Box untuk naik/turun mulus
local function findRoomClearShaftX(gc: any, world: any, prefX: number, yFrom: number, yTo: number): number
	if not cachedRoom.valid or not world or not world.fg then
		return prefX
	end
	local rLo = math.max(cachedRoom.minY + 1, math.min(yFrom, yTo))
	local rHi = math.min(cachedRoom.maxY - 1, math.max(yFrom, yTo))
	local bestX: number? = nil
	local bestDist = math.huge
	for x = cachedRoom.minX + 1, cachedRoom.maxX - 1 do
		local center = x + 0.5
		if isSpanVerticallyClear(gc, world, center, rLo, rHi, true) then
			local dist = math.abs(center - prefX)
			if dist < bestDist then
				bestDist = dist
				bestX = center
			end
		end
	end
	if bestX then
		return bestX
	end
	return cachedRoom.exitX + 0.5
end

-- Tentukan titik berdiri ideal tepat di depan pintu alcove Display Box agar tidak nyangkut dinding 1-tile
local function computeDepositStandPos(gc: any, world: any, sp: SpotInfo): (number, number, number)
	local bx, by = sp.x, sp.y
	local hw = gc and gc.HW or 0.30
	local exitX = cachedRoom.exitX or bx
	local sides = if bx < exitX then { 1, -1 } else { -1, 1 }

	for _, side in ipairs(sides) do
		local adjX = bx + side
		if not isSolidTile(gc, world, adjX, by) and isSolidOrPlatform(gc, world, adjX, by + 1) then
			local sx = if side > 0 then (bx + 1 + hw + 0.06) else (bx - hw - 0.06)
			local dAtX = if side > 0 then (bx + 0.55) else (bx + 0.45)
			return sx, by + 0.99, dAtX
		end
	end
	return bx + 0.5, by + 0.99, bx + 0.5
end

local function isInsideStorageRoom(x: number, y: number): boolean
	if not cachedRoom.valid then
		return false
	end
	return x >= cachedRoom.minX and x <= (cachedRoom.maxX + 0.99) and y >= cachedRoom.minY and y <= (cachedRoom.maxY + 0.99)
end

local function scanWorldLayout(gc: any, world: any): (number, boolean)
	elevate()
	if not gc or not world or not world.fg or (world.w or 0) <= 0 then
		return 0, false
	end
	local wName = tostring(world.name or "")
	if wName ~= lastWorldName then
		lastWorldName = wName
		table.clear(dropSpots)
		cachedRoom.valid = false
		cfg.resumeLaneIdx = nil
		cfg.lastDirDown = true
	end

	local w = world.w or 100
	local h = world.h or 60
	local foundBoxes = 0
	local boxMinX, boxMaxX, boxMinY, boxMaxY = 999, -1, 999, -1
	local vents: { { x: number, y: number } } = {}
	local checkpoints: { { x: number, y: number } } = {}
	local hasAntiGrav = false

	for y = 0, h - 1 do
		local row = world.fg[y]
		if row then
			for x = 0, w - 1 do
				local id = row[x] or 0
				if id == ANTIGRAV_ID then
					hasAntiGrav = true
				elseif id == AIR_VENT_ID then
					table.insert(vents, { x = x, y = y })
				elseif id == CHECKPOINT_ID then
					table.insert(checkpoints, { x = x, y = y })
				elseif id == DISPLAY_BOX_ID then
					foundBoxes += 1
					if x < boxMinX then
						boxMinX = x
					end
					if x > boxMaxX then
						boxMaxX = x
					end
					if y < boxMinY then
						boxMinY = y
					end
					if y > boxMaxY then
						boxMaxY = y
					end
					if world.displays and type(world.displays.get) == "function" then
						local okD, disp = pcall(world.displays.get, x, y)
						elevate()
						if okD and type(disp) == "table" and disp[1] and type(disp[1][1]) == "number" then
							local itemId = disp[1][1]
							if BASE_CHEM_SET[itemId] then
								local prev = dropSpots[itemId]
								if not prev or not prev.manual then
									dropSpots[itemId] = {
										x = x,
										y = y,
										manual = false,
									}
								end
							end
						end
					end
				end
			end
		end
	end

	if foundBoxes > 0 then
		cachedRoom.valid = true
		cachedRoom.minX = math.max(0, boxMinX - 1)
		cachedRoom.maxX = math.min(w - 1, boxMaxX + 1)
		cachedRoom.minY = math.max(0, boxMinY - 1)
		cachedRoom.maxY = math.min(h - 1, boxMaxY + 5)

		local roomCp: { x: number, y: number }? = nil
		for _, cp in ipairs(checkpoints) do
			if cp.x >= cachedRoom.minX and cp.x <= cachedRoom.maxX and cp.y >= cachedRoom.minY and cp.y <= cachedRoom.maxY then
				roomCp = cp
				break
			end
		end
		if roomCp then
			cachedRoom.cpX = roomCp.x
			cachedRoom.cpY = roomCp.y
			cachedRoom.exitX = roomCp.x
		end

		local alignedTopVent = nil
		local anyTopVent = nil
		local alignedLowVent = nil
		for _, v in ipairs(vents) do
			if v.x >= cachedRoom.minX and v.x <= cachedRoom.maxX then
				if roomCp and v.x == roomCp.x and v.y < roomCp.y then
					if not alignedTopVent or v.y < alignedTopVent.y then
						alignedTopVent = v
					end
				end
				if v.y <= boxMinY and (not anyTopVent or v.y < anyTopVent.y) then
					anyTopVent = v
				end
				if roomCp and v.x == roomCp.x and v.y > roomCp.y and v.y <= cachedRoom.maxY then
					if not alignedLowVent or v.y < alignedLowVent.y then
						alignedLowVent = v
					end
				end
			end
		end
		local chosenExit = alignedTopVent or anyTopVent
		if chosenExit then
			cachedRoom.exitX = chosenExit.x
			cachedRoom.exitY = chosenExit.y
			cachedRoom.minY = chosenExit.y
		end
		if alignedLowVent then
			cachedRoom.upVentX = alignedLowVent.x
			cachedRoom.upVentY = alignedLowVent.y
		end
	else
		cachedRoom.valid = false
	end

	local mappedCount = 0
	for _, info in ipairs(BASE_CHEMS) do
		if dropSpots[info.id] then
			mappedCount += 1
		end
	end
	return mappedCount, hasAntiGrav
end

-- Scanner drop chem & pengelompokan Vertical Lane (atas->bawah, skip kolom kosong)
type DropSummary = {
	totalStacks: number,
	totalQty: number,
	activeLanes: number,
	lanes: { [number]: { any } },
	laneOrder: { number },
}

local function scanChemDropsByLane(gc: any): (DropSummary, { any })
	local laneW = cfg.laneWidth
	local summary: DropSummary = {
		totalStacks = 0,
		totalQty = 0,
		activeLanes = 0,
		lanes = {},
		laneOrder = {},
	}
	local allList: { any } = {}
	if not gc or type(gc.drops) ~= "table" then
		return summary, allList
	end

	for _, d in ipairs(gc.drops) do
		if type(d) == "table"
			and not d.display
			and not d.taken
			and not d.pending
			and type(d.uid) == "number"
			and (d.n or 0) > 0
			and isTrackedChem(d.id)
			and type(d.x) == "number"
			and type(d.y) == "number"
		then
			if cfg.skipStorageRoom and isInsideStorageRoom(d.x, d.y) then
				continue
			end
			summary.totalStacks += 1
			summary.totalQty += (d.n or 1)
			local laneIdx = math.max(0, math.floor(d.x / laneW))
			local bucket = summary.lanes[laneIdx]
			if not bucket then
				bucket = {}
				summary.lanes[laneIdx] = bucket
				table.insert(summary.laneOrder, laneIdx)
			end
			table.insert(bucket, d)
			table.insert(allList, d)
		end
	end

	table.sort(summary.laneOrder)
	summary.activeLanes = #summary.laneOrder
	return summary, allList
end

local function laneCenterX(laneIdx: number, world: any?): number
	local maxX = if world and world.w then (world.w - 0.5) else 99.5
	return math.clamp(laneIdx * cfg.laneWidth + (cfg.laneWidth * 0.5), 0.5, maxX)
end

local function pickActiveLane(gc: any, summary: DropSummary): (number?, { any }?)
	if summary.activeLanes == 0 then
		return nil, nil
	end
	if cfg.resumeLaneIdx and summary.lanes[cfg.resumeLaneIdx] and #summary.lanes[cfg.resumeLaneIdx] > 0 then
		return cfg.resumeLaneIdx, summary.lanes[cfg.resumeLaneIdx]
	end
	-- Pilih lane yang paling dekat dari posisi x sekarang (urut rapi ke kanan/kiri tanpa loncat acak)
	local px = gc.px or 0
	local curLane = math.floor(px / cfg.laneWidth)
	local bestIdx: number? = nil
	local bestDiff = math.huge
	for _, li in ipairs(summary.laneOrder) do
		local diff = math.abs(li - curLane)
		if diff < bestDiff then
			bestDiff = diff
			bestIdx = li
		end
	end
	if bestIdx then
		if cfg.resumeLaneIdx ~= nil and cfg.resumeLaneIdx ~= bestIdx and cfg.sweepMode == "snake" then
			cfg.lastDirDown = not cfg.lastDirDown
		end
		cfg.resumeLaneIdx = bestIdx
		return bestIdx, summary.lanes[bestIdx]
	end
	return nil, nil
end

local function pickLaneDrop(gc: any, laneDrops: { any }, sweepDown: boolean): any
	local best: any = nil
	local bestY = if sweepDown then math.huge else -math.huge
	for _, d in ipairs(laneDrops) do
		if getChemCount(gc, d.id) < MAX_STACK then
			if sweepDown then
				if d.y < bestY then
					bestY = d.y
					best = d
				end
			else
				if d.y > bestY then
					bestY = d.y
					best = d
				end
			end
		end
	end
	return best
end

local function countNearbyDrops(drops: { any }, px: number, cy: number, radius: number): number
	local cnt = 0
	for _, d in ipairs(drops) do
		if math.abs(d.x - px) <= radius and math.abs(d.y - cy) <= radius then
			cnt += 1
		end
	end
	return cnt
end

-- Assist Take paralel & sinkron penuh dengan inv + dropList game (identik UpdateDrops qlv9WaM6l)
local function assistCollectNearby(gc: any, world: any, drops: { any })
	if not cfg.assistTake or cfg.phase ~= "COLLECT" or not world or type(world.takeDrop) ~= "function" then
		return
	end
	if inFlightTakes >= MAX_INFLIGHT_TAKES then
		return
	end
	local px = gc.px or 0
	local py = gc.py or 0
	local cy = py - (gc.H or 0.95) * 0.5
	local now = os.clock()
	local netMod: any = nil

	for _, d in ipairs(drops) do
		if inFlightTakes >= MAX_INFLIGHT_TAKES then
			break
		end
		if d.armed == false or d.taking or (d.n or 0) <= 0 then
			continue
		end
		if (d.readyAt or 0) > now then
			continue
		end
		if d.refused and (now - d.refused) < 1.0 then
			continue
		end
		local lastAt = takeCooldown[d.uid]
		if not lastAt or (now - lastAt) >= TAKE_RETRY_COOLDOWN then
			local dx = d.x - px
			local dy = d.y - cy
			if math.abs(dx) <= MAX_TAKE_DIST and math.abs(dy) <= MAX_TAKE_DIST then
				local room = MAX_STACK - getChemCount(gc, d.id)
				if gc.inv and type(gc.inv.room) == "function" then
					local okR, rVal = pcall(gc.inv.room, gc.inv, d.id)
					elevate()
					if okR and type(rVal) == "number" then
						room = rVal
					end
				end
				if room > 0 then
					local want = math.min(d.n or 1, room)
					takeCooldown[d.uid] = now
					d.taking = true
					inFlightTakes += 1
					task.spawn(function()
						elevate()
						local okT, got = pcall(world.takeDrop, d.uid, want)
						elevate()
						d.taking = false
						inFlightTakes = math.max(0, inFlightTakes - 1)
						if okT and type(got) == "number" and got > 0 then
							cfg.collectedTotal += got
							if gc.inv and type(gc.inv.add) == "function" then
								local okA, added = pcall(gc.inv.add, gc.inv, d.id, got)
								elevate()
								if okA and type(added) == "number" and added < got and gc.Shared and gc.Shared.Net then
									task.spawn(function()
										elevate()
										if not netMod then
											pcall(function()
												netMod = (require :: any)(gc.Shared.Net)
											end)
										end
										if netMod and type(netMod.call) == "function" then
											local okI, resI = pcall(netMod.call, "GetInventory")
											elevate()
											if okI and type(resI) == "table" and type(resI.slots) == "table" and type(gc.syncInventory) == "function" then
												pcall(gc.syncInventory, resI.slots, resI.capacity)
											end
										end
									end)
								end
							end
							if type(gc.setDropCount) == "function" and type(gc.drops) == "table" and table.find(gc.drops, d) then
								pcall(gc.setDropCount, d, math.max(0, (d.n or got) - got))
								elevate()
							end
						elseif okT then
							d.refused = os.clock()
						end
					end)
				end
			end
		end
	end
end

-- Forward UI declarations
local showToast: (msg: string, col: Color3?) -> () = function(_: string, _: Color3?) end
local setStatus: (msg: string, col: Color3?) -> () = function(_: string, _: Color3?) end
local stopWorker: (reason: string?, col: Color3?) -> () = function(_: string?, _: Color3?) end
local refreshUI: () -> () = function() end

-- GUI utama
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "CollectChemGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 100

do
	local parented = false
	if getHuiFn then
		local okH, hui = pcall(getHuiFn)
		if okH and typeof(hui) == "Instance" then
			parented = pcall(function()
				screenGui.Parent = hui
			end)
		end
	end
	if not parented and lp then
		local okP, pg = pcall(function()
			return (lp :: Player):WaitForChild("PlayerGui", 5)
		end)
		if okP and typeof(pg) == "Instance" then
			parented = pcall(function()
				screenGui.Parent = pg
			end)
		end
	end
	if not parented and CoreGui then
		elevate()
		pcall(function()
			screenGui.Parent = CoreGui
		end)
	end
end

local PALETTE = {
	bg = Color3.fromRGB(15, 19, 28),
	surface = Color3.fromRGB(22, 28, 40),
	surfaceAlt = Color3.fromRGB(28, 36, 52),
	border = Color3.fromRGB(48, 61, 86),
	text = Color3.fromRGB(240, 244, 252),
	sub = Color3.fromRGB(148, 163, 188),
	green = Color3.fromRGB(34, 197, 94),
	teal = Color3.fromRGB(20, 184, 166),
	blue = Color3.fromRGB(59, 130, 246),
	amber = Color3.fromRGB(245, 158, 11),
	purple = Color3.fromRGB(147, 51, 234),
	red = Color3.fromRGB(225, 68, 68),
	idle = Color3.fromRGB(38, 47, 66),
}

local function roundify(obj: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = obj
end

local function outline(obj: GuiObject, col: Color3, thick: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
end

local function pad(obj: Instance, l: number, r: number, t: number, b: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, l)
	p.PaddingRight = UDim.new(0, r)
	p.PaddingTop = UDim.new(0, t)
	p.PaddingBottom = UDim.new(0, b)
	p.Parent = obj
end

local toastBox = Instance.new("Frame")
toastBox.Name = "ToastBox"
toastBox.Size = UDim2.fromOffset(360, 160)
toastBox.Position = UDim2.new(0.5, -180, 0, 14)
toastBox.BackgroundTransparency = 1
toastBox.Parent = screenGui

local toastList = Instance.new("UIListLayout", toastBox)
toastList.SortOrder = Enum.SortOrder.LayoutOrder
toastList.Padding = UDim.new(0, 6)
toastList.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastList.VerticalAlignment = Enum.VerticalAlignment.Top

local toastSeq = 0
showToast = function(msg: string, accent: Color3?)
	elevate()
	pcall(function()
		local existing: { Frame } = {}
		for _, ch in ipairs(toastBox:GetChildren()) do
			if ch:IsA("Frame") then
				table.insert(existing, ch)
			end
		end
		while #existing >= 3 do
			local old = table.remove(existing, 1)
			if old then
				old:Destroy()
			end
		end
		toastSeq += 1
		local item = Instance.new("Frame")
		item.LayoutOrder = toastSeq
		item.Size = UDim2.fromOffset(348, 30)
		item.BackgroundColor3 = PALETTE.bg
		item.BackgroundTransparency = 0.06
		item.BorderSizePixel = 0
		item.Parent = toastBox
		roundify(item, 8)
		outline(item, accent or PALETTE.amber, 1.2)

		local lbl = Instance.new("TextLabel", item)
		lbl.Size = UDim2.new(1, -18, 1, 0)
		lbl.Position = UDim2.fromOffset(9, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = msg
		lbl.TextColor3 = accent or PALETTE.text
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 11
		lbl.TextTruncate = Enum.TextTruncate.AtEnd

		task.delay(3.5, function()
			if item and item.Parent then
				item:Destroy()
			end
		end)
	end)
end

local cam0 = Workspace.CurrentCamera
local vp0 = if cam0 then cam0.ViewportSize else Vector2.new(1280, 720)
local winW = math.min(368, math.max(308, vp0.X - 24))
local winH = math.min(560, math.max(320, vp0.Y - 28))

local mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.fromOffset(winW, winH)
mainFrame.Position = UDim2.new(0, 18, 0.5, -winH / 2)
mainFrame.BackgroundColor3 = PALETTE.bg
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.ClipsDescendants = true
mainFrame.Parent = screenGui
roundify(mainFrame, 12)
outline(mainFrame, PALETTE.border, 1.2)

local miniFrame = Instance.new("Frame")
miniFrame.Name = "MiniFrame"
miniFrame.Size = UDim2.fromOffset(224, 38)
miniFrame.Position = mainFrame.Position
miniFrame.BackgroundColor3 = PALETTE.bg
miniFrame.BorderSizePixel = 0
miniFrame.Active = true
miniFrame.Visible = false
miniFrame.Parent = screenGui
roundify(miniFrame, 10)
outline(miniFrame, PALETTE.border, 1.2)

local function bindDrag(handle: GuiObject, target: GuiObject)
	local dragging = false
	local startPos = Vector3.new()
	local origPos = target.Position
	trackConn(handle.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startPos = inp.Position
			origPos = target.Position
		end
	end))
	trackConn(UserInputService.InputChanged:Connect(function(inp)
		if not dragging then
			return
		end
		if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
			local delta = inp.Position - startPos
			target.Position = UDim2.new(origPos.X.Scale, origPos.X.Offset + delta.X, origPos.Y.Scale, origPos.Y.Offset + delta.Y)
		end
	end))
	trackConn(UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))
end

local miniLabel = Instance.new("TextButton", miniFrame)
miniLabel.Size = UDim2.new(1, -104, 1, -8)
miniLabel.Position = UDim2.fromOffset(8, 4)
miniLabel.BackgroundTransparency = 1
miniLabel.Text = "Collect Chem"
miniLabel.TextColor3 = PALETTE.text
miniLabel.TextXAlignment = Enum.TextXAlignment.Left
miniLabel.Font = Enum.Font.GothamBold
miniLabel.TextSize = 11

local miniToggleBtn = Instance.new("TextButton", miniFrame)
miniToggleBtn.Size = UDim2.fromOffset(58, 26)
miniToggleBtn.Position = UDim2.new(1, -94, 0, 6)
miniToggleBtn.BackgroundColor3 = PALETTE.green
miniToggleBtn.Text = "Start"
miniToggleBtn.TextColor3 = Color3.new(1, 1, 1)
miniToggleBtn.Font = Enum.Font.GothamBold
miniToggleBtn.TextSize = 10
roundify(miniToggleBtn, 6)

local miniExpandBtn = Instance.new("TextButton", miniFrame)
miniExpandBtn.Size = UDim2.fromOffset(26, 26)
miniExpandBtn.Position = UDim2.new(1, -32, 0, 6)
miniExpandBtn.BackgroundColor3 = PALETTE.idle
miniExpandBtn.Text = "+"
miniExpandBtn.TextColor3 = PALETTE.text
miniExpandBtn.Font = Enum.Font.GothamBold
miniExpandBtn.TextSize = 13
roundify(miniExpandBtn, 6)
bindDrag(miniLabel, miniFrame)

local header = Instance.new("Frame", mainFrame)
header.Size = UDim2.new(1, 0, 0, 40)
header.BackgroundColor3 = PALETTE.surface
header.BorderSizePixel = 0
header.Active = true

local headerDivider = Instance.new("Frame", mainFrame)
headerDivider.Size = UDim2.new(1, 0, 0, 1)
headerDivider.Position = UDim2.fromOffset(0, 40)
headerDivider.BackgroundColor3 = PALETTE.border
headerDivider.BorderSizePixel = 0

local titleLbl = Instance.new("TextLabel", header)
titleLbl.Size = UDim2.new(1, -76, 1, 0)
titleLbl.Position = UDim2.fromOffset(12, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "Collect Chem"
titleLbl.TextColor3 = PALETTE.text
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 13

local minBtn = Instance.new("TextButton", header)
minBtn.Size = UDim2.fromOffset(26, 24)
minBtn.Position = UDim2.new(1, -60, 0, 8)
minBtn.BackgroundColor3 = PALETTE.idle
minBtn.Text = "-"
minBtn.TextColor3 = PALETTE.text
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
roundify(minBtn, 6)

local closeBtn = Instance.new("TextButton", header)
closeBtn.Size = UDim2.fromOffset(26, 24)
closeBtn.Position = UDim2.new(1, -30, 0, 8)
closeBtn.BackgroundColor3 = PALETTE.red
closeBtn.Text = "x"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
roundify(closeBtn, 6)
bindDrag(header, mainFrame)

local scrollBody = Instance.new("ScrollingFrame", mainFrame)
scrollBody.Size = UDim2.new(1, 0, 1, -96)
scrollBody.Position = UDim2.fromOffset(0, 41)
scrollBody.BackgroundTransparency = 1
scrollBody.BorderSizePixel = 0
scrollBody.ScrollBarThickness = 3
scrollBody.ScrollBarImageColor3 = PALETTE.blue
scrollBody.CanvasSize = UDim2.new()
scrollBody.AutomaticCanvasSize = Enum.AutomaticSize.Y
pad(scrollBody, 10, 10, 8, 10)

local bodyList = Instance.new("UIListLayout", scrollBody)
bodyList.SortOrder = Enum.SortOrder.LayoutOrder
bodyList.Padding = UDim.new(0, 8)

local cardOrder = 0
local function makeCard(titleText: string): Frame
	cardOrder += 1
	local card = Instance.new("Frame", scrollBody)
	card.LayoutOrder = cardOrder
	card.Size = UDim2.new(1, 0, 0, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = PALETTE.surface
	card.BorderSizePixel = 0
	roundify(card, 9)
	outline(card, PALETTE.border, 1)
	pad(card, 9, 9, 8, 9)

	local cl = Instance.new("UIListLayout", card)
	cl.SortOrder = Enum.SortOrder.LayoutOrder
	cl.Padding = UDim.new(0, 6)

	local h = Instance.new("TextLabel", card)
	h.LayoutOrder = 0
	h.Size = UDim2.new(1, 0, 0, 14)
	h.BackgroundTransparency = 1
	h.Text = titleText
	h.TextColor3 = PALETTE.sub
	h.TextXAlignment = Enum.TextXAlignment.Left
	h.Font = Enum.Font.GothamBold
	h.TextSize = 10
	return card
end

local function makeRow(parent: Instance, height: number, gap: number?, order: number?): Frame
	local f = Instance.new("Frame", parent)
	f.LayoutOrder = order or 1
	f.Size = UDim2.new(1, 0, 0, height)
	f.BackgroundTransparency = 1
	local hl = Instance.new("UIListLayout", f)
	hl.FillDirection = Enum.FillDirection.Horizontal
	hl.SortOrder = Enum.SortOrder.LayoutOrder
	hl.Padding = UDim.new(0, gap or 6)
	return f
end

local function makeBtn(parent: Instance, size: UDim2, text: string, bg: Color3?, textSize: number?, order: number?): TextButton
	local b = Instance.new("TextButton", parent)
	b.LayoutOrder = order or 1
	b.Size = size
	b.BackgroundColor3 = bg or PALETTE.idle
	b.BorderSizePixel = 0
	b.AutoButtonColor = false
	b.Text = text
	b.TextColor3 = PALETTE.text
	b.Font = Enum.Font.GothamBold
	b.TextSize = textSize or 10
	roundify(b, 7)
	return b
end

local statusCard = makeCard("STATUS & DROPS")
local statusLbl = Instance.new("TextLabel", statusCard)
statusLbl.LayoutOrder = 1
statusLbl.Size = UDim2.new(1, 0, 0, 18)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "Standby - ready to collect"
statusLbl.TextColor3 = PALETTE.green
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11
statusLbl.TextTruncate = Enum.TextTruncate.AtEnd

local statsLbl = Instance.new("TextLabel", statusCard)
statsLbl.LayoutOrder = 2
statsLbl.Size = UDim2.new(1, 0, 0, 16)
statsLbl.BackgroundTransparency = 1
statsLbl.Text = "World: - | Drops: 0 | Lanes: 0 | AG: - | Cyc: 0"
statsLbl.TextColor3 = PALETTE.text
statsLbl.TextXAlignment = Enum.TextXAlignment.Left
statsLbl.Font = Enum.Font.GothamMedium
statsLbl.TextSize = 10

local chemRow = makeRow(statusCard, 24, 4, 3)
for idx, info in ipairs(BASE_CHEMS) do
	local pill = Instance.new("TextLabel", chemRow)
	pill.LayoutOrder = idx
	pill.Size = UDim2.new(0.2, -3, 1, 0)
	pill.BackgroundColor3 = PALETTE.surfaceAlt
	pill.Text = info.short .. ":0"
	pill.TextColor3 = info.color
	pill.Font = Enum.Font.GothamBold
	pill.TextSize = 10
	roundify(pill, 6)
	outline(pill, PALETTE.border, 1)
	chemPillRefs[info.id] = pill
end

local cfgCard = makeCard("SWEEP & SETTINGS")
local trigRow = makeRow(cfgCard, 26, 6, 1)
local trigMinusBtn = makeBtn(trigRow, UDim2.fromOffset(32, 26), "-10", PALETTE.idle, 10, 1)
local trigValLbl = Instance.new("TextLabel", trigRow)
trigValLbl.LayoutOrder = 2
trigValLbl.Size = UDim2.new(1, -76, 1, 0)
trigValLbl.BackgroundTransparency = 1
trigValLbl.Text = "Drop All when 1 chem >= 200"
trigValLbl.TextColor3 = PALETTE.amber
trigValLbl.Font = Enum.Font.GothamBold
trigValLbl.TextSize = 10
local trigPlusBtn = makeBtn(trigRow, UDim2.fromOffset(32, 26), "+10", PALETTE.idle, 10, 3)

local sweepRow = makeRow(cfgCard, 26, 6, 2)
local sweepModeBtn = makeBtn(sweepRow, UDim2.new(0.54, -3, 1, 0), "Sweep: Top-Down", PALETTE.teal, 10, 1)
local laneWidthBtn = makeBtn(sweepRow, UDim2.new(0.46, -3, 1, 0), "Lane: 3-Tile", PALETTE.blue, 10, 2)

local optRow1 = makeRow(cfgCard, 26, 6, 3)
local assistTakeBtn = makeBtn(optRow1, UDim2.new(0.5, -3, 1, 0), "Assist Take: ON", PALETTE.green, 10, 1)
local skipRoomBtn = makeBtn(optRow1, UDim2.new(0.5, -3, 1, 0), "Skip Room: ON", PALETTE.blue, 10, 2)

local optRow2 = makeRow(cfgCard, 26, 6, 4)
local reqAgBtn = makeBtn(optRow2, UDim2.new(0.5, -3, 1, 0), "Require AG: ON", PALETTE.blue, 10, 1)
local modGuardBtn = makeBtn(optRow2, UDim2.new(0.5, -3, 1, 0), "Mod Guard: ON", PALETTE.blue, 10, 2)

local spotCard = makeCard("DISPLAY BOX SPOTS (R / G / B / Y / P)")
for idx, info in ipairs(BASE_CHEMS) do
	local row = makeRow(spotCard, 24, 6, idx)
	local nameLbl = Instance.new("TextLabel", row)
	nameLbl.LayoutOrder = 1
	nameLbl.Size = UDim2.new(0.32, 0, 1, 0)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Text = info.name
	nameLbl.TextColor3 = info.color
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 10

	local posLbl = Instance.new("TextLabel", row)
	posLbl.LayoutOrder = 2
	posLbl.Size = UDim2.new(0.44, -6, 1, 0)
	posLbl.BackgroundTransparency = 1
	posLbl.Text = "Not Set"
	posLbl.TextColor3 = PALETTE.sub
	posLbl.TextXAlignment = Enum.TextXAlignment.Left
	posLbl.Font = Enum.Font.Gotham
	posLbl.TextSize = 10

	local setBtn = makeBtn(row, UDim2.new(0.24, -6, 1, 0), "Set", PALETTE.surfaceAlt, 10, 3)
	outline(setBtn, PALETTE.border, 1)
	spotUiRefs[info.id] = { posLbl = posLbl, setBtn = setBtn }
end

local rescanSpotsBtn = makeBtn(spotCard, UDim2.new(1, 0, 0, 26), "Rescan Display Boxes", PALETTE.surfaceAlt, 10, 10)
outline(rescanSpotsBtn, PALETTE.border, 1)

local footerDivider = Instance.new("Frame", mainFrame)
footerDivider.Size = UDim2.new(1, 0, 0, 1)
footerDivider.Position = UDim2.new(0, 0, 1, -54)
footerDivider.BackgroundColor3 = PALETTE.border
footerDivider.BorderSizePixel = 0

local footer = Instance.new("Frame", mainFrame)
footer.Size = UDim2.new(1, 0, 0, 53)
footer.Position = UDim2.new(0, 0, 1, -53)
footer.BackgroundColor3 = PALETTE.surface
footer.BorderSizePixel = 0
pad(footer, 10, 10, 7, 7)

local footerRow = makeRow(footer, 39, 8, 1)
local startBtn = makeBtn(footerRow, UDim2.new(0.60, -4, 1, 0), "Start Collect", PALETTE.green, 11, 1)
local dropNowBtn = makeBtn(footerRow, UDim2.new(0.40, -4, 1, 0), "Drop Now", PALETTE.amber, 10, 2)
dropNowBtn.TextColor3 = Color3.fromRGB(20, 24, 32)

setStatus = function(msg: string, col: Color3?)
	statusLbl.Text = msg
	statusLbl.TextColor3 = col or PALETTE.green
end

refreshUI = function()
	local gc, world = resolveEngines()
	local wName = (world and world.name and world.name ~= "" and world.name) or "-"
	if gc and world and world.fg and (world.w or 0) > 0 and wName ~= "-" and wName ~= lastWorldName then
		scanWorldLayout(gc, world)
	end
	local agTxt = if world and world.antiGravOn then "ON" else "OFF"
	local summary = scanChemDropsByLane(gc)
	statsLbl.Text = string.format(
		"World: %s | Drops: %d | Lanes: %d | AG: %s | Cyc: %d",
		wName,
		summary.totalStacks,
		summary.activeLanes,
		agTxt,
		cfg.dropCycles
	)

	for _, info in ipairs(BASE_CHEMS) do
		local c = getChemCount(gc, info.id)
		local pill = chemPillRefs[info.id]
		if pill then
			pill.Text = info.short .. ":" .. tostring(c)
			if c >= cfg.dropTrigger then
				pill.BackgroundColor3 = Color3.fromRGB(115, 28, 32)
			elseif c >= (cfg.dropTrigger - 30) then
				pill.BackgroundColor3 = Color3.fromRGB(92, 62, 18)
			else
				pill.BackgroundColor3 = PALETTE.surfaceAlt
			end
		end
		local ref = spotUiRefs[info.id]
		if ref then
			local sp = dropSpots[info.id]
			if sp then
				local tag = if sp.manual then "Box*" else "Box"
				ref.posLbl.Text = string.format("%s (%d, %d)", tag, sp.x, sp.y)
				ref.posLbl.TextColor3 = PALETTE.green
			else
				ref.posLbl.Text = "Not Set"
				ref.posLbl.TextColor3 = PALETTE.amber
			end
		end
	end

	trigValLbl.Text = string.format("Drop All when 1 chem >= %d", cfg.dropTrigger)
	sweepModeBtn.Text = if cfg.sweepMode == "topdown" then "Sweep: Top-Down" else "Sweep: Snake"
	sweepModeBtn.BackgroundColor3 = if cfg.sweepMode == "topdown" then PALETTE.teal else PALETTE.purple
	laneWidthBtn.Text = string.format("Lane: %d-Tile", cfg.laneWidth)
	assistTakeBtn.Text = if cfg.assistTake then "Assist Take: ON" else "Assist Take: OFF"
	assistTakeBtn.BackgroundColor3 = if cfg.assistTake then PALETTE.green else PALETTE.idle
	skipRoomBtn.Text = if cfg.skipStorageRoom then "Skip Room: ON" else "Skip Room: OFF"
	skipRoomBtn.BackgroundColor3 = if cfg.skipStorageRoom then PALETTE.blue else PALETTE.idle
	reqAgBtn.Text = if cfg.requireAntiGrav then "Require AG: ON" else "Require AG: OFF"
	reqAgBtn.BackgroundColor3 = if cfg.requireAntiGrav then PALETTE.blue else PALETTE.idle
	modGuardBtn.Text = if cfg.modGuard then "Mod Guard: ON" else "Mod Guard: OFF"
	modGuardBtn.BackgroundColor3 = if cfg.modGuard then PALETTE.blue else PALETTE.idle

	if cfg.running then
		startBtn.Text = "Stop Collect"
		startBtn.BackgroundColor3 = PALETTE.red
		miniToggleBtn.Text = "Stop"
		miniToggleBtn.BackgroundColor3 = PALETTE.red
	else
		startBtn.Text = "Start Collect"
		startBtn.BackgroundColor3 = PALETTE.green
		miniToggleBtn.Text = "Start"
		miniToggleBtn.BackgroundColor3 = PALETTE.green
	end
end

local function isBlocked(gc: any, world: any): (boolean, string?)
	local hasMod, modName = checkModPresent()
	if hasMod then
		return true, "MOD:" .. tostring(modName)
	end
	if not world or not world.fg or (world.w or 0) <= 0 or world.name == "" then
		return true, "NOWORLD"
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
		return true, "CHAT"
	end
	if gc and gc.menuUI and type(gc.menuUI.blocking) == "function" then
		local okB, blk = pcall(gc.menuUI.blocking)
		elevate()
		if okB and blk then
			return true, "MENU"
		end
	end
	return false, nil
end

-- Gerak presisi dengan prediksi jarak pengereman (AIR_DECEL=17, DECEL=48) + rising-edge Antigrav W tap
local function steerWithBraking(gc: any, world: any, tx: number, ty: number, tolX: number, tolY: number, brakeSlowVertical: boolean?): boolean
	local px = gc.px or 0
	local py = gc.py or 0
	local vx = gc.vx or 0
	local vy = gc.vy or 0
	local dx = tx - px
	local dy = ty - py
	local kL, kR, kJ, kD = getMoveKeys(gc)

	local decelX = if gc.grounded then (gc.DECEL or 48) else (gc.AIR_DECEL or 17)
	local stopDistX = (vx * math.abs(vx)) / (2 * math.max(1, decelX * 0.88))
	local predX = px + stopDistX

	local xDone = math.abs(dx) <= tolX and math.abs(vx) <= 2.4
	local yDone = math.abs(dy) <= tolY and math.abs(vy) <= 4.5
	if xDone and yDone then
		releaseAllKeys()
		return true
	end

	-- Sumbu X: rem otomatis sebelum menyentuh target supaya berhenti tepat di posisi
	if math.abs(dx) <= tolX * 0.55 and math.abs(vx) <= 1.2 then
		setKey(kL, false)
		setKey(kR, false)
	elseif predX < tx - tolX * 0.25 then
		setKey(kL, false)
		setKey(kR, true)
	elseif predX > tx + tolX * 0.25 then
		setKey(kR, false)
		setKey(kL, true)
	else
		setKey(kL, false)
		setKey(kR, false)
	end

	-- Sumbu Y: di Growblox Antigravity, lompat HANYA aktif pada transisi false -> true (rising edge jumpWasHeld)!
	-- Dan keyDown (S) HANYA dipakai saat world.ghost aktif; di antigrav jatuh otomatis (vy max = 4).
	local isGhost = world and world.ghost == true
	if not isGhost then
		setKey(kD, false)
	end

	local jumpWasHeld = gc.jumpWasHeld == true
	local uisJumpDown = UserInputService:IsKeyDown(kJ)

	if dy < -tolY * 0.45 then
		if world and world.antiGravOn then
			-- Jika sudah sangat dekat target vertikal & masih melesat naik cepat, lepas W agar SHORT_JUMP_GRAV ngerem halus
			if dy > -1.05 and vy < -4.2 then
				setKey(kJ, false)
			elseif vy <= -6.5 and dy <= -1.25 then
				-- Sedang melesat naik jauh: tahan W penuh supaya tidak terpotong SHORT_JUMP_GRAV
				setKey(kJ, true)
			else
				-- Butuh dorongan lompat baru: pastikan ada 1 frame false bila jumpWasHeld masih nyangkut true
				if jumpWasHeld or uisJumpDown then
					setKey(kJ, false)
				else
					setKey(kJ, true)
				end
			end
		else
			if jumpWasHeld and not gc.grounded and vy > -3.0 then
				setKey(kJ, false)
			else
				setKey(kJ, true)
			end
		end
	elseif dy > tolY * 0.55 then
		if isGhost then
			setKey(kJ, false)
			setKey(kD, true)
		elseif brakeSlowVertical and vy > 8.5 and not (world and world.antiGravOn) then
			if jumpWasHeld or uisJumpDown then
				setKey(kJ, false)
			else
				setKey(kJ, true)
			end
		else
			setKey(kJ, false)
		end
	else
		-- Hover ringan di sekitar target Y saat Antigrav ON
		if world and world.antiGravOn and vy > 2.4 and dy < 0.25 then
			if jumpWasHeld or uisJumpDown then
				setKey(kJ, false)
			else
				setKey(kJ, true)
			end
		else
			setKey(kJ, false)
		end
	end

	return false
end

local function moveToTile(
	gc: any,
	world: any,
	tx: number,
	ty: number,
	tolX: number,
	tolY: number,
	timeoutSec: number,
	label: string?,
	earlyReadyFn: (() -> boolean)?
): boolean
	local t0 = os.clock()
	local lastPx = gc.px or 0
	local lastPy = gc.py or 0
	local stuckSince = os.clock()
	local kL, kR, kJ, _ = getMoveKeys(gc)

	while scriptAlive and cfg.running and (os.clock() - t0) < timeoutSec do
		local blk, reason = isBlocked(gc, world)
		if blk then
			releaseAllKeys()
			if reason and string.sub(reason, 1, 4) == "MOD:" then
				stopWorker("Mod found (" .. string.sub(reason, 5) .. ") - auto stopped", PALETTE.red)
				return false
			elseif reason == "NOWORLD" then
				stopWorker("Left world - stopped", PALETTE.amber)
				return false
			end
			setStatus(if reason == "CHAT" then "Chat open - paused" else "Close menu UI first", PALETTE.amber)
			task.wait(0.15)
			continue
		end

		if label then
			setStatus(label, PALETTE.blue)
		end

		if earlyReadyFn and earlyReadyFn() then
			releaseAllKeys()
			return true
		end

		if steerWithBraking(gc, world, tx, ty, tolX, tolY, false) then
			return true
		end

		local curPx = gc.px or 0
		local curPy = gc.py or 0
		if math.abs(curPx - lastPx) > 0.08 or math.abs(curPy - lastPy) > 0.08 then
			lastPx = curPx
			lastPy = curPy
			stuckSince = os.clock()
		elseif (os.clock() - stuckSince) >= 0.55 then
			-- Unstuck pulse bersih (lepas W dulu lalu tap agar antigrav pasti memicu jump)
			setKey(kJ, false)
			RunService.RenderStepped:Wait()
			setKey(kJ, true)
			if tx < curPx - 0.15 then
				setKey(kR, false)
				setKey(kL, true)
			elseif tx > curPx + 0.15 then
				setKey(kL, false)
				setKey(kR, true)
			else
				setKey(kL, false)
				setKey(kR, true)
			end
			task.wait(0.12)
			setKey(kJ, false)
			stuckSince = os.clock()
		end

		RunService.RenderStepped:Wait()
	end

	releaseAllKeys()
	return false
end

local function doRespawn(gc: any): boolean
	elevate()
	releaseAllKeys()
	setStatus("Respawning to Display Box room...", PALETTE.amber)
	if type(gc.die) == "function" and not gc.dead then
		pcall(gc.die)
		elevate()
	elseif type(gc.respawn) == "function" then
		pcall(gc.respawn)
		elevate()
	end
	local t0 = os.clock()
	while scriptAlive and cfg.running and gc.dead and (os.clock() - t0) < 4.5 do
		task.wait(0.06)
	end
	task.wait(0.18)
	return not gc.dead
end

-- Navigasi cerdas di dalam ruang Storage: lewati lorong bebas platform (x=3.5 / x=5.5) alih-alih nyangkut di Fire Escape (4,46)/(4,48)
local function moveRoomSmart(
	gc: any,
	world: any,
	destX: number,
	destY: number,
	tolX: number,
	tolY: number,
	timeoutSec: number,
	label: string?,
	readyFn: (() -> boolean)?
): boolean
	local curY = gc.py or destY
	local curX = gc.px or destX
	local curRow = math.floor(curY - 0.1)
	local destRow = math.floor(destY - 0.1)

	-- Jika masih di ruang bawah White Door (y > upVentY), naik lewat shaft/upVent dulu
	if cachedRoom.valid and curY > cachedRoom.upVentY + 0.15 and destY < cachedRoom.upVentY then
		local ventX = cachedRoom.upVentX + 0.5
		local climbX = if isSpanVerticallyClear(gc, world, ventX, math.floor(cachedRoom.upVentY), curRow, false)
			then ventX
			else findRoomClearShaftX(gc, world, ventX, cachedRoom.upVentY, curRow)
		if math.abs(curX - climbX) > 0.60 then
			moveToTile(gc, world, climbX, curY, 0.40, 0.65, 3.0, "Aligning to lower shaft...")
		end
		moveToTile(gc, world, ventX, cachedRoom.upVentY - 0.45, 0.42, 0.55, 4.5, "Going up via lower Air Vent...")
		curX = gc.px or curX
		curY = gc.py or curY
		curRow = math.floor(curY - 0.1)
	end

	-- Jika perlu turun (destY > py) dan jalur vertikal di destX terhalang platform/solid (mis. 998 Fire Escape / 2058),
	-- geser dulu lewat lorong bebas platform terdekat sebelum meluncur ke destX
	if destY > curY + 0.40 and not isSpanVerticallyClear(gc, world, destX, curRow, destRow, true) then
		local shaftX = findRoomClearShaftX(gc, world, destX, curRow, destRow)
		if math.abs(curX - shaftX) > 0.55 then
			moveToTile(gc, world, shaftX, curY, 0.42, 0.65, 3.5, label)
		end
		moveToTile(gc, world, shaftX, destY - 0.15, 0.42, 0.48, 4.5, label)
	elseif destY < curY - 0.40 and not isSpanVerticallyClear(gc, world, curX, destRow, curRow, false) then
		-- Jika sedang berada tepat di bawah atap/lantai solid (seperti 1,45/1,47), mundur 1 langkah ke lorong lalu naik
		local openX = findRoomClearShaftX(gc, world, curX, destRow, curRow)
		if math.abs(curX - openX) > 0.45 then
			moveToTile(gc, world, openX, curY, 0.40, 0.60, 3.5, label)
		end
	end

	return moveToTile(gc, world, destX, destY, tolX, tolY, timeoutSec, label, readyFn)
end

local function depositChemAtBox(gc: any, world: any, chemId: number, sp: SpotInfo): boolean
	local cnt = getChemCount(gc, chemId)
	if cnt <= 0 then
		return true
	end

	installDisplayTakeGuard(world)
	shieldDisplayBoxes(gc, true)

	local pH = gc.H or 0.95
	local name = getItemName(gc, chemId)
	local standX, standY, dropAtX = computeDepositStandPos(gc, world, sp)

	local function atStandWindow(tx: number): boolean
		local curX = gc.px or 0
		local curY = gc.py or 0
		local curRow = math.floor(curY - pH * 0.5)
		return math.abs(curX - tx) <= 0.42 and curRow == sp.y and math.abs(gc.vy or 0) <= 5.5
	end

	local reached = moveRoomSmart(
		gc,
		world,
		standX,
		standY,
		0.32,
		0.28,
		6.5,
		string.format("Moving -> %s (%d,%d)", name, sp.x, sp.y),
		function()
			return atStandWindow(standX)
		end
	)
	if not reached and not atStandWindow(standX) and math.floor(gc.px or -1) ~= sp.x then
		return false
	end

	releaseAllKeys()

	local lastErr = "rejected"
	for attempt = 1, 3 do
		if not scriptAlive or not cfg.running then
			return false
		end
		local hasMod, modName = checkModPresent()
		if hasMod then
			stopWorker("Mod found (" .. tostring(modName) .. ") - auto stopped", PALETTE.red)
			return false
		end
		local curCnt = getChemCount(gc, chemId)
		if curCnt <= 0 then
			return true
		end

		-- Attempt 1 pakai titik entrance (standX, cepat tanpa nyangkut 1-tile); bila ditolak server, masuk tepat ke sp.x + 0.5
		local useX = if attempt == 1 then standX else (sp.x + 0.5)
		local useDropAt = if attempt == 1 then dropAtX else (sp.x + 0.5)
		local useTy = sp.y + 0.99

		if not atStandWindow(useX) and math.floor(gc.px or -1) ~= sp.x then
			moveRoomSmart(
				gc,
				world,
				useX,
				useTy,
				0.24,
				0.22,
				3.5,
				string.format("Aligning %s (%d,%d)", name, sp.x, sp.y),
				function()
					return atStandWindow(useX)
				end
			)
			releaseAllKeys()
		elseif attempt >= 2 and math.floor(gc.px or -1) ~= sp.x then
			moveToTile(gc, world, sp.x + 0.5, useTy, 0.24, 0.22, 3.0, string.format("Stepping in %s (%d,%d)", name, sp.x, sp.y))
			releaseAllKeys()
		end

		shieldDisplayBoxes(gc, true)
		setStatus(string.format("Deposit %s x%d -> (%d,%d)", name, curCnt, sp.x, sp.y), PALETTE.amber)

		if world and type(world.call) == "function" and type(world.backpackNow) == "function" and gc.inv and type(gc.inv.remove) == "function" then
			local okSnap, slotsSnap = pcall(world.backpackNow)
			elevate()
			if okSnap and slotsSnap ~= nil then
				local okRem, resRem = pcall(gc.inv.remove, gc.inv, chemId, curCnt)
				elevate()
				if okRem and resRem ~= false then
					local okCall, okDisp, msg = pcall(world.call, "DisplayItem", sp.x, sp.y, chemId, slotsSnap, gc.worn, curCnt, useDropAt)
					elevate()
					if okCall and okDisp then
						cfg.droppedTotal += curCnt
						shieldDisplayBoxes(gc, true)
						if gc.invUI and type(gc.invUI.refresh) == "function" then
							pcall(gc.invUI.refresh)
							elevate()
						end
						return true
					end
					if type(gc.inv.add) == "function" then
						pcall(gc.inv.add, gc.inv, chemId, curCnt)
						elevate()
					end
					lastErr = if not okCall then tostring(okDisp) else tostring(msg or "ditolak server")
					showToast(string.format("Deposit %s retry %d: %s", name, attempt, lastErr), PALETTE.amber)
					task.wait(0.18 + attempt * 0.08)
					continue
				end
			end
		end

		-- Fallback jika world.call / backpackNow tidak tersedia
		if world and type(world.displayPut) == "function" then
			pcall(world.displayPut, sp.x, sp.y, chemId, curCnt, useDropAt)
			elevate()
			shieldDisplayBoxes(gc, true)
		end
		task.wait(0.28 + attempt * 0.10)
		local afterCnt = getChemCount(gc, chemId)
		if afterCnt < curCnt then
			cfg.droppedTotal += (curCnt - afterCnt)
		end
		if afterCnt <= 0 then
			return true
		end
	end

	setStatus(string.format("Deposit %s failed: %s", name, lastErr), PALETTE.red)
	return getChemCount(gc, chemId) <= 0
end

local function orderDepositEntries(toDrop: { { id: number, sp: SpotInfo } })
	if #toDrop <= 1 then
		return
	end
	local exitX = cachedRoom.exitX + 0.5
	local leftSide: { { id: number, sp: SpotInfo } } = {}
	local rightSide: { { id: number, sp: SpotInfo } } = {}
	for _, e in ipairs(toDrop) do
		if (e.sp.x + 0.5) < exitX then
			table.insert(leftSide, e)
		else
			table.insert(rightSide, e)
		end
	end
	local function sortBottomUp(list: { { id: number, sp: SpotInfo } })
		table.sort(list, function(a, b)
			if a.sp.y ~= b.sp.y then
				return a.sp.y > b.sp.y
			end
			return a.sp.x < b.sp.x
		end)
	end
	sortBottomUp(leftSide)
	sortBottomUp(rightSide)

	-- Kunjungi sisi dengan jumlah box lebih sedikit dulu (mis. kanan 2 box: Y->P), baru sisi satunya bawah->atas (B->G->R)
	-- sehingga box terakhir tepat di lantai teratas sejajar lorong Air Vent exit tanpa bolak-balik!
	local firstSide, secondSide
	if #leftSide == 0 then
		firstSide, secondSide = rightSide, leftSide
	elseif #rightSide == 0 then
		firstSide, secondSide = leftSide, rightSide
	elseif #rightSide <= #leftSide then
		firstSide, secondSide = rightSide, leftSide
	else
		firstSide, secondSide = leftSide, rightSide
	end

	table.clear(toDrop)
	for _, e in ipairs(firstSide) do
		table.insert(toDrop, e)
	end
	for _, e in ipairs(secondSide) do
		table.insert(toDrop, e)
	end
end

local function runDropAllFlow(gc: any, world: any, forceRespawn: boolean): boolean
	if getTotalChemInInv(gc) <= 0 then
		return true
	end
	installDisplayTakeGuard(world)
	shieldDisplayBoxes(gc, true)

	if forceRespawn then
		if not doRespawn(gc) then
			return false
		end
	end

	cfg.phase = "DROP_ALL"
	scanWorldLayout(gc, world)
	shieldDisplayBoxes(gc, true)

	local toDrop: { { id: number, sp: SpotInfo } } = {}
	local missing: { string } = {}
	for _, id in ipairs(getTrackedChemList()) do
		if getChemCount(gc, id) > 0 then
			local sp = dropSpots[id]
			if sp then
				table.insert(toDrop, { id = id, sp = sp })
			else
				table.insert(missing, getItemName(gc, id))
			end
		end
	end
	if #missing > 0 then
		showToast("Display Box not set: " .. table.concat(missing, ", "), PALETTE.red)
		stopWorker("Set Display Box: " .. table.concat(missing, ", "), PALETTE.red)
		return false
	end

	orderDepositEntries(toDrop)

	for _, entry in ipairs(toDrop) do
		if not scriptAlive or not cfg.running then
			return false
		end
		if getChemCount(gc, entry.id) > 0 then
			local ok = depositChemAtBox(gc, world, entry.id, entry.sp)
			if not ok then
				showToast("Failed deposit " .. getItemName(gc, entry.id), PALETTE.red)
				stopWorker("Failed deposit " .. getItemName(gc, entry.id), PALETTE.red)
				return false
			end
			refreshUI()
			task.wait(0.03)
		end
	end

	local left = getTotalChemInInv(gc)
	if left > 0 then
		setStatus(string.format("BP chem left %d, check Display Box!", left), PALETTE.red)
		stopWorker("BP chem not empty (" .. tostring(left) .. ")", PALETTE.red)
		return false
	end

	cfg.dropCycles += 1
	table.clear(takeCooldown)
	showToast(string.format("BP chem 0! (Cycle #%d)", cfg.dropCycles), PALETTE.green)
	setStatus("BP chem 0 -> back to collect", PALETTE.green)
	return true
end

local function exitStorageRoom(gc: any, world: any): boolean
	if not cachedRoom.valid then
		return true
	end
	if not isInsideStorageRoom(gc.px or 0, gc.py or 0) then
		return true
	end
	local hallX = cachedRoom.exitX + 0.5
	local targetExitY = cachedRoom.exitY - 1.15
	return moveRoomSmart(
		gc,
		world,
		hallX,
		targetExitY,
		0.45,
		0.55,
		6.5,
		"Exiting via Air Vent...",
		function()
			return (gc.py or 999) < (cachedRoom.exitY - 0.5)
		end
	)
end

stopWorker = function(reason: string?, col: Color3?)
	elevate()
	cfg.running = false
	cfg.phase = "IDLE"
	releaseAllKeys()
	if GameController then
		pcall(shieldDisplayBoxes, GameController, false)
	end
	pcall(uninstallDisplayTakeGuard)
	if activeThread and activeThread ~= coroutine.running() then
		pcall(task.cancel, activeThread)
	end
	activeThread = nil
	if reason then
		pcall(setStatus, reason, col or PALETTE.sub)
	end
	pcall(refreshUI)
end

local function startWorker()
	elevate()
	if cfg.running then
		return
	end
	local gc, world = resolveEngines()
	if not gc or not world or not world.fg or (world.w or 0) <= 0 or world.name == "" then
		setStatus("Enter a world first", PALETTE.red)
		return
	end
	local hasMod, modName = checkModPresent()
	if hasMod then
		setStatus("Mod in world (" .. tostring(modName) .. ") - standby", PALETTE.red)
		showToast("Mod in world: " .. tostring(modName), PALETTE.red)
		return
	end
	scanWorldLayout(gc, world)
	if cfg.requireAntiGrav and not world.antiGravOn then
		setStatus("Antigravity is OFF - turn it ON first", PALETTE.amber)
		showToast("Turn ON Antigravity Generator first!", PALETTE.amber)
		refreshUI()
		return
	end

	hub.stopOthers("collect")
	cfg.running = true
	cfg.phase = "COLLECT"
	installDisplayTakeGuard(world)
	shieldDisplayBoxes(gc, true)
	refreshUI()

	activeThread = task.spawn(function()
		elevate()
		local okRun, errRun = xpcall(function()
			while scriptAlive and cfg.running do
				elevate()
				gc, world = resolveEngines()
				local blk, reason = isBlocked(gc, world)
				if blk then
					releaseAllKeys()
					if reason and string.sub(reason, 1, 4) == "MOD:" then
						stopWorker("Mod found (" .. string.sub(reason, 5) .. ") - auto stopped", PALETTE.red)
						break
					elseif reason == "NOWORLD" then
						stopWorker("Left world - stopped", PALETTE.amber)
						break
					end
					setStatus(if reason == "CHAT" then "Chat open - paused" else "Close menu UI first", PALETTE.amber)
					task.wait(0.2)
					continue
				end

				if gc.dead then
					releaseAllKeys()
					setStatus("Dead - waiting respawn...", PALETTE.amber)
					task.wait(0.2)
					continue
				end

				if cfg.requireAntiGrav and not world.antiGravOn then
					stopWorker("Antigravity turned OFF - paused", PALETTE.amber)
					break
				end

				installDisplayTakeGuard(world)
				shieldDisplayBoxes(gc, true)

				-- Cek trigger: begitu 1 chem saja >= dropTrigger -> langsung respawn & deposit semua
				local fullChem = getFullChem(gc)
				if fullChem then
					local fName = getItemName(gc, fullChem)
					showToast(fName .. " = " .. tostring(cfg.dropTrigger) .. " -> respawn & deposit all", PALETTE.amber)
					setStatus(fName .. " full -> respawn & deposit all", PALETTE.amber)
					if not runDropAllFlow(gc, world, true) then
						break
					end
					exitStorageRoom(gc, world)
					cfg.phase = "COLLECT"
					refreshUI()
					continue
				end

				local summary, allDrops = scanChemDropsByLane(gc)
				if summary.totalStacks == 0 then
					releaseAllKeys()
					stopWorker("Done! 0 chem drops left", PALETTE.green)
					showToast("All chem drops collected!", PALETTE.green)
					break
				end

				if isInsideStorageRoom(gc.px or 0, gc.py or 0) then
					if not exitStorageRoom(gc, world) then
						task.wait(0.2)
						continue
					end
				end

				local laneIdx, laneDrops = pickActiveLane(gc, summary)
				if not laneIdx or not laneDrops or #laneDrops == 0 then
					task.wait(0.15)
					continue
				end

				-- Bila mode Top-Down, selalu mulai dari drop paling atas ke paling bawah
				local sweepDown = if cfg.sweepMode == "topdown" then true else cfg.lastDirDown
				local target = pickLaneDrop(gc, laneDrops, sweepDown)
				if not target then
					if getTotalChemInInv(gc) > 0 then
						if not runDropAllFlow(gc, world, true) then
							break
						end
						exitStorageRoom(gc, world)
						cfg.phase = "COLLECT"
						continue
					end
					cfg.resumeLaneIdx = nil
					if cfg.sweepMode == "snake" then
						cfg.lastDirDown = not cfg.lastDirDown
					end
					task.wait(0.05)
					continue
				end

				local px = gc.px or laneCenterX(laneIdx, world)
				local py = gc.py or target.y
				local cy = py - (gc.H or 0.95) * 0.5
				local cx = laneCenterX(laneIdx, world)
				local laneMinX = laneIdx * cfg.laneWidth + 0.35
				local laneMaxX = math.min((world.w or 100) - 0.35, (laneIdx + 1) * cfg.laneWidth - 0.35)
				local tx = math.clamp(target.x, laneMinX, laneMaxX)
				local ty = target.y
				local denseHere = countNearbyDrops(laneDrops, px, cy, MAX_TAKE_DIST) >= 4

				setStatus(
					string.format("Lane x=%.0f | Left:%d (%d lanes) | %s", cx, summary.totalStacks, summary.activeLanes, if sweepDown then "DOWN" else "UP"),
					PALETTE.green
				)

				-- Hindari dinding ruang Storage dari sisi kanan maupun atas atap
				if cachedRoom.valid then
					local roomL, roomR, roomTop = cachedRoom.minX, cachedRoom.maxX, cachedRoom.minY
					if py < roomTop and ty >= roomTop - 0.15 and px <= (roomR + 0.55) and tx > roomR then
						tx = math.max(tx, roomR + 1.0)
						ty = math.min(ty, roomTop - 1.25)
					elseif px > (roomR + 0.20) and py >= (roomTop - 0.20) and tx <= (roomR + 0.45) then
						tx = math.max(px, roomR + 0.95)
						ty = roomTop - 1.30
					elseif px < (roomL - 0.20) and py >= (roomTop - 0.20) and tx >= (roomL - 0.45) then
						tx = math.min(px, math.max(0.35, roomL - 0.95))
						ty = roomTop - 1.30
					end
				end

				-- Hindari kolom Wooden Platform (102) saat turun supaya tidak nyangkut setiap 3 baris
				local allowPlatFloor = (not cfg.assistTake) and math.abs(py - ty) <= 0.85
				tx = avoidPlatformsForDescent(gc, world, px, py, tx, ty, not allowPlatFloor)

				-- Sambil meluncur / naik di lane, panggil assist take paralel terlebih dahulu
				assistCollectNearby(gc, world, allDrops)
				steerWithBraking(gc, world, tx, ty, 0.35, 0.42, denseHere)

				RunService.RenderStepped:Wait()
			end
		end, function(err)
			return tostring(err) .. "\n" .. tostring(debug.traceback())
		end)
		releaseAllKeys()
		if not okRun and scriptAlive and cfg.running then
			showToast("Collect error: " .. tostring(errRun):sub(1, 80), PALETTE.red)
			stopWorker("Stopped (error)", PALETTE.red)
		end
	end)
end

-- Event tombol UI
trackConn(trigMinusBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.dropTrigger = math.max(20, cfg.dropTrigger - 10)
	refreshUI()
end))

trackConn(trigPlusBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.dropTrigger = math.min(200, cfg.dropTrigger + 10)
	refreshUI()
end))

trackConn(sweepModeBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.sweepMode = if cfg.sweepMode == "topdown" then "snake" else "topdown"
	cfg.lastDirDown = true
	refreshUI()
end))

trackConn(laneWidthBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.laneWidth = if cfg.laneWidth == 3 then 2 else 3
	cfg.resumeLaneIdx = nil
	refreshUI()
end))

trackConn(assistTakeBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.assistTake = not cfg.assistTake
	refreshUI()
end))

trackConn(skipRoomBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.skipStorageRoom = not cfg.skipStorageRoom
	refreshUI()
end))

trackConn(reqAgBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.requireAntiGrav = not cfg.requireAntiGrav
	refreshUI()
end))

trackConn(modGuardBtn.MouseButton1Click:Connect(function()
	elevate()
	cfg.modGuard = not cfg.modGuard
	refreshUI()
end))

trackConn(rescanSpotsBtn.MouseButton1Click:Connect(function()
	elevate()
	local gc, world = resolveEngines()
	local found, hasAg = scanWorldLayout(gc, world)
	showToast(string.format("Found %d Display Box spots | AG: %s", found, if hasAg then "Yes" else "No"), PALETTE.blue)
	refreshUI()
end))

for _, info in ipairs(BASE_CHEMS) do
	local ref = spotUiRefs[info.id]
	if ref then
		trackConn(ref.setBtn.MouseButton1Click:Connect(function()
			elevate()
			local gc, world = resolveEngines()
			if not gc or not world or not world.fg then
				showToast("Enter a world first", PALETTE.red)
				return
			end
			local ptx = math.floor(gc.px or 0)
			local pty = math.floor((gc.py or 0) - 0.1)
			local foundX: number? = nil
			local foundY: number? = nil
			for _, off in ipairs({ { 0, 0 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
				local tx, ty = ptx + off[1], pty + off[2]
				if world.fg[ty] and world.fg[ty][tx] == DISPLAY_BOX_ID then
					foundX = tx
					foundY = ty
					break
				end
			end
			if not foundX or not foundY then
				showToast("Stand next to a Display Box first", PALETTE.amber)
				return
			end
			dropSpots[info.id] = { x = foundX, y = foundY, manual = true }
			showToast(string.format("Set %s -> Box (%d,%d)", info.name, foundX, foundY), PALETTE.green)
			refreshUI()
		end))
	end
end

local function toggleRun()
	elevate()
	if cfg.running then
		setStatus("Stopping collect...", PALETTE.amber)
		stopWorker("Collect stopped", PALETTE.sub)
	else
		startWorker()
	end
end

trackConn(startBtn.MouseButton1Click:Connect(toggleRun))
trackConn(miniToggleBtn.MouseButton1Click:Connect(toggleRun))

trackConn(dropNowBtn.MouseButton1Click:Connect(function()
	elevate()
	local gc, world = resolveEngines()
	if not gc or not world or not world.fg then
		setStatus("Enter a world first", PALETTE.red)
		return
	end
	if getTotalChemInInv(gc) <= 0 then
		showToast("BP chem is already empty", PALETTE.blue)
		return
	end
	if cfg.running then
		stopWorker("Switching to Drop Now...", PALETTE.amber)
	end
	hub.stopOthers("collect")
	cfg.running = true
	installDisplayTakeGuard(world)
	shieldDisplayBoxes(gc, true)
	refreshUI()
	activeThread = task.spawn(function()
		elevate()
		local okDrop = false
		local okErr, errDrop = xpcall(function()
			okDrop = runDropAllFlow(gc, world, true)
			if okDrop then
				exitStorageRoom(gc, world)
			end
		end, function(err)
			return tostring(err)
		end)
		if not okErr then
			stopWorker("Drop Now error: " .. tostring(errDrop):sub(1, 50), PALETTE.red)
		elseif okDrop then
			stopWorker("Drop Now finished", PALETTE.green)
		elseif cfg.running then
			stopWorker("Drop Now incomplete", PALETTE.amber)
		end
	end)
end))

local function setMinimized(m: boolean)
	elevate()
	cfg.minimized = m
	if m then
		miniFrame.Position = mainFrame.Position
		mainFrame.Visible = false
		miniFrame.Visible = true
	else
		mainFrame.Position = miniFrame.Position
		miniFrame.Visible = false
		mainFrame.Visible = true
	end
end

trackConn(minBtn.MouseButton1Click:Connect(function()
	setMinimized(true)
end))
trackConn(miniExpandBtn.MouseButton1Click:Connect(function()
	setMinimized(false)
end))

-- Real-time Mod watcher
local function attachPlayerModWatch(p: Player)
	if not p or p == lp or playerWatchConns[p] then
		return
	end
	local list: { RBXScriptConnection } = {}
	playerWatchConns[p] = list
	local function onCheck()
		if not scriptAlive or not cfg.running or not cfg.modGuard then
			return
		end
		if checkPlayerIsMod(p) then
			showToast("Mod detected: " .. p.Name .. " -> auto stop", PALETTE.red)
			stopWorker("Mod found (" .. p.Name .. ") - auto stopped", PALETTE.red)
		end
	end
	for _, attrName in ipairs({ "Tag", "Rank", "StillTag", "OwnTitle", "Mod", "Staff", "IsStaff", "GameName" }) do
		pcall(function()
			table.insert(list, p:GetAttributeChangedSignal(attrName):Connect(onCheck))
		end)
	end
	task.spawn(function()
		for _, delaySec in ipairs({ 0.1, 0.6, 1.8 }) do
			task.wait(delaySec)
			if not scriptAlive or not p.Parent then
				break
			end
			onCheck()
		end
	end)
end

for _, p in ipairs(Players:GetPlayers()) do
	if p ~= lp then
		attachPlayerModWatch(p)
	end
end

trackConn(Players.PlayerAdded:Connect(attachPlayerModWatch))
trackConn(Players.PlayerRemoving:Connect(function(p)
	local list = playerWatchConns[p]
	if list then
		for _, c in ipairs(list) do
			pcall(function()
				c:Disconnect()
			end)
		end
		playerWatchConns[p] = nil
	end
end))

local function cleanup()
	elevate()
	scriptAlive = false
	cfg.running = false
	releaseAllKeys()
	if GameController then
		pcall(shieldDisplayBoxes, GameController, false)
	end
	pcall(uninstallDisplayTakeGuard)
	if activeThread and activeThread ~= coroutine.running() then
		pcall(task.cancel, activeThread)
	end
	activeThread = nil
	for _, cList in pairs(playerWatchConns) do
		for _, c in ipairs(cList) do
			pcall(function()
				c:Disconnect()
			end)
		end
	end
	table.clear(playerWatchConns)
	for _, c in ipairs(conns) do
		pcall(function()
			c:Disconnect()
		end)
	end
	table.clear(conns)
	if screenGui then
		pcall(function()
			screenGui:Destroy()
		end)
	end
	genv._collectChemCleanup = nil
	if type(shared) == "table" then
		shared._collectChemCleanup = nil
	end
end

closeBtn.MouseButton1Click:Connect(cleanup)
genv._collectChemCleanup = cleanup
if type(shared) == "table" then
	shared._collectChemCleanup = cleanup
end

task.spawn(function()
	elevate()
	local gc0, w0 = resolveEngines()
	if gc0 and w0 then
		scanWorldLayout(gc0, w0)
	end
	refreshUI()
	while scriptAlive and screenGui and screenGui.Parent do
		refreshUI()
		task.wait(1.0)
	end
end)

return {
    gui = screenGui, main = mainFrame, mini = miniFrame, header = header,
    body = scrollBody, divider = headerDivider,
    toggle = toggleRun, cleanup = cleanup,
    isRunning = function() return cfg.running end,
    stop = function() stopWorker("Dihentikan: fitur lain dijalankan", PALETTE.sub) end,
}
end

-- ===================== HUB: JENDELA & TAB =====================
local genv = (getgenv and getgenv()) or _G
if type(genv.ChemHub_Cleanup) == "function" then
    pcall(genv.ChemHub_Cleanup)
end

local setId = setthreadidentity or setidentity or setthreadcaps
local function elevate()
    if setId then pcall(setId, 8) end
end
elevate()

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer or Players.PlayerAdded:Wait()

local C = {
    bg = Color3.fromRGB(15, 19, 28),
    surface = Color3.fromRGB(22, 28, 40),
    border = Color3.fromRGB(48, 61, 86),
    idle = Color3.fromRGB(38, 47, 66),
    text = Color3.fromRGB(240, 244, 252),
    sub = Color3.fromRGB(148, 163, 188),
    green = Color3.fromRGB(34, 197, 94),
    blue = Color3.fromRGB(59, 130, 246),
    red = Color3.fromRGB(225, 68, 68),
}

local modules, order, conns = {}, {}, {}
local alive, current = true, "harvest"
local hub = {}
function hub.stopOthers(name)
    for key, m in pairs(modules) do
        if key ~= name and m.isRunning() then pcall(m.stop) end
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "ChemHubGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 99
if not (gethui and pcall(function() gui.Parent = gethui() end)) then
    gui.Parent = lp:WaitForChild("PlayerGui")
end

local function make(class, parent, props)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end
local function round(o, r)
    make("UICorner", o, { CornerRadius = UDim.new(0, r or 6) })
end
local function button(parent, text, size, pos, color)
    local b = make("TextButton", parent, {
        Text = text, Size = size, Position = pos, BackgroundColor3 = color or C.idle,
        TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 11, BorderSizePixel = 0,
    })
    round(b)
    return b
end

local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
local W = math.min(368, math.max(308, vp.X - 24))
local H = math.min(560, math.max(320, vp.Y - 28))

local function window(w, h)
    local f = make("Frame", gui, {
        Size = UDim2.fromOffset(w, h), Position = UDim2.new(0, 18, 0.5, -h / 2),
        BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true, ClipsDescendants = true,
    })
    round(f, 12)
    make("UIStroke", f, { Color = C.border, Thickness = 1.2 })
    return f
end
local main = window(W, H)
local mini = window(230, 38)
mini.Visible = false

local function drag(handle, target)
    local from, origin
    local function isPointer(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
    end
    table.insert(conns, handle.InputBegan:Connect(function(i)
        if isPointer(i) then from, origin = i.Position, target.Position end
    end))
    table.insert(conns, UIS.InputChanged:Connect(function(i)
        if from and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - from
            target.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
        end
    end))
    table.insert(conns, UIS.InputEnded:Connect(function(i)
        if isPointer(i) then from = nil end
    end))
end

-- Header
local header = make("Frame", main, { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.surface, BorderSizePixel = 0, Active = true })
make("TextLabel", header, {
    Size = UDim2.new(1, -76, 1, 0), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1,
    Text = "Chem Hub", TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
    Font = Enum.Font.GothamBold, TextSize = 14,
})
local minBtn = button(header, "-", UDim2.fromOffset(26, 24), UDim2.new(1, -60, 0, 8))
local closeBtn = button(header, "x", UDim2.fromOffset(26, 24), UDim2.new(1, -30, 0, 8), C.red)
drag(header, main)

-- Mini bar
local miniLbl = button(mini, "", UDim2.new(1, -104, 1, -8), UDim2.fromOffset(8, 4), C.bg)
local miniRun = button(mini, "Start", UDim2.fromOffset(58, 26), UDim2.new(1, -94, 0, 6), C.green)
local miniMax = button(mini, "+", UDim2.fromOffset(26, 26), UDim2.new(1, -32, 0, 6))
drag(miniLbl, mini)

-- Tab
local tabs = {
    { key = "harvest", title = "Panen", load = loadHarvest },
    { key = "collect", title = "Collect & Deposit", load = loadCollect },
}
local function select(key)
    current = key
    for _, t in ipairs(order) do
        t.page.Visible = t.key == key
    end
end

for i, t in ipairs(tabs) do
    t.btn = button(main, t.title, UDim2.new(0.5, -12, 0, 28), UDim2.new((i - 1) * 0.5, i == 1 and 8 or 4, 0, 46))
    t.page = make(t.key == "harvest" and "ScrollingFrame" or "Frame", main, {
        Size = UDim2.new(1, 0, 1, -80), Position = UDim2.fromOffset(0, 80),
        BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true,
    })
    table.insert(order, t)
    t.btn.MouseButton1Click:Connect(function()
        elevate()
        select(t.key)
    end)

    local ok, m = pcall(t.load, hub)
    elevate()
    if ok and m then
        modules[t.key] = m
        -- pindahkan panel asli ke dalam halaman tab, sembunyikan header lamanya
        m.header.Visible = false
        m.mini.Visible = false
        m.main.Draggable = false
        m.main.BackgroundTransparency = 1
        for _, child in ipairs(m.main:GetChildren()) do
            if child:IsA("UIStroke") then child:Destroy() end
        end
        m.main.Parent = t.page
        if t.key == "harvest" then
            m.main.Size = UDim2.new(1, 0, 0, 434)
            m.main.Position = UDim2.fromOffset(0, -40)
            t.page.CanvasSize = UDim2.fromOffset(0, 394)
            t.page.ScrollBarThickness = 3
        else
            m.main.Size = UDim2.fromScale(1, 1)
            m.main.Position = UDim2.fromOffset(0, 0)
            m.divider.Visible = false
            m.body.Position = UDim2.fromOffset(0, 0)
            m.body.Size = UDim2.new(1, 0, 1, -55)
        end
    else
        make("TextLabel", t.page, {
            Size = UDim2.new(1, -20, 0, 80), Position = UDim2.fromOffset(10, 0), BackgroundTransparency = 1,
            Text = "Gagal memuat: " .. tostring(m), TextColor3 = C.red, TextWrapped = true,
            Font = Enum.Font.Gotham, TextSize = 11,
        })
    end
end
select("harvest")

local function setMinimized(v)
    if v then mini.Position = main.Position else main.Position = mini.Position end
    mini.Visible = v
    main.Visible = not v
end

local function cleanup()
    elevate()
    alive = false
    for _, m in pairs(modules) do pcall(m.cleanup) end
    for _, c in ipairs(conns) do c:Disconnect() end
    gui:Destroy()
    genv.ChemHub_Cleanup = nil
end
genv.ChemHub_Cleanup = cleanup

minBtn.MouseButton1Click:Connect(function() elevate() setMinimized(true) end)
miniMax.MouseButton1Click:Connect(function() elevate() setMinimized(false) end)
closeBtn.MouseButton1Click:Connect(cleanup)
miniRun.MouseButton1Click:Connect(function()
    elevate()
    local m = modules[current]
    if m then m.toggle() end
end)

-- Indikator: tab aktif berwarna biru, titik = fitur sedang berjalan
task.spawn(function()
    while alive do
        elevate()
        for _, t in ipairs(order) do
            local m = modules[t.key]
            local running = m ~= nil and m.isRunning()
            t.btn.Text = (running and "● " or "") .. t.title
            t.btn.BackgroundColor3 = current == t.key and C.blue or C.idle
            if current == t.key then
                miniLbl.Text = t.title
                miniRun.Text = running and "Stop" or "Start"
                miniRun.BackgroundColor3 = running and C.red or C.green
            end
        end
        task.wait(0.25)
    end
end)
