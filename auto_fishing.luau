-- =========================================================================
-- 🎣 AUTO FISHING PRO + SECRET SOLVER + AUTO TRASH (< 185 lb) — GROWBLOX (v916)
-- Fitur Lengkap:
--   1. Pilih Mode Lempar: Auto Cast (PERFECT! / GOOD–PERFECT!) ATAU Lempar Manual (otomatis reel saat ikan menyambar).
--   2. Auto Tap-Tap cepat saat "Reel it in, fast!" & berhenti aman saat "Watch out..." / "It's raging! Hands off!" (bebas penalti -9%).
--   3. Solver Fisika Khusus SECRET FISH (SecretFight: Leviathan, Megalodon, Bloop, Kraken, Mosasaurus) — menjaga Monster tetap di Green Zone otomatis!
--   4. Auto Trash Ikan < 185 lb via Recycle resmi aman (jeda manusiawi ~0.5s, Keep Secret & Keep Ikan Perfect/Trainable, bebas drop agar FPS stabil).
--   5. Anti-Lag FPS Drop Guard, AutoBait (otomatis pilih umpan sesuai tipe air), gethui() Stealth Mount, Anti-AFK, Staff Guard.
-- =========================================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local VALID_UNIVERSE_IDS: { [number]: boolean } = {
    [10773501077] = true,
    [10793936695] = true,
}
local GROWBLOX_PLACE_IDS: { [number]: boolean } = {
    [112863874972771] = true,
    [113448687145837] = true,
}
if not VALID_UNIVERSE_IDS[game.GameId] and not GROWBLOX_PLACE_IDS[game.PlaceId] then
    return
end

local set_id: any = setthreadidentity or setidentity or setthreadcaps or function(_: number) end
local function elevate()
    pcall(set_id, 8)
end
elevate()

local genv: any = (getgenv and getgenv()) or _G
if type(genv.AutoFishing_Cleanup) == "function" then
    pcall(genv.AutoFishing_Cleanup)
elseif type(shared) == "table" and type(shared.AutoFishing_Cleanup) == "function" then
    pcall(shared.AutoFishing_Cleanup)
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
                    if child:IsA("ScreenGui") and child.Name == "AutoFishingGui" then
                        child:Destroy()
                    end
                end
            end)
        end
    end
end
clearOldGui()

-- =========================================================================
-- ⚙️ KONFIGURASI & DATA RESMI GROWBLOX
-- =========================================================================
local SECRET_FISH_IDS: { [number]: boolean } = {
    [20087] = true, -- Leviathan
    [20088] = true, -- Ancient Megalodon
    [20089] = true, -- Bloop
    [20090] = true, -- Kraken
    [20091] = true, -- Mosasaurus
}

local FISHER_ROLE_DROP_IDS: { [number]: boolean } = {
    [6986] = true, -- Aquamarine Stone
    [6988] = true, -- Primordial Ooze
    [6990] = true, -- Primordial Soup
    [6992] = true, -- Sea Sponge
    [6994] = true, -- Naval Mine
    [6996] = true, -- Fishing Dinghy
    [6998] = true, -- Mint
    [7000] = true, -- Sprig of Mint
    [7002] = true, -- Quantum Starfish
    [7004] = true, -- Chrono-Luminescent Liquid
    [7158] = true, -- Oil Slick
}

local PROTECTED_DROP_IDS: { [number]: boolean } = {
    [3008] = true, -- E-Z Rod
    [3020] = true, -- Whizmo Gizmo
    [3042] = true, -- Fishing Hat (Keep Bait +5%)
    [5526] = true, -- Uranium Glowing Lure
    [5528] = true, -- Mega-Pellet Bait
    [10262] = true, -- Thanksgiving Dinner Fishing Rod
    [20092] = true, -- Derby Champion's Rod
    [20093] = true, -- Derby Champion's Hat
}

local FALLBACK_ROD_IDS: { [number]: boolean } = {
    [2912] = true, [3008] = true, [3010] = true, [3040] = true,
    [3100] = true, [5740] = true, [6254] = true, [6256] = true,
    [6258] = true, [6932] = true, [10262] = true, [20092] = true,
}

local REEL_MIN_INTERVAL = 1 / 15 -- Fishing.REEL.fastest = 15/sec (0.0667s)
local SECRET_ACCEL = 2.6
local SECRET_MAX_VEL = 1.35

local TAP_PRESETS = {
    { label = "0.075s\nUltra", value = 0.075 },
    { label = "0.090s\nCepat", value = 0.090 },
    { label = "0.115s\nAman", value = 0.115 },
}

local State = {
    running = false,
    castMode = "auto", -- "auto" | "manual" (lempar manual, auto reel saat ikan menyambar)
    castPowerMode = "perfect", -- "perfect" (0.95-0.99) | "good_perfect" (0.55-0.99)
    tapInterval = 0.080,
    stopOnWatchOut = true, -- Stop lebih awal di "Watch out..." (0.35s sebelum rage) -> 0% penalti -9%
    autoSecret = true, -- Solver fisika hijau untuk Secret Fish
    autoTrash = true,
    trashBelowLb = 185,
    protectSecret = true,
    protectPerfect = true, -- Lindungi ikan Perfect! (>=85% max lb) agar tidak ter-trash sebelum di-train
    fpsDropGuard = true, -- Sembunyikan visual item drop berlebih agar FPS stabil
    blockWrongEnv = true, -- Cegah umpan normal dipakai di air Radioactive / Ice (biar gak jadi Chunk)
    autoSwitchBait = false,
    staffGuard = true,
    inputMode = "auto", -- "auto" | "mouse" | "buttonA"
    resolvedAutoInput = "buttonA", -- mulai ButtonA, auto-fallback ke "mouse" jika tidak merespon
    castDelay = 0.45,

    catchesCount = 0,
    secretSeen = 0,
    secretWon = 0,
    trashedCount = 0,
    trashedLbTotal = 0,
    lastStatus = "Siap memancing (Tap-Tap + Secret Solver + Auto Trash)",
    minimized = false,
}

local activeThread: thread? = nil
local connections: { RBXScriptConnection } = {}
local activeHeldButtonA = false
local activeHeldMouse = false
local lastMousePoint = Vector2.new(800, 450)

-- =========================================================================
-- 🎮 INPUT HELPERS & ANTI-AFK
-- =========================================================================
local mainFrame: Frame
local miniFrame: Frame

local function pointInsideGuiObj(x: number, y: number, obj: GuiObject?): boolean
    if not obj or not obj.Visible then
        return false
    end
    local pos = obj.AbsolutePosition
    local sz = obj.AbsoluteSize
    return x >= (pos.X - 6) and x <= (pos.X + sz.X + 6) and y >= (pos.Y - 6) and y <= (pos.Y + sz.Y + 6)
end

local function getSafeClickPoint(): Vector2
    local cam = workspace.CurrentCamera
    local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
    local w = math.max(400, vp.X)
    local h = math.max(300, vp.Y)

    local candidates = {
        Vector2.new(math.round(w * 0.84), math.round(h * 0.48)),
        Vector2.new(math.round(w * 0.16), math.round(h * 0.48)),
        Vector2.new(math.round(w * 0.78), math.round(h * 0.30)),
        Vector2.new(math.round(w * 0.50), math.round(h * 0.22)),
        Vector2.new(math.round(w * 0.88), math.round(h * 0.78)),
    }

    for _, pt in ipairs(candidates) do
        if not pointInsideGuiObj(pt.X, pt.Y, mainFrame) and not pointInsideGuiObj(pt.X, pt.Y, miniFrame) then
            lastMousePoint = pt
            return pt
        end
    end
    lastMousePoint = Vector2.new(math.round(w * 0.85), math.round(h * 0.45))
    return lastMousePoint
end

local function setButtonA(isDown: boolean)
    if isDown == activeHeldButtonA then return end
    elevate()
    activeHeldButtonA = isDown
    pcall(function()
        VirtualInputManager:SendKeyEvent(isDown, Enum.KeyCode.ButtonA, false, game)
    end)
end

local function setMouseHold(isDown: boolean)
    if isDown == activeHeldMouse then return end
    elevate()
    activeHeldMouse = isDown
    local pt = if isDown then getSafeClickPoint() else lastMousePoint
    pcall(function()
        if isDown then
            VirtualInputManager:SendMouseMoveEvent(pt.X, pt.Y, game)
        end
        VirtualInputManager:SendMouseButtonEvent(pt.X, pt.Y, 0, isDown, game, 1)
    end)
end

local function releaseAllInputs()
    if activeHeldButtonA then
        setButtonA(false)
    end
    if activeHeldMouse then
        setMouseHold(false)
    end
end

local function getEffectiveInputMode(): string
    if State.inputMode == "mouse" or State.inputMode == "buttonA" then
        return State.inputMode
    end
    return State.resolvedAutoInput
end

local function setHoldInput(isDown: boolean)
    local mode = getEffectiveInputMode()
    if mode == "mouse" then
        if activeHeldButtonA then setButtonA(false) end
        setMouseHold(isDown)
    else
        if activeHeldMouse then setMouseHold(false) end
        setButtonA(isDown)
    end
end

local function sendQuickTap()
    local mode = getEffectiveInputMode()
    elevate()
    if mode == "mouse" then
        local pt = getSafeClickPoint()
        pcall(function()
            VirtualInputManager:SendMouseMoveEvent(pt.X, pt.Y, game)
            VirtualInputManager:SendMouseButtonEvent(pt.X, pt.Y, 0, true, game, 1)
        end)
        task.wait(0.012)
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(pt.X, pt.Y, 0, false, game, 1)
        end)
    else
        pcall(function()
            VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.ButtonA, false, game)
        end)
        task.wait(0.012)
        pcall(function()
            VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.ButtonA, false, game)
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
-- 🔍 ENGINE RESOLVER (GameController, World, FishingUI, Fishing, FishDerby)
-- =========================================================================
local GameController: any = nil
local World: any = nil
local FishingMod: any = nil
local FishDerbyMod: any = nil
local FishTrainingMod: any = nil
local WeeklyChallengeMod: any = nil
local FishReelUIMod: any = nil
local cachedFishRuler: GuiObject? = nil
local Roles: any = nil

local REST_FISHING_ARM = -50

local function safeGetUpvalues(fn: any): { [any]: any }
    if typeof(fn) ~= "function" then return {} end
    if islclosure and not islclosure(fn) then return {} end
    local ok, ups = pcall(debug.getupvalues, fn)
    if ok and type(ups) == "table" then return ups end
    return {}
end

local function resolveFishReelUI(world: any): any
    elevate()
    if type(FishReelUIMod) == "table"
        and type(rawget(FishReelUIMod, "charge")) == "function"
        and type(rawget(FishReelUIMod, "graded")) == "function"
    then
        return FishReelUIMod
    end

    local fishingTbl: any = world and rawget(world, "fishing")
    if type(fishingTbl) == "table" then
        for _, fnName in ipairs({ "charge", "clear" }) do
            local fn = rawget(fishingTbl, fnName)
            if type(fn) == "function" then
                for _, up in pairs(safeGetUpvalues(fn)) do
                    if type(up) == "table"
                        and type(rawget(up, "charge")) == "function"
                        and type(rawget(up, "graded")) == "function"
                    then
                        FishReelUIMod = up
                        return FishReelUIMod
                    end
                end
            end
        end
    end

    if filtergc then
        pcall(function()
            local match = filtergc("table", { Keys = { "charge", "graded" } }, true)
            if type(match) == "table"
                and type(rawget(match, "charge")) == "function"
                and type(rawget(match, "graded")) == "function"
            then
                FishReelUIMod = match
            end
        end)
        if FishReelUIMod then
            return FishReelUIMod
        end
    end

    return FishReelUIMod
end

local function getChargeScreenPos(gc: any): (Vector2?, Vector2?)
    if type(gc) ~= "table" then
        return nil, nil
    end
    local layer: any = rawget(gc, "tilesLayer")
    if not layer or typeof(layer) ~= "Instance" or not layer:IsA("GuiObject") then
        return nil, nil
    end

    local ruler: GuiObject? = cachedFishRuler
    if not ruler or ruler.Parent ~= layer then
        local found = layer:FindFirstChild("FishRuler")
        if found and found:IsA("GuiObject") then
            ruler = found
            cachedFishRuler = found
        else
            ruler = nil
        end
    end

    local uiScale = 1
    if ruler and ruler.AbsoluteSize.X > 0 then
        uiScale = ruler.AbsoluteSize.X / 100
    else
        local scaleObj = layer:FindFirstChildOfClass("UIScale")
        if scaleObj then
            uiScale = scaleObj.Scale
        end
    end

    local tilePx = rawget(gc, "PX")
    if type(tilePx) ~= "number" or tilePx <= 0 then
        tilePx = 32
    end

    local px = rawget(gc, "px")
    local py = rawget(gc, "py")
    if type(px) ~= "number" or type(py) ~= "number" then
        return nil, nil
    end

    local facingRaw = rawget(gc, "facing")
    local facing = if type(facingRaw) == "number" and facingRaw ~= 0 then facingRaw else 1

    local absPos = layer.AbsolutePosition
    local scalePx = uiScale * tilePx
    local barPos = absPos + Vector2.new(px - facing * 1.1, py - 0.1) * scalePx
    local labelPos = absPos + Vector2.new(px, py - 1.6) * scalePx
    return barPos, labelPos
end

local function clearChargeVisual(world: any)
    elevate()
    if type(FishReelUIMod) == "table" and type(rawget(FishReelUIMod, "charge")) == "function" then
        pcall(FishReelUIMod.charge, nil)
    end
    local fishingTbl: any = world and rawget(world, "fishing")
    if type(fishingTbl) == "table" and rawget(fishingTbl, "ARM") ~= nil then
        pcall(function()
            fishingTbl.ARM = REST_FISHING_ARM
        end)
    end
    elevate()
end

local function resolveEngines(): (any, any, any)
    elevate()
    if GameController and World and rawget(World, "fishing") and FishingMod then
        return GameController, World, FishingMod
    end

    if filtergc then
        if not GameController then
            pcall(function()
                local gcMatch = filtergc("table", { Keys = { "world", "hit", "px", "py", "inv" } }, true)
                if type(gcMatch) == "table" and rawget(gcMatch, "world") and rawget(gcMatch, "inv") then
                    GameController = gcMatch
                    World = rawget(gcMatch, "world")
                end
            end)
        end
        if not World then
            pcall(function()
                local wMatch = filtergc("table", { Keys = { "fg", "bg", "water", "fishing" } }, true)
                if type(wMatch) == "table" and rawget(wMatch, "fishing") then
                    World = wMatch
                end
            end)
        end
        if not FishingMod then
            pcall(function()
                local fMatch = filtergc("table", { Keys = { "BAITS", "RODS", "FISH", "REEL" } }, true)
                if type(fMatch) == "table" and rawget(fMatch, "BAITS") then
                    FishingMod = fMatch
                end
            end)
        end
        if not FishDerbyMod then
            pcall(function()
                local dMatch = filtergc("table", { Keys = { "SECRET", "FIGHT", "FIGHT_STYLE" } }, true)
                if type(dMatch) == "table" and rawget(dMatch, "FIGHT") then
                    FishDerbyMod = dMatch
                end
            end)
        end
        if not FishTrainingMod then
            pcall(function()
                local tMatch = filtergc("table", { Keys = { "FOOD", "perfect", "REWARD" } }, true)
                if type(tMatch) == "table" and type(rawget(tMatch, "perfect")) == "function" then
                    FishTrainingMod = tMatch
                end
            end)
        end
        if not WeeklyChallengeMod then
            pcall(function()
                local wMatch = filtergc("table", { Keys = { "KINDS", "BY_ID", "GUILD_CROWN" } }, true)
                if type(wMatch) == "table" and type(rawget(wMatch, "BY_ID")) == "table" then
                    WeeklyChallengeMod = wMatch
                end
            end)
        end
    end

    -- Fallback upvalue dari World.fishing.cast / shared
    if not FishingMod and World and rawget(World, "fishing") and type(World.fishing.cast) == "function" then
        for _, up in pairs(safeGetUpvalues(World.fishing.cast)) do
            if type(up) == "table" and rawget(up, "BAITS") and rawget(up, "RODS") then
                FishingMod = up
                break
            end
        end
    end

    if (not GameController or not FishingMod or not Roles or not FishTrainingMod) and type(shared) == "table" then
        pcall(function()
            for _, v in pairs(shared) do
                if type(v) == "table" then
                    if not FishingMod and rawget(v, "Fishing") then
                        local ok, m = pcall(require, rawget(v, "Fishing"))
                        if ok and type(m) == "table" then FishingMod = m end
                    end
                    if not FishDerbyMod and rawget(v, "FishDerby") then
                        local ok, m = pcall(require, rawget(v, "FishDerby"))
                        if ok and type(m) == "table" then FishDerbyMod = m end
                    end
                    if not FishTrainingMod and rawget(v, "FishTraining") then
                        local ok, m = pcall(require, rawget(v, "FishTraining"))
                        if ok and type(m) == "table" then FishTrainingMod = m end
                    end
                    if not WeeklyChallengeMod and rawget(v, "WeeklyChallenge") then
                        local ok, m = pcall(require, rawget(v, "WeeklyChallenge"))
                        if ok and type(m) == "table" then WeeklyChallengeMod = m end
                    end
                    if not Roles and rawget(v, "Roles") then
                        local ok, m = pcall(require, rawget(v, "Roles"))
                        if ok and type(m) == "table" then Roles = m end
                    end
                end
            end
        end)
    end

    if not Roles and filtergc then
        pcall(function()
            local rMatch = filtergc("table", { Keys = { "isStaff", "isModerator", "isDeveloper" } }, true)
            if type(rMatch) == "table" then Roles = rMatch end
        end)
    end

    elevate()
    return GameController, World, FishingMod
end

resolveEngines()

-- =========================================================================
-- 🛡️ STAFF GUARD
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
-- 🎣 FISHING GAME HELPERS (ROD, BAIT, WATER, ENVIRONMENT, RECYCLE)
-- =========================================================================
local function getItemNameSafe(gc: any, itemId: number?): string
    if not itemId then return "-" end
    if gc and gc.Items and gc.Items[itemId] and gc.Items[itemId].name then
        return tostring(gc.Items[itemId].name)
    end
    return "ID " .. tostring(itemId)
end

local function isSecretFishId(gc: any, fishId: number): boolean
    if SECRET_FISH_IDS[fishId] then return true end
    if FishDerbyMod and type(FishDerbyMod.isSecret) == "function" then
        local ok, res = pcall(FishDerbyMod.isSecret, fishId)
        elevate()
        if ok and res then return true end
    end
    if gc and gc.Items and gc.Items[fishId] and gc.Items[fishId].secretFish then
        return true
    end
    return false
end

local FALLBACK_TRAIN_MAX_LB: { [number]: number } = {
    [3000] = 15, [3036] = 160, [3026] = 30, [3038] = 70,
    [3034] = 120, [3030] = 50, [3024] = 200, [4958] = 200,
    [3032] = 90, [5538] = 160, [5542] = 60, [5580] = 190,
    [5548] = 60, [5552] = 120, [5574] = 190, [3092] = 200,
    [3096] = 200, [5448] = 200, [3438] = 150, [3544] = 150,
}

local function isPerfectTrainableFish(fishingMod: any, fishId: number, lb: number): boolean
    if type(fishId) ~= "number" or type(lb) ~= "number" or lb <= 0 then
        return false
    end
    local maxLb = (fishingMod and fishingMod.FISH and tonumber(fishingMod.FISH[fishId])) or FALLBACK_TRAIN_MAX_LB[fishId]
    if not maxLb or maxLb <= 0 then
        return false
    end
    if FishTrainingMod and type(FishTrainingMod.FOOD) == "table" and type(FishTrainingMod.perfect) == "function" then
        if FishTrainingMod.FOOD[fishId] == nil then
            return false
        end
        local okP, resP = pcall(FishTrainingMod.perfect, maxLb, lb)
        elevate()
        return okP and resP == true
    end
    if FALLBACK_TRAIN_MAX_LB[fishId] then
        return lb >= math.ceil(maxLb * 0.85)
    end
    return false
end

local function getEquippedRod(gc: any, fishingMod: any): number?
    if not gc or type(gc.worn) ~= "table" then return nil end
    local hand = gc.worn.hand
    if not hand then return nil end
    if fishingMod and fishingMod.RODS and fishingMod.RODS[hand] then
        return hand
    end
    if FALLBACK_ROD_IDS[hand] then
        return hand
    end
    if gc.Items and gc.Items[hand] and gc.Items[hand].rod then
        return hand
    end
    return nil
end

local function getWaterEnvAt(fishingUI: any, world: any, fishingMod: any, tx: number, ty: number): string?
    if fishingUI and type(fishingUI.envAt) == "function" then
        local ok, env = pcall(fishingUI.envAt, tx, ty)
        elevate()
        if ok then return env end
    end
    if world and world.fg and world.fg[ty] and fishingMod and type(fishingMod.envAt) == "function" then
        local fgId = world.fg[ty][tx] or 0
        local sw = world.switches and world.w and world.switches[ty * world.w + tx]
        local ok, env = pcall(fishingMod.envAt, fgId, sw)
        elevate()
        if ok then return env end
    end
    return nil
end

local function baitFitsEnv(fishingMod: any, baitId: number?, env: string?): boolean
    if not baitId or not fishingMod or not fishingMod.BAITS then return false end
    if type(fishingMod.baitFits) == "function" then
        local ok, fits = pcall(fishingMod.baitFits, baitId, env)
        elevate()
        if ok then return fits == true end
    end
    local b = fishingMod.BAITS[baitId]
    if not b then return false end
    return b.env == env
end

local function findWaterTargets(gc: any, world: any, fishingUI: any, fishingMod: any, baitId: number?): ({ x: number, y: number, env: string?, fits: boolean }?, boolean)
    if not gc or not world or not world.water then
        return nil, false
    end
    local px = gc.px or 0
    local py = gc.py or 0
    local ptx = math.floor(px)
    local pty = math.floor(py - 0.5)
    local facing = gc.facing or 1
    local reach = (fishingMod and tonumber(fishingMod.REACH)) or 1

    local bestMatch: { x: number, y: number, env: string?, fits: boolean, score: number }? = nil
    local anyWater = false

    for dy = -reach, reach do
        local y = pty + dy
        local wRow = world.water[y]
        if wRow then
            for dx = -reach, reach do
                local x = ptx + dx
                if (wRow[x] or 0) ~= 0 then
                    anyWater = true
                    local env = getWaterEnvAt(fishingUI, world, fishingMod, x, y)
                    local fits = if baitId then baitFitsEnv(fishingMod, baitId, env) else true

                    local score = 0
                    if fits then score += 100 end
                    if dx ~= 0 or dy ~= 0 then score += 5 end
                    if dx * facing > 0 then score += 3 end
                    if dy >= 0 then score += 2 end
                    score -= (math.abs((x + 0.5) - px) + math.abs((y + 0.5) - py)) * 0.1

                    if not bestMatch or score > bestMatch.score then
                        bestMatch = { x = x, y = y, env = env, fits = fits, score = score }
                    end
                end
            end
        end
    end

    if bestMatch then
        return { x = bestMatch.x, y = bestMatch.y, env = bestMatch.env, fits = bestMatch.fits }, anyWater
    end
    return nil, false
end

local function pickAvailableBait(gc: any, world: any, fishingUI: any, fishingMod: any): number?
    if not gc or not gc.inv or not fishingMod or not fishingMod.BAITS then
        return nil
    end
    local sel = gc.inv.selected
    local selValid = sel and fishingMod.BAITS[sel] and (gc.inv:count(sel) or 0) > 0

    local targetCheck, anyWater = findWaterTargets(gc, world, fishingUI, fishingMod, if selValid then sel else nil)
    if selValid and (not State.autoSwitchBait or (targetCheck and targetCheck.fits) or not anyWater) then
        return sel
    end

    if not State.autoSwitchBait then
        return if selValid then sel else nil
    end

    if not anyWater or type(gc.inv.slots) ~= "table" then
        return if selValid then sel else nil
    end

    local ptx = math.floor(gc.px or 0)
    local pty = math.floor((gc.py or 0) - 0.5)
    local nearbyEnvs: { [string]: boolean } = {}
    local hasNormalWater = false

    for dy = -1, 1 do
        local wRow = world.water and world.water[pty + dy]
        if wRow then
            for dx = -1, 1 do
                if (wRow[ptx + dx] or 0) ~= 0 then
                    local env = getWaterEnvAt(fishingUI, world, fishingMod, ptx + dx, pty + dy)
                    if env then
                        nearbyEnvs[env] = true
                    else
                        hasNormalWater = true
                    end
                end
            end
        end
    end

    local bestBait: number? = nil
    local bestSize = -1
    for _, slot in ipairs(gc.inv.slots) do
        local id = slot.id
        local n = slot.n or 0
        local bInfo = id and fishingMod.BAITS[id]
        if bInfo and n > 0 then
            local fitsHere = (bInfo.env and nearbyEnvs[bInfo.env]) or (not bInfo.env and hasNormalWater)
            if fitsHere then
                local score = (bInfo.size or 0) + (if bInfo.fishOnly then 0.5 else 0)
                if score > bestSize then
                    bestSize = score
                    bestBait = id
                end
            end
        end
    end
    return bestBait or (if selValid then sel else nil)
end

local NetMod: any = nil
local isSyncingInventory = false
local isTrashingNow = false
local invHealPending = false
local lastFishRepairAt = 0
local hookedInvInstance: any = nil
local hookedInvConn: RBXScriptConnection? = nil

local function resolveNetMod(gc: any): any
    elevate()
    if type(NetMod) == "table" and type(rawget(NetMod, "call")) == "function" then
        return NetMod
    end

    if gc and type(rawget(gc, "Shared")) == "table" then
        local netInst = rawget(gc.Shared, "Net")
        if typeof(netInst) == "Instance" then
            local ok, mod = pcall(require, netInst)
            elevate()
            if ok and type(mod) == "table" and type(rawget(mod, "call")) == "function" then
                NetMod = mod
                return NetMod
            end
        end
    end

    if filtergc then
        pcall(function()
            local match = filtergc("table", { Keys = { "call", "harvest", "recycle" } }, true)
            if type(match) == "table" and type(rawget(match, "call")) == "function" then
                NetMod = match
            end
        end)
        elevate()
        if NetMod then
            return NetMod
        end
    end

    if type(shared) == "table" then
        pcall(function()
            for _, v in pairs(shared) do
                if type(v) == "table" and typeof(rawget(v, "Net")) == "Instance" then
                    local ok, mod = pcall(require, rawget(v, "Net"))
                    if ok and type(mod) == "table" and type(rawget(mod, "call")) == "function" then
                        NetMod = mod
                        break
                    end
                end
            end
        end)
        elevate()
    end

    return NetMod
end

local function isFishTableKnown(gc: any, fishingMod: any, itemId: number): boolean
    if fishingMod and fishingMod.FISH and fishingMod.FISH[itemId] ~= nil then
        return true
    end
    if gc and gc.FISH and gc.FISH[itemId] ~= nil then
        return true
    end
    return false
end

local function sumFishWeights(weights: any): number
    if type(weights) ~= "table" then
        return 0
    end
    local total = 0
    for _, lb in ipairs(weights) do
        if type(lb) == "number" and lb > 0 then
            total += lb
        end
    end
    return total
end

local function hasFishInvMismatch(gc: any): boolean
    if not gc or not gc.inv or type(gc.inv.count) ~= "function" then
        return false
    end
    if type(gc.fishLb) == "table" then
        for fishId, weights in pairs(gc.fishLb) do
            if type(fishId) == "number" then
                local sumLb = sumFishWeights(weights)
                local expectedInv = math.min(200, sumLb)
                local curInv = gc.inv:count(fishId) or 0
                if curInv ~= expectedInv then
                    return true
                end
            end
        end
    end
    if type(gc.inv.slots) == "table" and gc.FISH then
        for _, slot in ipairs(gc.inv.slots) do
            local sid = slot and slot.id
            if type(sid) == "number" and gc.FISH[sid] ~= nil and (slot.n or 0) > 0 then
                local sumLb = if type(gc.fishLb) == "table" then sumFishWeights(gc.fishLb[sid]) else 0
                if sumLb <= 0 then
                    return true
                end
            end
        end
    end
    return false
end

local function repairFishInvCountsFromFishLb(gc: any)
    if not gc or not gc.inv or type(gc.fishLb) ~= "table" then
        return
    end
    local prevSync = isSyncingInventory
    isSyncingInventory = true
    pcall(function()
        local sums: { [number]: number } = {}
        for fishId, weights in pairs(gc.fishLb) do
            if type(fishId) == "number" then
                local s = sumFishWeights(weights)
                if s > 0 then
                    sums[fishId] = s
                end
            end
        end
        if type(gc.inv.slots) == "table" and gc.FISH then
            for i = #gc.inv.slots, 1, -1 do
                local slot = gc.inv.slots[i]
                local sid = slot and slot.id
                if type(sid) == "number" and gc.FISH[sid] ~= nil then
                    local target = math.min(200, sums[sid] or 0)
                    local cur = slot.n or 0
                    if cur > target and type(gc.inv.remove) == "function" then
                        gc.inv:remove(sid, cur - target)
                    end
                end
            end
        end
        for fishId, sumLb in pairs(sums) do
            local target = math.min(200, sumLb)
            local cur = if type(gc.inv.count) == "function" then (gc.inv:count(fishId) or 0) else 0
            if cur < target and type(gc.inv.add) == "function" then
                gc.inv:add(fishId, target - cur)
            end
        end
    end)
    elevate()
    isSyncingInventory = prevSync
end

local function syncFishWeights(gc: any, world: any?): boolean
    if not gc then return false end
    if isSyncingInventory then return false end

    isSyncingInventory = true
    local syncedFull = false
    local invRes: any = nil

    local net = resolveNetMod(gc)
    if net and type(net.call) == "function" then
        local okN, resN = pcall(net.call, "GetInventory")
        elevate()
        if okN and type(resN) == "table" and type(resN.slots) == "table" then
            invRes = resN
        end
    end

    if not invRes and world and type(world.call) == "function" then
        local okW, resW = pcall(world.call, "GetInventory")
        elevate()
        if okW and type(resW) == "table" and type(resW.slots) == "table" then
            invRes = resW
        end
    end

    if invRes and type(invRes.slots) == "table" then
        if type(gc.syncInventory) == "function" then
            local okS = pcall(gc.syncInventory, invRes.slots, invRes.capacity)
            elevate()
            if okS then
                syncedFull = true
            end
        end
        if not syncedFull then
            if type(gc.fishFrom) == "function" then
                pcall(gc.fishFrom, invRes.slots)
                elevate()
            end
            repairFishInvCountsFromFishLb(gc)
            syncedFull = true
        else
            -- Pastikan fish stack multi-ekor tetap akurat (maks 200 di inv.slots)
            if hasFishInvMismatch(gc) then
                repairFishInvCountsFromFishLb(gc)
            end
        end
        lastFishRepairAt = os.clock()
    elseif type(gc.fishSync) == "function" then
        pcall(gc.fishSync)
        elevate()
        -- fishSync bawaan game tidak memperbaiki inv:count ketika total berat >= 200; pulihkan dari fishLb!
        repairFishInvCountsFromFishLb(gc)
        lastFishRepairAt = os.clock()
    end

    isSyncingInventory = false

    if gc.invUI and type(gc.invUI.refresh) == "function" then
        pcall(gc.invUI.refresh)
        elevate()
    end
    return syncedFull
end

local function countInventoryFishStats(gc: any, fishingMod: any): (number, number, number)
    local totalFish = 0
    local underThreshold = 0
    local keptBig = 0
    if not gc or type(gc.fishLb) ~= "table" then
        return 0, 0, 0
    end
    for id, list in pairs(gc.fishLb) do
        if type(list) == "table" and isFishTableKnown(gc, fishingMod, id) then
            local isSec = isSecretFishId(gc, id)
            for _, lb in ipairs(list) do
                if type(lb) == "number" and lb > 0 then
                    totalFish += 1
                    local keepPerf = State.protectPerfect and isPerfectTrainableFish(fishingMod, id, lb)
                    if lb < State.trashBelowLb and not (State.protectSecret and isSec) and not keepPerf then
                        underThreshold += 1
                    else
                        keptBig += 1
                    end
                end
            end
        end
    end
    return totalFish, underThreshold, keptBig
end

local showToast: (text: string, color: Color3?) -> () = function(_: string, _: Color3?) end
local pushChatNotice: (gc: any, text: string) -> () = function(gc: any, text: string)
    elevate()
    pcall(function()
        if gc and gc.invUI and type(gc.invUI.console) == "function" then
            gc.invUI.console(text)
        elseif gc and gc.chat and type(gc.chat.add) == "function" then
            gc.chat.add(text)
        end
    end)
    elevate()
end

local function fishLbContainsWeight(gc: any, fishId: number, lb: number): boolean
    if not gc or type(gc.fishLb) ~= "table" then
        return false
    end
    local weights = gc.fishLb[fishId]
    if type(weights) ~= "table" then
        return false
    end
    return table.find(weights, lb) ~= nil
end

local function trashFishBelowThreshold(gc: any, world: any, fishingMod: any, allowWhenStopped: boolean?): (number, number, boolean)
    if not gc or not world then return 0, 0, false end
    local hadMismatchBefore = hasFishInvMismatch(gc)
    syncFishWeights(gc, world)
    if type(gc.fishLb) ~= "table" then return 0, 0, hadMismatchBefore end

    local queue: { { id: number, lb: number } } = {}
    for fishId, weights in pairs(gc.fishLb) do
        if type(fishId) == "number" and type(weights) == "table" and isFishTableKnown(gc, fishingMod, fishId) then
            local skipSecret = State.protectSecret and isSecretFishId(gc, fishId)
            local noRec = gc.Items and gc.Items[fishId] and gc.Items[fishId].noRecycle
            if not skipSecret and not noRec then
                for _, lb in ipairs(weights) do
                    if type(lb) == "number" and lb > 0 and lb < State.trashBelowLb then
                        if not (State.protectPerfect and isPerfectTrainableFish(fishingMod, fishId, lb)) then
                            table.insert(queue, { id = fishId, lb = lb })
                        end
                    end
                end
            end
        end
    end

    if #queue == 0 then
        return 0, 0, hadMismatchBefore
    end

    table.sort(queue, function(a, b)
        return a.lb < b.lb
    end)

    isTrashingNow = true
    local trashed = 0
    local trashedLb = 0
    local okRun, errRun = pcall(function()
        for idx, entry in ipairs(queue) do
            if not allowWhenStopped and not State.running then
                break
            end
            if not fishLbContainsWeight(gc, entry.id, entry.lb) then
                continue
            end

            local fishName = getItemNameSafe(gc, entry.id)
            local okCall = pcall(function()
                if type(world.call) == "function" then
                    world.call("Recycle", entry.id, entry.lb)
                elseif gc.invUI and type(gc.invUI.onRecycle) == "function" then
                    gc.invUI.onRecycle(entry.id, entry.lb)
                end
            end)
            elevate()
            if okCall then
                if type(gc.fishGone) == "function" then
                    pcall(gc.fishGone, entry.id, entry.lb)
                end
                -- Hitung sisa bobot spesies ini agar inv:count TIDAK turun di bawah min(200, sisaBobot)
                -- (mencegah bug >185 lb / x3 ikan tidak bisa didrop setelah ikan kecil di-recycle!)
                local remainingSum = sumFishWeights(gc.fishLb and gc.fishLb[entry.id])
                local targetInvCount = math.min(200, remainingSum)
                if gc.inv and type(gc.inv.count) == "function" and type(gc.inv.remove) == "function" then
                    local curInvCount = gc.inv:count(entry.id) or 0
                    if curInvCount > targetInvCount then
                        local prevSync = isSyncingInventory
                        isSyncingInventory = true
                        pcall(gc.inv.remove, gc.inv, entry.id, curInvCount - targetInvCount)
                        isSyncingInventory = prevSync
                    end
                end
                if gc.invUI and type(gc.invUI.refresh) == "function" then
                    pcall(gc.invUI.refresh)
                    elevate()
                end

                trashed += 1
                trashedLb += entry.lb
                pcall(function()
                    if gc.Sfx and type(gc.Sfx.play) == "function" then
                        gc.Sfx.play("trash")
                    end
                end)
                elevate()
                showToast(string.format("🗑️ Recycled: %s (%d lb) [%d/%d]", fishName, entry.lb, idx, #queue), Color3.fromRGB(245, 158, 11))
                pushChatNotice(gc, string.format("Recycled %d %s", entry.lb, fishName))
            end
            -- Jeda manusiawi ~0.42-0.58s antar Recycle agar aman dari rate-limit PacketGateService
            if idx < #queue then
                task.wait(0.42 + math.random() * 0.16)
            else
                task.wait(0.18)
            end
        end
    end)
    isTrashingNow = false
    elevate()
    if not okRun then
        warn("[AutoFishing] trashFishBelowThreshold error:", errRun)
    end

    if trashed > 0 then
        State.trashedCount += trashed
        State.trashedLbTotal += trashedLb
        task.wait(0.22)
        syncFishWeights(gc, world)
    end

    return trashed, trashedLb, hadMismatchBefore
end

local function isProtectedDropId(gc: any, itemId: number): boolean
    if FISHER_ROLE_DROP_IDS[itemId] or PROTECTED_DROP_IDS[itemId] or isSecretFishId(gc, itemId) then
        return true
    end
    if FishingMod and FishingMod.BAITS and FishingMod.BAITS[itemId] then
        return true
    end
    if FishingMod and FishingMod.RODS and FishingMod.RODS[itemId] then
        return true
    end
    return false
end

local lastRoleGroundAlert = 0

local function countGroundRoleDrops(gc: any): (number, string?)
    if not gc or type(gc.drops) ~= "table" then
        return 0, nil
    end
    local count = 0
    local sampleName: string? = nil
    for _, d in ipairs(gc.drops) do
        if type(d) == "table" and not d.display and type(d.id) == "number" and FISHER_ROLE_DROP_IDS[d.id] then
            count += (d.n or 1)
            if not sampleName then
                sampleName = getItemNameSafe(gc, d.id)
            end
        end
    end
    return count, sampleName
end

local function applyFpsDropGuard(gc: any)
    if not gc or type(gc.drops) ~= "table" then
        return
    end
    local drops = gc.drops
    local count = #drops
    local now = os.clock()
    local roleOnGround, roleName = countGroundRoleDrops(gc)
    if roleOnGround > 0 and (now - lastRoleGroundAlert) >= 8.0 then
        lastRoleGroundAlert = now
        showToast(string.format("✨ Role Drop di ground (%dx %s) — cek posisi/magnet!", roleOnGround, roleName or "Role Item"), Color3.fromRGB(168, 85, 247))
    end

    if not State.fpsDropGuard or count <= 8 then
        return
    end
    for _, d in ipairs(drops) do
        local did = if type(d) == "table" then (d.id or 0) else 0
        if type(d) == "table" and d.frame and not d.display and did ~= gc.GEMS and not isProtectedDropId(gc, did) then
            local oldOrRefused = (d.refused ~= nil) or ((now - (d.born or now)) > 1.2)
            if oldOrRefused then
                pcall(function()
                    if d.frame.Visible then
                        d.frame.Visible = false
                    end
                end)
            end
        elseif type(d) == "table" and d.frame and not d.display and isProtectedDropId(gc, did) and not d.flown and not d.culled and not d.shut then
            pcall(function()
                if not d.frame.Visible then
                    d.frame.Visible = true
                end
            end)
        end
    end
end

-- =========================================================================
-- 🎯 MINIGAME DETECTORS (FishReelUI & SecretFight)
-- =========================================================================
local function colorClose(c1: Color3, r: number, g: number, b: number): boolean
    local dr = math.abs(c1.R * 255 - r)
    local dg = math.abs(c1.G * 255 - g)
    local db = math.abs(c1.B * 255 - b)
    return (dr + dg + db) < 40
end

type ReelRefs = {
    gui: ScreenGui,
    dialog: Frame,
    goFrame: Frame?,
    waitFrame: Frame?,
    offFrame: Frame?,
    fillFrame: Frame?,
}

local cachedReelRefs: ReelRefs? = nil

local function findReelRefs(): ReelRefs?
    if cachedReelRefs and cachedReelRefs.gui.Parent and cachedReelRefs.dialog.Parent then
        return cachedReelRefs
    end
    cachedReelRefs = nil
    local pGui = lp and lp:FindFirstChild("PlayerGui")
    if not pGui then return nil end

    for _, sg in ipairs(pGui:GetChildren()) do
        if sg:IsA("ScreenGui") and sg.DisplayOrder == 59 then
            for _, desc in ipairs(sg:GetDescendants()) do
                if desc:IsA("Frame") and math.abs(desc.Size.X.Offset - 794) <= 2 and math.abs(desc.Size.Y.Offset - 128) <= 2 then
                    local goF: Frame? = nil
                    local waitF: Frame? = nil
                    local offF: Frame? = nil
                    local fillF: Frame? = nil

                    for _, ch in ipairs(desc:GetChildren()) do
                        if ch:IsA("Frame") then
                            if math.abs(ch.Size.X.Offset - 163) <= 2 and math.abs(ch.Size.Y.Offset - 83) <= 2 then
                                local tb = ch:FindFirstChildWhichIsA("TextButton")
                                if tb then
                                    local bg = tb.BackgroundColor3
                                    if colorClose(bg, 220, 30, 30) then
                                        offF = ch
                                    elseif colorClose(bg, 243, 142, 73) then
                                        waitF = ch
                                    elseif colorClose(bg, 0, 150, 70) then
                                        goF = ch
                                    end
                                end
                            elseif math.abs(ch.Size.X.Offset - 470) <= 2 and math.abs(ch.Size.Y.Offset - 36) <= 2 then
                                for _, barCh in ipairs(ch:GetChildren()) do
                                    if barCh:IsA("Frame") and barCh.ZIndex == 3 then
                                        fillF = barCh
                                        break
                                    end
                                end
                            end
                        end
                    end

                    if goF and waitF and offF then
                        cachedReelRefs = {
                            gui = sg,
                            dialog = desc,
                            goFrame = goF,
                            waitFrame = waitF,
                            offFrame = offF,
                            fillFrame = fillF,
                        }
                        return cachedReelRefs
                    end
                end
            end
        end
    end
    return nil
end

local function isNormalReelVisible(): (boolean, string, number)
    local refs = findReelRefs()
    if not refs or not refs.dialog.Visible then
        return false, "none", 0
    end
    local prog = if refs.fillFrame then refs.fillFrame.Size.X.Scale else 0
    local goV = refs.goFrame ~= nil and refs.goFrame.Visible
    local waitV = refs.waitFrame ~= nil and refs.waitFrame.Visible
    local offV = refs.offFrame ~= nil and refs.offFrame.Visible

    if not goV and not waitV and not offV then
        return false, "done", prog
    end
    if offV then
        return true, "off", prog
    elseif waitV then
        return true, "wait", prog
    elseif goV then
        return true, "go", prog
    end
    return false, "none", prog
end

type SecretRefs = {
    gui: ScreenGui,
    track: GuiObject,
    zone: GuiObject,
    monster: GuiObject,
    fill: GuiObject,
}

local function findSecretFightRefs(): SecretRefs?
    local pGui = lp and lp:FindFirstChild("PlayerGui")
    if not pGui then return nil end
    local sf = pGui:FindFirstChild("SecretFight")
    if not sf or not sf:IsA("ScreenGui") then return nil end
    local track = sf:FindFirstChild("Track", true)
    local zone = sf:FindFirstChild("Zone", true)
    local monster = sf:FindFirstChild("Monster", true)
    local fill = sf:FindFirstChild("Fill", true)
    if track and zone and monster and fill and track:IsA("GuiObject") and zone:IsA("GuiObject") and monster:IsA("GuiObject") and fill:IsA("GuiObject") then
        return {
            gui = sf,
            track = track,
            zone = zone,
            monster = monster,
            fill = fill,
        }
    end
    return nil
end

-- =========================================================================
-- 🖥️ UI BUILDER
-- =========================================================================
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AutoFishingGui"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 100
do
    local uiParent: Instance? = nil
    pcall(function()
        if gethui then
            uiParent = gethui()
        end
    end)
    if not uiParent then
        pcall(function()
            if lp then
                uiParent = (lp :: Player):WaitForChild("PlayerGui", 5)
            end
        end)
    end
    if uiParent then
        screenGui.Parent = uiParent
    else
        elevate()
        screenGui.Parent = CoreGui
    end
end

local THEME = {
    bg = Color3.fromRGB(16, 20, 29),
    card = Color3.fromRGB(24, 30, 42),
    border = Color3.fromRGB(48, 60, 84),
    text = Color3.fromRGB(238, 242, 250),
    muted = Color3.fromRGB(152, 165, 188),
    accent = Color3.fromRGB(46, 196, 128),
    blue = Color3.fromRGB(56, 130, 246),
    amber = Color3.fromRGB(245, 158, 11),
    purple = Color3.fromRGB(168, 85, 247),
    red = Color3.fromRGB(220, 68, 68),
    btnIdle = Color3.fromRGB(36, 44, 60),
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

local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.fromOffset(390, 220)
toastHolder.Position = UDim2.new(0.5, -195, 0, 14)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = screenGui

local toastLayout = Instance.new("UIListLayout", toastHolder)
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Padding = UDim.new(0, 6)
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top

local toastSeq = 0
showToast = function(msg: string, accentColor: Color3?)
    elevate()
    pcall(function()
        local children = toastHolder:GetChildren()
        local frames: { Frame } = {}
        for _, ch in ipairs(children) do
            if ch:IsA("Frame") then
                table.insert(frames, ch)
            end
        end
        while #frames >= 4 do
            local oldest = table.remove(frames, 1)
            if oldest then
                oldest:Destroy()
            end
        end

        toastSeq += 1
        local toast = Instance.new("Frame")
        toast.Name = "Toast_" .. tostring(toastSeq)
        toast.LayoutOrder = toastSeq
        toast.Size = UDim2.fromOffset(386, 34)
        toast.BackgroundColor3 = THEME.bg
        toast.BackgroundTransparency = 0.08
        toast.BorderSizePixel = 0
        toast.Parent = toastHolder
        addCorner(toast, 8)
        addStroke(toast, accentColor or THEME.amber, 1.5)

        local lbl = Instance.new("TextLabel", toast)
        lbl.Size = UDim2.new(1, -20, 1, 0)
        lbl.Position = UDim2.fromOffset(10, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = msg
        lbl.TextColor3 = accentColor or THEME.text
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 11
        lbl.TextTruncate = Enum.TextTruncate.AtEnd

        task.delay(4.2, function()
            if toast and toast.Parent then
                toast:Destroy()
            end
        end)
    end)
end

mainFrame = Instance.new("Frame")
mainFrame.Name = "MainFrame"
mainFrame.Size = UDim2.fromOffset(368, 578)
mainFrame.Position = UDim2.new(0, 22, 0.5, -289)
mainFrame.BackgroundColor3 = THEME.bg
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
;(mainFrame :: any).Draggable = true
mainFrame.Parent = screenGui
addCorner(mainFrame, 10)
addStroke(mainFrame, THEME.border, 1.2)

miniFrame = Instance.new("Frame")
miniFrame.Name = "MiniFrame"
miniFrame.Size = UDim2.fromOffset(220, 36)
miniFrame.Position = mainFrame.Position
miniFrame.BackgroundColor3 = THEME.bg
miniFrame.BorderSizePixel = 0
miniFrame.Active = true
;(miniFrame :: any).Draggable = true
miniFrame.Visible = false
miniFrame.Parent = screenGui
addCorner(miniFrame, 8)
addStroke(miniFrame, THEME.border, 1.2)

local miniStartBtn = Instance.new("TextButton", miniFrame)
miniStartBtn.Size = UDim2.new(1, -44, 1, -8)
miniStartBtn.Position = UDim2.fromOffset(6, 4)
miniStartBtn.BackgroundColor3 = THEME.accent
miniStartBtn.Text = "🎣 FISH: ▶ MULAI"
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

-- Header
local header = Instance.new("Frame", mainFrame)
header.Size = UDim2.new(1, 0, 0, 36)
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
titleLbl.Text = "🎣 AUTO FISHING + SECRET (v916)"
titleLbl.TextColor3 = THEME.text
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 12

local minBtn = Instance.new("TextButton", header)
minBtn.Size = UDim2.fromOffset(26, 24)
minBtn.Position = UDim2.new(1, -60, 0, 6)
minBtn.BackgroundColor3 = THEME.btnIdle
minBtn.Text = "—"
minBtn.TextColor3 = THEME.text
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 12
addCorner(minBtn, 5)

local closeBtn = Instance.new("TextButton", header)
closeBtn.Size = UDim2.fromOffset(26, 24)
closeBtn.Position = UDim2.new(1, -30, 0, 6)
closeBtn.BackgroundColor3 = Color3.fromRGB(165, 48, 48)
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.new(1, 1, 1)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 11
addCorner(closeBtn, 5)

-- Card 1: Status & Radar
local statusCard = Instance.new("Frame", mainFrame)
statusCard.Size = UDim2.new(1, -20, 0, 98)
statusCard.Position = UDim2.fromOffset(10, 44)
statusCard.BackgroundColor3 = THEME.card
statusCard.BorderSizePixel = 0
addCorner(statusCard, 8)
addStroke(statusCard, THEME.border, 1)

local statusLbl = Instance.new("TextLabel", statusCard)
statusLbl.Size = UDim2.new(1, -16, 0, 20)
statusLbl.Position = UDim2.fromOffset(8, 6)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "Status: Siap memancing"
statusLbl.TextColor3 = THEME.accent
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Font = Enum.Font.GothamBold
statusLbl.TextSize = 11
statusLbl.TextTruncate = Enum.TextTruncate.AtEnd

local statsLbl = Instance.new("TextLabel", statusCard)
statsLbl.Size = UDim2.new(1, -16, 0, 18)
statsLbl.Position = UDim2.fromOffset(8, 28)
statsLbl.BackgroundTransparency = 1
statsLbl.Text = "Tangkapan: 0 | Secret: 0/0 | Trash: 0 | Tas: 0/0"
statsLbl.TextColor3 = THEME.text
statsLbl.TextXAlignment = Enum.TextXAlignment.Left
statsLbl.Font = Enum.Font.Gotham
statsLbl.TextSize = 10

local gearLbl = Instance.new("TextLabel", statusCard)
gearLbl.Size = UDim2.new(1, -16, 0, 44)
gearLbl.Position = UDim2.fromOffset(8, 48)
gearLbl.BackgroundTransparency = 1
gearLbl.TextWrapped = true
gearLbl.TextYAlignment = Enum.TextYAlignment.Top
gearLbl.Text = "Memeriksa joran, umpan & air..."
gearLbl.TextColor3 = THEME.muted
gearLbl.TextXAlignment = Enum.TextXAlignment.Left
gearLbl.Font = Enum.Font.Gotham
gearLbl.TextSize = 10

-- Card 1.5: Cast Mode & Cast Power
local castCard = Instance.new("Frame", mainFrame)
castCard.Size = UDim2.new(1, -20, 0, 58)
castCard.Position = UDim2.fromOffset(10, 150)
castCard.BackgroundColor3 = THEME.card
castCard.BorderSizePixel = 0
addCorner(castCard, 8)
addStroke(castCard, THEME.border, 1)

local castTitle = Instance.new("TextLabel", castCard)
castTitle.Size = UDim2.new(1, -16, 0, 16)
castTitle.Position = UDim2.fromOffset(8, 4)
castTitle.BackgroundTransparency = 1
castTitle.Text = "🎯 MODE LEMPAR & TARGET POWER"
castTitle.TextColor3 = THEME.text
castTitle.TextXAlignment = Enum.TextXAlignment.Left
castTitle.Font = Enum.Font.GothamBold
castTitle.TextSize = 10

local castModeBtn = Instance.new("TextButton", castCard)
castModeBtn.Size = UDim2.new(0.5, -11, 0, 28)
castModeBtn.Position = UDim2.fromOffset(8, 24)
castModeBtn.BackgroundColor3 = THEME.accent
castModeBtn.Text = "🌊 Cast: Auto Lempar"
castModeBtn.TextColor3 = Color3.new(1, 1, 1)
castModeBtn.Font = Enum.Font.GothamBold
castModeBtn.TextSize = 9
addCorner(castModeBtn, 6)

local castPowerBtn = Instance.new("TextButton", castCard)
castPowerBtn.Size = UDim2.new(0.5, -11, 0, 28)
castPowerBtn.Position = UDim2.new(0.5, 3, 0, 24)
castPowerBtn.BackgroundColor3 = THEME.blue
castPowerBtn.Text = "🎯 Power: PERFECT!"
castPowerBtn.TextColor3 = Color3.new(1, 1, 1)
castPowerBtn.Font = Enum.Font.GothamBold
castPowerBtn.TextSize = 9
addCorner(castPowerBtn, 6)

-- Card 2: Tap-Tap, Raging & Secret Control
local reelCard = Instance.new("Frame", mainFrame)
reelCard.Size = UDim2.new(1, -20, 0, 144)
reelCard.Position = UDim2.fromOffset(10, 216)
reelCard.BackgroundColor3 = THEME.card
reelCard.BorderSizePixel = 0
addCorner(reelCard, 8)
addStroke(reelCard, THEME.border, 1)

local reelTitle = Instance.new("TextLabel", reelCard)
reelTitle.Size = UDim2.new(1, -16, 0, 18)
reelTitle.Position = UDim2.fromOffset(8, 5)
reelTitle.BackgroundTransparency = 1
reelTitle.Text = "⚡ REEL TAP-TAP & SOLVER SECRET FISH"
reelTitle.TextColor3 = THEME.text
reelTitle.TextXAlignment = Enum.TextXAlignment.Left
reelTitle.Font = Enum.Font.GothamBold
reelTitle.TextSize = 11

local tapPresetRow = Instance.new("Frame", reelCard)
tapPresetRow.Size = UDim2.new(1, -16, 0, 32)
tapPresetRow.Position = UDim2.fromOffset(8, 25)
tapPresetRow.BackgroundTransparency = 1

local tapPresetBtns: { { btn: TextButton, value: number } } = {}
for i, preset in ipairs(TAP_PRESETS) do
    local wFrac = 1 / #TAP_PRESETS
    local btn = Instance.new("TextButton", tapPresetRow)
    btn.Size = UDim2.new(wFrac, -4, 1, 0)
    btn.Position = UDim2.new((i - 1) * wFrac, 2, 0, 0)
    btn.BackgroundColor3 = THEME.btnIdle
    btn.Text = preset.label
    btn.TextColor3 = THEME.text
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 9
    addCorner(btn, 6)
    table.insert(tapPresetBtns, { btn = btn, value = preset.value })
end

local tapFineRow = Instance.new("Frame", reelCard)
tapFineRow.Size = UDim2.new(1, -16, 0, 22)
tapFineRow.Position = UDim2.fromOffset(8, 60)
tapFineRow.BackgroundTransparency = 1

local tapMinusBtn = Instance.new("TextButton", tapFineRow)
tapMinusBtn.Size = UDim2.fromOffset(30, 20)
tapMinusBtn.Position = UDim2.fromOffset(0, 1)
tapMinusBtn.BackgroundColor3 = THEME.btnIdle
tapMinusBtn.Text = "−"
tapMinusBtn.TextColor3 = THEME.text
tapMinusBtn.Font = Enum.Font.GothamBold
tapMinusBtn.TextSize = 13
addCorner(tapMinusBtn, 5)

local tapValLbl = Instance.new("TextLabel", tapFineRow)
tapValLbl.Size = UDim2.new(1, -68, 1, 0)
tapValLbl.Position = UDim2.fromOffset(34, 0)
tapValLbl.BackgroundTransparency = 1
tapValLbl.Text = "Jeda Tap: 0.080s (Maks game 0.067s)"
tapValLbl.TextColor3 = THEME.amber
tapValLbl.Font = Enum.Font.GothamBold
tapValLbl.TextSize = 10

local tapPlusBtn = Instance.new("TextButton", tapFineRow)
tapPlusBtn.Size = UDim2.fromOffset(30, 20)
tapPlusBtn.Position = UDim2.new(1, -30, 0, 1)
tapPlusBtn.BackgroundColor3 = THEME.btnIdle
tapPlusBtn.Text = "+"
tapPlusBtn.TextColor3 = THEME.text
tapPlusBtn.Font = Enum.Font.GothamBold
tapPlusBtn.TextSize = 13
addCorner(tapPlusBtn, 5)

local watchOutBtn = Instance.new("TextButton", reelCard)
watchOutBtn.Size = UDim2.new(0.5, -11, 0, 26)
watchOutBtn.Position = UDim2.fromOffset(8, 86)
watchOutBtn.BackgroundColor3 = THEME.blue
watchOutBtn.Text = "✋ Stop WatchOut: ON"
watchOutBtn.TextColor3 = Color3.new(1, 1, 1)
watchOutBtn.Font = Enum.Font.GothamBold
watchOutBtn.TextSize = 9
addCorner(watchOutBtn, 6)

local autoSecretBtn = Instance.new("TextButton", reelCard)
autoSecretBtn.Size = UDim2.new(0.5, -11, 0, 26)
autoSecretBtn.Position = UDim2.new(0.5, 3, 0, 86)
autoSecretBtn.BackgroundColor3 = THEME.purple
autoSecretBtn.Text = "👑 Auto Secret: ON"
autoSecretBtn.TextColor3 = Color3.new(1, 1, 1)
autoSecretBtn.Font = Enum.Font.GothamBold
autoSecretBtn.TextSize = 9
addCorner(autoSecretBtn, 6)

local inputModeBtn = Instance.new("TextButton", reelCard)
inputModeBtn.Size = UDim2.new(1, -16, 0, 22)
inputModeBtn.Position = UDim2.fromOffset(8, 116)
inputModeBtn.BackgroundColor3 = THEME.btnIdle
inputModeBtn.Text = "🎮 Input Mode: Auto (BtnA → Mouse Klik)"
inputModeBtn.TextColor3 = THEME.text
inputModeBtn.Font = Enum.Font.GothamBold
inputModeBtn.TextSize = 10
addCorner(inputModeBtn, 5)

-- Card 3: Auto Trash (< 185 lb) & Anti-Lag FPS
local trashCard = Instance.new("Frame", mainFrame)
trashCard.Size = UDim2.new(1, -20, 0, 122)
trashCard.Position = UDim2.fromOffset(10, 368)
trashCard.BackgroundColor3 = THEME.card
trashCard.BorderSizePixel = 0
addCorner(trashCard, 8)
addStroke(trashCard, THEME.border, 1)

local trashTitle = Instance.new("TextLabel", trashCard)
trashTitle.Size = UDim2.new(1, -16, 0, 18)
trashTitle.Position = UDim2.fromOffset(8, 5)
trashTitle.BackgroundTransparency = 1
trashTitle.Text = "🗑️ AUTO TRASH IKAN & ANTI-LAG FPS"
trashTitle.TextColor3 = THEME.text
trashTitle.TextXAlignment = Enum.TextXAlignment.Left
trashTitle.Font = Enum.Font.GothamBold
trashTitle.TextSize = 11

local autoTrashBtn = Instance.new("TextButton", trashCard)
autoTrashBtn.Size = UDim2.new(0.55, -10, 0, 26)
autoTrashBtn.Position = UDim2.fromOffset(8, 26)
autoTrashBtn.BackgroundColor3 = THEME.accent
autoTrashBtn.Text = "🗑️ Auto Trash: ON"
autoTrashBtn.TextColor3 = Color3.new(1, 1, 1)
autoTrashBtn.Font = Enum.Font.GothamBold
autoTrashBtn.TextSize = 10
addCorner(autoTrashBtn, 6)

local lbMinusBtn = Instance.new("TextButton", trashCard)
lbMinusBtn.Size = UDim2.fromOffset(26, 26)
lbMinusBtn.Position = UDim2.new(0.55, 2, 0, 26)
lbMinusBtn.BackgroundColor3 = THEME.btnIdle
lbMinusBtn.Text = "−5"
lbMinusBtn.TextColor3 = THEME.text
lbMinusBtn.Font = Enum.Font.GothamBold
lbMinusBtn.TextSize = 10
addCorner(lbMinusBtn, 5)

local lbValLbl = Instance.new("TextLabel", trashCard)
lbValLbl.Size = UDim2.new(0.45, -64, 0, 26)
lbValLbl.Position = UDim2.new(0.55, 30, 0, 26)
lbValLbl.BackgroundTransparency = 1
lbValLbl.Text = "< 185 lb"
lbValLbl.TextColor3 = THEME.amber
lbValLbl.Font = Enum.Font.GothamBold
lbValLbl.TextSize = 11

local lbPlusBtn = Instance.new("TextButton", trashCard)
lbPlusBtn.Size = UDim2.fromOffset(26, 26)
lbPlusBtn.Position = UDim2.new(1, -34, 0, 26)
lbPlusBtn.BackgroundColor3 = THEME.btnIdle
lbPlusBtn.Text = "+5"
lbPlusBtn.TextColor3 = THEME.text
lbPlusBtn.Font = Enum.Font.GothamBold
lbPlusBtn.TextSize = 10
addCorner(lbPlusBtn, 5)

local protectSecretBtn = Instance.new("TextButton", trashCard)
protectSecretBtn.Size = UDim2.new(0.34, -8, 0, 26)
protectSecretBtn.Position = UDim2.fromOffset(8, 58)
protectSecretBtn.BackgroundColor3 = THEME.purple
protectSecretBtn.Text = "👑 Keep Secret"
protectSecretBtn.TextColor3 = Color3.new(1, 1, 1)
protectSecretBtn.Font = Enum.Font.GothamBold
protectSecretBtn.TextSize = 9
addCorner(protectSecretBtn, 6)

local protectPerfectBtn = Instance.new("TextButton", trashCard)
protectPerfectBtn.Size = UDim2.new(0.33, -4, 0, 26)
protectPerfectBtn.Position = UDim2.new(0.34, 4, 0, 58)
protectPerfectBtn.BackgroundColor3 = THEME.accent
protectPerfectBtn.Text = "🎓 Perfect: ON"
protectPerfectBtn.TextColor3 = Color3.new(1, 1, 1)
protectPerfectBtn.Font = Enum.Font.GothamBold
protectPerfectBtn.TextSize = 9
addCorner(protectPerfectBtn, 6)

local fpsGuardBtn = Instance.new("TextButton", trashCard)
fpsGuardBtn.Size = UDim2.new(0.33, -10, 0, 26)
fpsGuardBtn.Position = UDim2.new(0.67, 2, 0, 58)
fpsGuardBtn.BackgroundColor3 = THEME.blue
fpsGuardBtn.Text = "🚀 Hide Drops"
fpsGuardBtn.TextColor3 = Color3.new(1, 1, 1)
fpsGuardBtn.Font = Enum.Font.GothamBold
fpsGuardBtn.TextSize = 9
addCorner(fpsGuardBtn, 6)

local wrongEnvBtn = Instance.new("TextButton", trashCard)
wrongEnvBtn.Size = UDim2.new(0.34, -8, 0, 24)
wrongEnvBtn.Position = UDim2.fromOffset(8, 90)
wrongEnvBtn.BackgroundColor3 = THEME.blue
wrongEnvBtn.Text = "💧 Cek Air: ON"
wrongEnvBtn.TextColor3 = Color3.new(1, 1, 1)
wrongEnvBtn.Font = Enum.Font.GothamBold
wrongEnvBtn.TextSize = 9
addCorner(wrongEnvBtn, 5)

local autoBaitBtn = Instance.new("TextButton", trashCard)
autoBaitBtn.Size = UDim2.new(0.33, -4, 0, 24)
autoBaitBtn.Position = UDim2.new(0.34, 4, 0, 90)
autoBaitBtn.BackgroundColor3 = THEME.btnIdle
autoBaitBtn.Text = "🪱 AutoBait: OFF"
autoBaitBtn.TextColor3 = THEME.text
autoBaitBtn.Font = Enum.Font.GothamBold
autoBaitBtn.TextSize = 9
addCorner(autoBaitBtn, 5)

local staffGuardBtn = Instance.new("TextButton", trashCard)
staffGuardBtn.Size = UDim2.new(0.33, -10, 0, 24)
staffGuardBtn.Position = UDim2.new(0.67, 2, 0, 90)
staffGuardBtn.BackgroundColor3 = THEME.blue
staffGuardBtn.Text = "🛡️ Staff: ON"
staffGuardBtn.TextColor3 = Color3.new(1, 1, 1)
staffGuardBtn.Font = Enum.Font.GothamBold
staffGuardBtn.TextSize = 9
addCorner(staffGuardBtn, 5)

-- Bottom Row
local startBtn = Instance.new("TextButton", mainFrame)
startBtn.Size = UDim2.new(0.56, -14, 0, 40)
startBtn.Position = UDim2.fromOffset(10, 532)
startBtn.BackgroundColor3 = THEME.accent
startBtn.Text = "▶ MULAI AUTO FISHING"
startBtn.TextColor3 = Color3.new(1, 1, 1)
startBtn.Font = Enum.Font.GothamBold
startBtn.TextSize = 11
addCorner(startBtn, 8)

local trashNowBtn = Instance.new("TextButton", mainFrame)
trashNowBtn.Size = UDim2.new(0.44, -8, 0, 40)
trashNowBtn.Position = UDim2.new(0.56, -2, 0, 532)
trashNowBtn.BackgroundColor3 = THEME.amber
trashNowBtn.Text = "🗑️ Trash Ikan < 185 lb"
trashNowBtn.TextColor3 = Color3.fromRGB(20, 20, 20)
trashNowBtn.Font = Enum.Font.GothamBold
trashNowBtn.TextSize = 10
addCorner(trashNowBtn, 8)

-- Info Hint Bar above bottom buttons
local hintLbl = Instance.new("TextLabel", mainFrame)
hintLbl.Size = UDim2.new(1, -20, 0, 32)
hintLbl.Position = UDim2.fromOffset(10, 496)
hintLbl.BackgroundTransparency = 1
hintLbl.TextWrapped = true
hintLbl.Text = "💡 Secret Fish aktif! Saat hijau muncul (Hold zone), script otomatis menahan & melepas tepat di atas monster."
hintLbl.TextColor3 = THEME.muted
hintLbl.TextXAlignment = Enum.TextXAlignment.Left
hintLbl.Font = Enum.Font.Gotham
hintLbl.TextSize = 9

-- =========================================================================
-- 🔄 UI REFRESH FUNCTIONS
-- =========================================================================
local function refreshConfigUI()
    if State.castMode == "manual" then
        castModeBtn.Text = "✋ Cast: Manual (Auto Hook)"
        castModeBtn.BackgroundColor3 = THEME.amber
        castModeBtn.TextColor3 = Color3.fromRGB(20, 20, 20)
        castPowerBtn.Text = "🎯 Power: Lempar Sendiri"
        castPowerBtn.BackgroundColor3 = THEME.btnIdle
        castPowerBtn.TextColor3 = THEME.muted
        hintLbl.Text = "✋ Mode Manual aktif: kamu lempar kail sendiri, script otomatis Tap-Tap & Secret Fight saat tersambar!"
    else
        castModeBtn.Text = "🌊 Cast: Auto Lempar"
        castModeBtn.BackgroundColor3 = THEME.accent
        castModeBtn.TextColor3 = Color3.new(1, 1, 1)
        castPowerBtn.TextColor3 = Color3.new(1, 1, 1)
        if State.castPowerMode == "good_perfect" then
            castPowerBtn.Text = "🎯 Power: GOOD–PERFECT"
            castPowerBtn.BackgroundColor3 = THEME.blue
        else
            castPowerBtn.Text = "🎯 Power: PERFECT! (95%+)"
            castPowerBtn.BackgroundColor3 = THEME.blue
        end
        hintLbl.Text = "💡 Auto Cast & Secret v916! Ikan Perfect (Trainable) terlindungi, Derby 20:00 WIB (3x Secret) & Fish Frenzy aman."
    end

    State.tapInterval = math.clamp(math.round(State.tapInterval * 1000) / 1000, 0.067, 0.250)
    tapValLbl.Text = string.format("Jeda Tap: %.3fs (Limit 0.067s)", State.tapInterval)

    for _, p in ipairs(tapPresetBtns) do
        local isMatch = math.abs(p.value - State.tapInterval) < 0.002
        p.btn.BackgroundColor3 = if isMatch then THEME.amber else THEME.btnIdle
        p.btn.TextColor3 = if isMatch then Color3.fromRGB(20, 20, 20) else THEME.text
    end

    watchOutBtn.Text = if State.stopOnWatchOut then "✋ Stop WatchOut: ON" else "✋ Stop WatchOut: OFF"
    watchOutBtn.BackgroundColor3 = if State.stopOnWatchOut then THEME.blue else THEME.btnIdle

    autoSecretBtn.Text = if State.autoSecret then "👑 Auto Secret: ON" else "👑 Auto Secret: OFF"
    autoSecretBtn.BackgroundColor3 = if State.autoSecret then THEME.purple else THEME.btnIdle

    local modeLabel = if State.inputMode == "mouse" then "Mouse Klik Only"
        elseif State.inputMode == "buttonA" then "Gamepad ButtonA Only"
        else ("Auto (" .. (if State.resolvedAutoInput == "mouse" then "Mouse" else "BtnA → Mouse") .. ")")
    inputModeBtn.Text = "🎮 Input Mode: " .. modeLabel

    autoTrashBtn.Text = if State.autoTrash then "🗑️ Auto Trash: ON" else "🗑️ Auto Trash: OFF"
    autoTrashBtn.BackgroundColor3 = if State.autoTrash then THEME.accent else THEME.btnIdle

    State.trashBelowLb = math.clamp(State.trashBelowLb, 10, 205)
    lbValLbl.Text = string.format("< %d lb", State.trashBelowLb)
    trashNowBtn.Text = string.format("🗑️ Trash Ikan < %d lb", State.trashBelowLb)

    protectSecretBtn.Text = if State.protectSecret then "👑 Secret: ON" else "👑 Secret: OFF"
    protectSecretBtn.BackgroundColor3 = if State.protectSecret then THEME.purple else THEME.btnIdle

    protectPerfectBtn.Text = if State.protectPerfect then "🎓 Perfect: ON" else "🎓 Perfect: OFF"
    protectPerfectBtn.BackgroundColor3 = if State.protectPerfect then THEME.accent else THEME.btnIdle

    fpsGuardBtn.Text = if State.fpsDropGuard then "🚀 HideDrop: ON" else "🚀 HideDrop: OFF"
    fpsGuardBtn.BackgroundColor3 = if State.fpsDropGuard then THEME.blue else THEME.btnIdle

    wrongEnvBtn.Text = if State.blockWrongEnv then "💧 Cek Air: ON" else "💧 Cek Air: OFF"
    wrongEnvBtn.BackgroundColor3 = if State.blockWrongEnv then THEME.blue else THEME.btnIdle

    autoBaitBtn.Text = if State.autoSwitchBait then "🪱 AutoBait: ON" else "🪱 AutoBait: OFF"
    autoBaitBtn.BackgroundColor3 = if State.autoSwitchBait then THEME.blue else THEME.btnIdle

    staffGuardBtn.Text = if State.staffGuard then "🛡️ Staff: ON" else "🛡️ Staff: OFF"
    staffGuardBtn.BackgroundColor3 = if State.staffGuard then THEME.blue else THEME.btnIdle
end

local function refreshRunningButtons()
    if State.running then
        startBtn.Text = "⏹ STOP FISHING"
        startBtn.BackgroundColor3 = THEME.red
        miniStartBtn.Text = "🎣 FISH: ⏹ STOP"
        miniStartBtn.BackgroundColor3 = THEME.red
    else
        startBtn.Text = "▶ MULAI AUTO FISHING"
        startBtn.BackgroundColor3 = THEME.accent
        miniStartBtn.Text = "🎣 FISH: ▶ MULAI"
        miniStartBtn.BackgroundColor3 = THEME.accent
    end
end

local function setStatus(text: string, color: Color3?)
    State.lastStatus = text
    statusLbl.Text = "Status: " .. text
    statusLbl.TextColor3 = color or THEME.accent
end

local function refreshLiveRadar()
    local gc, world, fishingMod = resolveEngines()
    local usedSlots = (gc and gc.inv and type(gc.inv.used) == "function" and gc.inv:used())
        or (gc and gc.inv and type(gc.inv.slots) == "table" and #gc.inv.slots) or 0
    local cap = (gc and gc.inv and gc.inv.capacity) or 0
    statsLbl.Text = string.format(
        "Panen: %d | Secret: %d/%d | Trash: %d | Tas: %d/%d",
        State.catchesCount,
        State.secretWon,
        State.secretSeen,
        State.trashedCount,
        usedSlots,
        cap
    )

    if not gc or not world or not world.fishing or not fishingMod then
        gearLbl.Text = "⏳ Menunggu masuk ke World Growblox..."
        gearLbl.TextColor3 = THEME.muted
        return
    end

    local rodId = getEquippedRod(gc, fishingMod)
    local baitId = pickAvailableBait(gc, world, world.fishing, fishingMod)
    local rodText = if rodId then getItemNameSafe(gc, rodId) else "❌ Tidak pakai Joran"
    local baitQty = if baitId and gc.inv then (gc.inv:count(baitId) or 0) else 0
    local baitText = if baitId then string.format("%s (%d)", getItemNameSafe(gc, baitId), baitQty) else "❌ Pilih Umpan!"

    local target, anyWater = findWaterTargets(gc, world, world.fishing, fishingMod, baitId)
    local totalF, underF, _ = countInventoryFishStats(gc, fishingMod)
    local groundRoleCount, groundRoleName = countGroundRoleDrops(gc)
    local fishSummary = if totalF > 0 then string.format(" | Ikan Tas: %d (%d < %dlb)", totalF, underF, State.trashBelowLb) else ""
    if groundRoleCount > 0 then
        fishSummary ..= string.format(" | ⚠ %dx %s di air!", groundRoleCount, groundRoleName or "Role")
    end

    if not rodId then
        gearLbl.Text = string.format("⚠ Joran belum dipakai! Umpan: %s%s", baitText, fishSummary)
        gearLbl.TextColor3 = THEME.amber
    elseif not anyWater then
        gearLbl.Text = string.format("⚠ Berdiri sebelah air (±1 tile) | Joran: %s%s", rodText, fishSummary)
        gearLbl.TextColor3 = THEME.amber
    elseif target and baitId and not target.fits then
        gearLbl.Text = string.format("⚠ Umpan (%s) ≠ Air (%s)! Akan jadi Chunk%s", baitText, target.env or "normal", fishSummary)
        gearLbl.TextColor3 = THEME.amber
    else
        local envName = (target and target.env) or "normal"
        local bonusStr = ""
        if fishingMod and type(fishingMod.helpOf) == "function" then
            local okH, spdMul, secMul = pcall(fishingMod.helpOf, gc.worn, rodId)
            elevate()
            if okH and type(spdMul) == "number" and type(secMul) == "number" and (spdMul > 1.01 or secMul > 1.01) then
                bonusStr = string.format(" | ⚡%.2fx Sec%.2fx", spdMul, secMul)
            end
        end
        if fishingMod and type(fishingMod.keepBait) == "function" then
            local okK, keepPct = pcall(fishingMod.keepBait, gc.worn)
            elevate()
            if okK and type(keepPct) == "number" and keepPct > 0 then
                bonusStr ..= string.format(" Save%d%%", math.round(keepPct * 100))
            end
        end
        gearLbl.Text = string.format("✅ %s | %s | %s%s%s", rodText, baitText, envName, bonusStr, fishSummary)
        gearLbl.TextColor3 = THEME.accent
    end
end

-- =========================================================================
-- 🏆 SOLVER MINIGAME: 1) TAP-TAP NORMAL + RAGE GUARD, 2) SECRET FIGHT FISIKA
-- =========================================================================
local function handleNormalReel(gc: any, fishingUI: any): string
    local startProg: number? = nil
    local tapsSent = 0
    local firstGoClock: number? = nil
    local lastTapClock = 0
    local didFlipFallback = false

    while State.running do
        local sf = findSecretFightRefs()
        if sf then
            releaseAllInputs()
            return "secret"
        end

        local active, rState, prog = isNormalReelVisible()
        local isRaging = (rState == "off")

        if not active then
            releaseAllInputs()
            return "done"
        end

        if startProg == nil then
            startProg = prog
        end

        if State.inputMode == "auto" and State.resolvedAutoInput == "buttonA" and not didFlipFallback and firstGoClock and tapsSent >= 5 then
            if (os.clock() - firstGoClock) >= 0.45 and math.abs(prog - (startProg or prog)) <= 0.004 then
                didFlipFallback = true
                State.resolvedAutoInput = "mouse"
                pcall(refreshConfigUI)
            end
        end

        if isRaging then
            setStatus("🛑 RAGING! Tahan / Jangan Tap!", THEME.red)
        elseif rState == "wait" and State.stopOnWatchOut then
            setStatus("⚠ Watch out... Bersiap berhenti tap!", THEME.amber)
        elseif rState == "go" or (rState == "wait" and not State.stopOnWatchOut) then
            if not firstGoClock then
                firstGoClock = os.clock()
            end
            setStatus(string.format("⚡ Tap-Tap Reel (%.0f%%)...", prog * 100), THEME.accent)
            local now = os.clock()
            local minGap = math.max(REEL_MIN_INTERVAL, State.tapInterval)
            if (now - lastTapClock) >= minGap then
                lastTapClock = now
                tapsSent += 1
                sendQuickTap()
            end
        end

        RunService.RenderStepped:Wait()
    end

    releaseAllInputs()
    return "stopped"
end

local function handleSecretFight(): boolean
    State.secretSeen += 1
    local estVel = 0
    local prevZoneLeft: number? = nil
    local prevMonsterX: number? = nil
    local monsterVel = 0
    local prevClock = os.clock()
    local fightStart = prevClock
    local holdStartedAt: number? = nil
    local didFlipFallback = false
    local lastFill = 0.35

    while State.running do
        if not State.autoSecret then
            releaseAllInputs()
            setStatus("👑 Secret Fight muncul (Auto Secret OFF — mainkan manual!)", THEME.purple)
            if not findSecretFightRefs() then break end
            task.wait(0.1)
            continue
        end

        local refs = findSecretFightRefs()
        if not refs then
            break
        end

        local fillFrac = refs.fill.Size.X.Scale
        lastFill = fillFrac
        if fillFrac >= 0.998 or fillFrac <= 0.002 or (os.clock() - fightStart) > 30.5 then
            break
        end

        local trackW = math.max(1, refs.track.Size.X.Offset)
        local zoneW = math.clamp(refs.zone.Size.X.Offset / trackW, 0.08, 0.9)
        local zoneHalf = zoneW * 0.5
        local zoneLeft = math.clamp(refs.zone.Position.X.Offset / trackW, 0, 1 - zoneW)
        local zoneCenter = zoneLeft + zoneHalf
        local monsterX = math.clamp(refs.monster.Position.X.Offset / trackW, 0, 1)

        local now = os.clock()
        local dt = math.clamp(now - prevClock, 0.001, 0.05)
        prevClock = now

        if prevZoneLeft ~= nil then
            local obsVel = (zoneLeft - prevZoneLeft) / dt
            if zoneLeft <= 0.002 and estVel < 0 then
                estVel = -estVel * 0.35
            elseif zoneLeft >= (1 - zoneW - 0.002) and estVel > 0 then
                estVel = -estVel * 0.35
            else
                estVel = estVel * 0.72 + math.clamp(obsVel, -SECRET_MAX_VEL, SECRET_MAX_VEL) * 0.28
            end
        end
        prevZoneLeft = zoneLeft

        if prevMonsterX ~= nil then
            local rawMVel = math.clamp((monsterX - prevMonsterX) / dt, -2.5, 2.5)
            monsterVel = monsterVel * 0.65 + rawMVel * 0.35
        end
        prevMonsterX = monsterX

        -- Fallback otomatis ButtonA -> Mouse jika setelah ditahan 0.28s zona malah jatuh ke kiri
        local currentlyHeld = activeHeldButtonA or activeHeldMouse
        if State.inputMode == "auto" and State.resolvedAutoInput == "buttonA" and not didFlipFallback then
            if currentlyHeld then
                holdStartedAt = holdStartedAt or now
                if (now - holdStartedAt) >= 0.28 and estVel < -0.20 and zoneLeft < 0.36 then
                    didFlipFallback = true
                    releaseAllInputs()
                    State.resolvedAutoInput = "mouse"
                    pcall(refreshConfigUI)
                end
            else
                holdStartedAt = nil
            end
        end

        local targetCenter = math.clamp(monsterX + monsterVel * 0.045, zoneHalf, 1 - zoneHalf)
        local shouldHold: boolean

        if targetCenter <= (zoneHalf + 0.005) and zoneLeft <= 0.005 then
            shouldHold = false
        elseif targetCenter >= (1 - zoneHalf - 0.005) and zoneLeft >= (1 - zoneW - 0.005) then
            shouldHold = true
        else
            local stopDist = (estVel * math.abs(estVel)) / (2 * SECRET_ACCEL)
            local predictedCenter = zoneCenter + estVel * dt * 0.5 + stopDist
            shouldHold = predictedCenter < targetCenter
        end

        setHoldInput(shouldHold)
        local accel = if shouldHold then SECRET_ACCEL else -SECRET_ACCEL
        estVel = math.clamp(estVel + accel * dt, -SECRET_MAX_VEL, SECRET_MAX_VEL)

        setStatus(string.format("👑 SECRET FIGHT! Bar: %.0f%% | %s", fillFrac * 100, if shouldHold then "HOLD ➔" else "RELEASE ⬅"), THEME.purple)
        RunService.RenderStepped:Wait()
    end

    releaseAllInputs()
    local waitEnd = os.clock()
    while State.running and findSecretFightRefs() and (os.clock() - waitEnd) < 2.2 do
        task.wait(0.05)
    end

    if lastFill >= 0.90 then
        State.secretWon += 1
        setStatus("🎉 SECRET FISH BERHASIL DITANGKAP!", THEME.accent)
        return true
    else
        setStatus("⚠ Secret Fight berakhir.", THEME.amber)
        return false
    end
end

local function playChargeAndGradeVisual(gc: any, world: any, fishingMod: any, targetPower: number): boolean
    elevate()
    local fishingTbl: any = world and rawget(world, "fishing")
    if type(fishingTbl) ~= "table" then
        return true
    end

    local reelUI = resolveFishReelUI(world)
    if type(reelUI) ~= "table" then
        return true
    end

    local testBarPos = getChargeScreenPos(gc)
    if not testBarPos then
        return true
    end

    local chargeRaw = fishingMod and rawget(fishingMod, "CHARGE")
    local chargeBase = if type(chargeRaw) == "number" and chargeRaw > 0 then chargeRaw else 0.85
    local duration = math.clamp(chargeBase * targetPower * 0.7, 0.35, 0.70)
    local startClock = os.clock()

    while State.running and State.castMode ~= "manual" do
        if findSecretFightRefs() then
            clearChargeVisual(world)
            return false
        end
        local reelActive = isNormalReelVisible()
        if reelActive then
            clearChargeVisual(world)
            return false
        end
        if type(rawget(fishingTbl, "fishing")) == "function" then
            local okF, activeF = pcall(fishingTbl.fishing)
            elevate()
            if okF and activeF then
                clearChargeVisual(world)
                return false
            end
        end

        local elapsed = os.clock() - startClock
        local alpha = math.clamp(elapsed / duration, 0, 1)
        -- Kurva halus dari power awal menuju targetPower agar bar dan tarikan lengan joran natural
        local curPower = math.clamp(0.05 + (targetPower - 0.05) * alpha, 0, 1)
        local barPos = getChargeScreenPos(gc)
        if barPos then
            pcall(function()
                fishingTbl.ARM = REST_FISHING_ARM + (-60 * (0.35 + 0.65 * curPower))
            end)
            pcall(reelUI.charge, curPower, barPos)
            elevate()
        end

        if alpha >= 1 then
            break
        end
        RunService.RenderStepped:Wait()
    end

    if not State.running or State.castMode == "manual" then
        clearChargeVisual(world)
        return false
    end

    clearChargeVisual(world)
    local _, labelPos = getChargeScreenPos(gc)
    if labelPos then
        pcall(reelUI.graded, targetPower, labelPos)
        elevate()
    end
    return true
end

-- =========================================================================
-- 🛑 STOP & MAIN FISHING LOOP
-- =========================================================================
local function stopWorker(reasonMsg: string?, reasonColor: Color3?)
    elevate()
    State.running = false
    pcall(clearChargeVisual, World)
    releaseAllInputs()
    if activeThread and activeThread ~= coroutine.running() then
        pcall(task.cancel, activeThread)
    end
    activeThread = nil
    pcall(refreshRunningButtons)
    if reasonMsg then
        pcall(setStatus, reasonMsg, reasonColor or THEME.muted)
    end
    pcall(refreshLiveRadar)
end

local function startWorker()
    elevate()
    if State.running then return end
    local gc, world, fishingMod = resolveEngines()
    if not gc or not world or not world.fishing or not fishingMod or (world.w or 0) <= 0 or world.name == "" then
        setStatus("❌ Masuk ke world dulu sebelum mulai!", THEME.red)
        return
    end

    local hasStaff, staffName = checkStaffPresent()
    if hasStaff then
        setStatus("🚨 Staff terdeteksi: " .. tostring(staffName), THEME.red)
        return
    end

    State.running = true
    pcall(refreshRunningButtons)

    activeThread = task.spawn(function()
        elevate()
        local lastTrashAt = 0
        local lastManualRadarAt = 0

        while State.running do
            elevate()
            gc, world, fishingMod = resolveEngines()
            if not gc or not world or not world.fishing or (world.w or 0) <= 0 or world.name == "" then
                stopWorker("⚠ Keluar dari world — berhenti", THEME.amber)
                break
            end

            local hasStaff, staffName = checkStaffPresent()
            if hasStaff then
                stopWorker("🚨 STAFF MASUK: " .. tostring(staffName), THEME.red)
                break
            end

            -- 1. Prioritas tertinggi: jika SecretFight sudah muncul
            if findSecretFightRefs() then
                handleSecretFight()
                State.catchesCount += 1
                task.wait(0.20)
                applyFpsDropGuard(gc)
                if State.autoTrash then
                    trashFishBelowThreshold(gc, world, fishingMod)
                    lastTrashAt = os.clock()
                else
                    syncFishWeights(gc, world)
                end
                pcall(refreshLiveRadar)
                task.wait(0.25)
                continue
            end

            -- 2. Jika FishReelUI normal sedang muncul
            local reelVis = isNormalReelVisible()
            if reelVis then
                local res = handleNormalReel(gc, world.fishing)
                if res == "secret" and State.running then
                    handleSecretFight()
                end
                -- Tunggu server reply Fish.reel / munculnya SecretFight (max 2.5s)
                local rpcWait = os.clock()
                while State.running and (os.clock() - rpcWait) < 2.5 do
                    if findSecretFightRefs() then
                        handleSecretFight()
                        break
                    end
                    local okF, stillF = pcall(world.fishing.fishing)
                    elevate()
                    if not okF or not stillF then
                        break
                    end
                    task.wait(0.04)
                end

                -- Beri jeda singkat agar server sempat commit slots/InventorySync sebelum GetInventory & AutoTrash
                task.wait(0.15)
                State.catchesCount += 1
                applyFpsDropGuard(gc)
                if State.autoTrash then
                    setStatus(string.format("🗑️ Mengecek ikan < %d lb...", State.trashBelowLb), THEME.amber)
                    trashFishBelowThreshold(gc, world, fishingMod)
                    lastTrashAt = os.clock()
                else
                    syncFishWeights(gc, world)
                end
                pcall(refreshLiveRadar)
                task.wait(State.castDelay)
                continue
            end

            -- 3. Jika sedang menunggu ikan gigit umpan (Waiting Bite) atau player sedang charge lempar manual
            local okF, isCastActive = pcall(world.fishing.fishing)
            elevate()
            if okF and isCastActive then
                local cast = if lp and type(world.fishing.castOf) == "function" then world.fishing.castOf((lp :: Player).UserId) else nil
                elevate()
                if State.castMode == "manual" and not cast then
                    setStatus("✋ Tahan/lepaskan kail di air (target GOOD–PERFECT!)...", THEME.amber)
                    task.wait(0.05)
                else
                    local waitSecs = if cast and cast.at then (os.clock() - cast.at) else 0
                    local prefix = if State.castMode == "manual" then "✋ [Manual] " else "🎣 "
                    setStatus(string.format("%sMenunggu ikan menyambar... (%.1fs)", prefix, waitSecs), THEME.blue)

                    if State.castMode ~= "manual" and waitSecs > 25 then
                        -- Pemulihan hanya di mode Auto Cast jika cast ter-stuck > 25s
                        pcall(world.fishing.clear)
                        elevate()
                        task.wait(0.4)
                    else
                        task.wait(0.06)
                    end
                end
                continue
            end

            -- 4. Pause saat mengetik chat atau menu dialog terbuka
            if UserInputService:GetFocusedTextBox() ~= nil then
                setStatus("⏸ Pause: chat/textbox sedang aktif", THEME.amber)
                task.wait(0.2)
                continue
            end
            if gc.menuUI and type(gc.menuUI.blocking) == "function" then
                local okB, isBlk = pcall(gc.menuUI.blocking)
                elevate()
                if okB and isBlk then
                    setStatus("⏸ Pause: tutup dialog/tas dulu", THEME.amber)
                    task.wait(0.2)
                    continue
                end
            end

            -- 5. Bersihkan ikan < 185 lb periodik sebelum lemparan baru
            if State.autoTrash and (os.clock() - lastTrashAt) >= 4.0 then
                trashFishBelowThreshold(gc, world, fishingMod)
                lastTrashAt = os.clock()
            end
            applyFpsDropGuard(gc)

            -- 5.5 Jika Mode Lempar Manual: tunggu player melempar sendiri, jangan auto cast!
            if State.castMode == "manual" then
                setStatus("✋ Siap! Lempar pancing manual — auto reel aktif saat disambar", THEME.accent)
                local nowR = os.clock()
                if (nowR - lastManualRadarAt) >= 1.5 then
                    lastManualRadarAt = nowR
                    pcall(refreshLiveRadar)
                end
                task.wait(0.08)
                continue
            end

            -- 6. Validasi Joran, Umpan & Air
            local rodId = getEquippedRod(gc, fishingMod)
            if not rodId then
                setStatus("❌ Pakai Fishing Rod di slot tangan dulu!", THEME.red)
                pcall(refreshLiveRadar)
                task.wait(0.75)
                continue
            end

            local baitId = pickAvailableBait(gc, world, world.fishing, fishingMod)
            if not baitId then
                setStatus("❌ Umpan habis / belum dipilih!", THEME.red)
                pcall(refreshLiveRadar)
                task.wait(0.75)
                continue
            end
            if gc.inv and gc.inv.selected ~= baitId and type(gc.inv.select) == "function" then
                pcall(gc.inv.select, gc.inv, baitId)
            end

            local waterTarget, anyWater = findWaterTargets(gc, world, world.fishing, fishingMod, baitId)
            if not anyWater or not waterTarget then
                setStatus("❌ Berdiri di sebelah tile air (±1 tile)!", THEME.red)
                pcall(refreshLiveRadar)
                task.wait(0.6)
                continue
            end
            if State.blockWrongEnv and not waterTarget.fits then
                setStatus(string.format("⚠ Umpan ≠ air (%s)! Aktifkan AutoBait atau ubah umpan.", waterTarget.env or "normal"), THEME.amber)
                pcall(refreshLiveRadar)
                task.wait(0.8)
                continue
            end

            -- 7. Lempar kail dengan animasi bar charge + popup grade (PERFECT! / GREAT! / GOOD)
            local power = if State.castPowerMode == "good_perfect"
                then (0.55 + math.random() * 0.445)
                else (0.955 + math.random() * 0.040)
            local gradeLabel = if power >= 0.95 then "PERFECT!" elseif power >= 0.80 then "GREAT!" elseif power >= 0.50 then "GOOD" else "OK"
            setStatus(string.format("🎯 Tarik kail (%d, %d) — %s", waterTarget.x, waterTarget.y, gradeLabel), THEME.accent)
            local castReady = playChargeAndGradeVisual(gc, world, fishingMod, power)
            if not castReady then
                continue
            end
            setStatus(string.format("🌊 Lempar kail (%d, %d) — %s", waterTarget.x, waterTarget.y, gradeLabel), THEME.accent)
            pcall(world.fishing.cast, waterTarget.x, waterTarget.y, baitId, power)
            elevate()

            -- Tunggu konfirmasi cast masuk ke world.fishing.fishing()
            local cWait = os.clock()
            while State.running and (os.clock() - cWait) < 1.8 do
                local okNow, activeNow = pcall(world.fishing.fishing)
                elevate()
                if okNow and activeNow then
                    break
                end
                task.wait(0.05)
            end

            pcall(refreshLiveRadar)
            task.wait(0.15)
        end

        releaseAllInputs()
    end)
end

-- =========================================================================
-- 🔗 UI EVENTS & LISTENERS
-- =========================================================================
castModeBtn.MouseButton1Click:Connect(function()
    elevate()
    State.castMode = if State.castMode == "auto" then "manual" else "auto"
    refreshConfigUI()
end)

castPowerBtn.MouseButton1Click:Connect(function()
    elevate()
    if State.castMode == "manual" then
        showToast("ℹ️ Power diatur manual oleh tahanan klikmu di air!", THEME.blue)
        return
    end
    State.castPowerMode = if State.castPowerMode == "perfect" then "good_perfect" else "perfect"
    refreshConfigUI()
end)

for _, preset in ipairs(tapPresetBtns) do
    preset.btn.MouseButton1Click:Connect(function()
        elevate()
        State.tapInterval = preset.value
        refreshConfigUI()
    end)
end

tapMinusBtn.MouseButton1Click:Connect(function()
    elevate()
    State.tapInterval = math.max(0.067, State.tapInterval - 0.005)
    refreshConfigUI()
end)

tapPlusBtn.MouseButton1Click:Connect(function()
    elevate()
    State.tapInterval = math.min(0.250, State.tapInterval + 0.005)
    refreshConfigUI()
end)

watchOutBtn.MouseButton1Click:Connect(function()
    elevate()
    State.stopOnWatchOut = not State.stopOnWatchOut
    refreshConfigUI()
end)

autoSecretBtn.MouseButton1Click:Connect(function()
    elevate()
    State.autoSecret = not State.autoSecret
    refreshConfigUI()
end)

inputModeBtn.MouseButton1Click:Connect(function()
    elevate()
    if State.inputMode == "auto" then
        State.inputMode = "mouse"
    elseif State.inputMode == "mouse" then
        State.inputMode = "buttonA"
    else
        State.inputMode = "auto"
        State.resolvedAutoInput = "buttonA"
    end
    refreshConfigUI()
end)

autoTrashBtn.MouseButton1Click:Connect(function()
    elevate()
    State.autoTrash = not State.autoTrash
    refreshConfigUI()
end)

lbMinusBtn.MouseButton1Click:Connect(function()
    elevate()
    State.trashBelowLb = math.max(10, State.trashBelowLb - 5)
    refreshConfigUI()
    refreshLiveRadar()
end)

lbPlusBtn.MouseButton1Click:Connect(function()
    elevate()
    State.trashBelowLb = math.min(205, State.trashBelowLb + 5)
    refreshConfigUI()
    refreshLiveRadar()
end)

protectSecretBtn.MouseButton1Click:Connect(function()
    elevate()
    State.protectSecret = not State.protectSecret
    refreshConfigUI()
    refreshLiveRadar()
end)

protectPerfectBtn.MouseButton1Click:Connect(function()
    elevate()
    State.protectPerfect = not State.protectPerfect
    refreshConfigUI()
    refreshLiveRadar()
end)

fpsGuardBtn.MouseButton1Click:Connect(function()
    elevate()
    State.fpsDropGuard = not State.fpsDropGuard
    refreshConfigUI()
end)

wrongEnvBtn.MouseButton1Click:Connect(function()
    elevate()
    State.blockWrongEnv = not State.blockWrongEnv
    refreshConfigUI()
end)

autoBaitBtn.MouseButton1Click:Connect(function()
    elevate()
    State.autoSwitchBait = not State.autoSwitchBait
    refreshConfigUI()
    refreshLiveRadar()
end)

staffGuardBtn.MouseButton1Click:Connect(function()
    elevate()
    State.staffGuard = not State.staffGuard
    refreshConfigUI()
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

trashNowBtn.MouseButton1Click:Connect(function()
    elevate()
    local gc, world, fishingMod = resolveEngines()
    if not gc or not world or not fishingMod then
        setStatus("❌ Masuk ke world dulu!", THEME.red)
        return
    end
    setStatus(string.format("🗑️ Menyinkronkan & trash ikan < %d lb...", State.trashBelowLb), THEME.amber)
    task.spawn(function()
        elevate()
        local cnt, sumLb, repaired = trashFishBelowThreshold(gc, world, fishingMod, true)
        if cnt > 0 then
            setStatus(string.format("✅ Selesai recycle %d ikan (total %d lb)!", cnt, sumLb), THEME.accent)
            showToast(string.format("✅ Total Recycled: %d ikan (%d lb)", cnt, sumLb), THEME.accent)
        elseif repaired then
            setStatus("🔄 Sinkronisasi stack ikan tas selesai — siap drop!", THEME.accent)
            showToast("🔄 Stack ikan tas disinkronkan dari server (siap drop)!", THEME.accent)
        else
            setStatus(string.format("✨ Tidak ada ikan < %d lb di tas.", State.trashBelowLb), THEME.blue)
            showToast(string.format("✨ Tidak ada ikan < %d lb di tas.", State.trashBelowLb), THEME.blue)
        end
        pcall(refreshLiveRadar)
    end)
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

local function ensureInvAutoHealHook(gc: any, world: any?)
    if not gc or not gc.inv or not gc.inv.changed or not gc.inv.changed.Event then
        return
    end
    if hookedInvInstance == gc.inv and hookedInvConn and hookedInvConn.Connected then
        return
    end
    if hookedInvConn then
        pcall(function() (hookedInvConn :: RBXScriptConnection):Disconnect() end)
        hookedInvConn = nil
    end
    hookedInvInstance = gc.inv
    local okC, conn = pcall(function()
        return gc.inv.changed.Event:Connect(function()
            elevate()
            if isSyncingInventory or isTrashingNow or invHealPending then
                return
            end
            if not screenGui or not screenGui.Parent then
                return
            end
            if not hasFishInvMismatch(gc) then
                return
            end
            invHealPending = true
            task.delay(0.55, function()
                elevate()
                invHealPending = false
                if not screenGui or not screenGui.Parent or isSyncingInventory or isTrashingNow then
                    return
                end
                local curGc, curWorld = resolveEngines()
                if curGc and hasFishInvMismatch(curGc) then
                    syncFishWeights(curGc, curWorld or world)
                    pcall(refreshLiveRadar)
                end
            end)
        end)
    end)
    elevate()
    if okC and conn then
        hookedInvConn = conn
    end
end

local function cleanupAll()
    elevate()
    State.running = false
    pcall(releaseAllInputs)
    pcall(stopWorker, nil, nil)
    if hookedInvConn then
        pcall(function() (hookedInvConn :: RBXScriptConnection):Disconnect() end)
        hookedInvConn = nil
    end
    hookedInvInstance = nil
    for _, conn in ipairs(connections) do
        pcall(function() conn:Disconnect() end)
    end
    connections = {}
    if screenGui then
        pcall(function() screenGui:Destroy() end)
    end
end

closeBtn.MouseButton1Click:Connect(cleanupAll)
genv.AutoFishing_Cleanup = cleanupAll
if type(shared) == "table" then
    shared.AutoFishing_Cleanup = cleanupAll
end

local paConn = Players.PlayerAdded:Connect(function(player)
    elevate()
    task.wait(0.35)
    if State.running and State.staffGuard and isStaffPlayer(player) then
        stopWorker("🚨 STAFF MASUK: " .. player.Name, THEME.red)
    end
end)
table.insert(connections, paConn)

task.spawn(function()
    elevate()
    while screenGui and screenGui.Parent do
        elevate()
        local gcNow, worldNow = resolveEngines()
        if gcNow then
            ensureInvAutoHealHook(gcNow, worldNow)
            if not isSyncingInventory and not isTrashingNow and (os.clock() - lastFishRepairAt) >= 1.5 and hasFishInvMismatch(gcNow) then
                syncFishWeights(gcNow, worldNow)
            end
        end
        if not State.running then
            pcall(refreshLiveRadar)
        end
        task.wait(2.0)
    end
end)

-- Init
elevate()
pcall(function()
    local gcInit, worldInit = resolveEngines()
    if gcInit then
        ensureInvAutoHealHook(gcInit, worldInit)
        if hasFishInvMismatch(gcInit) then
            syncFishWeights(gcInit, worldInit)
        end
    end
end)
refreshConfigUI()
refreshRunningButtons()
refreshLiveRadar()
