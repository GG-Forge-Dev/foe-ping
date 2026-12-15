-- FoePing - by GG Forge
-- Detección. Sin registro de combate (protegido en este cliente), así que mira
-- lo que el jugador ya tiene a la vista: placas de nombre, objetivo, foco y
-- mouseover. Solo eventos: cada unidad se lee una vez al aparecer; no hay
-- barrido periódico. El único temporizador limpia la lista cada 5 s y solo
-- existe mientras hay enemigos en ella.
local _, ns = ...
local Logic = ns.Logic
local Secret, Read = ns.Secret, ns.Read

local Detect = {}
ns.Detect = Detect

local near = Logic.NewNear()
ns.near = near

local TICK = 5          -- segundos entre limpiezas de la lista
local GONE_WINDOW = 1.5 -- un pícaro que entra en sigilo pierde la placa antes que llegue el hechizo
local STEALTH_DEDUP = 3 -- el mismo hechizo llega una vez por cada token que apunta al jugador
local GUID_MAX = 300

local active = false
local tickPending = false
local plates = {}       -- "nameplate3" -> clave del enemigo, false (no lo es) o "?" (secreto)
local gone = {}         -- "nameplate3" -> { key, at } de placas que acaban de irse
local guids, guidCount = {}, 0 -- GUID -> clave, para victorias y derrotas (solo esta sesión)
local lastStealth = {}  -- clave -> GetTime() del último aviso de sigilo
local stealthNames      -- nombres de los hechizos de sigilo en el idioma del cliente

local WATCHED = { target = true, focus = true, mouseover = true }

------------------------------------------------------------------------
-- Leer unidades
------------------------------------------------------------------------

local function RememberGUID(guid, key)
    if guids[guid] == key then return end
    if not guids[guid] then
        if guidCount >= GUID_MAX then guids, guidCount = {}, 0 end
        guidCount = guidCount + 1
    end
    guids[guid] = key
end

local info = {} -- se reutiliza en cada lectura para no crear tablas

-- Clave e información de un jugador enemigo. nil si no lo es; nil, true si el
-- cliente lo guarda en secreto (se vuelve a mirar al salir de combate).
local function ReadEnemy(unit)
    local isPlayer = UnitIsPlayer(unit)
    if Secret(isPlayer) then return nil, true end
    if not isPlayer then return nil end
    local enemy = UnitIsEnemy("player", unit)
    if Secret(enemy) then return nil, true end
    if not enemy then return nil end
    local name, surname = UnitName(unit)
    if Secret(name) or Secret(surname) then return nil, true end
    if UNKNOWNOBJECT and name == UNKNOWNOBJECT then return nil, true end -- aún sin cargar
    local key = Logic.Key(name, surname)
    if not key then return nil end

    local _, class = UnitClass(unit)
    info.class = type(Read(class)) == "string" and class or nil
    local level = Read(UnitLevel(unit))
    info.level = type(level) == "number" and level > 0 and level or nil -- -1 = calavera
    local guild = Read((GetGuildInfo(unit)))
    info.guild = type(guild) == "string" and guild ~= "" and guild or nil
    local guid = Read(UnitGUID(unit))
    if type(guid) == "string" then RememberGUID(guid, key) end
    return key, false
end
Detect.ReadEnemy = ReadEnemy

local Tick
local function EnsureTick()
    if not tickPending and near.count > 0 then
        tickPending = true
        C_Timer.After(TICK, Tick)
    end
end

function Tick()
    tickPending = false
    if not active then return end
    Logic.Prune(near, GetTime())
    ns.ListChanged(false)
    EnsureTick()
end

-- Lee una unidad y, si es un enemigo, la apunta en la lista (y avisa si toca).
local function Spot(unit, onPlate)
    local key, hidden = ReadEnemy(unit)
    if not key then return nil, hidden end
    local now = GetTime()
    local isNew, e = Logic.See(near, key, info, now)
    if onPlate then e.onPlate = true end
    if isNew and Logic.ShouldAlert(near, key, now) then ns.Alert(e, "near") end
    ns.ListChanged(isNew)
    EnsureTick()
    return key
end

local function SpotPlate(unit)
    local key, hidden = Spot(unit, true)
    plates[unit] = key or (hidden and "?") or false
    return key
end

------------------------------------------------------------------------
-- Sigilo
------------------------------------------------------------------------

local function LoadStealthNames()
    stealthNames = {}
    local get = C_Spell and C_Spell.GetSpellName
    if not get then return end
    for id in pairs(Logic.STEALTH_IDS) do
        local ok, name = pcall(get, id)
        name = ok and Read(name)
        if type(name) == "string" and name ~= "" then stealthNames[name] = true end
    end
end

local function IsStealthCast(unit, spellID)
    if Logic.STEALTH_IDS[spellID] then return true end
    -- Por si Forever cambió algún número: el nombre, solo para jugadores.
    if not next(stealthNames) or not Read(UnitIsPlayer(unit)) then return false end
    local ok, name = pcall(C_Spell.GetSpellName, spellID)
    name = ok and Read(name)
    return type(name) == "string" and stealthNames[name] == true
end

local function OnCast(unit, spellID)
    if type(unit) ~= "string" then return end
    local isPlate = unit:find("^nameplate%d") ~= nil
    if not isPlate and not WATCHED[unit] then return end
    if Secret(spellID) or type(spellID) ~= "number" or not IsStealthCast(unit, spellID) then return end
    local now = GetTime()
    local key
    if isPlate then key = SpotPlate(unit) else key = Spot(unit) end -- la placa queda apuntada para cuando se vaya
    if not key then
        local g = gone[unit]
        if not (g and now - g.at <= GONE_WINDOW) then return end
        key = g.key
    end
    if lastStealth[key] and now - lastStealth[key] < STEALTH_DEDUP then return end
    lastStealth[key] = now
    for k, t in pairs(lastStealth) do
        if now - t >= STEALTH_DEDUP then lastStealth[k] = nil end
    end
    ns.Alert(near.list[key] or { key = key }, "stealth")
end

------------------------------------------------------------------------
-- Victorias (golpe de gracia tuyo o de tu mascota) y derrotas (resumen de muerte)
------------------------------------------------------------------------

local function Save(key, won)
    Logic.AddResult(ns.db.score, key, won, time())
end

local function OnPartyKill(attackerGUID, targetGUID)
    attackerGUID, targetGUID = Read(attackerGUID), Read(targetGUID)
    if type(attackerGUID) ~= "string" or type(targetGUID) ~= "string" then return end
    local mine = attackerGUID == Read(UnitGUID("player")) or attackerGUID == Read(UnitGUID("pet"))
    local key = mine and guids[targetGUID]
    if key then Save(key, true) end
end

local RECAP_DELAYS = { 0.5, 2 } -- el resumen se rellena poco después de morir
local lastRecap

local function RecapID()
    local ok, link = pcall(C_DeathRecap.GetRecapLink)
    link = ok and Read(link)
    return type(link) == "string" and tonumber(link:match("death:(%d+)")) or nil
end

-- Quién dio el golpe de gracia, si fue un jugador enemigo. "stale" si el
-- resumen aún es el de una muerte anterior.
local function KillerFromRecap()
    if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return nil end
    local id = C_DeathRecap.GetRecapLink and RecapID()
    if id and id == lastRecap then return nil, "stale" end
    lastRecap = id
    local ok, events = pcall(C_DeathRecap.GetRecapEvents)
    if not ok or type(events) ~= "table" or ns.SecretTable(events) then return nil end
    local ev = events[1]
    if type(ev) ~= "table" or ns.SecretTable(ev) or Read(ev.hideCaster) then return nil end
    local stamp = Read(ev.timestamp)
    if type(stamp) == "number" and stamp > 1000000000 and math.abs(time() - stamp) > 60 then
        return nil, "stale"
    end
    local guid = Read(ev.sourceGUID)
    if type(guid) ~= "string" or not guid:find("^Player%-") then return nil end
    return guids[guid] or Logic.KeyFromText(Read(ev.sourceName))
end

local function ResolveDeath(attempt)
    local key, why = KillerFromRecap()
    if not key and why == "stale" and attempt < #RECAP_DELAYS then
        C_Timer.After(RECAP_DELAYS[attempt + 1] - RECAP_DELAYS[attempt], function() ResolveDeath(attempt + 1) end)
        return
    end
    if key then Save(key, false) end
end

local FEIGN_DEATH = 5384
local function FeigningDeath()
    if UnitIsFeignDeath and Read(UnitIsFeignDeath("player")) == true then return true end
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if get then
        local ok, aura = pcall(get, FEIGN_DEATH)
        return ok and type(aura) == "table"
    end
    return false
end

------------------------------------------------------------------------
-- Eventos de detección: solo registrados donde se vigila.
------------------------------------------------------------------------

local EVENTS = {
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED", "UNIT_SPELLCAST_SUCCEEDED",
    "PLAYER_REGEN_ENABLED", "PARTY_KILL", "PLAYER_DEAD",
}

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, a, b, c)
    if event == "NAME_PLATE_UNIT_ADDED" then
        gone[a] = nil
        SpotPlate(a)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        local key = plates[a]
        plates[a] = nil
        if type(key) == "string" and key ~= "?" then
            local now = GetTime()
            Logic.PlateGone(near, key, now)
            gone[a] = { key = key, at = now }
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        OnCast(a, c)
    elseif event == "PLAYER_TARGET_CHANGED" then
        Spot("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        Spot("mouseover")
    elseif event == "PLAYER_FOCUS_CHANGED" then
        Spot("focus")
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- Lo que en combate llegó en secreto se lee ahora.
        for unit, key in pairs(plates) do
            if key == "?" then SpotPlate(unit) end
        end
    elseif event == "PARTY_KILL" then
        OnPartyKill(a, b)
    elseif event == "PLAYER_DEAD" then
        if not FeigningDeath() then
            C_Timer.After(RECAP_DELAYS[1], function() ResolveDeath(1) end)
        end
    end
end)

local function SetActive(on)
    if on == active then return end
    active = on
    if on then
        for _, e in ipairs(EVENTS) do pcall(events.RegisterEvent, events, e) end
        if not stealthNames then LoadStealthNames() end
        -- Placas que ya estaban (tras /reload o un cambio de zona sin pantalla de carga).
        for i = 1, 40 do
            local unit = "nameplate" .. i
            if Read(UnitExists(unit)) then SpotPlate(unit) end
        end
    else
        events:UnregisterAllEvents()
        wipe(plates)
        wipe(gone)
        Logic.Clear(near)
        ns.ListChanged(false)
    end
end

function Detect.IsActive() return active end

-- Decide si se vigila aquí. Se llama al entrar en el mundo, al cambiar de zona
-- y al cambiar una opción.
function Detect.UpdateZone()
    local db = ns.db
    if not db then return end
    local inInstance, instanceType = IsInInstance()
    inInstance, instanceType = Read(inInstance), Read(instanceType)
    local pvpType
    if C_PvP and C_PvP.GetZonePVPInfo then
        pvpType = Read(C_PvP.GetZonePVPInfo())
    elseif GetZonePVPInfo then
        pvpType = Read(GetZonePVPInfo())
    end
    SetActive(Logic.ActiveIn(inInstance and instanceType or "none", pvpType, db.bg))
end
