# Tutorial (nivel 0)

Tablero fijo que se puede resolver sin adivinar. Sale solo la primera vez que se abre el juego en cada dispositivo o navegador (aunque ya haya un nivel guardado), y después con el botón "Ver tutorial". El código está en `lib/tutorial.dart` (pasos) y en `kTutorialBoard` de `lib/game_logic.dart` (tablero).

## Tablero

F = frijol (1), E = elote (2), A = aguacate (3), 🌶 = chile. Cada pista dice suma / chiles.

```
        c1   c2   c3   c4   c5   │ pista
fila 1   F    F    F    F    F   │ 5 / 0
fila 2   F    E    F    F    F   │ 6 / 0
fila 3   🌶   F    A    F    🌶  │ 5 / 2
fila 4   F    F    F    F    E   │ 6 / 0
fila 5   F    F    F    F    F   │ 5 / 0
─────────────────────────────────┘
pista   4/1  6/0  7/0  5/0  5/1
```

## Reglas del nivel 0

- En los pasos de mensaje (con "Siguiente"), la tarjeta va encima del tablero, arriba, al centro o abajo según lo que explica, y todo lo demás se oscurece y no se puede tocar. En los pasos en que hay que tocar ollas, la tarjeta flota justo arriba del tablero.
- Al cambiar de paso, la tarjeta tiembla girando de un lado a otro (como un teléfono que vibra), salvo con "reducir movimiento".
- Solo se pueden tocar (o anotar) las ollas que pide cada paso; las demás se ven atenuadas. La olla o la pista de la que se habla lleva un aro dorado.
- En el paso 12 el jugador busca solo. Si toca un chile, el chile se muestra con la sacudida y el destello, sale "¡Intenta en otro lado!" y se sigue jugando.
- El sazón del tutorial no cuenta para el total. Al terminar (o con "Saltar tutorial") se va al nivel que se tenía, o al 1 la primera vez.

## Pasos

| # | Tema | Qué hace el jugador |
|---|---|---|
| 1 | Bienvenida y meta (los frijoles no hace falta destaparlos) | Siguiente |
| 2 | Valores y sazón que se multiplica | Siguiente |
| 3 | Cómo leer una pista (fila 1, chile con la señal de prohibido) | Siguiente |
| 4 | Fila sin chiles = segura | Destapar una olla de la fila 1 |
| 5 | Suma 5 en 5 ollas = puros frijoles | Siguiente |
| 6 | Columna 3: sin chiles y suma 7 = hay premio | Destapar la columna 3 (aguacate y columna completa) |
| 7 | Deducir los 2 chiles de la fila 3 | Siguiente |
| 8 | Notas: mantener presionado y elegir chile | Anotar chile en las ollas 3-1 y 3-5 |
| 9 | Las demás de la fila 3 son seguras | Destapar 3-2 y 3-4 (fila completa) |
| 10 | Cruzar pistas: fila 2 y columna 2 | Destapar 2-2 (elote) |
| 11 | Retirarse con el sazón y qué pasa con un chile | Siguiente |
| 12 | El último elote, sin ayuda | Encontrar el elote 4-5 |
| 13 | Cierre | Empezar nivel 1 |
