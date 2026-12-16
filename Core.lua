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
local COMPACT_H = 22           -- sin enemigos: solo la línea del título

local db
local frame          -- ventana de la lista (normal: se puede cambiar en combate)
local clicks         -- capa de botones seguros encima de las filas (clic = seleccionar)
local bound = {}     -- claves con botón preparado, en el orden de las filas
local autoOpened     -- la abrió un enemigo (y se cierra sola cuando no queda ninguno)
local keptClosed     -- el jugador la cerró con enemigos: no se reabre hasta que se vayan
local pendingClose   -- se pidió cerrarla en combate: se cierra al salir
local hidingByUs

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end
ns.Print = Print

------------------------------------------------------------------------
-- Ventana: pequeña, movible y crece con la lista. Escape no la cierra: se
-- cierra con su X o con /foe.
--
-- Clic en un nombre = seleccionar a ese jugador. Seleccionar es una acción
-- protegida: solo la hace un botón seguro y sus atributos solo se cambian
-- fuera de combate. Los botones van en una capa aparte (anclada a la pantalla,
-- y la ventana anclada a ella), así la ventana no queda protegida y puede
-- abrirse, crecer o encogerse en combate. En combate las filas que ya tienen
-- botón no cambian de orden (un clic nunca selecciona a otro); los enemigos
-- nuevos van debajo, sin clic hasta salir de combate.
------------------------------------------------------------------------

local function InCombat() return InCombatLockdown() == true end

local function ScoreText(key)
    local s = db and db.score[key]
    return s and string.format(L.SCORE, s[1], s[2]) or nil
end

local function ShowEntryTooltip(owner, key, clickable)
    local e = key and near.list[key]
    if not e then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Describe(e, true))
    if Logic.Short(e.key) ~= e.key then GameTooltip:AddLine((e.key:gsub("%-", " ")), 0.8, 0.8, 0.8) end
    if e.guild then GameTooltip:AddLine("<" .. e.guild .. ">", 0.6, 1, 0.6) end
    local score = ScoreText(e.key)
    if score then GameTooltip:AddLine(score, 0.9, 0.8, 0.5) end
    if clickable then GameTooltip:AddLine(L.CLICK_TARGET, 0.6, 0.6, 0.6) end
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
    -- Sin botón seguro encima (enemigo llegado en combate): solo el tooltip.
    row:SetScript("OnEnter", function(self) ShowEntryTooltip(self, self.key, false) end)
    row:SetScript("OnLeave", RowLeave)
    frame.rows[i] = row
    return row
end

-- "/targetexact Nombre-Apellido"; si no sirve, prueba solo con el nombre
-- (la segunda línea no hace nada si ya tienes un objetivo hostil).
local function MacroFor(key)
    local short = Logic.Short(key)
    if short == key then return "/targetexact " .. key end
    return "/targetexact " .. key .. "\n/targetexact [noexists][noharm] " .. short
end
ns.MacroFor = MacroFor

local function ClickButton(i)
    local b = clicks.buttons[i]
    if b then return b end
    b = CreateFrame("Button", nil, clicks, "SecureActionButtonTemplate")
    b:SetHeight(ROW_H)
    b:SetPoint("TOPLEFT", 8, -TOP - (i - 1) * ROW_H)
    b:SetPoint("TOPRIGHT", -8, -TOP - (i - 1) * ROW_H)
    -- Pulsar y soltar: el botón seguro actúa en uno de los dos según
    -- ActionButtonUseKeyDown ("lanzar al pulsar").
    b:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    b:SetAttribute("type", "macro")
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    b:SetScript("OnEnter", function(self) ShowEntryTooltip(self, self.key, true) end)
    b:SetScript("OnLeave", RowLeave)
    b:Hide()
    clicks.buttons[i] = b
    return b
end

-- Prepara los botones seguros para las filas dibujadas. Solo fuera de combate;
-- en combate se deja para PLAYER_REGEN_ENABLED.
local function SyncClicks(keys, n)
    if not clicks or InCombat() then return end
    local shown = frame:IsShown()
    clicks:SetShown(shown)
    if not shown then n = 0 end
    wipe(bound)
    for i = 1, ROWS_MAX do
        local key = i <= n and keys[i] or nil
        local b = clicks.buttons[i]
        if key then
            b = b or ClickButton(i)
            if b.key ~= key then
                b:SetAttribute("macrotext", MacroFor(key))
                b.key = key
            end
            b:Show()
            bound[i] = key
        elseif b then
            b:Hide()
            b.key = nil
        end
    end
end

-- Sin enemigos la ventana se queda en una línea casi transparente, sin la
-- marca (que nunca se ve sola); al pasar el ratón se ve un poco más.
local function ApplyLook(f)
    if f.compact then
        local hover = f.hover
        f:SetBackdropColor(0, 0, 0, hover and 0.55 or 0.15)
        f:SetBackdropBorderColor(0.6, 0.6, 0.6, hover and 0.6 or 0.1)
        f.title:SetAlpha(hover and 1 or 0.55)
        f.close:SetAlpha(hover and 1 or 0.35)
    else
        f:SetBackdropColor(0, 0, 0, 0.8)
        f:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)
        f.title:SetAlpha(1)
        f.close:SetAlpha(1)
    end
end

local function SetCompact(f, compact)
    if f.compact == compact then return end
    f.compact = compact
    f.credit:SetShown(not compact)
    f.logo:SetShown(not compact)
    if not compact and GameTooltip:IsOwned(f) then GameTooltip:Hide() end -- decía "no hay nadie"
    ApplyLook(f)
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local now = GetTime()
    local list = Logic.Sorted(near)
    local keys = {}
    if InCombat() and #bound > 0 then
        local seen = {}
        for i, key in ipairs(bound) do
            keys[i] = key
            seen[key] = true
        end
        for _, e in ipairs(list) do
            if not seen[e.key] then keys[#keys + 1] = e.key end
        end
    else
        for i, e in ipairs(list) do keys[i] = e.key end
    end
    local n = math.min(#keys, ROWS_MAX)
    frame.title:SetText(ADDON .. " (" .. #list .. ")")
    for i = 1, n do
        local row = frame.rows[i] or CreateRow(i)
        local key = keys[i]
        local e = near.list[key]
        row.key = key
        if e then
            row.name:SetText(ns.Describe(e, false) .. " " .. (e.level or "??"))
            row.age:SetText(Logic.Age(e, now) or L.NOW)
        else -- se fue durante el combate: sigue en su sitio, en gris
            row.name:SetText("|cff808080" .. Logic.Short(key) .. "|r")
            row.age:SetText("-")
        end
        row:Show()
    end
    for i = n + 1, #frame.rows do
        frame.rows[i].key = nil
        frame.rows[i]:Hide()
    end
    SetCompact(frame, n == 0)
    frame:SetHeight(n == 0 and COMPACT_H or (TOP + n * ROW_H + BOTTOM))
    SyncClicks(keys, n)
end
ns.Refresh = Refresh

-- Cerrar. En combate, si hay botones seguros a la vista, se cierra al salir
-- (en combate no se pueden esconder y quedarían invisibles pero activos).
local function Close()
    if InCombat() and #bound > 0 then
        pendingClose = true
        Print(L.CLOSE_AFTER_COMBAT)
        return
    end
    frame:Hide()
end

local function CreateMainFrame()
    clicks = CreateFrame("Frame", nil, UIParent)
    clicks.buttons = {}
    clicks:SetSize(210, TOP + ROWS_MAX * ROW_H)
    clicks:SetFrameStrata("MEDIUM")
    clicks:SetClampedToScreen(true)
    clicks:SetMovable(true)
    clicks:Hide()

    local name = ADDON .. "Frame"
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame = f
    f:SetSize(210, TOP + ROW_H + BOTTOM)
    f:SetFrameStrata("MEDIUM")
    clicks:SetFrameLevel(f:GetFrameLevel() + 10) -- los botones, encima de las filas
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    -- Se arrastra la capa de botones (la ventana va anclada a ella); en combate no se puede.
    f:SetScript("OnDragStart", function()
        if not InCombat() then clicks:StartMoving() end
    end)
    -- Anclada por la esquina de arriba a la izquierda: al llegar o irse
    -- enemigos crece o encoge hacia abajo y el título no se mueve.
    local function AnchorTopLeft()
        local left, top = clicks:GetLeft(), clicks:GetTop()
        if not left or not top then return end
        clicks:ClearAllPoints()
        clicks:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        db.pos = { "TOPLEFT", "BOTTOMLEFT", left, top }
    end
    f:SetScript("OnDragStop", function()
        if InCombat() then return end
        clicks:StopMovingOrSizing()
        AnchorTopLeft()
    end)
    if db.pos then
        clicks:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
        if db.pos[1] ~= "TOPLEFT" then AnchorTopLeft() end -- posición guardada por la 0.1.0
    else
        clicks:SetPoint("TOPLEFT", UIParent, "LEFT", 20, 150)
    end
    f:SetPoint("TOPLEFT", clicks, "TOPLEFT")
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(Brand.MEDIA .. "Icon")
    icon:SetSize(14, 14)
    icon:SetPoint("TOPLEFT", 6, -5)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
    f.title:SetText(ADDON)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetSize(20, 20)
    f.close:SetPoint("TOPRIGHT", 1, 1)
    f.close:SetScript("OnClick", Close)

    f.rows = {}
    f.logo = Brand.AddLogo(f)
    f.credit = Brand.AddCredit(f)
    f.compact = false
    ApplyLook(f)

    -- Al pasar el ratón por la ventana vacía: algo más visible y un tooltip
    -- que dice que no hay nadie (con la marca, dentro del tooltip).
    local function Enter()
        if f.hover then return end
        f.hover = true
        if not f.compact then return end
        ApplyLook(f)
        GameTooltip:SetOwner(f, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:AddLine(L.EMPTY, 1, 1, 1)
        Brand.TooltipLine(GameTooltip)
        GameTooltip:Show()
    end
    local function Leave()
        if f:IsMouseOver() then return end -- pasó al botón de cerrar, sigue dentro
        f.hover = false
        if f.compact then
            ApplyLook(f)
            GameTooltip:Hide()
        end
    end
    f:SetScript("OnEnter", Enter)
    f:SetScript("OnLeave", Leave)
    f.close:HookScript("OnEnter", Enter)
    f.close:HookScript("OnLeave", Leave)

    f:SetScript("OnShow", Refresh)
    f:SetScript("OnHide", function()
        f.hover = false
        pendingClose = false
        if GameTooltip:IsOwned(f) then GameTooltip:Hide() end
        if not hidingByUs and near.count > 0 then keptClosed = true end
        autoOpened = false
        SyncClicks(nil, 0)
    end)
    f:Hide()
    return f
end

local function Toggle()
    frame = frame or CreateMainFrame()
    if frame:IsShown() then
        Close()
    else
        keptClosed = false
        pendingClose = false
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
        -- En combate con botones a la vista se espera a salir (ver Close).
        if frame and frame:IsShown() and autoOpened and not (InCombat() and #bound > 0) then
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

-- Al salir de combate: lo que se dejó pendiente.
local function AfterCombat()
    if not frame then return end
    if pendingClose then
        frame:Hide()
    else
        ns.ListChanged(false)
    end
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
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        AfterCombat()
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
