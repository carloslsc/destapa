# Destapa: cambios para diferenciarlo del original

Dec 11, 2026 · @Carlos

Destapa ya no usa nada de Pokémon, pero estos 6 puntos todavía lo hacen reconocible como Voltorb Flip. Hay que cambiarlos antes de publicarlo en las tiendas. Marca cada punto al terminarlo y elige una de las 4 opciones de su sección.

## Lista de cambios

- [x] 1\. Pistas de filas y columnas: colores y forma propios
- [x] 2\. Sistema de notas: otra forma de marcar casillas
- [x] 3\. Tablero y estética: un tema visual propio
- [ ] 4\. Tablas de dificultad: reemplazarlas por un generador propio
- [ ] 5\. Retirarse y reglas de nivel: una progresión propia (el botón de retirarse ya se quitó)
- [ ] 6\. Giro propio: al menos una mecánica que el original no tiene

## 1. Pistas de filas y columnas

Hoy las pistas usan los mismos colores que el original y en el mismo orden (rojo, verde, naranja, azul, morado). También copian su forma: la suma arriba y, abajo, una franja blanca con la bomba y la cantidad.

| Opción | Qué cambia | Ventaja | Costo |
| --- | --- | --- | --- |
| A. Pista monocromática con puntos de riesgo | Todas las pistas usan el color del tema; las bombas se muestran como puntos que se llenan (0 a 5) | Se ve muy distinto y limpio | Sin colores cuesta más seguir una fila con la vista |
| B. Suma y bombas lado a lado | Una pastilla horizontal: suma a la izquierda, ícono y número de bombas a la derecha | Cambio rápido de hacer | Ocupa más ancho en pantallas chicas |
| C. Color según el peligro | El color depende del riesgo de la línea, no de su posición: verde sin bombas, amarillo 1 o 2, rojo 3 o más | Agrega información útil al jugador | Necesita un ícono de apoyo para personas daltónicas |
| D. Pistas como objetos del tema | La suma y las bombas se dibujan como objetos del tema elegido en el punto 3, por ejemplo una gema con número y una dinamita con número | Le da identidad fuerte al juego | Requiere más arte; depende del punto 3 |

**Decisión: C + D.**
- [x] C hecho: el fondo de la pista depende de las bombas (0 verde, 1 amarillo, 2 naranja, 3 o más rojo), sin la franja blanca. (La insignia ✓ / ! / !! / !!! de apoyo para personas daltónicas se quitó a pedido; el número de chiles ×n sigue a la vista.)
- [x] D hecho con el tema del punto 3: la suma va escrita sobre una olla de barro vista de lado y los chiles se cuentan junto a un chile (×n). Sin el cero a la izquierda del original (7, no 07). El color de peligro se queda en el fondo y los objetos conservan sus colores.

## 2. Sistema de notas

Hoy las notas ponen 4 marcas en las cuatro esquinas de la casilla, en el mismo orden que el original: bomba, 1, 2 y 3. Además se activan con un botón de modo, igual que allá.

| Opción | Qué cambia | Ventaja | Costo |
| --- | --- | --- | --- |
| A. Menú radial al mantener presionado | Mantener presionada una casilla abre un pequeño menú circular con las marcas; tocar normal la voltea | Natural en móvil y elimina el botón de modo | Hay que enseñarlo en un tutorial corto |
| B. Marca cíclica | En modo notas, cada toque cambia la marca: peligro, segura, duda, vacía | Muy simple de usar y de programar | Solo una marca por casilla |
| C. Teñir la casilla | La casilla cambia de color según la marca: rojo peligro, verde segura, azul posible premio | Se lee de un vistazo en todo el tablero | Necesita un ícono de apoyo para personas daltónicas |
| D. Tres categorías en lugar de cuatro | Marcas de peligro, segura y premio, con íconos propios al centro de la casilla | Sistema claramente distinto y más fácil para jugadores nuevos | Los jugadores avanzados pierden precisión al no poder anotar 1, 2 o 3 |

**Decisión: A (hecho).** Se quitaron el botón de modo y la fila de marcas. Un toque voltea la casilla; mantenerla presionada abre un menú circular (`lib/widgets/radial_marks.dart`) con la bomba arriba y el 1, el 2 y el 3 en el sentido del reloj. Se pueden poner varias marcas y tocar fuera cierra el menú. Las marcas dejaron las esquinas: ahora son chips de color en fila, al centro de la casilla. El mensaje inicial y "Cómo se juega" explican el gesto.

## 3. Tablero y estética

Hoy el tablero usa fieltro verde, borde café, un marcador de monedas tipo casino y una casilla en la esquina con el nivel, todo muy parecido al original. Cualquier tema propio sirve; además conviene mover el nivel fuera del tablero y quitar la estética de casino.

| Opción | Qué cambia | Ventaja | Costo |
| --- | --- | --- | --- |
| A. Mina o excavación | Las casillas son rocas; los números son gemas de 3 tamaños y las bombas son dinamita | Tema muy claro: picar piedra y encontrar tesoros encaja con la mecánica | Requiere arte de rocas, gemas y explosiones |
| B. Circuitos o laboratorio | Las casillas son chips; los números son cargas de energía y las bombas son cortocircuitos | Estilo limpio y fácil de dibujar con formas geométricas | Tema más frío; puede sentirse menos amigable |
| C. Espacio | Las casillas son asteroides; los números son cristales y las bombas son minas espaciales | Fondo oscuro atractivo y fácil de animar con partículas | Hay muchos juegos con temática espacial |
| D. Cocina mexicana | Las casillas son tapas de ollas; los números son ingredientes y las bombas son chiles muy picantes | Original, con humor y sello local | Las bromas o el estilo pueden no entenderse igual fuera de México |

**Decisión: D, cocina mexicana (hecho).**
- Casillas: tapas de olla de barro con puntos pintados. Al destaparlas aparece el ingrediente (frijol = 1, elote = 2, aguacate = 3, chile = bomba). La insignia con el valor se quitó a pedido (Dec 12, 2026): el valor se aprende en el tutorial y en "Cómo se juega".
- Tablero: mesa de madera vista desde arriba, con un mantel de rayas tipo sarape encima (tela con textura, dobladillo y flecos), en lugar del fieltro verde con borde café.
- Sin estética de casino: "monedas" ahora es "sazón" y el marcador está en tarjetas claras sobre el tablero, no en una caja café con números dorados.
- El nivel salió de la esquina del tablero; solo se muestra en el marcador.
- Todo el arte está dibujado en código en `lib/widgets/food_painters.dart`, sin imágenes externas. Se eliminó `bomb_painter.dart`.
- Textos con el tema: "¡Enchilado!" al tocar un chile, "Retirarse con el sazón", y lectores de pantalla con "olla tapada", "frijol, vale 1", etc.

## 4. Tablas de dificultad

Hoy la constante LEVELS del código tiene, para cada uno de los 8 niveles, cuántos 2, cuántos 3 y cuántas bombas lleva el tablero, y los valores parecen sacados del juego original. Reemplazarla por un sistema propio elimina la discusión y además diferencia el juego.

| Opción | Qué cambia | Ventaja | Costo |
| --- | --- | --- | --- |
| A. Fórmula por nivel | Las bombas y los premios crecen con una fórmula propia; por ejemplo, 5 + nivel bombas y un premio objetivo que se duplica por nivel | Permite niveles infinitos y es fácil de ajustar | Hay que balancearla jugando |
| B. Generador con solucionador | Se generan tableros al azar y solo se aceptan los que un solucionador califica dentro del rango de dificultad del nivel | Dificultad justa y medible; evita tableros de pura suerte | Más código y más cálculo al generar cada tablero |
| C. Tamaños de tablero variables | La dificultad crece con el tamaño: 4×4, 5×5, 6×6 y 7×7 | Diferencia visible desde la primera partida | La interfaz debe adaptarse a cada tamaño en móvil |
| D. Campaña de niveles diseñados | Un paquete de niveles fijos hechos por ti, con calificación de 1 a 3 estrellas | Contenido propio y sensación de juego de puzzles | Diseñar muchos niveles toma tiempo; conviene un editor |

**Estado: pospuesto.** La opción que más gusta es **C (tamaños de tablero variables)**. Se puede combinar con A + B: la fórmula da los chiles y premios para cada tamaño y el solucionador descarta los tableros de pura suerte. Notas para retomarlo:
- Mientras tanto, `kLevels` sigue con los valores del original: **hay que reemplazarlo antes de publicar**.
- C implica quitar el 5 fijo de `game_logic.dart` (`rowIdx`, `colIdx`, listas de 25) y de la cuadrícula de `game_screen.dart`. En 7×7, cada olla queda más chica en móvil; hay que revisar que las pistas y los chips de notas se lean.

## 5. Retirarse y reglas de nivel

Hoy el juego copia dos reglas del original: el botón para retirarse con las monedas de la ronda, y bajar de nivel si volteaste menos casillas que el número del nivel. Son mecánicas, no arte, pero suman al parecido.

| Opción | Qué cambia | Ventaja | Costo |
| --- | --- | --- | --- |
| A. Vidas por partida | Cada partida trae 3 vidas; tocar una bomba quita una vida en lugar de terminar la ronda | Menos frustrante y fácil de entender | Baja la tensión de cada decisión |
| B. Sistema de racha | Cada ronda ganada sube tu racha y su multiplicador; perder baja la racha un escalón fijo | Progresión propia que motiva a seguir jugando | Hay que balancear cuánto se pierde |
| C. Cofre de seguridad | Una vez por ronda puedes guardar la mitad de lo acumulado y seguir arriesgando el resto | Decisión nueva e interesante en cada ronda | Puede leerse como apuesta; conviene presentarlo como puzzle y no como casino |
| D. Puntuación sin niveles | Sin niveles: cada ronda da puntos por eficiencia (tiempo, notas usadas, casillas volteadas) | Muy distinto al original y bueno para tablas de clasificación | Se pierde la sensación de avanzar por niveles |

**Estado: pospuesto.** Todas las opciones gustan. Ideas para decidir:
- Se pueden combinar. Por ejemplo, B (racha) como progresión principal y C (cofre) en lugar del botón de retirarse. Con el tema de cocina, el cofre podría ser "guardar en la alacena", para que no suene a apuesta.
- A (vidas) o D (puntuación) encajan bien como **modos de juego** aparte, y pueden servir para el punto 6.
- Depende del punto 4: con tamaños de tablero variables, la regla "bajar si destapaste menos ollas que tu nivel" cambia de todos modos.
- El botón "Retirarse con el sazón" ya se quitó (Dec 12, 2026). Sigue la regla de bajar de nivel (`dropTo` en `game_logic.dart`): **hay que cambiarla antes de publicar**.

## 6. Giro propio

Hoy Destapa solo tiene lo que ya tenía el original. Agregar al menos una mecánica nueva ayuda con la guía 4.1 de Apple, que pide una experiencia nueva o un giro propio sobre un concepto existente.

| Opción | Qué cambia | Ventaja | Costo |
| --- | --- | --- | --- |
| A. Reto diario | Un tablero igual para todos cada día, con tabla de clasificación | Hace que la gente regrese cada día | Necesita backend, por ejemplo Firebase |
| B. Poderes escasos | Radar que revela una casilla segura, escudo contra una bomba y deshacer el último movimiento | Abre opciones de monetización con compras dentro de la app | Si se venden, hay que evitar que el juego se sienta pagar para ganar |
| C. Casillas especiales | Casillas raras: un x4, una que revela su fila y una bomba que se puede desactivar | Cambia las deducciones y vuelve cada tablero menos predecible | Las pistas de suma deben contar estas casillas sin confundir |
| D. Contrarreloj o duelo | Modo de tiempo límite o duelo entre dos jugadores con el mismo tablero | Modo competitivo atractivo para compartir | El duelo en línea es el más caro de construir |

**Estado: pospuesto.** Ideas con el tema de cocina para cuando se retome:
- C, ollas especiales: mole (×4), salero que revela su fila y un chile que se apaga con agua. No necesita backend.
- Las opciones del punto 5 que no se usen como progresión (vidas, puntuación por eficiencia) pueden servir aquí como modos de juego.
