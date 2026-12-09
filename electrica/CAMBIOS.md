# IEL – Registro de versiones

## v0.2.0 – 9 dic 2026
**API sin diálogos para el MCP** (`src/80_api.lsp`, API 1.0): comando **IELAPI** (lee `%TEMP%\iel_api\entrada.lsp` y deja `salida.json`), como IHSAPI. Funciones `iel:api-*`: versión, catálogo, configuración, info, tablero, salida, luminaria, apagador, datos, mover, borrar, reconocer, resumen, etiquetas, simbología y lote. Con esto Claude dibuja y arma circuitos en eléctrica desde el MCP (herramientas `iel_*`, MCP 0.2.0).
- IELSIMBOLOGIA funciona igual; por dentro el cuadro se arma en una función aparte que también usa la API.

## v0.1.4 – 7 dic 2026
- Etiquetas de circuito todas del mismo tamaño: textos TB.15 de contactos y atributos CTO y ZONA de luminarias a la altura de IELCONFIG (2 mm de impresión por omisión; se puede bajar, por ejemplo a 1.5).
- Al cambiar la altura de texto o la escala en IELCONFIG, las etiquetas existentes se ajustan solas. IELETQ también las vuelve a poner a esa altura.
- Luminarias: el circuito va solo en su atributo CTO («TA.1»), sin texto aparte; el número de arriba es la ZONA (grupo de apagado).

## v0.1.3 – 7 dic 2026
IELCONFIG: ventana más ancha; «Sistema por omisión» va arriba de su lista para que se lea completo (1 fase, 3 hilos (220/127 V)).

## v0.1.2 – 7 dic 2026
IELRECONOCER, tras probarlo en los planos de Altillo 55 (CC y CI):
- Busca la etiqueta de circuito desde donde se VE el símbolo (centro de su contorno), no desde su punto base: varios bloques (ss, CONT GFCI, luminarias) tienen el punto base lejos del dibujo y por eso casi todo quedaba «sin circuito».
- Etiquetas de varios polos: «TG.1,3» se lee como circuito 1,3 de TG (2 polos).
- Solo cuentan como etiqueta de circuito los textos con tablero que empieza con T (TB.15); se ignoran FC.2, LJ03 y los del cuadro de cargas (A29, B13).
- Luminarias: manda la etiqueta TB.x del plano; el atributo CTO (que en los bloques traía «A7»/«A3» por omisión) solo se usa si no hay etiqueta cerca.
- Un tablero dibujado dos veces (planta y diagrama) se reconoce una sola vez.
- Nuevos tipos: caja 4x4 en muro y caja 4x4 en muro de iluminación.

## v0.1.1 – 5 dic 2026
Corregido IELRECONOCER: un paréntesis de más hacía fallar el reconocimiento de contactos y tableros («no function definition: nil»). La prueba automática en AutoCAD 2027 (tools\prueba_iel.lsp) dio 23 de 24 pasos bien con v0.1.0; el que falló es este.

## v0.1.0 – 5 dic 2026
Primera versión (etapa 1): configuración, capas IE-, biblioteca con 39 bloques de Altillo 55, tableros, luminarias con zona, apagadores, contactos y salidas, etiquetas de circuito ligadas, reconocer planos existentes, resumen por circuito (CSV) y cuadro de simbología.
