# IHS – Registro de versiones

El número de versión aparece al cargar la aplicación ("IHS v2.2.0 cargado") y en el menú principal (comando IHS).

## v2.2.7 – 10 dic 2026

**Cálculo pluvial completo: rejillas, registros y varias descargas** (motor 2.8.0, API 1.11)

- **Rejillas pluviales (IHS_REJILLA) captan lluvia:** llevan área tributaria como la coladera de azotea (IHSAREA, al insertarlas, `area` en la API y `ihs:api-areas-trib` con su polígono en IP-AREA-TRIB) y entran al cálculo con Q = C·i·A/3600. Antes el motor no las veía y les dejaba el diámetro mínimo.
- **Registros en el pluvial:** el registro ya no se manda siempre como sanitario; el motor lo pone en el albañal (sanitario o pluvial) que pase más cerca. Antes, en una red pluvial salían «Registro sanitario lejos de la tubería» y «albañal sin registros».
- **Varias descargas en una corrida (sanitario y pluvial):** cada descarga calcula la red que le llega y los resultados se juntan (informe, diámetros, registros, memoria con una línea por descarga). Antes solo se calculaba hacia la última descarga y lo demás quedaba «sin descarga». En agua y gas sigue siendo una fuente por sistema.
- La tabla de registros dice «pluviales», «sanitarios» o los dos, según lo calculado.
- El motor cambia de versión: INSTALAR.bat lo recompila solo.

## v2.2.6 – 9 dic 2026

**Criterios de cálculo dentro de AutoCAD** (motor sin cambios)
- Ventana nueva «Criterios de cálculo» (comando IHSCRITERIOS, menú y botón en IHSCONFIG): los 75 criterios del motor que antes solo se cambiaban en el programa aparte (velocidades máximas, pérdidas locales, norma y fórmula de fricción, retorno de agua caliente, calentador, bombas e hidroneumático, cárcamo, alturas, gas, rangos de colores). Por grupo, con el valor del programa a la vista; los cambiados se marcan con * y se guardan en el dibujo.
- La intensidad de lluvia y el % de longitud por conexiones de gas de IHSCONFIG ahora sí llegan al motor (antes el motor usaba 150 mm/h y 20 % por su cuenta).
- Desde el MCP: `ihs_configurar({"P:vmax_af": 2.5})`; un criterio en el valor del programa se borra del dibujo.

## v2.2.5 – 8 dic 2026

**Cambio de escala con anotativos activados** (API 1.10; motor sin cambios)

- Con anotativos activados, al cambiar la escala en IHSCONFIG los textos y símbolos que **no** son anotativos (montantes B.A.P./B.A.N., bombas, salidas a mueble, coladeras y lo dibujado antes de activar anotativos) ya cambian de tamaño. Antes se quedaban a la escala vieja y ni IHSANOTATIVO › Escala ni › Convertir los movían.
- **IHSANOTATIVO › Ajustar:** para dibujos donde ya quedaron chicos o grandes. Propone la escala a la que quedaron (la más repetida en los símbolos) y los lleva a la escala actual. Registros no se tocan (van a tamaño real).
- API: cambiar `ESC` con `ihs:api-config` también ajusta los no anotativos.

## v2.2.4 – 9 dic 2026

**Cambiar pendiente, diámetro o material de una tubería desde el MCP** (solo la API, API 1.9; motor sin cambios)

- `ihs:api-tub-datos`: cambia pendiente, diámetro, material, tramo o «fijo» de una tubería ya dibujada sin moverla ni borrarla (mismo handle). La pendiente se puede dar en % o con los niveles de inicio y final (`ni`, `nf`): la calcula con el largo de la tubería. Rehace sus etiquetas y flechas. Avisa si en drenaje queda abajo de 1 %.

## v2.2.3 – 9 dic 2026

**Modificar registros desde el MCP** (solo la API, API 1.8; motor sin cambios)

- `ihs:api-reg-mod`: cambia N.T., N.A., medida o tipo (ciego / con coladera) de un registro ya puesto, sin borrarlo: conserva su handle, punto, giro y número, y rehace su etiqueta en el mismo lugar. Con `limpiar` borra etiquetas sueltas repetidas del mismo registro (a menos de 3 m).
- Con los comandos normales IHS se comporta igual. Nada usa el modelador 3D.

## v2.2.2 – 8 dic 2026

**Descarga pluvial a la calle** (motor 2.7.1)

- Nuevo símbolo **Descarga pluvial** (IHS_DESPLU, «D.P.»), en Pluvial. Se pone al final de la red pluvial donde sale a la calle o a la red pluvial; para el cálculo es la salida de la red, igual que el pozo de absorción, y ya no marca «no llega a ningún lado».
- «Descarga a red municipal» (IHS_VARED) ahora sirve para sanitario **y** pluvial: toma el sistema de la tubería que le llega. Si le llegan las dos (pluvial conectado al sanitario), es la descarga de ambas redes.
- El motor cambia (2.7.1): INSTALAR.bat lo recompila solo, tarda unos minutos.

## v2.2.1 – 8 dic 2026

**Áreas tributarias de coladeras pluviales desde el MCP** (solo la API, API 1.7; motor sin cambios)

- `ihs:api-polis`: lee polilíneas cerradas del dibujo por capa, con su área en m² (arcos incluidos), perímetro, centroide y vértices.
- `ihs:api-simb-mod`: cambia el área de una coladera pluvial (IHS_COLPL) o los atributos de cualquier símbolo ya insertado, sin borrarlo.
- `ihs:api-areas-trib`: con una polilínea cerrada por coladera en la capa **IP-AREA-TRIB**, asigna a cada coladera el área del polígono que la contiene. Avisa de polígonos sin coladera o con varias, y de coladeras fuera de todo polígono o en dos (esas no se asignan). Primero solo informa; con `aplicar` escribe las áreas. Con `intensidad` agrega el gasto de cada coladera.
- `ihs:api-info`: las coladeras pluviales traen el área que tienen guardada.
- Con los comandos normales IHS se comporta igual. Nada usa el modelador 3D.

## v2.2.0 – 5 dic 2026

**Isométrico automático, gas en grosor real y calentador con catálogo** (motor 2.7.0)

- **IHSISO › Automático:** arma el isométrico desde la planta. Seleccione las tuberías (Enter = todas), el factor de tamaño y el punto donde va.
  - Drenaje a la altura de los N.A. de IHSNIVTUB, con su pendiente entre nudos. **Antes, vuelva a correr IHSNIVTUB**: ahora el punto de cada nudo guarda su N.A. Sin N.A., va a piso − 0.30 m con la pendiente.
  - Hidráulica y gas a la altura de su trayectoria: losa = entrepiso, plafón = entrepiso − 0.30, muro = 0.60, piso o sin indicar = 0, enterrada = −0.40 (sobre el NPT del marco de IHSNIVELES).
  - Verticales: salidas a mueble hasta su h (o 0.60 m), coladeras, T.V. (sube un entrepiso), cambios de trayectoria y columnas entre niveles. Ø en cada tramo (anotativo) y nombre del mueble arriba de cada salida. Al volver a correrlo borra el anterior. IHSISO › Manual sigue igual.
- **IHSREAL en gas multicapa (PE-AL-PE Coflex PRO Gas):** Ø exterior real del catálogo (16, 20, 25 y 32 mm). Los dobleces de IHSCURVAR van sin conexión; conexión de compresión (cuerpo de latón y tuercas) solo donde va: tee en derivaciones, codo en quiebres sin curva, reducción donde cambia el Ø y adaptador en aparatos, tanque y medidor.
- **IHSREAL › válvula de paso de gas** con tuercas de compresión y la palanca girada 30° para que se vea fuera del tubo. **Reguladores** dibujados en planta: cuerpo, tuercas y domo (1a etapa 9 cm, 2a etapa 11 cm, dos etapas 13 cm), con venteo.
- **Reguladores con nomenclatura:** «REG. 1a ETAPA», «REG. 2a ETAPA», «REG. DOS ETAPAS» junto al símbolo.
- **V.A.A. y clean out (R.L.)** llevan sus letras junto al símbolo. Los ya puestos se actualizan solos al correr IHSCALCULAR o IHSREAL (luego IHSANOTATIVO › Convertir si los usa anotativos).
- **T.V. con su diámetro:** IHSCALCULAR pone en el T.V. el Ø del tubo de ventilación que llega a él.
- **Calentador con catálogo:** como la bomba de recirculación, al calcular aparece la ventana con los Rheem que cumplen (primero gas, luego eléctricos) y el escogido queda en un **rótulo junto al calentador** y en la memoria. Para volver a escoger: **IHSCALENTADOR** y recalcular.
- **Gas en baja presión con Renouard:** nueva casilla en IHSCONFIG («Gas baja presión con Renouard»). Por omisión sigue Dr. Pole (NOM-004).
- **IHSROTULO en gas:** el gasto sale en M3/H (antes decía LPS).
- **Gas L.P. más oscuro** para que se vea al imprimir: color índice 52 y RGB 190,160,0. En planos existentes corra IHSCOLORES.
- Reinstale con INSTALAR.bat (se recompila el motor).

## v2.1.2 – 4 dic 2026

**Conexiones sanitarias de la biblioteca de Xavier en IHSREAL** (solo LISP, motor 2.6.0 sin cambios)

- En drenaje (sanitario, jabonosas, ventilación y pluvial) IHSREAL ya dibuja las piezas de su archivo de conexiones sanitarias, sin ejes, en la capa de conexiones del sistema (-CNX), con el color de la tubería y en línea delgada, escaladas al diámetro del tubo. El tubo sólido llega a la cara de cada campana.
- **Piezas:** codo vertical (salida a mueble o coladera), codo de 90°, codo de 45° (en nudos y en los quiebres de la polilínea), tee sanitaria (con el barrido hacia aguas abajo), yee de 45° (también la que IHSREAL arma en los ramales que llegan a 90°), **tee vertical** (tubo que pasa por una bajada, subida o T.V.), **codo vertical con ventilación** (en línea o a 90°, cuando en la salida llega un tubo menor), **codo de 90° con salida vertical** y **reducción** (campana del mayor, cono y campana del menor).
- La T.V. ya cuenta como punto donde sube el tubo: en la punta de un tubo pone codo vertical, y en un nudo, tee vertical o codo con salida vertical.
- Hidráulica y gas no cambian. En drenaje, los ángulos que no son 90° ni 45° siguen con la conexión de antes.
- Para verlo: IHSREAL › Borrar y vuelva a correr IHSREAL.

## v2.1.1 – 4 dic 2026

**Sobrepuestas, anotativos y ajustes de IHSREAL** (solo LISP, motor 2.6.0 sin cambios)

- **Tuberías sobrepuestas (IHSNUDOS):** además de nudos y extremos sueltos, busca tuberías del mismo sistema encimadas (aunque sea en parte de su largo). Las marca con una franja roja y «SOBREPUESTA» en la capa IHS-NUDOS, avisa cuántas hay y ofrece recorrerlas una por una: hace zoom, resalta las dos, dice de cada una sistema, material, Ø, largo y capa, y deja borrar la que sobra (Borrar1 / bOrrar2 / Siguiente / sAlir).
- **Anotativos:** todo lo que es anotación toma el tamaño de cada escala. Las etiquetas de registro y los rótulos de bomba (MText) ahora sí se convierten con IHSANOTATIVO › Convertir, Escala y Quitar. Las anotaciones con dibujo se crean como bloque anotativo con sus textos: IHSNIVTUB (NPT/NA con su línea), IHSREVISION (triángulo con número; la nota también), IHSLLAMADA (burbuja completa, punta de flecha y texto), IHSROTULO (punta de flecha y texto; la elipse sigue a tamaño real) y la flecha de flujo de IHSREAL. Lo ya dibujado no cambia solo: corra otra vez IHSANOTATIVO › Convertir, IHSNIVTUB e IHSREAL, y vuelva a poner rótulos, llamadas y revisiones. Tablas, simbología y notas no se tocan (van en el layout).
- **IHSREAL › etiquetas en tubos gruesos:** en 4", 6" y 8" el tubo tapaba la etiqueta. Ahora las etiquetas del tubo («PVC Ø 4" Pend. 2%» y «L=») se recorren hacia afuera medio tubo; con IHSREAL › Borrar (o al volver a correrlo) regresan a su lugar.
- **IHSREAL › flecha de flujo:** se separa del tubo lo que mide medio tubo más la etiqueta, para no quedar encima del texto.
- **IHSREAL › registro de limpieza (clean out):** el tubo se corta en la orilla del símbolo y ya no lo tapa.
- **T.V. con diámetro:** el símbolo de tubo de ventilación lleva su diámetro («T.V. Ø 2"»); IHSSIMB lo pregunta. Los T.V. ya puestos toman Ø 2" al insertar uno nuevo; se cambia con doble clic.
- No hace falta recompilar el motor: reinstale con INSTALAR.bat o cargue el IHS.lsp nuevo.

## v2.1.0 – 4 dic 2026

**Bomba de recirculación y calentadores con catálogo** (motor 2.6.0)

- **Bomba de recirculación:** el cálculo ya escoge la bomba del retorno de agua caliente de los catálogos Grundfos (Serie UP/UPS de 115 V 60 Hz, de la UP 15-10 a la UP 50-75, y ALPHA) y Evans (BRAC120W). Ordena de la de menor consumo (W) a la mayor y, como con la bomba de agua fría, aparece la ventana para escoger y se pone el **rótulo abajo del símbolo B.R.** («BOMBA DE RECIRCULACION GRUNDFOS UP 15-10 F (25 W) / Q = 2.0 l/min H = 1.1 m»). Al recalcular solo se actualiza el texto. También sale en los mensajes, en la tarjeta del calentador y en la memoria Word.
- **Calentadores Rheem:** de paso a gas (RHE-CHN06, RHIN-MX06, CHL08, CHL13, CHL16), de paso eléctricos (RTX3-04 a RTX3-27), de depósito a gas (29V10S a 29V100-75) y de depósito eléctricos (89VP2 a 89V120-2). El cálculo sugiere el de gas más chico que cubre lo requerido (l/min de paso o litros de depósito, según el calentador del plano) y la opción eléctrica equivalente. Si ningún Rheem alcanza, se usan las medidas genéricas.
- Motor 2.6.0. Reinstala con INSTALAR.bat (se recompila el motor). Después recalcule el hidráulico.

## v2.0.9 – 4 dic 2026

- **Válvula en vertical:** al insertar una válvula (IHSSIMB) pregunta si va en vertical (en una subida o bajada por muro). Póngala en el nudo donde sube el tubo. IHSREAL la dibuja **vista desde arriba**: cuerpo y tuerca como círculos, vástago y palanca, sin cortar el tubo. Para válvulas ya puestas: **IHSVERTICAL** (también en el menú, junto a Insertar símbolo) las marca o desmarca.

## v2.0.8 – 4 dic 2026

- **IHSLLAMADA (nuevo): llamada a detalle.** Recuadro con esquinas redondeadas, círculo o nube en **negro** (capa I-DETALLE, color 7), con el **grueso puesto en la polilínea** (0.5 mm de papel por omisión; lo pregunta), no en el grosor de ploteo. Pide la clave del detalle (D-1, D-2… sugiere la siguiente), el plano donde está y un título, y el rótulo puede ser: **burbuja** con línea (clave arriba, plano abajo y título al lado), **flecha** con texto («DETALLE D-1 / VÁLVULA DE ESFERA / VER PLANO IH-05») o **texto solo**.
- **Menú con submenús:** «Proyecto» (configurar, capas, marco, biblioteca, marcos de planta), «Cálculos por sistema» (hidráulico, sanitario, pluvial, gas) y «Documentación» (simbología, notas, tablas, cédula, recuadro de revisión, llamada a detalle) se abren con flechita; el menú queda mucho más corto. Se actualiza solo al cargar la versión.

## v2.0.7 – 4 dic 2026

- **IHSREAL › símbolos de válvula:** el símbolo de cada válvula que se dibuja como pieza real se pasa a una capa propia `<capa>-VALV`, apagada, para que no se encime con el dibujo real; las etiquetas y demás símbolos se quedan en su capa. El cálculo los sigue leyendo. Para verlos, encienda la capa -VALV; con IHSREAL › Borrar regresan a su capa original.

## v2.0.6 – 4 dic 2026

- **IHSREAL:** corregido el error «bad order function: COMMAND» al dibujar la máscara de la palanca de las válvulas.

## v2.0.5 – 4 dic 2026

- **IHSREAL:** las **bajadas y subidas** (B.A.N., B.A.J., B.A.P., sube/baja) terminan con el codo vertical en planta, igual que las salidas a mueble.
- **IHSREAL:** **flecha de dirección de flujo** en cada tubería de drenaje, paralela y a un lado del tubo (a la izquierda según el flujo), en su tramo recto más largo, porque el tubo a grosor real tapa la flecha del cálculo. Sale en la capa -REAL-CNX.
- **IHSREAL › válvulas:** cada válvula IHS (esfera, compuerta, globo, reductora, balanceo, gas y check) se dibuja como la pieza vista en planta, a la medida del tubo y con el giro del símbolo: tuercas a los lados, cuerpo redondo, vástago y palanca (la check sin palanca, con flecha). El tubo sigue sólido y la palanca va encima, recortada con una máscara (wipeout) y su contorno.

## v2.0.4 – 4 dic 2026

Ajustes de IHSREAL según la revisión del plano:

- **Registros:** si el nudo cae dentro de un registro (IHSREG, también girado), no se ponen codos, yees, reducciones ni bocas: cada tubo entra tal como llega y el sólido termina en la cara interior del muro.
- **Yee y codo con tubos de distinto diámetro:** la pieza sale del diámetro mayor y la **reducción va aparte**, después de su boca (antes se dibujaba un cuerpo cónico que no existe).
- **Ramal a 45°** que llega directo al tronco: su boca queda más lejos para no encimarse con las del tronco.
- **Salidas a mueble y coladeras:** el tubo termina con el **codo vertical visto en planta** (boca, costados del codo y la pierna vertical como círculo con su boca), en línea delgada.

## v2.0.3 – 4 dic 2026

- **IHSREAL:** los codos ya no salen cuadrados: los costados del codo (y las esquinas interiores de tees y yees) van **redondeados con arco**. En la reducción, el tubo grande termina en su boca y la boca queda pegada al cono.

## v2.0.2 – 4 dic 2026

- **IHSREAL:** solo los **tramos rectos de tubo entre conexiones** van sólidos. El tubo se corta en cada conexión y la conexión completa (bocas, cuerpo del codo, tee y yee, y la reducción) va en **línea delgada** (0.13 mm) del color del sistema, en la capa `<capa>-REAL-CNX`, sin relleno debajo. Las bocas se separaron un poco del nudo para que no se encimen, y en la yee de 45° la boca del ramal queda más lejos, como en la pieza real. Vuelva a correr IHSREAL → Todo; la capa -CNX de la v2.0.1 se pasa sola al nuevo color y grosor.

## v2.0.1 – 4 dic 2026

- **IHSREAL:** las conexiones (bocas de codos, tees, yees y el contorno de las reducciones) ya no salen rellenas: van en **contorno de línea**, en una capa aparte `<capa>-REAL-CNX` color 7 (blanco, imprime negro), encima del tubo sólido. Cambie el color de esa capa si las quiere de otro color. Vuelva a correr IHSREAL → Todo para rehacer el dibujo.

## v2.0 – 4 dic 2026

**Plano final: tubería a grosor real, rótulos con elipse y detalles tipo** (motor 2.5.0 sin cambios)

- **IHSREAL (nuevo):** después de calcular, copia cada tubería como polilínea con el **ancho de su diámetro exterior real** en una capa aparte (IH-AF-REAL, IS-SAN-REAL, IP-PLU-REAL…) y dibuja las conexiones en cada nudo: bocas de codos y tees, **reducciones** donde cambia el diámetro y, en drenaje sanitario y pluvial, los ramales que llegan a 90° entran con **codo de 45° + yee**. Cada vez que se corre reemplaza el dibujo anterior (opción *Seleccionar* para rehacer solo unas tuberías, *Borrar* para quitarlo). Al final pregunta si apaga las capas de las líneas de cálculo. Los diámetros exteriores son de catálogo (PVC sanitario métrico, cobre/CPVC/PEX tamaño cobre, PP-R, acero/PVC cédula); se pueden ajustar en 28_real.lsp.
- **IHSROTULO (nuevo):** se traza una elipse atravesada a un grupo de tubos y un punto para el texto; pone la elipse, la flecha y un renglón por tubo: «TAF-Ø 3/4" - 0.46 LPS», «TAC-Ø 3/4" - 0.10 LPS», «TAR-Ø 1/2"»; en drenaje «TAN-Ø 4" PEND. 2%». Diámetro en pulgadas y gasto del último cálculo. Se actualiza solo al recalcular (y con IHSACTETQ).
- **Diámetro fijo:** casilla nueva en la ventana de tubería (IHSTUB / IHSASIGNAR). La tubería marcada conserva su diámetro aunque el cálculo pida otro (p. ej. albañal de 6" aunque el cálculo dé 4"). Al dividir la tubería se conserva la marca.
- **IHSNIVTUB › Red:** pregunta el NPT; si se da, anota como en los planos de proyecto: «NPT= +110.15 M / NA= +109.85 M» con su línea y la profundidad «-0.30 M» al lado. «No» lo quita.
- **Pluvial:** todo en cyan (tubería y símbolos) y las etiquetas del pluvial en blanco (color 7, se imprimen en negro). Con IHSCOLORES se aplican a dibujos de antes.
- **IHSDETALLE (nuevo) y biblioteca de detalles:** 13 detalles tipo sacados de los planos MONTAÑA (coladera jardín, coladeras de pretil, dren de AA, lavamanos, WC, lavadora, regadera y monomando, tarja, coladera, registro de mampostería), **sin nada del modelador** (los sólidos y regiones que se pudieron se pasaron a líneas, los demás se quitaron), textos y cotas de 2 mm y título de 3.5 mm a la escala de cada detalle. Vienen en `detalles/IHS-Detalles.dxf`: ábralo una vez en AutoCAD y guárdelo como **IHS-Detalles.dwg** en la misma carpeta; IHSDETALLE lo busca ahí (o lo pide la primera vez).
- Menú: «Rótulo con elipse», «Tubería a grosor real» y «Detalles tipo».

## v1.9.1 – 2 dic 2026

**Niveles de arrastre por red** (solo LISP, motor 2.5.0 sin cambios)

- **IHSNIVTUB › Red:** se seleccionan todas las tuberías de drenaje de una vez (ramales en Y o que llegan de los dos lados). Pregunta qué nivel conoce:
  - *Inicio* (por omisión): clic en el punto de partida (el más alto, p. ej. la salida de un mueble) y su N.A.; luego clic en la descarga (o Enter = el extremo más lejano por la tubería). Baja en sentido del flujo con la pendiente de cada tubo. Los ramales que llegan se calculan subiendo desde su unión.
  - *Descarga*: clic en el punto más bajo y su N.A.; sube por cada rama.
  - Anota «NA +x.xx» en cada nodo y vértice y «L= x.xx m» en cada tramo. Al repetirlo reemplaza las anotaciones anteriores. Avisa si algún tramo no se une con la red.
  - La opción *Una tubería* queda como antes.
- **B.A.N. / B.A.J. / B.A.P.:** la clave (p. ej. 07) ya no queda encimada con el texto del símbolo. En dibujos de antes se acomoda sola al insertar otra bajada de ese tipo o al pasar IHSMONTANTE sobre ellas (conservan su clave).
- No hace falta recompilar el motor: basta con reinstalar con INSTALAR.bat o cargar el IHS.lsp nuevo.

## v1.9 – 1 dic 2026

**Pluvial por coladera, bomba específica y ESYBOX** (motor 2.5.0)

- **Bomba específica del proyecto:** en IHSBOMBA (o al insertar la bomba) se puede escribir el modelo que pide el cliente (p. ej. ESYBOX, CP 620). El cálculo la usa aunque no sea de las más ajustadas: el rótulo, la lista y la memoria salen con ella, y las demás quedan como alternativas. Si no da el gasto y la carga, sale como error con lo que daría. «L» vuelve a dejar que el programa proponga y escoger de la lista.
- **DAB ESYBOX** en el catálogo (presurizador con variador, sensores y tanque de 2 L integrados; 2.1 HP, monofásico, 8 bar). Escoja control *Variador*.
- **Coladera pluvial:** al insertarla pide los m² de azotea que capta (número o polilíneas cerradas); el comando nuevo **IHSAREA** los cambia en coladeras ya colocadas. Antes todas contaban como 50 m².
- **Memoria sanitaria:** «NO CUMPLE (1 error: vea los mensajes al final)» para saber de dónde viene; los registros salen con su número del plano (R-1); el albañal largo sin registro y los cambios de dirección sin registro se marcan en IHS-REVISAR; la descarga se nombra «Descarga» y no «Fuente».
- **IHSCALCULAR → Seleccionar:** si la selección no tiene agua fría ni caliente (por ejemplo solo sanitario), ya no pregunta uso, dotación ni cisterna.
- **Opciones con la misma letra** en la línea de comandos: CIego/COladera, DAtos/DEshacer, SIguiente/SAlir, OFicinas/OTro, GAs/GEnerales, ARchivo/ACtualizar.
- IHSBOMBA ya no pierde el rótulo MText de la bomba (antes, después de IHSBOMBA el siguiente cálculo ponía otro rótulo nuevo).
- Un catálogo CSV con «;» de más en un renglón ya no detiene el motor.
- Con control *Variador* y sin bomba del catálogo que cumpla, la memoria Word ya no se queda sin generar.
- Motor 2.5.0. Reinstala con INSTALAR.bat (se recompila el motor).

## v1.8 – 1 dic 2026

**Sanitaria (primeras observaciones) y ajustes de bombas** (motor 2.4.0)

- **Salida sanitaria a media tubería** (por ejemplo dos lavabos espalda con espalda en el mismo tubo): antes el cálculo solo conectaba los muebles en las puntas del tubo y el de en medio no se sumaba, sin avisar. Ahora se conecta con un tramo corto y sale una nota para revisar que lleve su yee.
- **Bajadas con clave solo numérica:** B.A.N. 01 y B.A.J. 01 ya no se unen entre niveles como si fueran la misma bajada (para el cálculo se toman como BAN-01 y BAJ-01; en el plano sigue diciendo 01). Las pluviales nunca se cruzaban con las sanitarias.
- **IHSREG:** propone la medida interior según la profundidad y acepta otra (60x80, 50x100, 0.60x0.80). El símbolo se dibuja de esa medida, la etiqueta dice «0.40 x 0.60 m (interior)», y el cálculo y la tabla de registros usan esa medida (con aviso si es menor que la sugerida).
- **Tipo de tramo según el sistema:** en sanitario y pluvial la lista es Ramaleo interior, Bajada, Colector general / albañal, Descarga a red municipal y Ventilación (en el sistema de ventilación se pone sola). En agua, gas y contra incendio sigue la de antes.
- **IHSASIGNAR con casillas:** al modificar tuberías que ya tienen datos se cambia solo lo marcado (sistema, material, diámetro, trayectoria, pendiente, tipo de tramo, depto.); la casilla se marca sola al tocar el dato.
- **Longitud en texto aparte:** con la opción de longitud, el «L= m» va en otro texto, del otro lado del tubo, y la etiqueta queda solo con «PVC Ø 4"  Pend. 2%». Las etiquetas de antes se separan solas al recalcular o con IHSACTETQ; si se quita la opción, se borran los L=.
- **Bomba:** al poner el rótulo MText se vacía el texto del símbolo (el «BOMBA 3 HP + 1 DE RESERVA…» previo) y el HP del símbolo pasa a ser el de la bomba escogida, así ya no sale el aviso de bomba menor.
- **IHSBOMBA:** «SUPerficie/SUMergible» (antes las dos opciones tenían la misma letra S).
- Motor 2.4.0. Reinstala con INSTALAR.bat (se recompila el motor).

## v1.7.3 – 27 nov 2026

- **Diámetros que crecían y volvían a achicarse** (por ejemplo 1" → 1 1/4" → 1"): cuando un mueble no llegaba a la presión mínima, el cálculo agrandaba solo el tramo con más pérdida (el más largo). Ahora, al agrandar un tramo, también agranda los que tiene antes hasta la fuente, así que los diámetros siempre van bajando de la bomba o el tinaco hacia los muebles. Igual en gas, dentro de cada zona de presión.
- **Rótulo del tanque** más claro: dice la capacidad real del tanque, que es de membrana, y la precarga en m.c.a. y en bar (por ejemplo «TANQUE PDF 18I (18 L, DE MEMBRANA, PRECARGA 20.3 m.c.a. = 2.0 bar)»). Antes decía «~9 L … PRECARGA 20.3 M»: los 9 L eran el volumen mínimo que pedía el cálculo.
- Motor 2.3.3. Reinstala con INSTALAR.bat (se recompila el motor). Después recalcule: los diámetros y el rótulo se actualizan solos.

## v1.7.2 – 27 nov 2026

- **Ventana para escoger la bomba.** Al calcular aparece una lista con las bombas del catálogo que cumplen (hasta 6, de la más ajustada a la más sobrada) con potencia, gasto y carga de operación, **% de gasto y % de carga contra lo que pide el sistema** (100 % = exacto), eficiencia y notas (frecuencias con variador, armado, curva aproximada, potencia dudosa). Enter o «Dejar la primera» deja la que propone el programa. La escogida se guarda en el símbolo: los siguientes cálculos ya no preguntan, salvo que deje de cumplir. Para volver a escoger, IHSBOMBA en la bomba y recalcular. Si escoge una distinta de la primera, recalcule una vez para que la memoria la use.
- **Rótulo del equipo en MText.** Abajo del símbolo de la bomba se pone un MText con la bomba, el gasto y la CDT, el control y el tanque. Muévalo, cambie el ancho o parta los renglones como quiera: al recalcular solo se cambia su texto. El atributo EQUIPO del símbolo queda corto.
- **Potencia dudosa.** Las bombas cuya ficha da una eficiencia implícita mayor que 80 % (potencia hidráulica entre HP nominal) se marcan y quedan al final de la lista; en la memoria la eficiencia sale con †. Es el caso de varias 4SR-S de Pedrollo: revise la ficha antes de usarlas.
- Motor 2.3.2. Reinstala con INSTALAR.bat.

## v1.7.1 – 27 nov 2026

- **Corrige «AF REVISAR – Falta la fuente»** cuando la bomba se marcaba como sumergible o de superficie (por ejemplo, la sumergible de IHSCISTERNA): ese dato borraba la marca de fuente en el motor. No hace falta rehacer la cisterna ni la bomba.
- Motor 2.3.1. Reinstala con INSTALAR.bat (se recompila el motor).

## v1.7 – 27 nov 2026

**Catálogo Pedrollo completo y tipo de control de la bomba** (motor 2.3.0)

- **Catálogos de fábrica en `motor\catalogos`:** 223 bombas de superficie, 174 sumergibles de pozo (3SR, 4SR, 4-BLOCK, UP, 140PR, 140PS), 65 de drenaje (TOP, TOP-FLOOR, TOP-MULTI, TOP-VORTEX, TRITUS, VX, VX-ST, VXC, ZXm), 45 tanques Pedrollo (FL, FLO, MR, PDF) además de los Altamira, los conjuntos armados HF, EASYPUMP y TOP MULTI-TECH, y las estaciones SAR 40, 250 y 550. Salen de las fichas técnicas de 60 Hz. Tus CSV de `%APPDATA%\IHS_Instalaciones` siguen mandando sobre los de fábrica.
- **Control de la bomba** (IHSSIMB, IHSBOMBA, IHSCISTERNA). Ahora preguntan:
  - **Hidroneumatico** (presóstato y tanque): igual que antes. El tanque ya revisa su presión máxima, la memoria dice a cuánto ajustar la precarga de fábrica y, si la bomba elegida existe como hidroneumático armado Pedrollo HF con un tanque suficiente, lo nombra.
  - **Easy** (control electrónico de presión y flujo, tipo EASYPRESS): elige la versión de arranque (0.8, 1.5 o 2.2 bar) por la altura del mueble más alto sobre el equipo y revisa los límites del control: 170 l/min, monofásica, 2 HP y 10 bar. Si la bomba existe como EASYPUMP, propone ese modelo. No dimensiona tanque por arranques.
  - **Variador** (presión constante): presión de ajuste (0 = la que pide el cálculo) y velocidad en % y Hz a gasto de diseño y a gasto mínimo (un mueble, parámetro `vv_q_min`, 6 l/min), por leyes de afinidad. Deja 5 % de margen en la curva. Sugiere un tanque de membrana chico con precarga de 0.7 × ajuste. La gráfica de la memoria muestra la línea de presión constante y la curva a esas velocidades.
- **Superficie o sumergible**, y **monofásica o cualquiera**: el motor busca solo en esas bombas. La bomba sumergible de IHSCISTERNA ya sale como sumergible. Con bomba de pozo, el aviso dice el ademe mínimo (3", 4" o 6") y recuerda sumar el nivel dinámico en la succión.
- **Cárcamo:** IHSSIMB e IHSBOMBA preguntan el agua que recibe (negras, grises, claras o trituradora) y si es de obra o una estación SAR prefabricada. La memoria pone la tabla de bombas de drenaje que cumplen. Con SAR, revisa que su volumen útil (~50 % del depósito) alcance para el ciclo mínimo y avisa si no. Las bombas de las SAR que no traen ficha propia (RXm, Dm, BCm, TEX, TRITUS-TX) usan una curva aproximada con el gasto y la altura máximos.
- Al terminar el cálculo, la línea de comandos muestra el equipo sugerido. La ventana de «bomba menor que la requerida» también lo muestra.
- Los símbolos que ya tenías se calculan igual que antes, como hidroneumático de superficie. Para cambiarles el control, usa IHSBOMBA.
- **Reinstala con INSTALAR.bat:** el motor cambia de versión y se recompila.

## v1.6.5 – 26 nov 2026

- Salidas a mueble, bombas y montantes del tamaño correcto otra vez. Si el bloque ya es anotativo en el dibujo, AutoCAD multiplica su escala por la de anotación, así que ahora se insertan a escala 1, igual que antes. La v1.6.3 y la v1.6.4 los ponían 20 veces más chicos a 1:50.
- Siguen sin la copia con LAV-01 de la v1.6.2.

## v1.6.3 – 26 nov 2026

- **LAV-01 en capa 0, ahora sí corregido:** en AutoCAD 2027 el inserto anotativo (-INSERT) dejaba en el dibujo una copia con los valores por omisión, sin capa ni datos, y no daba ningún error. Las salidas a mueble, las bombas y los montantes (todo lo que lleva datos) ya se insertan siempre como bloque normal a la escala del proyecto. Los símbolos sin datos siguen anotativos si los tienes activados.
- Solo cambia `IHS.lsp`.

## v1.6.2 – 26 nov 2026

- **Salidas que quedaban en capa 0 con LAV-01 y S.A.F. h=0.60m** (los valores del bloque sin llenar), visto en la caseta del proyecto Anguiano: el inserto anotativo se cortaba antes de poner la capa y los datos. Ahora, si el inserto anotativo falla, IHS lo borra, inserta la salida como bloque normal con todos sus datos y escribe en la línea de comandos el error que dio AutoCAD.
- Solo cambia `IHS.lsp`.

## v1.6.1 – 26 nov 2026

- Si la capa de un símbolo (IH-SIMB, IH-SIMB-AC, IS-SIMB) está bloqueada, IHS la desbloquea para poder escribir sus datos y avisa en la línea de comandos.
- Solo cambia `IHS.lsp`: el motor es el mismo de la v1.6.

## v1.6 – 26 nov 2026

**Avisos antes y después de calcular**

- **IHSCALCULAR revisa los muebles antes de calcular:** si el texto visible (MUEBLE) de una salida no coincide con su ID oculto, abre una ventana con la lista y qué hacer. *Corregir ahora* copia lo visible al ID y sigue; *Seguir así* calcula con los ID como están.
- **Bomba colocada contra requerida:** si la bomba del plano es menor que la calculada, al terminar sale una ventana con las dos potencias. *Actualizar rótulo* cambia el HP en el símbolo y su texto.
- **IHSMUEBLE** escribe los atributos por dos caminos: si el bloque no deja cambiarlos con el método normal, los cambia uno por uno. Era la causa probable de que todo saliera LAV-01.

**Equipos con catálogo (memoria y cálculo)**

- **Curvas de bomba:** catálogo con las curvas Q-H de la ficha técnica (de fábrica, los Pedrollo 2CP). El motor calcula la **curva del sistema** (H = carga estática + k·Q²), busca el **punto de operación** de cada bomba y ordena las que funcionan. Las muy sobradas se descartan. La memoria trae la tabla de bombas y la gráfica con las curvas.
- **Tanque hidroneumático precargado:** volumen útil por arranques por hora, precarga 2 m abajo del arranque y modelo del catálogo (Altamira ALTAPRO / AQUAPAKPRO). El rótulo de la bomba puede llevar el tanque.
- **Calentadores:** la memoria sugiere un modelo comercial (tamaños típicos de paso y depósito) y nombra el calentador con lo que pusiste: «Calentador de depósito 114 L».
- Los catálogos se amplían sin programar con archivos CSV que se abren en Excel. Ver LEEME, «Catálogos de equipos».

**Dotación por zona**

- Con *Seleccionar* en IHSCALCULAR, cada zona pide su **uso**: Vivienda (habitantes × departamentos de la selección), Comercio (m² × 6 l/m²/día), Oficinas (personas × 50 l/persona/día) u Otro. También pide qué **cisterna** la abastece.
- Las zonas que comparten cisterna **suman su consumo**: la línea de comandos da el total y la memoria dimensiona la cisterna con todo.

**Dibujo**

- Nuevo **IHSACOMODAR:** separa los textos, rótulos y atributos IHS encimados. Los que no tienen lugar libre quedan marcados en IHS-REVISAR. *U* lo regresa.
- La válvula de equilibrio se separó en dos: **válvula de balanceo del retorno** (en cada rama del R.A.C.) y **válvula mezcladora termostática** (a la salida del calentador). Las dos, junto con la bomba de recirculación, van en la capa de símbolos de A.C.

**Instalación**

- `INSTALAR.bat` recompila el motor cuando cambia su versión (ahora **v2.2.0**). También agrega la carpeta de IHS a las ubicaciones de confianza de AutoCAD. Si AutoCAD todavía pregunta por IHS.lsp, elige **Cargar siempre** (Always Load).

## v1.5.1 – 25 nov 2026

- Nuevo **IHSEQUIPO** (menú y cuadro IHS: «Datos de calentador / toma»): pone tipo y capacidad a calentadores ya colocados (de paso en L/min o de depósito en litros) o los datos a una toma para equipo. Se pueden seleccionar todos a la vez con una ventana. Sirve para los calentadores dibujados antes de la v1.5, que el cálculo tomaba como depósito de 100 L.
- INSTALAR.bat ya no recompila el motor si quedó de una instalación anterior.
- Solo cambia `IHS.lsp`: el motor es el mismo de la v1.5.

## v1.5 – 25 nov 2026

**Instalación de un clic**

- Nuevo **`INSTALAR.bat`**: copia IHS a la carpeta de complementos de AutoCAD (`%APPDATA%\Autodesk\ApplicationPlugins\IHS.bundle`). AutoCAD lo carga solo en cada dibujo, en 2017–2020 la versión ANSI y en 2021–2027 la Unicode, sin APPLOAD ni ubicaciones de confianza. Si la PC tiene Python y no vienen los .exe, los compila. Crea los accesos directos de Instalaciones NTC y abre los .hidro con doble clic. `DESINSTALAR.bat` lo quita.
- El menú **IHS Instalaciones** se crea y se actualiza solo al cargar (ya no hace falta IHSBARRA).

**Cálculo**

- **Presión mínima de proyecto** (IHSCONFIG): por ejemplo 15 m.c.a. en todos los muebles cuando el cliente lo pide. El bombeo se dimensiona para darla y la memoria lo dice.
- **Toma para equipo** (IHSMUEBLE): alberca, riego, lavandería… Pide descripción, gasto en l/min, presión mínima y Ø. Su gasto se suma **continuo** al gasto probable de Hunter.
- **Habitantes, dotación y días de reserva** (IHSCONFIG) para la cisterna y el tinaco. Si no das el número de departamentos, se cuentan las claves de los muebles.
- **Calentador:** el cálculo lee lo que dibujaste (de paso con sus L/min o de depósito con sus litros) y la memoria compara lo requerido con lo colocado. IHSSIMB → Calentador ofrece insertarlo como mueble (con ID, clave y altura). Si hay símbolo y salida en el mismo punto, cuenta uno solo.
- **Mueble a media tubería** (p. ej. calentador sobre la línea que sigue): ya se conecta al tramo más cercano y el informe pide revisar su tee.
- **Retorno sin calentador:** se reporta con nivel y muebles cercanos y ya no se le asigna al calentador vecino.
- Los avisos usan los ID de IHS (CAL-01 D-03) en vez de los internos del motor. Los tramos sin fuente, sin calentador o sin descarga se marcan en la capa IHS-REVISAR.

**Dibujo**

- **IHSCISTERNA:** cisterna a contorno real (rectángulo o polilínea), muro opcional, diagonales o achurado y rótulo con la capacidad útil = área × tirante. Equipo sumergible, aparte o ninguno. **Modificar** relee el área si la estiraste y avisa si no alcanza la dotación × días.
- **IHSREVISION:** recuadro con esquinas redondeadas, nube o polilínea en rojo (True Color 230,0,0, sale rojo con monochrome.ctb), triángulo con número, nota y renglón en la tabla REVISIONES del cajetín.
- **IHSQUITAR:** quita la etiqueta o las flechas de una tubería, o un nicho de medidores completo.
- **IHSMONTANTE:** cambia la clave de varios S.T./B.T. a la vez («+» numera).
- **IHSNUDOS:** ya no marca como suelto el extremo que llega a un mueble, fuente, montante o equipo (círculo gris). Los sueltos de verdad salen en naranja con cruz y se pueden recorrer uno por uno.
- **IHSMUEBLE:** muebles sin agua caliente solo preguntan [Fria/Desague]; la llave de nariz pone A.F. directo.
- Textos de símbolos alineados a tubería (B.R., etc.) ya no quedan de cabeza.
- Menú reordenado: IHSNIVELES junto a Configurar proyecto; IHSNUDOS junto a Calcular.
- IHSCLAVE avisa si no seleccionaste salidas a mueble.
- Cambia el motor (Instalaciones NTC **v2.1.0**): INSTALAR.bat lo recompila, o vuelve a ejecutar `compilar_puente.bat` y `compilar_exe.bat`.

## v1.4.3 – 24 nov 2026

- **Retorno por calentador:** cuando hay varios calentadores (uno por departamento), el motor calcula **un retorno por calentador**, cada uno con su bomba de recirculación, su gasto y su carga. Antes solo calculaba el del primero y avisaba que los demás tramos de retorno no formaban parte de ninguna rama.
- Las tuberías de **retorno (R.A.C.)** ya reciben su diámetro calculado en el dibujo.
- La memoria trae una sección de retorno por calentador.
- Cambia el motor (Instalaciones NTC **v2.0.4**): **vuelve a ejecutar `compilar_puente.bat` y `compilar_exe.bat`**.

## v1.4.2 – 24 nov 2026

- **Corrección:** al contestar «Si» a «¿Abrir la red en Instalaciones NTC?» salía «bad argument type: stringp T». La búsqueda de `InstalacionesNTC.exe` devolvía «encontrado» en lugar de la ruta. Ya abre el programa.
- Mismo detalle corregido en IHSNOTAS al buscar tus notas personalizadas en la carpeta de IHS.
- Solo cambia `IHS.lsp`; no hace falta recompilar.

## v1.4.1 – 24 nov 2026

- **Corrección:** IHSCALCULAR terminaba con «IHS error: no function definition: nil» al exportar la red si el dibujo tenía salidas a mueble. Era un paréntesis fuera de lugar al leer la salida a mueble (desde la v1.3). Ya exporta bien.
- No cambia el motor: **no hace falta volver a compilar** `ihs_puente.exe` ni `InstalacionesNTC.exe`.

## v1.4 – 24 nov 2026

**Montantes con clave**

- Los símbolos **S.T. (sube)**, **B.T. (baja)**, B.A.N., B.A.J. y B.A.P. llevan la **clave del montante** (SAF-1, SAC-1, SG-1, BAN-1…). IHSSIMB la pide al insertarlos; Enter repite la última y «+» da la siguiente.
- El cálculo une los niveles por la clave, en orden de altura, aunque el montante se salte un nivel. Ya no depende de la posición, así que dos montantes pueden ir pegados. El sistema se saca de las letras (SAF, STAF, SAC, BAN, SG…).
- Nuevo símbolo **P.T. (pasa tubería)** para el nivel por el que solo pasa el montante. Es solo dibujo, no entra al cálculo.
- El informe avisa si una clave aparece en un solo nivel, si no tiene tubería cerca o si no coincide en planta entre niveles.
- Los símbolos que ya estaban insertados reciben el atributo nuevo (vacío). Sin clave se siguen uniendo por posición.

**Cajetín por layout**

- La **clave de plano** es un campo con el nombre del layout: si el layout se llama 001, el cajetín dice 001.
- IHSCAJETIN pide el **título del plano** (dos renglones) en cada inserción.
- Nueva opción **Actualizar**: pasa los datos generales de IHSCONFIG a los cajetines de todos los layouts sin tocar la clave ni el título.

**Nicho de medidores**

- Pide la **longitud de las salidas** (antes fija, 1.6 m a 1:100) y la recuerda.
- Acepta una **lista de claves** separadas por comas (D-101,D-104,L-3); si faltan, sigue numerando.
- El **texto de la clave** queda ligado a su salida: al cambiar la clave del tramo con IHSASIGNAR o IHSCOPIAR, el texto cambia.
- Opción **Ampliar**: seleccionas el marco del nicho y le agregas medidores. Alarga el cabezal, agrega las salidas con la clave siguiente y rehace el marco y el título. Funciona con nichos dibujados con esta versión.

**Gas**

- Nuevo símbolo **Regulador de dos etapas integrado (R1+2)**. En el cálculo es etapa única: del tanque directo a baja presión.

**Retorno de agua caliente**

- El motor calcula el retorno con **varias ramas**: reparte el gasto de recirculación según la pérdida de calor de la red que recircula cada rama, suma los gastos donde se juntan y toma la carga de la bomba de la ruta más desfavorable (antes sumaba todas, quedaba sobrada). Pide **válvula de balanceo** en cada rama y la memoria trae la tabla por rama.

**Anotativos**

- IHSANOTATIVO › **Quitar escala**: quita una escala IHS 1:xx a los objetos seleccionados, para que no se vean en esa ventana.
- Al activar anotativos pone ANNOALLVISIBLE = 0.

**Instalaciones NTC**

- Al terminar IHSCALCULAR pregunta **¿Abrir la red en Instalaciones NTC?** y abre el .hidro recién calculado.
- Instalaciones NTC **v2.0.3**: abre un .hidro que se le pase al arrancar, y trae el retorno por ramas y los prefijos nuevos de montantes. **Vuelve a ejecutar `compilar_exe.bat` y `compilar_puente.bat`**. Los dos quedan en `motor\dist` y así IHS encuentra tu programa solo.

## v1.3 – 21 nov 2026

**Motor de cálculo**

- La carpeta `motor\` trae ahora **Instalaciones NTC v2.0.2**, tu última versión, y es la copia oficial. De ahí salen tu programa (`compilar_exe.bat`) y el puente de AutoCAD (`compilar_puente.bat`). **Vuelve a ejecutar los dos .bat.**
- **Reguladores de gas:** el regulador de 1a etapa (R1) de IHSSIMB entra al cálculo como alta presión regulada, y el tanque pasa a alta. El de 2a etapa (R2) entra como baja. Los reguladores pueden ir en cualquier punto de la tubería, no solo en un nudo.

**Calcular por edificio o zona**

- IHSCALCULAR pregunta **[Todo/Seleccionar]**. Con *Seleccionar* eliges la red de un edificio (tuberías, salidas, bomba y accesorios) y le das un nombre. Se calcula y los diámetros regresan solo a lo seleccionado. La memoria y el .hidro se guardan como `<dibujo>_<edificio>_memoria.docx`.
- Las marcas de IHS-REVISAR se rehacen en cada cálculo, así que solo muestran las del último edificio calculado.

**Tipo de tramo**

- El cuadro de tubería tiene **Clasificación del tramo**: *Suministro* (de la red municipal, no se calcula), *Alimentación general*, *Distribución* (del medidor a la entrada del departamento) y *Ramaleo interior*, más la **clave del departamento** en los dos últimos.
- IHSNICHO clasifica solo: el cabezal como alimentación general y cada salida como distribución con su clave. IHSCOPIAR cambia la clave en las tuberías copiadas. IHSASIGNAR cambia la clasificación a varias a la vez. IHSINFO la muestra.
- IHSCEDULA agrega una tabla de **metros por tipo de tramo y departamento**.

**Presión de suministro**

- La **toma** (IHSSIMB › Toma domiciliaria) pide la **presión disponible**, en m.c.a. o en kg/cm² (por ejemplo «2 kg/cm2»). El cálculo parte de esa presión. Sirve para fraccionamientos con bomba propia, donde la casa no lleva cisterna ni bombas. Para cambiarla, da doble clic en el texto de la toma.

**Retorno de agua caliente**

- Nuevo símbolo **Bomba de recirculación** (IHSSIMB, hidráulica), para colocar sobre la tubería R.A.C. El motor la reconoce y ya no avisa que falta.
- Si el R.A.C. termina a media tubería de A.C., se forma la tee.

**Otros**

- IHSNIVELES marca el punto base con un círculo con cruz, además del texto.

## v1.2 – 21 nov 2026

**Departamentos iguales: copiar y reflejar**

- **IHSCOPIAR** copia la instalación de un departamento a uno o varios puntos. **IHSESPEJO** hace lo mismo reflejada (espejo).
- Cada mueble copiado recibe un **ID nuevo**. Las salidas de A.F., A.C. y desagüe de un mismo mueble siguen compartiendo su ID, así que en el cálculo cuentan como un solo mueble.
- En cada copia se pide la **clave del departamento** (D-102, D-103…, se propone la siguiente). El ID queda, por ejemplo, «REG-01 D-102». Si escribes «-», se numera con el siguiente número libre.
- Los **registros** copiados se renumeran (R-…), también en su etiqueta.
- Las **etiquetas** quedan ligadas a la tubería copiada. En el espejo se vuelven a colocar, y los textos y símbolos quedan derechos, no al revés.
- Si la copia llega a una tubería que ya existe, se forma la **tee**.
- **IHSCLAVE** pone la clave de departamento a los muebles que ya están dibujados (por ejemplo, al departamento original).

**Bombeo**

- Los símbolos de bomba, hidroneumático, cisterna, cárcamo y bomba contra incendio muestran el equipo completo, por ejemplo «2 BOMBAS 3/4 HP EN PARALELO + 1 DE RESERVA». La potencia siempre lleva «HP».
- **IHSBOMBA** cambia esos datos en un símbolo ya insertado. Los símbolos de versiones anteriores se actualizan solos.

**Calentador**

- En IHSMUEBLE se llama «Calentador (entrada A.F. / salida A.C.)» y ya no pregunta el tipo de salida. El símbolo de IHSSIMB rotula «E.A.F. / S.A.C.». Es un solo símbolo: la A.F. llega a él y la A.C. sale del mismo punto.

**Nicho de medidores (IHSNICHO)**

- Para agua fría, gas L.P. o gas natural. Dibuja el cabezal común, una salida por departamento con su medidor y su clave, y el marco del nicho.
- En el cálculo cada medidor es un accesorio con su pérdida al inicio de la línea del departamento. La alimentación del cabezal debe venir de la toma, el tinaco, el equipo de bombeo o el tanque.

**Colores True Color (RGB)**

- Las capas de tuberías, etiquetas y símbolos se crean en True Color, para que salgan en color aun al plotear con monochrome.ctb. Se puede apagar en IHSCONFIG.
- **IHSCOLORES** cambia a RGB, o regresa a color índice, las capas IHS que ya existen en el dibujo.
- Colores: A.F. azul, A.C. rojo, R.A.C. magenta, agua tratada verde azulado, sanitario café, jabonosas ocre, ventilación gris, pluvial cian, gas L.P. ámbar, gas natural naranja y contra incendio rojo intenso. Se cambian en `src\10_datos.lsp`.

**Escala de textos y símbolos**

- Si cambias la escala en IHSCONFIG, ofrece ajustar al nuevo tamaño los textos y símbolos que ya están dibujados.
- **Anotativos (en prueba):** con la casilla de IHSCONFIG o con **IHSANOTATIVO**, las etiquetas, los niveles y los símbolos se crean anotativos con escalas «IHS 1:75», «IHS 1:15», etc. En cada ventana del layout eliges su escala IHS. IHSANOTATIVO convierte lo ya dibujado y agrega escalas a los objetos que se ven en un detalle. Las tablas, las notas, el cajetín y los registros no se hacen anotativos.

## v1.1.2 – 21 nov 2026
- Cuadro de tubería más robusto ante opciones guardadas por versiones anteriores, y con mensajes de paso más detallados para localizar el error «consp nil» de IHSTUB.

## v1.1.1 – 21 nov 2026
- Corrige el error «bad argument type: consp nil» al usar IHSTUB. Ocurría al guardar una opción desactivada (por ejemplo, la casilla de longitud sin marcar), porque los datos del dibujo no aceptaban un valor vacío.
- Si algún comando falla, el mensaje de error dice ahora en qué paso iba (por ejemplo «[paso: etiquetas]»). Así es más fácil corregirlo.

## v1.1 – 21 nov 2026

**Salidas a mueble (IHSMUEBLE)**

- Al colocar una salida se elige el tipo: **agua fría**, **agua caliente**, **ambas** (fría y caliente en un solo símbolo) o **desagüe**. Cada tipo lleva su texto (S.A.F., S.A.C., S.A.F./S.A.C. o DESC. Ø) y su color: azul, rojo o sanitario.
- Cada mueble lleva un **identificador** que se numera solo (LAV-01, REG-02…). Para poner la otra salida del mismo mueble (la de agua caliente o el desagüe) se usa la opción **Igual** y se señala la salida que ya está colocada.
- En el cálculo con tu motor, todas las salidas que tienen el mismo ID en el mismo nivel forman **un solo mueble**, así que las UM ya no se cuentan dos veces. Los cálculos rápidos también cuentan cada ID una sola vez.
- En la cédula de materiales las salidas aparecen por tipo, por ejemplo «salida de agua caliente para regadera» o «salida sanitaria para WC».

**Tuberías**

- Nueva casilla **«Incluir longitud del tramo en las etiquetas»** (L= m). Para actualizar las longitudes después de modificar el dibujo, usa IHSACTETQ.
- **IHSNIVTUB** puede anotar la longitud de cada tramo junto con los niveles de arrastre.
- **PEX-a, PEX Coflex y multicapa de gas:** el cuadro de la tubería tiene la opción **Cambios de dirección**, con tres modos: *Codo de 90°*, *Doblar con radio de ficha* o *Preguntar en cada esquina*. Los radios salen de las fichas técnicas:
  - Tuboplus Ultraflex: 1/2" 90 mm y 3/4" 125 mm en frío (45 y 55 mm en caliente).
  - Coflex PRO Agua: 1/2" 5", 3/4" 7" y 1" 9".
  - Multicapa de gas: 5 × Ø exterior. En gas aparece un aviso de norma cuando un doblez pasa de 45°.
- Nuevo comando **IHSCURVAR**, que dobla las esquinas de tuberías flexibles que ya estaban dibujadas.
- El PEX se separó en dos materiales: «PEX-a Tuboplus Ultraflex (Rotoplas)» y «PEX Coflex PRO Agua». Cada uno usa su catálogo en el cálculo.

**Bombeo**

- Los símbolos de bomba, hidroneumático, cisterna, cárcamo y bomba contra incendio tienen ahora datos de **succión** (desnivel más pérdidas), **número de bombas**, **arreglo** (una sola, en paralelo o en serie) y **bombas de reserva**. IHSSIMB los pide al insertar el símbolo, y tu motor los usa para calcular la CDT y los HP.

**Nota:** en dibujos hechos con la v1.0, el bloque de salida se actualiza solo la primera vez que insertas una salida nueva. Las salidas viejas siguen funcionando, pero no tienen ID. Si quieres que esos muebles se unan en el cálculo, vuelve a colocarlas.

## v1.0 – 20 nov 2026
- Primera versión: capas, tuberías con datos y etiquetas, símbolos, cálculos rápidos, simbología, notas, tablas, cédula, isométrico, perfil, cajetín y biblioteca de bloques.
- Puente con Instalaciones NTC (IHSCALCULAR, IHSNIVELES, IHSMOTOR), con versión para AutoCAD 2027 en Unicode.
- Nudos (tees) automáticos y puntos de revisión en la capa IHS-NUDOS.
