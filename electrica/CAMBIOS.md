# IEL – Registro de versiones

## v0.6.1 – 9 dic 2026
- Las escalas «IEL 1:1» a «IEL 1:1000» se escriben directo en la lista de escalas del dibujo (sin el comando SCALELISTEDIT, que se atoraba desde el MCP y no las creaba). `iel_anotativo` dice cuántas escalas IEL hay.

## v0.6.0 – 9 dic 2026
- `iel:api-insertar-archivo` (API 1.3): inserta un DXF o DWG en un punto, lo explota (cada objeto conserva su capa) y borra el bloque temporal. Para cuadros de cargas, unifilares y detalles armados con scripts. En el MCP: `autocad_insertar_archivo`.
- **Todas las escalas de anotación** como en IHS: al abrir o dibujar se crean de una vez «IEL 1:1» a «IEL 1:1000» (1, 2, 5, 10, 15, 20, 25, 30, 40, 50, 75, 100, 125, 150, 200, 250, 300, 400, 500, 750, 1000) para escogerlas en cada ventana del layout. IELCONFIG ofrece de 1:5 a 1:1000.

## v0.5.2 – 9 dic 2026
- Contactos, GFCI, 220 V, persianas, equipos, voz y datos, cajas, interruptor de seguridad, varilla y subidas/bajadas al mismo tamaño que luminarias y apagadores (círculo de 5 mm en el plano). Los ya dibujados cambian solos al abrir el dibujo.

## v0.5.1 – 9 dic 2026
- Símbolos de respaldo (luminarias, apagadores, control de ventilador, fotocelda) todos del mismo tamaño: círculo de 5 mm de diámetro en el plano, con puntos más grandes en los apagadores. Antes cada luminaria tomaba el factor de su bloque del catálogo (AFRODITA salía 3 veces más grande que el downlight). Los ya dibujados se ajustan solos al abrir el dibujo (con sus atributos en su lugar).
- Cambiar el factor de tamaño de símbolos en IELCONFIG también reescala lo ya dibujado.

## v0.5.0 – 9 dic 2026
- **Minisplit**: tipo de salida MINISPLIT (unidad condensadora, fuerza, 2 polos) con su símbolo: rectángulo con ventilador y «MS». Va en la planta de azotea.
- **Tubería que sube o baja entre plantas** (`iel:api-tiro`, API 1.2): círculo con punto y flecha hacia fuera (sube) o hacia dentro (baja), con etiqueta «SUBE A AZOTEA  TA.14-16  4-12, 1-12d  Ø16 mm» y diámetro por llenado. Capa IE-CANLZ-SIMB. Salen en la simbología.
- `iel:api-anotativo`: convertir a anotativos los textos ya dibujados, agregar escala o desactivar, sin diálogos.

## v0.4.0 – 9 dic 2026
- **Apagadores como en tus planos**: los símbolos de respaldo (los que se usan si el bloque no está en el dibujo ni en la biblioteca) ahora son círculo con línea inclinada y dos puntos (sencillo), tres líneas y tres puntos (3 vías), cruz y cuatro puntos (4 vías) y círculo con «CV» (control de ventilador). Los que ya estaban puestos se redefinen solos al abrir el dibujo.
- **Textos anotativos** (IELANOTATIVO, activado por omisión): las etiquetas de circuito, los letreros de tablero y las etiquetas de canalización se crean con la escala «IEL 1:xx» y en cada ventana toman el tamaño de su escala. Convertir lo ya dibujado, agregar una escala de detalle o desactivar. Los símbolos y sus atributos (ZONA, CTO) no pueden ser anotativos: al cambiar la escala se reescalan solos.
- **Varios circuitos en un tubo con diámetro por llenado**: con los cables («2-12, 1-12d, 2-10») el diámetro sale solo por la NOM-001-SEDE-2012 Cap. 10 (Tabla 1: 53 / 31 / 40 %; Tabla 4: tubo pared delgada; Tabla 5: THW-LS). Si se da un diámetro que no alcanza, avisa. La lectura de canalizaciones trae el % de llenado.

## v0.3.0 – 9 dic 2026
**Canalizaciones** (API 1.1, `src/50_canalizacion.lsp`): la tubería conduit se dibuja como polilínea con datos IEL (tipo LOSA o PISO, diámetro 16 a 53 mm, circuitos, cables). En cada quiebre pone la curva con el radio de la NOM-001-SEDE-2012, Cap. 10, Tabla 2 (columna «otras curvas»: 16→102, 21→127, 27→152, 35→203, 41→254, 53→305 mm), o dibuja cada tramo curvo (ARCO, con bulge). Etiqueta ligada con circuitos, cables y diámetro sobre el tramo más largo. Capas nuevas IE-CANLZ-LOSA (continua), IE-CANLZ-PISO (discontinua) e IE-CANLZ-TEXT.
- API: `iel:api-canal`, `iel:api-canales` (leer), `iel:api-mod-canal` (cambiar sin redibujar, conserva el handle), `iel:api-borrar-ent` (borrar por handles o por capas en una ventana, también lo que no es IEL; opción de solo contar), `iel:api-tablero-ref`, `iel:api-centrar`.
- **IELTABREF**: el mismo tablero en otra planta (p. ej. la de fuerza) como referencia gráfica, sin duplicar sus datos; no cuenta otra vez en resumen ni simbología. IELRECONOCER marca así los tableros dibujados dos veces.
- **IELCENTRAR**: pasa el punto base de apagadores, control de ventilador y fotocelda al centro de su círculo, sin mover lo ya dibujado.
- Corregido IELRESUMEN: con un equipo con descripción fallaba con «bad argument type: stringp T».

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
