-- Tests de Logic.lua: lista de cercanos, avisos, victorias y derrotas, zonas.
local T = {}

T["claves con apellido como en Forever"] = function(ns)
    local Logic = ns.Logic
    assert(Logic.Key("Elarion", "Stormleaff") == "Elarion-Stormleaff")
    assert(Logic.Key("Don", "Rokyal liance") == "Don-Rokyalliance", "sin espacios en el apellido")
    assert(Logic.Key("Solo", "") == "Solo")
    assert(Logic.Key("", "x") == nil and Logic.Key(nil) == nil)
    assert(Logic.KeyFromText("Elarion Stormleaff") == "Elarion-Stormleaff")
    assert(Logic.KeyFromText("Solo") == "Solo")
    assert(Logic.KeyFromText(nil) == nil)
    assert(Logic.Short("Elarion-Stormleaff") == "Elarion")
end

T["la lista tiene tope y saca al más antiguo sin placa"] = function(ns)
    local Logic = ns.Logic
    local near = Logic.NewNear()
    local first = Logic.See(near, "Plate-One", nil, 0)
    assert(first == true, "el primero es nuevo")
    near.list["Plate-One"].onPlate = true
    for i = 2, Logic.NEAR_MAX do Logic.See(near, "P" .. i, nil, i) end
    assert(near.count == Logic.NEAR_MAX)
    Logic.See(near, "Late", nil, 1000)
    assert(near.count == Logic.NEAR_MAX, "no pasa del tope")
    assert(near.list["P2"] == nil, "sale el visto hace más tiempo")
    assert(near.list["Plate-One"], "el que tiene placa se queda aunque sea el más antiguo")
    local again = Logic.See(near, "Late", { level = 40, class = "MAGE" }, 1001)
    assert(again == false and near.list["Late"].level == 40, "volver a verlo actualiza, no es nuevo")
end

T["sale de la lista 60 s después de perderlo de vista"] = function(ns)
    local Logic = ns.Logic
    local near = Logic.NewNear()
    Logic.See(near, "A", nil, 0)
    local _, b = Logic.See(near, "B", nil, 0)
    b.onPlate = true
    assert(not Logic.Prune(near, Logic.NEAR_TIMEOUT), "justo en el límite sigue")
    assert(Logic.Prune(near, Logic.NEAR_TIMEOUT + 1) and near.list.A == nil, "pasado el límite sale")
    assert(near.list.B, "con placa no caduca")
    Logic.PlateGone(near, "B", 100)
    assert(not Logic.Prune(near, 150) and Logic.Prune(near, 161) and near.count == 0)
end

T["no repite el aviso del mismo jugador en 5 minutos y la memoria tiene tope"] = function(ns)
    local Logic = ns.Logic
    local near = Logic.NewNear()
    assert(Logic.ShouldAlert(near, "A", 0))
    assert(not Logic.ShouldAlert(near, "A", Logic.REALERT - 1))
    assert(Logic.ShouldAlert(near, "A", Logic.REALERT + 1))
    for i = 1, Logic.ALERTED_MAX + 10 do Logic.ShouldAlert(near, "X" .. i, 1000) end
    assert(near.alertedCount <= Logic.ALERTED_MAX, "la memoria de avisos no crece sin fin")
    Logic.Prune(near, 1000 + Logic.REALERT)
    assert(near.alertedCount == 0 and next(near.alerted) == nil, "se limpia con el tiempo")
end

T["orden: primero con placa, luego el más reciente"] = function(ns)
    local Logic = ns.Logic
    local near = Logic.NewNear()
    Logic.See(near, "Old", nil, 1)
    Logic.See(near, "New", nil, 5)
    local _, p = Logic.See(near, "Plate", nil, 0)
    p.onPlate = true
    local list = Logic.Sorted(near)
    assert(list[1].key == "Plate" and list[2].key == "New" and list[3].key == "Old")
    assert(Logic.Age(list[1], 100) == nil, "con placa: ahora")
    assert(Logic.Age(list[2], 7) == nil, "hace menos de 5 s: ahora")
    assert(Logic.Age(list[2], 35) == "30s")
    assert(Logic.Age(list[3], 181) == "3m")
end

T["victorias y derrotas con caducidad, tope y datos rotos fuera"] = function(ns)
    local Logic = ns.Logic
    local score = {}
    Logic.AddResult(score, "A", true, 100)
    Logic.AddResult(score, "A", false, 200)
    assert(score.A[1] == 1 and score.A[2] == 1 and score.A[3] == 200)
    score.Old = { 3, 0, 0 }
    score.Broken = "x"
    score[5] = { 1, 1, 200 }
    score.Half = { 1 }
    Logic.PruneScore(score, Logic.SCORE_DAYS * 86400 + 150)
    assert(score.A and not score.Old and not score.Broken and not score[5] and not score.Half)
    for i = 1, Logic.SCORE_MAX + 20 do score["P" .. i] = { 1, 0, 1000 + i } end
    Logic.PruneScore(score, 2000)
    local n = 0
    for _ in pairs(score) do n = n + 1 end
    assert(n == Logic.SCORE_MAX, "tope de jugadores guardados: " .. n)
    assert(score["P" .. (Logic.SCORE_MAX + 20)] and not score.P1, "se quedan los más recientes")
end

T["zonas: mundo sí, mazmorras no, campos de batalla solo si se pide"] = function(ns)
    local Logic = ns.Logic
    assert(Logic.ActiveIn("none", nil, false))
    assert(Logic.ActiveIn("none", "contested", false))
    assert(not Logic.ActiveIn("none", "sanctuary", false))
    assert(not Logic.ActiveIn("party", nil, true))
    assert(not Logic.ActiveIn("raid", nil, true))
    assert(not Logic.ActiveIn("pvp", nil, false) and Logic.ActiveIn("pvp", nil, true))
    assert(not Logic.ActiveIn("arena", nil, false) and Logic.ActiveIn("arena", nil, true))
end

T["valores secretos se tratan como desconocidos"] = function(ns, WOW)
    local s = WOW.secret("x")
    assert(ns.Secret(s) and not ns.Secret("x") and not ns.Secret(nil))
    assert(ns.Read(s) == nil and ns.Read("x") == "x")
end

return T
