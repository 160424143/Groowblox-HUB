-- =========================================================================
-- ◆ GROWBLOX HUB  -  Put & Break  •  Auto Rejoin  •  Config (1 script)
-- Game: Growblox (Place ID: 112863874972771)
--
--  • Menu tab di sisi kiri: PnB / Auto Rejoin / Config.
--  • Modul dimuat MALAS (lazy): engine & scan berat baru jalan saat tab dibuka,
--    jadi pembukaan hub ringan dan tab yang tidak dipakai tidak membebani game.
--  • Config: simpan / muat / auto-load config + config per world otomatis.
--  • RightShift = tampil / sembunyikan hub.
-- =========================================================================

if not game:IsLoaded() then game.Loaded:Wait() end
-- Penjaga LUNAK: kalau PlaceId berubah (update game / pindah place) script tetap jalan,
-- hanya memberi peringatan. Tambahkan PlaceId baru ke daftar ini kalau mau peringatannya hilang.
local KNOWN_PLACE_IDS = {[112863874972771] = true, [113448687145837] = true}
local KNOWN_GAME_IDS = {[10773501077] = true, [10793936695] = true} -- GameId (universe) Growblox: tetap valid walau PlaceId berganti
if not KNOWN_PLACE_IDS[game.PlaceId] and not KNOWN_GAME_IDS[game.GameId] then
    warn(string.format("[GrowbloxHub] PlaceId %s (GameId %s) belum dikenal, script tetap dijalankan. Pastikan kamu di game Growblox.", tostring(game.PlaceId), tostring(game.GameId)))
end

local genv: any = if type(getgenv) == "function" then getgenv() else _G
if genv.GrowbloxHub_Cleanup then pcall(genv.GrowbloxHub_Cleanup) end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local okCoreGui, CoreGui = pcall(function() return game:GetService("CoreGui") end)
if not okCoreGui then CoreGui = nil :: any end
local lp = Players.LocalPlayer or Players:GetPlayers()[1]
while not lp do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    lp = Players.LocalPlayer or Players:GetPlayers()[1]
end

-- 🎨 Palet biru gelap
local C = {
    bg = Color3.fromRGB(15, 17, 22),
    side = Color3.fromRGB(20, 23, 30),
    panel = Color3.fromRGB(18, 20, 27),
    card = Color3.fromRGB(26, 30, 39),
    btn = Color3.fromRGB(38, 43, 55),
    btnHover = Color3.fromRGB(52, 59, 75),
    line = Color3.fromRGB(46, 52, 66),
    text = Color3.fromRGB(236, 239, 244),
    sub = Color3.fromRGB(146, 154, 170),
    accent = Color3.fromRGB(99, 102, 241),
    green = Color3.fromRGB(34, 197, 94),
    red = Color3.fromRGB(239, 68, 68),
    amber = Color3.fromRGB(245, 158, 11),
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
    {0.10, Color3.fromRGB(15, 17, 22)},
    {0.14, Color3.fromRGB(20, 23, 30)},
    {0.19, Color3.fromRGB(26, 30, 39)},
    {0.23, Color3.fromRGB(31, 36, 47)},
    {0.28, Color3.fromRGB(38, 43, 55)},
    {0.45, Color3.fromRGB(52, 59, 75)},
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
    local s = string.gsub(name, "[^%w%-_%. ]", "")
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

-- ---------- pengaturan hub & config per-world (terinspirasi config manager teman) ----------
Hub.cfg.settings = {perWorld = true}
local SETTINGS_FILE = "GrowbloxHub/settings.json"
local WORLD_DIR = "GrowbloxHub/worlds"
do
    if hasFS then
        if isfile(SETTINGS_FILE) then
            local okS, d = pcall(function() return HttpService:JSONDecode(readfile(SETTINGS_FILE)) end)
            if okS and type(d) == "table" and type(d.perWorld) == "boolean" then
                Hub.cfg.settings.perWorld = d.perWorld
            end
        end
    elseif type(mem.settings) == "table" and type(mem.settings.perWorld) == "boolean" then
        Hub.cfg.settings.perWorld = mem.settings.perWorld
    end
end
mem.worlds = mem.worlds or {}

function Hub.cfg.saveSettings()
    if hasFS then
        ensureDirs()
        pcall(function() writefile(SETTINGS_FILE, HttpService:JSONEncode(Hub.cfg.settings)) end)
    else
        mem.settings = {perWorld = Hub.cfg.settings.perWorld}
    end
end

-- nama world -> HURUF BESAR + hanya A-Z0-9 (sama seperti auto rejoin teman)
function Hub.cfg.sanitizeWorld(name: any): string
    if type(name) ~= "string" then return "" end
    local cleaned = string.gsub(string.upper(name), "[^A-Z0-9]", "")
    return string.sub(cleaned, 1, 24)
end

local function ensureWorldDir()
    if not hasFS then return end
    ensureDirs()
    pcall(function()
        if not isfolder(WORLD_DIR) then makefolder(WORLD_DIR) end
    end)
end

function Hub.cfg.loadWorld(san: string): any
    if #san == 0 then return nil end
    if hasFS then
        local path = WORLD_DIR .. "/" .. san .. ".json"
        if not isfile(path) then return nil end
        local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
        return (ok and type(data) == "table") and data or nil
    end
    return mem.worlds[san]
end

function Hub.cfg.writeWorld(san: string, data: any): boolean
    if #san == 0 then return false end
    if hasFS then
        ensureWorldDir()
        local okE, json = pcall(function() return HttpService:JSONEncode(data) end)
        if not okE then return false end
        return (pcall(writefile, WORLD_DIR .. "/" .. san .. ".json", json))
    end
    mem.worlds[san] = data
    return true
end

-- tanda tangan stabil (urutan key dipaksa) supaya perubahan terdeteksi tanpa simpan berulang
local function stableSig(v: any): string
    if type(v) ~= "table" then return tostring(v) end
    local items: {{k: string, v: any}} = {}
    for k, val in pairs(v) do table.insert(items, {k = tostring(k), v = val}) end
    table.sort(items, function(x, y) return x.k < y.k end)
    local parts: {string} = {}
    for _, it in ipairs(items) do table.insert(parts, it.k .. "=" .. stableSig(it.v)) end
    return "{" .. table.concat(parts, ",") .. "}"
end

Hub.cfg.restoredFor = nil
Hub.cfg.restoredAt = 0
Hub.cfg.lastWorldSig = nil

-- dipanggil watcher (dan siklus rejoin) tiap kali pemain masuk / pindah world
function Hub.cfg.onWorldEntered(worldName: string?, fromRejoin: boolean?)
    if Hub.cfg.busy then return end
    local san = Hub.cfg.sanitizeWorld(worldName)
    local key = (#san > 0) and san or "?"
    -- 1) config bernama (★ auto-load)
    pcall(Hub.cfg.autoloadNow)
    -- 2) config per-world (lebih spesifik, menimpa)
    Hub.cfg.lastWorldSig = nil
    if Hub.cfg.settings.perWorld and #san > 0 then
        local data = Hub.cfg.loadWorld(san)
        if data then
            Hub.cfg.busy = true
            local okP, ok2, msg = pcall(Hub.cfg.applyData, data)
            Hub.cfg.busy = false
            if okP and ok2 then
                local fresh = Hub.cfg.collect(nil)
                Hub.cfg.lastWorldSig = stableSig(fresh.modules) -- sudah sama dengan file: jangan tulis ulang
                Hub.toast("🌍 Config world " .. san .. " dipulihkan (" .. tostring(msg) .. ")")
            end
        end
    end
    Hub.cfg.restoredFor = key
    Hub.cfg.restoredAt = os.clock()
end

-- simpan otomatis pengaturan ke file world saat berubah (hanya setelah restore world ini selesai)
function Hub.cfg.autosaveTick(san: string)
    if not Hub.cfg.settings.perWorld or #san == 0 or Hub.cfg.busy then return end
    if Hub.cfg.restoredFor ~= san then return end
    local fresh = Hub.cfg.collect(nil)
    local any = false
    for _ in pairs(fresh.modules) do any = true; break end
    if not any then return end
    local sig = stableSig(fresh.modules)
    if sig == Hub.cfg.lastWorldSig then return end
    Hub.cfg.lastWorldSig = sig
    local merged = Hub.cfg.collect(Hub.cfg.loadWorld(san)) -- bagian modul lain di file lama dipertahankan
    Hub.cfg.writeWorld(san, merged)
end

-- pantau status masuk-world (ringan: cek tiap 2 detik lewat PnB.isInWorld, hanya baca GUI).
-- Tiap kali pemain MASUK world (menu -> world / pindah world) config dipulihkan; selama di world
-- perubahan pengaturan disimpan otomatis per world.
function Hub.cfg.startWatcher(guiRoot: Instance)
    task.spawn(function()
        while guiRoot.Parent do
            task.wait(2)
            local m = Hub.modules.PnB
            local api = m and m.loaded and m.api
            if api and api.isInWorld then
                local okI, r = pcall(api.isInWorld)
                local inW = okI and r == true
                if not inW then
                    Hub.cfg.restoredFor = nil
                else
                    local wName: string? = nil
                    if api.worldName then
                        local okN, n = pcall(api.worldName)
                        if okN and type(n) == "string" and #n > 0 then wName = n end
                    end
                    local san = Hub.cfg.sanitizeWorld(wName)
                    local key = (#san > 0) and san or "?"
                    local rejoining = false
                    local rj = Hub.modules.Rejoin
                    if rj and rj.api and rj.api.isRunning then
                        local okR, rr = pcall(rj.api.isRunning)
                        rejoining = okR and rr == true
                    end
                    local needRestore = (Hub.cfg.restoredFor ~= key) or Hub.cfg.autoloadPending
                    if needRestore and not Hub.cfg.busy and not Hub.cfg.scheduled and not rejoining then
                        Hub.cfg.scheduled = true
                        task.spawn(function()
                            task.wait(2.5) -- beri waktu data world selesai dimuat
                            local okC, stillIn = pcall(api.isInWorld)
                            if okC and stillIn == true then
                                pcall(Hub.cfg.onWorldEntered, wName, false)
                            end
                            Hub.cfg.scheduled = false
                        end)
                    elseif Hub.cfg.restoredFor == key and #san > 0 then
                        pcall(Hub.cfg.autosaveTick, san)
                    end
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

local set_id: any = (if type(setthreadidentity) == "function" then setthreadidentity elseif type(setidentity) == "function" then setidentity else function(_) end)
local function elevate()
    pcall(set_id, 7)
end
elevate()

local genv: any = if type(getgenv) == "function" then getgenv() else _G
if genv.PnB_Cleanup then
    pcall(genv.PnB_Cleanup)
elseif shared.PnB_Cleanup then
    pcall(shared.PnB_Cleanup)
end

-- 🧹 Bersihkan GUI lama yang mungkin masih menempel di CoreGui / PlayerGui
pcall(function()
    local okCg, cg = pcall(function() return game:GetService("CoreGui") end)
    local lpLocal = game:GetService("Players").LocalPlayer or game:GetService("Players"):GetPlayers()[1]
    local pGui = lpLocal and lpLocal:FindFirstChild("PlayerGui")
    local hui = if type(gethui) == "function" then (select(2, pcall(gethui))) else nil
    for _, parent in ipairs({okCg and cg or nil, pGui, hui}) do
        if typeof(parent) == "Instance" then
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
local okVu, VirtualUser: any = pcall(function() return game:GetService("VirtualUser") end)
if not okVu then VirtualUser = nil end
local okVim, VirtualInputManager = pcall(function() return game:GetService("VirtualInputManager") end)
local keyPressFn: any = rawget(genv, "keypress")
local keyReleaseFn: any = rawget(genv, "keyrelease")

local function sendKeySafe(key: Enum.KeyCode, isDown: boolean)
    elevate()
    local okSend = false
    if okVim and VirtualInputManager then
        okSend = pcall(function()
            VirtualInputManager:SendKeyEvent(isDown, key, false, game)
        end)
    end
    if not okSend then
        local vk: number? = if key == Enum.KeyCode.D then 0x44 elseif key == Enum.KeyCode.A then 0x41 elseif key == Enum.KeyCode.W then 0x57 elseif key == Enum.KeyCode.S then 0x53 elseif key == Enum.KeyCode.Return then 0x0D elseif key == Enum.KeyCode.Space then 0x20 else nil
        if vk then
            if isDown and type(keyPressFn) == "function" then
                pcall(keyPressFn, vk)
            elseif not isDown and type(keyReleaseFn) == "function" then
                pcall(keyReleaseFn, vk)
            end
        end
    end
end
local lp = Players.LocalPlayer or Players:GetPlayers()[1]
while not lp do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    lp = Players.LocalPlayer or Players:GetPlayers()[1]
end

local r = require :: any
local getconns: any = if type(getconnections) == "function" then getconnections else nil

local function safeGetGc(includeTables: boolean): (boolean, any)
    if type(getgc) ~= "function" then return false, nil end
    local gcFn: any = getgc
    return pcall(gcFn, includeTables)
end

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
local pnbScriptAlive: boolean = true
local TileSize: number = 64

local function isMenuOverlayVisible(): boolean
    local pGui = lp and lp:FindFirstChild("PlayerGui")
    local mGui = pGui and pGui:FindFirstChild("MenuGui")
    if not mGui or (mGui :: any).Enabled ~= true then
        return false
    end
    local wp = mGui:FindFirstChild("WorldPicker")
    if wp and wp:IsA("GuiObject") and wp.Visible == true then
        return true
    end
    local mn = mGui:FindFirstChild("Menu")
    if mn and mn:IsA("GuiObject") and mn.Visible == true then
        return true
    end
    return false
end

local function isAutoRejoinTransitioning(): boolean
    local ar = genv.AutoRejoin_State or shared.AutoRejoin_State
    if type(ar) == "table" then
        if ar.isRejoining or ar.isWalking or ar.warpInFlight then
            return true
        end
        if type(ar.serverTeleportingUntil) == "number" and os.clock() < ar.serverTeleportingUntil then
            return true
        end
    end
    return false
end

-- =========================================================================
-- 🛡️ BULLETPROOF ANTI-AFK & AUTO-RECONNECT ENGINE (100% UNBEATABLE)
-- =========================================================================
-- 1. Nonaktifkan SEMUA koneksi internal Roblox pada signal Idled (Mencegah Error 268/288 20 menit)
local function disableRobloxIdledConnections()
    if not getconns then return end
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
            if VirtualUser then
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
end)

-- 2. Heartbeat Anti-AFK Aktif: Simulasi hardware input asli setiap 20 detik (Reset internal Roblox timer)
if not genv.PnB_AntiAFK_Active then
    genv.PnB_AntiAFK_Active = true
    task.spawn(function()
        while pnbScriptAlive do
            task.wait(20)
            if not pnbScriptAlive then break end
            if not isAutoRejoinTransitioning() then
                elevate()
                disableRobloxIdledConnections()
                if VirtualUser then
                    pcall(function()
                        VirtualUser:CaptureController()
                        local cam = workspace.CurrentCamera
                        local cf = cam and cam.CFrame or CFrame.new()
                        VirtualUser:Button2Down(Vector2.new(0, 0), cf)
                        task.wait(0.04)
                        VirtualUser:Button2Up(Vector2.new(0, 0), cf)
                    end)
                end
            end
        end
    end)
end

-- 3. Auto-Reconnect saat Roblox Error Dialog muncul: DINONAKTIFKAN (Disabled)
local function setupAutoReconnectPrompt()
    -- Dinonaktifkan sesuai permintaan user agar tidak mengganggu reconnect manual
end
pcall(setupAutoReconnectPrompt)

-- 4. Micro-Movement Server Keep-Alive (HANYA aktif jika user menyalakan keepAliveTwitch; default OFF agar karakter diam pas di tengah)
if not genv.PnB_WorldKeepAlive then
    genv.PnB_WorldKeepAlive = true
    task.spawn(function()
        while pnbScriptAlive do
            task.wait(35)
            if not pnbScriptAlive then break end
            elevate()
            local curState = genv.PnB_State
            if curState and curState.keepAliveTwitch == true and not curState.autoPnB and not curState.isRelocating and not curState.isRejoining and not isAutoRejoinTransitioning() and not isMenuOverlayVisible() then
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

local cachedByteNetClient: any = nil
local cachedOrigSR: any = nil
local cachedOrigSU: any = nil
local cachedByteNetHbFn: any = nil
local lastByteNetScanAt: number = 0

local function isInvalidWriter(w: any): boolean
    return w == nil or type(w) ~= "table" or rawget(w, "cursor") == nil or rawget(w, "buff") == nil
end

local function guardByteNetClientTable(t: any): boolean
    if type(t) ~= "table" then return false end
    local sr = rawget(t, "sendReliable")
    local su = rawget(t, "sendUnreliable")
    if type(sr) ~= "function" or type(su) ~= "function" then return false end

    cachedByteNetClient = t
    local healed = false
    local checkSR = cachedOrigSR or sr
    local checkSU = cachedOrigSU or su

    if not rawget(t, "__pnb_guard_installed") then
        local ok1, u1 = pcall(debug.getupvalue, sr, 1)
        if ok1 and isInvalidWriter(u1) then
            pcall(debug.setupvalue, sr, 1, createDefaultWriter())
            healed = true
        end
        local ok2, u2 = pcall(debug.getupvalue, su, 1)
        if ok2 and isInvalidWriter(u2) then
            pcall(debug.setupvalue, su, 1, createDefaultWriter())
            healed = true
        end

        rawset(t, "__pnb_guard_installed", true)
        cachedOrigSR = sr
        cachedOrigSU = su

        t.sendReliable = function(a1, a2, a3)
            local okCall, r1, r2 = pcall(sr, a1, a2, a3)
            if not okCall then
                local okU, curU = pcall(debug.getupvalue, sr, 1)
                if not okU or isInvalidWriter(curU) then
                    pcall(debug.setupvalue, sr, 1, createDefaultWriter())
                end
                return nil
            end
            return r1, r2
        end

        t.sendUnreliable = function(a1, a2, a3)
            local okCall, r1, r2 = pcall(su, a1, a2, a3)
            if not okCall then
                local okU, curU = pcall(debug.getupvalue, su, 1)
                if not okU or isInvalidWriter(curU) then
                    pcall(debug.setupvalue, su, 1, createDefaultWriter())
                end
                return nil
            end
            return r1, r2
        end
    else
        local ok1, u1 = pcall(debug.getupvalue, checkSR, 1)
        if ok1 and type(u1) == "table" and rawget(u1, "buff") ~= nil and rawget(u1, "cursor") == nil then
            u1.cursor = 0
            healed = true
        end
        local ok2, u2 = pcall(debug.getupvalue, checkSU, 1)
        if ok2 and type(u2) == "table" and rawget(u2, "buff") ~= nil and rawget(u2, "cursor") == nil then
            u2.cursor = 0
            healed = true
        end
    end

    genv.__GrowbloxByteNetGuarded = true
    return healed
end

local function checkByteNetHeartbeatFn(fn: any): boolean
    if typeof(fn) ~= "function" or (islclosure ~= nil and not islclosure(fn)) then
        return false
    end
    local healed = false
    local ok1, u1 = pcall(debug.getupvalue, fn, 1)
    if ok1 and (u1 == nil or (type(u1) == "table" and rawget(u1, "buff") ~= nil and rawget(u1, "cursor") == nil)) then
        if u1 == nil then
            pcall(debug.setupvalue, fn, 1, createDefaultWriter())
        else
            u1.cursor = 0
        end
        healed = true
    end
    local ok3, u3 = pcall(debug.getupvalue, fn, 3)
    if ok3 and (u3 == nil or (type(u3) == "table" and rawget(u3, "buff") ~= nil and rawget(u3, "cursor") == nil)) then
        if u3 == nil then
            pcall(debug.setupvalue, fn, 3, createDefaultWriter())
        else
            u3.cursor = 0
        end
        healed = true
    end
    return healed
end

local function healByteNet(allowGcFallback: boolean?): boolean
    local healed = false
    if cachedByteNetClient and type(rawget(cachedByteNetClient, "sendReliable")) == "function" then
        if guardByteNetClientTable(cachedByteNetClient) then healed = true end
        if cachedByteNetHbFn and checkByteNetHeartbeatFn(cachedByteNetHbFn) then healed = true end
        return healed
    end
    if isAutoRejoinTransitioning() then return false end

    local now = os.clock()
    if lastByteNetScanAt ~= 0 and (now - lastByteNetScanAt) < (if allowGcFallback == true then 3.0 else 10.0) then
        return false
    end
    lastByteNetScanAt = now

    if type(filtergc) == "function" then
        pcall(function()
            local found = (filtergc :: any)("table", { Keys = { "sendReliable", "sendUnreliable", "start" } }, true)
            if type(found) == "table" and guardByteNetClientTable(found) then
                healed = true
            end
        end)
    end

    if getconns and RunService then
        pcall(function()
            local rNet = ReplicatedStorage:FindFirstChild("ByteNetReliable")
            local uNet = ReplicatedStorage:FindFirstChild("ByteNetUnreliable")
            if not rNet and not uNet then return end
            local ok, hConns = pcall(getconns, RunService.Heartbeat)
            if ok and type(hConns) == "table" then
                for _, conn in ipairs(hConns) do
                    local fn = conn.Function or (conn.State and conn.State.Function)
                    if fn and typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                        local okInfo, info = pcall(debug.getinfo, fn)
                        local nups = (okInfo and info and info.nups) or 0
                        if nups >= 4 then
                            local ok2, u2 = pcall(debug.getupvalue, fn, 2)
                            if ok2 and typeof(u2) == "Instance" and (u2 == rNet or u2 == uNet) then
                                cachedByteNetHbFn = fn
                                if checkByteNetHeartbeatFn(fn) then healed = true end
                                break
                            end
                        end
                    end
                end
            end
        end)
    end

    return healed
end
pcall(function() healByteNet(true) end)

task.spawn(function()
    while pnbScriptAlive do
        task.wait(5)
        if not pnbScriptAlive then break end
        if not isAutoRejoinTransitioning() then
            pcall(function() healByteNet(false) end)
        end
    end
end)

local function findWorldFromAnySource(): any
    if type(filtergc) == "function" and not isAutoRejoinTransitioning() then
        local okF, foundW = pcall(filtergc :: any, "table", { Keys = { "fg", "bg", "goTo", "touchBlocks" } }, true)
        if okF and type(foundW) == "table" then
            return foundW
        end
        local okF2, foundW2 = pcall(filtergc :: any, "table", { Keys = { "fg", "bg", "goTo" } }, true)
        if okF2 and type(foundW2) == "table" then
            return foundW2
        end
    end
    if getconns and RunService then
        local ok, rConns = pcall(getconns, RunService.RenderStepped)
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
    return nil
end

local World = findWorldFromAnySource()
if not World then
    print("[PnB] World belum aktif saat start (Lobby/Menu) — UI tetap dimuat & siap auto-bind saat masuk world.")
end

-- Hormati placedAt & punchReady alami engine (tidak menimpa World.placedAt)
local function waitTileSettledAndReady(layer: string, tx: number, ty: number)
    if not World then return end
    if type(World.placedAt) == "table" and type(World.w) == "number" then
        local lMap = World.placedAt[layer]
        if type(lMap) == "table" then
            local ts = lMap[ty * World.w + tx]
            if type(ts) == "number" then
                local rem = (ts + 0.312) - os.clock()
                if rem > 0 and rem <= 0.45 then
                    task.wait(rem)
                end
            end
        end
    end
    local readyAt = math.max(tonumber(World.punchReady) or 0, tonumber(World.actAt) or 0)
    local gap = readyAt - os.clock()
    if gap > 0 and gap <= 0.45 then
        task.wait(gap)
    end
end

-- =========================================================================
-- 🌟 GROWBLOX CORE APP CONTEXT RESOLVER (v1210 / v1945 / v916 Compatible)
-- =========================================================================
local App: any = nil
local lastAppGcScanAt = 0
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
    if type(filtergc) == "function" and not isAutoRejoinTransitioning() then
        local okI, vI = pcall(filtergc :: any, "table", { Keys = { "inv", "Items", "ItemIcon" } }, true)
        if okI and type(vI) == "table" then
            App = vI
            return App
        end
        local okF, v = pcall(filtergc :: any, "table", { Keys = { "px", "py", "inv", "world" } }, true)
        if okF and type(v) == "table" then
            App = v
            return App
        end
    end
    if getconns and RunService then
        local okR, rConns = pcall(getconns, RunService.RenderStepped)
        if okR and type(rConns) == "table" then
            for _, c in ipairs(rConns) do
                local fn = c and (c.Function or (c.State and c.State.Function))
                if type(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okInfo, info = pcall(debug.getinfo, fn)
                    local nups = (okInfo and info and info.nups) or 0
                    for i = 1, math.min(nups, 16) do
                        local u = safeGetUpvalue(fn, i)
                        if type(u) == "table" and rawget(u, "Items") and rawget(u, "inv") and (rawget(u, "ItemIcon") or rawget(u, "world")) then
                            App = u
                            return App
                        elseif typeof(u) == "function" and (islclosure == nil or islclosure(u)) then
                            for j = 1, 10 do
                                local sub = safeGetUpvalue(u, j)
                                if type(sub) == "table" and rawget(sub, "Items") and rawget(sub, "inv") and (rawget(sub, "ItemIcon") or rawget(sub, "world")) then
                                    App = sub
                                    return App
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    if getgc and World and type(filtergc) ~= "function" and not isAutoRejoinTransitioning() then
        local now = os.clock()
        if lastAppGcScanAt == 0 or (now - lastAppGcScanAt) >= 10.0 then
            lastAppGcScanAt = now
            local ok, objs = safeGetGc(false)
            if ok and type(objs) == "table" then
                for _, v in ipairs(objs) do
                    if type(v) == "function" and (islclosure == nil or islclosure(v)) then
                        for i = 1, 6 do
                            local u = safeGetUpvalue(v, i)
                            if type(u) == "table" and rawget(u, "Items") and rawget(u, "inv") and rawget(u, "world") then
                                App = u
                                return App
                            end
                        end
                    end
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
                    break
                end
            end
        end)
        if backpack and type(backpack.slots) == "table" then return backpack end
    end

    -- Source 6: filtergc matching slots & capacity (bebas getgc(true))
    local nowH = os.clock()
    if type(filtergc) == "function" and (nowH - lastHeapScan) > (force and 2 or 12) then
        lastHeapScan = nowH
        local okF1, inv1 = pcall(filtergc :: any, "table", { Keys = { "slots", "capacity", "selected" } }, true)
        if okF1 and type(inv1) == "table" and type(rawget(inv1, "slots")) == "table" then
            backpack = inv1
            return backpack
        end
        local okF2, inv2 = pcall(filtergc :: any, "table", { Keys = { "slots", "capacity", "select" } }, true)
        if okF2 and type(inv2) == "table" and type(rawget(inv2, "slots")) == "table" then
            backpack = inv2
            return backpack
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

local function ensureItemDB(_force: boolean?): any
    if ItemDB and rawget(ItemDB, 2) then return ItemDB end

    -- Source 0: App Context (Instant <0.001ms di Growblox v1210 / v1945 / v2003 / v916)
    local app = resolveAppContext()
    if app and type(app.Items) == "table" and rawget(app.Items, 2) then
        ItemDB = app.Items
        return ItemDB
    end

    -- Source 1: SharedFolder (non-blocking tanpa WaitForChild 2 detik)
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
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
                local sEntry2 = not ItemDB and rawget(sTable, 2) or nil
                if type(sEntry2) == "table" and rawget(sEntry2, "name") == "Dirt" then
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
            local u15Entry2 = type(u15) == "table" and rawget(u15, 2) or nil
            if type(u15Entry2) == "table" and rawget(u15Entry2, "name") == "Dirt" then
                ItemDB = u15
            end
        end)
        if ItemDB and rawget(ItemDB, 2) then return ItemDB end
    end

    -- Source 5: hitFn upvalues (live game engine)
    if hitFn then
        for _, up in ipairs(safeGetUpvalues(hitFn)) do
            local upEntry2 = type(up) == "table" and rawget(up, 2) or nil
            if type(upEntry2) == "table" and rawget(upEntry2, "name") == "Dirt" then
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

    -- Source 7: filtergc / getgc(false) closure search (bebas getgc(true))
    if type(filtergc) == "function" and not isAutoRejoinTransitioning() then
        local okF, fns = pcall(filtergc :: any, "function", { Name = "turning" }, false)
        if okF and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okInfo, info = pcall(debug.getinfo, fn)
                    local nups = (okInfo and info and info.nups) or 0
                    for i = 1, nups do
                        local u = safeGetUpvalue(fn, i)
                        local uEntry2 = type(u) == "table" and rawget(u, 2) or nil
                        if type(uEntry2) == "table" and rawget(uEntry2, "name") == "Dirt" then
                            ItemDB = u
                            return ItemDB
                        end
                    end
                end
            end
        end
    elseif type(filtergc) ~= "function" and getgc and not isAutoRejoinTransitioning() then
        local okF, fns = safeGetGc(false)
        if okF and type(fns) == "table" then
            for _, fn in ipairs(fns) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okInfo, info = pcall(debug.getinfo, fn)
                    local n = okInfo and info and info.name
                    if n == "turning" or n == "set" or n == "pop" then
                        local nups = (okInfo and info and info.nups) or 0
                        for i = 1, nups do
                            local u = safeGetUpvalue(fn, i)
                            local uEntry2 = type(u) == "table" and rawget(u, 2) or nil
                            if type(uEntry2) == "table" and rawget(uEntry2, "name") == "Dirt" then
                                ItemDB = u
                                return ItemDB
                            end
                        end
                    end
                end
            end
        end
    end

    return ItemDB
end

local function ensureItemIcon(_force: boolean?): any
    if ItemIcon and type(rawget(ItemIcon, "new")) == "function" and type(rawget(ItemIcon, "set")) == "function" and type(rawget(ItemIcon, "setImage")) == "function" then
        return ItemIcon
    end
    ItemIcon = nil

    -- Source 0: App Context (Instant <0.001ms)
    local app = resolveAppContext()
    if app and type(app.ItemIcon) == "table" and type(rawget(app.ItemIcon, "new")) == "function" and type(rawget(app.ItemIcon, "setImage")) == "function" then
        ItemIcon = app.ItemIcon
        return ItemIcon
    end

    -- Source 1: SharedFolder (non-blocking)
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    if SharedFolder and SharedFolder:FindFirstChild("ItemIcon") then
        pcall(function() ItemIcon = r(SharedFolder.ItemIcon) end)
        if ItemIcon and type(rawget(ItemIcon, "new")) == "function" and type(rawget(ItemIcon, "setImage")) == "function" then
            return ItemIcon
        end
        ItemIcon = nil
    end

    -- Source 2: shared table scan
    for _, sTable in pairs(shared) do
        if type(sTable) == "table" then
            pcall(function()
                local mod = rawget(sTable, "ItemIcon") or (sTable.FindFirstChild and sTable:FindFirstChild("ItemIcon")) or rawget(sTable, "XvvW1zTmyjk")
                if mod then
                    local req = r(mod)
                    if type(req) == "table" and type(rawget(req, "new")) == "function" and type(rawget(req, "setImage")) == "function" then
                        ItemIcon = req
                    end
                end
                if not ItemIcon and type(rawget(sTable, "new")) == "function" and type(rawget(sTable, "set")) == "function" and type(rawget(sTable, "setImage")) == "function" then
                    ItemIcon = sTable
                end
            end)
            if ItemIcon and type(rawget(ItemIcon, "new")) == "function" and type(rawget(ItemIcon, "setImage")) == "function" then
                return ItemIcon
            end
            ItemIcon = nil
        end
    end

    -- Source 3: filtergc khusus modul ItemIcon asli (harus punya setImage agar tidak salah ambil modul Emote)
    if type(filtergc) == "function" and not isAutoRejoinTransitioning() then
        local okI, v = pcall(filtergc :: any, "table", { Keys = { "new", "set", "setImage" } }, true)
        if okI and type(v) == "table" and type(rawget(v, "new")) == "function" and type(rawget(v, "set")) == "function" and type(rawget(v, "setImage")) == "function" then
            ItemIcon = v
            return ItemIcon
        end
    end

    return ItemIcon
end

local function ensureNet(_force: boolean?): any
    if Net and rawget(Net, "drop") then return Net end
    local SharedFolder = ReplicatedStorage:FindFirstChild("Shared")
    if SharedFolder and SharedFolder:FindFirstChild("Net") then
        pcall(function() Net = r(SharedFolder.Net) end)
        if Net and rawget(Net, "drop") then return Net end
    end
    if type(filtergc) == "function" and not isAutoRejoinTransitioning() then
        local okN, v = pcall(filtergc :: any, "table", { Keys = { "treeChanged", "tileChanged", "drop" } }, true)
        if okN and type(v) == "table" then
            Net = v
            return Net
        end
    end
    return Net
end

-- Inisialisasi awal
pcall(ensureItemDB)
pcall(ensureItemIcon)
pcall(ensureNet)

local function PnB_throttle(fn: any, getCached: any, isValid: any, okTtl: number, missTtl: number): any
    local last = 0
    return function(...)
        local force = select(1, ...) == true
        local cached = getCached()
        local valid = false
        if cached ~= nil then
            local okV, res = pcall(isValid, cached)
            valid = okV and res == true
        end
        local gap = valid and okTtl or missTtl
        if not force and last > 0 and (os.clock() - last) < gap then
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
    1e9, 1) :: any
ensureItemIcon = PnB_throttle(
    ensureItemIcon,
    function() return ItemIcon end,
    function(d) return (d and type(rawget(d, "new")) == "function" and type(rawget(d, "setImage")) == "function") end,
    1e9, 1) :: any
ensureNet = PnB_throttle(
    ensureNet,
    function() return Net end,
    function(d) return (d and rawget(d, "drop") ~= nil) end,
    1e9, 5) :: any

-- Resolusi Sfx, Net, Roles, AreaLock via App Context, filtergc, & plantSeed (bebas getgc(true))
do
    local app0 = resolveAppContext()
    if app0 and type(app0.Sfx) == "table" then
        Sfx = app0.Sfx
    end
    if type(filtergc) == "function" then
        if not Net then
            local okN, foundN = pcall(filtergc :: any, "table", { Keys = { "treeChanged", "tileChanged", "tile" } }, true)
            if okN and type(foundN) == "table" then Net = foundN end
        end
        if not Roles then
            local okR, foundR = pcall(filtergc :: any, "table", { Keys = { "isModerator", "isDeveloper", "isStaff" } }, true)
            if okR and type(foundR) == "table" then Roles = foundR end
        end
        if not AreaLock then
            local okA, foundA = pcall(filtergc :: any, "table", { Keys = { "hasAccess", "canBreak" } }, true)
            if okA and type(foundA) == "table" then AreaLock = foundA end
        end
        if not Sfx then
            local okS, foundS = pcall(filtergc :: any, "table", { Keys = { "play", "playAt" } }, true)
            if okS and type(foundS) == "table" then Sfx = foundS end
        end
    elseif getgc then
        local okF, fns = safeGetGc(false)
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

    if type(filtergc) == "function" then
        if not hitFn then
            local okH, fnsH = pcall(filtergc :: any, "function", { Name = "hit" }, false)
            if okH and type(fnsH) == "table" then
                for _, fn in ipairs(fnsH) do
                    if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                        local okI, info = pcall(function() return debug.getinfo(fn) end)
                        if okI and info and (info.nups or 0) >= 20 then
                            hitFn = fn
                            break
                        end
                    end
                end
            end
        end
        if not setTileFn then
            local okS, fnsS = pcall(filtergc :: any, "function", { Name = "setTile" }, false)
            if okS and type(fnsS) == "table" then
                for _, fn in ipairs(fnsS) do
                    if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                        local okU, ups = pcall(function() return debug.getupvalues(fn) end)
                        if okU and type(ups) == "table" then
                            for _, up in ipairs(ups) do
                                if isMainState(up) and (paramCount(fn) == 6 or paramCount(fn) == 5 or paramCount(fn) == -1) then
                                    setTileFn = fn
                                    break
                                end
                            end
                        end
                    end
                    if setTileFn then break end
                end
            end
        end
    end

    if (not hitFn or not setTileFn) and getgc then
        local ok, funcs = pcall(function() return (getgc :: any)(false) end)
        if ok and type(funcs) == "table" and #funcs > 0 then
            for _, fn in ipairs(funcs) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okI, info = pcall(function() return debug.getinfo(fn) end)
                    local fnName = okI and info and info.name
                    local nups = okI and info and info.nups or 0
                    if fnName == "hit" and not hitFn then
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
local renderConns = if type(getconns) == "function" then (select(2, pcall(getconns, RunService.RenderStepped))) else nil
local gameStepFn: any
for _, c in ipairs((type(renderConns) == "table" and renderConns) or {}) do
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

local function safeHit(tx: number, ty: number, _isFg: boolean?): boolean
    elevate()
    local cleanX = math.clamp(math.floor(tonumber(tx) or 0), 0, 65535)
    local cleanY = math.clamp(math.floor(tonumber(ty) or 0), 0, 65535)
    waitTileSettledAndReady(if _isFg == false then "bg" else "fg", cleanX, cleanY)

    local punched = false
    -- 1. Panggil native engine hit dengan arg 3 = false agar animasi tangan, sound & punchEvent natural
    if realHitFn then
        local okH = pcall(realHitFn, cleanX, cleanY, false)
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
    if not punched and not isAutoRejoinTransitioning() then
        pcall(function() healByteNet(true) end)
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
    autoClaim = true, -- status runtime worker (dijeda sementara saat drop seed)
    autoCollect = true, -- pilihan user lewat tombol (default nyala)
    direction = "Kanan",
    mode = "Custom (1-Blok)",
    -- Default tile terpilih: baris Tengah + Bawah (Kiri, Badan/Tengah, Kanan); baris Atas tidak dipilih
    customTiles = {
        ["-1,-1"] = true, ["0,-1"] = true, ["1,-1"] = true,
        ["-1,0"] = true, ["0,0"] = true, ["1,0"] = true,
    } :: {[string]: boolean},
    offsetY = 0,
    placeDelay = 0.16,
    keepAliveTwitch = false, -- true = goyang D/A kecil tiap 2.5 menit (default diam di tempat)
    punchDelay = 0.23, -- Kecepatan pukul default aman >= 0.22s (PUNCH_EVERY v916)
    maxCollectRange = 1.95, -- Radius 1-Blok Presisi (Kiri, Kanan, Atas Kepala, Diagonal 1-Blok, 2-Blok Ditolak)
    seedDropPos = (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos and {x = math.floor(genv.AutoBreakCustom.SeedDropPos.x), y = math.floor(genv.AutoBreakCustom.SeedDropPos.y)}) :: {x: number, y: number}?,
    targetSeedId = (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID)) :: number?,
    seedDropThreshold = 195,
    nextDropAttempt = 0,
    lastPlaceAt = 0, -- waktu terakhir menaruh blok (untuk jeda put -> pukul)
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
    if type(filtergc) == "function" then
        if not currentWorldFn then
            local okC, fnC = pcall(filtergc :: any, "function", { Name = "currentWorld" }, true)
            if okC and type(fnC) == "function" then currentWorldFn = fnC end
        end
        if not enterWorldFn then
            local okE, fnE = pcall(filtergc :: any, "function", { Name = "enterWorld" }, true)
            if okE and type(fnE) == "function" then enterWorldFn = fnE end
        end
        if currentWorldFn and enterWorldFn then return end
    end
    if type(filtergc) ~= "function" and getgc then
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

    -- Layer 1: Panggilan fungsi engine resmi (App.enterWorld, World.enter, World.warp, enterWorld, warp, enter)
    local app = resolveAppContext()
    local w = World or findWorldFromAnySource()
    local directEnter = (app and app.enterWorld) or (w and w.enter) or enterWorldFn or enterFn
    if type(directEnter) == "function" then
        local okCall, okEnter = pcall(directEnter, targetWorld)
        if okCall and okEnter == true then return end
    end
    if w and type(w.warp) == "function" then pcall(function() w.warp(targetWorld) end) end
    if type(warpFn) == "function" then pcall(function() warpFn(targetWorld) end) end

    -- Layer 2: Chat warp command (/warp <world>) saat berada di world
    pcall(function()
        local tcs = game:GetService("TextChatService")
        if tcs and tcs.TextChannels and tcs.TextChannels:FindFirstChild("RBXGeneral") then
            (tcs.TextChannels.RBXGeneral :: any):SendAsync("/warp " .. targetWorld)
        end
    end)

    -- Layer 3: UI otomatis jika di MenuGui (aman PC & Delta mobile)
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
                    if type(firesignal) == "function" then
                        pcall(firesignal, joinBtn.MouseButton1Click)
                        pcall(firesignal, joinBtn.Activated)
                    end
                    if type(getconns) == "function" then
                        for _, sig in ipairs({joinBtn.MouseButton1Click, joinBtn.Activated}) do
                            local okC, conns = pcall(getconns, sig)
                            if okC and type(conns) == "table" then
                                for _, conn in ipairs(conns) do
                                    pcall(function() conn:Fire() end)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

rehookWorldPointers = function()
    App = nil
    World = nil
    dropsTable = nil
    backpack = nil
    World = findWorldFromAnySource()
    resolveAppContext()
    if World and World.dropList then
        pcall(function()
            dropsTable = PnB_getDropList()
        end)
    end
    refreshBackpackReference(true)
    ensureItemDB(true)
    ensureItemIcon(true)
end

-- 🔁 Bind ulang hitFn/setTileFn setelah masuk world baru (tanpa menimpa placedAt)
local function rebindEngineHooks()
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

local function waitPlayerSettled(maxWait: number)
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    local tEnd = os.clock() + maxWait
    local last = PnB_getPX() or 0
    local stableTicks = 0
    task.wait(0.03)
    while os.clock() < tEnd do
        local now = PnB_getPX() or last
        if math.abs(now - last) < 0.008 then
            stableTicks += 1
            if stableTicks >= 2 then return end
        else
            stableTicks = 0
        end
        last = now
        task.wait(0.03)
    end
end

local function getOptimalStandX(tileX: number, _dirStr: string?): number
    return tileX + 0.50 -- Dead center (HW = 0.30 -> margin 0.20 aman kiri & kanan)
end

local function alignToStand(targetTileX: number, dirStr: string?, targetXOverride: number?)
    elevate()
    local targetX = targetXOverride or getOptimalStandX(targetTileX, dirStr)
    local curX = PnB_getPX() or targetX
    if math.abs(curX - targetX) <= 0.09 then
        sendKeySafe(Enum.KeyCode.A, false)
        sendKeySafe(Enum.KeyCode.D, false)
        return
    end
    waitPlayerSettled(0.25)
    for _ = 1, 6 do
        local live = PnB_getPX() or targetX
        local diff = targetX - live
        if math.abs(diff) <= 0.07 then break end
        local key = (diff > 0) and Enum.KeyCode.D or Enum.KeyCode.A
        local other = (diff > 0) and Enum.KeyCode.A or Enum.KeyCode.D
        sendKeySafe(other, false)
        sendKeySafe(key, true)
        local hold = if math.abs(diff) > 0.28 then 0.038 elseif math.abs(diff) > 0.14 then 0.022 else 0.012
        task.wait(hold)
        sendKeySafe(key, false)
        waitPlayerSettled(0.14)
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
end

local function walkToTile(targetX: number, targetY: number?, timeoutSec: number?): boolean
    local maxTime = os.clock() + (timeoutSec or 6.0)
    local targetSafeX = targetX + 0.50
    local arrived = false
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

        if math.abs(diffX) <= 0.28 and isArrivedY then
            arrived = true
            break
        end

        local moveKey = (diffX > 0) and Enum.KeyCode.D or Enum.KeyCode.A
        local stopKey = (diffX > 0) and Enum.KeyCode.A or Enum.KeyCode.D
        sendKeySafe(stopKey, false)
        sendKeySafe(moveKey, true)

        task.wait(0.02)
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    if arrived then
        waitPlayerSettled(0.28)
        alignToStand(targetX, state.direction, targetSafeX)
    end
    local finalX = PnB_getPX() or targetSafeX
    return math.abs(targetSafeX - finalX) <= 0.35
end

-- 🎯 BALIK KE POS BERDIRI PRESISI (dipakai setelah ambil stok / drop seed / 2-Far)
local function returnToStand(tileX: number, tileY: number, dirStr: string): boolean
    elevate()
    local optimalX = getOptimalStandX(tileX, dirStr)
    do
        -- Sudah pas & diam: JANGAN gerak sama sekali
        local x0 = PnB_getPX() or optimalX
        local y0 = PnB_getPY() or (tileY + 0.5)
        if math.abs(x0 - optimalX) <= 0.09 and math.abs(math.floor(y0) - tileY) <= 1 then
            return true
        end
    end
    for _ = 1, 3 do
        local curX = PnB_getPX() or optimalX
        local curY = PnB_getPY() or (tileY + 0.5)
        local offY = math.abs(math.floor(curY) - tileY) > 1

        -- 1. Jauh / beda tinggi: jalan kasar dulu (sudah otomatis settle + center)
        if math.abs(curX - optimalX) > 0.45 or offY then
            walkToTile(tileX, tileY, 6.0)
        else
            alignToStand(tileX, dirStr, optimalX)
        end

        local fx = PnB_getPX() or optimalX
        local fy = PnB_getPY() or (tileY + 0.5)
        if math.abs(fx - optimalX) <= 0.11 and math.abs(math.floor(fy) - tileY) <= 1 then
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
        if d and not d.taken and not d.taking and not d.pending and not d.display and (d.n or 0) > 0 and d.x and d.y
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

-- Cache index database farmable agar pencarian picker instan (<0.5ms per ketikan)
type IndexedBlock = { id: number, name: string, rawLower: string, cleanLower: string, isBg: boolean }
local farmableDbIndex: { IndexedBlock } = {}
local dbIndexBuilt: boolean = false
local dbIndexBuilding: boolean = false

local function ensureFarmableDbIndex(forceResync: boolean?)
    if forceResync then
        dbIndexBuilt = false
        table.clear(farmableDbIndex)
    end
    if dbIndexBuilt or dbIndexBuilding then return end
    if not ItemDB or not rawget(ItemDB, 2) then
        ensureItemDB(true)
    end
    local items = ItemDB
    if type(items) ~= "table" then return end

    dbIndexBuilding = true
    task.spawn(function()
        local list: { IndexedBlock } = {}
        local scanned = 0
        for id, it in pairs(items) do
            if not pnbScriptAlive then
                dbIndexBuilding = false
                return
            end
            if type(id) == "number" and type(it) == "table" and it.name and isPlaceableFarmableItem(id) then
                local rawName = it.name
                local cleanName = removeColorAndSymbols(rawName)
                table.insert(list, {
                    id = id,
                    name = rawName,
                    rawLower = string.lower(rawName):gsub("%s+", ""),
                    cleanLower = string.lower(cleanName):gsub("%s+", ""),
                    isBg = it.background == true,
                })
            end
            scanned += 1
            if scanned % 2500 == 0 then
                task.wait()
            end
        end
        table.sort(list, function(a, b)
            return a.id < b.id
        end)
        farmableDbIndex = list
        dbIndexBuilt = true
        dbIndexBuilding = false
        if pickerModal and pickerModal.Visible and populateBlockPicker then
            populateBlockPicker(searchBox and searchBox.Text or "", true)
        end
    end)
end

-- Warm-up cache ItemDB, ItemIcon, & index database di latar belakang tanpa blocking UI
task.spawn(function()
    for _ = 1, 10 do
        if not pnbScriptAlive then break end
        if not ItemDB or not rawget(ItemDB, 2) then pcall(function() ensureItemDB(true) end) end
        if not ItemIcon or type(rawget(ItemIcon, "setImage")) ~= "function" then pcall(function() ensureItemIcon(true) end) end
        if ItemDB and rawget(ItemDB, 2) and not dbIndexBuilt then
            ensureFarmableDbIndex(false)
        end
        if ItemDB and rawget(ItemDB, 2) and ItemIcon and type(rawget(ItemIcon, "setImage")) == "function" then
            if updatePickButton then pcall(updatePickButton) end
            break
        end
        task.wait(0.35)
    end
end)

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

local function setActiveBlock(id: number?, name: string?)
    state.selectedBlockId = id
    state.selectedBlockName = name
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
-- ⚡ ULTRA CLEAN DROP COLLECTION (100% Native - Parallel Fast Engine)
-- =========================================================================
local MAX_INFLIGHT_TAKES = 6
local STALE_TAKING_TIMEOUT = 6.5
local REFUSED_COOLDOWN = 1.05

local function healDropState(d: any, now: number, resetFailedIfReady: boolean?)
    if type(d) ~= "table" then return end
    if d.taking and (now - (d.takingAt or 0)) > STALE_TAKING_TIMEOUT then
        d.taking = false
        d.takingAt = nil
        d.flown = nil
        if d.frame then
            pcall(function() d.frame.Visible = not d.culled end)
        end
    elseif d.flown and not d.taking and d.frame then
        d.flown = nil
        pcall(function() d.frame.Visible = not d.culled end)
    end
    if resetFailedIfReady and d.failedUntil and now >= d.failedUntil then
        local refusedAge = d.refused and (now - d.refused) or math.huge
        if refusedAge >= REFUSED_COOLDOWN then
            d.failedUntil = nil
        end
    end
end

local function healWorldDrops(dropList: any?, resetFailedIfReady: boolean?)
    pcall(function()
        local list = dropList or PnB_getDropList() or dropsTable
        if type(list) ~= "table" then return end
        local now = os.clock()
        for _, d in ipairs(list) do
            healDropState(d, now, resetFailedIfReady)
        end
    end)
end

local function isDropTileSolid(app: any, dx: number, dy: number): boolean
    if not app then return false end
    local solidFn = (type(app.solidAt) == "function" and app.solidAt)
        or (app.world and type(app.world.solidAt) == "function" and app.world.solidAt)
    if not solidFn then return false end
    local ok, isSolid = pcall(solidFn, math.floor(dx), math.floor(dy))
    return ok and isSolid == true
end

local function canAcceptDrop(bp: any, dropId: number): (boolean, number)
    if dropId == 112 then
        return true, math.huge
    end
    if bp then
        local room: number
        if type(bp.room) == "function" then
            local okR, rVal = pcall(function() return bp:room(dropId) end)
            room = (okR and type(rVal) == "number") and rVal or (200 - PnB_getItemCount(dropId))
        else
            room = 200 - PnB_getItemCount(dropId)
        end
        return room > 0, math.max(0, room)
    end
    return true, math.huge
end

local function isSeedDropTileMatch(sPos: any, sId: number?, d: any): boolean
    if not sPos or not sId or not d or d.id ~= sId then
        return false
    end
    if type(d.x) ~= "number" or type(d.y) ~= "number" then
        return false
    end
    if math.floor(d.x) == sPos.x and math.floor(d.y) == sPos.y then
        return true
    end
    local sx = d.x - (sPos.x + 0.50)
    local sy = d.y - (sPos.y + 0.50)
    return (sx * sx + sy * sy) <= 0.42
end

local function collectDropSync(u13: any): boolean
    if not u13 or type(u13.uid) ~= "number" or (u13.n or 0) <= 0 or u13.taken or u13.pending or u13.display then return false end
    if not World then return false end -- masih di lobby / World belum ter-bind
    local now = os.clock()
    healDropState(u13, now, true)
    if u13.taking then return false end
    if u13.failedUntil and now < u13.failedUntil then return false end
    if u13.refused and (now - u13.refused) < REFUSED_COOLDOWN then return false end
    -- 🛡️ Cooldown readyAt (delay setelah player drop, cegah server menolak take packet)
    if u13.readyAt and now < u13.readyAt then return false end

    local app = resolveAppContext()
    if isDropTileSolid(app, u13.x or 0, u13.y or 0) then
        return false
    end

    elevate()
    u13.armed = true

    local bp = refreshBackpackReference()
    local allowed, roomLimit = canAcceptDrop(bp, u13.id)
    local n = u13.n or 1
    if u13.id ~= 112 then
        n = math.min(u13.n or 1, roomLimit)
    end

    if not allowed or n <= 0 then
        u13.failedUntil = now + 1.0
        if app and app.invUI and app.invUI.bubble then
            pcall(app.invUI.bubble, "(backpack full)")
        end
        return false
    end

    local preN = tonumber(u13.n) or n
    u13.taking = true
    u13.takingAt = now

    -- 💎 Non-blocking spawn: takeDrop me-yield coroutine menunggu respon server ("took")
    task.spawn(function()
        local cleanUid = math.clamp(math.floor(tonumber(u13.uid) or 0), 0, 4294967295)
        local cleanN = math.clamp(math.floor(tonumber(n) or 1), 1, 65535)
        local success, err = pcall(World.takeDrop, cleanUid, cleanN)
        u13.taking = false
        u13.takingAt = nil
        if not success then
            pcall(healByteNet, true)
        end

        if success and type(err) == "number" and err > 0 then
            u13.failCount = 0
            u13.failedUntil = nil
            u13.refused = nil
            local curApp = resolveAppContext()

            -- 🌟 Sfx & Animasi terbang ke tas (resmi game engine)
            pcall(function()
                if Sfx and Sfx.play then
                    if u13.id == 112 then
                        Sfx.play("gem_pickup", "object_collect")
                    else
                        Sfx.play("object_collect")
                    end
                end
                if curApp and type(curApp.flyToBackpack) == "function" and not u13.flown then
                    u13.flown = true
                    local px = curApp.PX or 64
                    local vl = curApp.viewLeft or 0
                    local vt = curApp.viewTop or 0
                    curApp.flyToBackpack(u13.id, Vector2.new((u13.x - vl) * px, (u13.y - vt) * px))
                end
            end)

            -- 🎒 Update tas lokal + sync Net bila inventori penuh/desync & console log resmi
            pcall(function()
                if u13.id ~= 112 then
                    local addedAmount = 0
                    if curApp and curApp.inv and type(curApp.inv.add) == "function" then
                        local okA, resA = pcall(function() return curApp.inv:add(u13.id, err) end)
                        if okA and type(resA) == "number" then
                            addedAmount = resA
                        elseif okA then
                            addedAmount = err
                        end
                    elseif bp and type(bp.add) == "function" then
                        local okB, resB = pcall(function() return bp:add(u13.id, err) end)
                        if okB and type(resB) == "number" then
                            addedAmount = resB
                        elseif okB then
                            addedAmount = err
                        end
                    end
                    if addedAmount < err then
                        task.spawn(function()
                            local netMod = ensureNet()
                            if netMod and type(netMod.call) == "function" then
                                local okS, invRes = pcall(netMod.call, "GetInventory")
                                if okS and type(invRes) == "table" and type(invRes.slots) == "table" and curApp and type(curApp.syncInventory) == "function" then
                                    pcall(curApp.syncInventory, invRes.slots, invRes.capacity)
                                end
                            end
                        end)
                    end
                    if curApp and curApp.inv and curApp.inv.changed then
                        pcall(function() curApp.inv.changed:Fire() end)
                    end
                    if curApp and curApp.invUI and type(curApp.invUI.refresh) == "function" then
                        pcall(curApp.invUI.refresh)
                    end
                    local v1 = ItemDB and ItemDB[u13.id]
                    if v1 and curApp and curApp.invUI and curApp.invUI.console then
                        pcall(curApp.invUI.console, string.format("`5[``Collect`5]`` You collected `w%d %s``!", err, v1.name))
                    end
                else
                    if curApp and curApp.invUI and curApp.invUI.addGems then
                        pcall(curApp.invUI.addGems, err)
                    end
                end
            end)

            if updatePickButton then
                pcall(updatePickButton)
            end

            -- 🧹 Sinkronkan drop aman: cegah double-subtract / menghapus visual drop yang masih ada di server
            pcall(function()
                local dList = PnB_getDropList()
                local stillListed = dList and table.find(dList, u13) ~= nil
                local currentN = tonumber(u13.n) or 0
                local expectedAfter = math.max(0, preN - err)

                if stillListed and currentN > expectedAfter and not u13.taken then
                    local remainingN = math.max(0, currentN - err)
                    if curApp and type(curApp.setDropCount) == "function" then
                        pcall(curApp.setDropCount, u13, remainingN)
                    elseif setDropCount then
                        pcall(setDropCount, u13, remainingN)
                    else
                        u13.n = remainingN
                        if remainingN <= 0 and dList then
                            local idx = table.find(dList, u13)
                            if idx then table.remove(dList, idx) end
                            if u13.frame then
                                pcall(function() u13.frame:Destroy() end)
                                u13.frame = nil
                            end
                        end
                    end
                    if remainingN <= 0 then
                        u13.taken = true
                    else
                        u13.flown = nil
                        if u13.frame then
                            pcall(function() u13.frame.Visible = not u13.culled end)
                        end
                    end
                elseif stillListed and currentN > 0 then
                    u13.flown = nil
                    if u13.frame then
                        pcall(function() u13.frame.Visible = not u13.culled end)
                    end
                end
            end)
        else
            -- Refused / gagal oleh server: cooldown standar 1.05s tanpa merusak frame asli
            local failNow = os.clock()
            u13.failCount = (u13.failCount or 0) + 1
            u13.refused = failNow
            u13.failedUntil = failNow + REFUSED_COOLDOWN
            u13.flown = nil
            if u13.frame then
                pcall(function() u13.frame.Visible = not u13.culled end)
            end
        end
    end)

    return true
end

local function vacuumNearbyDrops()
    if not state.autoClaim or not state.autoCollect then return end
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

        local app = resolveAppContext()
        local bp = refreshBackpackReference()
        local maxRange = state.maxCollectRange or 1.95
        local maxRangeSq = maxRange * maxRange
        local sPos = state.seedDropPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos)
        local sId = state.targetSeedId
            or (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID))
            or findMatchingSeedId(state.selectedBlockId)

        local inFlight = 0
        local targets = {}
        for i = 1, totalDrops do
            local d = list[i]
            if d then
                healDropState(d, now, true)
                if d.taking then
                    inFlight = inFlight + 1
                elseif not d.taken and not d.pending and not d.display and type(d.uid) == "number" and (d.n or 0) > 0 and d.x and d.y then
                    local readyOk = not d.readyAt or now >= d.readyAt
                    local failedOk = not (d.failedUntil and now < d.failedUntil)
                    local refusedOk = not (d.refused and (now - d.refused) < REFUSED_COOLDOWN)
                    if readyOk and failedOk and refusedOk and not isDropTileSolid(app, d.x, d.y) then
                        local dx = d.x - curX
                        local aabbBound = maxRange + 0.5
                        if dx <= aabbBound and dx >= -aabbBound then
                            local dy = d.y - curY
                            if dy <= aabbBound and dy >= -(maxRange + 2.2) then
                                if not isSeedDropTileMatch(sPos, sId, d) and canAcceptDrop(bp, d.id) then
                                    local clampedY = math.clamp(d.y, curY - 2.0, curY)
                                    local cdy = d.y - clampedY
                                    local distSq = dx * dx + cdy * cdy
                                    if distSq <= maxRangeSq then
                                        table.insert(targets, {drop = d, distSq = distSq})
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end

        local slotsAvailable = MAX_INFLIGHT_TAKES - inFlight
        if #targets > 0 and slotsAvailable > 0 then
            if #targets > 1 then
                table.sort(targets, function(a, b) return a.distSq < b.distSq end)
            end
            local dispatched = 0
            for _, entry in ipairs(targets) do
                if not state.autoClaim or not state.autoCollect or dispatched >= slotsAvailable then break end
                if collectDropSync(entry.drop) then
                    dispatched = dispatched + 1
                end
            end
        end
    end)

    isScanningDrops = false
end

local function startClaimWorker()
    isScanningDrops = false
    if state.claimThread then
        task.cancel(state.claimThread)
        state.claimThread = nil
    end
    healWorldDrops(nil, true)

    state.claimThread = task.spawn(function()
        elevate()
        print("[PnB AutoClaim] Background Claim Worker berjalan (Fast Parallel 0.15s).")
        while pnbScriptAlive and state.autoClaim do
            if World and rawget(World, "fg") and not isAutoRejoinTransitioning() and not isMenuOverlayVisible() then
                vacuumNearbyDrops()
                task.wait(0.15)
            else
                task.wait(0.45)
            end
        end
        print("[PnB AutoClaim] Background Claim Worker berhenti.")
    end)
end

-- 🛡️ Tunggu paralel sejenak KHUSUS jika ada drop yang masih berada di dalam tile solid/hard
-- agar block keras berikutnya tidak menimpa drop sebelum server selesai memproses takeDrop.
local function waitBrokenTilesDropsCleared(tiles: {{x: number, y: number}}, blockId: number?)
    if not state.autoClaim or not state.autoCollect then return end
    healWorldDrops(nil, true)
    vacuumNearbyDrops()

    local it = blockId and ItemDB and ItemDB[blockId]
    local isSolidBlock = type(it) == "table" and it.background ~= true and it.solid == true
    if not isSolidBlock then
        return
    end

    local bp = refreshBackpackReference()
    local maxRange = state.maxCollectRange or 1.95
    local maxRangeSq = maxRange * maxRange
    local curX = PnB_getPX() or (state.standPos and (state.standPos.x + 0.50)) or 0
    local curY = PnB_getPY() or (state.standPos and (state.standPos.y + 0.50)) or 0
    local sPos = state.seedDropPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos)
    local sId = state.targetSeedId
        or (genv.AutoBreakCustom and tonumber(genv.AutoBreakCustom.TargetSeedID))
        or findMatchingSeedId(state.selectedBlockId)

    local function countPendingTileDrops(): (number, boolean)
        local list = PnB_getDropList()
        if not list then return 0, false end
        local now = os.clock()
        local pendingCount = 0
        local anyInFlight = false
        for i = 1, #list do
            local d = list[i]
            if d and not d.taken and not d.pending and not d.display and type(d.uid) == "number" and (d.n or 0) > 0 and d.x and d.y then
                healDropState(d, now, true)
                local skip = (d.skipUntil and now < d.skipUntil) or ((d.failCount or 0) >= 2)
                if not skip and not isSeedDropTileMatch(sPos, sId, d) and canAcceptDrop(bp, d.id) then
                    local rdx = d.x - curX
                    local cdy = d.y - math.clamp(d.y, curY - 2.0, curY)
                    if (rdx * rdx + cdy * cdy) <= maxRangeSq then
                        for _, t in ipairs(tiles) do
                            if math.abs(d.x - (t.x + 0.5)) <= 0.72 and math.abs(d.y - (t.y + 0.5)) <= 0.72 then
                                pendingCount += 1
                                if d.taking then anyInFlight = true end
                                break
                            end
                        end
                    end
                end
            end
        end
        return pendingCount, anyInFlight
    end

    local countNow = countPendingTileDrops()
    if countNow == 0 then return end

    local deadline = os.clock() + 1.35
    local idleSince: number? = nil
    while state.autoPnB and state.autoClaim and state.autoCollect and os.clock() < deadline do
        vacuumNearbyDrops()
        local rem, inFlight = countPendingTileDrops()
        if rem == 0 then return end
        if inFlight then
            idleSince = nil
        else
            idleSince = idleSince or os.clock()
            if (os.clock() - (idleSince :: number)) >= 0.40 then
                return
            end
        end
        task.wait(0.02)
    end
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

if (TextChatService :: any):FindFirstChild("MessageReceived") then
    local chatConn = (TextChatService :: any).MessageReceived:Connect(function(textChatMessage: any)
        elevate()
        if textChatMessage and textChatMessage.Text then
            checkCaptchaClaim(textChatMessage.Text)
        end
    end)
    table.insert(state.connections, chatConn)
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

    -- Hormati jeda actAt/punchReady alami sebelum menaruh
    if World then
        local readyAt = math.max(tonumber(World.actAt) or 0, tonumber(World.punchReady) or 0)
        local gap = readyAt - os.clock()
        if gap > 0 and gap <= 0.35 then
            task.wait(gap)
        end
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

    -- 🛡️ Humanized Place Delay aman >= 0.15s (+ variasi acak natural 12-35ms)
    task.wait(math.max(0.15, tonumber(state.placeDelay) or 0.16) + (math.random(12, 35) / 1000))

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

    -- Hormati jeda actAt/punchReady alami sebelum menaruh
    if World then
        local readyAt = math.max(tonumber(World.actAt) or 0, tonumber(World.punchReady) or 0)
        local gap = readyAt - os.clock()
        if gap > 0 and gap <= 0.35 then
            task.wait(gap)
        end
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
                safeHit(t.x, t.y, layer ~= "bg")
                hits += 1
                local baseDelay = math.max(0.22, tonumber(state.punchDelay) or 0.23)
                task.wait(baseDelay + (math.random(4, 15) / 1000))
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

        local punchedOk = safeHit(tx, ty, layer ~= "bg")
        attempts = attempts + 1
        
        -- ⚡ Instant vacuum jika ada gem / drop keluar saat memukul (non-blocking)
        if state.autoClaim then
            task.spawn(vacuumNearbyDrops)
        end
        
        -- ⚡ Break Delay aman >= 0.22s (+ variasi mikro alami)
        local baseDelay = math.max(0.22, tonumber(state.punchDelay) or 0.23)
        task.wait(baseDelay + (math.random(4, 15) / 1000))
    end

    -- ✅ Verifikasi blok benar-benar hancur di server & bersihkan drop sebelum taruh blok keras lagi
    ensureTilesBroken({{x = tx, y = ty}}, layer)
    if state.autoClaim then
        waitBrokenTilesDropsCleared({{x = tx, y = ty}}, blockId)
    end
    task.wait(0.03)
end

-- PATCH: cache hasil getgc agar tidak scan ratusan ribu fungsi di tiap put (penyebab FPS drop)
local cachedPutDown: any = nil
local lastPutDownScan = 0
local function getNativePutDown(): any
    if cachedPutDown then return cachedPutDown end
    if lastPutDownScan ~= 0 and (os.clock() - lastPutDownScan) < 15 then return nil end
    lastPutDownScan = os.clock()
    if type(filtergc) == "function" then
        local okF, fn = pcall(filtergc :: any, "function", { Name = "putDown" }, true)
        if okF and typeof(fn) == "function" then
            cachedPutDown = fn
            return fn
        end
    elseif getgc then
        local okF, fns = safeGetGc(false)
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

    -- 🛡️ White Door Guard (v916): dilarang drop tepat di atas Main Door / White Door (ID 6)
    if not isDisplay and World and World.fg and World.fg[tileY] and World.fg[tileY][tileX] == 6 then
        local wMax = (tonumber(World.w) or 100) - 1
        tileX = if (tileX + 1) <= wMax then (tileX + 1) else math.max(0, tileX - 1)
        dropX = tileX + 0.50
        print(string.format("[PnB Drop] Koordinat ada di White Door (ID 6) — otomatis digeser ke (%d, %d).", tileX, tileY))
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

-- 🌱 Saat stok block habis: taruh seed dari block yang di-PnB ke Display Box (Pos Drop Seed)
-- Disimpan di `state` (bukan local baru) supaya tidak menambah jatah local/upvalue Luau.
function state.dropAllSeeds()
    local sPos = state.seedDropPos or (genv.AutoBreakCustom and genv.AutoBreakCustom.SeedDropPos)
    if not sPos then
        print("[PnB Drop] Pos Drop Seed belum diset, seed tetap di backpack.")
        return
    end

    -- Ambil dulu sisa drop di lantai dari block terakhir
    local graceEnd = os.clock() + 1.5
    while os.clock() < graceEnd and state.autoPnB do
        if state.autoClaim then vacuumNearbyDrops() end
        task.wait(0.10)
    end
    if not state.autoPnB then return end -- user menekan stop / staff masuk

    -- Hanya seed milik block yang di-PnB (block aktif + daftar multi-block)
    local wanted: {[number]: boolean} = {}
    local activeSeed = state.targetSeedId or (state.selectedBlockId and findMatchingSeedId(state.selectedBlockId))
    if activeSeed then wanted[activeSeed] = true end
    for _, b in ipairs(state.selectedBlocks or {}) do
        if b.id ~= state.selectedBlockId then
            local id = findMatchingSeedId(b.id)
            if id then wanted[id] = true end
        end
    end

    local function listSeeds(): {number}
        refreshBackpackReference(true)
        local ids = {}
        for id in pairs(wanted) do
            if PnB_getItemCount(id) > 0 then table.insert(ids, id) end
        end
        return ids
    end

    local seeds = listSeeds()
    if #seeds == 0 then return end

    -- Matikan Auto Claim supaya seed tidak terhisap kembali
    local prevAutoClaim = state.autoClaim
    state.autoClaim = false
    if updateClaimButton then updateClaimButton() end
    if state.claimThread then
        task.cancel(state.claimThread)
        state.claimThread = nil
    end

    state.isRelocating = true
    if updateStatusLabel then updateStatusLabel(string.format("🌱 Stok habis, simpan seed ke (%d,%d)...", sPos.x, sPos.y)) end

    -- walkToTile bisa return false walau karakter sudah sampai (meleset sedikit),
    -- jadi yang dicek jarak ke Display Box, bukan presisi posisi.
    local function nearBox(): boolean
        local px, py = PnB_getPX(), PnB_getPY()
        if not px or not py then return true end
        return math.abs(px - (sPos.x + 0.5)) <= 1.5 and math.abs(math.floor(py) - sPos.y) <= 1
    end
    for _ = 1, 2 do
        if walkToTile(sPos.x, sPos.y, 8.0) or nearBox() or not state.autoPnB then break end
    end

    if not World then World = findWorldFromAnySource() end

    if state.autoPnB and nearBox() then
        task.wait(0.20)
        for _, id in ipairs(seeds) do
            local attempts = 0
            while attempts < 5 and state.autoPnB do
                local before = PnB_getItemCount(id)
                if before <= 0 then break end
                performDrop(id, math.min(before, 200), sPos.x, sPos.y)
                task.wait(0.40)
                attempts += 1
                if PnB_getItemCount(id) >= before then
                    print(string.format("[PnB Drop] Seed id=%d tidak bisa masuk (Display Box penuh?).", id))
                    break
                end
            end
        end
    else
        print(string.format("[PnB Drop] Belum dekat Display Box (%d,%d). Posisi: %.2f, %.2f",
            sPos.x, sPos.y, PnB_getPX() or -1, PnB_getPY() or -1))
    end

    local left = 0
    for _, id in ipairs(listSeeds()) do left += PnB_getItemCount(id) end
    print(string.format("[PnB Drop] Selesai simpan seed. Sisa seed di backpack: %d", left))

    state.isRelocating = false
    isScanningDrops = false
    if prevAutoClaim then
        state.autoClaim = true
        if updateClaimButton then updateClaimButton() end
        startClaimWorker()
    end
end

local function startPnBWorker()
    Hub.beforeStart("PnB") -- hentikan modul lain yang sedang jalan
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

                    -- Bersihkan status stale drop secara aman agar Auto Claim tidak macet di loop berikutnya
                    healWorldDrops((World and World.dropList and PnB_getDropList()) or dropsTable, true)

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
                    
                    -- Pulihkan state drop yang siap diambil secara aman sebelum restock
                    healWorldDrops(list, true)

                    for _, d in ipairs(list) do
                        if d and type(d.uid) == "number" and (d.n or 0) > 0 and (d.id == state.selectedBlockId or blockSelIndex(d.id)) then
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
                    state.dropAllSeeds()
                    state.autoPnB = false
                    if updatePnBButton then updatePnBButton() end
                    if updateStatusLabel then updateStatusLabel("📦 Stok di Pos Stok habis!") end
                    print("[PnB] Stok di Pos Stok kosong. Put and Break dihentikan.")
                    break
                end
            end

            if stock <= 0 then
                state.dropAllSeeds()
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

                -- 🛡️ Jaga karakter diam presisi di tengah tile berdiri (margin 0.20 aman dari blok solid kiri/kanan)
                local optimalX = getOptimalStandX(anchorTileX, state.direction)
                local curLiveX = PnB_getPX() or optimalX
                if math.abs(curLiveX - optimalX) > 0.14 then
                    alignToStand(anchorTileX, state.direction, optimalX)
                end

                local currentB = targetWorld and targetWorld[ty] and targetWorld[ty][tx] or 0
                if currentB == 0 then
                    if updateStatusLabel then updateStatusLabel("Menaruh: " .. state.selectedBlockName .. " (" .. stock .. ")") end
                    local placed = placeTile(tx, ty, state.selectedBlockId)
                    if not placed then
                        consecutiveFails = consecutiveFails + 1
                        alignToStand(anchorTileX, state.direction, optimalX)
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

                -- 🛡️ Jaga posisi karakter presisi di tengah sebelum menaruh balok
                local curLiveX = PnB_getPX() or safeAnchorX
                if math.abs(curLiveX - safeAnchorX) > 0.14 then
                    alignToStand(anchorTileX, state.direction, safeAnchorX)
                end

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
                            safeHit(ft.x, ft.y, layer ~= "bg")
                            if state.autoClaim then task.spawn(vacuumNearbyDrops) end
                            local baseDelay = math.max(0.22, tonumber(state.punchDelay) or 0.23)
                            task.wait(baseDelay + (math.random(4, 15) / 1000))
                        end
                    end
                    if remainingFar == 0 then break end
                    farCycles = farCycles + 1
                end

                ensureTilesBroken({{x = far1X, y = targetY}, {x = far2X, y = targetY}}, layer)

                -- 3. Klaim seluruh drop: ambil paralel di tempat + maju ke far1X HANYA jika ada drop di tile far-2
                if state.autoClaim then
                    waitBrokenTilesDropsCleared({{x = far1X, y = targetY}}, state.selectedBlockId)

                    local needStep = false
                    local pollEnd = os.clock() + 0.08
                    repeat
                        needStep = farDropPending(far2X, targetY)
                        if needStep then break end
                        task.wait(0.02)
                    until os.clock() >= pollEnd

                    local targetFwdX = far1X + 0.50
                    if needStep then
                        local fwdKey = (dir == 1) and Enum.KeyCode.D or Enum.KeyCode.A
                        local fwdTimeout = os.clock() + 0.45
                        sendKeySafe(fwdKey, true)
                        while os.clock() < fwdTimeout and state.autoPnB do
                            local live = PnB_getPX() or targetFwdX
                            if dir == 1 and live >= targetFwdX - 0.15 then break end
                            if dir == -1 and live <= targetFwdX + 0.15 then break end
                            task.wait(0.02)
                        end
                        sendKeySafe(fwdKey, false)
                        waitPlayerSettled(0.14)

                        waitBrokenTilesDropsCleared({{x = far2X, y = targetY}, {x = far1X, y = targetY}}, state.selectedBlockId)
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

                    local targetAnchorX = anchorTileX + 0.50
                    local curLiveX = PnB_getPX() or targetAnchorX
                    if math.abs(curLiveX - targetAnchorX) > 0.14 then
                        alignToStand(anchorTileX, state.direction, targetAnchorX)
                    end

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
                    if bpFist and type(bpFist.select) == "function" then
                        pcall(function() bpFist:select(18) end) -- Fist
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
                                local punchedOk = safeHit(tx, ty, layer ~= "bg")

                                if state.autoClaim then
                                    task.spawn(vacuumNearbyDrops)
                                end

                                -- ⚡ Break Delay aman >= 0.22s
                                local baseDelay = math.max(0.22, tonumber(state.punchDelay) or 0.23)
                                task.wait(baseDelay + (math.random(4, 15) / 1000))
                            end
                        end

                        if remainingBlocks == 0 then
                            break
                        end

                        punchCycles = punchCycles + 1
                    end

                    -- ⚡ 3. Semua blok sudah hancur: bersihkan drop di tile sebelum blok keras berikutnya ditaruh
                    local brokenTiles = {}
                    for _, t in ipairs(activeTiles) do
                        table.insert(brokenTiles, {x = px + t.dx, y = py + t.dy})
                    end
                    ensureTilesBroken(brokenTiles, layer)
                    waitBrokenTilesDropsCleared(brokenTiles, state.selectedBlockId)
                end
            end

            task.wait(0.04 + (math.random(10, 25) / 1000))
        end

        sendKeySafe(Enum.KeyCode.A, false)
        sendKeySafe(Enum.KeyCode.D, false)
        state.autoPnB = false
        if updatePnBButton then updatePnBButton() end
        if updateStatusLabel then updateStatusLabel("Status: Berhenti (Idle)") end
        print("[PnB] Auto PnB dihentikan.")
    end)
end

startRejoinWatchdog = function()
    if genv.AutoRejoin_Active then return end -- sudah ditangani modul Rejoin (hindari dua sistem rejoin)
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

;(function()
    local UIS = game:GetService("UserInputService")
    local T = {
        bg = Color3.fromRGB(15, 17, 22), card = Color3.fromRGB(26, 30, 39), btn = Color3.fromRGB(38, 43, 55),
        line = Color3.fromRGB(46, 52, 66), text = Color3.fromRGB(236, 239, 244), sub = Color3.fromRGB(146, 154, 170),
        accent = Color3.fromRGB(99, 102, 241), blue = Color3.fromRGB(99, 102, 241), red = Color3.fromRGB(239, 68, 68),
        white = Color3.fromRGB(255, 255, 255),
    }
    local DEF: any = {
        Frame = {BorderSizePixel = 0, BackgroundColor3 = T.card},
        ScrollingFrame = {BorderSizePixel = 0, BackgroundTransparency = 1},
        TextLabel = {BackgroundTransparency = 1, TextColor3 = T.sub, Font = Enum.Font.GothamMedium, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left},
        TextButton = {BorderSizePixel = 0, BackgroundColor3 = T.btn, TextColor3 = T.text, Font = Enum.Font.GothamBold, TextSize = 12},
        TextBox = {BorderSizePixel = 0, BackgroundColor3 = T.btn, TextColor3 = T.text, PlaceholderColor3 = T.sub, Font = Enum.Font.GothamMedium, TextSize = 11},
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
        l.Padding = UDim.new(0, 6)
        l.Parent = f
        local n, i = #ws, 0
        return function(cls: string, props: any?, rad: number?): any
            i += 1
            local p: any = props or {}
            p.Size = UDim2.new(ws[i], -6 * (n - 1) * ws[i], 1, 0)
            return mk(cls, f, p, rad or 7)
        end
    end
    local function track(c: any) table.insert(state.connections, c) end
    local function isPress(i: any) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
    local function isMove(i: any) return i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch end

    local function drawIcon(parent: Instance, id: number, px: number): boolean
        local drew = false
        local tempHost: Frame? = nil
        pcall(function()
            elevate()
            if not ItemIcon or type(rawget(ItemIcon, "setImage")) ~= "function" then
                ensureItemIcon(true)
            end
            if ItemIcon and type(rawget(ItemIcon, "new")) == "function" and type(rawget(ItemIcon, "setImage")) == "function" and id and id > 0 then
                -- ItemIcon adalah modul game (non-Plugin capability), jadi render di host netral dulu lalu pindah ke parent gethui()
                local host = Instance.new("Frame")
                tempHost = host
                local ic = ItemIcon.new(host, UDim2.fromOffset(px, px), 2)
                ItemIcon.set(ic, id)
                if ic then
                    local fr = (type(ic) == "table" and ic.frame) or (typeof(ic) == "Instance" and ic)
                    if fr then
                        elevate()
                        fr.AnchorPoint = Vector2.new(0.5, 0.5)
                        fr.Position = UDim2.fromScale(0.5, 0.5)
                        fr.Size = UDim2.fromOffset(px, px)
                        fr.ZIndex = 4
                        fr.Visible = true
                        fr.Parent = parent
                        drew = true
                    end
                    if type(ic) == "table" then
                        if ic.base then
                            ic.base.ZIndex = 4
                            ic.base.Visible = true
                        end
                        if ic.over then
                            ic.over.ZIndex = 5
                        end
                    end
                end
            end
        end)
        if tempHost then
            pcall(function() (tempHost :: Frame):Destroy() end)
        end
        return drew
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
        vlist(scrollFrame, 8)
        local p = Instance.new("UIPadding")
        p.PaddingTop, p.PaddingBottom = UDim.new(0, 6), UDim.new(0, 12)
        p.PaddingLeft, p.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
        p.Parent = scrollFrame
    end
    local function card(): any
        local c = mk("Frame", scrollFrame, {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y}, 8)
        stroke(c)
        vlist(c, 6, 8)
        return c
    end
    local function section(title: string)
        mk("TextLabel", scrollFrame, {Size = UDim2.new(1, 0, 0, 18), Text = title, Font = Enum.Font.GothamBold, TextSize = 10, TextYAlignment = Enum.TextYAlignment.Bottom})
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
                    local targetId = state.selectedBlockId
                    task.spawn(function()
                        if drawIcon(iconContainer, targetId, 26) and iconContainer.Parent then
                            iconContainer:SetAttribute("RenderedId", targetId)
                        elseif iconContainer.Parent then
                            iconContainer:SetAttribute("RenderedId", nil)
                        end
                    end)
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
        local cam0 = workspace.CurrentCamera
        local vp0 = cam0 and cam0.ViewportSize or Vector2.new(1280, 720)
        local pmW = math.min(260, math.max(210, vp0.X - 24))
        local pmH = math.min(300, math.max(210, vp0.Y - 24))
        pickerModal = mk("Frame", sg, {Name = "ItemPickerModal", Size = UDim2.fromOffset(pmW, pmH), Position = UDim2.new(0, 300, 0.35, 0), BackgroundColor3 = T.bg, Active = true, Draggable = true, Visible = false}, 10)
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
            if not ItemDB or not rawget(ItemDB, 2) then ensureItemDB(true) end
            if not ItemIcon or type(rawget(ItemIcon, "setImage")) ~= "function" then ensureItemIcon(true) end
            if ItemDB and rawget(ItemDB, 2) and not dbIndexBuilt and not dbIndexBuilding then
                ensureFarmableDbIndex(false)
            end
    
            for _, child in ipairs(scroll:GetChildren()) do
                if child:IsA("TextButton") or child:IsA("TextLabel") or child:IsA("Frame") then child:Destroy() end
            end
    
            local q = query or (searchBox and searchBox.Text) or ""
            local cleanQuery = string.lower(q):gsub("%s+", "")
            local numStr = cleanQuery:gsub("^#", "")
            local numQuery = tonumber(numStr)
    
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
            local function addCandidate(id: number, inBagCount: number, fromDB: boolean, preName: string?, preBg: boolean?)
                if not id or addedIds[id] then return end
                if not preName and not isPlaceableFarmableItem(id) and not fromDB then return end
                local it = ItemDB and ItemDB[id]
                local rawName = preName or (it and it.name) or ("Item " .. id)
                if not preName and cleanQuery ~= "" then
                    local cleanName = removeColorAndSymbols(rawName):lower():gsub("%s+", "")
                    local rawLower = string.lower(rawName):gsub("%s+", "")
                    if (numQuery == nil or id ~= numQuery)
                        and not string.find(rawLower, cleanQuery, 1, true)
                        and not string.find(cleanName, cleanQuery, 1, true) then
                        return
                    end
                end
                addedIds[id] = true
                table.insert(candidateList, {id = id, item = it, name = rawName, count = inBagCount, isBg = if preBg ~= nil then preBg else (it and it.background == true), fromDB = fromDB == true})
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
    
            -- 3. pencarian instan ke pre-indexed database (fallback ke scan ItemDB langsung hanya jika index belum selesai build)
            if cleanQuery ~= "" then
                if dbIndexBuilt then
                    local dbCount = 0
                    for _, entry in ipairs(farmableDbIndex) do
                        if not addedIds[entry.id] then
                            if (numQuery ~= nil and entry.id == numQuery)
                                or string.find(entry.rawLower, cleanQuery, 1, true)
                                or string.find(entry.cleanLower, cleanQuery, 1, true) then
                                addCandidate(entry.id, bagStock[entry.id] or 0, true, entry.name, entry.isBg)
                                dbCount += 1
                                if dbCount >= 45 then break end
                            end
                        end
                    end
                elseif ItemDB then
                    local dbMatches = {}
                    for id, it in pairs(ItemDB) do
                        if type(id) == "number" and type(it) == "table" and it.name and not addedIds[id] then
                            if isPlaceableFarmableItem(id) then
                                local rawName = it.name
                                local cleanName = removeColorAndSymbols(rawName):lower():gsub("%s+", "")
                                local rawLower = string.lower(rawName):gsub("%s+", "")
                                if (numQuery ~= nil and id == numQuery)
                                    or string.find(rawLower, cleanQuery, 1, true)
                                    or string.find(cleanName, cleanQuery, 1, true) then
                                    table.insert(dbMatches, id)
                                    if #dbMatches >= 30 then break end
                                end
                            end
                        end
                    end
                    table.sort(dbMatches)
                    for _, id in ipairs(dbMatches) do addCandidate(id, bagStock[id] or 0, true) end
                end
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
            ensureItemDB(true)
            ensureItemIcon(true)
            ensureFarmableDbIndex(true)
            refreshBackpackReference(true)
            lastPickerSig = nil
            populateBlockPicker(searchBox and searchBox.Text or "", true)
        end)
    
        -- Auto sync jika modal picker sedang terbuka
        task.spawn(function()
            while sg and sg.Parent do
                task.wait(3.0)
                if pickerModal and pickerModal.Visible and populateBlockPicker and not searchBox:IsFocused() then
                    -- ⚡ bangun ulang daftar HANYA kalau isi tas / pilihan / status icon berubah
                    local iconOkStr = (ItemIcon and type(rawget(ItemIcon, "setImage")) == "function") and "1" or "0"
                    local parts = {iconOkStr, tostring(state.selectedBlockId), tostring(searchBox and searchBox.Text or "")}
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
                local mw = math.min(260, math.max(210, vp.X - 16))
                local mh = math.min(300, math.max(210, vp.Y - 16))
                pickerModal.Size = UDim2.fromOffset(mw, mh)
                local mx = hubWin.AbsolutePosition.X + hubWin.AbsoluteSize.X + 8
                if mx + mw > vp.X - 4 then mx = math.max(4, hubWin.AbsolutePosition.X - mw - 8) end
                if mx + mw > vp.X - 4 then mx = math.max(4, vp.X - mw - 8) end
                local my = math.clamp(hubWin.AbsolutePosition.Y, 4, math.max(4, vp.Y - mh - 4))
                pickerModal.Position = UDim2.fromOffset(mx, my)
                refreshBackpackReference()
                lastPickerSig = nil
                populateBlockPicker(searchBox and searchBox.Text or "")
            end
        end)
    end
    section("BLOCK")
    buildItemPickerSection()


    -- ---------- START & CLAIM (satu baris) ----------
    local function buildControlButtonsSection()
        local cell = row(scrollFrame, 36, {1})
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
        local collectCell = row(scrollFrame, 36, {1})
        local collectBtn = collectCell("TextButton", {Name = "AutoCollectButton", Text = "", TextSize = 12}, 8)
        local function refreshCollect()
            collectBtn.Text = state.autoCollect and "💎 Auto Collect: ON" or "💎 Auto Collect: OFF"
            collectBtn.BackgroundColor3 = state.autoCollect and Color3.fromRGB(34, 197, 94) or T.btn
            collectBtn.TextColor3 = state.autoCollect and T.white or T.text
        end
        (state :: any).refreshCollect = refreshCollect
        collectBtn.Activated:Connect(function()
            state.autoCollect = not state.autoCollect
            refreshCollect()
        end)
        refreshCollect()
        updateClaimButton = function() end
    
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
    section("KONTROL")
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
            local c = row(posCard, 28, id and {0.32, 0.17, 0.17, 0.34} or {0.40, 0.30, 0.30})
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
        local sideCell = row(posCard, 28, {1})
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
    section("POSISI")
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
    
        local dm = row(scrollFrame, 30, {0.5, 0.5})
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
        local pc = row(scrollFrame, 28, {0.2, 0.2, 0.2, 0.2, 0.2})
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
    section("ARAH & TILE")
    buildDirectionAndMatrixSection()


    -- ---------- KECEPATAN PUKUL ----------
    local function buildSpeedAndRejoinSection()
        local speedCard = card()
        local sp1 = row(speedCard, 26, {0.25, 0.25, 0.25, 0.25})
        local sp2 = row(speedCard, 28, {0.12, 0.76, 0.12})
        local spMinus = sp2("TextButton", {Text = "−", TextSize = 13}, 5)
        local speedValLabel = sp2("TextLabel", {TextColor3 = Color3.fromRGB(56, 189, 248), Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center}, 0)
        speedValLabel.BackgroundTransparency = 1
        local spPlus = sp2("TextButton", {Text = "+", TextSize = 13}, 5)
    
        local function updateSpeedLabel()
            local d = math.max(0.22, tonumber(state.punchDelay) or 0.23)
            state.punchDelay = d
            state.placeDelay = math.clamp(d - 0.06, 0.15, 0.25)
            local note = if d <= 0.22 then "Maksimal Aman" elseif d <= 0.24 then "Cepat" elseif d <= 0.28 then "Normal" else "Stabil"
            speedValLabel.Text = string.format("Break Delay: %.2fs (%s)", d, note)
        end
        for _, p in ipairs({{"⚡ 0.22s", 0.22}, {"🚀 0.24s", 0.24}, {"🎯 0.28s", 0.28}, {"🛡️ 0.34s", 0.34}}) do
            sp1("TextButton", {Text = p[1], TextSize = 9, Font = Enum.Font.GothamMedium}, 5).MouseButton1Click:Connect(function()
                elevate()
                state.punchDelay = p[2]
                updateSpeedLabel()
            end)
        end
        spMinus.MouseButton1Click:Connect(function()
            elevate()
            state.punchDelay = math.max(0.22, math.floor(((state.punchDelay - 0.02) * 100) + 0.5) / 100)
            updateSpeedLabel()
        end)
        spPlus.MouseButton1Click:Connect(function()
            elevate()
            state.punchDelay = math.min(0.45, math.floor(((state.punchDelay + 0.02) * 100) + 0.5) / 100)
            updateSpeedLabel()
        end)
        updateSpeedLabel()
    
        state.refreshSpeed = updateSpeedLabel
        -- ---------- AUTO REJOIN ----------
        local rejoinToggleBtn = mk("TextButton", scrollFrame, {Size = UDim2.new(1, 0, 0, 24), TextSize = 10}, 6)
        rejoinStatusLabel = mk("TextLabel", scrollFrame, {Size = UDim2.new(1, 0, 0, 14), TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd})
        local function updateRejoinUI()
            rejoinToggleBtn.Text = genv.AutoRejoin_Active and "🔄 Auto Rejoin: dikelola tab Rejoin" or (state.autoRejoinWorld and "🔄 Auto Rejoin & Resume: ON" or "🔄 Auto Rejoin & Resume: OFF")
            rejoinToggleBtn.BackgroundColor3 = state.autoRejoinWorld and Color3.fromRGB(34, 197, 94) or T.btn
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
    section("KECEPATAN & REJOIN")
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
end)()

-- Action helpers untuk testing dan integrasi programmatic
genv.PnB_Actions = {
    selectBlock = function(id: number)
        local meta = ItemDB[id]
        if meta then
            state.selectedBlockId = id
            state.selectedBlockName = meta.name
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
        punchDelay = state.punchDelay, autoRejoinWorld = state.autoRejoinWorld, stockSide = state.stockSide, autoCollect = state.autoCollect,
        standPos = state.standPos, stockPos = state.stockPos, seedDropPos = state.seedDropPos,
        targetSeedId = state.targetSeedId, blocks = blocks, activeBlockId = state.selectedBlockId,
        worldName = worldNow,
    }
end, function(t: any)
    if type(t) ~= "table" then return end
    if t.direction == "Kiri" or t.direction == "Kanan" then state.direction = t.direction end
    if type(t.mode) == "string" then state.mode = t.mode end
    if tonumber(t.punchDelay) then state.punchDelay = math.clamp(tonumber(t.punchDelay) :: number, 0.22, 0.45) end
    if type(t.autoRejoinWorld) == "boolean" and not genv.AutoRejoin_Active then state.autoRejoinWorld = t.autoRejoinWorld end
    if type(t.autoCollect) == "boolean" then state.autoCollect = t.autoCollect end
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
            if b.id == tonumber(t.activeBlockId) then act = b; break end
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
    if state.refreshCollect then pcall(state.refreshCollect) end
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
    pnbScriptAlive = false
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

Hub.define("Rejoin", {order = 2, icon = "🔄", label = "Auto Rejoin", sub = "Rejoin & posisi", short = "Rejoin", theme = false, autoInit = true, init = function(Hub, page)
-- =========================================================================
-- 🔄 AUTO REJOIN & POSITION GUARDIAN (ULTRA PRO V1.0)
-- Game: Growblox (Place ID: 112863874972771)
-- Fitur: 
--   1. 🛡️ Bulletproof Anti-AFK (Bypass 20-Menit Roblox Idle Kick)
--   2. 💾 Persistent Pos & World Saver (Simpan ke disk & memory)
--   3. 🚪 World Kick Watchdog (Auto-warp kembali saat ditendang ke MenuGui)
--   4. ⚡ Roblox Disconnect Watchdog (Auto-reconnect via TeleportService)
--   5. 🚶 Auto Walk to Last Position (Jalan dari Door/Spawn ke koordinat terakhir)
--   6. 🤖 Auto-Resume PnB / Automation Scripts saat tiba di posisi
-- =========================================================================

local set_id = (if type(setthreadidentity) == "function" then setthreadidentity elseif type(setidentity) == "function" then setidentity else function(_) end) :: any
local function elevate()
    pcall(set_id, 7)
end
elevate()

local genv: any = if type(getgenv) == "function" then getgenv() else _G
if genv.AutoRejoin_Cleanup then
    pcall(genv.AutoRejoin_Cleanup)
elseif shared.AutoRejoin_Cleanup then
    pcall(shared.AutoRejoin_Cleanup)
end

-- 🔗 Modul ini menggantikan watchdog auto-rejoin bawaan PnB (mencegah dua sistem rejoin berebut)
genv.AutoRejoin_Active = true
do
    local pst0 = genv.PnB_State
    if pst0 then
        if pst0.rejoinThread then pcall(task.cancel, pst0.rejoinThread); pst0.rejoinThread = nil end
        pst0.autoRejoinWorld = false
        if pst0.refreshRejoin then pcall(pst0.refreshRejoin) end
    end
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")
local okCoreGuiR, CoreGui: any = pcall(function() return game:GetService("CoreGui") end)
if not okCoreGuiR then CoreGui = nil end
local okVUR, VirtualUser: any = pcall(function() return game:GetService("VirtualUser") end)
if not okVUR then VirtualUser = nil end
local okVIMR, VirtualInputManager: any = pcall(function() return game:GetService("VirtualInputManager") end)
if not okVIMR then VirtualInputManager = nil end
local HttpService = game:GetService("HttpService")

local lp = Players.LocalPlayer or Players:GetPlayers()[1]
while not lp do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    lp = Players.LocalPlayer or Players:GetPlayers()[1]
end
local getconns = (if type(getconnections) == "function" then getconnections else nil) :: any

local function sendKeySafe(key: Enum.KeyCode, isDown: boolean)
    elevate()
    if VirtualInputManager then
        local ok = pcall(function()
            VirtualInputManager:SendKeyEvent(isDown, key, false, game)
        end)
        if ok then return end
    end
    local kc = (Enum.KeyCode :: any)[key.Name]
    local val = kc and kc.Value
    if val then
        if isDown and type(keypress) == "function" then
            pcall(keypress, val)
        elseif not isDown and type(keyrelease) == "function" then
            pcall(keyrelease, val)
        end
    end
end

local function safeGetUpvalue(fn: any, index: number): any
    if typeof(fn) ~= "function" then return nil end
    if islclosure and not islclosure(fn) then return nil end
    local ok, val = pcall(debug.getupvalue, fn, index)
    if ok then return val end
    return nil
end

-- =========================================================================
-- 🛡️ BULLETPROOF BYTENET GUARDIAN & AUTO-HEALER
-- =========================================================================
local function createDefaultWriter()
    return {cursor = 0, size = 256, references = {}, buff = buffer.create(256)}
end

local function healByteNet(): boolean
    if genv.__GrowbloxByteNetGuarded then return true end
    local function tryTable(t: any): boolean
        if type(t) ~= "table" then return false end
        local sr = rawget(t, "sendReliable")
        local su = rawget(t, "sendUnreliable")
        if type(sr) ~= "function" or type(su) ~= "function" or type(rawget(t, "start")) ~= "function" then
            return false
        end
        local ok1, u1 = pcall(debug.getupvalue, sr, 1)
        if ok1 and (u1 == nil or type(u1) ~= "table" or rawget(u1, "cursor") == nil) then
            pcall(debug.setupvalue, sr, 1, createDefaultWriter())
        end
        local ok2, u2 = pcall(debug.getupvalue, su, 1)
        if ok2 and (u2 == nil or type(u2) ~= "table" or rawget(u2, "cursor") == nil) then
            pcall(debug.setupvalue, su, 1, createDefaultWriter())
        end
        if not rawget(t, "__pnb_guard_installed") then
            rawset(t, "__pnb_guard_installed", true)
            local origSR, origSU = sr, su
            t.sendReliable = function(a1, a2, a3)
                local okCall = pcall(origSR, a1, a2, a3)
                if not okCall then
                    local okU, curU = pcall(debug.getupvalue, origSR, 1)
                    if not okU or curU == nil or type(curU) ~= "table" or rawget(curU, "cursor") == nil then
                        pcall(debug.setupvalue, origSR, 1, createDefaultWriter())
                    end
                end
                return okCall
            end
            t.sendUnreliable = function(a1, a2, a3)
                local okCall = pcall(origSU, a1, a2, a3)
                if not okCall then
                    local okU, curU = pcall(debug.getupvalue, origSU, 1)
                    if not okU or curU == nil or type(curU) ~= "table" or rawget(curU, "cursor") == nil then
                        pcall(debug.setupvalue, origSU, 1, createDefaultWriter())
                    end
                end
                return okCall
            end
        end
        genv.__GrowbloxByteNetGuarded = true
        return true
    end

    if type(filtergc) == "function" then
        local okF, foundT = pcall(filtergc :: any, "table", { Keys = { "sendReliable", "sendUnreliable", "start" } }, true)
        if okF and tryTable(foundT) then return true end
    end
    if getconns and RunService then
        local okH, hConns = pcall(getconns, RunService.Heartbeat)
        if okH and hConns then
            for _, c in ipairs(hConns) do
                local fn = c.Function
                if type(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okI, info = pcall(debug.getinfo, fn)
                    local nups = (okI and info and info.nups) or 0
                    for i = 1, nups do
                        if tryTable(safeGetUpvalue(fn, i)) then return true end
                    end
                end
            end
        end
    end
    return false
end

healByteNet()

-- =========================================================================
-- 💾 PERSISTENT CONFIG & POSITION STORAGE (Disk + Memory)
-- =========================================================================
local LEGACY_CONFIG_FILE = "growblox_last_pos.json"
local safePlayerName = string.gsub((lp and lp.Name) or "default", "[^%w_%-]", "")
if #safePlayerName == 0 then safePlayerName = "default" end
local CONFIG_FILE = "growblox_last_pos_" .. safePlayerName .. ".json"

local state = {
    enabled = true,
    antiAFK = true,
    autoResumePnB = true,
    autoResumeClaim = true,
    autoStartCollectScript = true,
    pinnedPos = false,
    saveToDisk = true,
    currentWorld = "",
    targetWorld = "",
    lastX = 0,
    lastY = 0,
    isRejoining = false,
    isWalking = false,
    rejoinCount = 0,
    outsideSeconds = 0,
    statusText = "Memantau World",
    lastRejoinAt = 0,
    serverTeleportingUntil = 0,
    warpInFlight = false,
    warpInFlightStartedAt = 0,
    lastSavedAt = 0,
    lastSavedTarget = "",
    connections = {} :: { RBXScriptConnection },
    watchdogThread = nil :: any,
    afkThread = nil :: any,
}

local function saveConfigToDisk()
    if not state.saveToDisk then return end
    elevate()
    pcall(function()
        if writefile then
            local data = {
                targetWorld = state.targetWorld,
                lastX = state.lastX,
                lastY = state.lastY,
                autoResumePnB = state.autoResumePnB,
                autoResumeClaim = state.autoResumeClaim,
                autoStartCollectScript = state.autoStartCollectScript,
                pinnedPos = state.pinnedPos,
                antiAFK = state.antiAFK,
                rejoinCount = state.rejoinCount,
                savedAt = os.time(),
            }
            writefile(CONFIG_FILE, HttpService:JSONEncode(data))
        end
    end)
end

local function loadConfigFromDisk()
    elevate()
    pcall(function()
        if isfile and readfile then
            local pathToRead: string? = nil
            if isfile(CONFIG_FILE) then
                pathToRead = CONFIG_FILE
            elseif isfile(LEGACY_CONFIG_FILE) then
                pathToRead = LEGACY_CONFIG_FILE
            end
            if not pathToRead then return end
            local raw = readfile(pathToRead)
            local data = HttpService:JSONDecode(raw)
            if data and type(data) == "table" then
                if data.targetWorld and #data.targetWorld > 0 then
                    state.targetWorld = data.targetWorld
                end
                if type(data.lastX) == "number" then state.lastX = math.floor(data.lastX) end
                if type(data.lastY) == "number" then state.lastY = math.floor(data.lastY) end
                if data.autoResumePnB ~= nil then state.autoResumePnB = data.autoResumePnB end
                if data.autoResumeClaim ~= nil then state.autoResumeClaim = data.autoResumeClaim end
                if data.autoStartCollectScript ~= nil then state.autoStartCollectScript = data.autoStartCollectScript end
                if data.pinnedPos ~= nil then state.pinnedPos = data.pinnedPos end
                if data.antiAFK ~= nil then state.antiAFK = data.antiAFK end
                if type(data.rejoinCount) == "number" then state.rejoinCount = data.rejoinCount end
            end
        end
    end)
end
loadConfigFromDisk()

-- Sinkronkan dengan genv PnB jika sudah ada
if genv.PnB_SavedWorld and #genv.PnB_SavedWorld > 0 and (not state.targetWorld or #state.targetWorld == 0) then
    state.targetWorld = genv.PnB_SavedWorld
end
if not state.pinnedPos then
    if genv.PnB_State and genv.PnB_State.standPos and state.lastX == 0 and state.lastY == 0 then
        state.lastX = genv.PnB_State.standPos.x
        state.lastY = genv.PnB_State.standPos.y
    elseif genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos and state.lastX == 0 and state.lastY == 0 then
        state.lastX = genv.AutoBreakCustom.StandPos.x
        state.lastY = genv.AutoBreakCustom.StandPos.y
    end
end

-- =========================================================================
-- 🛡️ BULLETPROOF ANTI-AFK ENGINE (Bypass 20-Minute Idle Kick)
-- =========================================================================
-- 1. Nonaktifkan semua koneksi internal Roblox pada event Idled
local function disableRobloxIdled()
    elevate()
    pcall(function()
        local player = lp or Players.LocalPlayer or Players:GetPlayers()[1]
        if player and player.Idled and getconns then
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
disableRobloxIdled()

-- Hook event Idled jika Roblox menambahkan listener baru
pcall(function()
    local player = lp or Players.LocalPlayer or Players:GetPlayers()[1]
    if player and player.Idled then
        player.Idled:Connect(function()
            elevate()
            disableRobloxIdled()
            if VirtualUser then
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
end)

-- 2. Heartbeat Anti-AFK Aktif: Simulasi input berkala setiap 15 detik
state.afkThread = task.spawn(function()
    while true do
        task.wait(15)
        if state.antiAFK then
            elevate()
            disableRobloxIdled()
            if VirtualUser then
                pcall(function()
                    VirtualUser:CaptureController()
                    local cam = workspace.CurrentCamera
                    local cf = cam and cam.CFrame or CFrame.new()
                    VirtualUser:Button2Down(Vector2.new(0, 0), cf)
                    task.wait(0.03)
                    VirtualUser:Button2Up(Vector2.new(0, 0), cf)
                end)
            end
            if VirtualInputManager then
                pcall(function()
                    VirtualInputManager:SendMouseMoveEvent(0, 0, game)
                end)
            end
            -- Micro-twitch hanya jika diaktifkan manual (keepAliveTwitch == true) agar posisi tetap diam di tengah
            if not state.isRejoining and not state.isWalking then
                local pnbState = genv.PnB_State
                if pnbState and pnbState.keepAliveTwitch == true and not pnbState.autoPnB and not pnbState.isRelocating then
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
        end
    end
end)

-- =========================================================================
-- ⚡ ROBLOX DISCONNECT WATCHDOG (TeleportService Auto-Reconnect)
-- =========================================================================
local function setupRobloxErrorPromptWatchdog()
    elevate()
    local teleporting = false
    pcall(function()
        local function isRealDisconnect(): boolean
            local promptGui = CoreGui and CoreGui:FindFirstChild("RobloxPromptGui")
            local overlay = promptGui and promptGui:FindFirstChild("promptOverlay")
            if overlay and overlay:FindFirstChild("ErrorPrompt") then
                return true
            end
            local okCode, errCode = pcall(function() return GuiService:GetErrorCode() end)
            if okCode and errCode ~= nil and errCode ~= Enum.ConnectionError.OK then
                return true
            end
            return false
        end

        local function onDisconnected(fromErrorPrompt: boolean)
            -- Jangan ganggu teleport antar-server yang dipicu oleh Growblox enterWorld(tp=true)!
            if os.clock() < state.serverTeleportingUntil then
                if not fromErrorPrompt then
                    return
                end
                task.spawn(function()
                    elevate()
                    while os.clock() < state.serverTeleportingUntil do
                        task.wait(0.5)
                    end
                    if isRealDisconnect() then
                        onDisconnected(true)
                    end
                end)
                return
            end
            if teleporting then return end
            teleporting = true
            task.spawn(function()
                elevate()
                if not fromErrorPrompt then
                    task.wait(2.5)
                    if os.clock() < state.serverTeleportingUntil or not isRealDisconnect() then
                        teleporting = false
                        return
                    end
                end
                saveConfigToDisk()
                print("[AutoRejoin] Roblox Disconnect terdeteksi! Menyimpan posisi & mencoba reconnect...")
                task.wait(1.5)
                local ok, err = pcall(function()
                    TeleportService:Teleport(game.PlaceId, lp)
                end)
                if not ok then
                    warn("[AutoRejoin] Teleport gagal: " .. tostring(err))
                    task.delay(4.0, function() teleporting = false end)
                end
            end)
        end

        -- Pantau CoreGui promptOverlay
        local promptGui = CoreGui and CoreGui:FindFirstChild("RobloxPromptGui")
        if promptGui then
            local overlay = promptGui:FindFirstChild("promptOverlay")
            if overlay then
                table.insert(state.connections, overlay.ChildAdded:Connect(function(child)
                    if child.Name == "ErrorPrompt" then
                        onDisconnected(true)
                    end
                end))
                if overlay:FindFirstChild("ErrorPrompt") then
                    onDisconnected(true)
                end
            end
        end

        -- Pantau GuiService ErrorMessageChanged
        table.insert(state.connections, GuiService.ErrorMessageChanged:Connect(function(msg)
            if msg and #msg > 0 then
                onDisconnected(false)
            end
        end))

        -- Jika teleport Growblox (tp=true) gagal, langsung buka kunci retry agar tidak menunggu 20s di WorldPicker
        table.insert(state.connections, TeleportService.TeleportInitFailed:Connect(function(_, tpResult, errMsg)
            warn(string.format("[AutoRejoin] TeleportInitFailed (%s): %s", tostring(tpResult), tostring(errMsg)))
            state.serverTeleportingUntil = 0
            teleporting = false
        end))
    end)
end
pcall(setupRobloxErrorPromptWatchdog)

-- =========================================================================
-- 🌍 GROWBLOX ENGINE RESOLVER & NAVIGATION
-- =========================================================================
local World: any = nil
local App: any = nil
local MenuUI: any = nil

local function resolveMenuUI(): any
    if App and type(App) == "table" and type(App.menuUI) == "table" then
        MenuUI = App.menuUI
        return MenuUI
    end
    if MenuUI and type(MenuUI) == "table" and (MenuUI.layers or MenuUI.enter) then
        return MenuUI
    end
    if type(filtergc) == "function" then
        local okM, foundMenu = pcall(filtergc :: any, "table", { Keys = { "layers", "openPicker", "enter" } }, true)
        if okM and type(foundMenu) == "table" then
            MenuUI = foundMenu
            return MenuUI
        end
    end
    return nil
end

local function resolveAppContext(): any
    if App and type(App) == "table" and (App.inv or App.Items or App.world or App.enterWorld) then
        return App
    end
    if type(filtergc) == "function" then
        local okF, foundApp = pcall(filtergc :: any, "table", { Keys = { "world", "enterWorld" } }, true)
        if okF and type(foundApp) == "table" then
            App = foundApp
            return App
        end
    end
    local probeFns: { any } = {}
    if World then
        probeFns = {
            World.enter,
            World.backpackNow,
            World.takeDrop,
            World.drawWeather,
            World.spliceSeed,
            World.displayPut,
            World.goTo,
        }
    end
    local mUI = MenuUI or resolveMenuUI()
    if mUI and type(mUI.enter) == "function" then
        table.insert(probeFns, mUI.enter)
    end
    for _, fn in ipairs(probeFns) do
        if type(fn) == "function" and (islclosure == nil or islclosure(fn)) then
            for i = 1, 10 do
                local u = safeGetUpvalue(fn, i)
                if type(u) == "table" and (u.inv or u.Items or u.world or u.enterWorld) then
                    App = u
                    return App
                end
            end
        end
    end
    return nil
end

local function findWorldFromAnySource(): any
    if World and type(World) == "table" and (rawget(World, "goTo") or rawget(World, "enter")) then
        return World
    end
    local app = resolveAppContext()
    if app and type(app.world) == "table" then
        World = app.world
        return World
    end
    if type(filtergc) == "function" then
        local okF, foundW = pcall(filtergc :: any, "table", { Keys = { "goTo", "touchBlocks" } }, true)
        if okF and type(foundW) == "table" then
            World = foundW
            return World
        end
    end
    if getconns and RunService then
        local ok, rConns = pcall(getconns, RunService.RenderStepped)
        if ok and rConns then
            for _, c in ipairs(rConns) do
                local fn = c.Function
                if fn and typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okInfo, info = pcall(debug.getinfo, fn)
                    local nups = (okInfo and info and info.nups) or 0
                    for i = 1, nups do
                        local up = safeGetUpvalue(fn, i)
                        if type(up) == "table" and rawget(up, "goTo") and (rawget(up, "touchBlocks") or rawget(up, "enter") or (rawget(up, "fg") and rawget(up, "bg"))) then
                            World = up
                            return World
                        end
                    end
                end
            end
        end
    end
    return nil
end

World = findWorldFromAnySource()

local currentWorldFn: any = nil
local enterWorldFn: any = nil
local menuEnterFn: any = nil
local warpFn: any = nil
local lastFnScan = 0

local function resolveWorldNavFunctions()
    local app = resolveAppContext()
    if app then
        if type(app.enterWorld) == "function" and not enterWorldFn then
            enterWorldFn = app.enterWorld
        elseif app.world and type(app.world.enter) == "function" and not enterWorldFn then
            enterWorldFn = app.world.enter
        end
        if app.menuUI and type(app.menuUI.enter) == "function" and not menuEnterFn then
            menuEnterFn = app.menuUI.enter
        end
    end
    local mUI = resolveMenuUI()
    if mUI and type(mUI.enter) == "function" and not menuEnterFn then
        menuEnterFn = mUI.enter
    end
    if currentWorldFn and enterWorldFn and menuEnterFn then return end

    if type(filtergc) == "function" then
        if not enterWorldFn then
            local okE, fnE = pcall(filtergc :: any, "function", { Name = "enterWorld" }, true)
            if okE and type(fnE) == "function" then enterWorldFn = fnE end
        end
        if not currentWorldFn then
            local okC, fnC = pcall(filtergc :: any, "function", { Name = "currentWorld" }, true)
            if okC and type(fnC) == "function" then currentWorldFn = fnC end
        end
        if currentWorldFn and enterWorldFn and menuEnterFn then return end
    end

    if getgc and (os.clock() - lastFnScan) >= 10 then
        lastFnScan = os.clock()
        local ok, objs = pcall(getgc :: any, false)
        if ok and type(objs) == "table" then
            for _, fn in ipairs(objs) do
                if typeof(fn) == "function" and (islclosure == nil or islclosure(fn)) then
                    local okI, info = pcall(debug.getinfo, fn)
                    local name = okI and info and info.name
                    if name == "currentWorld" and not currentWorldFn then currentWorldFn = fn end
                    if name == "enterWorld" and not enterWorldFn then enterWorldFn = fn end
                    if name == "warp" and not warpFn then warpFn = fn end
                end
                if currentWorldFn and enterWorldFn and warpFn then break end
            end
        end
    end
end
pcall(resolveWorldNavFunctions)

local function sanitizeWorldName(name: string?): string
    if not name or type(name) ~= "string" then return "" end
    local cleaned = string.gsub(string.upper(name), "[^A-Z0-9]", "")
    return string.sub(cleaned, 1, 24)
end

local function isMenuPickerVisible(): boolean
    local mUI = resolveMenuUI()
    if mUI and type(mUI.layers) == "table" then
        local wpLayer = mUI.layers.WorldPicker
        if wpLayer and wpLayer:IsA("GuiObject") and wpLayer.Visible == true then
            return true
        end
        local mLayer = mUI.layers.Menu
        if mLayer and mLayer:IsA("GuiObject") and mLayer.Visible == true then
            return true
        end
    end
    local pGui = lp:FindFirstChild("PlayerGui")
    if not pGui then return false end
    local mGui = pGui:FindFirstChild("MenuGui")
    if not mGui or (mGui :: any).Enabled ~= true then return false end
    local mFrame = mGui:FindFirstChild("Menu")
    if mFrame and mFrame:IsA("GuiObject") and mFrame.Visible == true then
        return true
    end
    local wpFrame = mGui:FindFirstChild("WorldPicker")
    if wpFrame and wpFrame:IsA("GuiObject") and wpFrame.Visible == true then
        return true
    end
    return false
end

local function closeMenuOverlays()
    local pGui = lp:FindFirstChild("PlayerGui")
    local mGui = pGui and pGui:FindFirstChild("MenuGui")
    if mGui then
        for _, layerName in ipairs({"WorldPicker", "Menu", "Options", "Gazette", "Notice", "Warning"}) do
            local frame = mGui:FindFirstChild(layerName)
            if frame and frame:IsA("GuiObject") and frame.Visible then
                frame.Visible = false
            end
        end
    end
    local mUI = resolveMenuUI()
    if mUI and type(mUI.layers) == "table" then
        for _, layerName in ipairs({"WorldPicker", "Menu", "Options", "Gazette", "Notice", "Warning"}) do
            local layerObj = mUI.layers[layerName]
            if layerObj and layerObj:IsA("GuiObject") and layerObj.Visible then
                layerObj.Visible = false
            end
        end
    end
    if mUI and type(mUI.enterFailed) == "function" then
        pcall(mUI.enterFailed, "")
    end
    if mUI and type(mUI.closeDialogs) == "function" then
        pcall(mUI.closeDialogs)
    end
    local app = resolveAppContext()
    if app then
        if app.invUI and app.invUI.screen then
            pcall(function() app.invUI.screen.Enabled = true end)
        end
        if app.chat and type(app.chat.setShown) == "function" then
            pcall(app.chat.setShown, true)
        end
        if app.mobile and type(app.mobile.setShown) == "function" then
            pcall(app.mobile.setShown, true)
        end
    end
end

local function isPlayerInWorld(): boolean
    local app = resolveAppContext()
    if app and app.exiting ~= nil then
        return false
    end

    if isMenuPickerVisible() then
        return false
    end

    if app and app.world and type(app.world.name) == "string" then
        return #app.world.name > 0
    end

    local w = findWorldFromAnySource()
    if w and type(w.name) == "string" then
        return #w.name > 0
    end

    if currentWorldFn then
        local ok, wName = pcall(function() return currentWorldFn() end)
        if ok and type(wName) == "string" then
            return #wName > 0
        end
    end

    return false
end

local function getCurrentWorldName(): string?
    local app = resolveAppContext()
    if app and app.world and type(app.world.name) == "string" and #app.world.name > 0 then
        return app.world.name
    end
    local w = World or findWorldFromAnySource()
    if w and type(w.name) == "string" and #w.name > 0 then return w.name end
    resolveWorldNavFunctions()
    if currentWorldFn then
        local ok, wName = pcall(function() return currentWorldFn() end)
        if ok and type(wName) == "string" and #wName > 0 then return wName end
    end
    return nil
end

local function getLivePos(): (number, number)
    local app = resolveAppContext()
    if app and type(app.px) == "number" and type(app.py) == "number" then
        return app.px, app.py
    end
    if World and World.goTo then
        local ok, v = pcall(safeGetUpvalue, World.goTo, 1)
        if ok and type(v) == "table" and type(rawget(v, "px")) == "number" and type(rawget(v, "py")) == "number" then
            return rawget(v, "px") :: number, rawget(v, "py") :: number
        end
    end
    local char = lp and lp.Character
    local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
    if hrp then
        return hrp.Position.X / 4, hrp.Position.Y / 4
    end
    return state.lastX + 0.50, state.lastY + 0.50
end

local function fireGuiButton(btn: GuiButton)
    pcall(function()
        if type(firesignal) == "function" then
            firesignal(btn.MouseButton1Click)
            firesignal(btn.Activated)
        end
    end)
    if type(getconnections) == "function" then
        for _, sig in ipairs({btn.MouseButton1Click, btn.Activated}) do
            local ok, conns = pcall(getconnections, sig)
            if ok and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    pcall(function() conn:Fire() end)
                end
            end
        end
    end
end

local function tryWorldPickerUI(cleanTarget: string): boolean
    local triggered = false
    pcall(function()
        local pGui = lp:FindFirstChild("PlayerGui")
        local mGui = pGui and pGui:FindFirstChild("MenuGui")
        if not mGui then return end

        -- Tutup Gazette / Notice / Options yang mungkin menutupi WorldPicker saat masuk lobby
        for _, overlayName in ipairs({"Gazette", "Notice", "Warning", "Options", "Menu"}) do
            local ov = mGui:FindFirstChild(overlayName)
            if ov and ov:IsA("GuiObject") and ov.Visible then
                ov.Visible = false
            end
        end

        local mUI = resolveMenuUI()
        if mUI and type(mUI.enterFailed) == "function" then
            -- Reset debounce lock (u572) jika sebelumnya tersangkut saat teleport/gagal
            pcall(mUI.enterFailed, "")
        end

        local wp = mGui:FindFirstChild("WorldPicker")
        if not wp or not wp:IsA("GuiObject") or not wp.Visible then return end

        local box: TextBox? = nil
        local wnFrame = wp:FindFirstChild("WorldName", true)
        if wnFrame then
            box = wnFrame:IsA("TextBox") and wnFrame or wnFrame:FindFirstChildWhichIsA("TextBox", true)
        end
        if not box then
            for _, desc in ipairs(wp:GetDescendants()) do
                if desc:IsA("TextBox") and desc.Visible then
                    box = desc
                    break
                end
            end
        end
        if not (box and box:IsA("TextBox")) then return end

        box.Text = cleanTarget
        task.wait(0.05)

        -- Cari tombol "Enter World" (skala UI memakai UIScale, jadi jangan pakai filter AbsoluteSize > 300!)
        local area = wp:FindFirstChild("Area") or wp
        local activeFrame = area:FindFirstChild("active")
        local mineFrame = area:FindFirstChild("mine")
        local recentFrame = area:FindFirstChild("recent")
        local enterBtn: GuiButton? = nil
        local bestScore = -1
        for _, desc in ipairs(area:GetDescendants()) do
            if desc:IsA("TextButton") and desc.Visible then
                if (activeFrame and desc:IsDescendantOf(activeFrame))
                    or (mineFrame and desc:IsDescendantOf(mineFrame))
                    or (recentFrame and desc:IsDescendantOf(recentFrame)) then
                    continue
                end
                local holder = desc.Parent
                local holderX = (holder and holder:IsA("GuiObject")) and holder.Size.X.Offset or 0
                local isHomeBtn = holder and holder:IsA("GuiObject") and holder.AnchorPoint.X < 0.6 and holderX > 0 and holderX < 200
                if not isHomeBtn then
                    local score = desc.AbsoluteSize.X * desc.AbsoluteSize.Y + desc.AbsolutePosition.X
                    if holder and holder:IsA("GuiObject") and holder.AnchorPoint.X >= 0.9 and holder.AnchorPoint.Y >= 0.9 then
                        score = score + 1000000
                    end
                    if desc.Size.X.Offset >= 300 or holderX >= 300 then
                        score = score + 500000
                    end
                    if score > bestScore then
                        bestScore = score
                        enterBtn = desc
                    end
                end
            end
        end

        if enterBtn then
            fireGuiButton(enterBtn)
            triggered = true
        else
            pcall(function()
                if type(firesignal) == "function" then
                    firesignal(box.FocusLost, true)
                    triggered = true
                end
            end)
            if type(getconnections) == "function" then
                local okF, conns = pcall(getconnections, box.FocusLost)
                if okF and type(conns) == "table" then
                    for _, conn in ipairs(conns) do
                        pcall(function() conn:Fire(true) end)
                        triggered = true
                    end
                end
            end
            if not triggered then
                pcall(function()
                    box:CaptureFocus()
                    sendKeySafe(Enum.KeyCode.Return, true)
                    task.wait(0.04)
                    sendKeySafe(Enum.KeyCode.Return, false)
                    triggered = true
                end)
            end
        end
    end)
    return triggered
end

local function attemptWarpWorld(targetWorld: string?)
    local cleanTarget = sanitizeWorldName(targetWorld)
    if #cleanTarget == 0 then return end
    if os.clock() < state.serverTeleportingUntil then
        return
    end
    if state.warpInFlight and (os.clock() - state.warpInFlightStartedAt) < 12.0 then
        return
    end

    state.warpInFlight = true
    state.warpInFlightStartedAt = os.clock()

    task.spawn(function()
        elevate()
        local okTry, errTry = pcall(function()
            World = findWorldFromAnySource()
            local app = resolveAppContext()
            local mUI = resolveMenuUI()
            resolveWorldNavFunctions()

            local w = World
            local inMenu = isMenuPickerVisible()
            local directEnter = (app and app.enterWorld) or (app and app.world and app.world.enter) or (w and w.enter) or enterWorldFn

            -- Layer 1: Panggil SATU metode enter resmi tanpa spam ganda saat InvokeServer berjalan
            local triedDirect = false
            local directFailedError = false
            if type(directEnter) == "function" then
                triedDirect = true
                local okCall, okEnter, errMsg, isTeleport = pcall(directEnter, cleanTarget)
                if okCall then
                    print(string.format("[AutoRejoin] enterWorld(%s) -> ok=%s msg=%s tp=%s",
                        cleanTarget, tostring(okEnter), tostring(errMsg), tostring(isTeleport)))
                    if isTeleport == true then
                        state.serverTeleportingUntil = os.clock() + 20
                        state.statusText = "Teleport server -> " .. cleanTarget
                        return
                    elseif okEnter == true then
                        pcall(closeMenuOverlays)
                        return
                    else
                        state.statusText = tostring(errMsg or ("Gagal masuk " .. cleanTarget))
                        -- Jika gagal saat di WorldPicker (mis. bukan error jaringan), jangan langsung double-call remote dalam 1 siklus;
                        -- hanya fallthrough UI jika remote error / bukan respons penolakan normal
                        if type(errMsg) == "string" and string.find(string.lower(errMsg), "couldn't reach") then
                            return
                        end
                    end
                else
                    directFailedError = true
                    warn("[AutoRejoin] Error enterWorld: " .. tostring(okEnter))
                end
            end

            -- Layer 2 & Layer 4: Saat berada di WorldPicker (MenuGui), gunakan menuUI.enter (setelah reset u572) atau klik tombol UI
            if inMenu or isMenuPickerVisible() then
                local menuEnter = (mUI and mUI.enter) or menuEnterFn
                if type(menuEnter) == "function" and (not triedDirect or directFailedError) then
                    if mUI and type(mUI.enterFailed) == "function" then
                        pcall(mUI.enterFailed, "")
                    end
                    local okM, errM = pcall(menuEnter, cleanTarget)
                    if not okM then
                        warn("[AutoRejoin] Error menuUI.enter: " .. tostring(errM))
                    end
                    task.wait(0.25)
                end
                if isMenuPickerVisible() and (not triedDirect or directFailedError) then
                    if tryWorldPickerUI(cleanTarget) then
                        print("[AutoRejoin] Mengirim masuk world lewat UI WorldPicker -> " .. cleanTarget)
                    end
                end
                return
            end

            -- Layer 3: Fallback /warp hanya jika saat ini masih berada di dalam world lain
            if isPlayerInWorld() then
                if w and type(w.warp) == "function" then
                    pcall(w.warp, cleanTarget)
                elseif type(warpFn) == "function" then
                    pcall(warpFn, cleanTarget)
                end
                pcall(function()
                    local tcs = game:GetService("TextChatService")
                    if tcs and tcs.TextChannels and tcs.TextChannels:FindFirstChild("RBXGeneral") then
                        (tcs.TextChannels.RBXGeneral :: any):SendAsync("/warp " .. cleanTarget)
                    end
                end)
            end
        end)
        if not okTry then
            warn("[AutoRejoin] Error attemptWarpWorld: " .. tostring(errTry))
        end
        state.warpInFlight = false
    end)
end

-- 🚶 Jalan PELAN per tile (anti-rubberband, sama seperti auto walk Plant/Harvest):
-- tahan tombol sampai pindah 1 tile, lepas, jeda, ulang. Ditutup penyelarasan halus ke tengah tile.
local STEP_PAUSE = 0.28

local function walkToTile(targetX: number, targetY: number?, timeoutSec: number?): boolean
    local tEnd = os.clock() + (timeoutSec or 40.0)
    elevate()
    state.isWalking = true
    local arrived = false
    local blockedCount = 0
    local lastJump = 0
    while os.clock() < tEnd and (state.enabled or state.isRejoining) do
        local px, py = getLivePos()
        local curCol, curRow = math.floor(px), math.floor(py)
        local rowOk = (targetY == nil) or math.abs(curRow - targetY) <= 1
        if curCol == targetX and rowOk then
            arrived = true
            break
        end
        -- naik platform: target lebih tinggi (angka Y lebih kecil)
        if targetY and curRow > targetY and (os.clock() - lastJump) > 0.8 then
            lastJump = os.clock()
            sendKeySafe(Enum.KeyCode.W, true)
            task.wait(0.22)
            sendKeySafe(Enum.KeyCode.W, false)
            task.wait(0.35)
        end
        if curCol ~= targetX then
            local dir = (targetX > curCol) and 1 or -1
            local moveKey = (dir > 0) and Enum.KeyCode.D or Enum.KeyCode.A
            local stopKey = (dir > 0) and Enum.KeyCode.A or Enum.KeyCode.D
            sendKeySafe(stopKey, false)
            sendKeySafe(moveKey, true)
            local t0 = os.clock()
            while os.clock() - t0 < 0.9 do
                task.wait(0.02)
                local cx = getLivePos()
                if math.floor(cx) ~= curCol then break end
            end
            sendKeySafe(moveKey, false)
            task.wait(STEP_PAUSE)
            local nx = getLivePos()
            if math.floor(nx) == curCol then
                blockedCount += 1
                if blockedCount >= 2 then
                    -- tersangkut rintangan 1 blok: lompat lalu lanjut
                    sendKeySafe(Enum.KeyCode.W, true)
                    task.wait(0.2)
                    sendKeySafe(Enum.KeyCode.W, false)
                    task.wait(0.3)
                    blockedCount = 0
                end
            else
                blockedCount = 0
            end
        else
            task.wait(0.25) -- kolom sudah pas, tunggu naik/turun ke baris target
        end
    end
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    sendKeySafe(Enum.KeyCode.W, false)
    -- Tunggu momentum berhenti lalu selaraskan halus ke tengah tile (targetX + 0.50)
    local function waitRejoinSettled(maxW: number)
        local tEndS = os.clock() + maxW
        local lastX = getLivePos()
        local stable = 0
        task.wait(0.03)
        while os.clock() < tEndS do
            local curX = getLivePos()
            if math.abs(curX - lastX) < 0.008 then
                stable += 1
                if stable >= 2 then return end
            else
                stable = 0
            end
            lastX = curX
            task.wait(0.03)
        end
    end
    waitRejoinSettled(0.25)
    for _ = 1, 7 do
        local px = getLivePos()
        local diff = (targetX + 0.5) - px
        if math.abs(diff) <= 0.08 then break end
        local key = (diff > 0) and Enum.KeyCode.D or Enum.KeyCode.A
        sendKeySafe(key, true)
        local hold = if math.abs(diff) > 0.28 then 0.036 elseif math.abs(diff) > 0.14 then 0.020 else 0.012
        task.wait(hold)
        sendKeySafe(key, false)
        waitRejoinSettled(0.14)
    end
    state.isWalking = false
    return arrived
end

-- =========================================================================
-- 🤖 AUTO START ENGINE (PnB + Auto Claim + Auto Collect GUI)
-- =========================================================================
local updateStatusUI: any = nil
local updateTargetUI: any = nil

local function releaseMovementKeys()
    sendKeySafe(Enum.KeyCode.A, false)
    sendKeySafe(Enum.KeyCode.D, false)
    sendKeySafe(Enum.KeyCode.W, false)
    sendKeySafe(Enum.KeyCode.S, false)
    sendKeySafe(Enum.KeyCode.Space, false)
end

local function hasLiveEnginePos(): boolean
    local app = resolveAppContext()
    if app and type(app.px) == "number" and type(app.py) == "number" then
        return true
    end
    if World and World.goTo then
        local ok, v = pcall(safeGetUpvalue, World.goTo, 1)
        if ok and type(v) == "table" and type(rawget(v, "px")) == "number" and type(rawget(v, "py")) == "number" then
            return true
        end
    end
    local char = lp and lp.Character
    local hrp = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
    return hrp ~= nil
end

local function resolveTargetDestination(): (number, number)
    if state.pinnedPos and state.lastX > 0 and state.lastY > 0 then
        return state.lastX, state.lastY
    end
    local pnbState = genv.PnB_State or shared.PnB_State
    if pnbState and pnbState.standPos and type(pnbState.standPos.x) == "number" and type(pnbState.standPos.y) == "number" then
        return math.floor(pnbState.standPos.x), math.floor(pnbState.standPos.y)
    end
    if genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos and type(genv.AutoBreakCustom.StandPos.x) == "number" then
        return math.floor(genv.AutoBreakCustom.StandPos.x), math.floor(genv.AutoBreakCustom.StandPos.y)
    end
    return state.lastX, state.lastY
end

local function findAutoCollectStartButton(): TextButton?
    local roots: { Instance } = {}
    if type(gethui) == "function" then
        local okH, hg = pcall(gethui)
        if okH and hg then table.insert(roots, hg) end
    end
    local pGui = lp:FindFirstChild("PlayerGui")
    if pGui then table.insert(roots, pGui) end
    if CoreGui then table.insert(roots, CoreGui) end

    for _, root in ipairs(roots) do
        local acGui = root:FindFirstChild("AutoCollectGUI")
        if acGui then
            for _, desc in ipairs(acGui:GetDescendants()) do
                if desc:IsA("TextButton") and string.find(string.upper(desc.Text), "AUTO COLLECT") then
                    return desc
                end
            end
        end
    end
    return nil
end

local function setAutoCollectRunning(shouldRun: boolean): boolean
    local ac = genv.AutoCollect
    if shouldRun then
        if ac and type(ac.Start) == "function" then
            local ok = pcall(ac.Start)
            if ok then return true end
        end
        local btn = findAutoCollectStartButton()
        if not btn then return false end
        if ac and ac.Status == "START" then
            -- Restart agar worker memakai data world terbaru setelah rejoin
            fireGuiButton(btn)
            task.wait(0.25)
        end
        if not ac or ac.Status ~= "START" then
            fireGuiButton(btn)
            task.wait(0.15)
        end
        return (genv.AutoCollect and genv.AutoCollect.Status == "START") or false
    else
        if ac and type(ac.Stop) == "function" then
            local ok = pcall(ac.Stop)
            if ok then return true end
        end
        if ac and ac.Status == "START" then
            local btn = findAutoCollectStartButton()
            if btn then
                fireGuiButton(btn)
                task.wait(0.15)
            end
            if genv.AutoCollect then
                genv.AutoCollect.Status = "IDLE"
            end
        end
        return true
    end
end

local function waitWorldLoaded(targetClean: string, timeoutSec: number): boolean
    local deadline = os.clock() + timeoutSec
    while os.clock() < deadline do
        World = findWorldFromAnySource()
        local app = resolveAppContext()
        local curW = sanitizeWorldName(getCurrentWorldName())
        local wReady = app and app.world and app.world.fg ~= nil
        if isPlayerInWorld() and curW == targetClean and (wReady or hasLiveEnginePos()) then
            return true
        end
        task.wait(0.25)
    end
    return false
end

local function ensurePnBAndCollectActive(destX: number, destY: number, wasPnB: boolean, wasClaim: boolean, wasCollect: boolean)
    -- Beri jeda singkat jika script PnB / ConfigManager baru saja boot dari autoexec
    local waitDeadline = os.clock() + 3.0
    while os.clock() < waitDeadline do
        local acts = genv.PnB_Actions or shared.PnB_Actions
        local st = genv.PnB_State or shared.PnB_State
        if acts and st and st.selectedBlockId then
            break
        end
        if not acts and not findAutoCollectStartButton() then
            task.wait(0.25)
        elseif acts and st and not st.selectedBlockId then
            task.wait(0.25)
        else
            break
        end
    end

    local pnbActions = genv.PnB_Actions or shared.PnB_Actions
    local pnbState = genv.PnB_State or shared.PnB_State
    local startedItems: { string } = {}

    if pnbActions and type(pnbActions.rehook) == "function" then
        pcall(pnbActions.rehook)
        task.wait(0.1)
    end

    -- 1. Aktifkan PnB Auto Claim (💎 Claim: ON) jika diinginkan (tanpa flicker OFF->ON)
    if (state.autoResumeClaim or wasClaim) and pnbActions and type(pnbActions.toggleClaim) == "function" then
        state.statusText = "Mengaktifkan Auto Claim PnB..."
        if updateStatusUI then pcall(updateStatusUI) end
        local okClaim, claimActive = pcall(pnbActions.toggleClaim, true)
        if okClaim and claimActive then
            table.insert(startedItems, "Claim")
            print("[AutoRejoin] Auto Claim PnB diaktifkan!")
        end
    end

    -- 2. Start Auto PnB HANYA jika blok dipilih, bukan stop staff, dan stok item target masih ada
    local blockedByOutOfStock = false
    if (state.autoResumePnB or wasPnB) and pnbActions and type(pnbActions.togglePnB) == "function" then
        if pnbState and not pnbState.standPos and destX > 0 and destY > 0 and type(pnbActions.setStandPos) == "function" then
            pcall(pnbActions.setStandPos, destX, destY)
        end

        local stopReason = pnbState and pnbState.stopReason
        local isStaffStop = (stopReason == "staff")
        local outOfStock = (pnbState and (pnbState.outOfStock == true or stopReason == "out_of_stock")) or false
        local hasStock = true
        if type(pnbActions.hasStock) == "function" then
            local okStock, stockRes = pcall(pnbActions.hasStock)
            if okStock then
                hasStock = (stockRes == true)
            end
        end

        if pnbState and not pnbState.selectedBlockId then
            warn("[AutoRejoin] Block PnB belum dipilih! Pilih item block di UI PnB terlebih dahulu.")
            state.statusText = "Masuk World (Pilih Block PnB)"
        elseif isStaffStop then
            print("[AutoRejoin] Stop karena Staff terdeteksi — Auto PnB tetap dimatikan.")
            state.statusText = "Stop Aman (Staff Terdeteksi)"
        elseif outOfStock or not hasStock then
            blockedByOutOfStock = true
            if pnbState and pnbState.autoPnB then
                pcall(pnbActions.togglePnB, false)
            end
            print("[AutoRejoin] Item target habis! Auto PnB tetap dimatikan (tidak dipaksa nyala).")
            state.statusText = "Item Target Habis (PnB OFF)"
        elseif pnbState and pnbState.autoPnB then
            table.insert(startedItems, "PnB")
        else
            state.statusText = "Memulai Auto PnB..."
            if updateStatusUI then pcall(updateStatusUI) end
            local okPnB, pnbActive = pcall(pnbActions.togglePnB, true)
            if okPnB and pnbActive then
                table.insert(startedItems, "PnB")
                print("[AutoRejoin] Auto PnB berhasil dijalankan!")
            elseif pnbState and (pnbState.outOfStock or pnbState.stopReason == "out_of_stock") then
                blockedByOutOfStock = true
                state.statusText = "Item Target Habis (PnB OFF)"
            end
        end
    end

    -- 3. Aktifkan Script AutoCollect GUI (auto_collect_and_drop_manual) jika terpasang & diaktifkan
    if state.autoStartCollectScript or wasCollect then
        local hasCollectUI = findAutoCollectStartButton() ~= nil or (genv.AutoCollect and type(genv.AutoCollect.Start) == "function")
        if hasCollectUI then
            state.statusText = "Mengaktifkan AutoCollect..."
            if updateStatusUI then pcall(updateStatusUI) end
            local okCol = setAutoCollectRunning(true)
            if okCol then
                table.insert(startedItems, "AutoCollect")
                print("[AutoRejoin] Script AutoCollect berhasil diaktifkan!")
            end
        end
    end

    if blockedByOutOfStock then
        if #startedItems > 0 then
            state.statusText = "Item Habis | PnB OFF (" .. table.concat(startedItems, "+") .. ")"
        else
            state.statusText = "Item Target Habis (PnB OFF)"
        end
    elseif #startedItems > 0 then
        state.statusText = "Aktif (" .. table.concat(startedItems, " + ") .. ")"
    elseif state.statusText == "Memulai Auto PnB..." or state.statusText == "Mengaktifkan Auto Claim PnB..." then
        state.statusText = "Rejoin Selesai (Standby)"
    end
end

local function performRejoinCycle(rawTarget: string?, isManual: boolean): boolean
    local cleanTarget = sanitizeWorldName(rawTarget)
    if #cleanTarget == 0 then
        cleanTarget = sanitizeWorldName(getCurrentWorldName())
        if #cleanTarget > 0 then state.targetWorld = cleanTarget end
    end
    if #cleanTarget == 0 or state.isRejoining then
        return false
    end

    state.isRejoining = true
    state.serverTeleportingUntil = 0
    state.warpInFlight = false
    state.warpInFlightStartedAt = 0
    local pnbActions = genv.PnB_Actions or shared.PnB_Actions
    local pnbState = genv.PnB_State or shared.PnB_State
    local wasPnB = (pnbState and pnbState.autoPnB == true) or false
    local wasClaim = (pnbState and pnbState.autoClaim == true) or false
    local wasCollect = (genv.AutoCollect and genv.AutoCollect.Status == "START") or false

    local okCycle, cycleResult = pcall(function()
        if not isManual then
            state.rejoinCount = state.rejoinCount + 1
        end
        state.statusText = string.format("Masuk World %s...", cleanTarget)
        if updateStatusUI then pcall(updateStatusUI) end
        print(string.format("[AutoRejoin] Memulai siklus rejoin -> %s (Rejoin #%d)", cleanTarget, state.rejoinCount))

        -- 1. Hentikan worker sementara agar tidak bentrok saat warp & jalan
        if pnbActions and type(pnbActions.togglePnB) == "function" and wasPnB then
            pcall(pnbActions.togglePnB, false)
        end
        if wasCollect then
            setAutoCollectRunning(false)
        end
        releaseMovementKeys()
        task.wait(1.0)

        -- 2. Warp berulang sampai benar-benar masuk world target (maks 90 detik)
        local deadline = os.clock() + 90
        local nextAttempt = 0
        local enteredTarget = false
        while os.clock() < deadline and (state.enabled or isManual) do
            World = findWorldFromAnySource()
            local curClean = sanitizeWorldName(getCurrentWorldName())
            if isPlayerInWorld() and curClean == cleanTarget then
                enteredTarget = true
                break
            end
            if os.clock() >= nextAttempt and os.clock() >= state.serverTeleportingUntil and (not state.warpInFlight or (os.clock() - state.warpInFlightStartedAt) >= 12.0) then
                nextAttempt = os.clock() + 4.0
                attemptWarpWorld(cleanTarget)
            end
            task.wait(0.5)
        end

        if not enteredTarget then
            state.statusText = "Gagal masuk " .. cleanTarget .. ", coba lagi"
            warn("[AutoRejoin] Timeout masuk world " .. cleanTarget)
            return false
        end

        -- 3. Tutup menu sisa (jika ada), tunggu grid & posisi karakter termuat, reset Net guard
        closeMenuOverlays()
        state.statusText = "Memuat map " .. cleanTarget .. "..."
        if updateStatusUI then pcall(updateStatusUI) end
        waitWorldLoaded(cleanTarget, 15.0)
        task.wait(1.5)
        closeMenuOverlays()

        World = findWorldFromAnySource()
        local app = resolveAppContext()
        if app and app.world then
            app.world.busySent = nil
        end
        pcall(healByteNet)
        releaseMovementKeys()

        -- 3b. Terapkan config bernama (★) + config per-world dulu supaya Pos Berdiri & block sudah benar
        if Hub.cfg and Hub.cfg.onWorldEntered then
            pcall(Hub.cfg.onWorldEntered, cleanTarget, true)
        end

        -- 4. Jalan menuju posisi berdiri / posisi tersimpan
        local destX, destY = resolveTargetDestination()
        if destX > 0 and destY > 0 then
            local curX, curY = getLivePos()
            state.statusText = string.format("Menuju Pos (%d, %d)...", destX, destY)
            if updateStatusUI then pcall(updateStatusUI) end
            print(string.format("[AutoRejoin] Masuk %s! Spawn: (%.1f, %.1f) -> Target: (%d, %d)", cleanTarget, curX, curY, destX, destY))
            for _ = 1, 2 do
                if walkToTile(destX, destY, 15.0) then
                    break
                end
                task.wait(0.4)
            end
            releaseMovementKeys()
            task.wait(0.3)
        end

        -- 5. Jalankan Auto PnB & Auto Collect
        ensurePnBAndCollectActive(destX, destY, wasPnB, wasClaim, wasCollect)
        return true
    end)

    releaseMovementKeys()
    state.outsideSeconds = 0
    state.lastRejoinAt = os.clock()
    state.warpInFlight = false
    state.isRejoining = false
    if okCycle and cycleResult == true then
        saveConfigToDisk()
        if updateStatusUI then pcall(updateStatusUI) end
        return true
    elseif not okCycle then
        warn("[AutoRejoin] Error siklus rejoin: " .. tostring(cycleResult))
        state.statusText = "Error Rejoin (Retry)"
    end
    if updateStatusUI then pcall(updateStatusUI) end
    return false
end

-- =========================================================================
-- 🖥️ USER INTERFACE (GUI) - Dark Card Theme
-- =========================================================================

-- GUI dikelola GROWBLOX HUB: modul ini hanya mengisi `page`
local sg: any = {Destroy = function() end}

if sg then
    local T = {
        bg = Color3.fromRGB(15, 17, 22),
        card = Color3.fromRGB(26, 30, 39),
        accent = Color3.fromRGB(99, 102, 241),
        green = Color3.fromRGB(34, 197, 94),
        red = Color3.fromRGB(239, 68, 68),
        text = Color3.fromRGB(236, 239, 244),
        sub = Color3.fromRGB(146, 154, 170),
        line = Color3.fromRGB(46, 52, 66),
    }
    local main = page

    local content = Instance.new("ScrollingFrame", main)
    content.Size = UDim2.new(1, -16, 1, -14)
    content.Position = UDim2.fromOffset(8, 7)
    content.BackgroundTransparency = 1
    content.BorderSizePixel = 0
    content.ScrollBarThickness = 3
    content.ScrollBarImageColor3 = T.accent
    content.CanvasSize = UDim2.new()
    content.AutomaticCanvasSize = Enum.AutomaticSize.Y

    local contentPad = Instance.new("UIPadding", content)
    contentPad.PaddingLeft = UDim.new(0, 2)
    contentPad.PaddingRight = UDim.new(0, 4)
    contentPad.PaddingBottom = UDim.new(0, 12)

    local list = Instance.new("UIListLayout", content)
    list.Padding = UDim.new(0, 6)
    list.SortOrder = Enum.SortOrder.LayoutOrder

    -- Info Card
    local infoCard = Instance.new("Frame", content)
    infoCard.Size = UDim2.new(1, 0, 0, 95)
    infoCard.BackgroundColor3 = T.card
    infoCard.BorderSizePixel = 0
    Instance.new("UICorner", infoCard).CornerRadius = UDim.new(0, 8)

    local statusLabel = Instance.new("TextLabel", infoCard)
    statusLabel.Size = UDim2.new(1, -16, 0, 20)
    statusLabel.Position = UDim2.fromOffset(8, 6)
    statusLabel.Text = "Status: 🟢 Aktif (Memantau World)"
    statusLabel.TextColor3 = T.green
    statusLabel.Font = Enum.Font.GothamBold
    statusLabel.TextSize = 11
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.BackgroundTransparency = 1

    local worldLabel = Instance.new("TextLabel", infoCard)
    worldLabel.Size = UDim2.new(1, -16, 0, 18)
    worldLabel.Position = UDim2.fromOffset(8, 26)
    worldLabel.Text = "World: --- | Target: ---"
    worldLabel.TextColor3 = T.text
    worldLabel.Font = Enum.Font.Gotham
    worldLabel.TextSize = 11
    worldLabel.TextXAlignment = Enum.TextXAlignment.Left
    worldLabel.BackgroundTransparency = 1

    local posLabel = Instance.new("TextLabel", infoCard)
    posLabel.Size = UDim2.new(1, -16, 0, 18)
    posLabel.Position = UDim2.fromOffset(8, 44)
    posLabel.Text = "Pos Live: (0, 0) | Target: (0, 0)"
    posLabel.TextColor3 = T.text
    posLabel.Font = Enum.Font.Gotham
    posLabel.TextSize = 11
    posLabel.TextXAlignment = Enum.TextXAlignment.Left
    posLabel.BackgroundTransparency = 1

    local statsLabel = Instance.new("TextLabel", infoCard)
    statsLabel.Size = UDim2.new(1, -16, 0, 18)
    statsLabel.Position = UDim2.fromOffset(8, 64)
    statsLabel.Text = "🛡️ Anti-AFK: ON | Rejoin Count: 0"
    statsLabel.TextColor3 = T.sub
    statsLabel.Font = Enum.Font.Gotham
    statsLabel.TextSize = 10
    statsLabel.TextXAlignment = Enum.TextXAlignment.Left
    statsLabel.BackgroundTransparency = 1

    -- Toggle Button
    local toggleBtn = Instance.new("TextButton", content)
    toggleBtn.Size = UDim2.new(1, 0, 0, 32)
    toggleBtn.BackgroundColor3 = T.green
    toggleBtn.Text = "🟢 Auto Rejoin & Walk: ON"
    toggleBtn.TextColor3 = Color3.new(1, 1, 1)
    toggleBtn.Font = Enum.Font.GothamBold
    toggleBtn.TextSize = 12
    Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 6)

    toggleBtn.MouseButton1Click:Connect(function()
        state.enabled = not state.enabled
        if state.enabled then
            toggleBtn.BackgroundColor3 = T.green
            toggleBtn.Text = "🟢 Auto Rejoin & Walk: ON"
            statusLabel.Text = "Status: 🟢 Aktif (Memantau World)"
            statusLabel.TextColor3 = T.green
        else
            toggleBtn.BackgroundColor3 = T.red
            toggleBtn.Text = "🔴 Auto Rejoin & Walk: OFF"
            statusLabel.Text = "Status: ⏸️ Dihentikan (Manual Pause)"
            statusLabel.TextColor3 = T.red
        end
    end)

    -- Manual Pos Pin Row (Pin + Unlock)
    local pinRow = Instance.new("Frame", content)
    pinRow.Size = UDim2.new(1, 0, 0, 28)
    pinRow.BackgroundTransparency = 1

    local pinBtn = Instance.new("TextButton", pinRow)
    pinBtn.Size = UDim2.new(0.80, -4, 1, 0)
    pinBtn.BackgroundColor3 = T.card
    pinBtn.Text = state.pinnedPos and "🔒 Posisi Terkunci (Klik Update)" or "📍 Kunci World & Posisi Sekarang"
    pinBtn.TextColor3 = state.pinnedPos and T.green or T.accent
    pinBtn.Font = Enum.Font.GothamBold
    pinBtn.TextSize = 11
    Instance.new("UICorner", pinBtn).CornerRadius = UDim.new(0, 6)

    local unlockBtn = Instance.new("TextButton", pinRow)
    unlockBtn.Size = UDim2.new(0.20, 0, 1, 0)
    unlockBtn.Position = UDim2.new(0.80, 0, 0, 0)
    unlockBtn.BackgroundColor3 = T.card
    unlockBtn.Text = "🔓"
    unlockBtn.TextColor3 = T.sub
    unlockBtn.Font = Enum.Font.GothamBold
    unlockBtn.TextSize = 12
    Instance.new("UICorner", unlockBtn).CornerRadius = UDim.new(0, 6)

    local function refreshPinUI()
        pinBtn.Text = state.pinnedPos and "🔒 Posisi Terkunci (Klik Update)" or "📍 Kunci World & Posisi Sekarang"
        pinBtn.TextColor3 = state.pinnedPos and T.green or T.accent
    end

    pinBtn.MouseButton1Click:Connect(function()
        elevate()
        local curX, curY = getLivePos()
        local curW = sanitizeWorldName(getCurrentWorldName())
        if #curW > 0 then
            state.targetWorld = curW
        end
        state.lastX = math.floor(curX)
        state.lastY = math.floor(curY)
        state.pinnedPos = true
        local pnbActions = genv.PnB_Actions or shared.PnB_Actions
        local pnbState = genv.PnB_State or shared.PnB_State
        if pnbActions and pnbState and not pnbState.standPos and type(pnbActions.setStandPos) == "function" then
            pcall(pnbActions.setStandPos, state.lastX, state.lastY)
        end
        refreshPinUI()
        saveConfigToDisk()
        if updateTargetUI then updateTargetUI() end
        print(string.format("[AutoRejoin] World & Posisi dikunci: %s (%d, %d)", state.targetWorld, state.lastX, state.lastY))
    end)

    unlockBtn.MouseButton1Click:Connect(function()
        elevate()
        state.pinnedPos = false
        refreshPinUI()
        saveConfigToDisk()
        if updateTargetUI then updateTargetUI() end
        print("[AutoRejoin] Kunci posisi dilepas (mode ikuti StandPos / Live).")
    end)

    -- Manual Warp & Start Button
    local warpBtn = Instance.new("TextButton", content)
    warpBtn.Size = UDim2.new(1, 0, 0, 28)
    warpBtn.BackgroundColor3 = T.card
    warpBtn.Text = "🚀 Masuk, Jalan & Start PnB + Collect"
    warpBtn.TextColor3 = T.text
    warpBtn.Font = Enum.Font.GothamBold
    warpBtn.TextSize = 11
    Instance.new("UICorner", warpBtn).CornerRadius = UDim.new(0, 6)

    warpBtn.MouseButton1Click:Connect(function()
        task.spawn(function()
            performRejoinCycle(state.targetWorld, true)
        end)
    end)

    local function makeToggleRow(text: string, onClick: (TextButton) -> ())
        local row = Instance.new("Frame", content)
        row.Size = UDim2.new(1, 0, 0, 24)
        row.BackgroundColor3 = T.card
        Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

        local btn = Instance.new("TextButton", row)
        btn.Size = UDim2.new(1, 0, 1, 0)
        btn.BackgroundTransparency = 1
        btn.Text = text
        btn.TextColor3 = T.text
        btn.Font = Enum.Font.Gotham
        btn.TextSize = 11
        btn.TextXAlignment = Enum.TextXAlignment.Left

        btn.MouseButton1Click:Connect(function()
            onClick(btn)
        end)
        return btn
    end

    local function syncToggleLabels(pnbBtn: TextButton, claimBtn: TextButton, collectBtn: TextButton, afkBtn: TextButton)
        pnbBtn.Text = state.autoResumePnB and "  ☑️ Auto-Start PnB (Put & Break)" or "  ⬜ Auto-Start PnB (Put & Break)"
        claimBtn.Text = state.autoResumeClaim and "  ☑️ Auto-Claim PnB (💎 Claim: ON)" or "  ⬜ Auto-Claim PnB (💎 Claim: OFF)"
        collectBtn.Text = state.autoStartCollectScript and "  ☑️ Auto-Start AutoCollect GUI" or "  ⬜ Auto-Start AutoCollect GUI"
        afkBtn.Text = state.antiAFK and "  🛡️ Anti-AFK 20-Menit Aktif" or "  ⬜ Anti-AFK Nonaktif"
    end

    local pnbCheck: TextButton
    local claimCheck: TextButton
    local collectCheck: TextButton
    local afkCheck: TextButton

    pnbCheck = makeToggleRow("", function()
        state.autoResumePnB = not state.autoResumePnB
        syncToggleLabels(pnbCheck, claimCheck, collectCheck, afkCheck)
        saveConfigToDisk()
    end)

    claimCheck = makeToggleRow("", function()
        state.autoResumeClaim = not state.autoResumeClaim
        syncToggleLabels(pnbCheck, claimCheck, collectCheck, afkCheck)
        saveConfigToDisk()
    end)

    collectCheck = makeToggleRow("", function()
        state.autoStartCollectScript = not state.autoStartCollectScript
        syncToggleLabels(pnbCheck, claimCheck, collectCheck, afkCheck)
        saveConfigToDisk()
    end)

    afkCheck = makeToggleRow("", function()
        state.antiAFK = not state.antiAFK
        syncToggleLabels(pnbCheck, claimCheck, collectCheck, afkCheck)
        statsLabel.Text = string.format("🛡️ Anti-AFK: %s | Rejoin Count: %d", state.antiAFK and "ON" or "OFF", state.rejoinCount)
        saveConfigToDisk()
    end)

    syncToggleLabels(pnbCheck, claimCheck, collectCheck, afkCheck)

    updateStatusUI = function()
        elevate()
        local curX, curY = getLivePos()
        local curW = getCurrentWorldName() or "---"
        local inW = isPlayerInWorld()
        local destX, destY = resolveTargetDestination()
        if not state.enabled then
            statusLabel.Text = "Status: ⏸️ Dihentikan (Manual Pause)"
            statusLabel.TextColor3 = T.red
        elseif state.isRejoining then
            statusLabel.Text = "Status: 🔄 " .. (state.statusText or "Rejoining...")
            statusLabel.TextColor3 = T.accent
        else
            statusLabel.Text = "Status: 🟢 " .. (state.statusText or "Memantau World")
            statusLabel.TextColor3 = T.green
        end
        worldLabel.Text = string.format("World: %s | Target: %s", inW and curW or "(Lobby/Menu)", (state.targetWorld and #state.targetWorld > 0) and state.targetWorld or "---")
        posLabel.Text = string.format("Pos: (%.1f, %.1f) | Tujuan%s: (%d, %d)", curX, curY, state.pinnedPos and "🔒" or "", destX, destY)
        statsLabel.Text = string.format("🛡️ Anti-AFK: %s | Rejoin Count: %d", state.antiAFK and "ON" or "OFF", state.rejoinCount)
    end

    updateTargetUI = function()
        updateStatusUI()
    end
end

-- =========================================================================
-- 🔄 MAIN REJOIN & RETURN WATCHDOG LOOP
-- =========================================================================
state.watchdogThread = task.spawn(function()
    elevate()
    print("[AutoRejoin] Watchdog Auto Rejoin & Auto Start (PnB + Collect) aktif.")
    state.outsideSeconds = 0

    while true do
        task.wait(1.0)
        local okTick, errTick = pcall(function()
            elevate()
            World = findWorldFromAnySource()
            local inWorld = isPlayerInWorld()
            local curW = sanitizeWorldName(getCurrentWorldName())
            local targetClean = sanitizeWorldName(state.targetWorld)
            if #targetClean == 0 then
                local pnbSaved = sanitizeWorldName(genv.PnB_SavedWorld or shared.PnB_SavedWorld)
                if #pnbSaved > 0 and pnbSaved ~= "START" then
                    state.targetWorld = pnbSaved
                    targetClean = pnbSaved
                end
            end
            local pnbState = genv.PnB_State or shared.PnB_State
            local pnbOrCollectIntent = (pnbState and pnbState.autoPnB == true) or (genv.AutoCollect and genv.AutoCollect.Status == "START") or false
            local wrongWorld = inWorld and #targetClean > 0 and #curW > 0 and curW ~= targetClean and (state.pinnedPos or pnbOrCollectIntent)

            if inWorld and not wrongWorld then
                state.outsideSeconds = 0
                state.serverTeleportingUntil = 0
                if #curW > 0 then
                    state.currentWorld = curW
                    if not state.pinnedPos and (#targetClean == 0 or curW ~= "START") then
                        state.targetWorld = curW
                    end
                end

                -- Simpan/sinkronkan tujuan posisi tanpa merusak StandPos atau posisi terkunci
                if not state.isRejoining and not state.isWalking and not state.pinnedPos then
                    if pnbState and pnbState.standPos and type(pnbState.standPos.x) == "number" and pnbState.standPos.x > 0 then
                        state.lastX = math.floor(pnbState.standPos.x)
                        state.lastY = math.floor(pnbState.standPos.y)
                    elseif genv.AutoBreakCustom and genv.AutoBreakCustom.StandPos and type(genv.AutoBreakCustom.StandPos.x) == "number" and genv.AutoBreakCustom.StandPos.x > 0 then
                        state.lastX = math.floor(genv.AutoBreakCustom.StandPos.x)
                        state.lastY = math.floor(genv.AutoBreakCustom.StandPos.y)
                    elseif (os.clock() - state.lastRejoinAt) > 6 then
                        local px, py = getLivePos()
                        if px > 0 and py > 0 and hasLiveEnginePos() then
                            state.lastX = math.floor(px)
                            state.lastY = math.floor(py)
                        end
                    end
                end

                -- Simpan targetWorld & posisi secara berkala ke disk agar saat tiba-tiba keluar/restart ke WorldPicker tetap ingat world target
                local nowTarget = sanitizeWorldName(state.targetWorld)
                if #nowTarget > 0 and nowTarget ~= "START" and (nowTarget ~= state.lastSavedTarget or (os.clock() - state.lastSavedAt) >= 30) then
                    state.lastSavedTarget = nowTarget
                    state.lastSavedAt = os.clock()
                    saveConfigToDisk()
                end

                if pnbState and not pnbState.autoPnB and (pnbState.outOfStock == true or pnbState.stopReason == "out_of_stock") then
                    state.statusText = "Item Target Habis (PnB OFF)"
                elseif pnbState and pnbState.autoPnB and state.statusText == "Item Target Habis (PnB OFF)" then
                    state.statusText = "Memantau World (PnB ON)"
                end
            else
                state.outsideSeconds = state.outsideSeconds + 1
            end

            local triggerThreshold = isMenuPickerVisible() and 3 or 4
            if not (inWorld and not wrongWorld) and state.enabled and #targetClean > 0 and state.outsideSeconds <= triggerThreshold then
                state.statusText = string.format("Di luar world (%d/%ds)...", state.outsideSeconds, triggerThreshold)
            end

            if updateStatusUI then pcall(updateStatusUI) end

            -- 🚨 TRIGGER REJOIN: Jika terdeteksi keluar world (WorldPicker / Menu / START wrong world)
            targetClean = sanitizeWorldName(state.targetWorld)
            if state.enabled and state.outsideSeconds >= triggerThreshold and (not inWorld or wrongWorld) and #targetClean > 0 and not state.isRejoining then
                performRejoinCycle(targetClean, false)
            end
        end)
        if not okTick then
            warn("[AutoRejoin] Error loop watchdog: " .. tostring(errTick))
        end
    end
end)

-- =========================================================================
-- 🧹 CLEANUP HANDLER
-- =========================================================================
local function cleanup()
    genv.AutoRejoin_Active = false
    state.enabled = false
    state.antiAFK = false
    for _, conn in ipairs(state.connections) do
        pcall(function() conn:Disconnect() end)
    end
    state.connections = {}
    if state.watchdogThread then pcall(task.cancel, state.watchdogThread) end
    if state.afkThread then pcall(task.cancel, state.afkThread) end
    if sg then pcall(function() sg:Destroy() end) end
    print("[AutoRejoin] Script dihentikan dan dibersihkan.")
end

genv.AutoRejoin_Cleanup = cleanup
shared.AutoRejoin_Cleanup = cleanup

Hub.registerModule("Rejoin", {
    isRunning = function() return state.isRejoining == true end,
    cleanup = function() if genv.AutoRejoin_Cleanup then genv.AutoRejoin_Cleanup() end end,
})

print("[AutoRejoin] Auto Rejoin & Position Guardian (Ultra Pro V1.0) siap digunakan!")

end})


-- =========================================================================
-- 💾 TAB CONFIG (UI)
-- =========================================================================
Hub.define("Config", {order = 3, icon = "💾", label = "Config", sub = "Simpan & auto-load", short = "Cfg", theme = false, init = function(Hub, page)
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
    local function nextOrd(): number ord += 1; return ord end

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
    local perWorldBtn = mk("TextButton", body, {
        Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = C.card, Text = "", Font = Enum.Font.GothamBold, TextSize = 10, LayoutOrder = nextOrd(),
    }, 8)
    local function refreshPerWorld()
        local on = Hub.cfg.settings.perWorld == true
        perWorldBtn.Text = on and "🌍  Simpan & pulihkan config per world: ON" or "🌍  Simpan & pulihkan config per world: OFF"
        perWorldBtn.TextColor3 = on and C.green or C.sub
    end
    perWorldBtn.MouseButton1Click:Connect(function()
        Hub.cfg.settings.perWorld = not Hub.cfg.settings.perWorld
        Hub.cfg.saveSettings()
        refreshPerWorld()
        Hub.toast(Hub.cfg.settings.perWorld and "Config per world aktif: perubahan disimpan otomatis per world" or "Config per world dimatikan")
    end)
    mk("TextLabel", body, {
        Size = UDim2.new(1, 0, 0, 72), TextWrapped = true, TextSize = 9, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrd(),
        Text = "Yang tersimpan: pengaturan PnB (block terpilih, posisi berdiri/stok/drop seed, arah, mode, tile, delay, rejoin) + WORLD saat disimpan. ★ = dimuat otomatis tiap hub jalan dan tiap masuk world. Kalau disconnect lalu hub jalan lagi (autoexecute), bot otomatis join ke world tersimpan (butuh Auto Rejoin PnB aktif). Config per world: tiap world menyimpan pengaturannya sendiri otomatis (block, posisi, tile) dan dipulihkan saat masuk world itu. Posisi berlaku per world.",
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
        for _ in pairs(data.modules) do hasAny = true; break end
        if not hasAny then
            Hub.toast("⚠ Buka tab PnB dulu sebelum menyimpan")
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
    refreshPerWorld()
    refreshList()
end})


-- =========================================================================
-- 🖥️ HUB UI (sidebar tab kiri + konten kanan, tema biru gelap)
-- =========================================================================
local function destroyStaleHubGuis()
    local containers: { Instance } = {}
    if type(gethui) == "function" then
        local okH, hg = pcall(gethui)
        if okH and typeof(hg) == "Instance" then table.insert(containers, hg) end
    end
    local pGui = lp and lp:FindFirstChild("PlayerGui")
    if pGui then table.insert(containers, pGui) end
    for _, c in ipairs(containers) do
        local old = c:FindFirstChild("GrowbloxHub")
        if old then pcall(function() old:Destroy() end) end
    end
end
destroyStaleHubGuis()

local gui = Instance.new("ScreenGui")
gui.Name = "GrowbloxHub"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 100
if type(gethui) == "function" then
    local okH, hg = pcall(gethui)
    if okH and typeof(hg) == "Instance" then
        pcall(function() gui.Parent = hg end)
    end
end
if not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end
Hub.gui = gui

local cam0 = workspace.CurrentCamera
local vp0 = cam0 and cam0.ViewportSize or Vector2.new(1280, 720)
local WIN_W = math.min(560, math.max(340, vp0.X - 24))
local WIN_H = math.min(480, math.max(260, vp0.Y - 24))
local SIDE_W = if WIN_W < 450 then 112 else 138
local HEAD_H = 42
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
mk("TextLabel", header, {Size = UDim2.fromOffset(170, 14), Position = UDim2.fromOffset(40, 23), Text = "PnB  •  Rejoin  •  Config", TextColor3 = C.sub, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Left})

local chipW = if WIN_W < 450 then 84 else 116
local chip = mk("Frame", header, {Size = UDim2.fromOffset(chipW, 22), Position = UDim2.new(1, -(chipW + 74), 0, 10), BackgroundColor3 = C.card}, 11)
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
    m.tabName.Font = active and Enum.Font.GothamBold or Enum.Font.GothamMedium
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
        local minW = math.min(480, math.max(340, vp.X - 24))
        local minH = math.min(380, math.max(260, vp.Y - 24))
        win.Size = UDim2.fromOffset(
            math.clamp(rSize.X + d.X, minW, math.max(minW, vp.X - 20)),
            math.clamp(rSize.Y + d.Y, minH, math.max(minH, vp.Y - 20)))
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

-- modul latar belakang (mis. Auto Rejoin) langsung dimuat tanpa perlu dibuka tabnya
for _, id in ipairs(Hub.order) do
    local m = Hub.modules[id]
    if m.autoInit and not m.loaded and not m.loading then
        m.loading = true
        m.loadLabel.Visible = true
        table.insert(Hub.initQueue, m)
    end
end
print("[GrowbloxHub] Siap. Tab: PnB • Rejoin • Config (modul dimuat saat tab dibuka).")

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
