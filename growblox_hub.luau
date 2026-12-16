-- =========================================================================
-- ◆ GROWBLOX HUB  -  Put & Break  •  Auto Plant  •  Auto Harvest  (1 script)
-- Game: Growblox (Place ID: 112863874972771)
--
--  • Menu tab di sisi kiri: pilih PnB / Plant / Harvest.
--  • Modul dimuat MALAS (lazy): engine & scan berat baru jalan saat tab dibuka,
--    jadi pembukaan hub ringan dan tab yang tidak dipakai tidak membebani game.
--  • Hanya 1 modul yang boleh jalan: menekan START di modul lain otomatis
--    menghentikan modul yang sedang aktif (mencegah karakter ditarik 2 bot).
--  • RightShift = tampil / sembunyikan hub.
-- =========================================================================

if not game:IsLoaded() then game.Loaded:Wait() end
-- Penjaga LUNAK: kalau PlaceId berubah (update game / pindah place) script tetap jalan,
-- hanya memberi peringatan. Tambahkan PlaceId baru ke daftar ini kalau mau peringatannya hilang.
local KNOWN_PLACE_IDS = {[112863874972771] = true, [113448687145837] = true}
local KNOWN_GAME_IDS = {[10773501077] = true} -- GameId (universe) Growblox: tetap valid walau PlaceId berganti
if not KNOWN_PLACE_IDS[game.PlaceId] and not KNOWN_GAME_IDS[game.GameId] then
    warn(string.format("[GrowbloxHub] PlaceId %s (GameId %s) belum dikenal, script tetap dijalankan. Pastikan kamu di game Growblox.", tostring(game.PlaceId), tostring(game.GameId)))
end

local genv = getgenv() :: any
if genv.GrowbloxHub_Cleanup then pcall(genv.GrowbloxHub_Cleanup) end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local lp = Players.LocalPlayer or Players:GetPlayers()[1]

-- 🎨 Palet biru gelap
local C = {
    bg = Color3.fromRGB(8, 13, 27),
    side = Color3.fromRGB(11, 18, 37),
    panel = Color3.fromRGB(13, 22, 44),
    card = Color3.fromRGB(18, 30, 58),
    btn = Color3.fromRGB(27, 44, 82),
    btnHover = Color3.fromRGB(38, 62, 112),
    line = Color3.fromRGB(34, 54, 96),
    text = Color3.fromRGB(226, 234, 248),
    sub = Color3.fromRGB(138, 154, 186),
    accent = Color3.fromRGB(59, 130, 246),
    green = Color3.fromRGB(34, 197, 94),
    red = Color3.fromRGB(239, 68, 68),
    white = Color3.fromRGB(255, 255, 255),
}

local Hub: any = { modules = {}, order = {}, conns = {} }
genv.GrowbloxHub = Hub
Hub.toast = function(_text: string) end

local function mk(cls: string, parent: Instance?, props: any?, radius: number?): any
    local o: any = Instance.new(cls)
    if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
    if cls == "TextLabel" or cls == "TextButton" or cls == "TextBox" then
        o.Font = Enum.Font.GothamMedium
        o.TextSize = 12
        o.TextColor3 = C.text
        if cls == "TextLabel" then o.BackgroundTransparency = 1 end
    end
    if cls == "TextButton" then o.AutoButtonColor = false end
    for k, v in pairs(props or {}) do o[k] = v end
    if radius then
        local cr = Instance.new("UICorner")
        cr.CornerRadius = UDim.new(0, radius)
        cr.Parent = o
    end
    if parent then o.Parent = parent end
    return o
end

local function stroke(o: any, col: Color3?, th: number?, tr: number?): any
    local s = Instance.new("UIStroke")
    s.Color = col or C.line
    s.Thickness = th or 1
    s.Transparency = tr or 0
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = o
    return s
end

-- 🎨 Recolor modul lama (Plant / Harvest) ke tema biru gelap
local TIERS = {
    {0.10, Color3.fromRGB(9, 14, 28)},
    {0.14, Color3.fromRGB(12, 20, 40)},
    {0.19, Color3.fromRGB(16, 27, 52)},
    {0.23, Color3.fromRGB(22, 36, 68)},
    {0.28, Color3.fromRGB(28, 45, 84)},
    {0.45, Color3.fromRGB(36, 58, 104)},
}
local function mapBg(c: Color3): Color3
    local _, s, v = c:ToHSV()
    if s > 0.32 or v > 0.45 then return c end
    for _, t in ipairs(TIERS) do
        if v < t[1] then return t[2] end
    end
    return TIERS[#TIERS][2]
end
local function mapText(c: Color3): Color3
    local _, s, v = c:ToHSV()
    if s > 0.30 then return c end
    if v > 0.82 then return C.text end
    if v > 0.45 then return C.sub end
    return c
end
local function themeObj(o: Instance)
    pcall(function()
        if not o:IsA("GuiObject") then return end
        local g: any = o
        if g.BackgroundTransparency < 1 then g.BackgroundColor3 = mapBg(g.BackgroundColor3) end
        if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
            g.TextColor3 = mapText(g.TextColor3)
        end
        if o:IsA("TextBox") then g.PlaceholderColor3 = C.sub end
        if o:IsA("ScrollingFrame") then g.ScrollBarImageColor3 = C.accent end
        if (o:IsA("TextButton") or o:IsA("TextBox")) and g.BackgroundTransparency < 1
            and not o:FindFirstChildOfClass("UIStroke") then
            stroke(o, C.line, 1, 0.1)
        end
    end)
end
function Hub.theme(root: Instance)
    for _, d in ipairs(root:GetDescendants()) do themeObj(d) end
    table.insert(Hub.conns, root.DescendantAdded:Connect(function(d)
        task.defer(themeObj, d) -- tunggu properti selesai di-set oleh modul
    end))
end

-- 🧩 Registrasi modul
function Hub.define(id: string, def: any)
    def.id = id
    Hub.modules[id] = def
    table.insert(Hub.order, id)
end

function Hub.registerModule(id: string, api: any)
    if Hub.modules[id] then Hub.modules[id].api = api end
end

-- Dipanggil modul saat START: hentikan modul lain yang sedang jalan
function Hub.beforeStart(id: string)
    for _, oid in ipairs(Hub.order) do
        local m = Hub.modules[oid]
        if oid ~= id and m.api and m.api.isRunning and m.api.stop then
            local okR, running = pcall(m.api.isRunning)
            if okR and running then
                pcall(m.api.stop)
                Hub.toast("⏹ " .. m.label .. " dihentikan (" .. (Hub.modules[id] and Hub.modules[id].label or id) .. " dimulai)")
            end
        end
    end
end

function Hub.stopAll(quiet: boolean?)
    local n = 0
    for _, oid in ipairs(Hub.order) do
        local m = Hub.modules[oid]
        if m.api and m.api.isRunning and m.api.stop then
            local okR, running = pcall(m.api.isRunning)
            if okR and running then
                pcall(m.api.stop)
                n += 1
            end
        end
    end
    if not quiet then
        Hub.toast(n > 0 and ("⏹ " .. n .. " modul dihentikan") or "Tidak ada modul yang berjalan")
    end
end

-- =========================================================================
-- 🧩 MODUL (diinisialisasi saat tab pertama kali dibuka)
-- =========================================================================


-- =========================================================================
-- 💾 CONFIG: simpan / muat / auto-load (inti penyimpanan, tab UI ada di modul "Config")
--   File:  GrowbloxHub/configs/<nama>.json   |   GrowbloxHub/autoload.txt
--   Tiap modul mendaftarkan Hub.registerConfig(id, ambil, terapkan).
--   Tanpa writefile/readfile: config hanya disimpan di memori selama sesi.
-- =========================================================================
local HttpService = game:GetService("HttpService")
Hub.cfg = {}
Hub.cfg.options = {autoStart = false}
local CFG_ROOT, CFG_DIR = "GrowbloxHub", "GrowbloxHub/configs"
local AUTO_FILE, INDEX_FILE = "GrowbloxHub/autoload.txt", "GrowbloxHub/index.json"
local hasFS = type(writefile) == "function" and type(readfile) == "function"
    and type(isfile) == "function" and type(makefolder) == "function" and type(isfolder) == "function"
local mem: any = genv.GrowbloxHub_Mem or {configs = {}, autoload = nil}
genv.GrowbloxHub_Mem = mem
Hub.cfg.hasFS = hasFS

function Hub.registerConfig(id: string, getFn: any, applyFn: any)
    if Hub.modules[id] then Hub.modules[id].cfg = {get = getFn, apply = applyFn} end
end

local function ensureDirs()
    if not hasFS then return end
    pcall(function()
        if not isfolder(CFG_ROOT) then makefolder(CFG_ROOT) end
        if not isfolder(CFG_DIR) then makefolder(CFG_DIR) end
    end)
end

function Hub.cfg.sanitize(name: any): string?
    if type(name) ~= "string" then return nil end
    local s = string.gsub(name, "[^%w%-%_%. ]", "")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    s = string.gsub(s, "%s+", "_")
    if #s == 0 then return nil end
    return string.sub(s, 1, 40)
end

local function readIndex(): {string}
    local names: {string} = {}
    if hasFS and isfile(INDEX_FILE) then
        local ok, arr = pcall(function() return HttpService:JSONDecode(readfile(INDEX_FILE)) end)
        if ok and type(arr) == "table" then
            for _, n in ipairs(arr) do
                if type(n) == "string" then table.insert(names, n) end
            end
        end
    end
    return names
end
local function writeIndex(names: {string})
    if not hasFS then return end
    pcall(function() writefile(INDEX_FILE, HttpService:JSONEncode(names)) end)
end

function Hub.cfg.list(): {string}
    local names: {string} = {}
    if hasFS then
        local seen: {[string]: boolean} = {}
        if type(listfiles) == "function" then
            local ok, files = pcall(listfiles, CFG_DIR)
            if ok and type(files) == "table" then
                for _, f in ipairs(files) do
                    local n = string.match(tostring(f), "([^/\\]+)%.json$")
                    if n and not seen[n] then
                        seen[n] = true
                        table.insert(names, n)
                    end
                end
            end
        end
        if #names == 0 then
            for _, n in ipairs(readIndex()) do
                if isfile(CFG_DIR .. "/" .. n .. ".json") and not seen[n] then
                    seen[n] = true
                    table.insert(names, n)
                end
            end
        end
    else
        for n in pairs(mem.configs) do table.insert(names, n) end
    end
    table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
    return names
end

function Hub.cfg.exists(name: string): boolean
    if hasFS then return isfile(CFG_DIR .. "/" .. name .. ".json") end
    return mem.configs[name] ~= nil
end

function Hub.cfg.load(name: string): any
    if hasFS then
        local path = CFG_DIR .. "/" .. name .. ".json"
        if not isfile(path) then return nil end
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
        return (ok and type(data) == "table") and data or nil
    end
    return mem.configs[name]
end

function Hub.cfg.write(name: string, data: any): (boolean, string?)
    if hasFS then
        ensureDirs()
        local okE, json = pcall(function() return HttpService:JSONEncode(data) end)
        if not okE then return false, "gagal encode JSON" end
        local okW, err = pcall(writefile, CFG_DIR .. "/" .. name .. ".json", json)
        if not okW then return false, tostring(err) end
        local idx = readIndex()
        local found = false
        for _, n in ipairs(idx) do if n == name then found = true end end
        if not found then
            table.insert(idx, name)
            writeIndex(idx)
        end
        return true
    end
    mem.configs[name] = data
    return true
end

function Hub.cfg.delete(name: string): boolean
    if Hub.cfg.getAutoload() == name then Hub.cfg.setAutoload(nil) end
    if hasFS then
        local path = CFG_DIR .. "/" .. name .. ".json"
        if type(delfile) == "function" and isfile(path) then pcall(delfile, path) end
        local idx = readIndex()
        for i = #idx, 1, -1 do
            if idx[i] == name then table.remove(idx, i) end
        end
        writeIndex(idx)
        return not isfile(path)
    end
    mem.configs[name] = nil
    return true
end

function Hub.cfg.getAutoload(): string?
    local name: string? = nil
    if hasFS then
        if isfile(AUTO_FILE) then
            local ok, txt = pcall(readfile, AUTO_FILE)
            if ok and type(txt) == "string" then
                local s = string.gsub(txt, "%s+", "")
                if #s > 0 then name = s end
            end
        end
    else
        name = mem.autoload
    end
    if name and Hub.cfg.exists(name) then return name end
    return nil
end

function Hub.cfg.setAutoload(name: string?)
    if hasFS then
        ensureDirs()
        pcall(writefile, AUTO_FILE, name or "")
    else
        mem.autoload = name
    end
end

-- kumpulkan pengaturan dari modul yang sudah dibuka (bagian modul lain di config lama dipertahankan)
function Hub.cfg.collect(existing: any?): (any, {string})
    local data: any = existing or {}
    data.version = 1
    data.savedAt = os.time()
    if type(data.modules) ~= "table" then data.modules = {} end
    data.options = {autoStart = Hub.cfg.options.autoStart == true}
    local saved: {string} = {}
    for _, id in ipairs(Hub.order) do
        local m = Hub.modules[id]
        if m.loaded and m.cfg and m.cfg.get then
            local ok, sec = pcall(m.cfg.get)
            if ok and type(sec) == "table" then
                data.modules[id] = sec
                table.insert(saved, m.short or m.label)
            end
        end
    end
    return data, saved
end

-- terapkan config: modul yang belum dibuka dimuat dulu, lalu pengaturannya diisi
function Hub.cfg.applyData(data: any): (boolean, string)
    if type(data) ~= "table" or type(data.modules) ~= "table" then
        return false, "format config tidak valid"
    end
    if type(data.options) == "table" then
        Hub.cfg.options.autoStart = data.options.autoStart == true
        if Hub.cfg.refreshOptions then pcall(Hub.cfg.refreshOptions) end
    end
    Hub.stopAll(true) -- hentikan bot yang jalan supaya perubahan aman
    local names: {string} = {}
    for _, id in ipairs(Hub.order) do
        local sec = data.modules[id]
        local m = Hub.modules[id]
        if sec ~= nil and m and m.cfg and m.cfg.apply then
            if Hub.ensureLoaded(id, 60) then
                local ok, err = pcall(m.cfg.apply, sec)
                if ok then
                    table.insert(names, m.short or m.label)
                else
                    warn("[GrowbloxHub] Config " .. id .. " gagal diterapkan: " .. tostring(err))
                end
            else
                warn("[GrowbloxHub] Modul " .. id .. " gagal dimuat, config dilewati.")
            end
        end
    end
    if #names == 0 then return false, "tidak ada bagian config yang bisa diterapkan" end
    return true, table.concat(names, ", ")
end

-- opsi: mulai PnB otomatis setelah masuk world (hanya dipicu oleh auto-load, bukan tombol Muat manual)
Hub.cfg.autoStartWaiting = false
function Hub.cfg.maybeAutoStart()
    if Hub.cfg.options.autoStart ~= true or Hub.cfg.autoStartWaiting then return end
    local m = Hub.modules.PnB
    local api = m and m.loaded and m.api
    if not (api and api.start and api.isInWorld and api.isRunning) then return end
    Hub.cfg.autoStartWaiting = true
    task.spawn(function()
        local t0 = os.clock()
        local ready = false
        while os.clock() - t0 < 180 do
            local okI, inW = pcall(api.isInWorld)
            local okB, busy = pcall(api.isBusy or function() return false end)
            if okI and inW == true and not (okB and busy == true) then
                ready = true
                break
            end
            task.wait(1)
        end
        if ready then
            task.wait(3) -- tunggu jalan ke Pos Berdiri / data world stabil
            local okR, running = pcall(api.isRunning)
            local okI2, inW2 = pcall(api.isInWorld)
            if okR and running ~= true and okI2 and inW2 == true then
                pcall(api.start)
                Hub.toast("▶ Auto-start PnB")
            end
        end
        Hub.cfg.autoStartWaiting = false
    end)
end

-- autoload: dijalankan saat hub mulai DAN setiap kali pemain masuk ke world
Hub.cfg.autoloadPending = false
Hub.cfg.busy = false
Hub.cfg.scheduled = false
function Hub.cfg.autoloadNow()
    if Hub.cfg.busy then return end
    local name = Hub.cfg.getAutoload()
    if not name then
        Hub.cfg.autoloadPending = false
        return
    end
    local data = Hub.cfg.load(name)
    if not data then
        Hub.toast("⚠ Auto-load: config '" .. name .. "' tidak terbaca")
        Hub.cfg.autoloadPending = false
        return
    end
    Hub.cfg.busy = true
    local ok, msg = Hub.cfg.applyData(data)
    Hub.cfg.busy = false
    if ok then Hub.cfg.autoloadPending = false end
    Hub.toast(ok and ("✅ Auto-load '" .. name .. "' (" .. msg .. ")") or ("⚠ Auto-load gagal: " .. msg))
    if ok then Hub.cfg.maybeAutoStart() end
end

-- pantau status masuk-world (ringan: cek tiap 2 detik lewat PnB.isInWorld, hanya baca GUI)
-- Auto-load dijalankan ulang tiap kali pemain MASUK world (dari menu / pindah world),
-- karena hub tetap hidup saat pindah world dan posisi config berlaku per world.
function Hub.cfg.startWatcher(guiRoot: Instance)
    task.spawn(function()
        local wasIn: boolean? = nil
        local lastWorld: string? = nil
        while guiRoot.Parent do
            task.wait(2)
            local m = Hub.modules.PnB
            local api = m and m.loaded and m.api
            if api and api.isInWorld then
                local okI, r = pcall(api.isInWorld)
                local inW = okI and r == true
                local wName: string? = nil
                if inW and api.worldName then
                    local okN, n = pcall(api.worldName)
                    if okN and type(n) == "string" and #n > 0 then wName = n end
                end
                local entered = false
                if wasIn ~= nil and inW and (not wasIn or (wName ~= nil and lastWorld ~= nil and wName ~= lastWorld)) then
                    entered = true
                end
                wasIn = inW
                lastWorld = inW and wName or nil
                if inW and (entered or Hub.cfg.autoloadPending) and Hub.cfg.getAutoload()
                    and not Hub.cfg.busy and not Hub.cfg.scheduled then
                    Hub.cfg.scheduled = true
                    task.spawn(function()
                        task.wait(2.5) -- beri waktu data world selesai dimuat
                        local okC, stillIn = pcall(api.isInWorld)
                        if okC and stillIn == true then
                            pcall(Hub.cfg.autoloadNow)
                        end
                        Hub.cfg.scheduled = false
                    end)
                end
            end
        end
    end)
end
Hub.define("PnB", {order = 1, icon = "🧱", label = "Put & Break", sub = "PnB + Auto Claim", short = "PnB", theme = false, init = function(Hub, page)
-- =========================================================================
-- 🧱 PUT & BREAK (PnB) & AUTO CLAIM SCRIPT (PRO V7.1 - CLEAN & PURE ENGINE)
-- Game: Growblox (Place ID: 112863874972771)
-- Fitur: Auto Put & Break (1-Tile & 2-Far), 100% Native Drop Collection (Zero-Teleport / Zero-Jitter),
--        Auto Drop Seed Presisi Floating Item, Auto Restock Balok & Return to Stand Pos,
--        Filter Suara Alami (Bungkam Suara Besi/Bedrock & Play Suara Put Balok), Anti-Staff Guard
-- =========================================================================

-- 🛡️ AutoExec Safety Guard: Tunggu game siap & pastikan berada di game Growblox
if not game:IsLoaded() then
    game.Loaded:Wait()
end

local set_id = (setthreadidentity or setidentity or function(_) end) :: any
local function elevate()
    pcall(set_id, 7)
end
elevate()

local genv = getgenv() :: any
if genv.PnB_Cleanup then
    pcall(genv.PnB_Cleanup)
elseif shared.PnB_Cleanup then
    pcall(shared.PnB_Cleanup)
end

-- 🧹 Bersihkan GUI lama yang mungkin masih menempel di CoreGui / PlayerGui
pcall(function()
    local CoreGui = game:GetService("CoreGui")
    local lp = game:GetService("Players").LocalPlayer or game:GetService("Players"):GetPlayers()[1]
    local pGui = lp and lp:FindFirstChild("PlayerGui")
    for _, parent in ipairs({CoreGui, pGui, gethui and gethui()}) do
        if parent then
            for _, ch in ipairs(parent:GetChildren()) do
                if ch:IsA("ScreenGui") and (ch.Name == "PnB_CleanGui" or ch.Name == "PnB_Gui" or ch.Name == "PutAndBreakGui" or string.find(ch.Name, "PnB") or string.find(ch.Name, "PutBreak")) then
                    pcall(function() ch:Destroy() end)
                end
            end
        end
    end
end)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local VirtualUser = game:GetService("VirtualUser")
local VirtualInputManager = game:GetService("VirtualInputManager")

local function sendKeySafe(key: Enum.KeyCode, isDown: boolean)
    elevate()
    pcall(function()
        VirtualInputManager:SendKeyEvent(isDown, key, false, game)
    end)
end
local lp = Players.LocalPlayer or Players:GetPlayers()[1]

local r = require :: any
local getconns = (getconnections :: any)

-- 🛡️ Bulletproof Safe Upvalue Readers (Kebal terhadap C-closure & missing islclosure)
local function safeGetUpvalue(fn: any, index: number): any
    if typeof(fn) ~= "function" then return nil end
    if islclosure and not islclosure(fn) then return nil end
    local ok, val = pcall(debug.getupvalue, fn, index)
    if ok then return val end
    return nil
end

local function safeGetUpvalues(fn: any): {[any]: any}
    if typeof(fn) ~= "function" then return {} end
    if islclosure and not islclosure(fn) then return {} end
    local ok, val = pcall(debug.getupvalues, fn)
    if ok and type(val) == "table" then return val end
    return {}
end

-- Forward declarations to satisfy Luau static analysis
local state: any = nil
local dropsTable: any = nil
local hitFn: any = nil
local setTileFn: any = nil
local rehookWorldPointers: any = nil
local rejoinStatusLabel: any = nil
local updateStatusLabel: any = nil
local updatePickButton: any = nil
local isScanningDrops: boolean = false
local lastScanTime: number = 0

-- =========================================================================
-- 🛡️ BULLETPROOF ANTI-AFK & AUTO-RECONNECT ENGINE (100% UNBEATABLE)
-- =========================================================================
-- 1. Nonaktifkan SEMUA koneksi internal Roblox pada signal Idled (Mencegah Error 268/288 20 menit)
local function disableRobloxIdledConnections()
    pcall(function()
        local player = lp or Players.LocalPlayer or Players:GetPlayers()[1]
        if player and player.Idled then
            for _, conn in ipairs(getconns(player.Idled)) do
                if conn.Disable then
                    conn:Disable()
                elseif conn.Disconnect then
                    conn:Disconnect()
                end
            end
        end
    end)
end
disableRobloxIdledConnections()

-- Tangani jika engine Roblox mencoba menambahkan listener Idled baru
pcall(function()
    local player = lp or Players.LocalPlayer or Players:GetPlayers()[1]
    if player and player.Idled then
        player.Idled:Connect(function()
            elevate()
            disableRobloxIdledConnections()
            pcall(function()
                VirtualUser:CaptureController()
                local cam = workspace.CurrentCamera
                local cf = cam and cam.CFrame or CFrame.new()
                VirtualUser:Button2Down(Vector2.new(0, 0), cf)
                task.wait(0.04)
                VirtualUser:Button2Up(Vector2.new(0, 0), cf)
            end)
        end)
    end
end)

-- 2. Heartbeat Anti-AFK Aktif: Simulasi hardware input asli setiap 20 detik (Reset internal Roblox timer)
if not genv.PnB_AntiAFK_Active then
    genv.PnB_AntiAFK_Active = true
    task.spawn(function()
        while true do
            task.wait(20)
            elevate()
            disableRobloxIdledConnections()
            pcall(function()
                VirtualUser:CaptureController()
                local cam = workspace.CurrentCamera
                local cf = cam and cam.CFrame or CFrame.new()
                VirtualUser:Button2Down(Vector2.new(0, 0), cf)
                task.wait(0.04)
                VirtualUser:Button2Up(Vector2.new(0, 0), cf)
            end)
        end
    end)
end

-- 3. Auto-Reconnect saat Roblox Error Dialog muncul: DINONAKTIFKAN (Disabled)
local function setupAutoReconnectPrompt()
    -- Dinonaktifkan sesuai permintaan user agar tidak mengganggu reconnect manual
end
pcall(setupAutoReconnectPrompt)

-- 4. Micro-Movement Server Keep-Alive (Mencegah kick inactivity dari server world Growblox)
if not genv.PnB_WorldKeepAlive then
    genv.PnB_WorldKeepAlive = true
    task.spawn(function()
        while true do
            task.wait(35)
            elevate()
            -- Lakukan micro-twitch saat bot idle di world (tidak sedang autoPnB, tidak sedang relokasi drop seed atau rejoining)
            local curState = genv.PnB_State
            if curState and not curState.autoPnB and not curState.isRelocating and not curState.isRejoining then
                pcall(function()
                    sendKeySafe(Enum.KeyCode.D, true)
                    task.wait(0.02)
                    sendKeySafe(Enum.KeyCode.D, false)
                    task.wait(0.01)
                    sendKeySafe(Enum.KeyCode.A, true)
                    task.wait(0.02)
                    sendKeySafe(Enum.KeyCode.A, false)
                end)
            end
        end
    end)
end

-- =========================================================================
-- 🛡️ BULLETPROOF BYTENET GUARDIAN & AUTO-HEALER (V2 - GC & MODULE LEVEL)
-- =========================================================================
-- Mencegah & menyembuhkan error "ByteNet.process.client:71: attempt to index nil with 'cursor'"
-- Penyebab: Jika serializer paket error saat sendReliable/sendUnreliable, upvalue u33/u35 tertinggal nil.
-- Solusi:
--   1. Cari instance tabel ByteNet.process.client di memory via getgc(true).
--   2. Pulihkan upvalue u33 (reliable) & u35 (unreliable) ke valid writer table {cursor=0, size=256, references={}, buff=...}.
--   3. Karena Luau berbagi upvalue cell antar closure dalam modul yang sama, memulihkan u33 pada sendReliable
--      SECARA OTOMATIS & INSTAN memulihkan u33 pada RunService.Heartbeat (baris 71), menghentikan error seketika!
--   4. Pasang wrapper proteksi pcall pada sendReliable & sendUnreliable agar jika terjadi error serializer di masa depan,
--      u33/u35 langsung dipulihkan seketika sebelum frame Heartbeat berikutnya dieksekusi.
--   5. Pindai koneksi RunService.Heartbeat & closure getgc(false) sebagai fallback lapis kedua & ketiga.
local function createDefaultWriter()
    return {cursor = 0, size = 256, references = {}, buff = buffer.create(256)}
end

local function healByteNetFull(): boolean
    local healed = false

    -- 🌟 LAPIS 1: Direct Module Table Discovery & Protection via getgc(true)
    if getgc then
        pcall(function()
            local gcs = getgc(true)
            if type(gcs) == "table" then
                for _, t in ipairs(gcs) do
                    if type(t) == "table" and type(rawget(t, "sendReliable")) == "function" and type(rawget(t, "sendUnreliable")) == "function" and type(rawget(t, "start")) == "function" then
                        local sr = rawget(t, "sendReliable")
                        local su = rawget(t, "sendUnreliable")

                        -- Cek & Pulihkan Upvalue 1 pada sendReliable (u33)
                        local ok1, u1 = pcall(debug.getupvalue, sr, 1)
                        if ok1 and (u1 == nil or type(u1) ~= "table" or rawget(u1, "cursor") == nil) then
                            pcall(debug.setupvalue, sr, 1, createDefaultWriter())
                            healed = true
                        end

                        -- Cek & Pulihkan Upvalue 1 pada sendUnreliable (u35)
                        local ok2, u2 = pcall(debug.getupvalue, su, 1)
                        if ok2 and (u2 == nil or type(u2) ~= "table" or rawget(u2, "cursor") == nil) then
                            pcall(debug.setupvalue, su, 1, createDefaultWriter())
                            healed = true
                        end

                        -- Pasang Self-Healing Guard Wrapper (Mencegah error berulang selamanya)
                        if not rawget(t, "__pnb_guard_installed") then
                            rawset(t, "__pnb_guard_installed", true)
                            local origSR = sr
                            local origSU = su

                            t.sendReliable = function(a1, a2, a3)
                                local okCall, _ = pcall(origSR, a1, a2, a3)
                                if not okCall then
                                    local okU, curU = pcall(debug.getupvalue, origSR, 1)
                                    if not okU or curU == nil or type(curU) ~= "table" or rawget(curU, "cursor") == nil then
                                        pcall(debug.setupvalue, origSR, 1, createDefaultWriter())
                                    end
                                end
                                return okCall
                            end

                            t.sendUnreliable = function(a1, a2, a3)
                                local okCall, _ = pcall(origSU, a1, a2, a3)
                                if not okCall then
                                    local okU, curU = pcall(debug.getupvalue, origSU, 1)
                                    if not okU or curU == nil or type(curU) ~= "table" or rawget(curU, "cursor") == nil then
                                        pcall(debug.setupvalue, origSU, 1, createDefaultWriter())
                                    end
                                end
                                return okCall
                            end
                        end
                        break -- Modul ByteNet process.client unik (hanya 1 instance), selesai
                    end
                end
            end
        end)
    end

    -- 🌟 LAPIS 2: Scan RunService.Heartbeat Connections via getconnections
    if getconnections and RunService then
        pcall(function()
            local ok, hConns = pcall(getconnections, RunService.Heartbeat)
            if ok and type(hConns) == "table" then
                for _, conn in ipairs(hConns) do
                    local fn = conn.Function or (conn.State and conn.State.Function)
                    if fn and typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                        local okInfo, info = pcall(debug.getinfo, fn)
                        local nups = (okInfo and info and info.nups) or 0
                        for i = 1, nups do
                            local okVal, val = pcall(debug.getupvalue, fn, i)
                            if okVal then
                                if val == nil then
                                    local okAdj, adj = pcall(debug.getupvalue, fn, i + 1)
                                    if okAdj and typeof(adj) == "Instance" and (adj:IsA("RemoteEvent") or adj:IsA("UnreliableRemoteEvent")) then
                                        pcall(debug.setupvalue, fn, i, createDefaultWriter())
                                        healed = true
                                    end
                                elseif type(val) == "table" and rawget(val, "cursor") == nil and rawget(val, "buff") ~= nil then
                                    val.cursor = 0
                                    healed = true
                                end
                            end
                        end
                    end
                end
            end
        end)
    end

    -- 🌟 LAPIS 3: Deep Scan Function Closures via getgc(false)
    if getgc then
        pcall(function()
            local fns = getgc(false)
            if type(fns) == "table" then
                for _, fn in ipairs(fns) do
                    if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                        local okInfo, info = pcall(debug.getinfo, fn)
                        local nups = (okInfo and info and info.nups) or 0
                        if nups >= 2 then
                            for i = 1, nups - 1 do
                                local okAdj, adj = pcall(debug.getupvalue, fn, i + 1)
                                if okAdj and typeof(adj) == "Instance" and (adj:IsA("RemoteEvent") or adj:IsA("UnreliableRemoteEvent")) then
                                    local okVal, val = pcall(debug.getupvalue, fn, i)
                                    if okVal and (val == nil or (type(val) == "table" and rawget(val, "cursor") == nil)) then
                                        pcall(debug.setupvalue, fn, i, createDefaultWriter())
                                        healed = true
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end)
    end

    return healed
end

-- ⚡ PATCH PERFORMA: scan getgc penuh sangat berat (dulu dijalankan 5x/detik = lag).
-- Sekarang: normal tiap 15 detik, dipaksa (setelah error) minimal tiap 2 detik.
-- Guard wrapper sendReliable/sendUnreliable tetap menyembuhkan seketika saat serializer error.
local bnLastFull = 0
local function healByteNet(force: boolean?): boolean
    local now = os.clock()
    if now - bnLastFull < (force == true and 2 or 15) then return false end
    bnLastFull = now
    return healByteNetFull()
end
healByteNet(true)

task.spawn(function()
    while true do
        task.wait(5)
        healByteNet()
    end
end)

local WorldRemotes = ReplicatedStorage:FindFirstChild("WorldRemotes") :: any

local function findWorldFromAnySource(): any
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
    if getconnections and RunService then
        local ok, rConns = pcall(getconnections, RunService.RenderStepped)
        if ok and rConns then
            for _, c in ipairs(rConns) do
                local fn = c.Function
                if fn and typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okInfo, info = pcall(debug.getinfo, fn)
                    local nups = (okInfo and info and info.nups) or 0
                    for i = 1, nups do
                        local up = safeGetUpvalue(fn, i)
                        if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") and rawget(up, "goTo") then
                            return up
                        elseif typeof(up) == "function" and (islclosure == nil or islclosure(up)) then
                            local okSubInfo, subInfo = pcall(debug.getinfo, up)
                            local subNups = (okSubInfo and subInfo and subInfo.nups) or 0
                            for j = 1, subNups do
                                local inUp = safeGetUpvalue(up, j)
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
                        if fn and typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                            local okInfo, info = pcall(debug.getinfo, fn)
                            local nups = (okInfo and info and info.nups) or 0
                            for i = 1, nups do
                                local up = safeGetUpvalue(fn, i)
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
    print("[PnB] Menunggu pemain masuk ke World...")
    -- PATCH: getgc di Delta kadang kosong di panggilan pertama, coba ulang
    for _ = 1, 15 do
        task.wait(1)
        World = findWorldFromAnySource()
        if World then break end
    end
end

-- 🛡️ Bypass 0.30s Placement Debounce:
-- Cegah setTile / tileChanged dari mengunci pukulan balok yang baru ditaruh
if World then
    local dummyFg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
    local dummyBg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
    World.placedAt = {fg = dummyFg, bg = dummyBg}
end

-- =========================================================================
-- 🌟 GROWBLOX CORE APP CONTEXT RESOLVER (v1210 & v1945 Compatible)
-- =========================================================================
-- Di Growblox, tabel context root permainan (u2224 / a1) disimpan sebagai Upvalue 1
-- pada method-method internal World (backpackNow, takeDrop, drawWeather, dll).
-- App context ini menyediakan akses langsung & instan (<0.001ms) ke:
--   .inv (live Inventory instance dengan .slots)
--   .Items (tabel ItemDB lengkap)
--   .ItemIcon (modul render ikon)
--   .px, .py (koordinat sub-tile live karakter)
--   .drops (tabel live seluruh drop di world)
--   .Sfx (modul sound effect)
--   .setDropCount, .touchesDrop, .flyToBackpack
local App: any = nil
local function resolveAppContext(): any
    if App and type(App) == "table" and (App.inv or App.Items or App.world) then
        return App
    end
    if World then
        local probeFns = {
            World.backpackNow,
            World.takeDrop,
            World.drawWeather,
            World.spliceSeed,
            World.displayPut,
            World.displayHere,
            World.useDoor,
            World.providerStage,
            World.dropArrived,
            World.touchBlocks,
            World.hit,
            World.place,
            World.goTo,
        }
        for _, fn in ipairs(probeFns) do
            if type(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                for i = 1, 10 do
                    local u = safeGetUpvalue(fn, i)
                    if type(u) == "table" and (u.inv or u.Items or u.world) then
                        App = u
                        return App
                    end
                end
            end
        end
    end
    if getgc then
        local ok, objs = pcall(getgc, false)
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

-- Posisi Pemain Sub-Tile Akurat (Langsung dari Game Context)
local function PnB_getPX(): number?
    local app = resolveAppContext()
    if app and type(app.px) == "number" then
        return app.px
    end
    if World and World.goTo then
        local ok, v = pcall(safeGetUpvalue, World.goTo, 1)
        if ok then
            if type(v) == "number" then return v end
            if type(v) == "table" and type(rawget(v, "px")) == "number" then return rawget(v, "px") end
        end
    end
    local char = lp and lp.Character
    local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
    if hrp and TileSize then
        return hrp.Position.X / TileSize
    end
    return nil
end

local function PnB_getPY(): number?
    local app = resolveAppContext()
    if app and type(app.py) == "number" then
        return app.py
    end
    if World and World.goTo then
        local ok, st = pcall(safeGetUpvalue, World.goTo, 1)
        if ok and type(st) == "table" and type(rawget(st, "py")) == "number" then
            return rawget(st, "py")
        end
        local ok2, v = pcall(safeGetUpvalue, World.goTo, 2)
        if ok2 and type(v) == "number" then return v end
    end
    local char = lp and lp.Character
    local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
    if hrp and TileSize then
        return hrp.Position.Y / TileSize
    end
    return nil
end

local function getLivePos(): (number, number)
    local px = PnB_getPX()
    local py = PnB_getPY()
    if px and py then return px, py end
    if state and state.standPos then
        return state.standPos.x + 0.50, state.standPos.y + 0.50
    end
    return 0, 0
end

-- Daftar Live Drop di World (100% Sinkron dengan Game Engine)
local function PnB_getDropList(): any
    local app = resolveAppContext()
    if app and type(app.drops) == "table" then
        return app.drops
    end
    if World and type(World.dropList) == "function" then
        local ok, res = pcall(World.dropList)
        if ok and type(res) == "table" then return res end
        local okU, st = pcall(safeGetUpvalue, World.dropList, 1)
        if okU and type(st) == "table" then
            if type(rawget(st, "drops")) == "table" then return rawget(st, "drops") end
            return st
        end
    end
    return dropsTable or (World and rawget(World, "drops")) or nil
end

local invUI: any = nil
local okInv, invModule = pcall(function()
    local pg = lp:FindFirstChild("PlayerGui") or lp:WaitForChild("PlayerGui", 5)
    local gg = pg and (pg:FindFirstChild("GameGui") or pg:WaitForChild("GameGui", 5))
    return gg and (gg:FindFirstChild("InventoryUI") or gg:WaitForChild("InventoryUI", 5))
end)
if okInv and invModule then
    pcall(function() invUI = r(invModule) end)
end

local backpack: any = nil
local lastHeapScan = 0
local function refreshBackpackReference(force: boolean?): any
    elevate()
    -- Instant Cache: jika backpack sudah ada dan valid, return seketika dalam 0.0001ms
    if not force and backpack and type(backpack.slots) == "table" then
        return backpack
    end

    -- Source 0: App Context live inventory (Growblox v1210, v1945 & v2003)
    local app = resolveAppContext()
    if app and type(app.inv) == "table" and type(app.inv.slots) == "table" then
        backpack = app.inv
        return backpack
    end

    -- Source 1: World.backpackNow upvalue 1 (Official Growblox Engine)
    if World and World.backpackNow then
        local ok, bp = pcall(debug.getupvalue, World.backpackNow, 1)
        if ok and type(bp) == "table" and type(rawget(bp, "slots")) == "table" then
            backpack = bp
            return backpack
        end
    end

    -- Source 2: World.goTo upvalue 1 (GameController / App context)
    if World and World.goTo then
        local ok, gc = pcall(debug.getupvalue, World.goTo, 1)
        if ok and type(gc) == "table" and gc.inv and type(gc.inv.slots) == "table" then
            backpack = gc.inv
            return backpack
        end
    end

    -- Source 3: hitFn & setTileFn upvalues
    for _, fn in ipairs({hitFn, setTileFn}) do
        if fn then
            for _, up in ipairs(safeGetUpvalues(fn)) do
                if type(up) == "table" and type(rawget(up, "slots")) == "table" and type(rawget(up, "capacity")) == "number" then
                    backpack = up
                    return backpack
                end
            end
        end
    end

    -- Source 4: World.inv direct reference
    if World and type(rawget(World, "inv")) == "table" and type(rawget(World.inv, "slots")) == "table" then
        backpack = World.inv
        return backpack
    end

    -- Source 5: invUI upvalues (onWear)
    if invUI and invUI.current and invUI.current.onWear then
        pcall(function()
            for _, up in pairs(safeGetUpvalues(invUI.current.onWear)) do
                if type(up) == "table" and up.slots and up.capacity then
                    backpack = up
                    return backpack
                end
            end
        end)
        if backpack and type(backpack.slots) == "table" then return backpack end
    end

    -- Source 6/7: pindai seluruh heap getgc(true) = SANGAT berat (penyebab FPS turun kalau gagal terus).
    -- Dibatasi: maks 1x per 30 detik (dipaksa: 8 detik), cukup 1 lintasan (strict dulu, lalu relaxed).
    local nowH = os.clock()
    if getgc and (nowH - lastHeapScan) > (force and 8 or 30) then
        lastHeapScan = nowH
        local okG, objs = pcall(getgc, true)
        if okG and type(objs) == "table" then
            local relaxed = nil
            for _, v in ipairs(objs) do
                if type(v) == "table" and type(rawget(v, "slots")) == "table" and type(rawget(v, "capacity")) == "number" then
                    if rawget(v, "selected") ~= nil or v.select ~= nil then
                        backpack = v
                        return backpack
                    end
                    relaxed = relaxed or v
                end
            end
            if relaxed and not backpack then
                backpack = relaxed
                return backpack
            end
        end
    end

    return backpack
end
refreshBackpackReference()

-- 🎒 UNIVERSAL ITEM COUNT (100% Kebal method nil, raw table, & missing slots)
local function PnB_getItemCount(itemId: number): number
    if not itemId or type(itemId) ~= "number" or itemId <= 0 then return 0 end
    local app = resolveAppContext()
    if app and app.inv and type(app.inv.count) == "function" then
        local ok, cnt = pcall(function() return app.inv:count(itemId) end)
        if ok and type(cnt) == "number" then return cnt end
    end
    local slots = nil
    if app and app.inv and type(app.inv.slots) == "table" then
        slots = app.inv.slots
    end
    if not slots then
        local bp = refreshBackpackReference()
        if bp then
            if type(bp.count) == "function" then
                local ok, cnt = pcall(function() return bp:count(itemId) end)
                if ok and type(cnt) == "number" then return cnt end
            end
            slots = bp.slots or (type(bp) == "table" and bp)
        end
    end
    if type(slots) == "table" then
        local total = 0
        for _, s in pairs(slots) do
            local sId = s and (s.id or s[1])
            local sCount = s and (s.n or s.count or s[2]) or 0
            if sId == itemId then
                total = total + sCount
            end
        end
        return total
    end
    return 0
end

-- 🛡️ UNIVERSAL MODULE RESOLVER (100% Kebal Obfuscasi & Unparenting Shared)
local ItemDB: any = nil
local ItemIcon: any = nil
local Sfx: any = nil
local Roles: any = nil
local AreaLock: any = nil
local Net: any = nil

local function ensureItemDB(): any
    if ItemDB and rawget(ItemDB, 2) then return ItemDB end

    -- Source 0: App Context (Instant <0.001ms di Growblox v1210 / v1945 / v2003)
    local app = resolveAppContext()
    if app and type(app.Items) == "table" and rawget(app.Items, 2) then
        ItemDB = app.Items
        return ItemDB
    end

    -- Source 1: SharedFolder (ReplicatedStorage.Shared.ItemDB - Direct & Instant require)
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 2)
    if SharedFolder and SharedFolder:FindFirstChild("ItemDB") then
        pcall(function() ItemDB = r(SharedFolder.ItemDB) end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end

    -- Source 2: World.goTo upvalue 1 (GameController.Items)
    if World and World.goTo then
        local ok, gc = pcall(debug.getupvalue, World.goTo, 1)
        if ok and type(gc) == "table" and gc.Items and rawget(gc.Items, 2) then
            ItemDB = gc.Items
            return ItemDB
        end
    end

    -- Source 3: shared table scan (Direct & Instant)
    for _, sTable in pairs(shared) do
        if type(sTable) == "table" then
            pcall(function()
                local mod = rawget(sTable, "ItemDB") or (sTable.FindFirstChild and sTable:FindFirstChild("ItemDB")) or rawget(sTable, "RnyflzPbj74") or rawget(sTable, "wqntdn4Z81w")
                if mod then
                    local req = r(mod)
                    if type(req) == "table" and rawget(req, 2) then ItemDB = req end
                end
                if not ItemDB and rawget(sTable, 2) and type(rawget(sTable, 2)) == "table" and rawget(rawget(sTable, 2), "name") == "Dirt" then
                    ItemDB = sTable
                end
            end)
            if ItemDB and rawget(ItemDB, 2) then return ItemDB end
        end
    end

    -- Source 4: InventoryUI.mount upvalue 15
    if not invUI then
        local pg = lp:FindFirstChild("PlayerGui")
        local gg = pg and pg:FindFirstChild("GameGui")
        local im = gg and gg:FindFirstChild("InventoryUI")
        if im then pcall(function() invUI = r(im) end) end
    end
    if invUI and invUI.mount then
        pcall(function()
            local u15 = safeGetUpvalue(invUI.mount, 15)
            if type(u15) == "table" and rawget(u15, 2) and rawget(rawget(u15, 2), "name") == "Dirt" then
                ItemDB = u15
            end
        end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end

    -- Source 5: hitFn upvalues (live game engine)
    if hitFn then
        for _, up in ipairs(safeGetUpvalues(hitFn)) do
            if type(up) == "table" and rawget(up, 2) and type(rawget(up, 2)) == "table" and rawget(rawget(up, 2), "name") == "Dirt" then
                ItemDB = up
                return ItemDB
            end
        end
    end

    -- Source 6: shared[Qz]
    local qz = ReplicatedStorage:GetAttribute("Qz")
    if qz and shared[qz] then
        local sTable = shared[qz]
        pcall(function()
            local mod = sTable.ItemDB or (sTable.FindFirstChild and sTable:FindFirstChild("ItemDB")) or sTable.RnyflzPbj74 or sTable.wqntdn4Z81w
            if mod then ItemDB = r(mod) end
        end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end

    -- Source 7: getgc(false) closure search (turning, set, pop - fast fallback)
    if getgc then
        local okF, fns = pcall(getgc, false)
        if okF and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okInfo, info = pcall(debug.getinfo, fn)
                    local n = okInfo and info and info.name
                    if n == "turning" or n == "set" or n == "pop" then
                        local nups = (okInfo and info and info.nups) or 0
                        for i = 1, nups do
                            local u = safeGetUpvalue(fn, i)
                            if type(u) == "table" and rawget(u, 2) and type(rawget(u, 2)) == "table" and rawget(rawget(u, 2), "name") == "Dirt" then
                                ItemDB = u
                                return ItemDB
                            end
                        end
                    end
                end
            end
        end
    end

    -- Source 8: getgc(true) dengan rawget (100% Kebal Metamethod / Signal Error)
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

local function ensureItemIcon(): any
    if ItemIcon and type(ItemIcon.new) == "function" then return ItemIcon end

    -- Source 0: App Context (Instant <0.001ms di Growblox v2003)
    local app = resolveAppContext()
    if app and type(app.ItemIcon) == "table" and type(rawget(app.ItemIcon, "new")) == "function" then
        ItemIcon = app.ItemIcon
        return ItemIcon
    end

    -- Source 1: SharedFolder
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 2)
    if SharedFolder and SharedFolder:FindFirstChild("ItemIcon") then
        pcall(function() ItemIcon = r(SharedFolder.ItemIcon) end)
        if ItemIcon and type(ItemIcon.new) == "function" then return ItemIcon end
    end

    -- Source 2: shared table scan
    for _, sTable in pairs(shared) do
        if type(sTable) == "table" then
            pcall(function()
                local mod = rawget(sTable, "ItemIcon") or (sTable.FindFirstChild and sTable:FindFirstChild("ItemIcon")) or rawget(sTable, "XvvW1zTmyjk")
                if mod then
                    local req = r(mod)
                    if type(req) == "table" and type(rawget(req, "new")) == "function" then ItemIcon = req end
                end
                if not ItemIcon and type(rawget(sTable, "new")) == "function" and type(rawget(sTable, "set")) == "function" then
                    ItemIcon = sTable
                end
            end)
            if ItemIcon and type(ItemIcon.new) == "function" then return ItemIcon end
        end
    end

    -- Source 3: Direct getgc(true) table scan (Paling ampuh di v2003 seperti di auto_harvest.luau)
    if getgc then
        local ok, gcList = pcall(getgc, true)
        if ok and type(gcList) == "table" then
            for _, v in ipairs(gcList) do
                if type(v) == "table" and type(rawget(v, "new")) == "function" and type(rawget(v, "set")) == "function" then
                    ItemIcon = v
                    return ItemIcon
                end
            end
        end
    end

    return ItemIcon
end
ensureItemIcon()

local function ensureNet(): any
    if Net and rawget(Net, "drop") then return Net end
    if getgc then
        local ok, gcList = pcall(getgc, true)
        if ok and type(gcList) == "table" then
            for _, v in ipairs(gcList) do
                if type(v) == "table" and rawget(v, "treeChanged") and rawget(v, "tileChanged") and rawget(v, "drop") then
                    Net = v
                    return Net
                end
            end
        end
    end
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    if SharedFolder and SharedFolder:FindFirstChild("Net") then
        pcall(function() Net = r(SharedFolder.Net) end)
        if Net then return Net end
    end
    return Net
end

-- Inisialisasi awal
pcall(ensureItemDB)
pcall(ensureItemIcon)
pcall(ensureNet)

-- PATCH: fungsi-fungsi ini memindai getgc (100 ribu+ fungsi, 500 ribu+ tabel) tiap dipanggil
-- kalau hasil cache tidak valid. Dipanggil di tiap klaim/put, ini penyebab FPS drop.
-- Wrapper: pakai cache selama valid, dan batasi scan ulang saat gagal.
-- Panggil dengan argumen true untuk memaksa scan ulang (dipakai setelah rejoin).
local function PnB_throttle(fn: any, getCached: any, isValid: any, okTtl: number, missTtl: number): any
    local last = os.clock()
    return function(...)
        local force = select(1, ...) == true
        local cached = getCached()
        local valid = false
        if cached ~= nil then
            local okV, res = pcall(isValid, cached)
            valid = okV and res == true
        end
        local gap = valid and okTtl or missTtl
        if not force and (os.clock() - last) < gap then
            return cached
        end
        last = os.clock()
        return fn(...)
    end
end

-- refreshBackpackReference tidak lagi di-throttle agar pembacaan tas selalu real-time & instan
ensureItemDB = PnB_throttle(
    ensureItemDB,
    function() return ItemDB end,
    function(d) return (d and (rawget(d, 2) ~= nil or d[2] ~= nil)) end,
    1e9, 15) :: any
ensureItemIcon = PnB_throttle(
    ensureItemIcon,
    function() return ItemIcon end,
    function(d) return (d and type(d.new) == "function") end,
    1e9, 60) :: any
ensureNet = PnB_throttle(
    ensureNet,
    function() return Net end,
    function(d) return (d and rawget(d, "drop") ~= nil) end,
    1e9, 15) :: any

-- Resolusi Sfx, Net, Roles, AreaLock via plantSeed (Direct & Instant)
if getgc then
    local okF, fns = pcall(getgc, false)
    if okF and type(fns) == "table" then
        for _, fn in ipairs(fns) do
            if type(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                local okInfo, info = pcall(debug.getinfo, fn)
                if okInfo and info and info.name == "plantSeed" and info.nups then
                    for i = 1, info.nups do
                        local u = safeGetUpvalue(fn, i)
                        if type(u) == "table" then
                            if not Sfx and (rawget(u, "playAt") or rawget(u, "play")) and (rawget(u, "IDS") or rawget(u, "ITEM")) then
                                Sfx = u
                            end
                        end
                    end
                    break
                end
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

local qz = ReplicatedStorage:GetAttribute("Qz")
if qz and shared[qz] then
    local sTable = shared[qz]
    if not Net then
        pcall(function()
            local mod = sTable.Net or sTable.j1PKXTgzz or sTable.FdScbWqyz
            if mod then Net = r(mod) end
        end)
    end
    if not Roles then
        pcall(function()
            local mod = sTable.Roles or sTable.rbmTYTEGG
            if mod then Roles = r(mod) end
        end)
    end
    if not AreaLock then
        pcall(function()
            local mod = sTable.AreaLock
            if mod then AreaLock = r(mod) end
        end)
    end
    if not Sfx then
        pcall(function()
            local mod = sTable.Sfx
            if mod then Sfx = r(mod) end
        end)
    end
end

local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
if SharedFolder then
    if not Sfx and SharedFolder:FindFirstChild("Sfx") then pcall(function() Sfx = r(SharedFolder.Sfx) end) end
    if not Roles and SharedFolder:FindFirstChild("Roles") then pcall(function() Roles = r(SharedFolder.Roles) end) end
    if not AreaLock and SharedFolder:FindFirstChild("AreaLock") then pcall(function() AreaLock = r(SharedFolder.AreaLock) end) end
    if not Net and SharedFolder:FindFirstChild("Net") then pcall(function() Net = r(SharedFolder.Net) end) end
end

-- 🔇 Filter Suara Mengganggu (Bungkam suara pukulan besi / bedrock: cant_place_tile, punch_locked, weird_hit, metal_hit, metal_destroy)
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
        if mutedSfx[id] then
            return -- Bungkam suara pukulan besi/bedrock yang annoying
        end
        return origSfxPlay(id, ...)
    end
end
if Sfx and Sfx.playAt then
    Sfx.playAt = function(x, y, id, ...)
        if mutedSfx[id] then
            return
        end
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

-- 🛡️ Zero Packet Teleport / Pure Stealth: sendServerPos dinonaktifkan total agar posisi karakter 100% natural
local function sendServerPos(nx: number, ny: number)
    -- Disabled demi keamanan (Anti-Teleport / Anti-Flicker)
end

-- 🛡️ Permission, Lock, & Staff Boundary Helpers (Anti-Kick & Anti-Grief)
-- Mendukung World Owner, Public World, serta Admin / Member dengan akses lock
local function canBuildAt(tx: number, ty: number): boolean
    if not World then return false end
    if tx < 0 or tx >= (World.w or 100) or ty < 0 or ty >= (World.h or 60) then
        return false
    end

    -- 1. Game engine areas & builder check per-tile
    if World.areas and type(World.areas.canEdit) == "function" then
        local okA, canEd = pcall(World.areas.canEdit, tx, ty)
        if okA and canEd == false then
            return false
        end
    end
    if type(World.builderOk) == "function" then
        local okB, bOk = pcall(World.builderOk, tx, ty, true)
        if okB and bOk == false then
            return false
        end
    end

    -- 2. AreaLock / World Lock permission check
    if World.lock then
        -- Cek via module resmi AreaLock (otomatis menangani owner, public, dan admin access list)
        if AreaLock and AreaLock.hasAccess then
            local ok, hasAcc = pcall(AreaLock.hasAccess, World.lock, lp.UserId)
            if ok and hasAcc ~= nil then
                if not hasAcc and not World.lock.open then
                    return false
                end
                return true
            end
        end

        -- Fallback pemeriksaan manual: menangani format array tuple {{userId, name}} maupun integer {userId}
        local myUid = lp and lp.UserId
        if World.lock.owner and myUid and World.lock.owner ~= myUid then
            local hasAccess = false
            if World.lock.access and type(World.lock.access) == "table" then
                for _, entry in ipairs(World.lock.access) do
                    if type(entry) == "table" and entry[1] == myUid then
                        hasAccess = true
                        break
                    elseif entry == myUid then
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

local function canPunchAt(tx: number, ty: number): boolean
    return canBuildAt(tx, ty)
end

local function isStaffMemberRaw(p: any): boolean
    if not p then return false end
    local uid = p.UserId
    if not uid then return false end

    -- 1. Deteksi Group Rank resmi Growblox Developer Group (ID 5796263, rank >= 200)
    local okRank, rankVal = pcall(function() return p:GetRankInGroup(5796263) end)
    if okRank and rankVal and rankVal >= 200 then return true end

    -- 2. Deteksi lewat Attribute langsung pada instance Player (Tag, Rank, StillTag, IsMod)
    local tag = p:GetAttribute("Tag")
    if tag ~= nil and tostring(tag) ~= "" then return true end
    local rank = p:GetAttribute("Rank")
    if rank ~= nil and tostring(rank) ~= "" then return true end
    if p:GetAttribute("StillTag") == true or p:GetAttribute("IsMod") == true then return true end

    -- 3. Deteksi Nama Akun (Pola Moderator / Admin / Staff)
    local pName = string.lower(p.Name or "")
    if string.find(pName, "mod_") or string.find(pName, "admin_") or string.find(pName, "growblox_") or string.find(pName, "staff_") then
        return true
    end

    -- 4. Deteksi lewat modul Roles resmi menggunakan UserId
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

local staffCache: {[number]: {t: number, v: boolean}} = {}
-- ⚡ Cache hasil deteksi staff 30 detik (dulu dihitung ulang tiap putaran loop -> berat)
local function isStaffMember(p: any): boolean
    local uid = p and p.UserId
    if not uid then return false end
    local c = staffCache[uid]
    local now = os.clock()
    if c and now - c.t < 30 then return c.v end
    local v = isStaffMemberRaw(p)
    staffCache[uid] = {t = now, v = v}
    return v
end

local function checkAnyStaffPresent(): (boolean, string?)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and isStaffMember(p) then
            return true, p.Name
        end
    end
    return false, nil
end

-- ⚡ Ekstraksi fungsi engine langsung secara dinamis (Anti-Shift / Self-Healing)
local updateDropsFn: any
local dropsTable: any
local TileSize: number = 64
local Frame: any
local gemAnims: any
local flyToBackpack: any
local gm: any
local setDropCount: any

-- 💎 Ekstraksi dropsTable resmi langsung dari World.dropList (100% akurat & anti-shift)
if World and World.dropList then
    pcall(function()
        dropsTable = PnB_getDropList()
    end)
end

-- Method A: getgc(false) direct search for hit / setTile
-- PATCH: game update memindahkan upvalue hit/setTile ke tabel state tanpa fg/bg.
-- Filter baru: tabel state dengan exitWorld + playerView, dibedakan lewat jumlah parameter
-- (hit = 4 param, setTile = 6 param). hit lain (efek partikel) punya param/upvalue beda.
local function isMainState(t: any): boolean
    if type(t) ~= "table" then return false end
    if rawget(t, "exitWorld") ~= nil and rawget(t, "playerView") ~= nil then return true end
    if rawget(t, "fg") ~= nil and rawget(t, "bg") ~= nil then return true end
    if rawget(t, "px") ~= nil and rawget(t, "py") ~= nil and rawget(t, "drops") ~= nil then return true end
    return false
end

local function paramCount(fn: any): number
    local okA, n = pcall(function() return (debug.info :: any)(fn, "a") end)
    if okA and type(n) == "number" then return n end
    return -1
end

local function scanHitSetTile()
    -- Cek langsung pada World jika tersedia
    if World then
        if not hitFn and type(rawget(World, "hit")) == "function" then
            hitFn = rawget(World, "hit")
        end
        if not setTileFn and type(rawget(World, "setTile")) == "function" then
            setTileFn = rawget(World, "setTile")
        end
        -- Source A: World.goTo upvalue 1 (GameController / App context) — PRIORITAS UTAMA
        if (not hitFn or not setTileFn) and World.goTo then
            local ok, gc = pcall(debug.getupvalue, World.goTo, 1)
            if ok and type(gc) == "table" then
                if not hitFn and type(gc.hit) == "function" then hitFn = gc.hit end
                if not setTileFn and type(gc.setTile) == "function" then setTileFn = gc.setTile end
            end
        end
        -- Source B: World.ride upvalues (Official Engine functions)
        if (not hitFn or not setTileFn) and type(World.ride) == "function" then
            pcall(function()
                local rInfo = debug.getinfo(World.ride)
                local nups = rInfo and rInfo.nups or 0
                for i = 1, nups do
                    local u = debug.getupvalue(World.ride, i)
                    if typeof(u) == "function" then
                        local n = debug.getinfo(u).name
                        if n == "hit" and not hitFn then hitFn = u
                        elseif n == "setTile" and not setTileFn then setTileFn = u end
                    elseif type(u) == "table" then
                        if not hitFn and type(rawget(u, "hit")) == "function" then hitFn = rawget(u, "hit") end
                        if not setTileFn and type(rawget(u, "setTile")) == "function" then setTileFn = rawget(u, "setTile") end
                    end
                end
            end)
        end
    end

    local ok, funcs = pcall(function() return (getgc :: any)(false) end)
    if ok and type(funcs) == "table" and #funcs > 0 then
        for _, fn in ipairs(funcs) do
            if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                local okI, info = pcall(function() return debug.getinfo(fn) end)
                local fnName = okI and info and info.name
                local nups = okI and info and info.nups or 0
                if fnName == "hit" and not hitFn then
                    -- Filter ketat: nups >= 20 (sama seperti auto_harvest yang sudah terbukti berhasil)
                    -- Mencegah menangkap fungsi hit efek visual / partikel yang nups-nya lebih rendah
                    if nups >= 20 then
                        hitFn = fn
                    else
                        local okU, ups = pcall(function() return debug.getupvalues(fn) end)
                        if okU and type(ups) == "table" then
                            for _, up in ipairs(ups) do
                                if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") then
                                    hitFn = fn
                                    if not World then World = up end
                                    break
                                elseif isMainState(up) and (paramCount(fn) == 4 or paramCount(fn) == 3 or paramCount(fn) == -1) then
                                    hitFn = fn
                                    break
                                end
                            end
                        end
                    end
                elseif fnName == "setTile" and not setTileFn then
                    local okU, ups = pcall(function() return debug.getupvalues(fn) end)
                    if okU and type(ups) == "table" then
                        for _, up in ipairs(ups) do
                            if type(up) == "table" and rawget(up, "fg") and rawget(up, "bg") then
                                setTileFn = fn
                                break
                            elseif isMainState(up) and (paramCount(fn) == 6 or paramCount(fn) == 5 or paramCount(fn) == -1) then
                                setTileFn = fn
                                break
                            end
                        end
                    end
                end
                if hitFn and setTileFn then break end
            end
        end
    end

    -- Fallback: setTileFn SELALU via Net.tile.send agar tidak bergantung pada ByteNet closure
    if not setTileFn then
        setTileFn = function(layer, x, y, id, a5, flip)
            local netObj = ensureNet()
            if netObj and netObj.tile and netObj.tile.send then
                pcall(function()
                    local cleanX = math.clamp(math.floor(tonumber(x) or 0), 0, 65535)
                    local cleanY = math.clamp(math.floor(tonumber(y) or 0), 0, 65535)
                    local cleanId = math.clamp(math.floor(tonumber(id) or 0), 0, 65535)
                    local cleanLayer = if layer ~= "fg" then if layer ~= "bg" then 0 else 2 else 1
                    netObj.tile.send({
                        layer = cleanLayer,
                        x = cleanX,
                        y = cleanY,
                        id = cleanId,
                        flip = flip == true,
                    })
                end)
            end
        end
    end

    return hitFn ~= nil and setTileFn ~= nil
end

if getgc then
    pcall(scanHitSetTile)
end

-- Method B: Scan RenderStepped connections (100% kebal nama modul)
local renderConns = getconns(RunService.RenderStepped)
local gameStepFn: any
for _, c in ipairs(renderConns) do
    local f = c.Function
    if f and typeof(f) == "function" then
        local nups = debug.getinfo(f).nups
        local isMain = false
        for i = 1, nups do
            local okU, up = pcall(function() return debug.getupvalue(f, i) end)
            if okU and type(up) == "table" and ((rawget(up, "fg") and rawget(up, "bg")) or isMainState(up)) then
                isMain = true
                if not World and rawget(up, "fg") then World = up end
                break
            end
        end
        if isMain then
            gameStepFn = f
            break
        end
    end
end

if gameStepFn and (islclosure == nil or islclosure(gameStepFn)) then
    local okInfo, stepInfo = pcall(debug.getinfo, gameStepFn)
    local nups = (okInfo and stepInfo and stepInfo.nups) or 0
    for i = 1, nups do
        local up = safeGetUpvalue(gameStepFn, i)
        local t = typeof(up)
        if t == "function" and (islclosure == nil or islclosure(up)) then
            local okUinfo, uinfo = pcall(debug.getinfo, up)
            local subNups = (okUinfo and uinfo and uinfo.nups) or 0
            -- Deteksi updateDropsFn (fungsi internal pengelola render drop yang memegang dropsTable sebagai upvalue 1)
            if dropsTable and subNups >= 10 then
                pcall(function()
                    if safeGetUpvalue(up, 1) == dropsTable then
                        updateDropsFn = up
                    end
                end)
            end
            for j = 1, subNups do
                local inUp = safeGetUpvalue(up, j)
                local inT = typeof(inUp)
                if inT == "function" then
                    local okName, name = pcall(function() return debug.getinfo(inUp).name end)
                    if okName and name then
                        if name == "hit" and not hitFn then hitFn = inUp
                        elseif name == "setTile" and not setTileFn then setTileFn = inUp
                        elseif name == "flyToBackpack" and not flyToBackpack then flyToBackpack = inUp
                        elseif name == "setDropCount" and not setDropCount then setDropCount = inUp end
                    end
                elseif inT == "table" then
                    if inUp.bubble or inUp.console then
                        gm = inUp
                    end
                end
            end
        elseif t == "table" and (up.bubble or up.console) then
            gm = up
        elseif t == "number" and (up == 64 or up == 32) then
            TileSize = up
        elseif t == "Instance" and (up.Name == "Camera" or up.Name == "World") then
            Frame = up
        end
    end
end

-- Ekstraksi referensi visual dari updateDropsFn jika ditemukan
if updateDropsFn then
    pcall(function()
        if not flyToBackpack then flyToBackpack = safeGetUpvalue(updateDropsFn, 14) end
        if not setDropCount then setDropCount = safeGetUpvalue(updateDropsFn, 16) end
        if not Frame then Frame = safeGetUpvalue(updateDropsFn, 12) or safeGetUpvalue(updateDropsFn, 18) end
        if not gemAnims then gemAnims = safeGetUpvalue(updateDropsFn, 13) end
    end)
end

-- Fallback jika dropsTable belum didapatkan
if not dropsTable and World and World.drops then
    dropsTable = World.drops
end

-- 🛡️ SAFE HIT & SAFE PLACE: Wrapper anti-crash ByteNet (100% Fallback ke Net.tile.send)
-- Semua aksi hit/place WAJIB melewati wrapper ini. Tidak boleh panggil hitFn/setTileFn langsung.
local realHitFn: any = hitFn    -- simpan referensi asli engine
local realSetTileFn: any = setTileFn -- simpan referensi asli engine

local function safeHit(tx: number, ty: number, isFg: boolean?): boolean
    elevate()
    -- Reset debounce placedAt agar engine hitFn tidak menolak pukulan balok yang baru ditaruh (< 0.3s)
    if World and World.placedAt then
        pcall(function()
            if World.placedAt.fg then table.clear(World.placedAt.fg) end
            if World.placedAt.bg then table.clear(World.placedAt.bg) end
        end)
    end
    if World then
        World.actAt = 0
        World.punchReady = 0
    end

    local cleanX = math.clamp(math.floor(tonumber(tx) or 0), 0, 65535)
    local cleanY = math.clamp(math.floor(tonumber(ty) or 0), 0, 65535)
    local hitFg = (isFg ~= false)

    local punched = false
    -- 1. Panggil native engine hit (memicu sound, animasi tangan, crack visual, dan kirim sendHit)
    if realHitFn then
        local okH = pcall(realHitFn, cleanX, cleanY, hitFg)
        if okH then punched = true end
    end
    -- 2. Fallback jika engine hitFn belum siap / gagal: kirim Net.act.send langsung
    if not punched then
        local netObj = ensureNet()
        if netObj and netObj.act and netObj.act.send then
            local okA = pcall(function()
                netObj.act.send({
                    kind = 6,
                    x = cleanX + 0.50,
                    y = cleanY + 0.50,
                })
            end)
            if okA then punched = true end
        end
    end
    if not punched then
        pcall(healByteNet, true)
    end
    return punched
end

local function safePlaceTile(layer: string, tx: number, ty: number, blockId: number, flip: boolean?): boolean
    elevate()
    local cleanX = math.clamp(math.floor(tonumber(tx) or 0), 0, 65535)
    local cleanY = math.clamp(math.floor(tonumber(ty) or 0), 0, 65535)
    local cleanId = math.clamp(math.floor(tonumber(blockId) or 0), 0, 65535)
    local iLayer = (layer == "bg") and 2 or 1
    local isFlip = (flip == true)

    local placed = false
    -- 1. Coba engine setTileFn langsung (update lokal + kirim Net.tile.send)
    if realSetTileFn then
        local okS = pcall(realSetTileFn, layer, cleanX, cleanY, cleanId, false, isFlip)
        if okS then placed = true end
    end
    -- 2. Fallback jika engine setTileFn belum siap / gagal: kirim Net.tile.send langsung
    if not placed then
        local netObj = ensureNet()
        if netObj and netObj.tile and netObj.tile.send then
            local okN = pcall(function()
                netObj.tile.send({
                    layer = iLayer,
                    x = cleanX,
                    y = cleanY,
                    id = cleanId,
                    flip = isFlip,
                })
            end)
            if okN then placed = true end
        end
    end
    -- 3. Pastikan tile terpasang pada data lokal agar visual & loop sinkron
    if placed and World then
        pcall(function()
            local tw = (layer == "bg") and World.bg or World.fg
            if tw and tw[cleanY] then
                tw[cleanY][cleanX] = cleanId
            end
        end)
    end

    -- 4. 🎒 Sinkronisasi Inventory Live: Kurangi 1 balok dari tas & perbarui UI hotbar
    if placed then
        pcall(function()
            local app = resolveAppContext()
            local bp = refreshBackpackReference()
            local removed = false

            if app and app.inv and type(app.inv.remove) == "function" then
                local okR, res = pcall(function() return app.inv:remove(cleanId, 1) end)
                if okR and res == true then removed = true end
            end

            if not removed and bp and type(bp.remove) == "function" then
                pcall(function() bp:remove(cleanId, 1) end)
            end

            if app and app.inv and app.inv.changed then
                pcall(function() app.inv.changed:Fire() end)
            end

            if app and app.invUI and type(app.invUI.refresh) == "function" then
                pcall(app.invUI.refresh)
            end
        end)

        if updatePickButton then
            pcall(updatePickButton)
        end
    end

    if not placed then
        pcall(healByteNet, true)
    end
    return placed
end

if not hitFn then
    warn("[PnB] hitFn belum ditemukan saat start, akan menggunakan Net fallback...")
end
if not setTileFn then
    warn("[PnB] setTileFn belum ditemukan saat start, akan menggunakan Net fallback...")
end

-- Background scanner untuk auto-binding ketika world telah selesai dimuat
task.spawn(function()
    for _ = 1, 20 do
        if hitFn and setTileFn and World then break end
        task.wait(1.0)
        rehookWorldPointers()
        if scanHitSetTile then scanHitSetTile() end
        -- Sinkronkan referensi real setelah scan berhasil
        if hitFn then realHitFn = hitFn end
        if setTileFn then realSetTileFn = setTileFn end
    end
end)

local state = {
    isWalkingToStand = false :: boolean,
    selectedBlockId = nil :: number?,
    selectedBlockName = nil :: string?,
    autoPnB = false,
    autoClaim = true, -- 💎 Auto Claim SELALU aktif (tidak ada toggle)
    direction = "Kanan",
    mode = "Custom (1-Blok)",
    -- Default tile terpilih: baris Tengah + Bawah (Kiri, Badan/Tengah, Kanan); baris Atas tidak dipilih
    customTiles = {
        ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true,
        ["-1,0"] = true, ["0,0"] = true, ["1,0"] = true,
    } :: {[string]: boolean},
    offsetY = 0,
    placeDelay = 0.16,
    keepAliveTwitch = false, -- true = goyang D/A kecil tiap 2.5 menit (anti-inactivity)
    punchDelay = 0.18, -- Kecepatan pukul default: responsif & aman (140ms)
    maxCollectRange = 1.85, -- Radius 1-Blok Presisi (Kiri, Kanan, Atas Kepala, Diagonal 1-Blok, 2-Blok Ditolak)
    seedDropPos = (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos and {x = math.floor(genv.AutoBreakCustom.SeedDropPos.x), y = math.floor(genv.AutoBreakCustom.SeedDropPos.y)}) :: {x: number, y: number}?,
    targetSeedId = (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID)) :: number?,
    seedDropThreshold = 195,
    nextDropAttempt = 0,
    lastPlaceAt = 0, -- waktu terakhir menaruh blok (untuk jeda put -> pukul)
    deferVacuumUntil = 0, -- selama os.clock() < nilai ini, vacuum otomatis DITAHAN (fase taruh+hancurkan)
    standPos = (genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos and {x = math.floor(genv.AutoBreakCustom.StandPos.x), y = math.floor(genv.AutoBreakCustom.StandPos.y)}) :: {x: number, y: number}?,
    stockPos = (genv.AutoBreakCustom and genv.AutoBreakCustom.StockPos and {x = math.floor(genv.AutoBreakCustom.StockPos.x), y = math.floor(genv.AutoBreakCustom.StockPos.y)}) :: {x: number, y: number}?,
    doorPos = nil :: {x: number, y: number}?,
    isRelocating = false,
    isRejoining = false,
    pnbThread = nil :: thread?,
    claimThread = nil :: thread?,
    rejoinThread = nil :: thread?,
    savedWorldName = nil :: string?,
    autoRejoinWorld = true :: boolean,
    wasRunningBeforeDisconnect = false :: boolean,
    walkTo = nil :: any,
    startWorker = nil :: any,
    connections = {} :: {any}
}

-- Integrasi kompatibilitas global dengan setup script teman (AutoBreakCustom)
genv.AutoBreakCustom = genv.AutoBreakCustom or {}
-- Posisi (StandPos, StockPos, SeedDropPos) tidak di-load otomatis dari sesi lama
-- agar bot tidak berjalan ke koordinat usang dari world lain tanpa sepengetahuan user.

-- 🌍 Resolusi Fungsi Navigasi World (enterWorld, currentWorld, warp)
local currentWorldFn: any = nil
local enterWorldFn: any = nil
local warpFn: any = nil

-- PATCH: throttle scan getgc saat fungsi navigasi belum ketemu (dipanggil berulang di loop)
local lastNavScan = 0
local enterFn: any = nil

local function resolveWorldNavFunctions()
    if currentWorldFn and (enterWorldFn or warpFn or enterFn) then return end
    if lastNavScan ~= 0 and (os.clock() - lastNavScan) < 15 then return end
    lastNavScan = os.clock()
    if getgc then
        local ok, fns = pcall(function() return (getgc :: any)(false) end)
        if ok and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if type(fn) == "function" then
                    local okI, info = pcall(function() return debug.getinfo(fn) end)
                    local name = okI and info and info.name
                    if name == "currentWorld" and not currentWorldFn then
                        currentWorldFn = fn
                    elseif name == "enterWorld" and not enterWorldFn then
                        enterWorldFn = fn
                    elseif name == "warp" and not warpFn then
                        warpFn = fn
                    elseif name == "enter" and not enterFn then
                        enterFn = fn
                    end
                end
            end
        end
    end
end
resolveWorldNavFunctions()

local function isPlayerInWorld(): boolean
    local pGui = lp:FindFirstChild("PlayerGui")
    if pGui then
        local mGui = pGui:FindFirstChild("MenuGui")
        if mGui and (mGui :: any).Enabled == true then
            local mFrame = mGui:FindFirstChild("Menu")
            if mFrame and (mFrame :: any).Visible == true then
                return false
            end
        end
        local gGui = pGui:FindFirstChild("GameGui")
        if gGui then
            -- GameGui ada: ikuti statusnya. Tabel World lama masih tersimpan di memori
            -- setelah keluar world, jadi tidak boleh dipakai sebagai bukti masih di world.
            return (gGui :: any).Enabled == true
        end
    end

    local w = World or findWorldFromAnySource()
    if w and ((w.w and w.w > 0) or (type(w.name) == "string" and #w.name > 0)) then
        return true
    end

    local app = resolveAppContext()
    if app and app.world and ((app.world.w and app.world.w > 0) or (type(app.world.name) == "string" and #app.world.name > 0)) then
        return true
    end

    if currentWorldFn then
        local ok, wName = pcall(function() return currentWorldFn() end)
        if ok and type(wName) == "string" and #wName > 0 then
            return true
        end
    end

    return false
end

local function getCurrentWorldName(): string?
    local w = World or findWorldFromAnySource()
    if w and type(w.name) == "string" and #w.name > 0 then return w.name end
    local app = resolveAppContext()
    if app and app.world and type(app.world.name) == "string" and #app.world.name > 0 then
        return app.world.name
    end
    resolveWorldNavFunctions()
    if currentWorldFn then
        local ok, wName = pcall(function() return currentWorldFn() end)
        if ok and type(wName) == "string" and #wName > 0 then return wName end
    end
    return state.savedWorldName
end

local function isPlayerCurrentlyInTargetWorld(targetWorld: string?): boolean
    if not isPlayerInWorld() then return false end
    if not targetWorld or #targetWorld == 0 then return true end
    local cur = getCurrentWorldName()
    if not cur or #cur == 0 then return true end
    return string.upper(cur) == string.upper(targetWorld)
end

local function attemptWarpWorld(targetWorld: string?)
    if not targetWorld or #targetWorld == 0 then return end
    elevate()
    resolveWorldNavFunctions()

    -- Layer 1: RemoteFunction Resmi Growblox Engine (WorldRemotes.EnterWorld)
    task.spawn(function()
        pcall(function()
            local rep = game:GetService("ReplicatedStorage")
            local wr = rep:FindFirstChild("WorldRemotes")
            local ew = wr and wr:FindFirstChild("EnterWorld")
            if ew and ew:IsA("RemoteFunction") then
                ew:InvokeServer(targetWorld)
            elseif ew and ew:IsA("RemoteEvent") then
                ew:FireServer(targetWorld)
            end
        end)
    end)

    -- Layer 2: Panggilan fungsi engine resmi (World.enter, World.warp, enterWorld, warp, enter)
    local w = World or findWorldFromAnySource()
    if w and w.enter then pcall(function() w.enter(targetWorld) end) end
    if w and w.warp then pcall(function() w.warp(targetWorld) end) end
    if enterWorldFn then pcall(function() enterWorldFn(targetWorld) end) end
    if warpFn then pcall(function() warpFn(targetWorld) end) end
    if enterFn then pcall(function() enterFn(targetWorld) end) end

    -- Layer 3: Chat warp command (/warp <world>)
    pcall(function()
        local tcs = game:GetService("TextChatService")
        if tcs and tcs.TextChannels and tcs.TextChannels:FindFirstChild("RBXGeneral") then
            (tcs.TextChannels.RBXGeneral :: any):SendAsync("/warp " .. targetWorld)
        end
    end)
    pcall(function()
        local rep = game:GetService("ReplicatedStorage")
        local say = rep:FindFirstChild("DefaultChatSystemChatEvents") and rep.DefaultChatSystemChatEvents:FindFirstChild("SayMessageRequest")
        if say then
            (say :: any):FireServer("/warp " .. targetWorld, "All")
        end
    end)

    -- Layer 4: UI otomatis jika di MenuGui
    pcall(function()
        local pGui = lp:FindFirstChild("PlayerGui")
        local mGui = pGui and pGui:FindFirstChild("MenuGui")
        if mGui then
            local box: any = mGui:FindFirstChild("WorldName", true) or mGui:FindFirstChild("SearchBox", true) or mGui:FindFirstChild("WorldInput", true) or mGui:FindFirstChild("TextBox", true)
            if not box then
                for _, desc in ipairs(mGui:GetDescendants()) do
                    if desc:IsA("TextBox") and desc.Visible and desc.AbsoluteSize.X > 50 then
                        box = desc
                        break
                    end
                end
            end
            if box and box:IsA("TextBox") then
                box.Text = targetWorld
                local joinBtn: any = mGui:FindFirstChild("Join", true) or mGui:FindFirstChild("Warp", true) or mGui:FindFirstChild("Play", true) or mGui:FindFirstChild("Enter", true)
                if not joinBtn then
                    for _, desc in ipairs(mGui:GetDescendants()) do
                        if (desc:IsA("TextButton") or desc:IsA("ImageButton")) and desc.Visible and desc.AbsoluteSize.X > 40 then
                            local t = string.lower(desc.Name .. " " .. (desc:IsA("TextButton") and desc.Text or ""))
                            if string.find(t, "join") or string.find(t, "warp") or string.find(t, "play") or string.find(t, "enter") then
                                joinBtn = desc
                                break
                            end
                        end
                    end
                end
                if joinBtn and (joinBtn:IsA("TextButton") or joinBtn:IsA("ImageButton")) then
                    pcall(function()
                        if type(firesignal) == "function" then
                            pcall(firesignal, joinBtn.MouseButton1Click)
                            pcall(firesignal, joinBtn.Activated)
                        end
                        VirtualInputManager:SendMouseButtonEvent(joinBtn.AbsolutePosition.X + 10, joinBtn.AbsolutePosition.Y + 10, 0, true, game, 1)
                        task.wait(0.05)
                        VirtualInputManager:SendMouseButtonEvent(joinBtn.AbsolutePosition.X + 10, joinBtn.AbsolutePosition.Y + 10, 0, false, game, 1)
                    end)
                end
            end
        end
    end)
end

rehookWorldPointers = function()
    World = findWorldFromAnySource()
    if World and World.dropList then
        pcall(function()
            dropsTable = PnB_getDropList()
        end)
    end
    refreshBackpackReference(true)
    ensureItemDB()
    ensureItemIcon()
end

-- 🔁 Bind ulang hitFn/setTileFn + bypass debounce setelah masuk world baru (dipakai Auto Rejoin)
local function rebindEngineHooks()
    if World then
        pcall(function()
            local dummyFg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
            local dummyBg = setmetatable({}, {__index = function() return 0 end, __newindex = function() end})
            World.placedAt = {fg = dummyFg, bg = dummyBg}
        end)
    end
    local oldHit, oldSet = hitFn, setTileFn
    hitFn = nil
    setTileFn = nil
    pcall(scanHitSetTile)
    hitFn = hitFn or oldHit
    setTileFn = setTileFn or oldSet
    realHitFn = hitFn
    realSetTileFn = setTileFn
end

-- 🌍 Simpan dan lacak nama world
local curW = getCurrentWorldName()
if curW and #curW > 0 then
    state.savedWorldName = curW
    genv.PnB_SavedWorld = curW
end

-- Forward declaration fungsi watchdog rejoin
local startRejoinWatchdog: any = nil

-- Expose global state for diagnostics and control
genv.PnB_State = state
shared.PnB_State = state
_G.PnB_State = state

local function findMatchingSeedId(blockId: number): number?
    if not ItemDB or not ItemDB[blockId] then return nil end
    local rawName = ItemDB[blockId].name or ""
    local cleanName = string.lower((string.gsub(rawName, "`(%S)", "")))
    for id, item in pairs(ItemDB) do
        if type(item) == "table" and item.name then
            local iname = string.lower((string.gsub(item.name, "`(%S)", "")))
            if iname == cleanName .. " seed" or iname == cleanName .. " seeds" then
                return id
            end
        end
    end
    if ItemDB[blockId + 1] and string.find(string.lower(ItemDB[blockId + 1].name or ""), "seed") then
        return blockId + 1
    end
    return nil
end

local function walkToTile(targetX: number, targetY: number?, timeoutSec: number?): boolean
    local maxTime = os.clock() + (timeoutSec or 6.0)
    local targetSafeX = targetX + 0.50
    elevate()
    while os.clock() < maxTime and (state.autoPnB or state.isRelocating or state.isRejoining or state.isWalkingToStand) do
        local curX = PnB_getPX() or targetSafeX
        local curY = PnB_getPY() or ((targetY or 0) + 0.999)
        local diffX = targetSafeX - curX
        local curTileY = math.floor(curY)

        -- Lompat HANYA jika target berada di platform lebih tinggi (targetY < curTileY)
        if targetY and (curTileY > targetY) then
            sendKeySafe(Enum.KeyCode.W, true)
            task.wait(0.18)
            sendKeySafe(Enum.KeyCode.W, false)
        end

        local isArrivedY = true
        if targetY then
            isArrivedY = (math.abs(curTileY - targetY) <= 1)
        end

        if math.abs(diffX) <= 0.30 and isArrivedY then
            sendKeySafe(Enum.KeyCode.A, false)
            sendKeySafe(Enum.KeyCode.D, false)
            return true
        end

        local moveKey = (diffX > 0) and Enum.KeyCode.D or Enum.KeyCode.A
        local stopKey = (diffX > 0) and Enum.KeyCode.A or Enum.KeyCode.D
        sendKeySafe(stopKey, false)
        sendKeySafe(moveKey, true)

        task.wait(0.02)
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    local finalX = PnB_getPX() or targetSafeX
    return math.abs(targetSafeX - finalX) <= 0.40
end

local function getOptimalStandX(tileX: number, dirStr: string): number
    if dirStr == "Kanan" then
        return tileX + 0.35 -- Geser ke sisi kiri tile saat hadap Kanan agar hitbox tidak menabrak tile depan
    elseif dirStr == "Kiri" then
        return tileX + 0.65 -- Geser ke sisi kanan tile saat hadap Kiri agar hitbox tidak menabrak tile depan
    end
    return tileX + 0.50
end

local function alignToStand(targetTileX: number, dirStr: string)
    elevate()
    local optimalX = getOptimalStandX(targetTileX, dirStr)
    local curX = PnB_getPX() or optimalX
    if math.abs(curX - optimalX) > 0.08 then
        local key = (curX < optimalX) and Enum.KeyCode.D or Enum.KeyCode.A
        local maxT = os.clock() + 0.30
        sendKeySafe(key, true)
        while os.clock() < maxT do
            local live = PnB_getPX() or optimalX
            if (key == Enum.KeyCode.D and live >= optimalX) or (key == Enum.KeyCode.A and live <= optimalX) then
                break
            end
            task.wait(0.02)
        end
        sendKeySafe(key, false)
        task.wait(0.03)
    end
end

-- 🎯 BALIK KE POS BERDIRI PRESISI (dipakai setelah ambil stok / drop seed)
-- walkToTile berhenti saat selisih <= 0.30 dan langsung lepas tombol, jadi momentum bikin karakter
-- meleset. Di sini: jalan kasar, tunggu karakter diam, koreksi halus dengan tap pendek ke X stand
-- optimal, ulangi sampai selisih <= 0.10 (maks 4 putaran).
local function waitPlayerSettled(maxWait: number)
    local tEnd = os.clock() + maxWait
    local last = PnB_getPX() or 0
    task.wait(0.04)
    while os.clock() < tEnd do
        local now = PnB_getPX() or last
        if math.abs(now - last) < 0.01 then return end
        last = now
        task.wait(0.04)
    end
end

local function returnToStand(tileX: number, tileY: number, dirStr: string): boolean
    elevate()
    local optimalX = getOptimalStandX(tileX, dirStr)
    do
        -- Sudah pas: JANGAN gerak sama sekali
        local x0 = PnB_getPX() or optimalX
        local y0 = PnB_getPY() or (tileY + 0.5)
        if math.abs(x0 - optimalX) <= 0.10 and math.abs(math.floor(y0) - tileY) <= 1 then
            return true
        end
    end
    for _ = 1, 4 do
        local curX = PnB_getPX() or optimalX
        local curY = PnB_getPY() or (tileY + 0.5)
        local offY = math.abs(math.floor(curY) - tileY) > 1

        -- 1. Jauh / beda tinggi: jalan kasar dulu
        if math.abs(curX - optimalX) > 0.50 or offY then
            walkToTile(tileX, tileY, 6.0)
        end
        sendKeySafe(Enum.KeyCode.A, false)
        sendKeySafe(Enum.KeyCode.D, false)
        waitPlayerSettled(0.40)

        -- 2. Koreksi halus: tap pendek, tunggu diam, cek ulang
        local fineEnd = os.clock() + 1.2
        while os.clock() < fineEnd and (state.autoPnB or state.isRelocating) do
            local live = PnB_getPX() or optimalX
            local diff = optimalX - live
            if math.abs(diff) <= 0.08 then break end
            local key = (diff > 0) and Enum.KeyCode.D or Enum.KeyCode.A
            local other = (diff > 0) and Enum.KeyCode.A or Enum.KeyCode.D
            sendKeySafe(other, false)
            sendKeySafe(key, true)
            task.wait(math.abs(diff) > 0.30 and 0.04 or 0.015)
            sendKeySafe(key, false)
            waitPlayerSettled(0.20)
        end

        local fx = PnB_getPX() or optimalX
        local fy = PnB_getPY() or (tileY + 0.5)
        if math.abs(fx - optimalX) <= 0.12 and math.abs(math.floor(fy) - tileY) <= 1 then
            return true
        end
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    local ex = PnB_getPX() or optimalX
    print(string.format("[PnB] returnToStand meleset: live X %.2f vs target %.2f", ex, optimalX))
    return false
end

-- Ada drop belum diambil di sekitar tile far-2 (di luar jarak ambil dari Pos Berdiri)?
local function farDropPending(far2X: number, targetY: number): boolean
    local list = PnB_getDropList()
    if not list then return false end
    local cx, cy = far2X + 0.5, targetY + 0.5
    for i = 1, #list do
        local d = list[i]
        if d and not d.taken and not d.taking and (d.n or 0) > 0 and d.x and d.y
            and math.abs(d.x - cx) <= 1.0 and math.abs(d.y - cy) <= 2.5 then
            return true
        end
    end
    return false
end

local function getItemLayer(id: number): string
    if not ItemDB then ensureItemDB() end
    local item = ItemDB and ItemDB[id]
    if item and item.background then
        return "bg"
    end
    return "fg"
end

local function isPlaceableFarmableItem(itemId: number): boolean
    if not itemId or type(itemId) ~= "number" or itemId <= 0 or itemId == 18 or itemId == 32 then return false end
    if not ItemDB then ensureItemDB() end
    local item = ItemDB and ItemDB[itemId]
    if item and type(item) == "table" then
        if item.tool or item.cloth or item.seed or item.consumable or item.wrench then
            return false
        end
        if item.kind == "tool" or item.kind == "cloth" or item.kind == "seed" then
            return false
        end
        local rawName = string.lower(item.name or "")
        if string.find(rawName, "seed") or string.find(rawName, "wrench") or string.find(rawName, "fist") then
            return false
        end
        return true
    end
    -- Fallback jika ItemDB belum siap / item tidak di DB: bolehkan semua ID selain tool (18, 32) dan gem (112)
    return (itemId ~= 18 and itemId ~= 32 and itemId ~= 112)
end

local function removeColorAndSymbols(str: string)
    if not str then return "" end
    local s = string.gsub(str, "`(%S)", "")
    s = string.gsub(s, "Dr%.%s*", "")
    s = string.gsub(s, "%s*%[BOOST%]", "")
    s = string.gsub(s, "%(%d+%)", "")
    s = string.gsub(s, "`{2}|(~{2})", "")
    s = string.gsub(s, "^%s*(.-)%s*$", "%1")
    return s
end

local function sendChat(text: string)
    elevate()
    local tcs = TextChatService :: any
    local channel = tcs:FindFirstChild("TextChannels") and tcs.TextChannels:FindFirstChild("RBXGeneral")
    if channel then
        pcall(function() channel:SendAsync(text) end)
    end
end

local pickerModal: any = nil
local lastBagHeal = 0
local lastPickerSig: string? = nil
local lastCountScan = 0
local cachedCountScan: {[number]: number} = {}
local searchBox: any = nil
local populateBlockPicker: any = nil
updatePickButton = nil
updateStatusLabel = nil
local updatePnBButton: any = nil
local updateClaimButton: any = nil
local seedIdInput: any = nil
local seedXInput: any = nil
local seedYInput: any = nil
local standXInput: any = nil
local standYInput: any = nil
local stockXInput: any = nil
local stockYInput: any = nil
local updateSeedUI: any = nil
local updatePosUI: any = nil

-- =========================================================================
-- 🔗 Set Berdiri otomatis mengisi Pos Stok & Pos Drop Seed (Y sama).
-- Stok di KANAN: stok x+2, seed x-2. Stok di KIRI: stok x-2, seed x+2.
-- =========================================================================
state.stockSide = state.stockSide or "Kanan"

local function applyStandOffsets(x: number, y: number)
    local sgn = (state.stockSide == "Kiri") and -1 or 1
    state.stockPos = {x = math.clamp(x + 2 * sgn, 0, 99), y = y}
    state.seedDropPos = {x = math.clamp(x - 2 * sgn, 0, 99), y = y}
    if genv.AutoBreakCustom then
        genv.AutoBreakCustom.StockPos = state.stockPos
        genv.AutoBreakCustom.SeedDropPos = state.seedDropPos
    end
    if updateSeedUI then updateSeedUI() end
    if updatePosUI then updatePosUI() end
end

-- =========================================================================
-- 🧱 MULTI-BLOCK: daftar block terpilih (urutan = prioritas ganti).
-- state.selectedBlockId = block AKTIF yang sedang di-PnB. Kalau stoknya habis,
-- otomatis pindah ke block terpilih berikutnya yang masih ada stok.
-- =========================================================================
state.selectedBlocks = state.selectedBlocks or {}

local function blockSelIndex(id: number?): number?
    for i, b in ipairs(state.selectedBlocks) do
        if b.id == id then return i end
    end
    return nil
end

-- block aktif yang dipilih lewat jalur lain (auto-select / API) ikut masuk daftar
local function syncActiveIntoList()
    if state.selectedBlockId and not blockSelIndex(state.selectedBlockId) then
        table.insert(state.selectedBlocks, 1, {id = state.selectedBlockId, name = state.selectedBlockName or ("Item " .. state.selectedBlockId)})
    end
end

-- 🧩 Kebijakan tile otomatis berdasarkan jenis block yang di-break:
--   Background  -> 6 tile tetap (termasuk "0,0" = baris 3 kolom 2 / Kaki)
--   Solid block -> tile "0,0" tidak dinyalakan (tidak bisa menaruh solid di tile kaki sendiri)
-- Hanya menyentuh layout default (5 tile lain masih menyala) supaya preset/atur manual tidak rusak.
local TILE_DEFAULT5 = {"-1,-1", "0,-1", "1,-1", "-1,0", "1,0"}
local function applyBlockTilePolicy()
    if state.mode ~= "Custom (1-Blok)" or not state.selectedBlockId then return end
    local t = state.customTiles
    for _, k in ipairs(TILE_DEFAULT5) do
        if not t[k] then return end
    end
    if not ItemDB and ensureItemDB then pcall(ensureItemDB) end
    local meta = ItemDB and ItemDB[state.selectedBlockId]
    local isBg = type(meta) == "table" and meta.background == true
    if isBg then t["0,0"] = true else t["0,0"] = nil end
    if state.matrixRefresh then pcall(state.matrixRefresh) end
end

local function setActiveBlock(id: number?, name: string?)
    state.selectedBlockId = id
    state.selectedBlockName = name
    applyBlockTilePolicy()
    local matchSeed = id and findMatchingSeedId(id) or nil
    state.targetSeedId = matchSeed
    if genv.AutoBreakCustom then genv.AutoBreakCustom.TargetSeedID = matchSeed and tostring(matchSeed) or nil end
    if seedIdInput then seedIdInput.Text = matchSeed and tostring(matchSeed) or "" end
    if updateSeedUI then updateSeedUI() end
    if updatePickButton then updatePickButton() end
end

-- klik di picker: pilih / batal pilih (bisa banyak)
local function toggleSelectedBlock(id: number, name: string)
    syncActiveIntoList()
    local idx = blockSelIndex(id)
    if idx then
        table.remove(state.selectedBlocks, idx)
        if state.selectedBlockId == id then
            local nxt = state.selectedBlocks[1]
            setActiveBlock(nxt and nxt.id or nil, nxt and nxt.name or nil)
        elseif updatePickButton then
            updatePickButton()
        end
    else
        table.insert(state.selectedBlocks, {id = id, name = name})
        if not state.selectedBlockId then
            setActiveBlock(id, name)
        elseif updatePickButton then
            updatePickButton()
        end
    end
end

-- block aktif habis -> pindah ke block terpilih lain yang masih ada stok. return true kalau pindah
local function switchToNextSelectedBlock(): boolean
    syncActiveIntoList()
    local list = state.selectedBlocks
    if #list < 2 then return false end
    refreshBackpackReference(true)
    local curIdx = blockSelIndex(state.selectedBlockId) or 0
    for step = 1, #list - 1 do
        local b = list[((curIdx - 1 + step) % #list) + 1]
        if b and b.id ~= state.selectedBlockId and PnB_getItemCount(b.id) > 0 then
            print(string.format("[PnB] %s habis -> ganti ke %s (x%d)", tostring(state.selectedBlockName), tostring(b.name), PnB_getItemCount(b.id)))
            setActiveBlock(b.id, b.name)
            return true
        end
    end
    return false
end

-- =========================================================================
-- ⚡ ULTRA CLEAN DROP COLLECTION (100% Native - ZERO Teleport & ZERO Glitch)
-- =========================================================================
local function collectDropSync(u13: any): boolean
    if not u13 or u13.taking or type(u13.uid) ~= "number" or (u13.n or 0) <= 0 then return false end
    local now = os.clock()
    if u13.failedUntil and now < u13.failedUntil then return false end
    -- 🛡️ Cooldown readyAt (1.0s delay setelah balok pecah, cegah server menolak take packet)
    if u13.readyAt and now < u13.readyAt then return false end

    elevate()
    u13.pending = nil
    u13.armed = true

    local bp = refreshBackpackReference()
    local n = u13.n or 1
    if u13.id ~= 112 and bp then
        local currentCount = PnB_getItemCount(u13.id)
        local room = (bp.room and bp:room(u13.id)) or (200 - currentCount)
        n = math.min(u13.n, room)
    end

    if n <= 0 then
        u13.failedUntil = now + 1.0
        local app = resolveAppContext()
        if app and app.invUI and app.invUI.bubble then
            pcall(app.invUI.bubble, "(backpack full)")
        end
        return false
    end

    u13.taking = true

    -- 💎 Non-blocking spawn: takeDrop me-yield coroutine menunggu respon server ("took")
    task.spawn(function()
        local cleanUid = math.clamp(math.floor(tonumber(u13.uid) or 0), 0, 4294967295)
        local cleanN = math.clamp(math.floor(tonumber(n) or 1), 1, 65535)
        local success, err = pcall(World.takeDrop, cleanUid, cleanN)
        u13.taking = false
        if not success then
            pcall(healByteNet, true)
        end

        if success and type(err) == "number" and err > 0 then
            local app = resolveAppContext()

            -- 🌟 Sfx & Animasi terbang ke tas (resmi game engine)
            pcall(function()
                if Sfx and Sfx.play then
                    if u13.id == 112 then
                        Sfx.play("gem_pickup", "object_collect")
                    else
                        Sfx.play("object_collect")
                    end
                end
                if app and type(app.flyToBackpack) == "function" and not u13.flown then
                    u13.flown = true
                    local px = app.PX or 64
                    local vl = app.viewLeft or 0
                    local vt = app.viewTop or 0
                    app.flyToBackpack(u13.id, Vector2.new((u13.x - vl) * px, (u13.y - vt) * px))
                end
            end)

            -- 🎒 Update tas lokal & console log resmi
            pcall(function()
                if u13.id ~= 112 then
                    local added = false
                    if app and app.inv and type(app.inv.add) == "function" then
                        local okA, res = pcall(function() return app.inv:add(u13.id, err) end)
                        if okA then added = true end
                    end
                    if not added and bp and type(bp.add) == "function" then
                        pcall(function() bp:add(u13.id, err) end)
                    end
                    if app and app.inv and app.inv.changed then
                        pcall(function() app.inv.changed:Fire() end)
                    end
                    if app and app.invUI and type(app.invUI.refresh) == "function" then
                        pcall(app.invUI.refresh)
                    end
                    local v1 = ItemDB and ItemDB[u13.id]
                    if v1 and app and app.invUI and app.invUI.console then
                        pcall(app.invUI.console, string.format("`5[``Collect`5]`` You collected `w%d %s``!", err, v1.name))
                    end
                else
                    if app and app.invUI and app.invUI.addGems then
                        pcall(app.invUI.addGems, err)
                    end
                end
            end)

            if updatePickButton then
                pcall(updatePickButton)
            end

            -- 🧹 Bersihkan drop dari dunia game (menghilangkan bug visual klaim berulang-ulang)
            pcall(function()
                local remainingN = (u13.n or err) - err
                if app and type(app.setDropCount) == "function" then
                    pcall(app.setDropCount, u13, remainingN)
                elseif setDropCount then
                    pcall(setDropCount, u13, remainingN)
                end

                if remainingN <= 0 then
                    local dList = PnB_getDropList()
                    if dList then
                        local idx = table.find(dList, u13)
                        if idx then table.remove(dList, idx) end
                    end
                    if dropsTable then
                        local idx2 = table.find(dropsTable, u13)
                        if idx2 then table.remove(dropsTable, idx2) end
                    end
                    u13.n = 0
                    u13.taken = true
                    if u13.frame then
                        pcall(function() u13.frame:Destroy() end)
                        u13.frame = nil
                    end
                else
                    u13.n = remainingN
                    u13.flown = nil
                    if u13.frame then u13.frame.Visible = not u13.culled end
                end
            end)
        else
            -- Refused oleh server: beri cooldown jeda agar tidak spamming
            u13.failCount = (u13.failCount or 0) + 1
            if u13.failCount >= 3 then
                -- Drop ditolak server 3x: JANGAN dihapus dari layar (drop masih ada di server, nanti muncul lagi
                -- saat rejoin). Cukup dilewati 10 detik lalu dicoba lagi.
                local nowRef = os.clock()
                if nowRef - (u13.lastRefuseLog or 0) > 10 then
                    u13.lastRefuseLog = nowRef
                    print(string.format("[PnB] drop id=%s uid=%s x=%.1f y=%.1f jml=%s ditolak server 3x, dilewati 10 detik (tidak dihapus).",
                        tostring(u13.id), tostring(u13.uid), tonumber(u13.x) or 0, tonumber(u13.y) or 0, tostring(u13.n)))
                end
                u13.failCount = 0
                u13.refused = nowRef
                u13.failedUntil = nowRef + 10
                u13.skipUntil = nowRef + 10
                u13.flown = nil
                if u13.frame then
                    u13.frame.Visible = not u13.culled
                end
            else
                u13.refused = os.clock()
                u13.failedUntil = os.clock() + 0.15
                u13.flown = nil
                if u13.frame then
                    u13.frame.Visible = not u13.culled
                end
            end
        end
    end)

    return true
end

local isScanningDrops = false
local lastScanTime = 0
local function vacuumNearbyDrops()
    if not state.autoClaim then return end
    -- ⏸️ Fase taruh+hancurkan batch: JANGAN ambil drop dulu (cegah ghost item). Diambil di collectDropsAfterBreak.
    if os.clock() < (state.deferVacuumUntil or 0) then return end
    local now = os.clock()
    -- Perlindungan terhadap thread deadlock: reset jika scan berjalan > 0.30s
    if isScanningDrops and (now - lastScanTime) < 0.30 then return end
    isScanningDrops = true
    lastScanTime = now
    elevate()

    pcall(function()
        local curX = PnB_getPX() or (state.standPos and (state.standPos.x + 0.50)) or 0
        local curY = PnB_getPY() or (state.standPos and (state.standPos.y + 0.50)) or 0
        if curX == 0 then return end

        local list = PnB_getDropList()
        if not list then return end
        local totalDrops = #list
        if totalDrops == 0 then return end

        local maxRange = state.maxCollectRange or 2.20
        local maxRangeSq = maxRange * maxRange
        local sPos = state.seedDropPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos)
        local sId = state.targetSeedId 
            or (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID))
            or findMatchingSeedId(state.selectedBlockId)

        local targets = {}
        for i = 1, totalDrops do
            local d = list[i]
            if d and not d.taking and not d.taken and type(d.uid) == "number" and (d.n or 0) > 0 and d.x and d.y then
                if not d.readyAt or now >= d.readyAt then
                    local isFailed = d.failedUntil and now < d.failedUntil
                    if not isFailed then
                        local dx = d.x - curX
                        if dx <= 2.8 and dx >= -2.8 then
                            local dy = d.y - curY
                            if dy <= 2.8 and dy >= -3.5 then
                                -- 🛡️ EXCLUDE SEED DROP PILE: HANYA abaikan jika item ini memang seed target
                                local isSeedDropPile = false
                                if sPos and sId and d.id == sId then
                                    local sx = d.x - (sPos.x + 0.50)
                                    local sy = d.y - (sPos.y + 0.50)
                                    if (sx * sx + sy * sy) <= 0.36 then -- FIX: radius 1.5 -> 0.6 tile, seed di tile sebelah Pos Drop tidak lagi diabaikan
                                        isSeedDropPile = true
                                    end
                                end

                                if not isSeedDropPile then
                                    local clampedY = math.clamp(d.y, curY - 2.0, curY)
                                    local cdy = d.y - clampedY
                                    local distSq = dx * dx + cdy * cdy
                                    if distSq <= maxRangeSq then
                                        table.insert(targets, {drop = d, distSq = distSq})
                                        if #targets >= 12 then break end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        if #targets > 0 then
            if #targets > 1 then
                table.sort(targets, function(a, b) return a.distSq < b.distSq end)
            end
            for _, entry in ipairs(targets) do
                if not state.autoClaim then break end
                collectDropSync(entry.drop)
            end
        end
    end)

    isScanningDrops = false
end

-- Drop yang layak diambil dari posisi pemain sekarang (aturan sama dengan vacuumNearbyDrops)
local function getCollectableDrops(curX: number, curY: number): {any}
    local out = {}
    local list = PnB_getDropList()
    if not list then return out end
    local maxRange = state.maxCollectRange or 2.20
    local maxRangeSq = maxRange * maxRange
    local sPos = state.seedDropPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos)
    local sId = state.targetSeedId
        or (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID))
        or findMatchingSeedId(state.selectedBlockId)
    for i = 1, #list do
        local d = list[i]
        if d and not d.taken and type(d.uid) == "number" and (d.n or 0) > 0 and d.x and d.y
            and not (d.skipUntil and os.clock() < d.skipUntil) then
            local dx = d.x - curX
            local dy = d.y - curY
            if dx <= 2.8 and dx >= -2.8 and dy <= 2.8 and dy >= -3.5 then
                local isSeedPile = false
                if sPos and sId and d.id == sId then
                    local sx = d.x - (sPos.x + 0.50)
                    local sy = d.y - (sPos.y + 0.50)
                    if (sx * sx + sy * sy) <= 0.36 then isSeedPile = true end
                end
                if not isSeedPile then
                    local cdy = d.y - math.clamp(d.y, curY - 2.0, curY)
                    if dx * dx + cdy * cdy <= maxRangeSq then
                        table.insert(out, d)
                    end
                end
            end
        end
    end
    return out
end

-- 📦 AMBIL DROP SETELAH SEMUA BLOK HANCUR (anti ghost-item)
-- Dipanggil SETELAH seluruh blok batch (1 / 2 / 3 / 6 / custom) selesai dihancurkan.
-- Drop diambil SATU PER SATU, dikelompokkan per tile (urutan = urutan tile), tiap take ditunggu
-- sampai selesai. Diulang sampai tidak ada drop yang masih mengambang, baru loop berikutnya jalan.
local function collectDropsAfterBreak(tiles: {{x: number, y: number}}?)
    if not state.autoClaim then
        state.deferVacuumUntil = 0
        return
    end
    state.deferVacuumUntil = os.clock() + 12 -- tahan vacuum otomatis selama batch collect
    task.wait(0.03) -- beri waktu drop muncul / mendarat

    local deadline = os.clock() + 6.0
    local lastCount = math.huge
    local stall = 0
    local round = 0

    while state.autoPnB and state.autoClaim and os.clock() < deadline do
        local curX = PnB_getPX() or 0
        local curY = PnB_getPY() or 0
        local eligible = getCollectableDrops(curX, curY)
        if #eligible == 0 then break end
        round += 1

        -- urutkan per tile: drop yang paling dekat kolom tile 1, lalu tile 2, dst.; sisanya di akhir
        local ordered, used = {}, {}
        for _, t in ipairs(tiles or {}) do
            local cx, cy = t.x + 0.5, t.y + 0.5
            local bucket = {}
            for _, d in ipairs(eligible) do
                if not used[d] and math.abs(d.x - cx) <= 1.0 then
                    used[d] = true
                    table.insert(bucket, d)
                end
            end
            table.sort(bucket, function(a, b)
                return (a.x - cx)^2 + (a.y - cy)^2 < (b.x - cx)^2 + (b.y - cy)^2
            end)
            for _, d in ipairs(bucket) do table.insert(ordered, d) end
        end
        for _, d in ipairs(eligible) do
            if not used[d] then table.insert(ordered, d) end
        end

        if updateStatusLabel then
            updateStatusLabel(string.format("📦 Ambil %d drop satu per satu (putaran %d)...", #ordered, round))
        end

        for _, d in ipairs(ordered) do
            if not (state.autoPnB and state.autoClaim) then break end
            if not d.taken and (d.n or 0) > 0 then
                -- tunggu drop siap diambil (cooldown readyAt), maks 1.2 detik
                local readyWait = os.clock() + 1.2
                while d.readyAt and os.clock() < d.readyAt and os.clock() < readyWait do
                    task.wait(0.01)
                end
                d.failedUntil = nil
                if collectDropSync(d) then
                    -- tunggu respon server untuk drop ini sebelum lanjut ke drop berikutnya
                    local t0 = os.clock()
                    while d.taking and os.clock() - t0 < 1.0 do task.wait(0.01) end
                    task.wait(0.01)
                end
            end
        end

        -- verifikasi: kalau jumlah drop tersisa tidak berkurang 3 putaran berturut-turut, berhenti menunggu
        local remaining = #getCollectableDrops(PnB_getPX() or curX, PnB_getPY() or curY)
        if remaining >= lastCount then stall += 1 else stall = 0 end
        lastCount = remaining
        if remaining == 0 then break end
        if stall >= 3 then
            print(string.format("[PnB] %d drop masih mengambang & tidak bisa diambil, lanjut loop.", remaining))
            break
        end
        task.wait(0.02)
    end

    state.deferVacuumUntil = 0 -- lepas tahanan: vacuum otomatis jalan lagi
    vacuumNearbyDrops()        -- sapu terakhir (gems / sisa)
end

local function startClaimWorker()
    isScanningDrops = false
    if state.claimThread then
        task.cancel(state.claimThread)
        state.claimThread = nil
    end

    state.claimThread = task.spawn(function()
        elevate()
        print("[PnB AutoClaim] Background Claim Worker berjalan (Optimized 0.15s).")
        while state.autoClaim do
            vacuumNearbyDrops()
            task.wait(0.15)
        end
        print("[PnB AutoClaim] Background Claim Worker berhenti.")
    end)
end

local function checkCaptchaClaim(rawText: string)
    if not state.autoClaim or not rawText or type(rawText) ~= "string" then return end
    local match = string.match(rawText, "/claim%s+([%w%d%p]+)") or string.match(rawText, "claim%s+([%w%d%p]+)")
    if match then
        local code = removeColorAndSymbols(match)
        if code and #code > 0 then
            print("[PnB AutoClaim] Captcha /claim terdeteksi. Kode:", code)
            task.delay(0.35, function()
                sendChat("/claim " .. code)
            end)
        end
    end
end

if WorldRemotes and WorldRemotes:FindFirstChild("WorldNotice") then
    local noticeConn = WorldRemotes.WorldNotice.OnClientEvent:Connect(function(msg)
        elevate()
        if type(msg) == "string" then
            checkCaptchaClaim(msg)
        end
    end)
    table.insert(state.connections, noticeConn)
end

if (TextChatService :: any):FindFirstChild("MessageReceived") then
    local chatConn = (TextChatService :: any).MessageReceived:Connect(function(textChatMessage: any)
        elevate()
        if textChatMessage and textChatMessage.Text then
            checkCaptchaClaim(textChatMessage.Text)
        end
    end)
    table.insert(state.connections, chatConn)
end

if WorldRemotes and WorldRemotes:FindFirstChild("DropAdded") then
    local dropConn = WorldRemotes.DropAdded.OnClientEvent:Connect(function(...)
        elevate()
        if state.autoClaim and not state.autoPnB then
            task.spawn(vacuumNearbyDrops)
        end
    end)
    table.insert(state.connections, dropConn)
end

local function handleInventoryUpdate()
    refreshBackpackReference()
    task.defer(function()
        if updatePickButton then updatePickButton() end
        if pickerModal and pickerModal.Visible and populateBlockPicker then
            populateBlockPicker(searchBox and searchBox.Text or "")
        end
    end)
end

if WorldRemotes and WorldRemotes:FindFirstChild("InventorySync") then
    local invConn = WorldRemotes.InventorySync.OnClientEvent:Connect(function(...)
        elevate()
        handleInventoryUpdate()
    end)
    table.insert(state.connections, invConn)
end

if WorldRemotes and WorldRemotes:FindFirstChild("ItemsGiven") then
    local itemsGivenConn = WorldRemotes.ItemsGiven.OnClientEvent:Connect(function(...)
        elevate()
        handleInventoryUpdate()
    end)
    table.insert(state.connections, itemsGivenConn)
end

-- 🛡️ Staff Join Listener (Otomatis matikan bot jika ada staff/moderator masuk world)
local playerAddedConn = Players.PlayerAdded:Connect(function(player)
    elevate()
    task.wait(0.5)
    if isStaffMember(player) then
        if state.autoPnB then
            state.autoPnB = false
            if updatePnBButton then updatePnBButton() end
            if updateStatusLabel then updateStatusLabel("🚨 STAFF MASUK: " .. player.Name .. "! PnB STOP!") end
            print("[PnB Shield] Staff terdeteksi masuk (" .. player.Name .. ")! Auto PnB dinonaktifkan.")
        end
    end
end)
table.insert(state.connections, playerAddedConn)

-- 🛡️ ModNotice Listener (Otomatis matikan bot jika ada peringatan moderator)
if WorldRemotes and WorldRemotes:FindFirstChild("ModNotice") then
    local modNoticeConn = WorldRemotes.ModNotice.OnClientEvent:Connect(function(noticeText)
        elevate()
        if state.autoPnB then
            state.autoPnB = false
            if updatePnBButton then updatePnBButton() end
            if updateStatusLabel then updateStatusLabel("🚨 MOD NOTICE DITERIMA! PnB STOP!") end
            print("[PnB Shield] ModNotice diterima! Auto PnB dihentikan.")
        end
    end)
    table.insert(state.connections, modNoticeConn)
end

-- 🛡️ World Closed & Leave World Listeners
if WorldRemotes and WorldRemotes:FindFirstChild("WorldClosed") then
    local wcConn = WorldRemotes.WorldClosed.OnClientEvent:Connect(function()
        elevate()
        if state.autoPnB then
            state.wasRunningBeforeDisconnect = true
            state.autoPnB = false
            if updatePnBButton then updatePnBButton() end
            if updateStatusLabel then updateStatusLabel("World Ditutup! PnB Dihentikan.") end
        end
    end)
    table.insert(state.connections, wcConn)
end

if WorldRemotes and WorldRemotes:FindFirstChild("LeaveWorld") then
    local lwConn = WorldRemotes.LeaveWorld.OnClientEvent:Connect(function()
        elevate()
        if state.autoPnB then
            state.wasRunningBeforeDisconnect = true
            state.autoPnB = false
            if updatePnBButton then updatePnBButton() end
            if updateStatusLabel then updateStatusLabel("Keluar World! PnB Dihentikan.") end
        end
    end)
    table.insert(state.connections, lwConn)
end

local function placeTile(tx: number, ty: number, blockId: number): boolean
    if not state.autoPnB or not blockId then return false end
    if PnB_getItemCount(blockId) <= 0 then
        refreshBackpackReference(true)
        if PnB_getItemCount(blockId) <= 0 then return false end
    end
    elevate()

    -- 🛡️ Cek batas dan izin build sebelum menaruh
    if not canBuildAt(tx, ty) then
        return false
    end

    local layer = getItemLayer(blockId)
    local targetWorld = (layer == "bg") and World.bg or World.fg
    -- Jangan taruh jika tile sudah terisi pada layer ini
    if targetWorld and targetWorld[ty] and targetWorld[ty][tx] and targetWorld[ty][tx] ~= 0 then
        return false
    end

    -- 🛡️ Reset action debounce engine sebelum menaruh
    if World then
        World.actAt = 0
        World.punchReady = 0
    end

    local bp = refreshBackpackReference()
    if bp and type(bp.select) == "function" then
        pcall(function() bp:select(blockId) end)
    end
    local app = resolveAppContext()
    if app and app.inv and type(app.inv.select) == "function" then
        pcall(function() app.inv:select(blockId) end)
    end

    -- Beri jeda mikro 30ms agar game server & engine mencatat item aktif di tangan
    task.wait(0.03)

    local placedOk = safePlaceTile(layer, tx, ty, blockId, false)
    state.lastPlaceAt = os.clock()

    -- 🔊 Suara menaruh (put) balok normal pada umumnya
    if Sfx and origSfxPlay then
        origSfxPlay("tile_created")
    end

    -- 🛡️ Humanized Place Delay (+ variasi acak natural 12-35ms)
    task.wait(state.placeDelay + (math.random(12, 35) / 1000))

    local placedTile = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
    return (placedTile == blockId) or (placedOk == true)
end

local function placeTileFast(tx: number, ty: number, blockId: number): boolean
    if not state.autoPnB or not blockId then return false end
    if PnB_getItemCount(blockId) <= 0 then
        refreshBackpackReference(true)
        if PnB_getItemCount(blockId) <= 0 then return false end
    end
    elevate()

    -- 🛡️ Cek batas dan izin build sebelum menaruh
    if not canBuildAt(tx, ty) then
        return false
    end

    local layer = getItemLayer(blockId)
    local targetWorld = (layer == "bg") and World.bg or World.fg
    if targetWorld and targetWorld[ty] and targetWorld[ty][tx] and targetWorld[ty][tx] ~= 0 then
        return false
    end

    -- 🛡️ Reset action debounce engine sebelum menaruh
    if World then
        World.actAt = 0
        World.punchReady = 0
    end

    local bp = refreshBackpackReference()
    if bp and type(bp.select) == "function" then
        pcall(function() bp:select(blockId) end)
    end
    local app = resolveAppContext()
    if app and app.inv and type(app.inv.select) == "function" then
        pcall(function() app.inv:select(blockId) end)
    end
    task.wait(0.03)

    local placedOk = safePlaceTile(layer, tx, ty, blockId, false)
    state.lastPlaceAt = os.clock()

    -- 🔊 Suara menaruh (put) balok normal pada umumnya
    if Sfx and origSfxPlay then
        origSfxPlay("tile_created")
    end
    return true
end

-- ⏱️ Jeda minimum put -> pukul. Pukulan pada blok yang baru ditaruh (< ~0.3s) bisa diabaikan server,
-- tapi client sudah menganggap blok hancur -> blok "balik lagi" saat server mengirim koreksi.
local PLACE_TO_HIT_DELAY = 0.35
local function waitPlaceDebounce()
    local need = (state.lastPlaceAt or 0) + PLACE_TO_HIT_DELAY - os.clock()
    if need > 0 then task.wait(need) end
end

-- ✅ Pastikan blok benar-benar hancur. Tunggu koreksi server, cek ulang data tile, pukul ulang kalau balik lagi.
local function ensureTilesBroken(tiles: {{x: number, y: number}}, layer: string): boolean
    for round = 1, 3 do
        task.wait(0.18) -- beri waktu server mengirim koreksi (rollback) sebelum dicek
        local tw = (layer == "bg") and World.bg or World.fg
        local remaining = {}
        for _, t in ipairs(tiles) do
            if tw and tw[t.y] and (tw[t.y][t.x] or 0) ~= 0 then
                table.insert(remaining, t)
            end
        end
        if #remaining == 0 then return true end

        print(string.format("[PnB] %d blok balik lagi / belum hancur (cek %d/3), pukul ulang.", #remaining, round))
        waitPlaceDebounce()
        local bpFist = refreshBackpackReference()
        if bpFist and type(bpFist.select) == "function" then pcall(function() bpFist:select(18) end) end
        for _, t in ipairs(remaining) do
            local hits = 0
            while state.autoPnB and hits < 12 do
                local cur = tw and tw[t.y] and tw[t.y][t.x] or 0
                if cur == 0 then break end
                if World then
                    World.actAt = 0
                    World.punchReady = 0
                end
                safeHit(t.x, t.y, true)
                hits += 1
                task.wait(math.max(0.06, state.punchDelay))
            end
        end
        if not state.autoPnB then return false end
    end
    task.wait(0.18)
    local tw = (layer == "bg") and World.bg or World.fg
    for _, t in ipairs(tiles) do
        if tw and tw[t.y] and (tw[t.y][t.x] or 0) ~= 0 then return false end
    end
    return true
end

local function breakTile(tx: number, ty: number, blockId: number?)
    if not state.autoPnB then return end
    elevate()

    if not canPunchAt(tx, ty) then
        return
    end

    local bp = refreshBackpackReference()
    if bp and type(bp.select) == "function" then
        pcall(function() bp:select(18) end) -- Fist
    end
    local app = resolveAppContext()
    if app and app.inv and type(app.inv.select) == "function" then
        pcall(function() app.inv:select(18) end)
    end
    task.wait(0.03)

    local layer = blockId and getItemLayer(blockId) or "fg"
    waitPlaceDebounce()
    local maxAttempts = 35
    local attempts = 0
    while attempts < maxAttempts and state.autoPnB do
        local targetWorld = (layer == "bg") and World.bg or World.fg
        local currentBlock = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
        if currentBlock == 0 then
            if attempts == 0 then
                task.wait(0.04)
                currentBlock = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
                if currentBlock == 0 then break end
            else
                break
            end
        end

        -- 🛡️ Bypass punch cooldown internal game engine (reset debounce)
        if World then
            World.actAt = 0
            World.punchReady = 0
        end

        local punchedOk = safeHit(tx, ty, true)
        attempts = attempts + 1
        
        -- ⚡ Instant vacuum jika ada gem / drop keluar saat memukul (non-blocking)
        if state.autoClaim then
            task.spawn(vacuumNearbyDrops)
        end
        
        -- ⚡ Break Delay Snappy & Aman
        task.wait(math.max(0.06, state.punchDelay))
    end

    -- ✅ Verifikasi blok benar-benar hancur di server (dulu tile dipaksa 0 lokal -> blok balik lagi saat server koreksi)
    ensureTilesBroken({{x = tx, y = ty}}, layer)

    -- ⚡ Instant vacuum seketika balok pecah (mencegah penumpukan)
    if state.autoClaim then
        task.spawn(vacuumNearbyDrops)
    end

    -- 🛡️ Post-Break Cooldown Humanis (140ms + jitter): Beri jeda wajar agar cooldown punch server selesai sebelum put berikutnya
    task.wait(0.14 + (math.random(10, 25) / 1000))
end

-- PATCH: cache hasil getgc agar tidak scan ratusan ribu fungsi di tiap put (penyebab FPS drop)
local cachedPutDown: any = nil
local lastPutDownScan = 0
local function getNativePutDown(): any
    if cachedPutDown then return cachedPutDown end
    if lastPutDownScan ~= 0 and (os.clock() - lastPutDownScan) < 15 then return nil end
    lastPutDownScan = os.clock()
    if getgc then
        local okF, fns = pcall(getgc, false)
        if okF and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) and debug.getinfo(fn).name == "putDown" then
                    cachedPutDown = fn
                    return fn
                end
            end
        end
    end
    return nil
end

local function performDrop(id: number, count: number, targetX: number, targetY: number): boolean
    local dropAmount = math.min(count, 200)
    if dropAmount <= 0 then return false end

    elevate()
    local tileX = math.floor(targetX)
    local tileY = math.floor(targetY)
    local dropX = tileX + 0.50
    local dropY = tileY + 0.50
    local netObj = ensureNet()
    local bp = refreshBackpackReference()
    local startCount = PnB_getItemCount(id)

    -- 1. Cek apakah target tile adalah Display Box
    local isDisplay = false
    if World then
        if World.displays and type(World.displays.get) == "function" then
            local ok, disp = pcall(World.displays.get, tileX, tileY)
            if ok and disp ~= nil then
                isDisplay = true
            end
        end
        if not isDisplay and World.fg and World.fg[tileY] then
            local fgId = World.fg[tileY][tileX]
            if fgId and fgId > 0 then
                local item = ItemDB and ItemDB[fgId]
                if item and item.display then
                    isDisplay = true
                end
            end
        end
    end

    if isDisplay then
        -- 🌟 Eksekusi resmi game engine: World.displayPut(tileX, tileY, itemId, count, dropX)
        -- Sesuai dekompilasi baris 7371 / 18694:
        -- a1 = tileX, a2 = tileY, a3 = id, a4 = count, a5 = dropX
        if World and type(World.displayPut) == "function" then
            pcall(World.displayPut, tileX, tileY, id, dropAmount, dropX)
            task.wait(0.25)
            local curCount = PnB_getItemCount(id)
            if curCount < startCount then
                print(string.format("[PnB Drop] Sukses deposit %d item (%d) ke Display Box (%d,%d). Sisa di tas: %d", dropAmount, id, tileX, tileY, curCount))
                return true
            end
        end
    end

    -- 2. Fallback: Native putDown game client (Drop Player Asli ke lantai)
    -- Sesuai baris 1071 / 2085: putDown(id, count, x, y)
    local putDown = getNativePutDown()
    if putDown then
        local ok = pcall(putDown, id, dropAmount, dropX, dropY)
        if ok then
            pcall(function()
                local app = resolveAppContext()
                local curBp = refreshBackpackReference()
                local removed = false
                if app and app.inv and type(app.inv.remove) == "function" then
                    local okR, res = pcall(function() return app.inv:remove(id, dropAmount) end)
                    if okR and res == true then removed = true end
                end
                if not removed and curBp and curBp.remove then
                    curBp:remove(id, dropAmount)
                end
                if app and app.inv and app.inv.changed then
                    pcall(function() app.inv.changed:Fire() end)
                end
                if app and app.invUI and type(app.invUI.refresh) == "function" then
                    pcall(app.invUI.refresh)
                end
            end)
            if updatePickButton then pcall(updatePickButton) end
            if updateSeedUI then pcall(updateSeedUI) end
            print(string.format("[PnB Drop] Sukses putDown %d seed (ID %d) di (%.1f, %.1f).", dropAmount, id, dropX, dropY))
            return true
        end
    end

    -- 3. Fallback langsung via Net.drop.send
    if netObj and netObj.drop and netObj.drop.send then
        local cleanDropId = math.clamp(math.floor(tonumber(id) or 0), 0, 65535)
        local cleanDropN = math.clamp(math.floor(tonumber(dropAmount) or 1), 1, 65535)
        local okSend = pcall(function()
            netObj.drop.send({
                id = cleanDropId,
                n = cleanDropN,
                x = dropX,
                y = dropY,
            })
        end)
        if not okSend then
            pcall(healByteNet, true)
        end
        task.wait(0.15)
        pcall(function()
            local app = resolveAppContext()
            local curBp = refreshBackpackReference()
            local removed = false
            if app and app.inv and type(app.inv.remove) == "function" then
                local okR, res = pcall(function() return app.inv:remove(id, dropAmount) end)
                if okR and res == true then removed = true end
            end
            if not removed and curBp and curBp.remove then
                curBp:remove(id, dropAmount)
            end
            if app and app.inv and app.inv.changed then
                pcall(function() app.inv.changed:Fire() end)
            end
            if app and app.invUI and type(app.invUI.refresh) == "function" then
                pcall(app.invUI.refresh)
            end
        end)
        if updatePickButton then pcall(updatePickButton) end
        if updateSeedUI then pcall(updateSeedUI) end
        print(string.format("[PnB Drop] Sukses Net.drop.send %d item (%d) ke lantai (%d,%d).", dropAmount, id, tileX, tileY))
        return true
    end

    return false
end

local function startPnBWorker()
    Hub.beforeStart("PnB") -- hentikan modul lain yang sedang jalan
    applyBlockTilePolicy()
    if state.pnbThread then
        task.cancel(state.pnbThread)
        state.pnbThread = nil
    end

    state.pnbThread = task.spawn(function()
        elevate()
        print("[PnB] Auto PnB dimulai...")

        -- 🛡️ 1. Staff Check on Start:
        local hasStaff, staffName = checkAnyStaffPresent()
        if hasStaff then
            state.autoPnB = false
            if updatePnBButton then updatePnBButton() end
            if updateStatusLabel then updateStatusLabel("🚨 STAFF TERDETEKSI: " .. (staffName or "Staff") .. "!") end
            print("[PnB Shield] Ada staff di world saat start (" .. tostring(staffName) .. ")! Membatalkan.")
            return
        end

        -- 🎯 Posisi Berdiri: Jika belum ditentukan di state, ambil dari input UI atau genv
        if not state.standPos then
            if standXInput and standYInput then
                local sx = tonumber(standXInput.Text)
                local sy = tonumber(standYInput.Text)
                if sx and sy then
                    state.standPos = {x = math.floor(sx), y = math.floor(sy)}
                end
            end
            if not state.standPos and genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos then
                local sp = genv.AutoBreakCustom.StandPos
                if sp and sp.x and sp.y then
                    state.standPos = {x = math.floor(sp.x), y = math.floor(sp.y)}
                end
            end
        end

        local startAnchorX = PnB_getPX() or 0
        local startAnchorY = PnB_getPY() or 0
        local anchorTileX = math.floor(startAnchorX)
        local anchorTileY = math.floor(startAnchorY)
        local initialWorldName = getCurrentWorldName()
        local dir = (state.direction == "Kiri") and -1 or 1

        -- 🎯 Posisi Berdiri: Jika sudah ditentukan oleh user, PERTAHANKAN dan jalan ke sana!
        -- JANGAN PERNAH menimpa StandPos yang sudah ada dengan posisi start saat ini.
        if state.standPos then
            anchorTileX = state.standPos.x
            anchorTileY = state.standPos.y
            local curLiveX = PnB_getPX() or (anchorTileX + 0.50)
            local curLiveY = PnB_getPY() or (anchorTileY + 0.50)
            local curDist = math.abs(curLiveX - (anchorTileX + 0.50))
            if curDist > 0.45 or math.abs(math.floor(curLiveY) - anchorTileY) > 1 then
                if updateStatusLabel then updateStatusLabel(string.format("🚶 Menuju Pos Berdiri (%d,%d)...", anchorTileX, anchorTileY)) end
                walkToTile(anchorTileX, anchorTileY, 6.0)
            end
        else
            state.standPos = {x = anchorTileX, y = anchorTileY}
            if genv.AutoBreakCustom then genv.AutoBreakCustom.StandPos = state.standPos end
            if updatePosUI then updatePosUI() end
        end

        -- 🛡️ Kalibrasi posisi berdiri yang presisi dan aman agar tidak overlap tile depan
        alignToStand(anchorTileX, state.direction)
        local safeAnchorX = getOptimalStandX(anchorTileX, state.direction)

        local consecutiveFails = 0
        local lastWorldKeepAlive = os.clock()

        while state.autoPnB do
            elevate()

            -- 🛡️ Micro-Movement Keep-Alive (Setiap 2.5 menit untuk mereset Inactivity Watchdog server world Growblox)
            if state.keepAliveTwitch == true and os.clock() - lastWorldKeepAlive >= 150 then
                lastWorldKeepAlive = os.clock()
                pcall(function()
                    sendKeySafe(Enum.KeyCode.D, true)
                    task.wait(0.02)
                    sendKeySafe(Enum.KeyCode.D, false)
                    task.wait(0.01)
                    sendKeySafe(Enum.KeyCode.A, true)
                    task.wait(0.02)
                    sendKeySafe(Enum.KeyCode.A, false)
                end)
            end

            -- 🛡️ Real-Time Staff Guard (Pemeriksaan berkala setiap putaran PnB):
            local hasStaffNow, staffNameNow = checkAnyStaffPresent()
            if hasStaffNow then
                state.autoPnB = false
                sendKeySafe(Enum.KeyCode.A, false)
                sendKeySafe(Enum.KeyCode.D, false)
                if updatePnBButton then updatePnBButton() end
                if updateStatusLabel then updateStatusLabel("🚨 STAF TERDETEKSI: " .. (staffNameNow or "Staff") .. "! (Safe Stop)") end
                print("[PnB Shield] Staf terdeteksi di world (" .. tostring(staffNameNow) .. ")! Menghentikan PnB seketika demi keamanan.")
                break
            end

            -- 🛡️ 2. World Change / Exit Check:
            local liveW = getCurrentWorldName()
            if initialWorldName and liveW and liveW ~= initialWorldName then
                state.autoPnB = false
                if updatePnBButton then updatePnBButton() end
                if updateStatusLabel then updateStatusLabel("⚠️ World berganti! PnB Dihentikan.") end
                print("[PnB Shield] World berubah dari " .. tostring(initialWorldName) .. " ke " .. tostring(liveW))
                break
            end

            -- 🛡️ 3. Safety Boundary & Displacement Recovery:
            if not state.isRelocating then
                local liveX = PnB_getPX() or anchorTileX
                local liveY = PnB_getPY() or anchorTileY
                if math.abs(liveX - anchorTileX) > 4 or math.abs(liveY - anchorTileY) > 4 then
                    -- Alih-alih langsung mematikan bot saat tergeser / respawn ke White Door, otomatis berjalan kembali ke Pos Berdiri!
                    local st = state.standPos or {x = anchorTileX, y = anchorTileY}
                    if updateStatusLabel then updateStatusLabel(string.format("🚶 Karakter bergeser! Kembali ke Pos Berdiri (%d,%d)...", st.x, st.y)) end
                    print(string.format("[PnB Recovery] Karakter bergeser (live: %.1f,%.1f vs anchor: %d,%d). Berjalan kembali...", liveX, liveY, anchorTileX, anchorTileY))
                    state.isRelocating = true
                    local arrived = walkToTile(st.x, st.y, 8.0)
                    state.isRelocating = false
                    if not arrived then
                        state.autoPnB = false
                        if updatePnBButton then updatePnBButton() end
                        if updateStatusLabel then updateStatusLabel("⚠️ Gagal kembali ke posisi berdiri! PnB Stop.") end
                        print("[PnB Shield] Gagal kembali ke anchor! Auto PnB dimatikan.")
                        break
                    else
                        anchorTileX = st.x
                        anchorTileY = st.y
                        alignToStand(st.x, state.direction)
                        safeAnchorX = getOptimalStandX(st.x, state.direction)
                    end
                end
            end

            if not state.selectedBlockId or not state.selectedBlockName then
                if updateStatusLabel then updateStatusLabel("Pilih item block terlebih dahulu!") end
                state.autoPnB = false
                if updatePnBButton then updatePnBButton() end
                break
            end

            local bp = refreshBackpackReference()

            -- 🌱 FITUR AUTO DROP SEED (Drop saat seed mencapai 200 / ambang batas di koordinat tujuan)
            local sId = state.targetSeedId 
                or (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID))
                or findMatchingSeedId(state.selectedBlockId)

            -- Auto scan jika sId masih belum terdeteksi: cari seed apa saja yang >= threshold (default 195/200)
            if not sId and bp and bp.slots then
                for _, slot in ipairs(bp.slots) do
                    local slotId = slot.id or slot[1]
                    local slotCount = slot.n or slot.count or slot[2] or 0
                    if slotId and slotId > 0 and slotCount >= (state.seedDropThreshold or 195) then
                        local item = ItemDB and ItemDB[slotId]
                        if item and (item.kind == "seed" or string.find(item.name:lower(), "seed")) then
                            sId = slotId
                            break
                        end
                    end
                end
            end

            local sPos = state.seedDropPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos)
            local stPos = state.standPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos) or {x = anchorTileX, y = anchorTileY}

            if sId and sPos then
                local sCount = PnB_getItemCount(sId)
                if sCount >= (state.seedDropThreshold or 195) and (not state.nextDropAttempt or os.clock() >= state.nextDropAttempt) then
                    if updateStatusLabel then updateStatusLabel(string.format("🌱 Menuju Pos Drop Seed (%d pcs)...", sCount)) end
                    state.isRelocating = true

                    -- 🛑 Matikan Auto Claim sementara agar seed yang di-drop tidak langsung terhisap kembali
                    local prevAutoClaim = state.autoClaim
                    state.autoClaim = false
                    if updateClaimButton then updateClaimButton() end
                    if state.claimThread then
                        task.cancel(state.claimThread)
                        state.claimThread = nil
                    end

                    -- 1. Karakter berjalan tepat ke tile sPos
                    walkToTile(sPos.x, sPos.y, 6.0)
                    task.wait(0.15)

                    -- 2. Drop semua stack seed yang >= threshold selagi berada di sPos
                    local dropAttempts = 0
                    while dropAttempts < 5 do
                        local curSeeds = PnB_getItemCount(sId)
                        if curSeeds < (state.seedDropThreshold or 195) then break end

                        local dropAmount = math.min(curSeeds, 200)
                        if updateStatusLabel then updateStatusLabel(string.format("🌱 Drop Seed (%d pcs) di (%d,%d)...", dropAmount, sPos.x, sPos.y)) end
                        local dropOk = performDrop(sId, dropAmount, sPos.x, sPos.y)
                        task.wait(0.35)
                        dropAttempts = dropAttempts + 1

                        local remaining = PnB_getItemCount(sId)
                        if remaining >= curSeeds then
                            -- Jumlah seed tidak berkurang (Display Box penuh atau gagal drop)
                            print(string.format("[PnB Drop] Seed tidak berkurang setelah drop (Display Box penuh?). Menghentikan drop."))
                            break
                        end
                    end

                    -- 3. Karakter berjalan KEMBALI ke Pos Berdiri
                    if updateStatusLabel then updateStatusLabel(string.format("📍 Balik ke Pos Berdiri (%d,%d)...", stPos.x, stPos.y)) end
                    returnToStand(stPos.x, stPos.y, state.direction)
                    anchorTileX = stPos.x
                    anchorTileY = stPos.y
                    safeAnchorX = getOptimalStandX(anchorTileX, state.direction)
                    state.isRelocating = false
                    isScanningDrops = false

                    -- Refresh backpack dan cek sisa seed
                    local remainingSeeds = PnB_getItemCount(sId)
                    if remainingSeeds >= (state.seedDropThreshold or 195) then
                        state.nextDropAttempt = os.clock() + 5.0
                        print(string.format("[PnB Drop] Perhatian: Seed masih tersisa %d (Display Box penuh atau Drop gagal). Cooldown 5s.", remainingSeeds))
                    else
                        state.nextDropAttempt = 0
                    end

                    -- Bersihkan flag taking yang mungkin tersangkut agar Auto Claim tidak macet di loop berikutnya
                    pcall(function()
                        local dList = (World and World.dropList and (World.dropList() or PnB_getDropList())) or dropsTable
                        if dList then
                            for _, d in ipairs(dList) do
                                if d and d.taking then d.taking = nil end
                            end
                        end
                    end)

                    -- ✨ Aktifkan kembali Auto Claim setelah karakter kembali ke posisi berdiri
                    if prevAutoClaim then
                        state.autoClaim = true
                        if updateClaimButton then updateClaimButton() end
                        startClaimWorker()
                    end
                    task.wait(0.10)
                end
            end

            -- 📦 FITUR AUTO RESTOCK POS & DROP RECOVERY
            local skPos = state.stockPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.StockPos)
            local stock = PnB_getItemCount(state.selectedBlockId)

            -- 🛡️ Grace period untuk menghisap drop yang baru saja pecah dari balok sebelumnya
            if stock <= 0 then
                local graceEnd = os.clock() + 1.2
                while os.clock() < graceEnd and stock <= 0 and state.autoPnB do
                    if state.autoClaim then vacuumNearbyDrops() end
                    task.wait(0.10)
                    refreshBackpackReference(true)
                    stock = PnB_getItemCount(state.selectedBlockId)
                end
            end

            -- 🔁 MULTI-BLOCK: block aktif habis -> ganti ke block terpilih lain yang masih ada stok
            if stock <= 0 and switchToNextSelectedBlock() then
                stock = PnB_getItemCount(state.selectedBlockId)
                sId = state.targetSeedId or sId
                if updateStatusLabel then updateStatusLabel(string.format("🔁 Ganti block: %s (%d)", state.selectedBlockName, stock)) end
            end

            -- Jika stok benar-benar habis dan ada Pos Stok, baru jalan ke Pos Stok
            if stock <= 0 and skPos then
                if updateStatusLabel then updateStatusLabel(string.format("📦 Jalan ke Pos Stok (%d,%d)...", skPos.x, skPos.y)) end
                state.isRelocating = true
                walkToTile(skPos.x, skPos.y, 6.0)
                task.wait(0.15)

                if updateStatusLabel then updateStatusLabel("📦 Mengambil stok di Pos Stok...") end
                local restockTimeout = os.clock() + 3.0
                while os.clock() < restockTimeout and state.autoPnB do
                    local curLiveX = PnB_getPX() or (skPos.x + 0.5)
                    local curLiveY = PnB_getPY() or (skPos.y + 0.5)
                    local list = (World and World.dropList and PnB_getDropList()) or dropsTable or {}
                    
                    -- Reset failedUntil agar drop di area stok langsung diambil tanpa terblokir cooldown
                    for _, d in ipairs(list) do
                        d.failedUntil = nil
                    end

                    for _, d in ipairs(list) do
                        if type(d.uid) == "number" and d.n > 0 and (d.id == state.selectedBlockId or blockSelIndex(d.id)) then
                            local dDistSk = math.sqrt((d.x - (skPos.x + 0.5))^2 + (d.y - (skPos.y + 0.5))^2)
                            local dDistPlayer = math.sqrt((d.x - curLiveX)^2 + (d.y - curLiveY)^2)
                            if dDistSk <= 2.5 or dDistPlayer <= 2.5 then
                                collectDropSync(d)
                            end
                        end
                    end
                    vacuumNearbyDrops()
                    local curStock = PnB_getItemCount(state.selectedBlockId)
                    if curStock >= 190 then break end
                    task.wait(0.08)
                end

                if updateStatusLabel then updateStatusLabel(string.format("📍 Balik ke Pos Berdiri (%d,%d)...", stPos.x, stPos.y)) end
                returnToStand(stPos.x, stPos.y, state.direction)
                anchorTileX = stPos.x
                anchorTileY = stPos.y
                safeAnchorX = getOptimalStandX(anchorTileX, state.direction)
                state.isRelocating = false
                task.wait(0.1)

                stock = PnB_getItemCount(state.selectedBlockId)
                if stock <= 0 and switchToNextSelectedBlock() then
                    stock = PnB_getItemCount(state.selectedBlockId)
                    sId = state.targetSeedId or sId
                end
                if stock <= 0 then
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    if updateStatusLabel then updateStatusLabel("📦 Stok di Pos Stok habis!") end
                    print("[PnB] Stok di Pos Stok kosong. Put and Break dihentikan.")
                    break
                end
            end

            if stock <= 0 then
                if updateStatusLabel then updateStatusLabel("Block habis di backpack!") end
                print("[PnB] Block habis di backpack!")
                state.autoPnB = false
                if updatePnBButton then updatePnBButton() end
                break
            end

            -- 🎒 Cek SEED (bukan blok): seed hasil break menumpuk di tas. Kalau penuh, drop seed baru tidak muat
            -- dan menumpuk di tanah. Normalnya Auto Drop Seed (Pos Drop) yang mengosongkan di ambang 195.
            -- Berhenti hanya kalau: seed sudah 200 (Auto Drop gagal/tertahan), atau seed >= ambang tapi Pos Drop belum diset.
            if sId then
                local seedNow = PnB_getItemCount(sId)
                local seedThr = state.seedDropThreshold or 195
                if seedNow >= 200 or (seedNow >= seedThr and not sPos) then
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    local why = sPos and "Auto Drop Seed tidak jalan" or "Pos Drop belum diset"
                    if updateStatusLabel then updateStatusLabel(string.format("🎒 Seed penuh (%d/200) - %s, berhenti!", seedNow, why)) end
                    print(string.format("[PnB] Seed id=%s = %d (ambang %d, %s). Berhenti supaya drop tidak menumpuk.", tostring(sId), seedNow, seedThr, why))
                    break
                end
            end

            if updatePickButton then updatePickButton() end

            local px = anchorTileX
            local py = anchorTileY
            local layer = getItemLayer(state.selectedBlockId)
            local targetWorld = (layer == "bg") and World.bg or World.fg

            if state.mode == "1-Tile" then
                local tx = px + dir
                local ty = py + state.offsetY

                -- 🛡️ 4. Build Permission & Lock Check:
                if not canBuildAt(tx, ty) then
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    if updateStatusLabel then updateStatusLabel("⛔ World/Area Terkunci (Tak Ada Akses)!") end
                    print("[PnB Shield] Area tile (" .. tx .. "," .. ty .. ") terkunci! Stop.")
                    break
                end

                -- 🛡️ Kalibrasi micro-posisi karakter agar tidak menabrak / overlap tile depan
                local optimalX = getOptimalStandX(anchorTileX, state.direction)
                local curLiveX = PnB_getPX() or optimalX
                if (state.direction == "Kanan" and curLiveX > anchorTileX + 0.45) or (state.direction == "Kiri" and curLiveX < anchorTileX + 0.55) then
                    alignToStand(anchorTileX, state.direction)
                end

                state.deferVacuumUntil = os.clock() + 15 -- tahan vacuum: ambil drop SETELAH blok hancur
                local currentB = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
                if currentB == 0 then
                    if updateStatusLabel then updateStatusLabel("Menaruh: " .. state.selectedBlockName .. " (" .. stock .. ")") end
                    local placed = placeTile(tx, ty, state.selectedBlockId)
                    if not placed then
                        consecutiveFails = consecutiveFails + 1
                        alignToStand(anchorTileX, state.direction)
                        task.wait(0.08)
                    else
                        consecutiveFails = 0
                    end
                else
                    consecutiveFails = 0
                end

                if consecutiveFails >= 5 then
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    if updateStatusLabel then updateStatusLabel("⛔ Gagal Menaruh Balok (Cek Izin / Isi Tas)!") end
                    print("[PnB Shield] 5x gagal menaruh balok di (" .. tx .. "," .. ty .. "). Stop.")
                    break
                end

                if updateStatusLabel then updateStatusLabel("Memukul balok di (" .. tx .. "," .. ty .. ")...") end
                breakTile(tx, ty, state.selectedBlockId)

                -- 3. Setelah blok hancur: ambil drop satu per satu, pastikan tidak ada yang mengambang
                collectDropsAfterBreak({{x = tx, y = ty}})
            elseif state.mode == "2-Far" then
                local far1X = px + (dir * 1)
                local far2X = px + (dir * 2)
                local targetY = py + state.offsetY

                -- 🛡️ 4. Build Permission & Lock Check for 2 tiles:
                if not canBuildAt(far1X, targetY) or not canBuildAt(far2X, targetY) then
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    if updateStatusLabel then updateStatusLabel("⛔ Area Terkunci (Tak Ada Akses)!") end
                    print("[PnB Shield] Area 2-Far terkunci! Stop.")
                    break
                end

                -- 🛡️ Pastikan posisi karakter tetap aman di safeAnchorX sebelum menaruh balok
                local curLiveX = PnB_getPX() or safeAnchorX
                if (dir == 1 and curLiveX > anchorTileX + 0.45) or (dir == -1 and curLiveX < anchorTileX + 0.55) then
                    local backKey = (curLiveX > safeAnchorX) and Enum.KeyCode.A or Enum.KeyCode.D
                    local retTimeout = os.clock() + 0.35
                    sendKeySafe(backKey, true)
                    while os.clock() < retTimeout do
                        local live = PnB_getPX() or safeAnchorX
                        if (backKey == Enum.KeyCode.A and live <= safeAnchorX + 0.05) or (backKey == Enum.KeyCode.D and live >= safeAnchorX - 0.05) then
                            break
                        end
                        task.wait(0.02)
                    end
                    sendKeySafe(backKey, false)
                    task.wait(0.03)
                end

                state.deferVacuumUntil = os.clock() + 15 -- tahan vacuum: ambil drop SETELAH kedua blok hancur
                -- 1. Taruh balok 1 & balok 2 (hanya jika kosong pada layernya)
                local b1 = targetWorld and targetWorld[targetY] and targetWorld[targetY][far1X] or 0
                if b1 == 0 and PnB_getItemCount(state.selectedBlockId) > 0 then
                    if updateStatusLabel then updateStatusLabel("Menaruh: " .. state.selectedBlockName .. " (" .. stock .. ")") end
                    local p1 = placeTile(far1X, targetY, state.selectedBlockId)
                    if not p1 then consecutiveFails = consecutiveFails + 1 else consecutiveFails = 0 end
                end

                local b2 = targetWorld and targetWorld[targetY] and targetWorld[targetY][far2X] or 0
                if b2 == 0 and PnB_getItemCount(state.selectedBlockId) > 0 then
                    local p2 = placeTile(far2X, targetY, state.selectedBlockId)
                    if not p2 then consecutiveFails = consecutiveFails + 1 else consecutiveFails = 0 end
                end

                if consecutiveFails >= 4 then
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    if updateStatusLabel then updateStatusLabel("⛔ Gagal Menaruh Balok (Area Terkunci)!") end
                    print("[PnB Shield] 4x gagal menaruh balok. Stop.")
                    break
                end

                -- 2. Pukul balok 1 & balok 2 secara paralel (Simultan)
                waitPlaceDebounce()
                if updateStatusLabel then updateStatusLabel("Memukul 2 balok di depan...") end
                local bpFist = refreshBackpackReference()
                if bpFist then bpFist:select(18) end

                local farTargets = {{x = far1X, y = targetY}, {x = far2X, y = targetY}}
                local farCycles = 0
                while farCycles < 40 and state.autoPnB do
                    local remainingFar = 0
                    for _, ft in ipairs(farTargets) do
                        if not state.autoPnB then break end
                        local curB = targetWorld and targetWorld[ft.y] and targetWorld[ft.y][ft.x] or 0
                        if curB ~= 0 then
                            remainingFar = remainingFar + 1
                            if World then
                                World.actAt = 0
                                World.punchReady = 0
                            end
                            safeHit(ft.x, ft.y, true)
                            if state.autoClaim then task.spawn(vacuumNearbyDrops) end
                            task.wait(math.max(0.06, state.punchDelay))
                        end
                    end
                    if remainingFar == 0 then break end
                    farCycles = farCycles + 1
                end

                ensureTilesBroken({{x = far1X, y = targetY}, {x = far2X, y = targetY}}, layer)

                -- 3. Klaim seluruh drop: Maju alami saat kedua tile kosong, lalu kembali ke anchor
                if state.autoClaim then
                    task.wait(0.04)

                    -- Bersihkan status failedUntil agar drop balok ke-2 langsung siap diambil
                    local dList = (World and World.dropList and PnB_getDropList()) or dropsTable
                    if dList then
                        for _, d in ipairs(dList) do
                            d.failedUntil = nil
                        end
                    end

                    -- Maju hanya kalau ada drop di tile far-2 (di luar jarak ambil). Tidak ada drop = tidak gerak.
                    local needStep = false
                    local pollEnd = os.clock() + 0.10
                    repeat
                        needStep = farDropPending(far2X, targetY)
                        if needStep then break end
                        task.wait(0.02)
                    until os.clock() >= pollEnd

                    -- Langkah maju menuju tile yang sekarang kosong untuk menyerap drop balok 2
                    local fwdKey = (dir == 1) and Enum.KeyCode.D or Enum.KeyCode.A
                    local backKey = (dir == 1) and Enum.KeyCode.A or Enum.KeyCode.D
                    local targetFwdX = safeAnchorX + (dir * 1.50)

                    if needStep then
                        local fwdTimeout = os.clock() + 0.40
                        sendKeySafe(fwdKey, true)
                        while os.clock() < fwdTimeout and state.autoPnB do
                            local live = PnB_getPX() or safeAnchorX
                            if dir == 1 and live >= targetFwdX then break end
                            if dir == -1 and live <= targetFwdX then break end
                            task.wait(0.02)
                        end
                        sendKeySafe(fwdKey, false)
                    end

                    -- Kedua blok sudah hancur: ambil drop satu per satu (balok 1 lalu balok 2), pastikan bersih
                    collectDropsAfterBreak({{x = far1X, y = targetY}, {x = far2X, y = targetY}})

                    -- Mundur kembali ke safeAnchorX sebelum balok ditaruh pada cycle berikutnya
                    if needStep then
                        returnToStand(anchorTileX, anchorTileY, state.direction)
                    end
                end
            else
                -- 🔲 Custom Mode (5x5 Tile Matrix Selector)
                local activeTiles = {}
                for key, active in pairs(state.customTiles) do
                    if active then
                        local sx, sy = string.match(key, "^([%-%d]+),([%-%d]+)$")
                        if sx and sy then
                            local dx = tonumber(sx)
                            local dy = tonumber(sy)
                            if dx and dy then
                                table.insert(activeTiles, {dx = dx, dy = dy, dist = math.sqrt(dx*dx + dy*dy)})
                            end
                        end
                    end
                end

                if #activeTiles == 0 then
                    if updateStatusLabel then updateStatusLabel("Pilih minimal 1 tile pada 5x5 Matrix!") end
                    task.wait(0.35)
                else
                    table.sort(activeTiles, function(a, b)
                        if a.dy ~= b.dy then return a.dy > b.dy end
                        return math.abs(a.dx) < math.abs(b.dx)
                    end)

                    local allAllowed = true
                    for _, t in ipairs(activeTiles) do
                        local tx = px + t.dx
                        local ty = py + t.dy
                        if not canBuildAt(tx, ty) or not canPunchAt(tx, ty) then
                            allAllowed = false
                            break
                        end
                    end

                    if not allAllowed then
                        state.autoPnB = false
                        if updatePnBButton then updatePnBButton() end
                        if updateStatusLabel then updateStatusLabel("⛔ Area Terkunci (Tak Ada Akses)!") end
                        break
                    end

                    local hasRight = false
                    local hasLeft = false
                    local needsSweep = false
                    local sweepDir = (state.direction == "Kiri") and -1 or 1

                    for _, t in ipairs(activeTiles) do
                        if t.dx > 0 and (t.dy == 0 or t.dy == -1) then hasRight = true end
                        if t.dx < 0 and (t.dy == 0 or t.dy == -1) then hasLeft = true end
                        if math.abs(t.dx) >= 2 then
                            needsSweep = true
                            sweepDir = (t.dx > 0) and 1 or -1
                        end
                    end

                    local targetAnchorX = anchorTileX + 0.50
                    if hasRight and not hasLeft then
                        targetAnchorX = anchorTileX + 0.35
                    elseif hasLeft and not hasRight then
                        targetAnchorX = anchorTileX + 0.65
                    end

                    local curLiveX = PnB_getPX() or targetAnchorX
                    -- Koreksi SATU ARAH seperti mode 1-Tile: geser hanya kalau badan menindih tile target.
                    -- (Toleransi simetris 0.12 bikin karakter overshoot -> koreksi balik -> bergerak tiap loop)
                    local needAlign: boolean
                    if hasRight and not hasLeft then
                        needAlign = curLiveX > anchorTileX + 0.45
                    elseif hasLeft and not hasRight then
                        needAlign = curLiveX < anchorTileX + 0.55
                    else
                        needAlign = math.abs(curLiveX - targetAnchorX) > 0.30
                    end
                    if needAlign then
                        local backKey = (curLiveX > targetAnchorX) and Enum.KeyCode.A or Enum.KeyCode.D
                        local retTimeout = os.clock() + 0.30
                        sendKeySafe(backKey, true)
                        while os.clock() < retTimeout do
                            local live = PnB_getPX() or targetAnchorX
                            if (backKey == Enum.KeyCode.A and live <= targetAnchorX + 0.05) or (backKey == Enum.KeyCode.D and live >= targetAnchorX - 0.05) then
                                break
                            end
                            task.wait(0.02)
                        end
                        sendKeySafe(backKey, false)
                        task.wait(0.02)
                    end

                    state.deferVacuumUntil = os.clock() + 20 -- tahan vacuum: ambil drop SETELAH semua blok hancur
                    -- ⚡ 1. TARUH BALOK TARGET SATU PER SATU
                    for _, t in ipairs(activeTiles) do
                        if not state.autoPnB then break end
                        local tx = px + t.dx
                        local ty = py + t.dy
                        local curB = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
                        if curB == 0 and PnB_getItemCount(state.selectedBlockId) > 0 then
                            if updateStatusLabel then updateStatusLabel("Menaruh: " .. state.selectedBlockName .. " (" .. stock .. ")") end
                            placeTile(tx, ty, state.selectedBlockId)
                        end
                    end

                    -- ⚡ 2. SETELAH SEMUA DITARUH, PUKUL SEMUA BALOK TARGET SECARA PARALEL (SIMULTAN)
                    waitPlaceDebounce()
                    local bpFist = refreshBackpackReference()
                    if bpFist then
                        bpFist:select(18) -- Fist
                    end

                    -- 🛡️ Pastikan debounce placedAt tetap bersih agar tidak ada penolakan pukulan dari engine
                    if World and World.placedAt then
                        pcall(function()
                            if World.placedAt.fg then table.clear(World.placedAt.fg) end
                            if World.placedAt.bg then table.clear(World.placedAt.bg) end
                        end)
                    end

                    local maxPunchCycles = 40
                    local punchCycles = 0
                    while punchCycles < maxPunchCycles and state.autoPnB do
                        local remainingBlocks = 0
                        for _, t in ipairs(activeTiles) do
                            if not state.autoPnB then break end
                            local tx = px + t.dx
                            local ty = py + t.dy
                            local curB = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
                            if curB ~= 0 then
                                remainingBlocks = remainingBlocks + 1
                                if World then
                                    World.actAt = 0
                                    World.punchReady = 0
                                end
                                local punchedOk = safeHit(tx, ty, true)

                                if state.autoClaim then
                                    task.spawn(vacuumNearbyDrops)
                                end

                                -- ⚡ Break Delay Snappy
                                task.wait(math.max(0.06, state.punchDelay))
                            end
                        end

                        if remainingBlocks == 0 then
                            break
                        end

                        punchCycles = punchCycles + 1
                    end

                    -- ⚡ 3. Semua blok sudah hancur: ambil drop satu per satu per tile, pastikan tidak ada yang mengambang
                    local brokenTiles = {}
                    for _, t in ipairs(activeTiles) do
                        table.insert(brokenTiles, {x = px + t.dx, y = py + t.dy})
                    end
                    ensureTilesBroken(brokenTiles, layer)
                    collectDropsAfterBreak(brokenTiles)
                end
            end

            task.wait(0.04 + (math.random(10, 25) / 1000))
        end

        sendKeySafe(Enum.KeyCode.A, false)
        sendKeySafe(Enum.KeyCode.D, false)
        state.deferVacuumUntil = 0
        state.autoPnB = false
        if updatePnBButton then updatePnBButton() end
        if updateStatusLabel then updateStatusLabel("Status: Berhenti (Idle)") end
        print("[PnB] Auto PnB dihentikan.")
    end)
end

startRejoinWatchdog = function()
    if state.rejoinThread then
        task.cancel(state.rejoinThread)
        state.rejoinThread = nil
    end

    if not state.autoRejoinWorld then return end

    state.rejoinThread = task.spawn(function()
        elevate()
        print("[PnB AutoRejoin] Watchdog Auto Rejoin & StandPos aktif.")

        local OUTSIDE_THRESHOLD = 6      -- detik di luar world sebelum rejoin
        local WARP_RETRY_EVERY = 8       -- detik antar percobaan warp
        local WARP_TIMEOUT = 90          -- detik maksimal per siklus rejoin
        local outsideSeconds = 0
        local idleInWorldSeconds = 0
        local resumeIntent = (state.autoPnB == true)
        local lastDebug = ""

        local function setRejoinUI(text: string)
            if rejoinStatusLabel then
                pcall(function() rejoinStatusLabel.Text = text end)
            end
        end

        local function releaseKeys()
            sendKeySafe(Enum.KeyCode.A, false)
            sendKeySafe(Enum.KeyCode.D, false)
        end

        -- Warp berulang sampai benar-benar berada di world target
        local function waitUntilInWorld(target: string, timeoutSec: number): boolean
            local deadline = os.clock() + timeoutSec
            local nextWarp = 0
            while os.clock() < deadline and state.autoRejoinWorld do
                if os.clock() >= nextWarp then
                    nextWarp = os.clock() + WARP_RETRY_EVERY
                    attemptWarpWorld(target)
                end
                task.wait(1.0)
                if isPlayerCurrentlyInTargetWorld(target) then
                    return true
                end
            end
            return false
        end

        -- Tunggu karakter & data world siap (posisi live tersedia)
        local function waitWorldLoaded(timeoutSec: number)
            local deadline = os.clock() + timeoutSec
            while os.clock() < deadline do
                local okPx, px = pcall(PnB_getPX)
                if okPx and px ~= nil and isPlayerInWorld() then
                    return true
                end
                task.wait(0.5)
            end
            return false
        end

        local function doRejoin(target: string): boolean
            state.isRejoining = true
            local ok, result = pcall(function()
                if updateStatusLabel then
                    updateStatusLabel(string.format("🔄 Rejoining world %s...", target))
                end
                setRejoinUI(string.format("Rejoin: %s ...", target))

                -- Hentikan worker lama + lepas tombol agar tidak tertahan
                if state.pnbThread then
                    task.cancel(state.pnbThread)
                    state.pnbThread = nil
                end
                releaseKeys()
                task.wait(1.5)

                -- 1. Warp sampai masuk world target
                if not waitUntilInWorld(target, WARP_TIMEOUT) then
                    print("[PnB AutoRejoin] Gagal masuk world dalam " .. WARP_TIMEOUT .. "s, akan dicoba lagi.")
                    return false
                end

                -- 2. Tunggu load, lalu bind ulang pointer engine
                waitWorldLoaded(12)
                task.wait(2.0)
                rehookWorldPointers()
                rebindEngineHooks()
                pcall(healByteNet, true)
                task.wait(0.5)

                -- 3. Jalan dari Spawn/Door ke StandPos (maks 3x coba)
                local stPos = state.standPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos)
                if stPos then
                    local curX, curY = getLivePos()
                    print(string.format("[PnB AutoRejoin] Masuk %s. Spawn: (%.1f, %.1f). Menuju StandPos: (%d, %d)...", target, curX, curY, stPos.x, stPos.y))
                    if updateStatusLabel then
                        updateStatusLabel(string.format("🚶 Menuju Pos Berdiri (%d, %d)...", stPos.x, stPos.y))
                    end
                    for _ = 1, 3 do
                        state.isWalkingToStand = true
                        local arrived = walkToTile(stPos.x, stPos.y, 15.0)
                        state.isWalkingToStand = false
                        if arrived then break end
                        task.wait(0.5)
                    end
                    releaseKeys()
                    task.wait(0.3)
                end
                return true
            end)
            state.isRejoining = false
            state.isWalkingToStand = false
            releaseKeys()
            if not ok then
                warn("[PnB AutoRejoin] Error saat rejoin: " .. tostring(result))
                return false
            end
            return result == true
        end

        while state.autoRejoinWorld do
            task.wait(1.0)
            if not state.autoRejoinWorld then break end

            local okTick, errTick = pcall(function()
                local inWorld = isPlayerInWorld()

                local dbg = inWorld and "IN" or "OUT"
                if dbg ~= lastDebug then
                    lastDebug = dbg
                    print(string.format("[PnB AutoRejoin] Status: %s | world=%s | autoPnB=%s | resume=%s",
                        dbg, tostring(state.savedWorldName), tostring(state.autoPnB), tostring(resumeIntent)))
                end

                if inWorld then
                    outsideSeconds = 0

                    if not state.isRejoining then
                        local currentW = getCurrentWorldName()
                        if currentW and #currentW > 0 then
                            state.savedWorldName = currentW
                            genv.PnB_SavedWorld = currentW
                            setRejoinUI(string.format("World: %s | auto-warp Door -> Stand", currentW))
                        end
                    end

                    -- Lacak niat user: bot sedang jalan = lanjutkan nanti setelah rejoin.
                    -- Listener WorldClosed/LeaveWorld menyetel autoPnB=false + wasRunningBeforeDisconnect.
                    if state.autoPnB then
                        resumeIntent = true
                        idleInWorldSeconds = 0
                        state.wasRunningBeforeDisconnect = false
                    elseif not state.isRejoining then
                        if state.wasRunningBeforeDisconnect then
                            resumeIntent = true
                        end
                        idleInWorldSeconds = idleInWorldSeconds + 1
                        local limit = state.wasRunningBeforeDisconnect and 20 or 10
                        if idleInWorldSeconds >= limit then
                            -- Berhenti sengaja (user stop / stok habis / staff) -> jangan auto-resume
                            resumeIntent = false
                            state.wasRunningBeforeDisconnect = false
                        end
                    end
                else
                    outsideSeconds = outsideSeconds + 1
                    idleInWorldSeconds = 0

                    -- Worker mungkin masih hidup saat keluar world
                    if state.autoPnB or state.wasRunningBeforeDisconnect then
                        resumeIntent = true
                    end

                    local targetWorld = state.savedWorldName or genv.PnB_SavedWorld
                    if outsideSeconds >= OUTSIDE_THRESHOLD and targetWorld and #targetWorld > 0 and not state.isRejoining then
                        print(string.format("[PnB AutoRejoin] Keluar dari world! Target: %s | resume=%s", targetWorld, tostring(resumeIntent)))

                        local rejoined = doRejoin(targetWorld)
                        if rejoined then
                            outsideSeconds = 0
                            state.wasRunningBeforeDisconnect = false
                            if resumeIntent and state.selectedBlockId then
                                print("[PnB AutoRejoin] Melanjutkan Auto PnB...")
                                state.autoPnB = true
                                if updatePnBButton then pcall(updatePnBButton) end
                                startPnBWorker()
                            else
                                if updateStatusLabel then updateStatusLabel("✅ Rejoin selesai (Idle)") end
                            end
                        else
                            -- coba lagi cepat, tanpa menunggu threshold penuh
                            outsideSeconds = math.max(0, OUTSIDE_THRESHOLD - 2)
                        end
                    end
                end
            end)

            if not okTick then
                warn("[PnB AutoRejoin] Error watchdog: " .. tostring(errTick))
                state.isRejoining = false
                state.isWalkingToStand = false
            end
        end
        print("[PnB AutoRejoin] Watchdog Rejoin dihentikan.")
    end)
end

state.walkTo = walkToTile
state.startWorker = startPnBWorker
state.rejoinWatchdog = startRejoinWatchdog

-- =========================================================================
-- 🖥️ USER INTERFACE (GUI) - versi minimalis
-- Hanya tampilan. Semua fungsi, state, dan alur worker tidak diubah.
-- =========================================================================

-- dipakai di luar blok UI (PnB_Actions / Cleanup)
local sg: any = nil
local modeBtn: any = nil
local dirBtn: any = nil
local applyModePreset: any = nil
local refreshMatrixUI: any = nil
local updateClaimButton: any = nil

do
    local UIS = game:GetService("UserInputService")
    local T = {
        bg = Color3.fromRGB(8, 13, 27), card = Color3.fromRGB(18, 30, 58), btn = Color3.fromRGB(27, 44, 82),
        line = Color3.fromRGB(34, 54, 96), text = Color3.fromRGB(226, 234, 248), sub = Color3.fromRGB(138, 154, 186),
        accent = Color3.fromRGB(59, 130, 246), blue = Color3.fromRGB(59, 130, 246), red = Color3.fromRGB(239, 68, 68),
        white = Color3.fromRGB(255, 255, 255),
    }
    local DEF: any = {
        Frame = {BorderSizePixel = 0, BackgroundColor3 = T.card},
        ScrollingFrame = {BorderSizePixel = 0, BackgroundTransparency = 1},
        TextLabel = {BackgroundTransparency = 1, TextColor3 = T.sub, Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left},
        TextButton = {BorderSizePixel = 0, BackgroundColor3 = T.btn, TextColor3 = T.text, Font = Enum.Font.GothamBold, TextSize = 11},
        TextBox = {BorderSizePixel = 0, BackgroundColor3 = T.btn, TextColor3 = T.text, PlaceholderColor3 = T.sub, Font = Enum.Font.GothamMedium, TextSize = 10},
    }

    -- urutan pembuatan = urutan tampil (LayoutOrder otomatis)
    local ord = 0
    local function mk(cls: string, parent: Instance, props: any?, rad: number?): any
        local o: any = Instance.new(cls)
        for k, v in pairs(DEF[cls] or {}) do o[k] = v end
        for k, v in pairs(props or {}) do o[k] = v end
        if o:IsA("GuiObject") and not (props and props.LayoutOrder) then
            ord += 1
            o.LayoutOrder = ord
        end
        if rad then
            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, rad)
            pcall(function() c.Parent = o end)
        end
        pcall(function() o.Parent = parent end)
        return o
    end
    local function stroke(o: any, col: Color3?): any
        local s = Instance.new("UIStroke")
        s.Color = col or T.line
        s.Thickness = 1
        pcall(function() s.Parent = o end)
        return s
    end
    local function vlist(o: any, gap: number, pad: number?)
        local l = Instance.new("UIListLayout")
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Padding = UDim.new(0, gap)
        l.Parent = o
        if pad then
            local p = Instance.new("UIPadding")
            p.PaddingTop, p.PaddingBottom = UDim.new(0, pad), UDim.new(0, pad)
            p.PaddingLeft, p.PaddingRight = UDim.new(0, pad), UDim.new(0, pad)
            p.Parent = o
        end
    end
    -- baris horizontal; ws = lebar proporsional tiap sel (jumlah 1)
    local function row(parent: Instance, h: number, ws: {number})
        local f = mk("Frame", parent, {Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1})
        local l = Instance.new("UIListLayout")
        l.FillDirection = Enum.FillDirection.Horizontal
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Padding = UDim.new(0, 4)
        l.Parent = f
        local n, i = #ws, 0
        return function(cls: string, props: any?, rad: number?): any
            i += 1
            local p: any = props or {}
            p.Size = UDim2.new(ws[i], -4 * (n - 1) * ws[i], 1, 0)
            return mk(cls, f, p, rad or 6)
        end
    end
    local function track(c: any) table.insert(state.connections, c) end
    local function isPress(i: any) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
    local function isMove(i: any) return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch end

    local function drawIcon(parent: Instance, id: number, px: number)
        pcall(function()
            if not ItemIcon then ensureItemIcon() end
            if ItemIcon and type(ItemIcon.new) == "function" and id and id > 0 then
                local ic = ItemIcon.new(parent, UDim2.fromOffset(px, px), 2)
                ItemIcon.set(ic, id)
                if ic then
                    local fr = (type(ic) == "table" and ic.frame) or (typeof(ic) == "Instance" and ic)
                    if fr then
                        fr.AnchorPoint = Vector2.new(0.5, 0.5)
                        fr.Position = UDim2.fromScale(0.5, 0.5)
                        fr.ZIndex = 4
                        fr.Visible = true
                    end
                    if type(ic) == "table" and ic.base then
                        ic.base.ZIndex = 4
                        ic.base.Visible = true
                    end
                end
            end
        end)
    end

    -- ---------- window (embedded di GROWBLOX HUB) ----------
    -- sg = overlay transparan di atas Hub (induk modal picker); dihancurkan saat PnB_Cleanup
    sg = Instance.new("Frame")
    sg.Name = "PnBOverlay"
    sg.BackgroundTransparency = 1
    sg.BorderSizePixel = 0
    sg.Active = false
    sg.Size = UDim2.fromScale(1, 1)
    sg.ZIndex = 60
    sg.Parent = Hub.gui

    local mainFrame = page
    local pill: any = nil
    -- pill lama tidak dipakai lagi (objek dummy supaya kode lama tetap jalan)
    local pillRestoreBtn = Instance.new("TextButton")
    local pillToggleBtn = Instance.new("TextButton")

    local statusLabel = mk("TextLabel", mainFrame, {Size = UDim2.new(1, -24, 0, 16), Position = UDim2.fromOffset(12, 6), Text = "Status: Idle (Siap)", TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd})
    updateStatusLabel = function(text: string)
        pcall(function()
            if statusLabel and statusLabel.Parent then statusLabel.Text = text end
        end)
    end
    genv.PnB_UpdateStatusFn = updateStatusLabel
    mk("Frame", mainFrame, {Position = UDim2.fromOffset(12, 26), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = T.line})

    local scrollFrame = mk("ScrollingFrame", mainFrame, {
        Name = "ScrollContainer", Size = UDim2.new(1, 0, 1, -30), Position = UDim2.fromOffset(0, 30),
        ScrollBarThickness = 3, ScrollBarImageColor3 = T.accent,
        ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.Never,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
    })
    do
        vlist(scrollFrame, 6)
        local p = Instance.new("UIPadding")
        p.PaddingTop, p.PaddingBottom = UDim.new(0, 6), UDim.new(0, 12)
        p.PaddingLeft, p.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
        p.Parent = scrollFrame
    end
    local function card(): any
        local c = mk("Frame", scrollFrame, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, 8)
        stroke(c)
        vlist(c, 4, 6)
        return c
    end

    -- ---------- pilih item ----------
    local function buildItemPickerSection()
        local pickBtn = mk("TextButton", scrollFrame, {Name = "PickItemButton", Size = UDim2.new(1, 0, 0, 36), Text = ""}, 8)
        local pickStroke = stroke(pickBtn)
        local iconContainer = mk("Frame", pickBtn, {Name = "IconSlot", Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(6, 3), BackgroundTransparency = 1, ZIndex = 3})
        local pickLabel = mk("TextLabel", pickBtn, {Name = "PickLabel", Size = UDim2.new(1, -46, 1, 0), Position = UDim2.fromOffset(42, 0), Text = "📦 Pilih Item (Block)", TextColor3 = T.text, Font = Enum.Font.GothamBold, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = Enum.TextXAlignment.Left})
    
        updatePickButton = function()
            elevate()
            ensureItemIcon()
            if state.selectedBlockId and state.selectedBlockName then
                syncActiveIntoList()
                local stock = PnB_getItemCount(state.selectedBlockId)
                local extra = (#state.selectedBlocks > 1) and string.format(" +%d block", #state.selectedBlocks - 1) or ""
                pickLabel.Text = string.format("%s (x%d)%s", state.selectedBlockName, stock, extra)
                pickStroke.Color = T.blue
                if iconContainer:GetAttribute("RenderedId") ~= state.selectedBlockId or #iconContainer:GetChildren() == 0 then
                    iconContainer:ClearAllChildren()
                    iconContainer:SetAttribute("RenderedId", state.selectedBlockId)
                    task.spawn(drawIcon, iconContainer, state.selectedBlockId, 26)
                end
            else
                pickLabel.Text = "📦 Pilih Item (Block)"
                pickStroke.Color = T.line
                iconContainer:ClearAllChildren()
                iconContainer:SetAttribute("RenderedId", nil)
            end
        end
    
        -- Auto-select item farmable stok terbanyak jika belum ada yang dipilih
        task.defer(function()
            local bp = refreshBackpackReference()
            if bp and not state.selectedBlockId then
                local slots = bp.slots or (type(bp) == "table" and bp)
                if slots then
                    local bestSlot = nil
                    for _, slot in pairs(slots) do
                        local id = slot and (slot.id or slot[1])
                        local cnt = slot and (slot.n or slot.count or slot[2]) or 0
                        if id and isPlaceableFarmableItem(id) and cnt > 0 then
                            local curBestCnt = bestSlot and (bestSlot.n or bestSlot.count or bestSlot[2] or 0) or 0
                            if not bestSlot or cnt > curBestCnt then
                                bestSlot = slot
                            end
                        end
                    end
                    if bestSlot then
                        local bId = bestSlot.id or bestSlot[1]
                        state.selectedBlockId = bId
                        local it = ItemDB and ItemDB[bId]
                        state.selectedBlockName = it and it.name or ("Item " .. bId)
                        applyBlockTilePolicy()
                        local matchSeed = findMatchingSeedId(bId)
                        state.targetSeedId = matchSeed
                        if genv.AutoBreakCustom then genv.AutoBreakCustom.TargetSeedID = matchSeed and tostring(matchSeed) or nil end
                        if seedIdInput then seedIdInput.Text = matchSeed and tostring(matchSeed) or "" end
                        if updateSeedUI then updateSeedUI() end
                        if updatePickButton then updatePickButton() end
                    end
                end
            end
        end)
    
            -- ---------- modal picker ----------
        pickerModal = mk("Frame", sg, {Name = "ItemPickerModal", Size = UDim2.fromOffset(260, 300), Position = UDim2.new(0, 300, 0.35, 0), BackgroundColor3 = T.bg, Active = true, Draggable = true, Visible = false}, 10)
        stroke(pickerModal)
        mk("TextLabel", pickerModal, {Size = UDim2.new(1, -70, 0, 30), Position = UDim2.fromOffset(10, 0), Text = "📦 Pilih Block (bisa banyak)", TextColor3 = T.text, Font = Enum.Font.GothamBold, TextSize = 12})
        local refreshBtn = mk("TextButton", pickerModal, {Size = UDim2.fromOffset(24, 22), Position = UDim2.new(1, -56, 0, 4), Text = "🔄", TextSize = 11}, 5)
        local modalCloseBtn = mk("TextButton", pickerModal, {Size = UDim2.fromOffset(24, 22), Position = UDim2.new(1, -30, 0, 4), Text = "✕", TextSize = 11}, 5)
        modalCloseBtn.MouseButton1Click:Connect(function() pickerModal.Visible = false end)
    
        searchBox = mk("TextBox", pickerModal, {Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 32), PlaceholderText = "🔍 Cari nama block / farmable...", Text = "", Font = Enum.Font.Gotham, TextSize = 11, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left}, 6)
        stroke(searchBox)
        local scroll = mk("ScrollingFrame", pickerModal, {Size = UDim2.new(1, -16, 1, -66), Position = UDim2.fromOffset(8, 62), ScrollBarThickness = 3, ScrollBarImageColor3 = T.accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new()})
        vlist(scroll, 4)
    
        populateBlockPicker = function(query: string?, forceHeal: boolean?)
            elevate()
            if not ItemDB then ensureItemDB() end
            if not ItemIcon then ensureItemIcon() end
    
            for _, child in ipairs(scroll:GetChildren()) do
                if child:IsA("TextButton") or child:IsA("TextLabel") or child:IsA("Frame") then child:Destroy() end
            end
    
            local q = query or (searchBox and searchBox.Text) or ""
            local cleanQuery = string.lower(q):gsub("%s+", "")
    
            local bp = refreshBackpackReference()
            -- 🩹 Self-heal: inventory kosong / tidak terbaca -> reset cache lalu pindai ulang
            do
                local function nSlots(t: any): number
                    local n = 0
                    if type(t) == "table" then
                        for _, sl in pairs(t) do
                            if type(sl) == "table" then n += 1 end
                        end
                    end
                    return n
                end
                local isEmpty = (not bp) or nSlots(bp.slots) == 0
                if isEmpty and (forceHeal == true or os.clock() - lastBagHeal > 30) then
                    lastBagHeal = os.clock()
                    backpack = nil
                    bp = refreshBackpackReference(true)
                end
            end
            local app = resolveAppContext()
            local bagStock, bagSlots, seenIds = {}, {}, {}
            local slotsArray = nil
            if bp and type(bp.slots) == "table" then
                slotsArray = bp.slots
            elseif app and app.inv and type(app.inv.slots) == "table" then
                slotsArray = app.inv.slots
            elseif World and World.backpackNow then
                local ok, b = pcall(debug.getupvalue, World.backpackNow, 1)
                if ok and type(b) == "table" and type(rawget(b, "slots")) == "table" then
                    slotsArray = rawget(b, "slots")
                end
            end
            if not slotsArray and bp then
                if type(rawget(bp, "slots")) == "table" then
                    slotsArray = rawget(bp, "slots")
                elseif type(bp.slots) == "table" then
                    slotsArray = bp.slots
                elseif type(bp) == "table" and #bp > 0 then
                    slotsArray = bp
                end
            end
    
            -- Fallback jika bp.slots belum ketemu lewat cara biasa
            if not slotsArray and invUI and invUI.current and invUI.current.onWear then
                pcall(function()
                    for _, up in pairs(safeGetUpvalues(invUI.current.onWear)) do
                        if type(up) == "table" and up.slots and up.capacity then
                            backpack = up
                            slotsArray = up.slots
                            break
                        end
                    end
                end)
            end
    
            if slotsArray then
                for _, slot in pairs(slotsArray) do
                    local id = slot and (slot.id or slot[1])
                    local cnt = slot and (slot.n or slot.count or slot[2]) or 0
                    if id and type(id) == "number" and id > 0 and cnt > 0 then
                        bagStock[id] = (bagStock[id] or 0) + cnt
                        if not seenIds[id] and isPlaceableFarmableItem(id) then
                            seenIds[id] = true
                            table.insert(bagSlots, id)
                        end
                    end
                end
            end
    
            -- Fallback: struktur slots tidak terbaca -> pakai inv:count(id) untuk tiap id farmable di ItemDB
            if #bagSlots == 0 and ItemDB and app and app.inv and type(app.inv.count) == "function" then
                local nowT = os.clock()
                if forceHeal == true or nowT - lastCountScan > 20 then
                    lastCountScan = nowT
                    cachedCountScan = {}
                    for id, it in pairs(ItemDB) do
                        if type(id) == "number" and type(it) == "table" and isPlaceableFarmableItem(id) then
                            local okc, cnt = pcall(function() return app.inv:count(id) end)
                            if okc and type(cnt) == "number" and cnt > 0 then
                                cachedCountScan[id] = cnt
                            end
                        end
                    end
                end
                for id, cnt in pairs(cachedCountScan) do
                    bagStock[id] = cnt
                    table.insert(bagSlots, id)
                end
            end

            local candidateList, addedIds = {}, {}
            local function addCandidate(id: number, inBagCount: number, fromDB: boolean)
                if not id or addedIds[id] then return end
                if not isPlaceableFarmableItem(id) and not fromDB then return end
                local it = ItemDB and ItemDB[id]
                local rawName = (it and it.name) or ("Item " .. id)
                local cleanName = removeColorAndSymbols(rawName):lower():gsub("%s+", "")
                local rawLower = string.lower(rawName):gsub("%s+", "")
                if cleanQuery ~= "" then
                    if not string.find(rawLower, cleanQuery, 1, true) and not string.find(cleanName, cleanQuery, 1, true) then return end
                end
                addedIds[id] = true
                table.insert(candidateList, {id = id, item = it, name = rawName, count = inBagCount, isBg = it and it.background == true, fromDB = fromDB == true})
            end
    
            -- 1. item aktif di paling atas, 2. item farmable dari tas
            syncActiveIntoList()
            if state.selectedBlockId then addCandidate(state.selectedBlockId, bagStock[state.selectedBlockId] or PnB_getItemCount(state.selectedBlockId), false) end
            for _, b in ipairs(state.selectedBlocks) do addCandidate(b.id, bagStock[b.id] or 0, false) end
            for _, id in ipairs(bagSlots) do addCandidate(id, bagStock[id] or 0, false) end
            table.sort(candidateList, function(a, b)
                if a.id == state.selectedBlockId then return true end
                if b.id == state.selectedBlockId then return false end
                local ia, ib = blockSelIndex(a.id), blockSelIndex(b.id)
                if (ia ~= nil) ~= (ib ~= nil) then return ia ~= nil end
                if ia and ib then return ia < ib end
                return a.count > b.count
            end)
    
            -- 3. pencarian ke database ItemDB
            if cleanQuery ~= "" and ItemDB then
                local dbMatches = {}
                for id, it in pairs(ItemDB) do
                    if type(id) == "number" and type(it) == "table" and it.name and not addedIds[id] then
                        if isPlaceableFarmableItem(id) then
                            local rawName = it.name
                            local cleanName = removeColorAndSymbols(rawName):lower():gsub("%s+", "")
                            local rawLower = string.lower(rawName):gsub("%s+", "")
                            if string.find(rawLower, cleanQuery, 1, true) or string.find(cleanName, cleanQuery, 1, true) then
                                table.insert(dbMatches, id)
                                if #dbMatches >= 30 then break end
                            end
                        end
                    end
                end
                table.sort(dbMatches)
                for _, id in ipairs(dbMatches) do addCandidate(id, bagStock[id] or 0, true) end
            end
    
            -- 🛡️ GUARANTEED SAFETY-NET: Jika tas memiliki item non-seed/non-tool apapun, wajib ditampilkan!
            if #candidateList == 0 and slotsArray and cleanQuery == "" then
                for _, slot in pairs(slotsArray) do
                    local id = slot and (slot.id or slot[1])
                    local cnt = slot and (slot.n or slot.count or slot[2]) or 0
                    if id and type(id) == "number" and id > 0 and cnt > 0 and id ~= 18 and id ~= 32 and not addedIds[id] then
                        local it = ItemDB and ItemDB[id]
                        local rawName = (it and it.name) or ("Item " .. id)
                        if not string.find(string.lower(rawName), "seed") then
                            addedIds[id] = true
                            table.insert(candidateList, {id = id, item = it, name = rawName, count = cnt, isBg = it and it.background == true, fromDB = false})
                        end
                    end
                end
            end
    
            -- 🌟 Fallback ItemDB Default jika tas kosong dan pencarian kosong: Tampilkan block populer agar pemain bisa memilih sebelum ambil stok
            if #candidateList == 0 and cleanQuery == "" and ItemDB then
                local popularBlockIds = {2, 4, 10, 12, 14, 20, 26, 30, 48, 102, 106, 108, 148, 150}
                for _, pId in ipairs(popularBlockIds) do
                    if ItemDB[pId] and not addedIds[pId] then
                        addCandidate(pId, bagStock[pId] or 0, true)
                    end
                end
            end
    
            if #candidateList == 0 then
                mk("TextLabel", scroll, {Size = UDim2.new(1, 0, 0, 48), Text = if cleanQuery == "" then "🎒 Tas tidak memiliki block farmable!\n(Beli / ambil block dari stok lalu klik 🔄)" else ("🔍 Tidak ada block cocok dengan '" .. q .. "'"), TextWrapped = true})
                return
            end
    
            if #candidateList == 0 and cleanQuery == "" then
                local nS = 0
                if slotsArray then
                    for _, sl in pairs(slotsArray) do
                        if type(sl) == "table" then nS += 1 end
                    end
                end
                mk("TextLabel", scroll, {
                    Size = UDim2.new(1, 0, 0, 84),
                    Text = string.format("⚠ Inventory belum terbaca / tidak ada block.\nWorld: %s  |  App: %s  |  Slot: %d\nTekan 🔄 untuk memindai ulang.", World and "ok" or "TIDAK", resolveAppContext() and "ok" or "TIDAK", nS),
                    TextColor3 = T.sub, TextSize = 10, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center,
                })
            end
            for _, c in ipairs(candidateList) do
              pcall(function()
                local id, itemName, count = c.id, c.name, c.count
                local selIdx = blockSelIndex(id)
                local sel = selIdx ~= nil
                local itemBtn = mk("TextButton", scroll, {Name = "Item_" .. id, Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = sel and Color3.fromRGB(30, 52, 98) or T.card, Text = ""}, 6)
                if sel then stroke(itemBtn, T.blue) end
                local iconF = mk("Frame", itemBtn, {Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(5, 4), BackgroundTransparency = 1, ZIndex = 3})
                task.spawn(drawIcon, iconF, id, 24) -- async: ikon tidak boleh memblokir pembuatan baris
                mk("TextLabel", itemBtn, {Name = "ItemNameLabel", Size = UDim2.new(1, -125, 1, 0), Position = UDim2.fromOffset(36, 0), Text = (sel and (string.format("%s%d ", id == state.selectedBlockId and "▶" or "✓", selIdx)) or "") .. itemName, TextColor3 = count > 0 and T.text or T.sub, Font = Enum.Font.GothamMedium, TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd})
                mk("TextLabel", itemBtn, {
                    Size = UDim2.fromOffset(28, 16), Position = UDim2.new(1, -78, 0.5, -8), Text = c.isBg and "BG" or "BLK",
                    TextColor3 = c.isBg and Color3.fromRGB(192, 132, 252) or Color3.fromRGB(56, 189, 248),
                    BackgroundTransparency = 0, BackgroundColor3 = c.isBg and Color3.fromRGB(48, 28, 64) or Color3.fromRGB(24, 44, 64),
                    Font = Enum.Font.GothamBold, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center,
                }, 4)
                mk("TextLabel", itemBtn, {
                    Name = "ItemCountLabel", Size = UDim2.fromOffset(42, 34), Position = UDim2.new(1, -46, 0, 0),
                    Text = if c.fromDB then "DB" else ("x" .. count),
                    TextColor3 = if c.fromDB then T.sub elseif count > 0 then Color3.fromRGB(34, 197, 94) else T.red,
                    Font = Enum.Font.GothamBold, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right,
                })
                pcall(function()
                    itemBtn.MouseButton1Click:Connect(function()
                        -- klik = pilih / batal pilih (bisa banyak). Modal tetap terbuka, tutup dengan ✕
                        local keepPos = scroll.CanvasPosition
                        toggleSelectedBlock(id, itemName)
                        populateBlockPicker(searchBox and searchBox.Text or "")
                        task.defer(function() pcall(function() scroll.CanvasPosition = keepPos end) end)
                    end)
                end)
              end)
            end
        end
    
        searchBox:GetPropertyChangedSignal("Text"):Connect(function() populateBlockPicker(searchBox.Text) end)
        refreshBtn.MouseButton1Click:Connect(function()
            elevate()
            refreshBackpackReference(true)
            populateBlockPicker(searchBox and searchBox.Text or "", true)
        end)
    
        -- Auto sync jika modal picker sedang terbuka
        task.spawn(function()
            while sg and sg.Parent do
                task.wait(3.0)
                if pickerModal and pickerModal.Visible and populateBlockPicker and not searchBox:IsFocused() then
                    -- ⚡ bangun ulang daftar HANYA kalau isi tas / pilihan berubah (dulu tiap 2 detik = berat)
                    local parts = {tostring(state.selectedBlockId)}
                    for _, b in ipairs(state.selectedBlocks) do
                        table.insert(parts, b.id .. ":" .. PnB_getItemCount(b.id))
                    end
                    local bpNow = backpack
                    if bpNow and type(bpNow.slots) == "table" then
                        for _, sl in pairs(bpNow.slots) do
                            if type(sl) == "table" then
                                table.insert(parts, tostring(sl.id or sl[1]) .. "x" .. tostring(sl.n or sl.count or sl[2]))
                            end
                        end
                    end
                    local sig = table.concat(parts, ",")
                    if sig ~= lastPickerSig then
                        lastPickerSig = sig
                        populateBlockPicker(searchBox and searchBox.Text or "")
                    end
                end
                if updatePickButton then updatePickButton() end
            end
        end)
    
        pickBtn.MouseButton1Click:Connect(function()
            elevate()
            pickerModal.Visible = not pickerModal.Visible
            if pickerModal.Visible then
                local hubWin = Hub.window
                local cam = workspace.CurrentCamera
                local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
                local mx = hubWin.AbsolutePosition.X + hubWin.AbsoluteSize.X + 8
                if mx + 260 > vp.X then mx = math.max(4, hubWin.AbsolutePosition.X - 268) end
                pickerModal.Position = UDim2.fromOffset(mx, math.max(4, hubWin.AbsolutePosition.Y))
                refreshBackpackReference()
                lastPickerSig = nil
                populateBlockPicker(searchBox and searchBox.Text or "")
            end
        end)
    end
    buildItemPickerSection()


    -- ---------- START & CLAIM (satu baris) ----------
    local function buildControlButtonsSection()
        local cell = row(scrollFrame, 32, {1})
        local pnbBtn = cell("TextButton", {Name = "AutoPnBButton", Text = "▶ START PnB", TextSize = 12}, 8)
    
        updatePnBButton = function()
            pnbBtn.Text = state.autoPnB and "⏹ STOP PnB" or "▶ START PnB"
            pnbBtn.BackgroundColor3 = state.autoPnB and Color3.fromRGB(34, 197, 94) or T.btn
            pnbBtn.TextColor3 = state.autoPnB and T.white or T.text
            if pillToggleBtn then
                pillToggleBtn.Text = state.autoPnB and "⏹ STOP" or "▶ START"
                pillToggleBtn.BackgroundColor3 = state.autoPnB and Color3.fromRGB(239, 68, 68) or Color3.fromRGB(34, 197, 94)
            end
            if pillRestoreBtn then
                pillRestoreBtn.Text = state.autoPnB and "🧱 PnB [RUN] ↗" or "🧱 PnB [IDLE] ↗"
            end
        end
        updateClaimButton = function() end -- Auto Claim selalu aktif, tidak ada tombol
    
        local function togglePnB()
            elevate()
            if not state.selectedBlockId then
                updateStatusLabel("Pilih item block terlebih dahulu!")
                if pill and pill.Visible then
                    pill.Visible = false
                    mainFrame.Visible = true
                end
                pickerModal.Visible = true
                refreshBackpackReference()
                populateBlockPicker()
                return
            end
            state.autoPnB = not state.autoPnB
            updatePnBButton()
            if state.autoPnB then
                if standXInput and standYInput then
                    local sx = tonumber(standXInput.Text)
                    local sy = tonumber(standYInput.Text)
                    if sx and sy then
                        state.standPos = {x = math.floor(sx), y = math.floor(sy)}
                        if genv.AutoBreakCustom then genv.AutoBreakCustom.StandPos = state.standPos end
                    end
                end
                if stockXInput and stockYInput then
                    local sx = tonumber(stockXInput.Text)
                    local sy = tonumber(stockYInput.Text)
                    if sx and sy then
                        state.stockPos = {x = math.floor(sx), y = math.floor(sy)}
                        if genv.AutoBreakCustom then genv.AutoBreakCustom.StockPos = state.stockPos end
                    end
                end
                if seedXInput and seedYInput then
                    local sx = tonumber(seedXInput.Text)
                    local sy = tonumber(seedYInput.Text)
                    if sx and sy then
                        state.seedDropPos = {x = math.floor(sx), y = math.floor(sy)}
                        if genv.AutoBreakCustom then genv.AutoBreakCustom.SeedDropPos = state.seedDropPos end
                    end
                end
                startPnBWorker()
            else
                if state.pnbThread then
                    task.cancel(state.pnbThread)
                    state.pnbThread = nil
                end
                updateStatusLabel("Status: Berhenti (Idle)")
            end
        end
    
        pnbBtn.MouseButton1Click:Connect(togglePnB)
        pillToggleBtn.MouseButton1Click:Connect(togglePnB)
    
    end
    buildControlButtonsSection()


    -- ---------- POSISI (di atas grid): Berdiri, Door, Stok, Drop Seed ----------
    local function buildPositionControlsSection()
        local function getAccurateTilePos(): (number, number)
            local curX = PnB_getPX() or 0
            local curY = PnB_getPY() or 0
            return math.floor(curX), math.floor(curY)
        end
    
        local posCard = card()
        local function posRow(text: string, col: Color3, pos: any, id: string?)
            local c = row(posCard, 22, id and {0.32, 0.17, 0.17, 0.34} or {0.40, 0.30, 0.30})
            local b = c("TextButton", {Text = text, BackgroundColor3 = col, TextColor3 = T.white, TextSize = 10}, 5)
            local x = c("TextBox", {PlaceholderText = "X", Text = pos and tostring(pos.x) or ""}, 5)
            local y = c("TextBox", {PlaceholderText = "Y", Text = pos and tostring(pos.y) or ""}, 5)
            local i = id and c("TextBox", {PlaceholderText = "Seed ID", Text = id}, 5)
            return b, x, y, i
        end
    
        local standBtn, stockBtn, seedDropBtn
        standBtn, standXInput, standYInput = posRow("📍 Set Berdiri", Color3.fromRGB(88, 66, 150), state.standPos)
        stockBtn, stockXInput, stockYInput = posRow("📦 Set Stok", Color3.fromRGB(170, 95, 25), state.stockPos)
        seedDropBtn, seedXInput, seedYInput, seedIdInput = posRow("🌱 Set Drop", Color3.fromRGB(40, 120, 70), state.seedDropPos,
            tostring(state.targetSeedId or (genv.AutoBreakCustom and genv.AutoBreakCustom.TargetSeedID) or ""))
        local seedPosLabel = mk("TextLabel", posCard, {Size = UDim2.new(1, 0, 0, 14), TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd})

        -- Sisi Pos Stok relatif Pos Berdiri (menentukan arah isi otomatis saat Set Berdiri)
        local sideCell = row(posCard, 22, {1})
        local sideBtn = sideCell("TextButton", {Text = "", BackgroundColor3 = T.btn, TextColor3 = T.white, TextSize = 10}, 5)
        local function updateSideBtn()
            sideBtn.Text = (state.stockSide == "Kiri")
                and "↔ Stok di KIRI  (Stok x-2 | Seed x+2)"
                or "↔ Stok di KANAN  (Stok x+2 | Seed x-2)"
        end
        state.refreshSide = updateSideBtn
        updateSideBtn()
        sideBtn.MouseButton1Click:Connect(function()
            elevate()
            state.stockSide = (state.stockSide == "Kiri") and "Kanan" or "Kiri"
            updateSideBtn()
            if state.standPos then applyStandOffsets(state.standPos.x, state.standPos.y) end
        end)
    
        local function sync(p: any, xb: any, yb: any)
            if p and xb and yb then
                if not xb:IsFocused() then xb.Text = tostring(p.x) end
                if not yb:IsFocused() then yb.Text = tostring(p.y) end
            end
        end
        updateSeedUI = function()
            local ab = genv.AutoBreakCustom
            local sp = state.seedDropPos or (ab and ab.SeedDropPos)
            local sId = state.targetSeedId or (ab and ab.TargetSeedID)
            local seedName = (sId and ItemDB and ItemDB[tonumber(sId)]) and (" (" .. removeColorAndSymbols(ItemDB[tonumber(sId)].name) .. ")") or ""
            if sp then
                seedPosLabel.Text = string.format("Seed%s | auto-drop tas >= %d", seedName, state.seedDropThreshold or 195)
                sync(sp, seedXInput, seedYInput)
            else
                seedPosLabel.Text = "Drop Seed: belum diatur (ketik X,Y / klik Set)"
            end
        end
        updatePosUI = function()
            local ab = genv.AutoBreakCustom
            sync(state.standPos or (ab and ab.StandPos), standXInput, standYInput)
            sync(state.stockPos or (ab and ab.StockPos), stockXInput, stockYInput)
        end
        updateSeedUI()
        updatePosUI()
    
        -- tombol = posisi karakter sekarang; ketik X,Y = posisi manual
        local function bindPos(b: any, xb: any, yb: any, sKey: string, abKey: string, refresh: () -> ())
            local function apply(x: number, y: number)
                state[sKey] = {x = x, y = y}
                if genv.AutoBreakCustom then genv.AutoBreakCustom[abKey] = state[sKey] end
                if sKey == "standPos" then
                    applyStandOffsets(x, y)
                end
                refresh()
            end
            b.MouseButton1Click:Connect(function()
                elevate()
                apply(getAccurateTilePos())
            end)
            local function manual()
                elevate()
                local nx, ny = tonumber(xb.Text), tonumber(yb.Text)
                if nx and ny then apply(math.floor(nx), math.floor(ny)) end
            end
            xb.FocusLost:Connect(manual)
            yb.FocusLost:Connect(manual)
        end
        bindPos(standBtn, standXInput, standYInput, "standPos", "StandPos", updatePosUI)
        bindPos(stockBtn, stockXInput, stockYInput, "stockPos", "StockPos", updatePosUI)
        bindPos(seedDropBtn, seedXInput, seedYInput, "seedDropPos", "SeedDropPos", updateSeedUI)
    
        seedIdInput.FocusLost:Connect(function()
            elevate()
            local val = seedIdInput.Text
            state.targetSeedId = tonumber(val)
            if genv.AutoBreakCustom then genv.AutoBreakCustom.TargetSeedID = val end
            updateSeedUI()
        end)
    end
    buildPositionControlsSection()


    -- ---------- ARAH & MODE ----------
    local function buildDirectionAndMatrixSection()
        local PNB_MODES = {"1-Tile", "2-Far", "3-Block", "6-Block", "Custom"}
        local function dirText(): string
            return (state.direction == "Kiri") and "Arah: ◀ Kiri" or "Arah: Kanan ▶"
        end
        applyModePreset = function()
            local dirNum = (state.direction == "Kiri") and -1 or 1
            if state.mode == "3-Block" then
                state.customTiles = {[dirNum .. ",0"] = true, [dirNum .. ",-1"] = true, [dirNum .. ",-2"] = true}
            elseif state.mode == "6-Block" then
                state.customTiles = {
                    [dirNum .. ",0"] = true, [dirNum .. ",-1"] = true, [dirNum .. ",-2"] = true,
                    [(dirNum * 2) .. ",0"] = true, [(dirNum * 2) .. ",-1"] = true, [(dirNum * 2) .. ",-2"] = true,
                }
            end
        end
    
        local dm = row(scrollFrame, 26, {0.5, 0.5})
        dirBtn = dm("TextButton", {Text = dirText(), TextColor3 = T.text, Font = Enum.Font.GothamMedium})
        modeBtn = dm("TextButton", {Text = "Mode: " .. state.mode, TextColor3 = T.text, Font = Enum.Font.GothamMedium})
    
        dirBtn.MouseButton1Click:Connect(function()
            elevate()
            state.direction = (state.direction == "Kanan") and "Kiri" or "Kanan"
            dirBtn.Text = dirText()
            applyModePreset()
            refreshMatrixUI()
        end)
        modeBtn.MouseButton1Click:Connect(function()
            elevate()
            local curIdx = 1
            for idx, m in ipairs(PNB_MODES) do
                if state.mode == m then curIdx = idx; break end
            end
            state.mode = PNB_MODES[(curIdx % #PNB_MODES) + 1]
            modeBtn.Text = "Mode: " .. state.mode
            applyModePreset()
            refreshMatrixUI()
        end)
    
        -- ---------- GRID TILE 3x3 ----------
        local grid = mk("Frame", scrollFrame, {Name = "MatrixContainer", Size = UDim2.new(1, 0, 0, 110), BackgroundTransparency = 1})
        do
            local gl = Instance.new("UIGridLayout")
            gl.CellSize = UDim2.new(1 / 3, -3, 0, 34)
            gl.CellPadding = UDim2.fromOffset(4, 4)
            gl.SortOrder = Enum.SortOrder.LayoutOrder
            gl.Parent = grid
        end
        local cellButtons: {[string]: any} = {}
        local cellDefaultLabels: {[string]: string} = {
            ["-1,-2"] = "Kiri\nAtas", ["0,-2"] = "Tengah\nAtas", ["1,-2"] = "Kanan\nAtas",
            ["-1,-1"] = "Kiri\nTengah", ["0,-1"] = "👤 Badan\n(Non-Solid)", ["1,-1"] = "Kanan\nTengah",
            ["-1,0"] = "Kiri\nBawah", ["0,0"] = "👤 Kaki\n(Non-Solid)", ["1,0"] = "Kanan\nBawah",
        }
        refreshMatrixUI = function()
            for key, btn in pairs(cellButtons) do
                local nonSolid = key == "0,-1" or key == "0,0"
                if state.customTiles[key] then
                    btn.BackgroundColor3 = Color3.fromRGB(16, 185, 129)
                    btn.Text = "✓"
                    btn.TextColor3 = T.white
                    btn.TextSize = 16
                else
                    btn.BackgroundColor3 = nonSolid and Color3.fromRGB(20, 34, 66) or T.btn
                    btn.Text = cellDefaultLabels[key] or ""
                    btn.TextColor3 = nonSolid and Color3.fromRGB(130, 175, 220) or T.sub
                    btn.TextSize = nonSolid and 9 or 10
                end
            end
        end
        state.matrixRefresh = refreshMatrixUI
        for _, key in ipairs({"-1,-2", "0,-2", "1,-2", "-1,-1", "0,-1", "1,-1", "-1,0", "0,0", "1,0"}) do
            local b = mk("TextButton", grid, {Name = "Tile_" .. key}, 6)
            b.MouseButton1Click:Connect(function()
                elevate()
                state.customTiles[key] = not state.customTiles[key]
                if not state.customTiles[key] then state.customTiles[key] = nil end
                state.mode = "Custom (1-Blok)"
                if modeBtn then modeBtn.Text = "Mode: Custom (1-Blok)" end
                refreshMatrixUI()
            end)
            cellButtons[key] = b
        end
        refreshMatrixUI()
    
        -- ---------- PRESET ----------
        local pc = row(scrollFrame, 24, {0.2, 0.2, 0.2, 0.2, 0.2})
        for _, p in ipairs({
            {"Kanan", {"1,0", "1,-1"}, "Kanan"},
            {"Kiri", {"-1,0", "-1,-1"}, "Kiri"},
            {"Atas", {"-1,-2", "0,-2", "1,-2"}},
            {"6-Tile", {"-1,-2", "0,-2", "1,-2", "1,-1", "1,0", "-1,-1"}},
            {"Reset"},
        }) do
            pc("TextButton", {Name = "Preset_" .. p[1], Text = p[1], TextSize = 9}, 6).MouseButton1Click:Connect(function()
                elevate()
                table.clear(state.customTiles)
                if p[2] then
                    for _, k in ipairs(p[2]) do state.customTiles[k] = true end
                    if p[3] then
                        state.direction = p[3]
                        dirBtn.Text = dirText()
                    end
                    state.mode = "Custom (1-Blok)"
                    modeBtn.Text = "Mode: Custom (1-Blok)"
                end
                refreshMatrixUI()
            end)
        end
        state.refreshDirMode = function()
            dirBtn.Text = dirText()
            modeBtn.Text = "Mode: " .. tostring(state.mode)
            if refreshMatrixUI then refreshMatrixUI() end
        end
    end
    buildDirectionAndMatrixSection()


    -- ---------- KECEPATAN PUKUL ----------
    local function buildSpeedAndRejoinSection()
        local speedCard = card()
        local sp1 = row(speedCard, 20, {0.25, 0.25, 0.25, 0.25})
        local sp2 = row(speedCard, 22, {0.12, 0.76, 0.12})
        local spMinus = sp2("TextButton", {Text = "−", TextSize = 13}, 5)
        local speedValLabel = sp2("TextLabel", {TextColor3 = Color3.fromRGB(56, 189, 248), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center}, 0)
        speedValLabel.BackgroundTransparency = 1
        local spPlus = sp2("TextButton", {Text = "+", TextSize = 13}, 5)
    
        local function updateSpeedLabel()
            local d = state.punchDelay
            state.placeDelay = math.clamp(d + 0.02, 0.10, 0.22)
            local note = if d <= 0.10 then "Super Cepat" elseif d <= 0.14 then "Cepat" elseif d <= 0.18 then "Normal" else "Aman"
            speedValLabel.Text = string.format("Break Delay: %.2fs (%s)", d, note)
        end
        for _, p in ipairs({{"⚡ 0.10s", 0.10}, {"🚀 0.14s", 0.14}, {"🎯 0.18s", 0.18}, {"🛡️ 0.24s", 0.24}}) do
            sp1("TextButton", {Text = p[1], TextSize = 9, Font = Enum.Font.GothamMedium}, 5).MouseButton1Click:Connect(function()
                elevate()
                state.punchDelay = p[2]
                updateSpeedLabel()
            end)
        end
        spMinus.MouseButton1Click:Connect(function()
            elevate()
            state.punchDelay = math.max(0.06, state.punchDelay - 0.02)
            updateSpeedLabel()
        end)
        spPlus.MouseButton1Click:Connect(function()
            elevate()
            state.punchDelay = math.min(0.40, state.punchDelay + 0.02)
            updateSpeedLabel()
        end)
        updateSpeedLabel()
    
        state.refreshSpeed = updateSpeedLabel
        -- ---------- AUTO REJOIN ----------
        local rejoinToggleBtn = mk("TextButton", scrollFrame, {Size = UDim2.new(1, 0, 0, 24), TextSize = 10}, 6)
        rejoinStatusLabel = mk("TextLabel", scrollFrame, {Size = UDim2.new(1, 0, 0, 14), TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd})
        local function updateRejoinUI()
            rejoinToggleBtn.Text = state.autoRejoinWorld and "🔄 Auto Rejoin & Resume: ON" or "🔄 Auto Rejoin & Resume: OFF"
            rejoinToggleBtn.BackgroundColor3 = state.autoRejoinWorld and Color3.fromRGB(38, 166, 91) or T.btn
            rejoinToggleBtn.TextColor3 = state.autoRejoinWorld and T.white or T.text
            rejoinStatusLabel.Text = string.format("World: %s | warp Door -> Stand", state.savedWorldName or "---")
        end
        state.refreshRejoin = updateRejoinUI
        updateRejoinUI()
        rejoinToggleBtn.MouseButton1Click:Connect(function()
            elevate()
            state.autoRejoinWorld = not state.autoRejoinWorld
            local wName = getCurrentWorldName()
            if wName and #wName > 0 then state.savedWorldName = wName end
            updateRejoinUI()
            if state.autoRejoinWorld then
                if startRejoinWatchdog then startRejoinWatchdog() end
            elseif state.rejoinThread then
                task.cancel(state.rejoinThread)
                state.rejoinThread = nil
            end
        end)
    end
    buildSpeedAndRejoinSection()


    mk("TextLabel", scrollFrame, {Size = UDim2.new(1, 0, 0, 14), Text = "🛡️ Shield: Anti-AFK (20m) + Anti-Staff", TextColor3 = Color3.fromRGB(52, 211, 153), TextSize = 9, TextXAlignment = Enum.TextXAlignment.Center})

    -- pill ikut status
    task.spawn(function()
        while sg and sg.Parent do
            if pillRestoreBtn and pillRestoreBtn.Parent then
                pillRestoreBtn.Text = state.autoPnB and "🧱 PnB [RUN] ↗" or "🧱 PnB [IDLE] ↗"
            end
            if pillToggleBtn and pillToggleBtn.Parent then
                pillToggleBtn.Text = state.autoPnB and "⏹ STOP" or "▶ START"
                pillToggleBtn.BackgroundColor3 = state.autoPnB and Color3.fromRGB(239, 68, 68) or Color3.fromRGB(34, 197, 94)
            end
            task.wait(0.5)
        end
    end)
end

-- Action helpers untuk testing dan integrasi programmatic
genv.PnB_Actions = {
    selectBlock = function(id: number)
        local meta = ItemDB[id]
        if meta then
            state.selectedBlockId = id
            state.selectedBlockName = meta.name
            applyBlockTilePolicy()
            if updatePickButton then updatePickButton() end
            return true
        end
        return false
    end,
    setMode = function(m: string)
        if m == "1-Tile" or m == "2-Far" or m == "3-Block" or m == "6-Block" or m == "Custom" or m == "Custom (1-Blok)" then
            state.mode = m
            if applyModePreset then applyModePreset() end
            if refreshMatrixUI then refreshMatrixUI() end
            if modeBtn then modeBtn.Text = "Mode: " .. m end
            return true
        end
        return false
    end,
    setDirection = function(d: string)
        if d == "Kanan" or d == "Kiri" then
            state.direction = d
            if dirBtn then dirBtn.Text = (d == "Kanan") and "Arah: Kanan ▶" or "Arah: ◀ Kiri" end
            return true
        end
        return false
    end,
    setCustomTile = function(dx: number, dy: number, enabled: boolean)
        local key = dx .. "," .. dy
        if enabled then
            state.customTiles[key] = true
        else
            state.customTiles[key] = nil
        end
        refreshMatrixUI()
        return true
    end,
    applyPreset = function(name: string)
        if name == "Kanan" then
            table.clear(state.customTiles)
            state.customTiles["1,0"] = true
            state.customTiles["1,-1"] = true
            state.direction = "Kanan"
        elseif name == "Kiri" then
            table.clear(state.customTiles)
            state.customTiles["-1,0"] = true
            state.customTiles["-1,-1"] = true
            state.direction = "Kiri"
        elseif name == "Atas" or name == "Atas (3)" then
            table.clear(state.customTiles)
            state.customTiles["-1,-2"] = true
            state.customTiles["0,-2"] = true
            state.customTiles["1,-2"] = true
        elseif name == "6-Tile" or name == "6-Blok" then
            table.clear(state.customTiles)
            state.customTiles["-1,-2"] = true
            state.customTiles["0,-2"] = true
            state.customTiles["1,-2"] = true
            state.customTiles["1,-1"] = true
            state.customTiles["1,0"] = true
            state.customTiles["-1,-1"] = true
        elseif name == "Non-Solid" or name == "Sugarcane" or name == "FishTank" then
            table.clear(state.customTiles)
            state.customTiles["0,-1"] = true
            state.customTiles["0,0"] = true
            state.customTiles["1,-1"] = true
            state.customTiles["1,0"] = true
            state.customTiles["0,-2"] = true
        elseif name == "Full" or name == "Full (9)" then
            table.clear(state.customTiles)
            state.customTiles["-1,-2"] = true
            state.customTiles["0,-2"] = true
            state.customTiles["1,-2"] = true
            state.customTiles["-1,-1"] = true
            state.customTiles["0,-1"] = true
            state.customTiles["1,-1"] = true
            state.customTiles["-1,0"] = true
            state.customTiles["0,0"] = true
            state.customTiles["1,0"] = true
        elseif name == "Reset" then
            table.clear(state.customTiles)
        end
        state.mode = "Custom (1-Blok)"
        if modeBtn then modeBtn.Text = "Mode: Custom (1-Blok)" end
        if dirBtn then dirBtn.Text = (state.direction == "Kanan") and "Arah: Kanan ▶" or "Arah: ◀ Kiri" end
        refreshMatrixUI()
        return true
    end,
    getCustomTiles = function()
        return state.customTiles
    end,
    refreshMatrix = refreshMatrixUI,
    toggleClaim = function(on: boolean?)
        -- Auto Claim selalu aktif, tidak bisa dimatikan
        return true
    end,
    togglePnB = function(on: boolean?)
        if on == nil then
            state.autoPnB = not state.autoPnB
        else
            state.autoPnB = on
        end
        updatePnBButton()
        if state.autoPnB then
            startPnBWorker()
        elseif state.pnbThread then
            sendKeySafe(Enum.KeyCode.A, false)
            sendKeySafe(Enum.KeyCode.D, false)
            task.cancel(state.pnbThread)
            state.pnbThread = nil
            if updateStatusLabel then updateStatusLabel("Status: Berhenti (Idle)") end
        end
        return state.autoPnB
    end,
    setSeedDropPos = function(x: number, y: number)
        state.seedDropPos = {x = x, y = y}
        if genv.AutoBreakCustom then genv.AutoBreakCustom.SeedDropPos = state.seedDropPos end
        if updateSeedUI then updateSeedUI() end
        return true
    end,
    setTargetSeed = function(id: number)
        state.targetSeedId = id
        if genv.AutoBreakCustom then genv.AutoBreakCustom.TargetSeedID = tostring(id) end
        if seedIdInput then seedIdInput.Text = tostring(id) end
        if updateSeedUI then updateSeedUI() end
        return true
    end,
    setStandPos = function(x: number, y: number)
        state.standPos = {x = x, y = y}
        if genv.AutoBreakCustom then genv.AutoBreakCustom.StandPos = state.standPos end
        applyStandOffsets(x, y)
        return true
    end,
    setStockPos = function(x: number, y: number)
        state.stockPos = {x = x, y = y}
        if genv.AutoBreakCustom then genv.AutoBreakCustom.StockPos = state.stockPos end
        if updatePosUI then updatePosUI() end
        return true
    end,
    save = function()
        return true
    end
}
shared.PnB_Actions = genv.PnB_Actions

Hub.registerModule("PnB", {
    isRunning = function() return state.autoPnB == true end,
    stop = function()
        if state.autoPnB and genv.PnB_Actions then genv.PnB_Actions.togglePnB(false) end
    end,
    cleanup = function() if genv.PnB_Cleanup then genv.PnB_Cleanup() end end,
    isInWorld = function() return isPlayerInWorld() end,
    worldName = function() return getCurrentWorldName() end,
    isBusy = function() return state.isRejoining == true end,
    start = function()
        if not state.autoPnB and genv.PnB_Actions then genv.PnB_Actions.togglePnB(true) end
    end,
})

-- 💾 Config PnB (dipakai tab Config di Hub)
local function cfgPos(p: any): any
    if type(p) == "table" and tonumber(p.x) and tonumber(p.y) then
        return {x = math.floor(tonumber(p.x) :: number), y = math.floor(tonumber(p.y) :: number)}
    end
    return nil
end

Hub.registerConfig("PnB", function()
    syncActiveIntoList()
    local blocks = {}
    for _, b in ipairs(state.selectedBlocks) do
        table.insert(blocks, {id = b.id, name = tostring(b.name)})
    end
    local tiles = {}
    for k, v in pairs(state.customTiles) do
        if v then tiles[tostring(k)] = true end
    end
    -- world: world live kalau sedang di dalam world, kalau tidak pakai world terakhir yang diingat
    local worldNow: string? = nil
    local okW, inW = pcall(isPlayerInWorld)
    if okW and inW then worldNow = getCurrentWorldName() end
    worldNow = worldNow or state.savedWorldName or genv.PnB_SavedWorld
    return {
        direction = state.direction, mode = state.mode, customTiles = tiles,
        punchDelay = state.punchDelay, autoRejoinWorld = state.autoRejoinWorld, stockSide = state.stockSide,
        standPos = state.standPos, stockPos = state.stockPos, seedDropPos = state.seedDropPos,
        targetSeedId = state.targetSeedId, blocks = blocks, activeBlockId = state.selectedBlockId,
        worldName = worldNow,
    }
end, function(t: any)
    if type(t) ~= "table" then return end
    if t.direction == "Kiri" or t.direction == "Kanan" then state.direction = t.direction end
    if type(t.mode) == "string" then state.mode = t.mode end
    if tonumber(t.punchDelay) then state.punchDelay = math.clamp(tonumber(t.punchDelay) :: number, 0.06, 0.40) end
    if type(t.autoRejoinWorld) == "boolean" then state.autoRejoinWorld = t.autoRejoinWorld end
    if t.stockSide == "Kiri" or t.stockSide == "Kanan" then state.stockSide = t.stockSide end
    -- world tujuan auto-rejoin (dipakai saat disconnect / script jalan lagi lewat autoexecute)
    if type(t.worldName) == "string" and #t.worldName > 0 then
        state.savedWorldName = t.worldName
        genv.PnB_SavedWorld = t.worldName
    end

    -- posisi
    local sp, kp, dp = cfgPos(t.standPos), cfgPos(t.stockPos), cfgPos(t.seedDropPos)
    if sp then state.standPos = sp end
    if kp then state.stockPos = kp end
    if dp then state.seedDropPos = dp end
    if genv.AutoBreakCustom then
        if sp then genv.AutoBreakCustom.StandPos = sp end
        if kp then genv.AutoBreakCustom.StockPos = kp end
        if dp then genv.AutoBreakCustom.SeedDropPos = dp end
    end

    -- block terpilih (aktif = yang tersimpan)
    if type(t.blocks) == "table" and #t.blocks > 0 then
        state.selectedBlocks = {}
        for _, b in ipairs(t.blocks) do
            if type(b) == "table" and tonumber(b.id) then
                table.insert(state.selectedBlocks, {id = tonumber(b.id) :: number, name = tostring(b.name or ("Item " .. tostring(b.id)))})
            end
        end
        local act: any = nil
        for _, b in ipairs(state.selectedBlocks) do
            if b.id == tonumber(t.activeBlockId) then act = b break end
        end
        act = act or state.selectedBlocks[1]
        if act then setActiveBlock(act.id, act.name) end
    end

    -- tile persis seperti tersimpan (setelah block, supaya kebijakan otomatis tidak menimpa)
    if type(t.customTiles) == "table" then
        state.customTiles = {}
        for k, v in pairs(t.customTiles) do
            if v == true then state.customTiles[tostring(k)] = true end
        end
    end
    if tonumber(t.targetSeedId) then
        state.targetSeedId = tonumber(t.targetSeedId)
        if genv.AutoBreakCustom then genv.AutoBreakCustom.TargetSeedID = tostring(state.targetSeedId) end
        if seedIdInput then seedIdInput.Text = tostring(state.targetSeedId) end
    end

    -- segarkan UI
    if state.refreshDirMode then pcall(state.refreshDirMode) end
    if state.refreshSpeed then pcall(state.refreshSpeed) end
    if state.refreshRejoin then pcall(state.refreshRejoin) end
    if state.refreshSide then pcall(state.refreshSide) end
    if updatePosUI then pcall(updatePosUI) end
    if updateSeedUI then pcall(updateSeedUI) end
    if updatePickButton then pcall(updatePickButton) end
    if state.matrixRefresh then pcall(state.matrixRefresh) end
    -- pastikan watchdog auto-rejoin hidup supaya bot otomatis masuk world yang tersimpan
    if state.autoRejoinWorld and startRejoinWatchdog and not state.rejoinThread then
        pcall(startRejoinWatchdog)
    end
end)

genv.PnB_Cleanup = function()
    state.autoPnB = false
    state.autoClaim = false
    state.autoRejoinWorld = false
    if state.rejoinThread then
        task.cancel(state.rejoinThread)
        state.rejoinThread = nil
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    if state.pnbThread then
        task.cancel(state.pnbThread)
        state.pnbThread = nil
    end
    if state.claimThread then
        task.cancel(state.claimThread)
        state.claimThread = nil
    end
    for _, c in ipairs(state.connections) do
        pcall(function() c:Disconnect() end)
    end
    state.connections = {}
    if sg and sg.Parent then
        sg:Destroy()
    end
    if pickerModal and pickerModal.Parent then
        pickerModal:Destroy()
    end
    if Sfx and origSfxPlay then
        Sfx.play = origSfxPlay
    end
    if Sfx and origSfxPlayAt then
        Sfx.playAt = origSfxPlayAt
    end
    genv.PnB_State = nil
    genv.PnB_Actions = nil
    shared.PnB_State = nil
    shared.PnB_Actions = nil
    print("[PnB] Selesai di-cleanup.")
end
shared.PnB_Cleanup = genv.PnB_Cleanup

-- Inisialisasi otomatis Rejoin Watchdog jika autoRejoinWorld aktif
if state.autoRejoinWorld and startRejoinWatchdog then
    task.spawn(function()
        task.wait(1.0)
        startRejoinWatchdog()
    end)
end

-- 💎 Auto Claim langsung aktif saat script dijalankan dan tidak bisa dimatikan
state.autoClaim = true
startClaimWorker()
task.spawn(vacuumNearbyDrops)

print("[PnB] Put and Break & Auto Claim (Pro V7.1 - Clean & Pure Engine) siap digunakan!")
end})

Hub.define("Plant", {order = 2, icon = "🌱", label = "Auto Plant", sub = "Tanam seed", short = "Plant", theme = true, init = function(Hub, page)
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
local function isStaffMemberRaw(p: any): boolean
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

local staffCache: {[number]: {t: number, v: boolean}} = {}
-- ⚡ Cache hasil deteksi staff 30 detik (dulu dihitung ulang tiap putaran loop -> berat)
local function isStaffMember(p: any): boolean
    local uid = p and p.UserId
    if not uid then return false end
    local c = staffCache[uid]
    local now = os.clock()
    if c and now - c.t < 30 then return c.v end
    local v = isStaffMemberRaw(p)
    staffCache[uid] = {t = now, v = v}
    return v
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

-- GUI dikelola GROWBLOX HUB: modul ini hanya mengisi `page`
local screenGui: any = {Destroy = function() end}

local frame = Instance.new("ScrollingFrame")
frame.Name = "AutoPlantFrame"
frame.Size = UDim2.fromScale(1, 1)
frame.BackgroundTransparency = 1
frame.BorderSizePixel = 0
frame.ScrollBarThickness = 4
frame.CanvasSize = UDim2.new(0, 0, 0, 540)
frame.Parent = page

-- Banner modul
local header = Instance.new("Frame", frame)
header.Size = UDim2.new(1, -16, 0, 36)
header.Position = UDim2.new(0, 8, 0, 4)
header.BackgroundColor3 = Color3.fromRGB(17, 28, 54)
header.BorderSizePixel = 0
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)

local title = Instance.new("TextLabel", header)
title.Size = UDim2.new(1, -190, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.Text = "🌱 Auto Plant"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.BackgroundTransparency = 1

local miniStatus = Instance.new("TextLabel", header)
miniStatus.Size = UDim2.new(0, 112, 0, 24)
miniStatus.Position = UDim2.new(1, -176, 0, 6)
miniStatus.Text = "[⏹ STOP | 0]"
miniStatus.TextColor3 = Color3.fromRGB(255, 160, 100)
miniStatus.Font = Enum.Font.GothamBold
miniStatus.TextSize = 10
miniStatus.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
Instance.new("UICorner", miniStatus).CornerRadius = UDim.new(0, 4)

local miniToggleBtn = Instance.new("TextButton", header)
miniToggleBtn.Size = UDim2.new(0, 56, 0, 24)
miniToggleBtn.Position = UDim2.new(1, -62, 0, 6)
miniToggleBtn.Text = "▶ ON"
miniToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
miniToggleBtn.Font = Enum.Font.GothamBold
miniToggleBtn.TextSize = 10
Instance.new("UICorner", miniToggleBtn).CornerRadius = UDim.new(0, 4)

-- tombol lama (min/tutup) digantikan Hub: objek dummy
local minBtn = Instance.new("TextButton")
local closeBtn = Instance.new("TextButton")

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
    Hub.beforeStart("Plant") -- hentikan modul lain yang sedang jalan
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

-- 💾 Config Plant (dipakai tab Config di Hub)
Hub.registerConfig("Plant", function()
    return {
        seedId = Config.SelectedSeedId, seedName = Config.SelectedSeedName,
        moveSpeed = Config.MoveSpeed, placeDelay = Config.PlaceDelay,
        pattern = Config.Pattern, autoClimb = Config.AutoClimb,
        sweepDir = Config.SweepDir, autoReverse = Config.AutoReverse,
    }
end, function(t: any)
    if type(t) ~= "table" then return end
    if tonumber(t.seedId) then
        Config.SelectedSeedId = tonumber(t.seedId) :: number
        Config.SelectedSeedName = tostring(t.seedName or Config.SelectedSeedName)
        selectedLabel.Text = "Seed: " .. Config.SelectedSeedName .. " (ID: " .. Config.SelectedSeedId .. ")"
        pcall(function() countLabel.Text = "Di Tas: " .. getSeedCount(Config.SelectedSeedId) .. " seed" end)
        pcall(updateSelectedIcon, Config.SelectedSeedId)
    end
    if tonumber(t.placeDelay) then
        Config.PlaceDelay = math.clamp(tonumber(t.placeDelay) :: number, 0.16, 0.50)
        plantDelayLabel.Text = string.format("Plant Delay: %.2fs (Standar Game)", Config.PlaceDelay)
    end
    if tonumber(t.moveSpeed) then
        Config.MoveSpeed = math.clamp(tonumber(t.moveSpeed) :: number, 0.18, 0.50)
        moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
    end
    if t.pattern == "5_ROW" then
        Config.Pattern = "5_ROW"
        reachLimit = 5.40
        patternBtn.Text = "Pola: 💎 5 Row (Ring of Range 11x11)"
        patternBtn.TextColor3 = Color3.fromRGB(190, 140, 255)
        tierStatusLabel.Text = "🌿 Jangkauan: 5 Row (Ring 11x11)"
    elseif t.pattern == "3_ROW" then
        Config.Pattern = "3_ROW"
        reachLimit = 2.40
        patternBtn.Text = "Pola: 🌿 3 Row (Jangkauan Normal 5x5)"
        patternBtn.TextColor3 = Color3.fromRGB(120, 240, 180)
        tierStatusLabel.Text = "🌿 Jangkauan: 3 Row (Normal 5x5)"
    end
    if type(t.autoClimb) == "boolean" then
        Config.AutoClimb = t.autoClimb
        climbBtn.Text = Config.AutoClimb and "🦘 Lompat Naik Otomatis: ON" or "🦘 Lompat Naik Otomatis: OFF"
        climbBtn.TextColor3 = Config.AutoClimb and Color3.fromRGB(110, 240, 160) or Color3.fromRGB(200, 205, 220)
    end
    if t.sweepDir == 1 or t.sweepDir == -1 then Config.SweepDir = t.sweepDir end
    if type(t.autoReverse) == "boolean" then Config.AutoReverse = t.autoReverse end
    local d = (Config.SweepDir == 1) and "➡ Kanan" or "⬅ Kiri"
    if Config.AutoReverse then
        dirBtn.Text = string.format("Arah Sweep: %s (Auto Reverse: ON)", d)
    else
        dirBtn.Text = string.format("Arah Sweep: %s Saja (Sekali Jalan)", d)
    end
end)

Hub.registerModule("Plant", {
    isRunning = function() return Config.Running == true end,
    stop = function() if Config.Running then toggleRunning() end end,
    cleanup = function() if getgenv().AutoPlant_Cleanup then getgenv().AutoPlant_Cleanup() end end,
})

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
end})

Hub.define("Harvest", {order = 3, icon = "🌾", label = "Auto Harvest", sub = "Panen pohon", short = "Harvest", theme = true, init = function(Hub, page)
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
local function isStaffMemberRaw(p: any): boolean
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

local staffCache: {[number]: {t: number, v: boolean}} = {}
-- ⚡ Cache hasil deteksi staff 30 detik (dulu dihitung ulang tiap putaran loop -> berat)
local function isStaffMember(p: any): boolean
    local uid = p and p.UserId
    if not uid then return false end
    local c = staffCache[uid]
    local now = os.clock()
    if c and now - c.t < 30 then return c.v end
    local v = isStaffMemberRaw(p)
    staffCache[uid] = {t = now, v = v}
    return v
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

-- GUI dikelola GROWBLOX HUB: modul ini hanya mengisi `page`
local screenGui: any = {Destroy = function() end}

local normalWidth = 360
local normalHeight = 590
local isMinimized = false

local frame = Instance.new("Frame")
frame.Name = "AutoHarvestFrame"
frame.Size = UDim2.fromScale(1, 1)
frame.BackgroundTransparency = 1
frame.BorderSizePixel = 0
frame.ClipsDescendants = true
frame.Parent = page

-- Banner modul
local header = Instance.new("Frame", frame)
header.Size = UDim2.new(1, -16, 0, 34)
header.Position = UDim2.new(0, 8, 0, 3)
header.BackgroundColor3 = Color3.fromRGB(17, 28, 54)
header.BorderSizePixel = 0
Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)

local title = Instance.new("TextLabel", header)
title.Size = UDim2.new(1, -190, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.Text = "🌾 Auto Harvest"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 13
title.BackgroundTransparency = 1

local miniStatus = Instance.new("TextLabel", header)
miniStatus.Size = UDim2.new(0, 112, 0, 24)
miniStatus.Position = UDim2.new(1, -176, 0, 5)
miniStatus.Text = "[⏹ STOP | 0/0]"
miniStatus.TextColor3 = Color3.fromRGB(255, 160, 100)
miniStatus.Font = Enum.Font.GothamBold
miniStatus.TextSize = 10
miniStatus.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
Instance.new("UICorner", miniStatus).CornerRadius = UDim.new(0, 4)

local miniToggleBtn = Instance.new("TextButton", header)
miniToggleBtn.Size = UDim2.new(0, 56, 0, 24)
miniToggleBtn.Position = UDim2.new(1, -62, 0, 5)
miniToggleBtn.Text = "▶ ON"
miniToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
miniToggleBtn.BackgroundColor3 = Color3.fromRGB(38, 166, 91)
miniToggleBtn.Font = Enum.Font.GothamBold
miniToggleBtn.TextSize = 10
Instance.new("UICorner", miniToggleBtn).CornerRadius = UDim.new(0, 4)

-- tombol lama (ukuran/min/tutup) digantikan Hub: objek dummy
local sizeBtn = Instance.new("TextButton")
local minBtn = Instance.new("TextButton")
local closeBtn = Instance.new("TextButton")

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

-- 💾 Config Harvest (dipakai tab Config di Hub)
Hub.registerConfig("Harvest", function()
    return {
        treeId = Config.SelectedTreeId, treeName = Config.SelectedTreeName,
        harvestPattern = Config.HarvestPattern, autoClimb = Config.AutoClimb,
        sweepDir = Config.SweepDir, moveSpeed = Config.MoveSpeed,
    }
end, function(t: any)
    if type(t) ~= "table" then return end
    if tonumber(t.treeId) ~= nil then
        Config.SelectedTreeId = tonumber(t.treeId) :: number
        Config.SelectedTreeName = tostring(t.treeName or Config.SelectedTreeName)
        selectedLabel.Text = "🎯 Target: " .. Config.SelectedTreeName
        pcall(function() updateSearchResults(searchBox.Text) end)
    end
    if type(t.harvestPattern) == "string" then setPatternById(t.harvestPattern) end
    if type(t.autoClimb) == "boolean" then
        Config.AutoClimb = t.autoClimb
        updateClimbUI()
    end
    if t.sweepDir == 1 or t.sweepDir == -1 then
        Config.SweepDir = t.sweepDir
        dirBtn.Text = string.format("Arah Jalan: %s", Config.SweepDir == 1 and "➡ Kanan" or "⬅ Kiri")
    end
    if tonumber(t.moveSpeed) then
        Config.MoveSpeed = math.clamp(tonumber(t.moveSpeed) :: number, 0.14, 0.45)
        moveSpeedLabel.Text = string.format("Move Speed: %.2fs (Anti-Rubberband)", Config.MoveSpeed)
    end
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
    Hub.beforeStart("Harvest") -- hentikan modul lain yang sedang jalan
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

                    -- Tidak ada ganti arah: terus jalan ke arah yang ditentukan (ujung world = portal)
                    if nextCol >= 1 and nextCol <= 98 and isSolid(nextCol, walkY) then
                        local canJump = not isSolid(nextCol, walkY - 1) and not isSolid(curCol, walkY - 1)
                        if canJump then
                            sendKeySafe(Enum.KeyCode.W, true)
                            task.wait(0.06)
                            sendKeySafe(Enum.KeyCode.W, false)
                        end
                    end
                    autoWalkStep(dir)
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

Hub.registerModule("Harvest", {
    isRunning = function() return Config.Running == true end,
    stop = function() if Config.Running then toggleRunning() end end,
    cleanup = function() if getgenv().AutoHarvest_Cleanup then getgenv().AutoHarvest_Cleanup() end end,
})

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

end})


-- =========================================================================
-- 💾 TAB CONFIG (UI)
-- =========================================================================
Hub.define("Config", {order = 4, icon = "💾", label = "Config", sub = "Simpan & auto-load", short = "Cfg", theme = false, init = function(Hub, page)
    local body = mk("ScrollingFrame", page, {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScrollBarThickness = 3,
        ScrollBarImageColor3 = C.accent, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
    })
    do
        local l = Instance.new("UIListLayout")
        l.Padding = UDim.new(0, 8)
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Parent = body
        local p = Instance.new("UIPadding")
        p.PaddingTop, p.PaddingBottom = UDim.new(0, 10), UDim.new(0, 12)
        p.PaddingLeft, p.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
        p.Parent = body
    end
    local ord = 0
    local function nextOrd(): number ord += 1 return ord end

    mk("TextLabel", body, {Size = UDim2.new(1, 0, 0, 20), Text = "💾  Konfigurasi", Font = Enum.Font.GothamBold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrd()})
    mk("TextLabel", body, {
        Size = UDim2.new(1, 0, 0, 30), TextWrapped = true, TextSize = 9, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrd(),
        Text = Hub.cfg.hasFS and "Tersimpan permanen di folder GrowbloxHub/configs (workspace executor)."
            or "⚠ Executor tidak punya writefile/readfile: config hanya tersimpan selama sesi ini.",
    })

    -- nama + simpan
    local saveCard = mk("Frame", body, {Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.card, LayoutOrder = nextOrd()}, 8)
    local nameBox = mk("TextBox", saveCard, {
        Size = UDim2.new(1, -112, 0, 28), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = C.bg,
        Text = "", PlaceholderText = "nama config...", PlaceholderColor3 = C.sub, ClearTextOnFocus = false, TextSize = 12,
    }, 6)
    local saveBtn = mk("TextButton", saveCard, {
        Size = UDim2.fromOffset(94, 28), Position = UDim2.new(1, -100, 0, 6), BackgroundColor3 = C.accent,
        Text = "💾 Simpan", Font = Enum.Font.GothamBold, TextSize = 11,
    }, 6)

    mk("TextLabel", body, {Size = UDim2.new(1, 0, 0, 14), Text = "CONFIG TERSIMPAN  (klik baris = pilih)", TextColor3 = C.sub, TextSize = 9, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrd()})
    local listFrame = mk("Frame", body, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = nextOrd()})
    do
        local l = Instance.new("UIListLayout")
        l.Padding = UDim.new(0, 5)
        l.SortOrder = Enum.SortOrder.LayoutOrder
        l.Parent = listFrame
    end

    local autoLabel = mk("TextLabel", body, {Size = UDim2.new(1, 0, 0, 16), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrd()})
    local autoOffBtn = mk("TextButton", body, {
        Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.card, Text = "✖  Matikan Auto-load", TextColor3 = C.sub,
        Font = Enum.Font.GothamBold, TextSize = 11, LayoutOrder = nextOrd(),
    }, 8)
    local autoStartBtn = mk("TextButton", body, {
        Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.card, Text = "", Font = Enum.Font.GothamBold, TextSize = 10, LayoutOrder = nextOrd(),
    }, 8)
    local function refreshOptions()
        local on = Hub.cfg.options.autoStart == true
        autoStartBtn.Text = on and "▶  Auto-start PnB setelah masuk world: ON" or "▶  Auto-start PnB setelah masuk world: OFF"
        autoStartBtn.TextColor3 = on and C.green or C.sub
    end
    Hub.cfg.refreshOptions = refreshOptions
    autoStartBtn.MouseButton1Click:Connect(function()
        Hub.cfg.options.autoStart = not Hub.cfg.options.autoStart
        refreshOptions()
        local auto = Hub.cfg.getAutoload()
        local data = auto and Hub.cfg.load(auto)
        if data then
            data.options = {autoStart = Hub.cfg.options.autoStart}
            Hub.cfg.write(auto, data)
            Hub.toast("Opsi disimpan ke config auto-load '" .. auto .. "'")
        else
            Hub.toast("Opsi ikut tersimpan saat kamu menyimpan config")
        end
    end)
    mk("TextLabel", body, {
        Size = UDim2.new(1, 0, 0, 72), TextWrapped = true, TextSize = 9, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrd(),
        Text = "Yang tersimpan: pengaturan modul yang sudah pernah dibuka (block, posisi, arah, mode, tile, delay, pola, seed/pohon) + WORLD saat disimpan. ★ = dimuat otomatis tiap hub jalan dan tiap masuk world. Kalau disconnect lalu hub jalan lagi (autoexecute), bot otomatis join ke world tersimpan (butuh Auto Rejoin PnB aktif). Posisi berlaku per world.",
    })

    local selected: string? = nil
    local armedDelete: string? = nil
    local refreshList: any

    local function doLoad(name: string)
        local data = Hub.cfg.load(name)
        if not data then
            Hub.toast("⚠ Config '" .. name .. "' tidak terbaca")
            return
        end
        Hub.toast("⏳ Memuat config '" .. name .. "'...")
        task.spawn(function()
            local ok, msg = Hub.cfg.applyData(data)
            Hub.toast(ok and ("✅ Config '" .. name .. "' dimuat (" .. msg .. ")") or ("⚠ Gagal: " .. msg))
        end)
    end

    refreshList = function()
        for _, ch in ipairs(listFrame:GetChildren()) do
            if ch:IsA("GuiObject") then ch:Destroy() end
        end
        local names = Hub.cfg.list()
        local auto = Hub.cfg.getAutoload()
        autoLabel.Text = auto and ("★ Auto-load aktif: " .. auto) or "Auto-load: mati"
        autoLabel.TextColor3 = auto and C.green or C.sub
        autoOffBtn.Visible = auto ~= nil
        if #names == 0 then
            mk("TextLabel", listFrame, {Size = UDim2.new(1, 0, 0, 28), Text = "(belum ada config tersimpan)", TextColor3 = C.sub, TextSize = 10, LayoutOrder = 1})
            return
        end
        for i, name in ipairs(names) do
            local isSel = (name == selected)
            local row = mk("TextButton", listFrame, {Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = isSel and C.btn or C.card, Text = "", LayoutOrder = i}, 8)
            if isSel then
                local st = Instance.new("UIStroke")
                st.Color = C.accent
                st.Parent = row
            end
            local cfgData = Hub.cfg.load(name)
            local wname = cfgData and cfgData.modules and cfgData.modules.PnB and cfgData.modules.PnB.worldName
            mk("TextLabel", row, {Size = UDim2.new(1, -140, 0, 16), Position = UDim2.fromOffset(10, 3), Text = name, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd})
            mk("TextLabel", row, {Size = UDim2.new(1, -140, 0, 12), Position = UDim2.fromOffset(10, 19), Text = wname and ("🌍 " .. tostring(wname)) or "🌍 (world belum tersimpan)", TextColor3 = C.sub, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd})
            local loadBtn = mk("TextButton", row, {Size = UDim2.fromOffset(50, 24), Position = UDim2.new(1, -128, 0.5, -12), BackgroundColor3 = C.accent, Text = "Muat", Font = Enum.Font.GothamBold, TextSize = 10}, 6)
            local starBtn = mk("TextButton", row, {Size = UDim2.fromOffset(32, 24), Position = UDim2.new(1, -72, 0.5, -12), BackgroundColor3 = (auto == name) and C.amber or C.bg, Text = (auto == name) and "★" or "☆", TextColor3 = (auto == name) and C.bg or C.sub, Font = Enum.Font.GothamBold, TextSize = 14}, 6)
            local delBtn = mk("TextButton", row, {Size = UDim2.fromOffset(32, 24), Position = UDim2.new(1, -36, 0.5, -12), BackgroundColor3 = (armedDelete == name) and C.red or C.bg, Text = (armedDelete == name) and "?" or "🗑", TextColor3 = C.text, Font = Enum.Font.GothamBold, TextSize = 12}, 6)

            row.MouseButton1Click:Connect(function()
                selected = name
                nameBox.Text = name
                refreshList()
            end)
            loadBtn.MouseButton1Click:Connect(function()
                selected = name
                nameBox.Text = name
                doLoad(name)
                refreshList()
            end)
            starBtn.MouseButton1Click:Connect(function()
                if Hub.cfg.getAutoload() == name then
                    Hub.cfg.setAutoload(nil)
                    Hub.toast("Auto-load dimatikan")
                else
                    Hub.cfg.setAutoload(name)
                    Hub.toast("★ '" .. name .. "' akan dimuat otomatis")
                end
                refreshList()
            end)
            delBtn.MouseButton1Click:Connect(function()
                if armedDelete == name then
                    armedDelete = nil
                    Hub.cfg.delete(name)
                    if selected == name then selected = nil end
                    Hub.toast("🗑 Config '" .. name .. "' dihapus")
                else
                    armedDelete = name
                    task.delay(3, function()
                        if armedDelete == name then
                            armedDelete = nil
                            if listFrame.Parent then refreshList() end
                        end
                    end)
                end
                refreshList()
            end)
        end
    end

    saveBtn.MouseButton1Click:Connect(function()
        local name = Hub.cfg.sanitize(nameBox.Text)
        if not name then
            Hub.toast("⚠ Isi nama config dulu")
            return
        end
        local data, saved = Hub.cfg.collect(Hub.cfg.load(name))
        local hasAny = false
        for _ in pairs(data.modules) do hasAny = true break end
        if not hasAny then
            Hub.toast("⚠ Buka tab PnB / Plant / Harvest dulu sebelum menyimpan")
            return
        end
        local ok, err = Hub.cfg.write(name, data)
        if ok then
            selected = name
            nameBox.Text = name
            local sw = data.modules.PnB and data.modules.PnB.worldName
            Hub.toast("💾 '" .. name .. "' disimpan" .. (#saved > 0 and (" (" .. table.concat(saved, ", ") .. ")") or " (bagian lama dipertahankan)") .. (sw and (" | world " .. tostring(sw)) or ""))
        else
            Hub.toast("⚠ Gagal menyimpan: " .. tostring(err))
        end
        refreshList()
    end)
    autoOffBtn.MouseButton1Click:Connect(function()
        Hub.cfg.setAutoload(nil)
        Hub.toast("Auto-load dimatikan")
        refreshList()
    end)

    refreshOptions()
    refreshList()
end})


-- =========================================================================
-- 🖥️ HUB UI (sidebar tab kiri + konten kanan, tema biru gelap)
-- =========================================================================
local gui = Instance.new("ScreenGui")
gui.Name = "GrowbloxHub"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 100
pcall(function() gui.Parent = (gethui and gethui()) or CoreGui end)
if not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end
Hub.gui = gui

local WIN_W, WIN_H, SIDE_W, HEAD_H = 560, 480, 138, 42
local win = mk("Frame", gui, {
    Name = "Window", Size = UDim2.fromOffset(WIN_W, WIN_H),
    Position = UDim2.new(0.5, -WIN_W / 2, 0.5, -WIN_H / 2),
    BackgroundColor3 = C.bg, ClipsDescendants = true, Active = true,
}, 12)
stroke(win, C.line, 1)
Hub.window = win

-- ---------- header ----------
local header = mk("Frame", win, {Name = "Header", Size = UDim2.new(1, 0, 0, HEAD_H), BackgroundColor3 = C.side, Active = true}, 12)
mk("Frame", header, {Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12), BackgroundColor3 = C.side})
mk("Frame", win, {Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, HEAD_H), BackgroundColor3 = C.line, ZIndex = 2})
mk("TextLabel", header, {Size = UDim2.fromOffset(26, HEAD_H), Position = UDim2.fromOffset(12, 0), Text = "◆", TextColor3 = C.accent, TextSize = 20, Font = Enum.Font.GothamBold})
mk("TextLabel", header, {Size = UDim2.fromOffset(170, 20), Position = UDim2.fromOffset(40, 5), Text = "GROWBLOX HUB", Font = Enum.Font.GothamBold, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left})
mk("TextLabel", header, {Size = UDim2.fromOffset(170, 14), Position = UDim2.fromOffset(40, 23), Text = "PnB  •  Plant  •  Harvest", TextColor3 = C.sub, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left})

local chip = mk("Frame", header, {Size = UDim2.fromOffset(116, 22), Position = UDim2.new(1, -190, 0, 10), BackgroundColor3 = C.card}, 11)
stroke(chip, C.line, 1)
local chipDot = mk("Frame", chip, {Size = UDim2.fromOffset(8, 8), Position = UDim2.fromOffset(9, 7), BackgroundColor3 = C.sub}, 4)
local chipText = mk("TextLabel", chip, {Size = UDim2.new(1, -26, 1, 0), Position = UDim2.fromOffset(23, 0), Text = "Idle", TextColor3 = C.sub, TextSize = 10, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd})

local function hbtn(txt: string, x: number, hoverCol: Color3): any
    local b = mk("TextButton", header, {Size = UDim2.fromOffset(26, 26), Position = UDim2.new(1, x, 0, 8), BackgroundColor3 = C.card, Text = txt, TextColor3 = C.sub, TextSize = 14, Font = Enum.Font.GothamBold}, 7)
    b.MouseEnter:Connect(function() b.BackgroundColor3 = hoverCol; b.TextColor3 = C.white end)
    b.MouseLeave:Connect(function() b.BackgroundColor3 = C.card; b.TextColor3 = C.sub end)
    return b
end
local minBtn = hbtn("–", -64, C.btnHover)
local closeBtn = hbtn("✕", -34, C.red)

-- ---------- sidebar ----------
local side = mk("Frame", win, {Name = "Sidebar", Size = UDim2.new(0, SIDE_W, 1, -(HEAD_H + 1)), Position = UDim2.fromOffset(0, HEAD_H + 1), BackgroundColor3 = C.side})
mk("Frame", side, {Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = C.line})
mk("TextLabel", side, {Size = UDim2.new(1, -20, 0, 14), Position = UDim2.fromOffset(14, 10), Text = "MENU", TextColor3 = C.sub, TextSize = 9, Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left})
local tabList = mk("Frame", side, {Size = UDim2.new(1, -16, 1, -130), Position = UDim2.fromOffset(8, 30), BackgroundTransparency = 1})
do
    local l = Instance.new("UIListLayout")
    l.Padding = UDim.new(0, 6)
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = tabList
end

local stopAllBtn = mk("TextButton", side, {
    Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0, 8, 1, -82),
    BackgroundColor3 = Color3.fromRGB(52, 22, 38), Text = "⏹  Stop Semua", TextColor3 = Color3.fromRGB(252, 165, 165),
    Font = Enum.Font.GothamBold, TextSize = 11,
}, 8)
stroke(stopAllBtn, Color3.fromRGB(110, 38, 62), 1)
stopAllBtn.MouseEnter:Connect(function() stopAllBtn.BackgroundColor3 = Color3.fromRGB(78, 28, 50) end)
stopAllBtn.MouseLeave:Connect(function() stopAllBtn.BackgroundColor3 = Color3.fromRGB(52, 22, 38) end)
stopAllBtn.MouseButton1Click:Connect(function() Hub.stopAll() end)
mk("TextLabel", side, {
    Size = UDim2.new(1, -16, 0, 40), Position = UDim2.new(0, 8, 1, -46),
    Text = "v1.1  •  RightShift =\ntampil / sembunyi", TextColor3 = C.sub, TextSize = 9, TextWrapped = true,
})

-- ---------- konten ----------
local content = mk("Frame", win, {Name = "Content", Size = UDim2.new(1, -SIDE_W, 1, -(HEAD_H + 1)), Position = UDim2.fromOffset(SIDE_W, HEAD_H + 1), BackgroundColor3 = C.panel, ClipsDescendants = true})

local toastFrame = mk("Frame", content, {Size = UDim2.new(1, -24, 0, 26), Position = UDim2.new(0, 12, 1, -36), BackgroundColor3 = C.card, Visible = false, ZIndex = 40}, 8)
stroke(toastFrame, C.accent, 1)
local toastLabel = mk("TextLabel", toastFrame, {Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), Text = "", TextSize = 10, ZIndex = 41, TextTruncate = Enum.TextTruncate.AtEnd})
local toastToken = 0
Hub.toast = function(text: string)
    toastToken += 1
    local mine = toastToken
    toastLabel.Text = text
    toastFrame.Visible = true
    task.delay(3.5, function()
        if toastToken == mine and toastFrame.Parent then toastFrame.Visible = false end
    end)
end

-- ---------- tab & halaman ----------
local function setTabVisual(m: any, active: boolean)
    m.tabBtn.BackgroundColor3 = active and C.card or C.side
    m.tabBar.Visible = active
    m.tabName.TextColor3 = active and C.text or C.sub
end

Hub.initQueue = {}

function Hub.open(id: string)
    local m = Hub.modules[id]
    if not m then return end
    Hub.active = id
    for _, oid in ipairs(Hub.order) do
        local o = Hub.modules[oid]
        o.page.Visible = (oid == id)
        setTabVisual(o, oid == id)
    end
    if not m.loaded and not m.loading then
        m.loading = true
        m.loadLabel.Visible = true
        table.insert(Hub.initQueue, m) -- dijalankan oleh thread utama (lihat loop di akhir script)
    end
end

-- tunggu sampai modul selesai dimuat (dipakai Config); dipanggil dari thread selain thread utama
function Hub.ensureLoaded(id: string, timeout: number?): boolean
    local m = Hub.modules[id]
    if not m then return false end
    if m.loaded then return true end
    if not m.loading then
        m.loading = true
        table.insert(Hub.initQueue, m)
    end
    local t0 = os.clock()
    while not m.loaded and m.loading and os.clock() - t0 < (timeout or 60) do
        task.wait(0.1)
    end
    return m.loaded == true
end

-- init modul memakai thread utama script (konteks sama seperti script standalone,
-- penting agar scan engine game & baca inventory berjalan sama persis)
local function runInit(m: any)
    local ok, err = pcall(m.init, Hub, m.page)
    m.loading = false
    if ok then
        m.loaded = true
        m.loadLabel.Visible = false
        if m.theme ~= false then Hub.theme(m.page) end
    else
        m.loadLabel.Text = "⚠ Gagal memuat modul " .. m.label .. ":\n" .. tostring(err)
        m.loadLabel.TextColor3 = Color3.fromRGB(252, 165, 165)
        warn("[GrowbloxHub] Gagal memuat " .. m.id .. ": " .. tostring(err))
    end
end

for _, id in ipairs(Hub.order) do
    local m = Hub.modules[id]
    m.page = mk("Frame", content, {Name = "Page_" .. id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false})
    m.loadLabel = mk("TextLabel", m.page, {Size = UDim2.new(1, -32, 0, 70), Position = UDim2.new(0, 16, 0, 24), Text = "⏳ Memuat modul " .. m.label .. "...\n(scan engine game, tunggu beberapa detik)", TextColor3 = C.sub, TextWrapped = true, TextSize = 11, Visible = false})

    local btn = mk("TextButton", tabList, {Name = "Tab_" .. id, Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = C.side, Text = "", LayoutOrder = m.order or 1}, 8)
    m.tabBtn = btn
    m.tabBar = mk("Frame", btn, {Size = UDim2.fromOffset(3, 26), Position = UDim2.new(0, 0, 0.5, -13), BackgroundColor3 = C.accent, Visible = false}, 2)
    mk("TextLabel", btn, {Size = UDim2.fromOffset(30, 50), Position = UDim2.fromOffset(9, 0), Text = m.icon, TextSize = 19})
    m.tabName = mk("TextLabel", btn, {Size = UDim2.new(1, -52, 0, 18), Position = UDim2.fromOffset(42, 9), Text = m.label, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd})
    mk("TextLabel", btn, {Size = UDim2.new(1, -52, 0, 14), Position = UDim2.fromOffset(42, 27), Text = m.sub, TextColor3 = C.sub, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd})
    m.tabDot = mk("Frame", btn, {Size = UDim2.fromOffset(8, 8), Position = UDim2.new(1, -16, 0.5, -4), BackgroundColor3 = C.green, Visible = false}, 4)

    btn.MouseEnter:Connect(function() if Hub.active ~= id then btn.BackgroundColor3 = C.panel end end)
    btn.MouseLeave:Connect(function() if Hub.active ~= id then btn.BackgroundColor3 = C.side end end)
    btn.MouseButton1Click:Connect(function() Hub.open(id) end)
end

-- ---------- chip status global (ringan: cek tiap 1 detik) ----------
task.spawn(function()
    while gui.Parent do
        local names = {}
        for _, id in ipairs(Hub.order) do
            local m = Hub.modules[id]
            local running = false
            if m.api and m.api.isRunning then
                local okR, r = pcall(m.api.isRunning)
                running = okR and r == true
            end
            if m.tabDot then m.tabDot.Visible = running end
            if running then table.insert(names, m.short or m.label) end
        end
        if #names > 0 then
            chipDot.BackgroundColor3 = C.green
            chipText.Text = table.concat(names, "+") .. " aktif"
            chipText.TextColor3 = C.green
        else
            chipDot.BackgroundColor3 = C.sub
            chipText.Text = "Idle"
            chipText.TextColor3 = C.sub
        end
        task.wait(1)
    end
end)

-- ---------- drag, resize, minimize ----------
local function isPress(i: any): boolean return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
local function isMove(i: any): boolean return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch end

local grip = mk("TextButton", win, {Name = "ResizeGrip", Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -18, 1, -18), BackgroundTransparency = 1, Text = "◢", TextColor3 = C.sub, TextSize = 11, ZIndex = 30})

local dragging, dStart, dPos = false, nil, nil
local resizing, rStart, rSize = false, nil, nil
table.insert(Hub.conns, header.InputBegan:Connect(function(i)
    if isPress(i) then dragging, dStart, dPos = true, i.Position, win.Position end
end))
table.insert(Hub.conns, grip.InputBegan:Connect(function(i)
    if isPress(i) then resizing, rStart, rSize = true, i.Position, win.AbsoluteSize end
end))
table.insert(Hub.conns, UIS.InputChanged:Connect(function(i)
    if dragging and isMove(i) then
        local d = i.Position - dStart
        win.Position = UDim2.new(dPos.X.Scale, dPos.X.Offset + d.X, dPos.Y.Scale, dPos.Y.Offset + d.Y)
    elseif resizing and isMove(i) then
        local d = i.Position - rStart
        local cam = workspace.CurrentCamera
        local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
        win.Size = UDim2.fromOffset(
            math.clamp(rSize.X + d.X, 480, math.max(480, vp.X - 20)),
            math.clamp(rSize.Y + d.Y, 380, math.max(380, vp.Y - 20)))
    end
end))
table.insert(Hub.conns, UIS.InputEnded:Connect(function(i)
    if isPress(i) then dragging, resizing = false, false end
end))

local pill = mk("TextButton", gui, {
    Name = "HubPill", Size = UDim2.fromOffset(158, 32), Position = UDim2.new(0, 20, 0.4, 0),
    BackgroundColor3 = C.side, Text = "◆  GROWBLOX HUB", TextColor3 = C.text, TextSize = 11,
    Font = Enum.Font.GothamBold, Visible = false, Active = true, Draggable = true,
}, 16)
stroke(pill, C.accent, 1)
minBtn.MouseButton1Click:Connect(function() win.Visible = false; pill.Visible = true end)
pill.MouseButton1Click:Connect(function() pill.Visible = false; win.Visible = true end)
closeBtn.MouseButton1Click:Connect(function() Hub.cleanup() end)

table.insert(Hub.conns, UIS.InputBegan:Connect(function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.RightShift then
        if win.Visible then
            win.Visible = false
            pill.Visible = false
        else
            win.Visible = true
            pill.Visible = false
        end
    end
end))

-- ---------- cleanup ----------
function Hub.cleanup()
    for _, id in ipairs(Hub.order) do
        local m = Hub.modules[id]
        if m.api and m.api.cleanup then pcall(m.api.cleanup) end
    end
    for _, c in ipairs(Hub.conns) do pcall(function() c:Disconnect() end) end
    Hub.conns = {}
    if gui and gui.Parent then gui:Destroy() end
    genv.GrowbloxHub = nil
    genv.GrowbloxHub_Cleanup = nil
end
genv.GrowbloxHub_Cleanup = Hub.cleanup

Hub.open(Hub.order[1])
print("[GrowbloxHub] Siap. Tab: PnB • Plant • Harvest • Config (modul dimuat saat tab dibuka).")

-- auto-load config: sekarang (saat hub mulai) + setiap kali masuk world (lihat Hub.cfg.startWatcher)
Hub.cfg.autoloadPending = true
Hub.cfg.startWatcher(gui)
task.spawn(function()
    task.wait(0.5)
    pcall(Hub.cfg.autoloadNow)
end)

-- thread utama tetap hidup: memproses antrean init modul (tab dibuka pertama kali)
while gui.Parent do
    local m = table.remove(Hub.initQueue, 1)
    if m then
        runInit(m)
    else
        task.wait(0.15)
    end
end
