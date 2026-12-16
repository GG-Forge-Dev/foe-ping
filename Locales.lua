-- Textos en inglés, español y portugués. El idioma sale del cliente;
-- cualquier otro idioma usa el inglés.
local _, ns = ...

local locale = GetLocale()
-- 1 inglés, 2 español, 3 portugués.
ns.LANG = (locale == "esES" or locale == "esMX") and 2
    or (locale == "ptBR" or locale == "ptPT") and 3
    or 1

local TEXTS = {
    -- Inglés
    {
        DEVELOPED = "Developed by GG Forge",
        COPY = "Ctrl+C to copy, Escape to close",
        HELP = "/foe or /foeping: open or close the list of nearby enemies (click a name to target). /foe sound: sound on or off. /foe auto: open the list by itself when an enemy shows up, or not. /foe bg: also watch in battlegrounds and arenas. /foe minimap: show or hide the minimap icon. /foe mem: memory used.",
        MEMORY = "%s uses %.0f KB of memory.",
        TIP = "Click: open or close the list of nearby enemies.",
        NEARBY = "Enemy players nearby: %d",
        MINIMAP_ON = "Minimap icon shown.",
        MINIMAP_OFF = "Minimap icon hidden. /foe minimap brings it back.",
        EMPTY = "No enemy players nearby.",
        NOW = "now",
        CLICK_TARGET = "Click: target",
        CLOSE_AFTER_COMBAT = "The list closes when combat ends.",
        ALERT_NEAR = "Enemy: %s",
        ALERT_STEALTH = "%s went into stealth!",
        SCORE = "FoePing: %d wins, %d losses",
        SOUND_ON = "Sound on.",
        SOUND_OFF = "Sound off. /foe sound turns it back on.",
        AUTO_ON = "The list opens by itself when an enemy shows up.",
        AUTO_OFF = "The list only opens with /foe or the minimap icon.",
        BG_ON = "Also watching in battlegrounds and arenas.",
        BG_OFF = "Not watching in battlegrounds and arenas (everyone there is an enemy).",
        HINT_PLATES = "Enemy nameplates are off, so FoePing only sees your target and the mouse. Turn them on in Options > Nameplates.",
        HINT_PLATES_ALL = "Turn on \"Always show nameplates\" (Options > Nameplates) so FoePing sees enemies out of combat.",
    },
    -- Español
    {
        DEVELOPED = "Desarrollado por GG Forge",
        COPY = "Ctrl+C para copiar, Escape para cerrar",
        HELP = "/foe o /foeping: abre o cierra la lista de enemigos cercanos (clic en un nombre para seleccionarlo). /foe sound: sonido sí o no. /foe auto: que la lista se abra sola cuando aparece un enemigo, o no. /foe bg: vigilar también en campos de batalla y arenas. /foe minimap: muestra u oculta el icono del minimapa. /foe mem: memoria que usa.",
        MEMORY = "%s usa %.0f KB de memoria.",
        TIP = "Clic: abre o cierra la lista de enemigos cercanos.",
        NEARBY = "Jugadores enemigos cerca: %d",
        MINIMAP_ON = "Icono del minimapa visible.",
        MINIMAP_OFF = "Icono del minimapa oculto. /foe minimap lo vuelve a mostrar.",
        EMPTY = "No hay jugadores enemigos cerca.",
        NOW = "ahora",
        CLICK_TARGET = "Clic: seleccionar",
        CLOSE_AFTER_COMBAT = "La lista se cierra al salir de combate.",
        ALERT_NEAR = "Enemigo: %s",
        ALERT_STEALTH = "¡%s ha entrado en sigilo!",
        SCORE = "FoePing: %d victorias, %d derrotas",
        SOUND_ON = "Sonido activado.",
        SOUND_OFF = "Sonido desactivado. /foe sound lo vuelve a activar.",
        AUTO_ON = "La lista se abre sola cuando aparece un enemigo.",
        AUTO_OFF = "La lista solo se abre con /foe o el icono del minimapa.",
        BG_ON = "También se vigila en campos de batalla y arenas.",
        BG_OFF = "No se vigila en campos de batalla ni arenas (allí todos son enemigos).",
        HINT_PLATES = "Las placas de enemigos están apagadas, así que FoePing solo ve tu objetivo y el ratón. Enciéndelas en Opciones > Placas de nombre.",
        HINT_PLATES_ALL = "Activa \"Mostrar siempre las placas de nombre\" (Opciones > Placas de nombre) para que FoePing vea enemigos fuera de combate.",
    },
    -- Portugués
    {
        DEVELOPED = "Desenvolvido por GG Forge",
        COPY = "Ctrl+C para copiar, Escape para fechar",
        HELP = "/foe ou /foeping: abre ou fecha a lista de inimigos próximos (clique num nome para selecioná-lo). /foe sound: som ligado ou desligado. /foe auto: a lista abre sozinha quando aparece um inimigo, ou não. /foe bg: vigiar também em campos de batalha e arenas. /foe minimap: mostra ou oculta o ícone do minimapa. /foe mem: memória usada.",
        MEMORY = "%s usa %.0f KB de memória.",
        TIP = "Clique: abre ou fecha a lista de inimigos próximos.",
        NEARBY = "Jogadores inimigos por perto: %d",
        MINIMAP_ON = "Ícone do minimapa visível.",
        MINIMAP_OFF = "Ícone do minimapa oculto. /foe minimap o mostra de novo.",
        EMPTY = "Nenhum jogador inimigo por perto.",
        NOW = "agora",
        CLICK_TARGET = "Clique: selecionar",
        CLOSE_AFTER_COMBAT = "A lista fecha quando o combate acabar.",
        ALERT_NEAR = "Inimigo: %s",
        ALERT_STEALTH = "%s entrou em furtividade!",
        SCORE = "FoePing: %d vitórias, %d derrotas",
        SOUND_ON = "Som ligado.",
        SOUND_OFF = "Som desligado. /foe sound o liga de novo.",
        AUTO_ON = "A lista abre sozinha quando aparece um inimigo.",
        AUTO_OFF = "A lista só abre com /foe ou o ícone do minimapa.",
        BG_ON = "Vigiando também em campos de batalha e arenas.",
        BG_OFF = "Sem vigiar em campos de batalha e arenas (lá todos são inimigos).",
        HINT_PLATES = "As placas de inimigos estão desligadas, então o FoePing só vê seu alvo e o mouse. Ligue-as em Opções > Placas de nome.",
        HINT_PLATES_ALL = "Ative \"Sempre mostrar placas de nome\" (Opções > Placas de nome) para o FoePing ver inimigos fora de combate.",
    },
}

ns.L = TEXTS[ns.LANG]
