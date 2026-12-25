-- =========================================================================
-- 🌱 AUTO PLANT PRO V3.0 (GROWBLOX - MCP REAL NATIVE ENGINE)
-- Game: Growblox (Place ID: 112863874972771)
-- Hanya 1 mode: 🚶 AUTO WALK + Auto Plant
--  1. Karakter jalan pelan, tanam semua tile kosong di jangkauan, lalu maju.
--  2. 🦘 Lompat Naik Otomatis: kalau SEMUA baris dalam jangkauan sudah penuh,
--     karakter lompat ke baris kosong di atasnya, lalu jalan ARAH BERLAWANAN.
--  3. Pola: 3 Row (jangkauan normal 5x5) atau 5 Row (Ring of Range 11x11).
--  4. Native Engine Plant Hook + Strict Reach Guard (anti-reject & anti-seed-loss).
--  5. Fuzzy Search Seed Database, Mute SFX, Minimize UI.
-- =========================================================================

local set_id = (setthreadidentity or setidentity or function(_) end) :: any
local function elevate()
    pcall(set_id, 8)
end
elevate()

-- 🛡️ getupvalue aman: executor melempar error "invalid index" kalau upvalue tidak ada (bukan return nil)
local function safeUp(fn: any, i: number): any
    local ok, v = pcall(debug.getupvalue, fn, i)
    if ok then return v end
    return nil
end

-- 🛡️ Universal Item Name Resolver (Safe against localized tables & nil)
local function getItemName(item: any): string
    if not item then return "" end
    local n = (type(item) == "table" and rawget(item, "name")) or item
    if type(n) == "string" then return n end
    if type(n) == "table" then
        return tostring(n[1] or n.en or n.text or n.name or "")
    end
    return tostring(n or "")
end

-- Hentikan instance lama jika ada
getgenv().AutoPlant = getgenv().AutoPlant or {}
if getgenv().AutoPlant_Cleanup then
    pcall(getgenv().AutoPlant_Cleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local lp = Players.LocalPlayer

local function sendKeySafe(key: Enum.KeyCode, isDown: boolean)
    elevate()
    pcall(function()
        VirtualInputManager:SendKeyEvent(isDown, key, false, game)
    end)
end

-- 🛡️ Anti-AFK
if not getgenv().AutoPlant_AntiAFK then
    getgenv().AutoPlant_AntiAFK = true
    lp.Idled:Connect(function()
        elevate()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new(0, 0))
        end)
    end)
end

-- 1. Deteksi World Engine Game
local GameController: any = nil
local WorldRemotes = ReplicatedStorage:FindFirstChild("WorldRemotes") :: any

local function findWorldFromAnySource(): any
    if getgc then
        local ok, gcList = pcall(getgc, true)
        if ok and type(gcList) == "table" then
            for _, v in ipairs(gcList) do
                if type(v) == "table" and rawget(v, "fg") and rawget(v, "bg") and rawget(v, "goTo") then
                    return v
                end
            end
        end
    end
    if getconnections and RunService then
        local ok, rConns = pcall(getconnections, RunService.RenderStepped)
        if ok and rConns then
            for _, c in ipairs(rConns) do
                local fn = c.Function
                if fn and typeof(fn) == "function" then
                    for i = 1, debug.getinfo(fn).nups do
                        local up = safeUp(fn, i)
                        if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") and rawget(up, "goTo") then
                            return up
                        elseif typeof(up) == "function" then
                            for j = 1, debug.getinfo(up).nups do
                                local inUp = safeUp(up, j)
                                if type(inUp) == "table" and rawget(inUp, "fg") and rawget(inUp, "bg") and rawget(inUp, "goTo") then
                                    return inUp
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if WorldRemotes and getconnections then
        for _, child in ipairs(WorldRemotes:GetChildren()) do
            if child:IsA("RemoteEvent") then
                local ok, conns = pcall(getconnections, child.OnClientEvent)
                if ok and conns and #conns > 0 then
                    for _, c in ipairs(conns) do
                        local fn = c.Function
                        if fn then
                            for i = 1, debug.getinfo(fn).nups do
                                local up = safeUp(fn, i)
                                if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") and rawget(up, "goTo") then
                                    return up
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

local World = findWorldFromAnySource()
if not World then
    print("[AutoPlant] Menunggu pemain masuk ke dalam World...")
end

-- 🛡️ UNIVERSAL MODULE RESOLVER (100% Kebal Obfuscasi & Unparenting Shared)
local ItemDB: any = nil
local ItemIcon: any = nil
local Net: any = nil
local Roles: any = nil
local AreaLock: any = nil
local Sfx: any = nil

local function r(mod: any): any
    if not mod then return nil end
    local ok, res = pcall(require, mod)
    if ok and res then return res end
    return nil
end

local invUI: any = nil
local okInv, invModule = pcall(function()
    return lp:WaitForChild("PlayerGui", 2):WaitForChild("GameGui", 2):WaitForChild("InventoryUI", 2)
end)
if okInv and invModule then
    pcall(function() invUI = r(invModule) end)
end

local function ensureItemDB(): any
    if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    if GameController and GameController.Items and rawget(GameController.Items, 2) then
        ItemDB = GameController.Items
        return ItemDB
    end
    if shared then
        for _, v in pairs(shared) do
            if (type(v) == "table" or typeof(v) == "Instance") then
                local idb = (type(v) == "table" and rawget(v, "ItemDB")) or (typeof(v) == "Instance" and v:FindFirstChild("ItemDB"))
                if idb then
                    pcall(function()
                        local loaded = (typeof(idb) == "Instance" or type(idb) == "table") and require(idb) or idb
                        if loaded and rawget(loaded, 2) then ItemDB = loaded end
                    end)
                    if ItemDB then return ItemDB end
                end
            end
        end
    end
    -- Source 1: SharedFolder
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    if SharedFolder and SharedFolder:FindFirstChild("ItemDB") then
        pcall(function() ItemDB = r(SharedFolder.ItemDB) end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end
    -- Source 2: InventoryUI.mount upvalue 15
    if not invUI then
        local pg = lp:FindFirstChild("PlayerGui")
        local gg = pg and pg:FindFirstChild("GameGui")
        local im = gg and gg:FindFirstChild("InventoryUI")
        if im then pcall(function() invUI = r(im) end) end
    end
    if invUI and invUI.mount then
        pcall(function()
            local u15 = safeUp(invUI.mount, 15)
            if type(u15) == "table" and rawget(u15, 2) and rawget(rawget(u15, 2), "name") == "Dirt" then
                ItemDB = u15
            end
        end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end
    -- Source 3: shared[Qz]
    local qz = ReplicatedStorage:GetAttribute("Qz")
    if qz and shared[qz] then
        local sTable = shared[qz]
        pcall(function()
            local mod = sTable.ItemDB or (sTable.FindFirstChild and sTable:FindFirstChild("ItemDB")) or sTable.RnyflzPbj74 or sTable.wqntdn4Z81w
            if mod then ItemDB = r(mod) end
        end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end
    -- Source 4: getgc(true) dengan rawget (100% Kebal Metamethod / Signal Error)
    if getgc then
        local ok, gcList = pcall(getgc, true)
        if ok and type(gcList) == "table" then
            for _, v in ipairs(gcList) do
                if type(v) == "table" then
                    local d = rawget(v, 2)
                    if type(d) == "table" and rawget(d, "name") == "Dirt" then
                        local l = rawget(v, 4)
                        if type(l) == "table" and rawget(l, "name") == "Lava" then
                            ItemDB = v
                            return ItemDB
                        end
                    end
                end
            end
        end
    end
    return ItemDB
end
ensureItemDB()

local function ensureItemIcon(): any
    if ItemIcon and type(ItemIcon.new) == "function" then return ItemIcon end
    if GameController and GameController.ItemIcon and type(GameController.ItemIcon.new) == "function" then
        ItemIcon = GameController.ItemIcon
        return ItemIcon
    end
    if shared then
        for _, v in pairs(shared) do
            if (type(v) == "table" or typeof(v) == "Instance") then
                local iconMod = (type(v) == "table" and rawget(v, "ItemIcon")) or (typeof(v) == "Instance" and v:FindFirstChild("ItemIcon"))
                if iconMod then
                    pcall(function()
                        local loaded = (typeof(iconMod) == "Instance" or type(iconMod) == "table") and require(iconMod) or iconMod
                        if loaded and type(loaded.new) == "function" then ItemIcon = loaded end
                    end)
                    if ItemIcon then return ItemIcon end
                end
            end
        end
    end
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 2)
    if SharedFolder and SharedFolder:FindFirstChild("ItemIcon") then
        pcall(function() ItemIcon = r(SharedFolder.ItemIcon) end)
        if ItemIcon and type(ItemIcon.new) == "function" then return ItemIcon end
    end
    if not invUI then
        local pg = lp:FindFirstChild("PlayerGui")
        local gg = pg and pg:FindFirstChild("GameGui")
        local im = gg and gg:FindFirstChild("InventoryUI")
        if im then pcall(function() invUI = r(im) end) end
    end
    if invUI and invUI.mount then
        pcall(function()
            local u17 = safeUp(invUI.mount, 17)
            if type(u17) == "table" and type(rawget(u17, "new")) == "function" and type(rawget(u17, "set")) == "function" then
                ItemIcon = u17
            end
        end)
        if ItemIcon and type(ItemIcon.new) == "function" then return ItemIcon end
    end
    return ItemIcon
end
ensureItemIcon()

-- Resolusi Net, Roles, AreaLock, Sfx
if getgc then
    local ok, gcList = pcall(getgc, true)
    if ok and type(gcList) == "table" then
        for _, v in ipairs(gcList) do
            if type(v) == "table" then
                if not Net and rawget(v, "treeChanged") and rawget(v, "tileChanged") and rawget(v, "tile") then
                    Net = v
                end
                if not Roles and rawget(v, "isModerator") and rawget(v, "isDeveloper") and rawget(v, "isStaff") then
                    Roles = v
                end
                if not AreaLock and rawget(v, "hasAccess") and rawget(v, "canBreak") then
                    AreaLock = v
                end
                if not Sfx and rawget(v, "play") and rawget(v, "playAt") then
                    Sfx = v
                end
            end
        end
    end
end

-- 🔇 Filter Suara Mengganggu (Bungkam suara pukul besi / bedrock cant_place_tile & punch_locked)
local origSfxPlay = Sfx and Sfx.play
local origSfxPlayAt = Sfx and Sfx.playAt

if Sfx and Sfx.play then
    Sfx.play = function(id, ...)
        if id == "cant_place_tile" or id == "punch_locked" or id == "weird_hit" then
            return
        end
        return origSfxPlay(id, ...)
    end
end
if Sfx and Sfx.playAt then
    Sfx.playAt = function(x, y, id, ...)
        if id == "cant_place_tile" or id == "punch_locked" or id == "weird_hit" then
            return
        end
        return origSfxPlayAt(x, y, id, ...)
    end
end

for _, sName in ipairs({"cant_place_tile", "punch_locked", "weird_hit"}) do
    local snd = SoundService:FindFirstChild(sName)
    if snd and snd:IsA("Sound") then
        snd.Volume = 0
    end
end

-- 🛡️ Bypass 0.30s Placement Debounce
if World then
    local dummyFg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
    local dummyBg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
    World.placedAt = {fg = dummyFg, bg = dummyBg}
end

-- 🛡️ Permission & Lock Boundary Helpers (Anti-Kick & Anti-Grief)
local function canBuildAt(tx: number, ty: number): boolean
    if not World then return false end
    if tx < 0 or tx >= (World.w or 100) or ty < 0 or ty >= (World.h or 60) then
        return false
    end

    if World.punchLocked then
        local ok, isLocked = pcall(World.punchLocked, tx, ty)
        if ok and isLocked then
            return false
        end
    end

    if World.areas and World.areas.canEdit then
        local ok, canEdit = pcall(World.areas.canEdit, tx, ty)
        if ok and canEdit == false then
            return false
        end
    end

    if World.lock then
        if AreaLock and AreaLock.hasAccess then
            local ok, hasAcc = pcall(AreaLock.hasAccess, World.lock, lp.UserId)
            if ok and hasAcc ~= nil then
                if not hasAcc and not World.lock.open then
                    return false
                end
                return true
            end
        end

        if World.lock.owner and World.lock.owner ~= lp.UserId then
            local hasAccess = false
            if World.lock.access and type(World.lock.access) == "table" then
                for _, entry in ipairs(World.lock.access) do
                    if type(entry) == "table" and entry[1] == lp.UserId then
                        hasAccess = true
                        break
                    elseif entry == lp.UserId then
                        hasAccess = true
                        break
                    end
                end
            end
            if not hasAccess and not World.lock.open then
                return false
            end
        end
    end

    return true
end

-- 🛡️ Staff Guard (Anti-Ban / Anti-Kick)
local function isStaffMember(p: any): boolean
    if not p then return false end
    local uid = p.UserId
    if not uid then return false end

    local tag = p:GetAttribute("Tag")
    if tag ~= nil and tostring(tag) ~= "" then return true end
    local rank = p:GetAttribute("Rank")
    if rank ~= nil and tostring(rank) ~= "" then return true end
    if p:GetAttribute("StillTag") == true then return true end

    if Roles then
        local ok1, isStaff = pcall(Roles.isStaff, uid)
        if ok1 and isStaff then return true end
        local ok2, isMod = pcall(Roles.isModerator, uid)
        if ok2 and isMod then return true end
        local ok3, isDev = pcall(Roles.isDeveloper, uid)
        if ok3 and isDev then return true end
        if Roles.showsStaff then
            local ok4, sStaff = pcall(Roles.showsStaff, uid)
            if ok4 and sStaff then return true end
        end
    end
    return false
end

local function checkAnyStaffPresent(): (boolean, string?)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and isStaffMember(p) then
            return true, p.Name
        end
    end
    return false, nil
end

local plantConnections = {}

-- 2. Ekstraksi fungsi internal plantSeed & setTile secara dinamis
local plantSeedFn = nil
local setTileFn = nil

-- Method A: getgc(false) direct search for plantSeed & hit
if getgc then
    local ok, funcs = pcall(getgc, false)
    if ok and type(funcs) == "table" then
        for _, fn in ipairs(funcs) do
            if typeof(fn) == "function" then
                local fnName = debug.getinfo(fn).name
                if fnName == "plantSeed" and not plantSeedFn then
                    plantSeedFn = fn
                    local u1 = safeUp(fn, 1)
                    if type(u1) == "function" and not setTileFn then
                        setTileFn = u1
                    end
                    local u2 = safeUp(fn, 2)
                    if type(u2) == "table" and rawget(u2, "slots") and rawget(u2, "capacity") then
                        backpack = u2
                    end
                elseif fnName == "hit" and debug.getinfo(fn).nups >= 25 then
                    local u14 = safeUp(fn, 14)
                    if type(u14) == "function" and not setTileFn then
                        setTileFn = u14
                    end
                    local u25 = safeUp(fn, 25)
                    if type(u25) == "table" and rawget(u25, "slots") and rawget(u25, "capacity") then
                        backpack = u25
                    end
                end
                if plantSeedFn and setTileFn then break end
            end
        end
    end
end

-- Method B: World.ride fallback
if not setTileFn and World and type(World.ride) == "function" then
    pcall(function()
        local h = safeUp(World.ride, 14)
        if type(h) == "function" then
            local u14 = safeUp(h, 14)
            if type(u14) == "function" then setTileFn = u14 end
            local u25 = safeUp(h, 25)
            if type(u25) == "table" and rawget(u25, "slots") then backpack = u25 end
        end
    end)
end

-- Method C: Scan RenderStepped connections
if not plantSeedFn or not setTileFn then
    local renderConns = getconnections and getconnections(RunService.RenderStepped) or {}
    local gameStepFn = nil
    for _, c in ipairs(renderConns) do
        local f = c.Function
        if f and typeof(f) == "function" then
            local nups = debug.getinfo(f).nups
            local isMain = false
            for i = 1, nups do
                local up = safeUp(f, i)
                if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") then
                    isMain = true
                    if not World then World = up end
                    break
                end
            end
            if isMain then
                gameStepFn = f
                break
            end
        end
    end

    if gameStepFn then
        for i = 1, debug.getinfo(gameStepFn).nups do
            local up = safeUp(gameStepFn, i)
            if typeof(up) == "function" then
                for j = 1, debug.getinfo(up).nups do
                    local inUp = safeUp(up, j)
                    if typeof(inUp) == "function" then
                        local fnName = debug.getinfo(inUp).name
                        if fnName == "plantSeed" and not plantSeedFn then
                            plantSeedFn = inUp
                            local u1 = safeUp(inUp, 1)
                            if type(u1) == "function" and not setTileFn then setTileFn = u1 end
                        elseif fnName == "setTile" and not setTileFn then
                            setTileFn = inUp
                        end
                    end
                end
            end
            if plantSeedFn and setTileFn then break end
        end
    end
end

-- Fallback jika setTile internal tidak ditemukan
if not setTileFn then
    setTileFn = function(layer, x, y, id, a5, flip)
        if Net and Net.tile and Net.tile.send then
            Net.tile.send({
                layer = if layer ~= "fg" then if layer ~= "bg" then 0 else 2 else 1,
                x = x,
                y = y,
                id = id,
                flip = flip == true,
            })
        end
    end
end

-- 3. Deteksi Backpack (100% Bulletproof Growblox v1210 Engine)
local backpack: any = nil
local function refreshBackpackReference(): any
    elevate()
    -- Source 1: plantSeedFn / setTileFn upvalues
    for _, fn in ipairs({plantSeedFn, setTileFn}) do
        if fn then
            local okU, upsList = pcall(debug.getupvalues, fn)
            if not okU or type(upsList) ~= "table" then upsList = {} end
            for _, up in pairs(upsList) do
                if type(up) == "table" and type(rawget(up, "slots")) == "table" and type(rawget(up, "capacity")) == "number" then
                    backpack = up
                    return backpack
                end
            end
        end
    end

    -- Source 2: getgc(true) matching slots, capacity, selected
    if getgc then
        local ok, list = pcall(getgc, true)
        if ok and type(list) == "table" then
            for _, v in ipairs(list) do
                if type(v) == "table" and type(rawget(v, "slots")) == "table" and type(rawget(v, "capacity")) == "number" and (rawget(v, "selected") ~= nil or v.select ~= nil) then
                    backpack = v
                    return backpack
                end
            end
        end
    end

    -- Source 3: Cached backpack
    if backpack and type(backpack.slots) == "table" then
        return backpack
    end

    return backpack
end
refreshBackpackReference()

local function getSeedCount(seedId: number): number
    if not seedId or seedId <= 0 then return 0 end
    local bp = refreshBackpackReference()
    if not bp then return 0 end

    -- Hitung langsung dari slot tas (paling akurat & kebal desync)
    local slotTotal = 0
    if bp.slots then
        for _, slot in ipairs(bp.slots) do
            local sid = slot and (slot.id or slot[1])
            local cnt = slot and (slot.n or slot.count or slot[2]) or 0
            if sid == seedId then
                slotTotal = slotTotal + (cnt or 0)
            end
        end
    end

    if slotTotal > 0 then return slotTotal end

    if type(bp.count) == "function" then
        local okC, c = pcall(function() return bp:count(seedId) end)
        if okC and type(c) == "number" and c >= 0 then return c end
    end
    return 0
end

-- Cari seed awal yang paling banyak di tas
local defaultSeedId = 3
local defaultSeedName = "Dirt Seed"
local highestCount = 0

local bpInit = refreshBackpackReference()
if bpInit and bpInit.slots then
    ensureItemDB()
    for _, slot in ipairs(bpInit.slots) do
        local id = slot and (slot.id or slot[1])
        local cnt = slot and (slot.n or slot.count or slot[2]) or 0
        if id and id > 0 and cnt > highestCount then
            local item = ItemDB and ItemDB[id]
            if item and (item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed")) then
                highestCount = cnt
                defaultSeedId = id
                defaultSeedName = getItemName(item)
            end
        end
    end
end

-- 4. Posisi Pemain (Real-Time Floating Coordinates)
local function safeGetUpvalue(fn: any, i: number): any
    if not fn or typeof(fn) ~= "function" then return nil end
    local ok, val = pcall(debug.getupvalue, fn, i)
    return if ok then val else nil
end

local function getPlayerPos(): (number, number)
    if GameController and type(GameController.px) == "number" and type(GameController.py) == "number" then
        return GameController.px, GameController.py
    end
    if World and World.goTo then
        local ok, u1 = pcall(debug.getupvalue, World.goTo, 1)
        if ok and type(u1) == "table" then
            if not GameController then GameController = u1 end
            if type(u1.px) == "number" and type(u1.py) == "number" then
                return u1.px, u1.py
            end
        end
        if ok and type(u1) == "number" then
            local u2 = safeGetUpvalue(World.goTo, 2)
            if type(u2) == "number" then
                return u1, u2
            end
        end
    end
    return 50, 38
end

local reachLimit = 2.40 -- 2.40 = normal (5x5) | 5.40 = Ring of Range (11x11)
-- 🛡️ Jangkauan Server Akurat (Chebyshev <= reachLimit tiles)
-- Server Growblox menolak penempatan jika abs(tx + 0.5 - px) > 2.50 atau abs(ty + 0.5 - (py - 0.475)) > 2.50
local function isTileReachable(tx: number, ty: number, curPx: number, curPy: number): boolean
    local dx = math.abs((tx + 0.5) - curPx)
    local dy = math.abs((ty + 0.5) - (curPy - 0.475))
    return dx <= reachLimit and dy <= reachLimit
end

-- Cek apakah tile kosong dan bawahnya solid block / platform (plantable)
local function canPlant(x: number, y: number): boolean
    if not World or not World.fg then return false end
    if y < 0 or y >= ((World.h or 60) - 1) or x < 0 or x >= (World.w or 100) then return false end
    if not canBuildAt(x, y) then return false end

    local current = World.fg[y] and World.fg[y][x] or -1
    local below = World.fg[y + 1] and World.fg[y + 1][x] or -1

    if current == 0 and below > 0 then
        local itemBelow = ItemDB and ItemDB[below]
        if itemBelow and (itemBelow.solid == true or itemBelow.platform == true) then
            return true
        end
    end
    return false
end

-- Cek apakah tile solid (menghalangi jalan)
local function isSolid(x: number, y: number): boolean
    if y < 0 or y >= 59 or x < 0 or x >= 100 then return true end
    local fg = World.fg[y] and World.fg[y][x] or 0
    if fg == 0 then return false end
    local item = ItemDB[fg]
    return item and item.solid == true
end

-- Deteksi Tier Vertikal (ATAS, TENGAH, BAWAH) yang plantable & dalam jangkauan server
local function getVerticalTiers(colX: number, curPx: number, curPy: number): {number}
    local iy = math.round(curPy)
    local plantables = {}
    -- Scan rentang vertikal yang mungkin (dy -6 hingga +6, difilter oleh reachLimit)
    for dy = -6, 6 do
        local ty = iy + dy
        if canPlant(colX, ty) and isTileReachable(colX, ty, curPx, curPy) then
            table.insert(plantables, ty)
        end
    end
    -- Urutkan dari atas ke bawah
    table.sort(plantables)
    return plantables
end

-- Konfigurasi Utama
local Config = {
    Running = false,
    SelectedSeedId = defaultSeedId,
    SelectedSeedName = defaultSeedName,
    MoveSpeed = 0.22,            -- 0.22s: Kecepatan jalan alami standar Growblox
    PlaceDelay = 0.18,           -- 0.18s: Batas aman action cooldown server (engine 0.16s)
    Mode = "AUTO_WALK",          -- satu-satunya mode
    Pattern = "3_ROW",           -- "3_ROW" (normal 5x5) atau "5_ROW" (Ring of Range 11x11)
    AutoClimb = true,            -- true = semua baris penuh -> lompat ke baris atas + balik arah
    SweepDir = -1,               -- 1 = Ke Kanan, -1 = Ke Kiri
    AutoReverse = true,          -- Otomatis balik arah jika mentok ujung lorong
}

getgenv().AutoPlant.Config = Config

-- =========================================================================
-- 🖥️ GUI BUILDER
-- =========================================================================

local existingGui = CoreGui:FindFirstChild("GrowbloxAutoPlantGui") or lp.PlayerGui:FindFirstChild("GrowbloxAutoPlantGui")
if existingGui then existingGui:Destroy() end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GrowbloxAutoPlantGui"
screenGui.ResetOnSpawn = false
pcall(function() screenGui.Parent = gethui and gethui() or CoreGui end)
if not screenGui.Parent then screenGui.Parent = lp.PlayerGui end

local frame = Instance.new("Frame")
frame.Name = "AutoPlantFrame"
frame.Size = UDim2.new(0, 360, 0, 520)
frame.Position = UDim2.new(0.5, -180, 0.5, -260)
frame.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.Parent = screenGui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

-- Header Bar
local header = Instance.new("Frame", frame)
header.Size = UDim2.new(1, 0, 0, 42)
header.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
header.BorderSizePixel = 0
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

local headerFix = Instance.new("Frame", header)
headerFix.Size = UDim2.new(1, 0, 0, 10)
headerFix.Position = UDim2.new(0, 0, 1, -10)
headerFix.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
headerFix.BorderSizePixel = 0

local title = Instance.new("TextLabel", header)
title.Size = UDim2.new(1, -145, 1, 0)
title.Position = UDim2.new(0, 14, 0, 0)
title.Text = "🌱 Auto Plant Pro"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.BackgroundTransparency = 1

local isMinimized = false

local miniStatus = Instance.new("TextLabel", header)
miniStatus.Size = UDim2.new(0, 110, 0, 24)
miniStatus.Position = UDim2.new(0, 70, 0, 8)
miniStatus.Text = "[⏹ STOP | 0]"
miniStatus.TextColor3 = Color3.fromRGB(255, 160, 100)
miniStatus.Font = Enum.Font.GothamBold
miniStatus.TextSize = 10
miniStatus.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
miniStatus.Visible = false
Instance.new("UICorner", miniStatus).CornerRadius = UDim.new(0, 4)

local miniToggleBtn = Instance.new("TextButton", header)
miniToggleBtn.Size = UDim2.new(0, 52, 0, 24)
miniToggleBtn.Position = UDim2.new(0, 186, 0, 8)
miniToggleBtn.Text = "▶ ON"
miniToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
miniToggleBtn.Font = Enum.Font.GothamBold
miniToggleBtn.TextSize = 10
miniToggleBtn.Visible = false
miniToggleBtn.ZIndex = 15
Instance.new("UICorner", miniToggleBtn).CornerRadius = UDim.new(0, 4)

local minBtn = Instance.new("TextButton", header)
minBtn.Size = UDim2.new(0, 28, 0, 28)
minBtn.Position = UDim2.new(1, -66, 0, 7)
minBtn.Text = "−"
minBtn.TextColor3 = Color3.fromRGB(220, 220, 220)
minBtn.BackgroundColor3 = Color3.fromRGB(38, 42, 54)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

minBtn.MouseButton1Click:Connect(function()
    isMinimized = not isMinimized
    if isMinimized then
        frame.Size = UDim2.new(0, 310, 0, 42)
        for _, ch in ipairs(frame:GetChildren()) do
            if ch ~= header and ch:IsA("GuiObject") then
                ch.Visible = false
            end
        end
        title.Visible = false
        minBtn.Text = "＋"
        miniStatus.Visible = true
        miniToggleBtn.Visible = true
    else
        frame.Size = UDim2.new(0, 360, 0, 520)
        for _, ch in ipairs(frame:GetChildren()) do
            if ch ~= header and ch:IsA("GuiObject") then
                ch.Visible = true
            end
        end
        title.Visible = true
        minBtn.Text = "−"
        miniStatus.Visible = false
        miniToggleBtn.Visible = false
    end
end)

local closeBtn = Instance.new("TextButton", header)
closeBtn.Size = UDim2.new(0, 28, 0, 28)
closeBtn.Position = UDim2.new(1, -34, 0, 7)
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.fromRGB(200, 200, 200)
closeBtn.BackgroundColor3 = Color3.fromRGB(42, 46, 58)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

-- Search Box
local searchBox = Instance.new("TextBox", frame)
searchBox.Size = UDim2.new(1, -24, 0, 34)
searchBox.Position = UDim2.new(0, 12, 0, 48)
searchBox.PlaceholderText = "🔍 Cari Seed (sugar, laser, fish, cave bg, dirt)..."
searchBox.Text = ""
searchBox.BackgroundColor3 = Color3.fromRGB(15, 17, 22)
searchBox.TextColor3 = Color3.fromRGB(255, 255, 255)
searchBox.PlaceholderColor3 = Color3.fromRGB(120, 125, 140)
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 12
searchBox.ClearTextOnFocus = false
Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 6)

-- Results Scroll
local resultScroll = Instance.new("ScrollingFrame", frame)
resultScroll.Size = UDim2.new(1, -24, 0, 120)
resultScroll.Position = UDim2.new(0, 12, 0, 88)
resultScroll.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
resultScroll.BorderSizePixel = 0
resultScroll.ScrollBarThickness = 4
resultScroll.ScrollBarImageColor3 = Color3.fromRGB(70, 75, 90)
Instance.new("UICorner", resultScroll).CornerRadius = UDim.new(0, 6)

local listLayout = Instance.new("UIListLayout", resultScroll)
listLayout.Padding = UDim.new(0, 2)

-- Info Box
local infoBox = Instance.new("Frame", frame)
infoBox.Size = UDim2.new(1, -24, 0, 62)
infoBox.Position = UDim2.new(0, 12, 0, 214)
infoBox.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
Instance.new("UICorner", infoBox).CornerRadius = UDim.new(0, 6)

local selectedIconFrame = Instance.new("Frame", infoBox)
selectedIconFrame.Size = UDim2.fromOffset(44, 44)
selectedIconFrame.Position = UDim2.new(1, -52, 0.5, -22)
selectedIconFrame.BackgroundColor3 = Color3.fromRGB(18, 20, 28)
selectedIconFrame.BorderSizePixel = 0
Instance.new("UICorner", selectedIconFrame).CornerRadius = UDim.new(0, 6)

local selIconObj = nil
local function updateSelectedIcon(seedId: number)
    pcall(function()
        ensureItemIcon()
        if ItemIcon and type(ItemIcon.new) == "function" then
            if not selIconObj then
                selIconObj = ItemIcon.new(selectedIconFrame, UDim2.fromOffset(38, 38), 2)
            end
            ItemIcon.set(selIconObj, seedId)
            local fr = (type(selIconObj) == "table" and selIconObj.frame) or (typeof(selIconObj) == "Instance" and selIconObj)
            if fr then
                fr.AnchorPoint = Vector2.new(0.5, 0.5)
                fr.Position = UDim2.fromScale(0.5, 0.5)
            end
        end
    end)
end

local selectedLabel = Instance.new("TextLabel", infoBox)
selectedLabel.Size = UDim2.new(1, -66, 0, 18)
selectedLabel.Position = UDim2.new(0, 8, 0, 4)
selectedLabel.Text = "Seed: " .. Config.SelectedSeedName .. " (ID: " .. Config.SelectedSeedId .. ")"
selectedLabel.TextColor3 = Color3.fromRGB(110, 240, 160)
selectedLabel.Font = Enum.Font.GothamBold
selectedLabel.TextSize = 12
selectedLabel.BackgroundTransparency = 1
selectedLabel.TextXAlignment = Enum.TextXAlignment.Left

local countLabel = Instance.new("TextLabel", infoBox)
countLabel.Size = UDim2.new(1, -66, 0, 18)
countLabel.Position = UDim2.new(0, 8, 0, 22)
countLabel.Text = "Di Tas: " .. getSeedCount(Config.SelectedSeedId) .. " seed"
countLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
countLabel.Font = Enum.Font.Gotham
countLabel.TextSize = 11
countLabel.BackgroundTransparency = 1
countLabel.TextXAlignment = Enum.TextXAlignment.Left

local tierStatusLabel = Instance.new("TextLabel", infoBox)
tierStatusLabel.Size = UDim2.new(1, -66, 0, 18)
tierStatusLabel.Position = UDim2.new(0, 8, 0, 40)
tierStatusLabel.Text = "🌿 Jangkauan: 3 Row (Normal 5x5)"
tierStatusLabel.TextColor3 = Color3.fromRGB(120, 220, 255)
tierStatusLabel.Font = Enum.Font.GothamBold
tierStatusLabel.TextSize = 10
tierStatusLabel.BackgroundTransparency = 1
tierStatusLabel.TextXAlignment = Enum.TextXAlignment.Left

-- Tombol Pola (3 Row normal / 5 Row ring 11x11)
local patternBtn = Instance.new("TextButton", frame)
patternBtn.Size = UDim2.new(1, -24, 0, 30)
patternBtn.Position = UDim2.new(0, 12, 0, 282)
patternBtn.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
patternBtn.Text = "Pola: 🌿 3 Row (Jangkauan Normal 5x5)"
patternBtn.TextColor3 = Color3.fromRGB(120, 240, 180)
patternBtn.Font = Enum.Font.GothamBold
patternBtn.TextSize = 11
Instance.new("UICorner", patternBtn).CornerRadius = UDim.new(0, 6)

patternBtn.MouseButton1Click:Connect(function()
    if Config.Pattern == "3_ROW" then
        Config.Pattern = "5_ROW"
        reachLimit = 5.40
        patternBtn.Text = "Pola: 💎 5 Row (Ring of Range 11x11)"
        patternBtn.TextColor3 = Color3.fromRGB(190, 140, 255)
        tierStatusLabel.Text = "🌿 Jangkauan: 5 Row (Ring 11x11)"
    else
        Config.Pattern = "3_ROW"
        reachLimit = 2.40
        patternBtn.Text = "Pola: 🌿 3 Row (Jangkauan Normal 5x5)"
        patternBtn.TextColor3 = Color3.fromRGB(120, 240, 180)
        tierStatusLabel.Text = "🌿 Jangkauan: 3 Row (Normal 5x5)"
    end
    print("[AutoPlant] Pola: " .. Config.Pattern)
end)

-- Tombol Lompat Naik Otomatis
local climbBtn = Instance.new("TextButton", frame)
climbBtn.Size = UDim2.new(1, -24, 0, 30)
climbBtn.Position = UDim2.new(0, 12, 0, 316)
climbBtn.BackgroundColor3 = Color3.fromRGB(36, 42, 56)
climbBtn.Text = "🦘 Lompat Naik Otomatis: ON"
climbBtn.TextColor3 = Color3.fromRGB(110, 240, 160)
climbBtn.Font = Enum.Font.GothamBold
climbBtn.TextSize = 11
Instance.new("UICorner", climbBtn).CornerRadius = UDim.new(0, 6)

local function toggleClimb()
    Config.AutoClimb = not Config.AutoClimb
    if Config.AutoClimb then
        climbBtn.Text = "🦘 Lompat Naik Otomatis: ON"
        climbBtn.TextColor3 = Color3.fromRGB(110, 240, 160)
    else
        climbBtn.Text = "🦘 Lompat Naik Otomatis: OFF"
        climbBtn.TextColor3 = Color3.fromRGB(200, 205, 220)
    end
    print("[AutoPlant] Lompat naik otomatis: " .. (Config.AutoClimb and "ON" or "OFF"))
end
climbBtn.MouseButton1Click:Connect(toggleClimb)

-- Direction Selector for Sweep Mode
local dirBtn = Instance.new("TextButton", frame)
dirBtn.Size = UDim2.new(1, -24, 0, 28)
dirBtn.Position = UDim2.new(0, 12, 0, 350)
dirBtn.BackgroundColor3 = Color3.fromRGB(32, 36, 48)
dirBtn.Text = "Arah Sweep: ⬅ Kiri (Auto Reverse: ON)"
dirBtn.TextColor3 = Color3.fromRGB(200, 210, 230)
dirBtn.Font = Enum.Font.GothamBold
dirBtn.TextSize = 11
Instance.new("UICorner", dirBtn).CornerRadius = UDim.new(0, 6)

dirBtn.MouseButton1Click:Connect(function()
    if Config.SweepDir == -1 and Config.AutoReverse then
        Config.SweepDir = 1
        Config.AutoReverse = true
        dirBtn.Text = "Arah Sweep: ➡ Kanan (Auto Reverse: ON)"
    elseif Config.SweepDir == 1 and Config.AutoReverse then
        Config.SweepDir = -1
        Config.AutoReverse = false
        dirBtn.Text = "Arah Sweep: ⬅ Kiri Saja (Sekali Jalan)"
    elseif Config.SweepDir == -1 and not Config.AutoReverse then
        Config.SweepDir = 1
        Config.AutoReverse = false
        dirBtn.Text = "Arah Sweep: ➡ Kanan Saja (Sekali Jalan)"
    else
        Config.SweepDir = -1
        Config.AutoReverse = true
        dirBtn.Text = "Arah Sweep: ⬅ Kiri (Auto Reverse: ON)"
    end
end)

-- Speed Controls
local speedPanel = Instance.new("Frame", frame)
speedPanel.Size = UDim2.new(1, -24, 0, 64)
speedPanel.Position = UDim2.new(0, 12, 0, 382)
speedPanel.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
Instance.new("UICorner", speedPanel).CornerRadius = UDim.new(0, 6)

local pdMinus = Instance.new("TextButton", speedPanel)
pdMinus.Size = UDim2.new(0, 24, 0, 22)
pdMinus.Position = UDim2.new(0, 8, 0, 8)
pdMinus.Text = "−"
pdMinus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
pdMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
pdMinus.Font = Enum.Font.GothamBold
Instance.new("UICorner", pdMinus).CornerRadius = UDim.new(0, 4)

local plantDelayLabel = Instance.new("TextLabel", speedPanel)
plantDelayLabel.Size = UDim2.new(1, -72, 0, 22)
plantDelayLabel.Position = UDim2.new(0, 36, 0, 8)
plantDelayLabel.Text = string.format("Plant Delay: %.2fs (Standar Game)", Config.PlaceDelay)
plantDelayLabel.TextColor3 = Color3.fromRGB(210, 215, 230)
plantDelayLabel.TextSize = 11
plantDelayLabel.Font = Enum.Font.Gotham
plantDelayLabel.BackgroundTransparency = 1

local pdPlus = Instance.new("TextButton", speedPanel)
pdPlus.Size = UDim2.new(0, 24, 0, 22)
pdPlus.Position = UDim2.new(1, -32, 0, 8)
pdPlus.Text = "+"
pdPlus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
pdPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
pdPlus.Font = Enum.Font.GothamBold
Instance.new("UICorner", pdPlus).CornerRadius = UDim.new(0, 4)

pdMinus.MouseButton1Click:Connect(function()
    Config.PlaceDelay = math.max(0.16, Config.PlaceDelay - 0.02)
    plantDelayLabel.Text = string.format("Plant Delay: %.2fs (Standar Game)", Config.PlaceDelay)
end)
pdPlus.MouseButton1Click:Connect(function()
    Config.PlaceDelay = math.min(0.50, Config.PlaceDelay + 0.02)
    plantDelayLabel.Text = string.format("Plant Delay: %.2fs (Standar Game)", Config.PlaceDelay)
end)

local msMinus = Instance.new("TextButton", speedPanel)
msMinus.Size = UDim2.new(0, 24, 0, 22)
msMinus.Position = UDim2.new(0, 8, 0, 34)
msMinus.Text = "−"
msMinus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
msMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
msMinus.Font = Enum.Font.GothamBold
Instance.new("UICorner", msMinus).CornerRadius = UDim.new(0, 4)

local moveSpeedLabel = Instance.new("TextLabel", speedPanel)
moveSpeedLabel.Size = UDim2.new(1, -72, 0, 22)
moveSpeedLabel.Position = UDim2.new(0, 36, 0, 34)
moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
moveSpeedLabel.TextColor3 = Color3.fromRGB(210, 215, 230)
moveSpeedLabel.TextSize = 11
moveSpeedLabel.Font = Enum.Font.Gotham
moveSpeedLabel.BackgroundTransparency = 1

local msPlus = Instance.new("TextButton", speedPanel)
msPlus.Size = UDim2.new(0, 24, 0, 22)
msPlus.Position = UDim2.new(1, -32, 0, 34)
msPlus.Text = "+"
msPlus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
msPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
msPlus.Font = Enum.Font.GothamBold
Instance.new("UICorner", msPlus).CornerRadius = UDim.new(0, 4)

msMinus.MouseButton1Click:Connect(function()
    Config.MoveSpeed = math.max(0.18, Config.MoveSpeed - 0.02)
    moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
end)
msPlus.MouseButton1Click:Connect(function()
    Config.MoveSpeed = math.min(0.50, Config.MoveSpeed + 0.02)
    moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
end)

-- Start/Stop Button
local toggleBtn = Instance.new("TextButton", frame)
toggleBtn.Size = UDim2.new(1, -24, 0, 46)
toggleBtn.Position = UDim2.new(0, 12, 0, 456)
toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
toggleBtn.Text = "▶ MULAI AUTO PLANT"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 14
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

-- =========================================================================
-- 🔍 FUZZY SEARCH SEED DATABASE (PRIORITAS TAS LIVE & ITEMDB)
-- =========================================================================

local function updateSeedList(query: string?)
    ensureItemDB()
    ensureItemIcon()
    refreshBackpackReference()

    for _, c in ipairs(resultScroll:GetChildren()) do
        if c:IsA("TextButton") or c:IsA("TextLabel") or c:IsA("Frame") then c:Destroy() end
    end

    if not ItemDB then
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -8, 0, 36)
        lbl.Position = UDim2.fromOffset(4, 4)
        lbl.BackgroundTransparency = 1
        lbl.Text = "⏳ Memuat Item Database... (Buka tas atau tunggu sebentar)"
        lbl.TextColor3 = Color3.fromRGB(180, 180, 195)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 11
        lbl.Parent = resultScroll
        resultScroll.CanvasSize = UDim2.new(0, 0, 0, 44)
        return
    end

    local cleanQuery = query and string.lower((string.gsub(query, "%s+", ""))) or ""
    local matches = {}
    local addedIds = {}

    -- 1. Prioritaskan Seed yang sedang ada di dalam tas pemain!
    local bp = refreshBackpackReference()
    if bp and bp.slots then
        for _, slot in ipairs(bp.slots) do
            local sid = slot and (slot.id or slot[1])
            local cnt = slot and (slot.n or slot.count or slot[2]) or 0
            if sid and sid > 0 and cnt > 0 and not addedIds[sid] then
                local item = ItemDB[sid]
                if item and (item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed")) then
                    local cleanName = string.lower((string.gsub(getItemName(item), "%s+", "")))
                    if cleanQuery == "" or string.find(cleanName, cleanQuery, 1, true) then
                        addedIds[sid] = true
                        table.insert(matches, {
                            id = sid,
                            name = getItemName(item) or ("Seed " .. sid),
                            inBag = true,
                            count = cnt
                        })
                    end
                end
            end
        end
    end

    -- 2. Tampilkan seed dari ItemDB yang cocok dengan pencarian
    for id, item in pairs(ItemDB) do
        if type(item) == "table" and (item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed")) then
            if not addedIds[id] then
                local cleanName = string.lower((string.gsub(getItemName(item), "%s+", "")))
                if cleanQuery == "" or string.find(cleanName, cleanQuery, 1, true) then
                    local cnt = getSeedCount(id)
                    table.insert(matches, {
                        id = id,
                        name = getItemName(item),
                        inBag = (cnt > 0),
                        count = cnt
                    })
                    if #matches >= 40 then break end
                end
            end
        end
    end

    for _, m in ipairs(matches) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 28)
        btn.Position = UDim2.fromOffset(3, 0)
        btn.BackgroundColor3 = m.inBag and Color3.fromRGB(24, 34, 28) or Color3.fromRGB(18, 20, 26)
        btn.BorderSizePixel = 0
        btn.Parent = resultScroll
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 4)

        local iconF = Instance.new("Frame", btn)
        iconF.Size = UDim2.fromOffset(22, 22)
        iconF.Position = UDim2.new(0, 4, 0.5, -11)
        iconF.BackgroundTransparency = 1
        pcall(function()
            if ItemIcon and type(ItemIcon.new) == "function" then
                local ic = ItemIcon.new(iconF, UDim2.fromOffset(20, 20), 2)
                ItemIcon.set(ic, m.id)
                if ic then
                    local fr = (type(ic) == "table" and ic.frame) or (typeof(ic) == "Instance" and ic)
                    if fr then
                        fr.AnchorPoint = Vector2.new(0.5, 0.5)
                        fr.Position = UDim2.fromScale(0.5, 0.5)
                    end
                end
            end
        end)

        local titleText = string.format("       %s [ID: %d] (Tas: %d)", m.name, m.id, m.count)
        btn.Text = titleText
        btn.TextColor3 = m.inBag and Color3.fromRGB(110, 240, 160) or Color3.fromRGB(175, 180, 195)
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.Font = m.inBag and Enum.Font.GothamBold or Enum.Font.Gotham
        btn.TextSize = 11

        btn.MouseButton1Click:Connect(function()
            Config.SelectedSeedId = m.id
            Config.SelectedSeedName = m.name
            selectedLabel.Text = "Seed: " .. m.name .. " (ID: " .. m.id .. ")"
            countLabel.Text = "Di Tas: " .. getSeedCount(m.id) .. " seed"
            updateSelectedIcon(m.id)
        end)
    end

    resultScroll.CanvasSize = UDim2.new(0, 0, 0, math.max(120, #matches * 30))
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    updateSeedList(searchBox.Text)
end)
updateSeedList("")
updateSelectedIcon(Config.SelectedSeedId)

-- =========================================================================
-- 🚀 CORE AUTO WALK & PLANT WORKER (AUTO WALK + LOMPAT NAIK)
-- =========================================================================

local plantThread = nil

-- Controller Pergerakan Alami (Anti-Kick & Zero-Teleport)
local function stopMovement()
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    sendKeySafe(Enum.KeyCode.W, false)
end

local function walkSmoothStep(targetX: number, targetY: number?)
    local targetSafeX = targetX + 0.50
    local maxWait = os.clock() + (Config.MoveSpeed or 0.22) + 0.35

    while os.clock() < maxWait do
        if not Config.Running then break end
        local curX, curY = getPlayerPos()
        local diffX = targetSafeX - curX

        if math.abs(diffX) <= 0.22 then break end

        local moveKey = (diffX > 0) and Enum.KeyCode.D or Enum.KeyCode.A
        local stopKey = (diffX > 0) and Enum.KeyCode.A or Enum.KeyCode.D
        sendKeySafe(stopKey, false)
        sendKeySafe(moveKey, true)

        -- Lompat hanya jika target vertikal berada lebih tinggi
        if targetY and targetY < (curY - 0.80) then
            sendKeySafe(Enum.KeyCode.W, true)
            task.wait(0.06)
            sendKeySafe(Enum.KeyCode.W, false)
        end
        task.wait(0.02)
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    task.wait(0.02)
end

-- Tanam 1 tile secara aman & resmi melalui Game Engine
local function doPlantPure(tx: number, ty: number, seedId: number): boolean
    local curPx, curPy = getPlayerPos()
    
    -- 🛡️ Strict Server Reach Guard
    if not isTileReachable(tx, ty, curPx, curPy) then
        return false
    end

    if not canBuildAt(tx, ty) or not canPlant(tx, ty) then
        return false
    end

    local count = getSeedCount(seedId)
    if count <= 0 then
        return false
    end

    local bp = refreshBackpackReference()
    if bp and bp.selected ~= seedId and type(bp.select) == "function" then
        pcall(function() bp:select(seedId) end)
    end

    -- Gunakan setTileFn resmi engine jika ada
    if setTileFn then
        pcall(function()
            setTileFn("fg", tx, ty, seedId, false, false)
        end)
    elseif plantSeedFn then
        pcall(function()
            plantSeedFn(seedId, tx, ty)
        end)
    else
        if Net and Net.tile and Net.tile.send then
            pcall(function()
                Net.tile.send({
                    layer = 1,
                    x = tx,
                    y = ty,
                    id = seedId,
                    flip = false,
                })
            end)
        end
    end

    if World and World.fg and World.fg[ty] then
        World.fg[ty][tx] = seedId
    end
    if bp and type(bp.remove) == "function" then
        pcall(function() bp:remove(seedId, 1) end)
    end
    if Sfx and origSfxPlay then
        origSfxPlay("tree_plant")
    end

    Config.TotalPlanted = (Config.TotalPlanted or 0) + 1
    -- Delay aman manusiawi dengan micro-jitter acak (+5-15ms)
    local jitter = (math.random(5, 15) / 1000)
    task.wait((Config.PlaceDelay or 0.18) + jitter)
    return true
end

-- Tanam semua tier yang kosong pada suatu kolom X (Atas -> Tengah -> Bawah)
local function plantColumnTiers(colX: number, curPx: number, curPy: number)
    local tiers = getVerticalTiers(colX, curPx, curPy)
    for _, ty in ipairs(tiers) do
        if not Config.Running then break end
        if getSeedCount(Config.SelectedSeedId) <= 0 then break end
        
        local pNowX, pNowY = getPlayerPos()
        if canPlant(colX, ty) and isTileReachable(colX, ty, pNowX, pNowY) then
            doPlantPure(colX, ty, Config.SelectedSeedId)
        end
    end
end

-- 🚶 Langkah 1 tile pelan TANPA lompat: tahan tombol sampai pindah tile, lalu jeda singkat.
-- (walkSmoothStep lama bisa spam lompat karena membandingkan Y target dengan floor(curY))
local function walkOneTile(dir: number): boolean
    local sx = getPlayerPos()
    local startCol = math.floor(sx)
    local moveKey = (dir > 0) and Enum.KeyCode.D or Enum.KeyCode.A
    local stopKey = (dir > 0) and Enum.KeyCode.A or Enum.KeyCode.D
    sendKeySafe(stopKey, false)
    sendKeySafe(moveKey, true)
    local t0 = os.clock()
    while Config.Running and os.clock() - t0 < 0.9 do
        task.wait(0.02)
        local cx = getPlayerPos()
        if math.floor(cx) ~= startCol then break end
    end
    sendKeySafe(moveKey, false)
    task.wait((Config.MoveSpeed or 0.22) + 0.10)
    local ex = getPlayerPos()
    return math.floor(ex) ~= startCol
end

-- Tile yang MASIH bisa ditanam di jangkauan.
-- 3 Row: kolom berdiri + 1 kolom depan. 5 Row: semua kolom dalam ring (+-5).
local function sweepPending(curX: number, curY: number, dir: number, skip: {[number]: number}, dead: {[number]: boolean})
    local list = {}
    local now = os.clock()
    local W = World.w or 100
    local baseCol = math.floor(curX)
    local cols = {}
    if Config.Pattern == "5_ROW" then
        for i = 0, 5 do
            table.insert(cols, baseCol + dir * i)
            if i > 0 then table.insert(cols, baseCol - dir * i) end
        end
    else
        cols = { baseCol, baseCol + dir }
    end
    for _, col in ipairs(cols) do
        if col >= 0 and col < W then
            for _, ty in ipairs(getVerticalTiers(col, curX, curY)) do
                local k = ty * W + col
                if not dead[k] and (skip[k] or 0) <= now then
                    table.insert(list, { x = col, y = ty, k = k })
                end
            end
        end
    end
    return list
end

local function startWorker()
    if plantThread then
        task.cancel(plantThread)
        plantThread = nil
    end

    plantThread = task.spawn(function()
        -- 🛡️ Staff check on start
        local hasStaff, staffName = checkAnyStaffPresent()
        if hasStaff then
            Config.Running = false
            stopMovement()
            toggleBtn.Text = "▶ MULAI AUTO PLANT"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
            selectedLabel.Text = "🚨 STAFF TERDETEKSI: " .. (staffName or "Staff") .. "!"
            print("[AutoPlant Shield] Ada staff saat start (" .. tostring(staffName) .. ")! Membatalkan.")
            return
        end

        print(string.format("[AutoPlant V3.0] Auto Walk mulai: %s (ID %d) | Pola: %s | Naik: %s",
            Config.SelectedSeedName, Config.SelectedSeedId, Config.Pattern, tostring(Config.AutoClimb)))

        local W = World.w or 100
        local H = World.h or 60
        local sweepBlocked = 0                       -- gagal maju berturut-turut
        local sweepFail: {[number]: number} = {}     -- percobaan tanam gagal per tile
        local sweepSkip: {[number]: number} = {}     -- tile gagal tanam -> dilewati sementara
        local sweepStrikes: {[number]: number} = {}
        local deadTiles: {[number]: boolean} = {}    -- tile yang terus gagal -> diabaikan permanen
        local lastBandCheck = 0
        local noClimbUntil = 0

        local function refreshDirText()
            local d = (Config.SweepDir == 1) and "➡ Kanan" or "⬅ Kiri"
            if Config.AutoReverse then
                dirBtn.Text = string.format("Arah Sweep: %s (Auto Reverse: ON)", d)
            else
                dirBtn.Text = string.format("Arah Sweep: %s Saja (Sekali Jalan)", d)
            end
        end

        local function rowInReach(ty: number, py: number): boolean
            return math.abs((ty + 0.5) - (py - 0.475)) <= reachLimit
        end

        -- baris y masih punya tile kosong yang bisa ditanam (seluruh lebar world)?
        local function rowHasPlantable(y: number): boolean
            if y < 0 or y >= H - 1 then return false end
            local row = World.fg[y]
            local below = World.fg[y + 1]
            if not row or not below then return false end
            for x = 0, W - 1 do
                if (row[x] or 0) == 0 and (below[x] or 0) > 0 and not deadTiles[y * W + x] and canPlant(x, y) then
                    return true
                end
            end
            return false
        end

        -- SEMUA baris dalam jangkauan vertikal sudah penuh?
        local function bandHasPlantable(py: number): boolean
            local iy = math.round(py)
            for ty = iy - 7, iy + 7 do
                if rowInReach(ty, py) and rowHasPlantable(ty) then
                    return true
                end
            end
            return false
        end

        -- jalan horizontal ke kolom c (tengah tile)
        local function walkToColumn(c: number, timeout: number): boolean
            local tEnd = os.clock() + timeout
            while Config.Running and os.clock() < tEnd do
                local px = getPlayerPos()
                local diff = (c + 0.5) - px
                if math.abs(diff) <= 0.20 then break end
                local moveKey = (diff > 0) and Enum.KeyCode.D or Enum.KeyCode.A
                local stopKey = (diff > 0) and Enum.KeyCode.A or Enum.KeyCode.D
                sendKeySafe(stopKey, false)
                sendKeySafe(moveKey, true)
                task.wait(0.02)
            end
            sendKeySafe(Enum.KeyCode.A, false)
            sendKeySafe(Enum.KeyCode.D, false)
            task.wait(0.12)
            local px = getPlayerPos()
            return math.abs((c + 0.5) - px) <= 0.40
        end

        local function hasSupport(c: number, y: number): boolean
            local below = World.fg[y + 1] and World.fg[y + 1][c] or 0
            if below <= 0 then return false end
            local item = ItemDB and ItemDB[below]
            return item ~= nil and (item.solid == true or item.platform == true)
        end

        -- kolom c bisa dipakai naik: ada pijakan di baris tujuan & jalur ke atas tidak terhalang blok solid
        local function climbColumnOk(c: number, curRow: number, targetRow: number): boolean
            if c < 1 or c > 98 then return false end
            if not hasSupport(c, targetRow) then return false end
            for y = targetRow, curRow - 1 do
                if isSolid(c, y) then return false end
            end
            return true
        end

        -- 🦘 Lompat ke baris terdekat di atas yang masih punya tile kosong. return ok, alasan
        local function climbToRowAbove(): (boolean, string)
            local px, py = getPlayerPos()
            local curRow = math.floor(py)

            -- 1) baris kosong terdekat di atas jangkauan
            local nextRow = nil
            for y = curRow - 1, 0, -1 do
                if not rowInReach(y, py) and rowHasPlantable(y) then
                    nextRow = y
                    break
                end
            end
            if not nextRow then return false, "none" end

            -- 2) baris berdiri: naik setinggi mungkin, nextRow tetap dalam jangkauan bawah
            local standRow = nextRow
            local reachRows = math.floor(reachLimit)
            for k = math.max(reachRows - 1, 0), 1, -1 do
                local y = nextRow - k
                if y >= 1 and rowHasPlantable(y) then
                    standRow = y
                    break
                end
            end
            if standRow >= curRow then return false, "none" end

            -- 3) kolom terdekat yang bisa dipakai naik
            local curCol = math.floor(px)
            local col = nil
            for off = 0, 45 do
                if climbColumnOk(curCol + off, curRow, standRow) then col = curCol + off break end
                if off > 0 and climbColumnOk(curCol - off, curRow, standRow) then col = curCol - off break end
            end
            if not col then return false, "no-column" end

            selectedLabel.Text = string.format("🦘 Naik ke baris Y=%d (kolom %d)...", standRow, col)
            if not walkToColumn(col, 10) then return false, "walk-fail" end

            -- 4) lompat berulang sampai baris tujuan
            local holdT = 0.20
            local jumps = 0
            while Config.Running and jumps < 14 do
                local _, y = getPlayerPos()
                if math.floor(y) <= standRow then
                    stopMovement()
                    task.wait(0.15)
                    return true, "ok"
                end
                jumps += 1
                sendKeySafe(Enum.KeyCode.W, true)
                task.wait(holdT)
                sendKeySafe(Enum.KeyCode.W, false)

                -- tunggu karakter mendarat / diam
                task.wait(0.25)
                local lastY = y
                local still = 0
                local tWait = os.clock() + 1.2
                while Config.Running and os.clock() < tWait do
                    local _, ny = getPlayerPos()
                    if math.abs(ny - lastY) < 0.01 then still += 1 else still = 0 end
                    lastY = ny
                    if still >= 3 then break end
                    task.wait(0.05)
                end
                local _, afterY = getPlayerPos()
                if math.floor(afterY) >= math.floor(y) then
                    holdT = math.min(holdT + 0.05, 0.40) -- belum naik: tahan W lebih lama
                end
            end
            stopMovement()
            return false, "jump-fail"
        end

        while Config.Running do
            elevate()

            -- 🛡️ Real-time Staff Guard
            local hasStaffNow, sNameNow = checkAnyStaffPresent()
            if hasStaffNow then
                Config.Running = false
                stopMovement()
                toggleBtn.Text = "▶ MULAI AUTO PLANT"
                toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
                selectedLabel.Text = "🚨 STAFF MASUK: " .. (sNameNow or "Staff") .. "! STOP!"
                print("[AutoPlant Shield] Staff terdeteksi (" .. tostring(sNameNow) .. ")! Berhenti seketika.")
                break
            end

            local count = getSeedCount(Config.SelectedSeedId)
            countLabel.Text = string.format("Di Tas: %d seed | Status: Aktif", count)
            miniStatus.Text = string.format("[▶ ON | %d seed | %d]", count, Config.TotalPlanted or 0)

            if count <= 0 then
                selectedLabel.Text = "Status: SEED DI TAS HABIS!"
                selectedLabel.TextColor3 = Color3.fromRGB(255, 90, 90)
                Config.Running = false
                stopMovement()
                toggleBtn.Text = "▶ MULAI AUTO PLANT"
                toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
                miniToggleBtn.Text = "▶ ON"
                miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
                miniStatus.Text = "[⏹ HABIS]"
                break
            end

            -- ==============================================================
            -- AUTO WALK: cek dulu -> tanam sampai habis -> (baris penuh? lompat naik) -> maju 1 tile
            -- ==============================================================
            local curX, curY = getPlayerPos()
            local dir = (Config.SweepDir == 1) and 1 or -1
            local atEnd = false

            local pending = sweepPending(curX, curY, dir, sweepSkip, deadTiles)
            if #pending > 0 then
                selectedLabel.Text = string.format("🌱 Tanam %d tile di jangkauan...", #pending)
                sweepBlocked = 0
                for _, t in ipairs(pending) do
                    if not Config.Running then break end
                    if getSeedCount(Config.SelectedSeedId) <= 0 then break end
                    local pNowX, pNowY = getPlayerPos()
                    if canPlant(t.x, t.y) and isTileReachable(t.x, t.y, pNowX, pNowY) then
                        doPlantPure(t.x, t.y, Config.SelectedSeedId)
                    end
                    if canPlant(t.x, t.y) then
                        -- masih kosong setelah dicoba -> hitung gagal, 3x gagal dilewati 8 detik
                        sweepFail[t.k] = (sweepFail[t.k] or 0) + 1
                        if sweepFail[t.k] >= 3 then
                            sweepSkip[t.k] = os.clock() + 8
                            sweepFail[t.k] = nil
                            sweepStrikes[t.k] = (sweepStrikes[t.k] or 0) + 1
                            if sweepStrikes[t.k] >= 2 then
                                deadTiles[t.k] = true
                                print(string.format("[AutoPlant] Tile (%d,%d) terus gagal, diabaikan.", t.x, t.y))
                            else
                                print(string.format("[AutoPlant] Tile (%d,%d) gagal ditanam 3x, dilewati 8 detik.", t.x, t.y))
                            end
                        end
                    else
                        sweepFail[t.k] = nil
                    end
                end
            else
                -- jangkauan bersih. Semua baris sudah penuh? -> lompat naik + balik arah
                local climbed = false
                if Config.AutoClimb and os.clock() >= noClimbUntil and os.clock() - lastBandCheck >= 1.0 then
                    lastBandCheck = os.clock()
                    if not bandHasPlantable(curY) then
                        selectedLabel.Text = "🦘 Semua baris penuh, lompat ke atas..."
                        local ok, why = climbToRowAbove()
                        if ok then
                            climbed = true
                            sweepBlocked = 0
                            Config.SweepDir = -Config.SweepDir -- arah berlawanan di baris baru
                            refreshDirText()
                            print("[AutoPlant] Naik ke baris atas. Arah jalan sekarang: " .. (Config.SweepDir == 1 and "kanan" or "kiri"))
                        else
                            noClimbUntil = os.clock() + 5
                            if why == "none" then
                                print("[AutoPlant] Tidak ada baris kosong di atas, lanjut jalan biasa.")
                            else
                                print("[AutoPlant] Gagal naik (" .. why .. "), lanjut jalan biasa.")
                            end
                        end
                    end
                end

                if not climbed then
                    selectedLabel.Text = string.format("🚶 Jalan %s...", dir == 1 and "kanan" or "kiri")
                    local nextCol = math.floor(curX) + dir
                    if nextCol < 0 or nextCol >= W then
                        atEnd = true
                    elseif walkOneTile(dir) then
                        sweepBlocked = 0
                    else
                        sweepBlocked += 1
                        if sweepBlocked >= 3 then atEnd = true end
                    end
                end
            end

            if atEnd then
                sweepBlocked = 0
                if Config.AutoReverse then
                    Config.SweepDir = -Config.SweepDir
                    print("[AutoPlant] Mentok di ujung baris, berbalik arah!")
                    refreshDirText()
                    task.wait(0.3)
                else
                    print("[AutoPlant] Sampai di ujung baris farm. Selesai.")
                    Config.Running = false
                    stopMovement()
                    toggleBtn.Text = "▶ MULAI AUTO PLANT"
                    toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
                    break
                end
            end

            task.wait(0.01)
        end
    end)
end

-- 🛡️ Real-Time Staff Detector Event
local paConn = Players.PlayerAdded:Connect(function(player)
    elevate()
    task.wait(0.4)
    if isStaffMember(player) and Config.Running then
        Config.Running = false
        stopMovement()
        if toggleBtn then
            toggleBtn.Text = "▶ MULAI AUTO PLANT"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
        end
        if selectedLabel then
            selectedLabel.Text = "🚨 STAFF MASUK: " .. player.Name .. "! STOP!"
        end
        print("[AutoPlant Shield] Staff terdeteksi (" .. player.Name .. ")! Menghentikan worker.")
    end
end)
table.insert(plantConnections, paConn)

local function toggleRunning()
    Config.Running = not Config.Running
    if Config.Running then
        toggleBtn.Text = "⏹ STOP AUTO PLANT"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(214, 48, 49)
        miniToggleBtn.Text = "⏹ OFF"
        miniToggleBtn.BackgroundColor3 = Color3.fromRGB(214, 48, 49)
        miniStatus.Text = string.format("[▶ ON | Tanam: %d]", Config.TotalPlanted or 0)
        selectedLabel.TextColor3 = Color3.fromRGB(110, 240, 160)
        startWorker()
    else
        toggleBtn.Text = "▶ MULAI AUTO PLANT"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
        miniToggleBtn.Text = "▶ ON"
        miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
        miniStatus.Text = "[⏹ STOP]"
        selectedLabel.Text = "Status: Dihentikan"
        stopMovement()
        if plantThread then
            task.cancel(plantThread)
            plantThread = nil
        end
    end
end

toggleBtn.MouseButton1Click:Connect(toggleRunning)
miniToggleBtn.MouseButton1Click:Connect(toggleRunning)

closeBtn.MouseButton1Click:Connect(function()
    Config.Running = false
    stopMovement()
    if plantThread then task.cancel(plantThread) end
    for _, c in ipairs(plantConnections) do
        pcall(function() c:Disconnect() end)
    end
    if Sfx and origSfxPlay then Sfx.play = origSfxPlay end
    if Sfx and origSfxPlayAt then Sfx.playAt = origSfxPlayAt end
    screenGui:Destroy()
end)

getgenv().AutoPlant_Cleanup = function()
    Config.Running = false
    stopMovement()
    if plantThread then task.cancel(plantThread) end
    for _, c in ipairs(plantConnections) do
        pcall(function() c:Disconnect() end)
    end
    if Sfx and origSfxPlay then Sfx.play = origSfxPlay end
    if Sfx and origSfxPlayAt then Sfx.playAt = origSfxPlayAt end
    if screenGui then screenGui:Destroy() end
end

print("[AutoPlant V3.0] Berhasil dimuat! Auto Walk + Lompat Naik + Pola 5 Row (Ring 11x11).")
getgenv().AutoPlant.ToggleClimb = toggleClimb