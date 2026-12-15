-- FoePing - by GG Forge
-- Ajustes guardados, la lista de enemigos cercanos (se crea al abrirla o con el
-- primer enemigo), la línea de victorias y derrotas en el tooltip, el icono del
-- minimapa y los comandos. La detección está en Detect.lua.
local ADDON, ns = ...
local L = ns.L
local Brand = ns.Brand
local Logic = ns.Logic
local near = ns.near

local PREFIX = "|cffe6b84d" .. ADDON .. "|r: "

local ROW_H, ROWS_MAX = 14, 10 -- filas visibles; el título dice cuántos hay en total
local TOP, BOTTOM = 24, 30     -- título arriba, crédito de GG Forge abajo

local db
local frame          -- ventana de la lista
local autoOpened     -- la abrió un enemigo (y se cierra sola cuando no queda ninguno)
local keptClosed     -- el jugador la cerró con enemigos: no se reabre hasta que se vayan
local hidingByUs

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end
ns.Print = Print

------------------------------------------------------------------------
-- Ventana: pequeña, movible, se cierra con Escape y crece con la lista.
------------------------------------------------------------------------

local function ScoreText(key)
    local s = db and db.score[key]
    return s and string.format(L.SCORE, s[1], s[2]) or nil
end

local function RowEnter(row)
    local e = row.entry
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Describe(e, true))
    if Logic.Short(e.key) ~= e.key then GameTooltip:AddLine((e.key:gsub("%-", " ")), 0.8, 0.8, 0.8) end
    if e.guild then GameTooltip:AddLine("<" .. e.guild .. ">", 0.6, 1, 0.6) end
    local score = ScoreText(e.key)
    if score then GameTooltip:AddLine(score, 0.9, 0.8, 0.5) end
    GameTooltip:Show()
end

local function RowLeave() GameTooltip:Hide() end

local function CreateRow(i)
    local row = CreateFrame("Button", nil, frame)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", 8, -TOP - (i - 1) * ROW_H)
    row:SetPoint("TOPRIGHT", -8, -TOP - (i - 1) * ROW_H)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT")
    row.name:SetJustifyH("LEFT")
    row.age = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.age:SetPoint("RIGHT")
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", RowLeave)
    frame.rows[i] = row
    return row
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local now = GetTime()
    local list = Logic.Sorted(near)
    local n = math.min(#list, ROWS_MAX)
    frame.title:SetText(#list > 0 and (ADDON .. " (" .. #list .. ")") or ADDON)
    for i = 1, n do
        local row = frame.rows[i] or CreateRow(i)
        local e = list[i]
        row.entry = e
        row.name:SetText(ns.Describe(e, false) .. " " .. (e.level or "??"))
        row.age:SetText(Logic.Age(e, now) or L.NOW)
        row:Show()
    end
    for i = n + 1, #frame.rows do
        frame.rows[i].entry = nil
        frame.rows[i]:Hide()
    end
    frame.empty:SetShown(n == 0)
    frame:SetHeight(TOP + math.max(n, 1) * ROW_H + BOTTOM)
end
ns.Refresh = Refresh

local function CreateMainFrame()
    local name = ADDON .. "Frame"
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(210, TOP + ROW_H + BOTTOM)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        db.pos = { point, relPoint, x, y }
    end)
    if db.pos then
        f:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
    else
        f:SetPoint("LEFT", UIParent, "LEFT", 20, 120)
    end
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0, 0, 0, 0.8)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Brand.MEDIA .. "Icon")
    icon:SetSize(14, 14)
    icon:SetPoint("TOPLEFT", 6, -5)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    f.title:SetText(ADDON)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 1, 1)

    f.rows = {}
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.empty:SetPoint("TOPLEFT", 8, -TOP)
    f.empty:SetText(L.EMPTY)

    Brand.AddLogo(f)
    Brand.AddCredit(f)

    f:SetScript("OnShow", Refresh)
    f:SetScript("OnHide", function()
        if not hidingByUs and near.count > 0 then keptClosed = true end
        autoOpened = false
    end)
    tinsert(UISpecialFrames, name) -- se cierra con Escape
    f:Hide()
    return f
end

local function Toggle()
    frame = frame or CreateMainFrame()
    if frame:IsShown() then
        frame:Hide()
    else
        keptClosed = false
        frame:Show()
        autoOpened = false
    end
end
ns.Toggle = Toggle

-- La lista ha cambiado. isNew: ha llegado un enemigo nuevo (puede abrir la
-- ventana). Con la ventana cerrada no se dibuja nada.
function ns.ListChanged(isNew)
    if not db then return end
    if near.count == 0 then
        keptClosed = false
        if frame and frame:IsShown() and autoOpened then
            hidingByUs = true
            frame:Hide()
            hidingByUs = false
            return
        end
    elseif isNew and db.auto and not keptClosed and not (frame and frame:IsShown()) then
        frame = frame or CreateMainFrame()
        frame:Show()
        autoOpened = true
        return
    end
    Refresh()
end

------------------------------------------------------------------------
-- Tooltip: victorias y derrotas contra ese jugador, solo si las hay.
------------------------------------------------------------------------

local function OnUnitTooltip(tip)
    if tip ~= GameTooltip or not db or not tip.GetUnit then return end
    local _, unit = tip:GetUnit()
    if type(unit) ~= "string" or ns.Secret(unit) then return end
    local key = ns.Detect.ReadEnemy(unit)
    local score = key and ScoreText(key)
    if score then tip:AddLine(score, 0.9, 0.8, 0.5) end
end

local function HookTooltip()
    local processor = _G.TooltipDataProcessor
    if processor and processor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        processor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnitTooltip)
    elseif GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", OnUnitTooltip)
    end
end

------------------------------------------------------------------------
-- Icono del minimapa (LibDBIcon: lo recogen los addons que agrupan iconos)
------------------------------------------------------------------------

local function MinimapLibs()
    local stub = _G.LibStub
    if not stub then return nil, nil end
    return stub:GetLibrary("LibDataBroker-1.1", true), stub:GetLibrary("LibDBIcon-1.0", true)
end

local function CreateMinimapIcon()
    local ldb, dbicon = MinimapLibs()
    if not ldb or not dbicon then return end
    local launcher = ldb:NewDataObject(ADDON, {
        type = "launcher",
        text = ADDON,
        icon = Brand.MEDIA .. "Icon",
        OnClick = Toggle,
        OnTooltipShow = function(tip)
            tip:AddLine(ADDON)
            tip:AddLine(string.format(L.NEARBY, near.count), 1, 1, 1)
            tip:AddLine(L.TIP, 0.8, 0.8, 0.8, true)
            Brand.TooltipLine(tip)
        end,
    })
    dbicon:Register(ADDON, launcher, db.minimap)
end

local function ToggleMinimapIcon()
    local _, dbicon = MinimapLibs()
    if not dbicon then return end
    db.minimap.hide = not db.minimap.hide or nil
    if db.minimap.hide then
        dbicon:Hide(ADDON)
        Print(L.MINIMAP_OFF)
    else
        dbicon:Show(ADDON)
        Print(L.MINIMAP_ON)
    end
end

------------------------------------------------------------------------
-- Aviso único por personaje: las placas enemigas son el radar principal.
------------------------------------------------------------------------

local function CVarOff(name)
    if not GetCVar then return false end
    local ok, v = pcall(GetCVar, name)
    return ok and ns.Read(v) == "0"
end

local function PlateHint()
    if db.hinted or not ns.Detect.IsActive() then return end
    local text = CVarOff("nameplateShowEnemies") and L.HINT_PLATES
        or CVarOff("nameplateShowAll") and L.HINT_PLATES_ALL
    if text then
        db.hinted = true
        Print(text)
    end
end
ns.PlateHint = PlateHint

------------------------------------------------------------------------
-- Eventos: solo ADDON_LOADED al principio; el resto después de cargar.
------------------------------------------------------------------------

local function LoadSettings()
    FoePingDB = type(FoePingDB) == "table" and FoePingDB or {}
    db = FoePingDB
    if type(db.minimap) ~= "table" then db.minimap = {} end
    if type(db.score) ~= "table" then db.score = {} end
    if db.sound == nil then db.sound = true end
    if db.auto == nil then db.auto = true end
    db.bg = db.bg == true
    if type(db.pos) ~= "table" or type(db.pos[3]) ~= "number" or type(db.pos[4]) ~= "number" then db.pos = nil end
    Logic.PruneScore(db.score, time())
    ns.db = db
end

local hintPlanned
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        LoadSettings()
        CreateMinimapIcon()
        HookTooltip()
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("ZONE_CHANGED_NEW_AREA")
        return
    end
    ns.Detect.UpdateZone()
    if event == "PLAYER_ENTERING_WORLD" and not hintPlanned and not db.hinted then
        hintPlanned = true
        C_Timer.After(10, PlateHint) -- un addon de placas puede encenderlas tras entrar
    end
end)

------------------------------------------------------------------------
-- Comandos
------------------------------------------------------------------------

-- Memoria de FoePing (y de Spy si está cargado), para comparar.
local function Memory()
    local update = UpdateAddOnMemoryUsage
    local get = GetAddOnMemoryUsage or (C_AddOns and C_AddOns.GetAddOnMemoryUsage)
    if not update or not get then return end
    collectgarbage("collect")
    update()
    for _, addon in ipairs({ ADDON, "Spy" }) do
        local ok, kb = pcall(get, addon)
        if ok and type(kb) == "number" and kb > 0 then Print(string.format(L.MEMORY, addon, kb)) end
    end
end

local function Switch(key, on, off)
    db[key] = not db[key]
    Print(db[key] and L[on] or L[off])
end

SLASH_FOEPING1 = "/foeping"
SLASH_FOEPING2 = "/foe"
SlashCmdList.FOEPING = function(msg)
    if not db then return end
    msg = strlower(strtrim(msg or ""))
    if msg == "minimap" then
        ToggleMinimapIcon()
    elseif msg == "sound" then
        Switch("sound", "SOUND_ON", "SOUND_OFF")
    elseif msg == "auto" then
        Switch("auto", "AUTO_ON", "AUTO_OFF")
    elseif msg == "bg" then
        Switch("bg", "BG_ON", "BG_OFF")
        ns.Detect.UpdateZone()
    elseif msg == "mem" then
        Memory()
    elseif msg == "?" or msg == "help" or msg == "ayuda" or msg == "ajuda" then
        Print(L.HELP)
    else
        Toggle()
    end
end
