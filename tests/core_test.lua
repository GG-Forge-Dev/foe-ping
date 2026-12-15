-- Tests del addon. Cada función recibe ns (la tabla común del addon) y WOW
-- (las ayudas de wow_mock.lua). Un error o un assert que falla = test en rojo.
local T = {}

T["el comando abre y cierra la ventana"] = function(ns, WOW)
    local frame = _G[ADDON_NAME .. "Frame"]
    assert(frame == nil, "la ventana no debe existir antes de abrirla")
    WOW.slash("/foeping")
    frame = _G[ADDON_NAME .. "Frame"]
    assert(frame and frame:IsShown(), "la ventana debería estar abierta")
    assert(frame.empty:IsShown() and frame.empty:GetText() == ns.L.EMPTY, "sin enemigos dice que no hay nadie")
    WOW.slash("/foeping")
    assert(not frame:IsShown(), "la ventana debería estar cerrada")
end

T["la ventana se cierra con Escape"] = function()
    local found = false
    for _, name in ipairs(UISpecialFrames) do
        if name == ADDON_NAME .. "Frame" then found = true end
    end
    assert(found, "falta en UISpecialFrames")
end

T["la marca enseña la web de GG Forge para copiar"] = function(ns, WOW)
    WOW.slash("/foeping")
    local frame = _G[ADDON_NAME .. "Frame"]
    local credit = WOW.find(frame, function(o)
        return o.kind == "Button" and WOW.find(o, function(c) return c.text == ns.L.DEVELOPED end)
    end)
    assert(credit, "falta el crédito 'Desarrollado por GG Forge'")
    credit:Click()
    local box = WOW.find(frame, function(o) return o.kind == "EditBox" end)
    assert(box and box:IsShown(), "la caja con la web debería verse")
    local url = box:GetText()
    assert(url:match("^https://gg%-forge%.com/") and url:match("%?ref=" .. ADDON_NAME:lower() .. "$"), url)
    -- Lo que escriba el jugador no cambia la web.
    box:SetText("otra cosa")
    box:Fire("OnTextChanged", true)
    assert(box:GetText() == url, "la web no debe poder cambiarse")
    box:Fire("OnEscapePressed")
    assert(not box:IsShown(), "Escape cierra la caja")
end

T["el logo solo se carga con la ventana abierta"] = function(_, WOW)
    WOW.slash("/foeping")
    local frame = _G[ADDON_NAME .. "Frame"]
    if not frame:IsShown() then WOW.slash("/foeping") end
    local logo = WOW.find(frame, function(o) return o.texture and o.texture:match("\\Logo$") end)
    assert(logo, "el logo debería estar cargado")
    frame:Hide()
    assert(logo.texture == nil, "el logo se descarga al cerrar")
end

T["ayuda en el idioma del cliente"] = function(ns, WOW)
    WOW.slash("/foeping", "help")
    assert(WOW.lastPrint():find(ns.L.HELP, 1, true), WOW.lastPrint())
end

T["/foe mem dice la memoria de FoePing y de Spy si está"] = function(ns, WOW)
    WOW.memory = { [ADDON_NAME] = 40, Spy = 9000 }
    local count = #WOW.printed
    WOW.slash("/foe", "mem")
    assert(#WOW.printed == count + 2, "dos líneas")
    assert(WOW.lastPrint():find("Spy", 1, true) and WOW.lastPrint():find("9000", 1, true), WOW.lastPrint())
    WOW.memory = {}
end

return T
