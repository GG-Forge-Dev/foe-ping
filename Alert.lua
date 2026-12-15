-- FoePing - by GG Forge
-- Aviso discreto: una línea arriba en el centro que se desvanece sola (la
-- animación la mueve el juego, sin código por fotograma) y un sonido corto del
-- propio juego. No se puede pulsar ni tapa nada. Se crea con el primer aviso.
local _, ns = ...
local L = ns.L
local Logic = ns.Logic

local SHOW = 3          -- segundos visible antes de desvanecerse
local NEAR_SOUND_GAP = 3 -- como mucho un sonido de "enemigo cerca" cada 3 s

local banner
local lastKind, lastAt, extra = nil, 0, 0
local lastSound = -100

local function CreateBanner()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(420, 24)
    f:SetPoint("TOP", UIParent, "TOP", 0, -200) -- bajo los mensajes de error del juego
    f:SetFrameStrata("HIGH")
    f:EnableMouse(false)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.text:SetPoint("CENTER")
    local fade = f:CreateAnimationGroup()
    local alpha = fade:CreateAnimation("Alpha")
    alpha:SetFromAlpha(1)
    alpha:SetToAlpha(0)
    alpha:SetStartDelay(SHOW)
    alpha:SetDuration(1)
    fade:SetScript("OnFinished", function() f:Hide() end)
    f.fade = fade
    f:Hide()
    return f
end

-- Nombre en el color de su clase, con nivel y clase si se conocen.
function ns.Describe(e, withClass)
    local name = Logic.Short(e.key)
    local color = e.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.class]
    if color then
        local hex = color.colorStr or string.format("ff%02x%02x%02x", math.floor(color.r * 255 + 0.5),
            math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5))
        name = "|c" .. hex .. name .. "|r"
    end
    if not withClass then return name end
    local level = e.level and tostring(e.level) or "??"
    local class = e.class and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[e.class]
    return name .. " (" .. level .. (class and (" " .. class) or "") .. ")"
end

local function Play(kit, fallback)
    local id = SOUNDKIT and SOUNDKIT[kit] or fallback
    if id then pcall(PlaySound, id, "SFX") end
end

-- kind: "near" (enemigo nuevo cerca) o "stealth" (ha entrado en sigilo).
function ns.Alert(e, kind)
    local db = ns.db
    if not db then return end
    if UnitOnTaxi and ns.Read(UnitOnTaxi("player")) then return end -- en vuelo no hay nada que hacer
    local now = GetTime()
    banner = banner or CreateBanner()
    local text
    if kind == "stealth" then
        text = string.format(L.ALERT_STEALTH, ns.Describe(e, false))
        banner.text:SetTextColor(1, 0.3, 0.3)
        extra = 0
    elseif lastKind == "near" and banner:IsShown() and now - lastAt < SHOW then
        -- Varios a la vez: una sola línea con el último y cuántos más.
        extra = extra + 1
        text = string.format(L.ALERT_NEAR, ns.Describe(e, true)) .. " +" .. extra
    else
        extra = 0
        text = string.format(L.ALERT_NEAR, ns.Describe(e, true))
        banner.text:SetTextColor(1, 0.82, 0)
    end
    lastKind, lastAt = kind, now
    banner.text:SetText(text)
    banner.fade:Stop()
    banner:SetAlpha(1)
    banner:Show()
    banner.fade:Play()

    if not db.sound then return end
    if kind == "stealth" then
        Play("RAID_WARNING", 8959)
        lastSound = now
    elseif now - lastSound >= NEAR_SOUND_GAP then
        Play("MAP_PING", 3175)
        lastSound = now
    end
end
