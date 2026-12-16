-- Tests de la detección, los avisos, la ventana automática y las victorias y
-- derrotas. El addon ya está cargado y vigilando (zona "none").
local T = {}

local function Frame() return _G[ADDON_NAME .. "Frame"] end

-- Cada test empieza sin enemigos, sin avisos recientes y con la ventana cerrada.
local function Reset(ns, WOW)
    WOW.combat = false
    WOW.instance, WOW.taxi, WOW.feign, WOW.recap = "none", nil, nil, nil
    WOW.fire("PLAYER_ENTERING_WORLD", false, false)
    for unit in pairs(WOW.units) do WOW.fire("NAME_PLATE_UNIT_REMOVED", unit) end
    WOW.units = {}
    ns.Logic.Clear(ns.near)
    ns.near.alerted, ns.near.alertedCount = {}, 0
    ns.ListChanged(false)
    if Frame() and Frame():IsShown() then Frame():Hide() end
    WOW.advance(3600)
    WOW.sounds = {}
    ns.db.sound, ns.db.auto, ns.db.bg = true, true, false
end

local function Enemy(fields)
    local u = { name = "Rinku", surname = "Sombra", enemy = true, class = "ROGUE", level = 30, guild = "Los Malos",
        guid = "Player-1-AAA" }
    for k, v in pairs(fields or {}) do u[k] = v end
    return u
end

local function Banner()
    local found
    for _, child in ipairs(UIParent.children) do
        if child.text and child.fade then found = child end
    end
    return found
end

T["una placa enemiga entra en la lista, avisa y abre la ventana"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local e = ns.near.list["Rinku-Sombra"]
    assert(e and e.onPlate and e.level == 30 and e.class == "ROGUE" and e.guild == "Los Malos", "datos del enemigo")
    assert(WOW.sounds[1] == SOUNDKIT.MAP_PING, "sonido de enemigo cerca")
    local banner = Banner()
    assert(banner and banner:IsShown() and banner.text:GetText():find("Rinku", 1, true), "aviso en pantalla")
    assert(Frame() and Frame():IsShown(), "la ventana se abre sola")
    local row = Frame().rows[1]
    assert(row and row:IsShown() and row.name:GetText():find("Rinku", 1, true), "fila del enemigo")
    assert(row.age:GetText() == ns.L.NOW)
end

T["aliados, bichos y placas ya vistas no avisan"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy({ enemy = false })
    WOW.units.nameplate2 = Enemy({ player = false, name = "Kobold" })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assert(ns.near.count == 0 and #WOW.sounds == 0, "nada que avisar")
    assert(not (Frame() and Frame():IsShown()), "la ventana no se abre")
end

T["un nombre secreto se lee al salir de combate"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy({ name = WOW.secret("Rinku") })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(ns.near.count == 0, "un secreto no se usa")
    WOW.units.nameplate1.name = "Rinku"
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(ns.near.list["Rinku-Sombra"], "leído al salir de combate")
end

T["sale de la lista al minuto, la ventana se cierra sola y no repite aviso en 5 min"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.advance(30)
    assert(ns.near.count == 1 and Frame().rows[1].age:GetText() == "30s", "sigue con el tiempo desde que se fue")
    WOW.advance(35)
    assert(ns.near.count == 0, "fuera de la lista")
    assert(not Frame():IsShown(), "la ventana abierta por un enemigo se cierra sola")
    assert(#WOW.timers == 0, "sin enemigos no queda ningún temporizador")
    WOW.sounds = {}
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(ns.near.count == 1 and #WOW.sounds == 0, "vuelve a la lista sin repetir el aviso")
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.advance(ns.Logic.REALERT)
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(#WOW.sounds == 1, "pasados 5 minutos sí avisa")
end

T["si el jugador cierra la ventana no se reabre hasta que se vayan todos"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    Frame():Hide()
    WOW.units.nameplate2 = Enemy({ name = "Otro", guid = "Player-1-BBB" })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assert(not Frame():IsShown(), "cerrada a mano, se respeta")
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
    WOW.advance(70)
    assert(ns.near.count == 0)
    WOW.units.nameplate3 = Enemy({ name = "Nuevo", guid = "Player-1-CCC" })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
    assert(Frame():IsShown(), "con la lista vacía otra vez, el siguiente enemigo la abre")
end

T["con /foe auto apagado la ventana no se abre sola"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.slash("/foe", "auto")
    assert(ns.db.auto == false and WOW.lastPrint():find(ns.L.AUTO_OFF, 1, true))
    WOW.units.target = Enemy()
    WOW.fire("PLAYER_TARGET_CHANGED")
    assert(ns.near.count == 1 and not (Frame() and Frame():IsShown()))
end

T["sigilo: aviso fuerte aunque la placa ya se haya ido, una sola vez"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.sounds = {}
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.units.nameplate1 = nil
    WOW.advance(1)
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast-1", 1784)
    assert(WOW.sounds[1] == SOUNDKIT.RAID_WARNING, "sonido de sigilo")
    local expected = string.format(ns.L.ALERT_STEALTH, "Rinku"):gsub("[%(%)%.%%%+%-%*%?%[%^%$]", "%%%0")
    local shown = Banner().text:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    assert(shown:find(expected), shown)
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "target", "cast-1", 1784)
    assert(#WOW.sounds == 1, "el mismo hechizo por otro token no repite")
    WOW.advance(5)
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "cast-2", 1784)
    assert(#WOW.sounds == 1, "pasado el margen de la placa ida no se adivina quién es")
end

T["sigilo: hechizos normales, secretos o de bichos no avisan"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.units.nameplate2 = Enemy({ player = false, name = "Kobold" })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.sounds = {}
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "c", 133)
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "c", WOW.secret(1784))
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "c", 1784)
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate2", "c", 1784)
    assert(#WOW.sounds == 0, "ningún aviso")
    -- Un número de hechizo distinto con el nombre de Sigilo sí avisa.
    WOW.spellNames[99999] = "Stealth"
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "c", 99999)
    WOW.spellNames[99999] = nil
    assert(WOW.sounds[1] == SOUNDKIT.RAID_WARNING, "reconocido por el nombre")
end

T["en vuelo y con el sonido apagado no molesta"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.slash("/foe", "sound")
    assert(ns.db.sound == false)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(#WOW.sounds == 0 and Banner():IsShown(), "aviso sin sonido")
    Reset(ns, WOW)
    WOW.taxi = true
    WOW.units.nameplate1 = Enemy()
    local before = Banner().text:GetText()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(#WOW.sounds == 0 and ns.near.count == 1, "en vuelo: en la lista, sin aviso")
    assert(Banner().text:GetText() == before, "en vuelo el aviso no cambia")
end

T["mazmorras y campos de batalla: no vigila salvo /foe bg en campos"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.instance = "party"
    WOW.fire("PLAYER_ENTERING_WORLD", false, false)
    assert(ns.near.count == 0 and not ns.Detect.IsActive(), "en mazmorra apagado y la lista vacía")
    WOW.units.nameplate2 = Enemy({ name = "Otro" })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assert(ns.near.count == 0, "sin eventos de detección")
    WOW.instance = "pvp"
    WOW.fire("ZONE_CHANGED_NEW_AREA")
    assert(not ns.Detect.IsActive(), "en campo de batalla apagado por defecto")
    WOW.slash("/foe", "bg")
    assert(ns.Detect.IsActive() and ns.near.count == 2, "con /foe bg vigila y lee las placas que ya había")
    WOW.slash("/foe", "bg")
    assert(not ns.Detect.IsActive())
end

T["victoria por golpe de gracia propio y se ve en el tooltip"] = function(ns, WOW)
    Reset(ns, WOW)
    ns.db.score = {}
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.fire("PARTY_KILL", "Player-1-OTHER", "Player-1-AAA")
    assert(not ns.db.score["Rinku-Sombra"], "el golpe de otro no cuenta")
    WOW.fire("PARTY_KILL", WOW.secret("Player-1-ME"), "Player-1-AAA")
    assert(not ns.db.score["Rinku-Sombra"], "un atacante secreto no cuenta")
    WOW.fire("PARTY_KILL", "Player-1-ME", "Player-1-AAA")
    local s = ns.db.score["Rinku-Sombra"]
    assert(s and s[1] == 1 and s[2] == 0, "una victoria")

    local lines = {}
    GameTooltip.GetUnit = function() return "Rinku", "nameplate1" end
    GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
    WOW.tooltipHooks[Enum.TooltipDataType.Unit](GameTooltip)
    GameTooltip.GetUnit, GameTooltip.AddLine = nil, nil
    assert(lines[1] == string.format(ns.L.SCORE, 1, 0), tostring(lines[1]))
end

T["derrota por el resumen de muerte, sin contar bichos ni resúmenes viejos"] = function(ns, WOW)
    Reset(ns, WOW)
    ns.db.score = {}
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.recap = { id = 7, events = { { sourceGUID = "Player-1-AAA", sourceName = "Rinku Sombra", timestamp = WOW.now } } }
    WOW.fire("PLAYER_DEAD")
    WOW.advance(1)
    local s = ns.db.score["Rinku-Sombra"]
    assert(s and s[2] == 1, "una derrota")

    -- El mismo resumen otra vez (muerte nueva aún sin resumen): se espera y no se cuenta doble.
    WOW.fire("PLAYER_DEAD")
    WOW.advance(3)
    assert(s[2] == 1, "un resumen viejo no cuenta")

    -- Matado por un bicho.
    WOW.recap = { id = 8, events = { { sourceGUID = "Creature-0-1-2", sourceName = "Kobold", timestamp = WOW.now } } }
    WOW.fire("PLAYER_DEAD")
    WOW.advance(1)
    assert(s[2] == 1 and not ns.db.score.Kobold, "los bichos no cuentan")

    -- Fingir muerte no cuenta.
    WOW.recap = { id = 9, events = { { sourceGUID = "Player-1-AAA", timestamp = WOW.now } } }
    WOW.feign = true
    WOW.fire("PLAYER_DEAD")
    WOW.advance(3)
    assert(s[2] == 1, "fingir muerte no cuenta")
end

T["aviso único por personaje si las placas enemigas están apagadas"] = function(ns, WOW)
    Reset(ns, WOW)
    ns.db.hinted = nil
    WOW.cvars.nameplateShowEnemies = "0"
    local count = #WOW.printed
    ns.PlateHint()
    assert(WOW.lastPrint():find(ns.L.HINT_PLATES, 1, true), "explica cómo encenderlas")
    ns.PlateHint()
    assert(#WOW.printed == count + 1, "solo una vez")
    ns.db.hinted = nil
    WOW.cvars.nameplateShowEnemies, WOW.cvars.nameplateShowAll = "1", "0"
    ns.PlateHint()
    assert(WOW.lastPrint():find(ns.L.HINT_PLATES_ALL, 1, true), "pide mostrarlas siempre")
    ns.db.hinted = nil
    WOW.cvars = {}
    count = #WOW.printed
    ns.PlateHint()
    assert(#WOW.printed == count and not ns.db.hinted, "con las placas encendidas no dice nada")
end

T["una placa leída por primera vez en un hechizo también caduca al irse"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy({ name = WOW.secret("Rinku") })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    WOW.units.nameplate1.name = "Rinku"
    WOW.fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "c", 1784)
    assert(ns.near.list["Rinku-Sombra"].onPlate)
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    assert(not ns.near.list["Rinku-Sombra"].onPlate, "al irse la placa empieza a caducar")
end

-- La capa de botones seguros: el marco sin nombre de UIParent que tiene botones.
local function Clicks()
    for _, child in ipairs(UIParent.children) do
        if child.buttons then return child end
    end
end

T["clic en un nombre selecciona a ese jugador (botón seguro con /targetexact)"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local clicks = Clicks()
    assert(clicks and clicks:IsShown(), "capa de clics visible con la ventana")
    local b = clicks.buttons[1]
    assert(b and b.secure and b:IsShown(), "botón seguro sobre la fila")
    assert(b:GetAttribute("type") == "macro")
    assert(b:GetAttribute("macrotext") == "/targetexact Rinku-Sombra\n/targetexact [noexists][noharm] Rinku",
        tostring(b:GetAttribute("macrotext")))
    -- La ventana no contiene botones seguros: se puede cambiar en combate.
    local frame = Frame()
    assert(not WOW.find(frame, function(o) return o.secure end), "la ventana no debe quedar protegida")
    -- Cerrar fuera de combate esconde también los botones.
    frame.close:Click()
    assert(not frame:IsShown() and not clicks:IsShown() and not b:IsShown())
    assert(ns.MacroFor("Solo") == "/targetexact Solo", "sin apellido, una línea")
end

T["en combate: los botones no cambian, las filas no se reordenan y no hay acciones bloqueadas"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.blocked = {}
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local frame, clicks = Frame(), Clicks()
    WOW.combat = true
    WOW.advance(2)
    WOW.units.nameplate2 = Enemy({ name = "Nuevo", surname = "Malo", guid = "Player-1-BBB" })
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
    assert(frame.rows[1].key == "Rinku-Sombra" and frame.rows[2].key == "Nuevo-Malo", "el preparado sigue arriba")
    assert(clicks.buttons[1].key == "Rinku-Sombra", "su botón no cambia")
    assert(not (clicks.buttons[2] and clicks.buttons[2]:IsShown()), "el nuevo, sin clic hasta salir de combate")
    -- Se va el primero en pleno combate: su fila se queda (en gris) sobre su botón.
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.advance(70)
    assert(not ns.near.list["Rinku-Sombra"] and frame.rows[1].key == "Rinku-Sombra", "fila en su sitio")
    assert(frame.rows[1].name:GetText():find("Rinku", 1, true))
    -- La X en combate no esconde (dejaría botones invisibles activos): se cierra al salir.
    frame.close:Click()
    assert(frame:IsShown() and WOW.lastPrint():find(ns.L.CLOSE_AFTER_COMBAT, 1, true))
    assert(#WOW.blocked == 0, "acciones bloqueadas: " .. table.concat(WOW.blocked, ", "))
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(not frame:IsShown() and not clicks:IsShown(), "cerrada al salir de combate")
end

T["abierta en combate: filas sin clic hasta salir, sin errores"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.blocked = {}
    WOW.combat = true
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local frame, clicks = Frame(), Clicks()
    assert(frame:IsShown() and frame.rows[1]:IsShown(), "la lista se abre en combate")
    assert(not clicks:IsShown(), "los botones esperan")
    -- Se queda vacía en combate: sin botones a la vista, se puede cerrar sola ya.
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.advance(70)
    assert(not frame:IsShown(), "sin botones preparados se cierra sola también en combate")
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    assert(#WOW.blocked == 0, "acciones bloqueadas: " .. table.concat(WOW.blocked, ", "))
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(clicks:IsShown() and clicks.buttons[1]:IsShown() and clicks.buttons[1].key == "Rinku-Sombra",
        "al salir de combate la fila ya selecciona")
end

T["la lista abierta sola por un enemigo se cierra al salir de combate si se vació en él"] = function(ns, WOW)
    Reset(ns, WOW)
    WOW.units.nameplate1 = Enemy()
    WOW.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
    local frame = Frame()
    WOW.combat = true
    WOW.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
    WOW.advance(70)
    assert(ns.near.count == 0 and frame:IsShown(), "en combate espera")
    WOW.combat = false
    WOW.fire("PLAYER_REGEN_ENABLED")
    assert(not frame:IsShown(), "al salir se cierra sola")
end

return T
