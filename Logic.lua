-- FoePing - by GG Forge
-- Lógica sin marcos ni eventos: la lista de enemigos cercanos, cuándo avisar,
-- victorias y derrotas guardadas, y en qué zonas se vigila. Se prueba sola en
-- tests/logic_test.lua.
local _, ns = ...

local Logic = {}
ns.Logic = Logic

Logic.NEAR_TIMEOUT = 60      -- segundos sin verlo para salir de la lista
Logic.NEAR_MAX = 30          -- tope de la lista de cercanos
Logic.REALERT = 300          -- segundos antes de volver a avisar del mismo jugador
Logic.ALERTED_MAX = 200      -- tope de la memoria de avisos
Logic.SCORE_MAX = 300        -- tope de jugadores con victorias o derrotas guardadas
Logic.SCORE_DAYS = 90        -- días sin cruzarse con él antes de olvidarlo

------------------------------------------------------------------------
-- Valores secretos: en combate y en algunas instancias el cliente da valores
-- que un addon no puede comparar ni usar como clave. Esos datos se ignoran.
------------------------------------------------------------------------

function ns.Secret(v)
    local check = _G.issecretvalue
    return check ~= nil and v ~= nil and check(v) == true
end

-- El valor, o nil si el cliente lo guarda en secreto.
function ns.Read(v)
    if ns.Secret(v) then return nil end
    return v
end

function ns.SecretTable(t)
    local check = _G.issecrettable
    return check ~= nil and check(t) == true
end

------------------------------------------------------------------------
-- Nombres. En Forever los jugadores tienen apellido: UnitName devuelve
-- nombre y apellido como en Classic nombre y reino. La clave es "Nombre-Apellido".
------------------------------------------------------------------------

function Logic.Key(name, surname)
    if type(name) ~= "string" or name == "" then return nil end
    if type(surname) == "string" and surname ~= "" then
        return name .. "-" .. (surname:gsub("%s", ""))
    end
    return name
end

-- "Nombre Apellido" (como lo escribe el resumen de muerte) a clave.
function Logic.KeyFromText(text)
    if type(text) ~= "string" or text == "" then return nil end
    local first, rest = text:match("^(%S+)%s+(.+)$")
    if first then return Logic.Key(first, rest) end
    return text
end

-- Solo el nombre, para la lista y el aviso.
function Logic.Short(key)
    return (key:match("^[^%-]+")) or key
end

------------------------------------------------------------------------
-- Lista de cercanos: { list = { [clave] = entrada }, count, alerted }.
-- Una entrada: key, level, class, guild, first, last, onPlate.
------------------------------------------------------------------------

function Logic.NewNear()
    return { list = {}, count = 0, alerted = {}, alertedCount = 0 }
end

local function DropOldest(near)
    local oldest
    for _, e in pairs(near.list) do
        if not oldest or (oldest.onPlate and not e.onPlate)
            or (oldest.onPlate == e.onPlate and e.last < oldest.last) then
            oldest = e
        end
    end
    if oldest then
        near.list[oldest.key] = nil
        near.count = near.count - 1
    end
end

-- Apunta que hemos visto a un enemigo. Devuelve si es nuevo en la lista y su entrada.
function Logic.See(near, key, info, now)
    local e = near.list[key]
    local isNew = false
    if not e then
        if near.count >= Logic.NEAR_MAX then DropOldest(near) end
        e = { key = key, first = now, onPlate = false }
        near.list[key] = e
        near.count = near.count + 1
        isNew = true
    end
    e.last = now
    if info then
        e.level = info.level or e.level
        e.class = info.class or e.class
        e.guild = info.guild or e.guild
    end
    return isNew, e
end

-- Su placa ha desaparecido: empieza a contar el tiempo para salir de la lista.
function Logic.PlateGone(near, key, now)
    local e = near.list[key]
    if e then
        e.onPlate = false
        e.last = now
    end
end

-- true si toca avisar de este jugador (no se avisó de él hace poco).
function Logic.ShouldAlert(near, key, now)
    local t = near.alerted[key]
    if t and now - t < Logic.REALERT then return false end
    if not t then
        if near.alertedCount >= Logic.ALERTED_MAX then
            near.alerted, near.alertedCount = {}, 0
        end
        near.alertedCount = near.alertedCount + 1
    end
    near.alerted[key] = now
    return true
end

-- Quita a los que llevan un rato sin verse. Devuelve true si la lista cambió.
function Logic.Prune(near, now)
    local changed = false
    for key, e in pairs(near.list) do
        if not e.onPlate and now - e.last > Logic.NEAR_TIMEOUT then
            near.list[key] = nil
            near.count = near.count - 1
            changed = true
        end
    end
    for key, t in pairs(near.alerted) do
        if now - t >= Logic.REALERT then
            near.alerted[key] = nil
            near.alertedCount = near.alertedCount - 1
        end
    end
    return changed
end

function Logic.Clear(near)
    near.list, near.count = {}, 0
end

-- Para la ventana: primero los que tienen placa, luego el visto más reciente.
function Logic.Sorted(near)
    local out = {}
    for _, e in pairs(near.list) do out[#out + 1] = e end
    table.sort(out, function(a, b)
        if a.onPlate ~= b.onPlate then return a.onPlate end
        if a.last ~= b.last then return a.last > b.last end
        return a.key < b.key
    end)
    return out
end

-- Tiempo desde que se vio: nil = ahora mismo (o con placa), si no "12s" / "3m".
function Logic.Age(e, now)
    if e.onPlate then return nil end
    local s = math.floor(now - e.last)
    if s < 5 then return nil end
    if s < 60 then return s .. "s" end
    return math.floor(s / 60) .. "m"
end

------------------------------------------------------------------------
-- Victorias y derrotas: score[clave] = { victorias, derrotas, fecha }.
------------------------------------------------------------------------

function Logic.AddResult(score, key, won, now)
    local s = score[key]
    if not s then
        s = { 0, 0, now }
        score[key] = s
    end
    if won then s[1] = s[1] + 1 else s[2] = s[2] + 1 end
    s[3] = now
    return s
end

-- Descarta lo que no tenga forma de dato, lo caducado y lo que pase del tope.
function Logic.PruneScore(score, now)
    local limit = now - Logic.SCORE_DAYS * 86400
    local keep = {}
    for key, s in pairs(score) do
        if type(key) ~= "string" or type(s) ~= "table" or type(s[1]) ~= "number"
            or type(s[2]) ~= "number" or type(s[3]) ~= "number" or s[3] < limit then
            score[key] = nil
        else
            keep[#keep + 1] = key
        end
    end
    if #keep > Logic.SCORE_MAX then
        table.sort(keep, function(a, b) return score[a][3] > score[b][3] end)
        for i = Logic.SCORE_MAX + 1, #keep do score[keep[i]] = nil end
    end
end

------------------------------------------------------------------------
-- Dónde se vigila.
-- - Mazmorras y bandas: en Forever solo entra tu grupo; no hay enemigos que ver.
-- - Campos de batalla y arenas: todos son enemigos, el juego ya los enseña y
--   guarda en secreto nombres y clases; avisar de cada uno sería ruido. Se
--   puede encender con /foeping bg (sirve para los avisos de sigilo).
-- - Santuarios: no se puede luchar.
------------------------------------------------------------------------

function Logic.ActiveIn(instanceType, pvpType, bgOn)
    if instanceType == "pvp" or instanceType == "arena" then return bgOn == true end
    if instanceType and instanceType ~= "none" then return false end
    if pvpType == "sanctuary" then return false end
    return true
end

------------------------------------------------------------------------
-- Sigilo: Sigilo (rangos), Esfumarse, Acechar (rangos) y Fusión con las sombras.
------------------------------------------------------------------------

Logic.STEALTH_IDS = {
    [1784] = true, [1785] = true, [1786] = true, [1787] = true, -- Sigilo
    [1856] = true, [1857] = true,                               -- Esfumarse
    [5215] = true, [6783] = true, [9913] = true,                -- Acechar
    [20580] = true,                                             -- Fusión con las sombras
}
