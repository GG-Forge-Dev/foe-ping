# FoePing

[English](README.md)

Addon para WoW Forever (cliente 1.60, Interface 16001), hecho por [GG Forge](https://gg-forge.com/?ref=foeping). En inglés, español y portugués. Sustituto propio y ligero de Spy.

Te avisa cuando hay jugadores enemigos cerca:

- **Lista corta** de los enemigos cercanos (nombre en el color de su clase, nivel y hace cuánto se vio). Se abre sola con el primer enemigo y se cierra sola cuando ya no queda ninguno. Si la cierras tú, no vuelve a abrirse hasta que se hayan ido todos. Abierta a mano y sin nadie cerca, se queda en una sola línea casi transparente que se ve más al pasar el ratón. **Clic en un nombre para seleccionarlo.** Pasa el ratón por una fila para ver clase, hermandad y tus victorias y derrotas contra él. Escape no la cierra: se cierra con su X o con `/foe` (en combate, al salir de él).
- **Aviso discreto**: una línea arriba que se desvanece en 4 s y un sonido corto del juego (como mucho uno cada 3 s). No avisa dos veces del mismo jugador en 5 minutos, ni mientras vuelas.
- **Alerta de sigilo**: si un enemigo cercano usa Sigilo, Esfumarse, Acechar o Fusión con las sombras, aviso en rojo y sonido de alerta, aunque su placa ya haya desaparecido.
- **Victorias y derrotas** por jugador: tu golpe de gracia (o el de tu mascota) cuenta como victoria; la derrota sale del resumen de muerte. Se ven en el tooltip del jugador, solo si hay alguna.

Cómo ve a los enemigos: placas de nombre enemigas, tu objetivo, tu foco y el ratón. El registro de combate está cerrado a los addons en Forever, así que **enciende las placas de enemigos y "Mostrar siempre las placas"**; si no, FoePing te lo recuerda una vez.

Dónde vigila: en el mundo abierto. No en mazmorras ni bandas (en Forever solo entra tu grupo) ni en santuarios. En campos de batalla y arenas está apagado por defecto (todos son enemigos y el juego ya los enseña), pero `/foe bg` lo enciende allí.

## Comandos
- `/foe` (o `/foeping`) o el icono del minimapa: abre o cierra la lista.
- `/foe sound`: sonido sí o no.
- `/foe auto`: que la lista se abra sola, o no.
- `/foe bg`: vigilar también en campos de batalla y arenas.
- `/foe minimap`: muestra u oculta el icono del minimapa.
- `/foe mem`: memoria de FoePing (y de Spy si está cargado).

## Ligero
Nada se ejecuta en cada fotograma ni hay barridos periódicos: cada unidad se lee una vez cuando aparece. El único temporizador (cada 5 s, para quitar de la lista a quien se fue) solo existe mientras hay enemigos en la lista. Donde no vigila, no escucha ningún evento de detección. Datos guardados: solo victorias y derrotas, como mucho 300 jugadores, y se olvidan a los 90 días sin cruzarte con ellos.

## Desarrollo
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Se publica subiendo un tag `vX.Y.Z` (ver `docs/publicar.md`).
