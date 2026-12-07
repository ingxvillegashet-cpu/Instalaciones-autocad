# Instalaciones NTC 2.7.0 — Hidráulica, sanitaria, pluvial, gas y contra incendio sobre planos

## Cómo obtener el .exe (Windows)
1. Instale Python 3.10+ desde python.org (marque "Add python.exe to PATH").
2. Descomprima esta carpeta y haga doble clic en `compilar_exe.bat`.
3. Al terminar, el programa queda en `dist\InstalacionesNTC.exe` (un solo archivo, se copia a cualquier PC con Windows).

Para probarlo sin compilar: `probar_sin_compilar.bat`.

El programa abre con una casa de ejemplo de dos niveles y azotea para ver todas las pestañas calculadas.

## Pestañas
- **Conf. Edificio**: niveles (nombre, elevación de piso, altura de entrepiso) y plano de fondo de cada nivel.
- **Hidráulica**: agua fría y agua caliente.
- **Sanitaria y Pluvial**: los dos sistemas en la misma pestaña, con selector.
- **Gas**: L.P. o natural, baja presión y alta presión regulada.
- **Contra incendio**: red de hidrantes o gabinetes.

En cada pestaña de instalación los otros sistemas se ven tenues para no cruzar tuberías. El selector «Referencia»
muestra en punteado las tuberías de otro nivel para alinear subidas y bajadas.

## Plano de fondo por nivel
- **Imagen** (PNG, JPG, TIF) o **PDF** (se elige página y escala del plano, por ejemplo 1:100).
- **DXF** de texto: lee capas, bloques (INSERT, también anidados y en arreglo), cotas, polilíneas con arcos,
  círculos, arcos, elipses, splines y textos. Al cargarlo pregunta en qué unidades está dibujado (milímetros,
  centímetros, metros, kilómetros, pulgadas o pies) y muestra cuánto mediría el plano con cada una; viene marcada
  la detectada ($INSUNITS o por tamaño del dibujo). Se cambia después con «Unidades del DXF…».
  La tarjeta «Capas visibles» prende y apaga capas.
- **Calibrar escala**: dos clics sobre una cota conocida y se captura la distancia real.
- **Punto de ajuste** (para empalmar plantas):
  - Clic en un punto que se repite en todos los niveles: esquina de muro, cruce de ejes o columna. En un DXF se
    pega al vértice más cercano (cuadro verde).
  - La primera vez fija el **punto base** (cruz rosa, visible en todos los niveles).
  - En cada uno de los demás niveles, clic en el mismo punto de su plano: el plano se mueve para coincidir. Pregunta
    si también se mueven las tuberías y muebles dibujados en ese nivel.
  - Avisa si alguna subida o bajada deja de quedar una sobre otra.
  - Se deshace con Ctrl+Z. «Quitar punto base» en la tarjeta del plano.
- **Mover fondo**: arrastre para alinear los niveles entre sí; «Copiar alineación a todos los niveles» repite la
  escala y posición en los demás planos del mismo tipo.

## Dibujo
- **Tubería**: clic en puntos sucesivos; se une sola a nodos, muebles y tramos existentes (un clic sobre un tramo
  lo divide y crea la tee). Clic derecho o Esc termina.
- **Marcador de unión** (como el OSNAP de AutoCAD): al acercar el cursor con Tubería, Accesorio, Fuente o
  Subida/bajada, el cursor cambia a una mira y aparece un marcador verde con lo que hará el clic. Un cuadro es
  «Unir a N12» (nodo existente), un círculo es «Conectar a Lv (AF)» (conexión del mueble) y una X es «Tee sobre
  T34» (divide la tubería). Sin marcador, el clic deja un punto libre.
- **Diámetro manual**: con Seleccionar, clic en el tramo y en Propiedades se cambia «Diámetro» de «Automático» al
  que se quiera; queda fijo (en la tabla aparece con *).
- **Orto** (arriba a la derecha, o tecla F8): «Libre», «90°» (solo horizontal y vertical) o «45°» (también
  diagonales a 45°). Mayús invierte el modo mientras se mantiene presionada. El programa recuerda el último modo.
  Si el cursor está sobre un mueble o un nodo, la tubería se conecta ahí aunque esté el Orto; y al llegar a un
  mueble desde una tee, la tee se corre sobre su tubería para que el último tramo quede a escuadra.
- **Agua fría | Agua caliente | Retorno** (pestaña Hidráulica): con «Retorno» la tubería que se dibuja es la
  recirculación de agua caliente (línea punteada). Se traza desde el punto más alejado de la red de agua caliente
  hasta el calentador.
- **Mueble / aparato / hidrante**: se coloca el tipo elegido en el panel. Un mismo mueble sirve para agua fría,
  caliente y sanitario (por ejemplo el lavabo); cada sistema se conecta a él por separado. En los muebles con fría
  y caliente cada una tiene su propia conexión, a 10 cm del centro. Por omisión la caliente va a la izquierda y la
  fría a la derecha. Si las tuberías llegan de lado, el programa las pone una arriba de otra para que no se
  encimen. En Propiedades del mueble, «Conexiones» lo fija a mano.
- **Altura de salida**: cada mueble trae la altura de su salida del catálogo (regadera 1.90 m, lavabo 0.55 m,
  WC de tanque 0.20 m, WC de fluxómetro 0.35 m, fregadero 0.60 m, lavadora 1.00 m…). Se cambia en Propiedades y
  el cálculo da la presión a esa altura.
- **Fuente / descarga**: tinaco (por gravedad), cisterna o tanque de almacenamiento con bombas, hidroneumático o
  toma municipal (agua fría); descarga a red o pozo (sanitario y
  pluvial); tanque o medidor (gas); bomba o tanque (contra incendio). La salida del calentador es la fuente del
  agua caliente: su presión se toma de la red de agua fría menos la pérdida del equipo.
- **Subida / bajada**: crea el tramo vertical al «Nivel destino» elegido en el panel.
- **Regulador** (gas): separa la zona de alta presión regulada de la de baja presión.
- **Accesorio**: válvulas, medidor, filtro, codos, tees y la bomba de recirculación, sobre la tubería, con su
  coeficiente K. Solo se colocan sobre una tubería del sistema activo. Al borrarlo, la tubería se vuelve a unir.
- **Revisar conexiones** (panel): une a la red los extremos sueltos que quedaron a menos de 40 cm de un nodo o
  tramo del mismo sistema. Si quedan a 15 cm o menos, el extremo se mueve al punto; si quedan más lejos, se agrega
  un tramo corto. Avisa lo que sigue sin conectar y las subidas que no llegan a otro nivel. En el plano, todo extremo
  de tubería que no llega a nada se marca con un círculo rojo.
- **Calcular** (arriba): el cálculo se hace al presionarlo. Mientras haya cambios sin calcular, el estado lo avisa
  en ámbar. Con «Auto» se calcula solo después de cada cambio, como antes.
- **Número de nodo** (Ver en el plano) muestra el nombre de cada nodo (N12…). La tabla de tramos trae la columna
  «Nodos» (de → a, en el sentido del flujo).
- Con un calentador por planta, cada calentador alimenta su propia red y se calcula por separado (tarjeta,
  mensajes y memoria por calentador).
- **Seleccionar**: editar propiedades (material, diámetro fijo o automático, pendiente, altura, presión de la
  fuente, UM, UD, gasto, presión mínima, consumo de gas, área tributaria). Arrastre para mover.
- Deshacer / Rehacer: Ctrl+Z / Ctrl+Y.

## Importar desde DXF (tuberías, muebles, accesorios, subidas y bajadas)
«Importar desde DXF…» en el panel de cada instalación importa al **nivel actual** (un DXF por planta, o el mismo
DXF del fondo con «Misma ubicación y escala»). Vea los ejemplos en la carpeta `plantilla_dxf` (planta baja, planta
alta y azotea, en milímetros, formato AutoCAD 2000 que abre en cualquier versión).

**Capas: una por sistema.** El sistema se reconoce por palabras del nombre de la capa y se puede cambiar en el
diálogo: AF / FRIA → agua fría; AC / CALIENTE → agua caliente; RET / RETORNO → retorno de agua caliente (se dibuja
punteado y no entra al cálculo); SAN / DREN / NEGRAS → sanitario; PLUV → pluvial; GAS → gas; PCI / INCENDIO → contra
incendio. Ejemplo: TUB-AF, TUB-AC, TUB-RET, TUB-SAN, TUB-PLUV, TUB-GAS, TUB-PCI. Cada LINE o polilínea es un
tramo; los extremos que coinciden se unen y las uniones en T se dividen. La geometría de los bloques no se toma
como tubería.

**Bloques: muebles, equipos y accesorios.** Se reconocen por el nombre del bloque (WC, INODORO, WC-FLUX, LAVABO,
REGADERA, TINA, FREGADERO o TARJA, LAVADERO, LAVADORA, COLADERA, CALENTADOR-PASO, CALENTADOR, ESTUFA, HIDRANTE,
TINACO, BOMBA o HIDRONEUMATICO, TOMA, DESCARGA o ACOMETIDA, CARCAMO, REGISTRO, TANQUE-GAS, REGULADOR, VALV-COMP, ESFERA, GLOBO, CHECK, MEDIDOR,
FILTRO, REDUCTORA, LLAVE-GAS…). Si su bloque tiene otro nombre, en el diálogo se elige qué es; la asignación se
guarda en `~/.instalaciones_ntc.json` y se usa la próxima vez.
- El **punto base del bloque** debe estar en la toma del mueble. La línea que termina a menos del «radio de
  conexión» (0.50 m) se conecta al mueble.
- Un mismo mueble recibe agua fría, caliente y desagüe: cada capa se conecta por separado al mismo bloque, sin
  enlaces. El calentador recibe la línea de agua fría y de él sale la de agua caliente (es la fuente del agua
  caliente).
- Tinaco, bomba, toma, descarga, cárcamo o tanque de gas se vuelven la fuente o descarga del sistema de la línea que
  llega. El bloque REGISTRO se coloca como registro sobre el albañal (no como descarga).
- Las válvulas y accesorios se insertan sobre la línea: el tramo se divide y se crea un nodo con pérdida K·v²/2g
  (gas: longitud equivalente). K típico editable en «Propiedades».

**Subidas y bajadas.** Bloque SUBIDA, BAJADA o COLUMNA con un atributo o un texto junto con el nombre de la
columna: SAF-1 / BAF-1 (agua fría), SAC-1 (caliente), BAN-1 (aguas negras), BAP-1 (pluvial), SG-1 (gas), SCI-1
(contra incendio). Al importar cada planta, los nodos con el mismo nombre en distintos niveles se unen con tramos
verticales. Sin nombre, se unen por posición (misma X, Y) si los planos están alineados. «Subidas y bajadas
(columnas)…» muestra la lista y une las que falten; el nombre también se escribe en las propiedades del nodo.

## Cálculo (se recalcula al cambiar cualquier dato)
**Agua fría y caliente**
- Gasto probable por Hunter (UM → l/s) con curva de tanque o de fluxómetro; en ramales con pocos muebles se
  limita a la suma de los gastos propios.
- Pérdidas por Darcy-Weisbach con Swamee-Jain y la rugosidad de cada fabricante, más % de pérdidas locales.
- Diámetro mínimo que cumple velocidad máxima; no disminuye hacia la fuente. Después se revisa la presión en
  cada mueble y, si falta, se aumentan diámetros en el recorrido crítico. Si con tinaco no alcanza, indica cuánto
  elevar el tinaco.
- La cota de cada punto es la elevación del nivel más la altura del nodo o de la salida del mueble.

**Sanitario**: unidades de descarga acumuladas; ramales y colectores por diámetro y pendiente (1, 2 o 4 %),
bajadas por capacidad de columna; diámetro mínimo por mueble (WC 100 mm) y sin reducciones en el sentido del flujo.

**Registros (sanitario y pluvial)**
- Herramienta «Registro» en la pestaña Sanitaria y Pluvial: clic sobre el albañal. Se borra con «Borrar» y la
  tubería vuelve a quedar entera.
- Profundidad de plantilla: se acumula desde el punto más alto con la pendiente de cada tramo (mínimo, la altura
  del nodo bajo el piso). Medida interior: 40 × 60 cm hasta 1.00 m, 50 × 70 cm de 1.00 a 2.00 m, 60 × 80 cm a más
  de 2.00 m. Se ve junto al registro en el plano («R 40 × 60 · p 0.53») y en sus propiedades.
- Revisión en el albañal (horizontales de 100 mm o más en el nivel de la descarga): distancia máxima entre
  registros (10 m, en «Criterios» o «Parámetros»; indica cuántos faltan) y registro en cada cambio de dirección de
  más de 30°.

**Descarga**: «Descarga» en la pestaña Sanitaria; el tipo se elige en el panel o en las propiedades:
- **Descarga a red municipal**: el punto donde el albañal sale a la red.
- **Cárcamo de bombeo**: cuando el drenaje queda abajo de la red. En sus propiedades: altura a la que se eleva
  (sobre el piso), longitud de la impulsión, bombas trabajando y de reserva (1 + 1). Calcula gasto de entrada
  (Hunter), volumen útil con el ciclo mínimo de la bomba V = Q·T/4 (15 min), medidas en planta, niveles de
  arranque, paro y fondo bajo el piso, impulsión de PVC (mínimo 50 mm, 0.6 a 2.5 m/s), CDT = estática + fricción
  + 1.5 m y potencia Q·H/(76·η) con η 50 %.

**Pluvial**: Q = C·i·A/3600 por coladera; horizontales con Manning a tirante y/D de diseño; bajadas por capacidad.

**Gas** (NOM-004-SEDG-2004)
- Baja presión: **Dr. Pole** %Hb = Q²·Fb·L (Q en m³/h, L en m) con el **factor Fb de la Tabla 3** de la NOM, sin o
  con medidor (27.91 g/cm² y 5 % / 29.16 g/cm² y 9 %); multicapa PE-AL-PE con los Fb del manual Coflex PRO Gas.
  Alternativa: Renouard lineal ΔP(mbar) = 23 200·S·L·Q^1.82·D^−4.82.
- Alta presión regulada: **NOM-004** Pi² − Pf² = Q²·Fa·L (presiones absolutas en g/cm²) con el factor Fa de la NOM;
  donde no hay Fa, o si se elige, Renouard cuadrática. Revisión de velocidad (20 m/s).
- Consumo de los aparatos de la Tabla 2 de la NOM (propano); también se puede capturar m³/h o potencia.
- Longitud equivalente por conexiones como % de la longitud.
- **Tablas Fb y Fa** en «Parámetros»: vacío = valor de la NOM; escriba un valor para reemplazarlo. Fuera de tabla
  Fb se calcula como C·(S/1.52)/D⁵ y el programa lo avisa.
**Contra incendio**: gasto = suma de hidrantes marcados como simultáneos; presión mínima en el más desfavorable.

## Normativa (Hidráulica, Sanitaria y Pluvial, Contra incendio)
En «Criterios de cálculo» se elige la normativa; al cambiarla se proponen sus velocidades y rangos de colores.
- **Práctica general**: Hunter, presiones mínimas y tablas de UD del catálogo (como en la versión 1.0).
- **INIFED 2014** (Normas y Especificaciones, Vol. 5 Tomo II Instalaciones Hidrosanitarias): UM de la tabla 2.2,
  gasto de las tablas 2.3 (sin fluxómetro) y 2.4 (con fluxómetro), presión mínima 0.20 kg/cm² (0.7 con fluxómetro),
  velocidad 0.6–1.5 m/s (hasta 3 m/s con fluxómetro), fricción con Manning (2.7), aviso de válvula reductora arriba
  de 4 kg/cm² y de retorno de agua caliente a más de 25 m. Sanitario: UD de la tabla 3.1, ramales y bajadas de las
  tablas 3.3 (1 a 3 plantas) y 3.4 (más de 3), y ventilación mínima de cada bajada con la tabla 3.5.
- **NTC CDMX** (Normas Técnicas Complementarias para el Diseño y Ejecución de Obras e Instalaciones Hidráulicas,
  sección 2.6): UM de la tabla 2-14 con Hunter, cargas mínimas de la tabla 2-15 (regadera y fluxómetro 10 m.c.a.),
  Manning, aviso si el tinaco no está 2 m arriba del mueble más alto. Contra incendio (2.6.4): 2.82 l/s por
  hidrante, simultáneos por área construida, diámetros mínimos 50/64/75 mm y avisos a 4.2 y 8 kg/cm².
- Desagüe: velocidad máxima 5 m/s en PVC según CONAGUA, MAPAS Libro 20, tabla 3.2.

## Almacenamiento y bombeo (pestaña Hidráulica)
- La fuente de agua fría decide qué se calcula. Con **tinaco**, capacidad = habitantes × dotación × días de
  reserva del tinaco (1 por omisión), con el tamaño comercial. Con **cisterna** (o hidroneumático), capacidad =
  habitantes × dotación × días de reserva (2 por omisión). Si hay red contra incendio y área construida, se suman
  5 l/m², con un mínimo de 20 000 L.
- **Equipo de bombeo** (cisterna, hidroneumático y bomba contra incendio):
  - La carga en la descarga es la que hace falta para que el mueble más desfavorable tenga su presión mínima.
    Se le suma la succión para obtener la CDT.
  - Seleccione la fuente en el plano para capturar la succión, las bombas trabajando, el arreglo y las bombas de
    reserva. En paralelo cada bomba lleva Q/n con la carga total; en serie cada una da CDT/n con el gasto total.
  - Potencia por bomba = Q·H / (76·η), en HP comerciales.
  - Hidroneumático: presión de arranque y de paro (diferencial en «Parámetros»).
- **Presión mínima de proyecto** («Parámetros», Agua): si el cliente pide, por ejemplo, 15 m.c.a. en todos los muebles,
  se usa la mayor entre esa y la de cada mueble; el bombeo se dimensiona para darla. 0 = la de cada mueble.
- **Toma para equipo** (mueble «Toma para equipo»: alberca, riego…): su gasto se suma continuo al de Hunter.
- **Bomba de recirculación**: colóquela en el retorno con «Accesorio». Muestra su gasto y su carga en el plano.
- **Selección por curva** (`equipos.py`): con la curva del sistema H = Hs + k·Q² (Hs = carga estática, k de las
  pérdidas al gasto de diseño) se busca el punto de operación de cada bomba del catálogo. Se ordenan las que dan
  el gasto y la carga, de menor potencia a mayor; se descartan las muy sobradas. La memoria trae la tabla y la gráfica.
- **Tanque precargado**: tiempo de ciclo = 60 / arranques por hora (20 por omisión); volumen útil = Q·Tc/4;
  precarga = arranque − 2 m; volumen total = útil / (Pc/Pa − Pc/Pp) en presiones absolutas; modelo del catálogo.
- **Uso del almacenamiento** («Parámetros»): vivienda (habitantes), comercio (m²), oficinas (personas) u otro,
  y el consumo de otras zonas que comparten la cisterna (L/día), que se suma antes de multiplicar por los días.
- Catálogos ampliables con `catalogo_bombas.csv`, `catalogo_tanques.csv` y `catalogo_calentadores.csv` (ver los
  `_EJEMPLO.csv`), junto al programa, en la carpeta motor o en %APPDATA%\IHS_Instalaciones.

## Unidades de presión
En «Ver en el plano» se elige m.c.a., psi, bar, kg/cm², kPa o MPa. Cambian el plano, las tablas, las propiedades y
la memoria. El cálculo y los datos capturados (presión de la fuente, presión mínima) siguen en m.c.a.

## Calentador requerido (pestaña Hidráulica)
- **De paso**: servicios simultáneos (automático = regaderas y tinas de la red, hasta 3) × 6 l/min; recomienda
  1, 2 o 3 servicios o alta capacidad, con potencia (kW) y consumo de gas.
- **De depósito**: consumo de agua caliente por mueble de la tabla 2.6 de INIFED según el tipo de edificio
  (vivienda con valores de ASHRAE), demanda máxima horaria = suma × coeficiente de consumo, tanque = demanda ×
  coeficiente de almacenamiento; capacidad comercial, recuperación y potencia.
- Avisa si el calentador dibujado es menor que el requerido. Incrementos de temperatura y eficiencia en «Parámetros».

## Materiales incluidos
Cobre tipo M y L, PVC hidráulico cédula 40, CPVC, Tuboplus PP-R SDR 7.4, Tuboplus Alta Presión / Fortech-CT,
Tuboplus Contra Incendios y Clima (PP-R CT), Tuboplus Ultraflex PEX-a, Coflex PRO Agua (PEX), multicapa PE-AL-PE
para gas (Coflex PRO Gas / Durman Gas), acero cédula 40, PVC sanitario y fierro fundido. Diámetros interiores y
rugosidades tomados de los catálogos; la fuente de cada material aparece en la memoria. Se editan en `catalogos.py`.

## Reguladores de gas
Herramienta «Regulador» (pestaña Gas): clic sobre la tubería; puede poner los que necesite. En sus propiedades se
elige el tipo:
- **1.ª etapa · alta regulada (APR)**: junto al tanque; el tanque pasa a alta (presión del tanque 5 kg/cm²).
- **2.ª etapa · baja regulada (BPR)**: antes de los aparatos.
- **Etapa única · baja regulada (BPR)**: del tanque directo a baja (también basta con el tanque en «Baja regulada»).
En el plano el regulador dice APR o BPR y cada tubería lleva APR o BPR antes del diámetro; la de alta se dibuja con
trazo y punto. Avisa si un aparato recibe alta o si los reguladores están en orden equivocado.

## Memoria en Word
«Memoria (Word)» genera un .docx (carta, Arial) con niveles, criterios y fórmulas, tabla de tramos de cada sistema,
presión en muebles, registros, cárcamo de bombeo, aparatos de gas, mensajes y un plano por nivel con los diámetros.

## Resultados
Tabla inferior con «Tramos», «Muebles» y «Mensajes»; clic en un renglón selecciona el elemento en el plano.
«Copiar a Excel» copia la tabla visible. Los tramos que no cumplen se pintan en rojo.

**Ver en el plano** (tarjeta en cada pestaña de instalación), con casillas:
- Colores por velocidad en las tuberías (agua, desagüe con velocidad real a tirante parcial, gas), con leyenda.
- Colores por presión en los nodos y muebles (agua en m.c.a.; gas por % de la caída permitida).
- Etiquetas de número de tubo, diámetro, material, gasto (UM, UD, l/s o m³/h) y resultados (velocidad, pérdidas,
  presión, tirante y pendiente). Las etiquetas que se enciman se omiten: acerque el zoom para verlas todas.
- Grosor de línea según el diámetro (1" se ve más grueso que 3/4"), aunque esté el color por velocidad.
- Los rangos de colores se editan en «Parámetros» › «Colores en el plano». Desagüe: autolimpieza 0.6 m/s y
  máxima 5 m/s en PVC (CONAGUA, MAPAS Libro 20, tabla 3.2).

## Archivos
- `app.py` interfaz · `calculos.py` motor de cálculo · `catalogos.py` materiales, muebles, tablas y parámetros
- `modelo.py` proyecto (niveles, muebles, nodos, tramos) · `dxf.py` lectura de DXF · `fondo.py` planos de fondo
- `render.py` planos para la memoria · `memoria_word.py` memoria Word · `ejemplo.py` casa de ejemplo
- `ejemplo_planta_tuberias.dxf` DXF de prueba: capa MUROS de fondo y capa TUB-AF con líneas de tubería (mm)
- Los proyectos se guardan como `.hidro` (JSON con planos de fondo, redes y parámetros).

## Importante
UM, UD, presiones mínimas, velocidades, intensidad de lluvia, caídas de presión de gas, poder calorífico y los
factores Fb y Fa son valores de referencia editables («Parámetros» y propiedades de cada mueble). Verifíquelos contra la NTC
y las NOM vigentes y contra las fichas del fabricante antes de firmar un proyecto.
