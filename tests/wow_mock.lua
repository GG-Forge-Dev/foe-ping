-- Imitación mínima del API de WoW para probar el addon fuera del juego.
-- No dibuja nada: guarda lo que el addon pide (textos, tamaños, scripts,
-- eventos) para que los tests lo comprueben. Un método que no está aquí no
-- hace nada y devuelve nil, así que el addon carga aunque use más API.
WOW = { printed = {}, timers = {}, locale = WOW_LOCALE or "enUS", now = 1700000000 }

unpack = unpack or table.unpack
tinsert, tremove = table.insert, table.remove
strlower, strupper, strfind, strsub, format = string.lower, string.upper, string.find, string.sub, string.format
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strsplit(sep, s)
    local out = {}
    for piece in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = piece end
    return unpack(out)
end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function GetLocale() return WOW.locale end
function GetServerTime() return WOW.now end
function InCombatLockdown() return WOW.combat == true end
BackdropTemplateMixin = {}
UISpecialFrames = {}
SlashCmdList = {}
C_Timer = {
    After = function(seconds, fn) table.insert(WOW.timers, { at = WOW.now + seconds, fn = fn }) end,
}

-- Avanza el reloj y ejecuta los temporizadores que toquen, cada uno en su
-- momento y por orden (un temporizador puede programar otro).
function WOW.advance(seconds)
    local target = WOW.now + (seconds or 0)
    while true do
        local best
        for i, t in ipairs(WOW.timers) do
            if t.at <= target and (not best or t.at < WOW.timers[best].at) then best = i end
        end
        if not best then break end
        local t = table.remove(WOW.timers, best)
        if t.at > WOW.now then WOW.now = t.at end
        t.fn()
    end
    WOW.now = target
end

------------------------------------------------------------------------
-- Marcos, texturas y textos
------------------------------------------------------------------------

local Object = {}
local function noop() end
-- Los métodos (empiezan por mayúscula) que no están aquí no hacen nada; los
-- campos que no existen son nil, como en una tabla normal.
local mt = { __index = function(_, k)
    return Object[k] or (type(k) == "string" and k:match("^%u") and noop) or nil
end }
local registry = {} -- evento -> marcos que lo escuchan

local function New(kind, parent)
    local o = setmetatable({ kind = kind, parent = parent, children = {}, scripts = {}, hooks = {}, shown = true,
        width = 0, height = 0, points = {}, events = {}, level = parent and (parent.level or 0) + 1 or 0 }, mt)
    if parent and parent.children then table.insert(parent.children, o) end
    return o
end

function Object:SetScript(name, fn) self.scripts[name] = fn end
function Object:GetScript(name) return self.scripts[name] end
function Object:HookScript(name, fn)
    self.hooks[name] = self.hooks[name] or {}
    table.insert(self.hooks[name], fn)
end
function Object:Fire(name, ...)
    if self.scripts[name] then self.scripts[name](self, ...) end
    for _, fn in ipairs(self.hooks[name] or {}) do fn(self, ...) end
end
function Object:Show()
    if self.shown then return end
    self.shown = true
    self:Fire("OnShow")
end
function Object:Hide()
    if not self.shown then return end
    self.shown = false
    self:Fire("OnHide")
end
function Object:SetShown(v) if v then self:Show() else self:Hide() end end
function Object:IsShown() return self.shown end
function Object:IsVisible()
    local o = self
    while o do
        if not o.shown then return false end
        o = o.parent
    end
    return true
end
function Object:SetSize(w, h)
    self.width, self.height = w, h
    self:Fire("OnSizeChanged", w, h)
end
function Object:SetWidth(w) self:SetSize(w, self.height) end
function Object:SetHeight(h) self:SetSize(self.width, h) end
function Object:GetWidth() return self.width end
function Object:GetHeight() return self.height end
function Object:GetSize() return self.width, self.height end
function Object:SetPoint(...) table.insert(self.points, { ... }) end
function Object:ClearAllPoints() self.points = {} end
function Object:GetPoint()
    local p = self.points[1] or { "CENTER" }
    return p[1], UIParent, p[1], 0, 0
end
function Object:GetParent() return self.parent end
function Object:GetFrameLevel() return self.level end
function Object:SetFrameLevel(l) self.level = l end
function Object:SetText(t) self.text = t end
function Object:GetText() return self.text end
function Object:GetStringWidth() return #(self.text or "") * 6 end
function Object:SetTexture(t) self.texture = t end
function Object:GetTexture() return self.texture end
function Object:SetChecked(v) self.checked = v and true or false end
function Object:GetChecked() return self.checked end
function Object:SetFocus() self.focused = true end
function Object:ClearFocus()
    if not self.focused then return end
    self.focused = false
    self:Fire("OnEditFocusLost")
end
function Object:HasFocus() return self.focused end
function Object:Click(button) self:Fire("OnClick", button or "LeftButton") end
function Object:CreateTexture() return New("Texture", self) end
function Object:CreateFontString() return New("FontString", self) end
function Object:CreateAnimationGroup()
    local g = New("AnimationGroup", self)
    g.CreateAnimation = function() return New("Animation", g) end
    g.Play = function() g.playing = true end
    g.Stop = function() g.playing = false end
    g.IsPlaying = function() return g.playing end
    return g
end
for _, which in ipairs({ "Normal", "Highlight", "Pushed", "Disabled" }) do
    Object["Set" .. which .. "Texture"] = function(self, t)
        self["tex" .. which] = self["tex" .. which] or New("Texture", self)
        self["tex" .. which].texture = t
    end
    Object["Get" .. which .. "Texture"] = function(self) return self["tex" .. which] end
end
function Object:RegisterEvent(e)
    self.events[e] = true
    registry[e] = registry[e] or {}
    registry[e][self] = true
end
function Object:UnregisterEvent(e)
    self.events[e] = nil
    if registry[e] then registry[e][self] = nil end
end
function Object:UnregisterAllEvents()
    for e in pairs(self.events) do self:UnregisterEvent(e) end
end
function Object:IsEventRegistered(e) return self.events[e] == true end

UIParent = New("Frame")
Minimap = New("Frame", UIParent)
GameTooltip = New("GameTooltip", UIParent)

function CreateFrame(kind, name, parent, template)
    local f = New(kind, parent)
    f.secure = type(template) == "string" and template:find("Secure") ~= nil
    if name then _G[name] = f end
    return f
end

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) table.insert(WOW.printed, msg) end }

------------------------------------------------------------------------
-- Ayudas para los tests
------------------------------------------------------------------------

-- Lanza un evento a todos los marcos que lo escuchan.
function WOW.fire(event, ...)
    local list = {}
    for f in pairs(registry[event] or {}) do list[#list + 1] = f end
    for _, f in ipairs(list) do
        if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

-- Ejecuta un comando de chat ("/comando", "argumentos").
function WOW.slash(command, msg)
    for key, fn in pairs(SlashCmdList) do
        local i = 1
        while _G["SLASH_" .. key .. i] do
            if _G["SLASH_" .. key .. i] == command then return fn(msg or "") end
            i = i + 1
        end
    end
    error("no hay ningún comando " .. command)
end

-- Último mensaje del chat, sin colores.
function WOW.lastPrint()
    local msg = WOW.printed[#WOW.printed]
    return msg and (msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Busca entre los descendientes de un marco (texturas y textos incluidos) el
-- primero que cumple la condición.
function WOW.find(root, test)
    for _, child in ipairs(root.children or {}) do
        if test(child) then return child end
        local found = WOW.find(child, test)
        if found then return found end
    end
end

------------------------------------------------------------------------
-- Unidades, zonas, sonidos y resumen de muerte (para FoePing)
------------------------------------------------------------------------

-- Un valor secreto del juego: no se puede comparar. En el mock es una tabla marcada.
function WOW.secret(v) return { __secret = true, value = v } end
function issecretvalue(v) return type(v) == "table" and v.__secret == true end

function GetTime() return WOW.now end
function time() return WOW.now end

-- WOW.units["nameplate1"] = { name, surname, enemy, player (por defecto true), class, level, guild, guid }
WOW.units = {}
local function U(unit) return WOW.units[unit] end
function UnitExists(unit) return U(unit) ~= nil end
function UnitIsPlayer(unit)
    local u = U(unit)
    if not u then return false end
    if u.player == nil then return true end
    return u.player
end
function UnitIsEnemy(_, unit) return U(unit) ~= nil and U(unit).enemy or false end
function UnitName(unit)
    local u = U(unit)
    if u then return u.name, u.surname end
end
function UnitClass(unit)
    local u = U(unit)
    if u then return u.class, u.class end
end
function UnitLevel(unit) return U(unit) and U(unit).level end
function GetGuildInfo(unit) return U(unit) and U(unit).guild end
function UnitGUID(unit)
    if unit == "player" then return "Player-1-ME" end
    if unit == "pet" then return WOW.petGUID end
    return U(unit) and U(unit).guid
end
function UnitOnTaxi() return WOW.taxi == true end
function UnitIsFeignDeath() return WOW.feign == true end

WOW.instance = "none"
function IsInInstance() return WOW.instance ~= "none", WOW.instance end
C_PvP = { GetZonePVPInfo = function() return WOW.pvpType end }

WOW.sounds = {}
SOUNDKIT = { MAP_PING = 3175, RAID_WARNING = 8959 }
function PlaySound(id) table.insert(WOW.sounds, id) end

RAID_CLASS_COLORS = { ROGUE = { r = 1, g = 0.96, b = 0.41 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Rogue", MAGE = "Mage" }

WOW.spellNames = { [1784] = "Stealth", [5215] = "Prowl", [133] = "Fireball" }
C_Spell = { GetSpellName = function(id) return WOW.spellNames[id] end }

-- WOW.recap = { id = 3, events = { { sourceGUID, sourceName, timestamp, hideCaster } } }
C_DeathRecap = {
    GetRecapLink = function() return WOW.recap and ("|Hdeath:" .. WOW.recap.id .. "|h[Death]|h") end,
    GetRecapEvents = function() return WOW.recap and WOW.recap.events end,
}

WOW.memory = {}
function UpdateAddOnMemoryUsage() end
collectgarbage = function() return 0 end -- fengari no lo implementa
function GetAddOnMemoryUsage(name) return WOW.memory[name] or 0 end

WOW.cvars = {}
function GetCVar(name) return WOW.cvars[name] end

WOW.tooltipHooks = {}
Enum = { TooltipDataType = { Unit = 2 } }
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) WOW.tooltipHooks[kind] = fn end }

------------------------------------------------------------------------
-- Marcos protegidos: un botón seguro, o un marco que contiene alguno, no se
-- puede mostrar, esconder, mover, cambiar de tamaño ni de atributos en combate.
-- El mock da error como el juego da "acción bloqueada".
------------------------------------------------------------------------

local function Protected(o)
    if o.secure then return true end
    for _, child in ipairs(o.children or {}) do
        if Protected(child) then return true end
    end
    return false
end
WOW.blocked = {}
local function Guard(name)
    local original = Object[name]
    Object[name] = function(self, ...)
        if WOW.combat and Protected(self) then
            table.insert(WOW.blocked, name)
            error("acción bloqueada en combate: " .. name, 2)
        end
        if original then return original(self, ...) end
    end
end
function Object:SetAttribute(k, v)
    self.attributes = self.attributes or {}
    self.attributes[k] = v
end
function Object:GetAttribute(k) return self.attributes and self.attributes[k] end
for _, name in ipairs({ "Show", "Hide", "SetPoint", "ClearAllPoints", "SetSize", "SetAttribute", "StartMoving",
    "SetFrameLevel" }) do
    Guard(name)
end
