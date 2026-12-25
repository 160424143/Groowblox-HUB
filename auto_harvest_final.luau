-- =========================================================================
-- 🌾 AUTO HARVEST & COLLECT PRO V3.0 (GROWBLOX - MCP REAL NATIVE ENGINE)
-- Game: Growblox (Place ID: 112863874972771)
-- Hanya 1 mode: 🚶 AUTO WALK + Auto Harvest
--  1. Karakter jalan pelan sesuai arah (tombol Arah Jalan: Kiri / Kanan).
--     Semua pohon matang dalam jangkauan dipanen dulu, kalau habis jalan lagi.
--  2. 🦘 Lompat Naik Otomatis: kalau SEMUA baris dalam jangkauan sudah bersih,
--     karakter lompat ke baris pohon matang di atasnya, lalu jalan ARAH BERLAWANAN.
--  3. Pola jangkauan: 5 Row (ring of range 11x11), 3 Row, 2 Row Bawah/Atas, 1 Row.
--  4. Native Tree Punch & Harvest (hitFunc Engine), deteksi pohon matang akurat.
--  5. Minimize & Resizable UI.
-- =========================================================================

local set_id = (setthreadidentity or setidentity or function(_) end) :: any
local function elevate()
    pcall(set_id, 8)
end
elevate()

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
getgenv().AutoHarvest = getgenv().AutoHarvest or {}
if getgenv().AutoHarvest_Cleanup then
    pcall(getgenv().AutoHarvest_Cleanup)
end

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui = game:GetService("CoreGui")
local lp = Players.LocalPlayer

local function sendKeySafe(key: Enum.KeyCode, isDown: boolean)
    elevate()
    pcall(function()
        VirtualInputManager:SendKeyEvent(isDown, key, false, game)
    end)
end

-- 🛡️ Anti-AFK
if not getgenv().AutoHarvest_AntiAFK then
    getgenv().AutoHarvest_AntiAFK = true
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
                        local up = debug.getupvalue(fn, i)
                        if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") and rawget(up, "goTo") then
                            return up
                        elseif typeof(up) == "function" then
                            for j = 1, debug.getinfo(up).nups do
                                local inUp = debug.getupvalue(up, j)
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
                                local up = debug.getupvalue(fn, i)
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
    print("[AutoHarvest] Menunggu pemain masuk ke dalam World...")
end

-- 🛡️ UNIVERSAL MODULE RESOLVER (100% Kebal Obfuscasi & Unparenting Shared)
local ItemDB: any = nil
local ItemIcon: any = nil
local Net: any = nil
local Roles: any = nil
local Sfx: any = nil
local AreaLock: any = nil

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

    -- Source 1: getgc(false) closure search (turning, set, pop - ultra fast < 5ms)
    if getgc then
        local okF, fns = pcall(getgc, false)
        if okF and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local n = debug.getinfo(fn).name
                    if n == "turning" or n == "set" or n == "pop" then
                        for i = 1, debug.getinfo(fn).nups do
                            local u = debug.getupvalue(fn, i)
                            if type(u) == "table" and rawget(u, 2) and type(rawget(u, 2)) == "table" and rawget(rawget(u, 2), "name") == "Dirt" then
                                ItemDB = u
                                return ItemDB
                            end
                        end
                    end
                end
            end
            for _, fn in ipairs(fns) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    for i = 1, debug.getinfo(fn).nups do
                        local u = debug.getupvalue(fn, i)
                        if type(u) == "table" and rawget(u, 2) and type(rawget(u, 2)) == "table" and rawget(rawget(u, 2), "name") == "Dirt" then
                            ItemDB = u
                            return ItemDB
                        end
                    end
                end
            end
        end
    end

    -- Source 2: SharedFolder
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    if SharedFolder and SharedFolder:FindFirstChild("ItemDB") then
        pcall(function() ItemDB = r(SharedFolder.ItemDB) end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end
    -- Source 3: InventoryUI.mount upvalue 15
    if not invUI then
        local pg = lp:FindFirstChild("PlayerGui")
        local gg = pg and pg:FindFirstChild("GameGui")
        local im = gg and gg:FindFirstChild("InventoryUI")
        if im then pcall(function() invUI = r(im) end) end
    end
    if invUI and invUI.mount then
        pcall(function()
            local u15 = debug.getupvalue(invUI.mount, 15)
            if type(u15) == "table" and rawget(u15, 2) and rawget(rawget(u15, 2), "name") == "Dirt" then
                ItemDB = u15
            end
        end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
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

    -- Source 1: plantSeed in getgc(false) (Direct & Instant in GrowBlox v1210)
    if getgc then
        local okF, fns = pcall(getgc, false)
        if okF and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if type(fn) == "function" and debug.getinfo(fn).name == "plantSeed" then
                    for i = 1, debug.getinfo(fn).nups do
                        local u = debug.getupvalue(fn, i)
                        if type(u) == "table" and type(rawget(u, "new")) == "function" and type(rawget(u, "set")) == "function" then
                            ItemIcon = u
                            return ItemIcon
                        end
                    end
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
            local u17 = debug.getupvalue(invUI.mount, 17)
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
    local okF, fns = pcall(getgc, false)
    if okF and type(fns) == "table" then
        for _, fn in ipairs(fns) do
            if type(fn) == "function" and debug.getinfo(fn).name == "plantSeed" then
                for i = 1, debug.getinfo(fn).nups do
                    local u = debug.getupvalue(fn, i)
                    if type(u) == "table" and not Sfx and (rawget(u, "playAt") or rawget(u, "play")) and (rawget(u, "IDS") or rawget(u, "ITEM")) then
                        Sfx = u
                        break
                    end
                end
                break
            end
        end
    end
end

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

-- 🔇 Filter Suara Mengganggu (Bungkam suara pukulan besi / bedrock)
local SoundService = game:GetService("SoundService")
local origSfxPlay = Sfx and Sfx.play
local origSfxPlayAt = Sfx and Sfx.playAt

local mutedSfx = {
    cant_place_tile = true,
    punch_locked = true,
    weird_hit = true,
    metal_hit = true,
    metal_destroy = true,
}

if Sfx and Sfx.play then
    Sfx.play = function(id, ...)
        if mutedSfx[id] then return end
        return origSfxPlay(id, ...)
    end
end
if Sfx and Sfx.playAt then
    Sfx.playAt = function(x, y, id, ...)
        if mutedSfx[id] then return end
        return origSfxPlayAt(x, y, id, ...)
    end
end

for sName in pairs(mutedSfx) do
    local snd = SoundService:FindFirstChild(sName)
    if snd and snd:IsA("Sound") then
        snd.Volume = 0
    end
end

pcall(function()
    SoundService.DescendantAdded:Connect(function(child)
        if child:IsA("Sound") and mutedSfx[child.Name] then
            child.Volume = 0
        end
    end)
end)

-- 🛡️ Bypass 0.30s Placement Debounce
if World then
    local dummyFg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
    local dummyBg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
    World.placedAt = {fg = dummyFg, bg = dummyBg}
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

local Config: any = nil
local toggleBtn: any = nil
local selectedLabel: any = nil
local modFlyConn: any = nil

local harvestConnections = {}
local paConn = Players.PlayerAdded:Connect(function(player)
    elevate()
    task.wait(0.4)
    if isStaffMember(player) and Config.Running then
        Config.Running = false
        if toggleBtn then
            toggleBtn.Text = "▶ MULAI AUTO HARVEST (Auto Walk)"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
        end
        if selectedLabel then
            selectedLabel.Text = "🚨 STAFF MASUK: " .. player.Name .. "! STOP!"
        end
        print("[AutoHarvest Shield] Staff terdeteksi masuk (" .. player.Name .. ")! Menghentikan worker.")
    end
end)
table.insert(harvestConnections, paConn)

-- 3. Deteksi Native Functions & Global Tree Database via getgc & World
local hitFunc: any = nil
local treeRipeFunc: any = nil
local allTreesTable: any = nil

-- Method A: getgc(false) scan fungsi hit (100% Native & Pasti Valid)
if getgc then
    local ok, funcs = pcall(getgc, false)
    if ok and type(funcs) == "table" then
        for _, fn in ipairs(funcs) do
            if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) and debug.getinfo(fn).name == "hit" and debug.getinfo(fn).nups >= 20 then
                hitFunc = fn
                for i = 1, debug.getinfo(fn).nups do
                    local u = debug.getupvalue(fn, i)
                    if typeof(u) == "function" then
                        local n = debug.getinfo(u).name
                        if n == "treeRipe" and not treeRipeFunc then
                            treeRipeFunc = u
                        elseif n == "setTree" and not allTreesTable then
                            local stUps = debug.getupvalues(u)
                            if type(stUps[2]) == "table" then allTreesTable = stUps[2] end
                        end
                    elseif type(u) == "table" then
                        if not World and rawget(u, "fg") and rawget(u, "bg") then
                            World = u
                        end
                        if not allTreesTable then
                            for k, v in pairs(u) do
                                if type(k) == "number" and type(v) == "table" and rawget(v, "p") ~= nil then
                                    allTreesTable = u
                                    break
                                end
                            end
                        end
                        if not backpackObj and rawget(u, "slots") and rawget(u, "capacity") then
                            backpackObj = u
                        end
                    end
                end
                break
            end
        end
    end
end

-- Method B: World.ride upvalues scan (Fallback)
if World and type(World.ride) == "function" and (not hitFunc or not treeRipeFunc or not allTreesTable) then
    pcall(function()
        for i = 1, debug.getinfo(World.ride).nups do
            local u = debug.getupvalue(World.ride, i)
            if typeof(u) == "function" then
                local n = debug.getinfo(u).name
                if n == "hit" and not hitFunc then
                    hitFunc = u
                elseif n == "treeRipe" and not treeRipeFunc then
                    treeRipeFunc = u
                end
            elseif type(u) == "table" and not allTreesTable then
                for k, v in pairs(u) do
                    if type(k) == "number" and type(v) == "table" and rawget(v, "p") ~= nil then
                        allTreesTable = u
                        break
                    end
                end
            end
        end
    end)
end

-- Method C: Net.treeChanged.listen fallback
if not allTreesTable and Net and Net.treeChanged and Net.treeChanged.listen then
    pcall(function()
        local listeners = debug.getupvalue(Net.treeChanged.listen, 1)
        if listeners and listeners[1] then
            local setTree = debug.getupvalue(listeners[1], 3)
            allTreesTable = debug.getupvalue(setTree, 2)
        end
    end)
end

if World and World.goTo and (not allTreesTable or not GameController or not hitFunc) then
    local ok, u1 = pcall(debug.getupvalue, World.goTo, 1)
    if ok and type(u1) == "table" then
        if not GameController then GameController = u1 end
        if u1.hit and typeof(u1.hit) == "function" and not hitFunc then
            hitFunc = u1.hit
        end
        if u1.trees and type(u1.trees) == "table" and not allTreesTable then
            allTreesTable = u1.trees
        end
        if u1.treeRipe and typeof(u1.treeRipe) == "function" and not treeRipeFunc then
            treeRipeFunc = u1.treeRipe
        end
        if u1.Items and not ItemDB then ItemDB = u1.Items end
        if u1.ItemIcon and not ItemIcon then ItemIcon = u1.ItemIcon end
        if u1.inv and not backpackObj then backpackObj = u1.inv end
    end
end

if allTreesTable then
    print("[AutoHarvest] Global Tree Database berhasil terhubung via World Engine!")
else
    warn("[AutoHarvest] Peringatan: allTreesTable tidak terdeteksi via World.ride.")
end

-- 4. Deteksi Inventory (100% Bulletproof Growblox v1210 Engine)
local backpackObj: any = nil
local function getInventoryObj(): any
    elevate()
    if backpackObj and type(backpackObj.slots) == "table" then return backpackObj end

    -- Source 1: World.backpackNow
    if World and World.backpackNow then
        local bp = debug.getupvalue(World.backpackNow, 1)
        if bp and type(bp.slots) == "table" then
            backpackObj = bp
            return bp
        end
    end

    -- Source 2: hitFunc upvalues
    if hitFunc then
        for _, up in ipairs(debug.getupvalues(hitFunc)) do
            if type(up) == "table" and type(rawget(up, "slots")) == "table" and type(rawget(up, "capacity")) == "number" then
                backpackObj = up
                return up
            end
        end
    end

    -- Source 3: plantSeed upvalues
    if getgc then
        local ok, funcs = pcall(getgc, false)
        if ok and type(funcs) == "table" then
            for _, fn in ipairs(funcs) do
                if type(fn) == "function" and debug.getinfo(fn).name == "plantSeed" then
                    local bp = debug.getupvalue(fn, 2)
                    if type(bp) == "table" and rawget(bp, "slots") and rawget(bp, "capacity") then
                        backpackObj = bp
                        return bp
                    end
                    break
                end
            end
        end
    end

    -- Source 4: getgc(true) matching slots, capacity, selected
    if getgc then
        local ok, list = pcall(getgc, true)
        if ok and type(list) == "table" then
            for _, v in ipairs(list) do
                if type(v) == "table" and type(rawget(v, "slots")) == "table" and type(rawget(v, "capacity")) == "number" and (rawget(v, "selected") ~= nil or v.select ~= nil) then
                    backpackObj = v
                    return v
                end
            end
        end
    end

    return backpackObj
end

local function getInventoryUI()
    elevate()
    local ok, invUIModule = pcall(function()
        return lp.PlayerGui:WaitForChild("GameGui", 1):WaitForChild("InventoryUI", 1)
    end)
    if ok and invUIModule then
        local okRequire, invUI = pcall(require, invUIModule)
        if okRequire and invUI then return invUI end
    end
    return nil
end

-- 5. Posisi Pemain (Real-Time Floating & Tile Coordinates)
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

-- Cek apakah petak di (x, y) bisa dilewati karakter (tanpa menabrak dinding padat)
local function isPassable(x, y)
    if x < 0 or x >= (World.w or 100) or y < 0 or y >= (World.h or 60) then
        return false
    end
    local fg = World.fg[y] and World.fg[y][x] or 0
    if fg == 0 then return true end
    local k = y * (World.w or 100) + x
    if allTreesTable and allTreesTable[k] then return true end
    ensureItemDB()
    local item = ItemDB and ItemDB[fg]
    if not item then return true end
    if item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed") or item.tree ~= nil then return true end
    if item.collide == false or item.platform == true then return true end
    if item.kind == "door" or string.find(string.lower(getItemName(item)), "entrance") or string.find(string.lower(getItemName(item)), "door") then return true end
    return false
end

local function isSolid(x, y)
    return not isPassable(x, y)
end

-- 6. Konfigurasi
Config = {
    Running = false,
    SelectedTreeId = 0,               -- 0 = Semua Pohon Matang (All) default
    SelectedTreeName = "Semua Pohon Matang (All)",
    MoveSpeed = 0.16,                 -- 0.16s: Kecepatan jalan mulus
    HarvestDelay = 0.16,              -- 0.16s: Jeda panen aman & anti rate-limit
    
    Mode = "AUTO_WALK",               -- satu-satunya mode
    HarvestPattern = "3_ROW",         -- "5_ROW" (ring 11x11), "3_ROW", "2_ROW_DOWN", "2_ROW_UP", "1_ROW"
    AutoClimb = true,                 -- true = baris bersih -> lompat ke baris atas + balik arah
    SingleRowOnly = false,            -- true jika pola 1_ROW
    SweepDir = -1,                    -- 1 = Kanan, -1 = Kiri
    
    -- Auto Collect & Auto Drop (DIMATIKAN TOTAL SESUAI PERMINTAAN USER)
    AutoCollect = false,
    CollectRadius = 1.85,
    AutoDrop = false,
    DropThreshold = 200,
    DropX = 43,
    DropY = 38,
    DropRadiusZone = 4.0,             -- Radius aman dropan tidak disedot kembali
    
    LastHarvestX = nil,
    LastHarvestY = nil,
    IsDropping = false,
    
    TotalHarvested = 0,
    TotalDropsCollected = 0,
    CurrentRowY = nil,
}

getgenv().AutoHarvest.Config = Config

-- Inisialisasi DropX & DropY awal
local initialPx, initialPy = getPlayerPos()
Config.DropX = math.floor(initialPx + 0.5)
Config.DropY = math.floor(initialPy)

-- =========================================================================
-- 🗺️ BFS PATHFINDING ENGINE (NAVIGASI BEBAS RINTANGAN DI SELURUH DUNIA)
-- =========================================================================

local function findPathBFS(startX, startY, endX, endY)
    startX = math.floor(startX + 0.5)
    startY = math.floor(startY) -- 🛡️ Gunakan math.floor agar tidak meleset masuk ke lantai dirt padat!
    endX = math.floor(endX + 0.5)
    endY = math.floor(endY + 0.5)

    -- Koreksi jika startX/startY berada di petak solid (misal terjepit), cari petak udara terdekat
    if not isPassable(startX, startY) then
        for _, off in ipairs({{0, -1}, {0, 1}, {1, 0}, {-1, 0}}) do
            if isPassable(startX + off[1], startY + off[2]) then
                startX, startY = startX + off[1], startY + off[2]
                break
            end
        end
    end

    if startX == endX and startY == endY then return {} end

    -- Jika target akhir persis adalah blok solid, cari petak udara kosong di sekitarnya
    if not isPassable(endX, endY) then
        local adjacentPassable = nil
        for _, off in ipairs({{0, -1}, {-1, 0}, {1, 0}, {0, 1}}) do
            local ax, ay = endX + off[1], endY + off[2]
            if isPassable(ax, ay) then
                adjacentPassable = { x = ax, y = ay }
                break
            end
        end
        if adjacentPassable then
            endX, endY = adjacentPassable.x, adjacentPassable.y
        else
            return nil
        end
    end

    local queue = {{ x = startX, y = startY }}
    local visited = {}
    local parent = {}

    local function posKey(x, y) return y * 1000 + x end
    visited[posKey(startX, startY)] = true

    local head = 1
    local found = false
    local neighbors = {{ x = 1, y = 0 }, { x = -1, y = 0 }, { x = 0, y = 1 }, { x = 0, y = -1 }}

    while head <= #queue and head < 5000 do
        local cur = queue[head]
        head = head + 1

        if cur.x == endX and cur.y == endY then
            found = true
            break
        end

        for _, n in ipairs(neighbors) do
            local nx = cur.x + n.x
            local ny = cur.y + n.y
            local key = posKey(nx, ny)

            if not visited[key] and isPassable(nx, ny) then
                visited[key] = true
                parent[key] = cur
                table.insert(queue, { x = nx, y = ny })
            end
        end
    end

    if not found then return nil end

    local path = {}
    local curr = { x = endX, y = endY }
    local maxSteps = 0
    while curr and (curr.x ~= startX or curr.y ~= startY) and maxSteps < 2000 do
        table.insert(path, 1, curr)
        curr = parent[posKey(curr.x, curr.y)]
        maxSteps = maxSteps + 1
    end
    return path
end

-- 🏃 Controller Pergerakan Alami (Anti-Kick & Zero-Teleport)
local function stopMovement()
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    sendKeySafe(Enum.KeyCode.W, false)
end

local function walkAlongBFSPath(path)
    if not path or #path == 0 then return true end

    for _, pt in ipairs(path) do
        if not Config.Running and not Config.IsDropping then break end
        local targetSafeX = pt.x + 0.50
        local maxWait = os.clock() + (Config.MoveSpeed or 0.16) + 0.35

        while os.clock() < maxWait and (Config.Running or Config.IsDropping) do
            local curX, curY = getPlayerPos()
            local diffX = targetSafeX - curX

            if math.abs(diffX) <= 0.25 then break end

            local moveKey = (diffX > 0) and Enum.KeyCode.D or Enum.KeyCode.A
            local stopKey = (diffX > 0) and Enum.KeyCode.A or Enum.KeyCode.D
            sendKeySafe(stopKey, false)
            sendKeySafe(moveKey, true)

            -- Hanya lompat jika target berada lebih tinggi dari posisi sekarang
            if pt.y < (curY - 0.80) then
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
    stopMovement()
    return true
end

local function ensureOnRow(targetY)
    if not targetY then return end
    local px, py = getPlayerPos()
    if math.floor(py) ~= targetY then
        local curXInt = math.clamp(math.floor(px + 0.5), 2, 97)
        local targetX = curXInt
        if isSolid(targetX, targetY) then
            for offset = 1, 30 do
                local rX = math.clamp(curXInt + offset, 2, 97)
                local lX = math.clamp(curXInt - offset, 2, 97)
                if not isSolid(rX, targetY) then
                    targetX = rX
                    break
                elseif not isSolid(lX, targetY) then
                    targetX = lX
                    break
                end
            end
        end
        local path = findPathBFS(px, py, targetX, targetY)
        if path and #path > 0 then
            walkAlongBFSPath(path)
        else
            World.goTo(targetX, targetY)
            task.wait(0.3)
        end
        task.wait(0.15)
    end
end

-- =========================================================================
-- 🖥️ GUI BUILDER (DENGAN ROW PATH, MINIMIZE & ADJUSTABLE)
-- =========================================================================

local existingGui = lp.PlayerGui:FindFirstChild("GrowbloxAutoHarvestGui") or (pcall(function() return CoreGui:FindFirstChild("GrowbloxAutoHarvestGui") end) and CoreGui:FindFirstChild("GrowbloxAutoHarvestGui"))
if existingGui then pcall(function() existingGui:Destroy() end) end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GrowbloxAutoHarvestGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = lp:WaitForChild("PlayerGui")

local normalWidth = 360
local normalHeight = 590
local isMinimized = false

local frame = Instance.new("Frame")
frame.Name = "AutoHarvestFrame"
frame.Size = UDim2.new(0, normalWidth, 0, normalHeight)
frame.Position = UDim2.new(0.5, -normalWidth / 2, 0.5, -normalHeight / 2)
frame.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
frame.BorderSizePixel = 0
frame.Active = true
frame.Draggable = true
frame.ClipsDescendants = true
frame.Parent = screenGui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

-- Header Bar
local header = Instance.new("Frame", frame)
header.Size = UDim2.new(1, 0, 0, 40)
header.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
header.BorderSizePixel = 0
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 10)

local headerFix = Instance.new("Frame", header)
headerFix.Size = UDim2.new(1, 0, 0, 10)
headerFix.Position = UDim2.new(0, 0, 1, -10)
headerFix.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
headerFix.BorderSizePixel = 0

local title = Instance.new("TextLabel", header)
title.Size = UDim2.new(1, -145, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.Text = "🌾 Growblox Auto Harvest Pro"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.BackgroundTransparency = 1

-- Mini Status Label
local miniStatus = Instance.new("TextLabel", header)
miniStatus.Size = UDim2.new(0, 110, 0, 24)
miniStatus.Position = UDim2.new(0, 70, 0, 8)
miniStatus.Text = "[⏹ STOP | 0/0]"
miniStatus.TextColor3 = Color3.fromRGB(255, 160, 100)
miniStatus.Font = Enum.Font.GothamBold
miniStatus.TextSize = 10
miniStatus.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
miniStatus.Visible = false
Instance.new("UICorner", miniStatus).CornerRadius = UDim.new(0, 4)

-- Quick Start/Stop Mini Button
local miniToggleBtn = Instance.new("TextButton", header)
miniToggleBtn.Size = UDim2.new(0, 48, 0, 24)
miniToggleBtn.Position = UDim2.new(0, 185, 0, 8)
miniToggleBtn.Text = "▶ ON"
miniToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
miniToggleBtn.Font = Enum.Font.GothamBold
miniToggleBtn.TextSize = 10
miniToggleBtn.Visible = false
Instance.new("UICorner", miniToggleBtn).CornerRadius = UDim.new(0, 4)

-- Header Action Buttons
local sizeBtn = Instance.new("TextButton", header)
sizeBtn.Size = UDim2.new(0, 26, 0, 26)
sizeBtn.Position = UDim2.new(1, -90, 0, 7)
sizeBtn.Text = "⛶"
sizeBtn.TextColor3 = Color3.fromRGB(180, 190, 210)
sizeBtn.BackgroundColor3 = Color3.fromRGB(38, 42, 54)
sizeBtn.Font = Enum.Font.GothamBold
sizeBtn.TextSize = 12
Instance.new("UICorner", sizeBtn).CornerRadius = UDim.new(0, 6)

local minBtn = Instance.new("TextButton", header)
minBtn.Size = UDim2.new(0, 26, 0, 26)
minBtn.Position = UDim2.new(1, -60, 0, 7)
minBtn.Text = "−"
minBtn.TextColor3 = Color3.fromRGB(220, 220, 220)
minBtn.BackgroundColor3 = Color3.fromRGB(42, 46, 58)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 6)

local closeBtn = Instance.new("TextButton", header)
closeBtn.Size = UDim2.new(0, 26, 0, 26)
closeBtn.Position = UDim2.new(1, -30, 0, 7)
closeBtn.Text = "✕"
closeBtn.TextColor3 = Color3.fromRGB(240, 100, 100)
closeBtn.BackgroundColor3 = Color3.fromRGB(48, 36, 42)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)

-- Content Container
local contentContainer = Instance.new("ScrollingFrame", frame)
contentContainer.Size = UDim2.new(1, 0, 1, -40)
contentContainer.Position = UDim2.new(0, 0, 0, 40)
contentContainer.BackgroundTransparency = 1
contentContainer.BorderSizePixel = 0
contentContainer.ScrollBarThickness = 4
contentContainer.ScrollBarImageColor3 = Color3.fromRGB(60, 66, 80)
contentContainer.CanvasSize = UDim2.new(0, 0, 0, 540)

-- Search Box
local searchBox = Instance.new("TextBox", contentContainer)
searchBox.Size = UDim2.new(1, -24, 0, 30)
searchBox.Position = UDim2.new(0, 12, 0, 6)
searchBox.PlaceholderText = "🔍 Cari Pohon (sugar, laser, cave, dirt, all)..."
searchBox.Text = ""
searchBox.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
searchBox.TextColor3 = Color3.fromRGB(255, 255, 255)
searchBox.PlaceholderColor3 = Color3.fromRGB(120, 125, 140)
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 11
searchBox.ClearTextOnFocus = false
Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 6)

-- Results Scroll
local resultScroll = Instance.new("ScrollingFrame", contentContainer)
resultScroll.Size = UDim2.new(1, -24, 0, 75)
resultScroll.Position = UDim2.new(0, 12, 0, 40)
resultScroll.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
resultScroll.BorderSizePixel = 0
resultScroll.ScrollBarThickness = 4
resultScroll.ScrollBarImageColor3 = Color3.fromRGB(70, 75, 90)
Instance.new("UICorner", resultScroll).CornerRadius = UDim.new(0, 6)

local listLayout = Instance.new("UIListLayout", resultScroll)
listLayout.Padding = UDim.new(0, 2)

-- 🌍 Live World Scanner Box (Menggantikan Auto-Drop Zone)
local worldBox = Instance.new("Frame", contentContainer)
worldBox.Size = UDim2.new(1, -24, 0, 76)
worldBox.Position = UDim2.new(0, 12, 0, 120)
worldBox.BackgroundColor3 = Color3.fromRGB(24, 28, 38)
worldBox.BorderSizePixel = 0
Instance.new("UICorner", worldBox).CornerRadius = UDim.new(0, 8)

local worldNameLabel = Instance.new("TextLabel", worldBox)
worldNameLabel.Size = UDim2.new(1, -16, 0, 18)
worldNameLabel.Position = UDim2.new(0, 10, 0, 4)
worldNameLabel.Text = "🌍 World: Memuat World..."
worldNameLabel.TextColor3 = Color3.fromRGB(110, 240, 160)
worldNameLabel.Font = Enum.Font.GothamBold
worldNameLabel.TextSize = 11
worldNameLabel.TextXAlignment = Enum.TextXAlignment.Left
worldNameLabel.BackgroundTransparency = 1

local worldStatsLabel = Instance.new("TextLabel", worldBox)
worldStatsLabel.Size = UDim2.new(1, -16, 0, 18)
worldStatsLabel.Position = UDim2.new(0, 10, 0, 24)
worldStatsLabel.Text = "🌳 Pohon: 0 Matang | 0 Tumbuh | Total: 0"
worldStatsLabel.TextColor3 = Color3.fromRGB(220, 225, 235)
worldStatsLabel.Font = Enum.Font.Gotham
worldStatsLabel.TextSize = 10
worldStatsLabel.TextXAlignment = Enum.TextXAlignment.Left
worldStatsLabel.BackgroundTransparency = 1

local scanWorldBtn = Instance.new("TextButton", worldBox)
scanWorldBtn.Size = UDim2.new(1, -20, 0, 26)
scanWorldBtn.Position = UDim2.new(0, 10, 0, 44)
scanWorldBtn.Text = "🔄 Scan World Sekarang"
scanWorldBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
scanWorldBtn.BackgroundColor3 = Color3.fromRGB(52, 120, 246)
scanWorldBtn.Font = Enum.Font.GothamBold
scanWorldBtn.TextSize = 11
Instance.new("UICorner", scanWorldBtn).CornerRadius = UDim.new(0, 6)

-- Info Box
local infoBox = Instance.new("Frame", contentContainer)
infoBox.Size = UDim2.new(1, -24, 0, 62)
infoBox.Position = UDim2.new(0, 12, 0, 202)
infoBox.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
infoBox.BorderSizePixel = 0
Instance.new("UICorner", infoBox).CornerRadius = UDim.new(0, 6)

local selectedLabel = Instance.new("TextLabel", infoBox)
selectedLabel.Size = UDim2.new(1, -16, 0, 18)
selectedLabel.Position = UDim2.new(0, 8, 0, 4)
selectedLabel.Text = "🎯 Target: Semua Pohon Matang (All)"
selectedLabel.TextColor3 = Color3.fromRGB(110, 240, 160)
selectedLabel.TextXAlignment = Enum.TextXAlignment.Left
selectedLabel.Font = Enum.Font.GothamBold
selectedLabel.TextSize = 11
selectedLabel.BackgroundTransparency = 1

local countLabel = Instance.new("TextLabel", infoBox)
countLabel.Size = UDim2.new(1, -16, 0, 18)
countLabel.Position = UDim2.new(0, 8, 0, 22)
countLabel.Text = "🌳 Pohon Matang di World: 0 | Panen: 0"
countLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
countLabel.TextXAlignment = Enum.TextXAlignment.Left
countLabel.Font = Enum.Font.Gotham
countLabel.TextSize = 11
countLabel.BackgroundTransparency = 1

local dropCountLabel = Instance.new("TextLabel", infoBox)
dropCountLabel.Size = UDim2.new(1, -16, 0, 18)
dropCountLabel.Position = UDim2.new(0, 8, 0, 40)
dropCountLabel.Text = "🎒 Status Tas: Memeriksa..."
dropCountLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
dropCountLabel.TextXAlignment = Enum.TextXAlignment.Left
dropCountLabel.Font = Enum.Font.Gotham
dropCountLabel.TextSize = 11
dropCountLabel.BackgroundTransparency = 1

-- Tombol Lompat Naik Otomatis (ON / OFF)
local climbBtn = Instance.new("TextButton", contentContainer)
climbBtn.Size = UDim2.new(1, -24, 0, 30)
climbBtn.Position = UDim2.new(0, 12, 0, 270)
climbBtn.Text = "🦘 Lompat Naik Otomatis: ON"
climbBtn.TextColor3 = Color3.fromRGB(110, 240, 160)
climbBtn.BackgroundColor3 = Color3.fromRGB(44, 49, 64)
climbBtn.Font = Enum.Font.GothamBold
climbBtn.TextSize = 11
Instance.new("UICorner", climbBtn).CornerRadius = UDim.new(0, 6)

-- Pattern Selector Button (🌟 3 Row / ⬇️ 2 Row Bawah / ⬆️ 2 Row Atas / 🎯 1 Row)
local patterns = {
    { id = "3_ROW", text = "Pola: 🌟 3 Row (Atas, Tengah, Bawah)", color = Color3.fromRGB(255, 215, 0) },
    { id = "2_ROW_DOWN", text = "Pola: ⬇️ 2 Row (Tengah & Bawah)", color = Color3.fromRGB(120, 220, 255) },
    { id = "2_ROW_UP", text = "Pola: ⬆️ 2 Row (Tengah & Atas)", color = Color3.fromRGB(255, 160, 220) },
    { id = "1_ROW", text = "Pola: 🎯 1 Row (Tengah Saja)", color = Color3.fromRGB(110, 240, 160) },
    { id = "5_ROW", text = "Pola: 💎 5 Row (Ring 11x11)", color = Color3.fromRGB(190, 140, 255) },
}
local currentPatternIdx = 1

local patternBtn = Instance.new("TextButton", contentContainer)
patternBtn.Size = UDim2.new(1, -24, 0, 30)
patternBtn.Position = UDim2.new(0, 12, 0, 304)
patternBtn.Text = patterns[1].text
patternBtn.TextColor3 = patterns[1].color
patternBtn.BackgroundColor3 = Color3.fromRGB(34, 40, 54)
patternBtn.Font = Enum.Font.GothamBold
patternBtn.TextSize = 11
patternBtn.Visible = true
Instance.new("UICorner", patternBtn).CornerRadius = UDim.new(0, 6)

-- Jangkauan tiap pola. box = kotak ring of range (11x11 -> +-5), selain itu radius 2.85
local function getPatternSpec()
    local p = Config.HarvestPattern
    if p == "5_ROW" then
        return { offsets = { 0, -2, 2, -4, 4, -1, 1, -3, 3, -5, 5 }, reachX = 5, up = 5, down = 5, box = true }
    elseif p == "2_ROW_DOWN" then
        return { offsets = { 0, 1, 2, 3 }, reachX = 2, up = 0, down = 2, box = false }
    elseif p == "2_ROW_UP" then
        return { offsets = { 0, -1, -2, -3 }, reachX = 2, up = 2, down = 0, box = false }
    elseif p == "1_ROW" then
        return { offsets = { 0 }, reachX = 2, up = 0, down = 0, box = false }
    end
    return { offsets = { 0, -2, 2, -1, 1, -3, 3 }, reachX = 2, up = 2, down = 2, box = false }
end

local function getVerticalOffsets()
    return getPatternSpec().offsets
end

-- Horizontal Sweep Direction Button (Kiri / Kanan)
local dirBtn = Instance.new("TextButton", contentContainer)
dirBtn.Size = UDim2.new(1, -24, 0, 28)
dirBtn.Position = UDim2.new(0, 12, 0, 338)
dirBtn.Text = "Arah Jalan: ⬅ Kiri"
dirBtn.TextColor3 = Color3.fromRGB(200, 205, 220)
dirBtn.BackgroundColor3 = Color3.fromRGB(30, 34, 46)
dirBtn.Font = Enum.Font.Gotham
dirBtn.TextSize = 11
Instance.new("UICorner", dirBtn).CornerRadius = UDim.new(0, 6)

-- ⚡ Dual Speed Panel (Break Delay & Move Speed Controls)
local speedPanel = Instance.new("Frame", contentContainer)
speedPanel.Size = UDim2.new(1, -24, 0, 64)
speedPanel.Position = UDim2.new(0, 12, 0, 370)
speedPanel.BackgroundColor3 = Color3.fromRGB(26, 30, 40)
speedPanel.BorderSizePixel = 0
Instance.new("UICorner", speedPanel).CornerRadius = UDim.new(0, 6)

-- Row 1: Break / Harvest Delay (Kecepatan Pukul Pohon)
local hdMinus = Instance.new("TextButton", speedPanel)
hdMinus.Size = UDim2.new(0, 24, 0, 22)
hdMinus.Position = UDim2.new(0, 8, 0, 7)
hdMinus.Text = "−"
hdMinus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
hdMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
hdMinus.Font = Enum.Font.GothamBold
Instance.new("UICorner", hdMinus).CornerRadius = UDim.new(0, 4)

local harvestDelayLabel = Instance.new("TextLabel", speedPanel)
harvestDelayLabel.Size = UDim2.new(1, -72, 0, 22)
harvestDelayLabel.Position = UDim2.new(0, 36, 0, 7)
harvestDelayLabel.Text = string.format("Break Delay: %.2fs (Kecepatan Pukul)", Config.HarvestDelay or 0.16)
harvestDelayLabel.TextColor3 = Color3.fromRGB(210, 215, 230)
harvestDelayLabel.TextSize = 11
harvestDelayLabel.Font = Enum.Font.Gotham
harvestDelayLabel.BackgroundTransparency = 1

local hdPlus = Instance.new("TextButton", speedPanel)
hdPlus.Size = UDim2.new(0, 24, 0, 22)
hdPlus.Position = UDim2.new(1, -32, 0, 7)
hdPlus.Text = "+"
hdPlus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
hdPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
hdPlus.Font = Enum.Font.GothamBold
Instance.new("UICorner", hdPlus).CornerRadius = UDim.new(0, 4)

hdMinus.MouseButton1Click:Connect(function()
    Config.HarvestDelay = math.max(0.12, (Config.HarvestDelay or 0.16) - 0.02)
    harvestDelayLabel.Text = string.format("Break Delay: %.2fs (Kecepatan Pukul)", Config.HarvestDelay)
end)

hdPlus.MouseButton1Click:Connect(function()
    Config.HarvestDelay = math.min(0.40, (Config.HarvestDelay or 0.16) + 0.02)
    harvestDelayLabel.Text = string.format("Break Delay: %.2fs (Kecepatan Pukul)", Config.HarvestDelay)
end)

-- Row 2: Move Speed (Kecepatan Jalan Karakter)
local msMinus = Instance.new("TextButton", speedPanel)
msMinus.Size = UDim2.new(0, 24, 0, 22)
msMinus.Position = UDim2.new(0, 8, 0, 35)
msMinus.Text = "−"
msMinus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
msMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
msMinus.Font = Enum.Font.GothamBold
Instance.new("UICorner", msMinus).CornerRadius = UDim.new(0, 4)

local moveSpeedLabel = Instance.new("TextLabel", speedPanel)
moveSpeedLabel.Size = UDim2.new(1, -72, 0, 22)
moveSpeedLabel.Position = UDim2.new(0, 36, 0, 35)
moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed or 0.22)
moveSpeedLabel.TextColor3 = Color3.fromRGB(210, 215, 230)
moveSpeedLabel.TextSize = 11
moveSpeedLabel.Font = Enum.Font.Gotham
moveSpeedLabel.BackgroundTransparency = 1

local msPlus = Instance.new("TextButton", speedPanel)
msPlus.Size = UDim2.new(0, 24, 0, 22)
msPlus.Position = UDim2.new(1, -32, 0, 35)
msPlus.Text = "+"
msPlus.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
msPlus.TextColor3 = Color3.fromRGB(255, 255, 255)
msPlus.Font = Enum.Font.GothamBold
Instance.new("UICorner", msPlus).CornerRadius = UDim.new(0, 4)

msMinus.MouseButton1Click:Connect(function()
    Config.MoveSpeed = math.max(0.14, (Config.MoveSpeed or 0.22) - 0.02)
    moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
end)

msPlus.MouseButton1Click:Connect(function()
    Config.MoveSpeed = math.min(0.45, (Config.MoveSpeed or 0.22) + 0.02)
    moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
end)

-- Main Toggle Button (Start / Stop)
local toggleBtn = Instance.new("TextButton", contentContainer)
toggleBtn.Size = UDim2.new(1, -24, 0, 44)
toggleBtn.Position = UDim2.new(0, 12, 0, 440)
toggleBtn.Text = "▶ MULAI AUTO WALK"
toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
toggleBtn.BackgroundColor3 = Color3.fromRGB(52, 120, 246)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 12
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

-- Drag-Resize Handle (Pojok Kanan Bawah)
local resizeHandle = Instance.new("TextButton", frame)
resizeHandle.Size = UDim2.new(0, 14, 0, 14)
resizeHandle.Position = UDim2.new(1, -14, 1, -14)
resizeHandle.Text = "◢"
resizeHandle.TextColor3 = Color3.fromRGB(100, 110, 130)
resizeHandle.BackgroundTransparency = 1
resizeHandle.Font = Enum.Font.GothamBold
resizeHandle.TextSize = 10
resizeHandle.ZIndex = 20

local isResizing = false
local startMousePos = Vector2.new()
local startFrameSize = Vector2.new()

resizeHandle.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        isResizing = true
        startMousePos = UserInputService:GetMouseLocation()
        startFrameSize = Vector2.new(frame.AbsoluteSize.X, frame.AbsoluteSize.Y)
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                isResizing = false
            end
        end)
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if isResizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local currentMouse = UserInputService:GetMouseLocation()
        local delta = currentMouse - startMousePos
        local newW = math.clamp(startFrameSize.X + delta.X, 290, 600)
        local newH = math.clamp(startFrameSize.Y + delta.Y, 260, 800)
        normalWidth = newW
        normalHeight = newH
        frame.Size = UDim2.new(0, newW, 0, newH)
    end
end)

-- Minimize Button Logic
minBtn.MouseButton1Click:Connect(function()
    isMinimized = not isMinimized
    if isMinimized then
        contentContainer.Visible = false
        resizeHandle.Visible = false
        frame.Size = UDim2.new(0, 310, 0, 40)
        minBtn.Text = "＋"
        miniStatus.Visible = true
        miniToggleBtn.Visible = true
    else
        frame.Size = UDim2.new(0, normalWidth, 0, normalHeight)
        contentContainer.Visible = true
        resizeHandle.Visible = true
        minBtn.Text = "−"
        miniStatus.Visible = false
        miniToggleBtn.Visible = false
    end
end)

-- Preset Size Cycle Button
local sizePresets = {
    { w = 360, h = 560, name = "Normal" },
    { w = 310, h = 420, name = "Compact" },
}
local currentPresetIndex = 1

sizeBtn.MouseButton1Click:Connect(function()
    if isMinimized then return end
    currentPresetIndex = (currentPresetIndex % #sizePresets) + 1
    local p = sizePresets[currentPresetIndex]
    normalWidth = p.w
    normalHeight = p.h
    frame.Size = UDim2.new(0, normalWidth, 0, normalHeight)
end)

-- =========================================================================
-- 🌳 LOGIKA POHON, SEED & SEARCH (GLOBAL DATABASE ACCURATE)
-- =========================================================================

local function getMatchingSeedId(targetId: number): number?
    if not ItemDB or targetId == 0 then return nil end
    local item = ItemDB[targetId]
    if not item then return nil end
    if item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed") then
        return targetId
    end
    if ItemDB[targetId + 1] and (ItemDB[targetId + 1].kind == "seed" or string.find(string.lower(getItemName(ItemDB[targetId + 1])), "seed")) then
        return targetId + 1
    end
    local cleanName = string.lower((string.gsub(getItemName(item), "`(%S)", "")))
    for id, other in pairs(ItemDB) do
        if type(other) == "table" then
            local otherName = getItemName(other)
            if otherName ~= "" then
                local oname = string.lower((string.gsub(otherName, "`(%S)", "")))
                if oname == cleanName .. " seed" or oname == cleanName .. " seeds" then
                    return id
                end
            end
        end
    end
    return nil
end

local function isTreeRipeAt(x, y)
    if x < 0 or x >= (World.w or 100) or y < 0 or y >= (World.h or 60) then
        return false
    end
    local fg = World.fg[y] and World.fg[y][x] or 0
    if fg == 0 then return false end

    ensureItemDB()
    if Config.SelectedTreeId ~= 0 then
        local seedId = getMatchingSeedId(Config.SelectedTreeId) or Config.SelectedTreeId
        local match = (fg == Config.SelectedTreeId) or (fg == seedId) or 
                      (Config.SelectedTreeId == 954 and fg == 955) or 
                      (Config.SelectedTreeId == 955 and fg == 955)
        if not match then return false end
    else
        local isTree = false
        local item = ItemDB and ItemDB[fg]
        if item and (item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed") or item.tree ~= nil) then
            isTree = true
        end
        local k = y * (World.w or 100) + x
        if allTreesTable and allTreesTable[k] then
            isTree = true
        end
        if not isTree then return false end
    end

    local k = y * (World.w or 100) + x
    local treeData = allTreesTable and allTreesTable[k]
    if treeData then
        if treeRipeFunc and typeof(treeRipeFunc) == "function" then
            local ok, ripe = pcall(treeRipeFunc, fg, treeData)
            if ok and type(ripe) == "boolean" then
                return ripe
            end
            local ok2, ripe2 = pcall(treeRipeFunc, treeData)
            if ok2 and type(ripe2) == "boolean" then
                return ripe2
            end
        end
        local grow = (ItemDB and ItemDB[fg] and ItemDB[fg].grow) or 0
        return (treeData.p + grow) <= workspace:GetServerTimeNow()
    else
        -- Jika tidak ada record tree di database tapi tile adalah seed tanaman, petak ini matang/bisa dipanen
        return true
    end
end

local function getRipeTreeCount(targetId)
    local ripeCount = 0
    local targetTreeId = targetId or Config.SelectedTreeId
    local seedId = (targetTreeId ~= 0) and (getMatchingSeedId(targetTreeId) or targetTreeId) or nil
    for y = 0, (World.h or 60) - 1 do
        for x = 0, (World.w or 100) - 1 do
            local fg = World.fg[y] and World.fg[y][x] or 0
            if fg ~= 0 then
                local match = (targetTreeId == 0) or 
                              (fg == targetTreeId) or 
                              (seedId and fg == seedId) or
                              (targetTreeId == 954 and fg == 955) or 
                              (targetTreeId == 955 and fg == 955)
                if match and isTreeRipeAt(x, y) then
                    ripeCount = ripeCount + 1
                end
            end
        end
    end
    return ripeCount
end

local function getActiveFarmRows()
    local rowMap = {}
    local seedId = (Config.SelectedTreeId ~= 0) and (getMatchingSeedId(Config.SelectedTreeId) or Config.SelectedTreeId) or nil
    for y = 0, (World.h or 60) - 1 do
        for x = 0, (World.w or 100) - 1 do
            local fg = World.fg[y] and World.fg[y][x] or 0
            if fg ~= 0 then
                local match = (Config.SelectedTreeId == 0) or 
                              (fg == Config.SelectedTreeId) or 
                              (seedId and fg == seedId) or
                              (Config.SelectedTreeId == 954 and fg == 955) or
                              (Config.SelectedTreeId == 955 and fg == 955)
                if match and isTreeRipeAt(x, y) then
                    rowMap[y] = (rowMap[y] or 0) + 1
                end
            end
        end
    end
    local rows = {}
    for y in pairs(rowMap) do
        table.insert(rows, y)
    end
    table.sort(rows)
    return rows
end

local function updateSearchResults(filterText)
    elevate()
    ensureItemDB()
    ensureItemIcon()

    for _, child in ipairs(resultScroll:GetChildren()) do
        if child:IsA("TextButton") or child:IsA("TextLabel") then child:Destroy() end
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

    local q = string.lower(filterText or "")
    local matched = {}

    if q == "" or string.find("semua pohon matang all", q) then
        local ripeAll = getRipeTreeCount(0)
        table.insert(matched, { id = 0, name = "Semua Pohon Matang (All)", ripe = ripeAll })
    end

    for id, item in pairs(ItemDB) do
        if type(item) == "table" and item.name and (item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed") or string.lower(getItemName(item)) == "sugar cane") then
            local nameLower = string.lower(getItemName(item))
            if q == "" or string.find(nameLower, q, 1, true) then
                local ripe = getRipeTreeCount(id)
                table.insert(matched, {
                    id = id,
                    name = getItemName(item),
                    ripe = ripe,
                })
            end
        end
    end

    table.sort(matched, function(a, b)
        if a.id == 0 then return true end
        if b.id == 0 then return false end
        return a.ripe > b.ripe
    end)

    resultScroll.CanvasSize = UDim2.new(0, 0, 0, #matched * 28)

    for _, data in ipairs(matched) do
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -6, 0, 26)
        if data.id == 0 then
            btn.Text = string.format("   🌟 %s  (Ripe: %d)", data.name, data.ripe)
        else
            btn.Text = string.format("        %s  (Ripe: %d)", data.name, data.ripe)
        end
        btn.TextColor3 = (data.id == Config.SelectedTreeId) and Color3.fromRGB(110, 240, 160) or Color3.fromRGB(220, 220, 225)
        btn.BackgroundColor3 = (data.id == Config.SelectedTreeId) and Color3.fromRGB(36, 44, 58) or Color3.fromRGB(18, 20, 26)
        btn.TextXAlignment = Enum.TextXAlignment.Left
        btn.Font = Enum.Font.Gotham
        btn.TextSize = 11
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 4)
        corner.Parent = btn
        btn.Parent = resultScroll

        if data.id > 0 then
            local iconF = Instance.new("Frame")
            iconF.Size = UDim2.fromOffset(22, 22)
            iconF.Position = UDim2.new(0, 3, 0.5, -11)
            iconF.BackgroundTransparency = 1
            iconF.Parent = btn

            pcall(function()
                if ItemIcon and type(ItemIcon.new) == "function" then
                    local ic = ItemIcon.new(iconF, UDim2.fromOffset(20, 20), 2)
                    ItemIcon.set(ic, data.id)
                    if ic then
                        local fr = (type(ic) == "table" and ic.frame) or (typeof(ic) == "Instance" and ic)
                        if fr then
                            fr.AnchorPoint = Vector2.new(0.5, 0.5)
                            fr.Position = UDim2.fromScale(0.5, 0.5)
                        end
                    end
                end
            end)
        end

        btn.MouseButton1Click:Connect(function()
            Config.SelectedTreeId = data.id
            Config.SelectedTreeName = data.name
            selectedLabel.Text = "🎯 Target: " .. data.name
            countLabel.Text = string.format("🌳 Pohon Matang di World: %d | Panen: %d", getRipeTreeCount(data.id), Config.TotalHarvested)
            updateSearchResults(searchBox.Text)
        end)
    end
end

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
    updateSearchResults(searchBox.Text)
end)

updateSearchResults("")

pcall(function()
    countLabel.Text = string.format("🌳 Pohon Matang di World: %d | Panen: %d", getRipeTreeCount(Config.SelectedTreeId), Config.TotalHarvested)
end)

local function isTree(tileId: number): boolean
    if not tileId or tileId <= 0 then return false end
    ensureItemDB()
    local item = ItemDB and ItemDB[tileId]
    if item and (item.kind == "seed" or string.find(string.lower(getItemName(item)), "seed") or item.tree ~= nil) then
        return true
    end
    return false
end

local function scanCurrentWorld()
    elevate()
    if not World then
        World = findWorldFromAnySource()
    end
    local wName = (World and World.name) or "Unknown World"
    local wW = (World and World.w) or 100
    local wH = (World and World.h) or 60

    worldNameLabel.Text = string.format("🌍 World: %s (%dx%d)", tostring(wName), wW, wH)

    local ripeCount = 0
    local growingCount = 0
    local totalTrees = 0

    if World and World.fg then
        for y = 0, wH - 1 do
            if World.fg[y] then
                for x = 0, wW - 1 do
                    local tileId = World.fg[y][x]
                    if tileId and isTree(tileId) then
                        totalTrees = totalTrees + 1
                        if isTreeRipeAt(x, y) then
                            ripeCount = ripeCount + 1
                        else
                            growingCount = growingCount + 1
                        end
                    end
                end
            end
        end
    end

    worldStatsLabel.Text = string.format("🌳 Pohon: %d Matang | %d Tumbuh | Total: %d", ripeCount, growingCount, totalTrees)
    print(string.format("[AutoHarvest] World Scan: %s (%dx%d) - Matang: %d, Tumbuh: %d, Total: %d", wName, wW, wH, ripeCount, growingCount, totalTrees))
end

scanWorldBtn.MouseButton1Click:Connect(scanCurrentWorld)

local function updateClimbUI()
    if Config.AutoClimb then
        climbBtn.Text = "🦘 Lompat Naik Otomatis: ON"
        climbBtn.TextColor3 = Color3.fromRGB(110, 240, 160)
    else
        climbBtn.Text = "🦘 Lompat Naik Otomatis: OFF"
        climbBtn.TextColor3 = Color3.fromRGB(200, 205, 220)
    end
end

local function toggleClimb()
    Config.AutoClimb = not Config.AutoClimb
    updateClimbUI()
    print("[AutoHarvest] Lompat naik otomatis: " .. (Config.AutoClimb and "ON" or "OFF"))
end
updateClimbUI()

local function setPatternById(patId)
    for idx, p in ipairs(patterns) do
        if p.id == patId then
            currentPatternIdx = idx
            Config.HarvestPattern = p.id
            Config.SingleRowOnly = (p.id == "1_ROW")
            patternBtn.Text = p.text
            patternBtn.TextColor3 = p.color
            print(string.format("[AutoHarvest] Pola jangkauan diubah: %s", p.text))
            return true
        end
    end
    return false
end

local function cyclePattern()
    currentPatternIdx = currentPatternIdx + 1
    if currentPatternIdx > #patterns then
        currentPatternIdx = 1
    end
    local p = patterns[currentPatternIdx]
    Config.HarvestPattern = p.id
    Config.SingleRowOnly = (p.id == "1_ROW")
    patternBtn.Text = p.text
    patternBtn.TextColor3 = p.color
    print(string.format("[AutoHarvest] Pola jangkauan diubah: %s", p.text))
end

-- Hubungkan Event Klik
climbBtn.MouseButton1Click:Connect(toggleClimb)
patternBtn.MouseButton1Click:Connect(cyclePattern)

-- Tombol Arah Sweep Awal
dirBtn.MouseButton1Click:Connect(function()
    Config.SweepDir = -Config.SweepDir
    dirBtn.Text = string.format("Arah Jalan: %s", Config.SweepDir == 1 and "➡ Kanan" or "⬅ Kiri")
end)

-- Speed controls are hooked above

-- =========================================================================
-- 🧲 ENGINE AUTO COLLECT (DENGAN ZONA DROP BLACKLIST & ANTI-RECOLLECT)
-- =========================================================================

local function isDropInBlacklistZone(dropX, dropY)
    -- 🛡️ Blacklist zone HANYA berlaku di lantai/baris Y yang sama dengan drop spot (tidak mengganggu baris lain)
    if math.abs(dropY - Config.DropY) > 1.2 then
        return false
    end
    local dx = dropX - Config.DropX
    return math.abs(dx) <= (Config.DropRadiusZone or 3.0)
end

local function purgeGhostDrops()
    if not World or not World.dropList or not World.dropTaken then return end
    local drops = World.dropList()
    if not drops then return end
    for _, d in ipairs(drops) do
        if d.refused or d.taking then
            pcall(function() World.dropTaken(d.uid, 0) end)
        end
    end
end

local function scanAndCollectDrops(px, py)
    -- 🛡️ DIMATIKAN TOTAL: Auto Claim dimatikan sesuai permintaan user (Zero Honeypot)
    return
end

-- =========================================================================
-- 📦 ROUTINE AUTO-DROP 200 ITEMS & AUTO-RESUME VIA BFS
-- =========================================================================

local dropCooldown = {}

local function isItemRelatedToHarvest(id)
    if not id or id <= 0 then return false end
    ensureItemDB()
    if Config.SelectedTreeId == 0 then
        local item = ItemDB and ItemDB[id]
        return item and (item.kind == "seed" or item.kind == "block" or string.find(string.lower(getItemName(item)), "seed") or item.block ~= nil)
    end
    -- Target Sugar Cane
    if Config.SelectedTreeId == 955 or Config.SelectedTreeId == 954 then
        return id == 954 or id == 955
    end
    -- Target lainnya
    if id == Config.SelectedTreeId then return true end
    local selItem = ItemDB and ItemDB[Config.SelectedTreeId]
    if selItem and selItem.block == id then return true end
    local item = ItemDB and ItemDB[id]
    if item and item.seed == Config.SelectedTreeId then return true end
    return false
end

local function checkAndExecuteAutoDrop()
    -- 🛡️ DIMATIKAN TOTAL: Auto Drop dimatikan sesuai permintaan user
    return false
end

-- =========================================================================
-- 🌾 HARVEST WORKER ENGINE (AUTO WALK + LOMPAT NAIK)
-- =========================================================================

local function harvestTile(tx, ty)
    elevate()
    -- 1. Pastikan equip Fist (ID 18) agar pukulan memanen pohon, bukan menaruh balok
    local bp = getInventoryObj()
    if bp and type(bp.select) == "function" then
        pcall(function() bp:select(18) end)
    end
    if World and World.punchReady then
        World.punchReady = 0
    end

    -- 2. Pukul pohon secara native via hitFunc atau network fallback (layer = 2)
    local hits = 0
    while hits < 3 and isTreeRipeAt(tx, ty) and Config.Running do
        if hitFunc then
            pcall(hitFunc, tx, ty, true)
        else
            if Net and Net.tile and Net.tile.send then
                pcall(function()
                    Net.tile.send({
                        layer = 2,
                        x = tx,
                        y = ty,
                        id = 18,
                        flip = false,
                    })
                end)
            end
            if Net and Net.harvest and Net.harvest.send then
                pcall(function() Net.harvest.send({ x = tx, y = ty }) end)
            end
        end
        hits = hits + 1
        Config.TotalHarvested = Config.TotalHarvested + 1
        task.wait(Config.HarvestDelay)
        if not isTreeRipeAt(tx, ty) then break end
    end
end

local harvestThread = nil

local function startWorker()
    if harvestThread then task.cancel(harvestThread) end

    harvestThread = task.spawn(function()
        local curPx, curPy = getPlayerPos()

        -- 🛡️ Staff check on start
        local hasStaff, staffName = checkAnyStaffPresent()
        if hasStaff then
            Config.Running = false
            toggleBtn.Text = "▶ MULAI AUTO WALK"
            toggleBtn.BackgroundColor3 = Color3.fromRGB(52, 120, 246)
            selectedLabel.Text = "🚨 STAFF TERDETEKSI: " .. (staffName or "Staff") .. "!"
            print("[AutoHarvest Shield] Ada staff di world saat start (" .. tostring(staffName) .. ")! Membatalkan.")
            return
        end

        print(string.format("[AutoHarvest] Auto Walk mulai di (%.1f, %.1f) - Target: %s - Pola: %s - Naik: %s",
            curPx, curPy, Config.SelectedTreeName, Config.HarvestPattern, tostring(Config.AutoClimb)))

        purgeGhostDrops()
        local lastCountTime = 0

        local W = World.w or 100
        local H = World.h or 60
        local skipUntil: {[number]: number} = {}   -- pohon gagal dipanen -> dilewati sementara
        local failCount: {[number]: number} = {}
        local skipStrikes: {[number]: number} = {}
        local deadTrees: {[number]: boolean} = {}  -- pohon yang terus gagal -> diabaikan permanen
        local ripeWorld = -1
        local blockedCount = 0
        local lastReverse = 0
        local lastBandCheck = 0
        local noClimbUntil = 0

        -- semua pohon matang dalam jangkauan sesuai pola
        local function ripeInReach(px: number, py: number)
            local list = {}
            local now = os.clock()
            local spec = getPatternSpec()
            local centerCol = math.floor(px + 0.5)
            local pY = math.floor(py)
            local hOffs = { 0 }
            for i = 1, spec.reachX do
                table.insert(hOffs, i)
                table.insert(hOffs, -i)
            end
            for _, hOff in ipairs(hOffs) do
                local colX = centerCol + hOff
                if colX >= 0 and colX <= W - 1 then
                    for _, dy in ipairs(spec.offsets) do
                        local ty = pY + dy
                        if ty >= 0 and ty <= H - 1 then
                            local inReach
                            if spec.box then
                                inReach = (dy >= -spec.up and dy <= spec.down)
                            else
                                local dist = math.sqrt((colX + 0.5 - px)^2 + (ty + 0.5 - py)^2)
                                inReach = dist <= 2.85
                            end
                            if inReach then
                                local k = ty * W + colX
                                if not deadTrees[k] and (skipUntil[k] or 0) <= now and isTreeRipeAt(colX, ty) then
                                    table.insert(list, {x = colX, y = ty, k = k})
                                end
                            end
                        end
                    end
                end
            end
            return list
        end

        -- masih ada pohon matang di SEMUA baris jangkauan (seluruh lebar world)?
        local function bandHasRipe(py: number): boolean
            local spec = getPatternSpec()
            local pY = math.floor(py)
            local seen = {}
            for _, dy in ipairs(spec.offsets) do
                if dy >= -spec.up and dy <= spec.down and not seen[dy] then
                    seen[dy] = true
                    local ty = pY + dy
                    if ty >= 0 and ty <= H - 1 then
                        for x = 0, W - 1 do
                            if not deadTrees[ty * W + x] and isTreeRipeAt(x, ty) then
                                return true
                            end
                        end
                    end
                end
            end
            return false
        end

        -- maju 1 tile pelan-pelan (tahan tombol sampai pindah tile), lalu jeda
        local function autoWalkStep(dir: number): boolean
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
            task.wait((Config.MoveSpeed or 0.16) + 0.10)
            local ex = getPlayerPos()
            return math.floor(ex) ~= startCol
        end

        local function setSweepDir(d: number)
            Config.SweepDir = d
            dirBtn.Text = string.format("Arah Jalan: %s", Config.SweepDir == 1 and "➡ Kanan" or "⬅ Kiri")
        end

        local function reverseDir(why: string)
            if os.clock() - lastReverse < 0.5 then return end
            lastReverse = os.clock()
            blockedCount = 0
            setSweepDir(-Config.SweepDir)
            print("[AutoHarvest] " .. why .. " -> berbalik arah.")
            task.wait(0.3)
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

        -- kolom c bisa dipakai naik: ada pijakan di baris tujuan & jalur ke atas kosong/platform
        local function climbColumnOk(c: number, curRow: number, targetRow: number): boolean
            if c < 1 or c > 98 then return false end
            local below = World.fg[targetRow + 1] and World.fg[targetRow + 1][c] or 0
            if below == 0 then return false end
            for y = targetRow, curRow - 1 do
                if not isPassable(c, y) then return false end
            end
            return true
        end

        local function rowHasTreeTile(y: number): boolean
            if y < 0 or y > H - 1 then return false end
            local row = World.fg[y]
            if not row then return false end
            for x = 0, W - 1 do
                if isTree(row[x] or 0) then return true end
            end
            return false
        end

        -- 🦘 Lompat ke baris pohon matang terdekat di atas jangkauan. return ok, alasan
        local function climbToRowAbove(): (boolean, string)
            local px, py = getPlayerPos()
            local curRow = math.floor(py)
            local spec = getPatternSpec()

            -- 1) baris matang terdekat di atas baris-baris jangkauan
            local nextRow = nil
            for y = curRow - spec.up - 1, 0, -1 do
                for x = 0, W - 1 do
                    if not deadTrees[y * W + x] and isTreeRipeAt(x, y) then
                        nextRow = y
                        break
                    end
                end
                if nextRow then break end
            end
            if not nextRow then return false, "none" end

            -- 2) baris berdiri: naik setinggi mungkin tapi nextRow tetap dalam jangkauan bawah
            local standRow = nextRow
            for k = math.max(spec.down - 1, 0), 1, -1 do
                local y = nextRow - k
                if y >= 1 and rowHasTreeTile(y) then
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
                toggleBtn.Text = "▶ MULAI AUTO WALK"
                toggleBtn.BackgroundColor3 = Color3.fromRGB(52, 120, 246)
                selectedLabel.Text = "🚨 STAFF MASUK: " .. (sNameNow or "Staff") .. "! STOP!"
                print("[AutoHarvest Shield] Staff terdeteksi (" .. tostring(sNameNow) .. ")! Berhenti seketika.")
                break
            end

            local px, py = getPlayerPos()
            local targets = ripeInReach(px, py)

            if #targets > 0 then
                -- 1) masih ada yang belum diharvest di jangkauan -> diam & panen
                selectedLabel.Text = string.format("🌳 Panen %d pohon di jangkauan...", #targets)
                blockedCount = 0
                for _, t in ipairs(targets) do
                    if not Config.Running then break end
                    harvestTile(t.x, t.y)
                    if isTreeRipeAt(t.x, t.y) then
                        failCount[t.k] = (failCount[t.k] or 0) + 1
                        if failCount[t.k] >= 3 then
                            skipUntil[t.k] = os.clock() + 8
                            failCount[t.k] = nil
                            skipStrikes[t.k] = (skipStrikes[t.k] or 0) + 1
                            if skipStrikes[t.k] >= 2 then
                                deadTrees[t.k] = true
                                print(string.format("[AutoHarvest] Pohon (%d,%d) terus gagal, diabaikan.", t.x, t.y))
                            else
                                print(string.format("[AutoHarvest] Pohon (%d,%d) gagal dipanen 3x, dilewati 8 detik.", t.x, t.y))
                            end
                        end
                    else
                        failCount[t.k] = nil
                    end
                end
            elseif ripeWorld == 0 then
                -- tidak ada pohon matang di seluruh world -> jangan jalan percuma
                selectedLabel.Text = "✅ Semua pohon sudah diharvest. Menunggu ada yang matang..."
                task.wait(0.5)
            else
                -- 2) jangkauan bersih. Semua baris sudah habis? -> lompat naik + balik arah
                local climbed = false
                if Config.AutoClimb and os.clock() >= noClimbUntil and os.clock() - lastBandCheck >= 1.0 then
                    lastBandCheck = os.clock()
                    if not bandHasRipe(py) then
                        selectedLabel.Text = "🦘 Semua baris bersih, lompat ke atas..."
                        local ok, why = climbToRowAbove()
                        if ok then
                            climbed = true
                            blockedCount = 0
                            setSweepDir(-Config.SweepDir) -- arah berlawanan di baris baru
                            print("[AutoHarvest] Naik ke baris atas. Arah jalan sekarang: " .. (Config.SweepDir == 1 and "kanan" or "kiri"))
                        else
                            noClimbUntil = os.clock() + 5
                            if why == "none" then
                                print("[AutoHarvest] Tidak ada baris matang di atas, lanjut jalan biasa.")
                            else
                                print("[AutoHarvest] Gagal naik (" .. why .. "), lanjut jalan biasa.")
                            end
                        end
                    end
                end

                -- 3) jalan pelan sesuai arah sampai ketemu pohon matang
                if not climbed then
                    local dir = (Config.SweepDir == 1) and 1 or -1
                    local walkY = math.floor(py)
                    local curCol = math.floor(px)
                    local nextCol = curCol + dir
                    selectedLabel.Text = string.format("🚶 Jalan %s, cari pohon matang...", dir == 1 and "kanan" or "kiri")

                    if nextCol < 1 or nextCol > 98 then
                        reverseDir("Ujung world tercapai")
                    elseif isSolid(nextCol, walkY) then
                        local canJump = not isSolid(nextCol, walkY - 1) and not isSolid(curCol, walkY - 1)
                        if canJump and blockedCount < 2 then
                            blockedCount += 1
                            sendKeySafe(Enum.KeyCode.W, true)
                            task.wait(0.06)
                            sendKeySafe(Enum.KeyCode.W, false)
                            autoWalkStep(dir)
                        else
                            reverseDir("Terhalang blok di X=" .. nextCol)
                        end
                    else
                        if autoWalkStep(dir) then
                            blockedCount = 0
                        else
                            blockedCount += 1
                            if blockedCount >= 3 then
                                reverseDir("Tidak bisa maju")
                            end
                        end
                    end
                end
            end

            -- Update status display
            if os.clock() - lastCountTime >= 1.5 then
                lastCountTime = os.clock()
                ripeWorld = getRipeTreeCount(Config.SelectedTreeId)
                countLabel.Text = string.format("🌳 Pohon Matang di World: %d | Panen: %d", ripeWorld, Config.TotalHarvested)
                miniStatus.Text = string.format("[🚶 WALK | Matang: %d | Panen: %d]", ripeWorld, Config.TotalHarvested)
            end
            dropCountLabel.Text = string.format("🎒 Total Panen: %d Pohon", Config.TotalHarvested)

            task.wait(0.03)
        end
        stopMovement()
    end)
end

local function updateHarvestButtonUI()
    if Config.Running then
        toggleBtn.Text = "🚶 AUTO WALK (Klik: STOP)"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
        miniToggleBtn.Text = "🚶 WALK"
        miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
        miniStatus.Text = "[🚶 WALK]"
        selectedLabel.TextColor3 = Color3.fromRGB(110, 240, 160)
        selectedLabel.Text = "🎯 Auto Walk (Jalan Pelan + Panen + Lompat Naik)"
    else
        toggleBtn.Text = "▶ MULAI AUTO WALK"
        toggleBtn.BackgroundColor3 = Color3.fromRGB(52, 120, 246)
        miniToggleBtn.Text = "▶ ON"
        miniToggleBtn.BackgroundColor3 = Color3.fromRGB(52, 120, 246)
        miniStatus.Text = "[⏹ STOP]"
        selectedLabel.TextColor3 = Color3.fromRGB(200, 205, 220)
        selectedLabel.Text = "🎯 Status: Dihentikan"
    end
end

local function toggleRunning()
    if Config.Running then
        Config.Running = false
        if harvestThread then
            task.cancel(harvestThread)
            harvestThread = nil
        end
        sendKeySafe(Enum.KeyCode.A, false)
        sendKeySafe(Enum.KeyCode.D, false)
        sendKeySafe(Enum.KeyCode.W, false)
        updateHarvestButtonUI()
    else
        Config.Running = true
        Config.Mode = "AUTO_WALK"
        updateHarvestButtonUI()
        startWorker()
    end
end

toggleBtn.MouseButton1Click:Connect(toggleRunning)
miniToggleBtn.MouseButton1Click:Connect(toggleRunning)

-- Auto scan world saat script selesai dimuat
task.spawn(function()
    task.wait(0.5)
    pcall(scanCurrentWorld)
end)

getgenv().AutoHarvest.Toggle = toggleRunning
getgenv().AutoHarvest.Start = function()
    if not Config.Running then toggleRunning() end
end
getgenv().AutoHarvest.Stop = function()
    if Config.Running then toggleRunning() end
end
getgenv().AutoHarvest.CyclePattern = cyclePattern
getgenv().AutoHarvest.SetPattern = setPatternById
getgenv().AutoHarvest.ToggleClimb = toggleClimb

closeBtn.MouseButton1Click:Connect(function()
    Config.Running = false
    if harvestThread then task.cancel(harvestThread) end
    if modFlyConn then modFlyConn:Disconnect() end
    screenGui:Destroy()
end)

getgenv().AutoHarvest_Cleanup = function()
    Config.Running = false
    if harvestThread then task.cancel(harvestThread) end
    for _, conn in ipairs(harvestConnections) do
        pcall(function() conn:Disconnect() end)
    end
    harvestConnections = {}
    if screenGui then screenGui:Destroy() end
end

print("[AutoHarvest V3.0] Berhasil dimuat! Auto Walk + Lompat Naik + Pola 5 Row (Ring 11x11).")

task.spawn(function()
    task.wait(0.4)
    scanCurrentWorld()
end)
