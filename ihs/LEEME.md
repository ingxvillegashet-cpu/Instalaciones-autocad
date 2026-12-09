# IHS – Instalaciones Hidrosanitarias, Pluviales y Gas para AutoCAD

Hecho para **AutoCAD 2027** y compatible desde AutoCAD 2017. No funciona en AutoCAD LT, porque LT no ejecuta AutoLISP.

- **AutoCAD 2021 en adelante (incluido 2027):** carga `IHS.lsp`, que está en UTF-8 (Unicode).
- **AutoCAD 2017 a 2020:** carga `IHS_AutoCAD2017-2020.lsp`, que está en ANSI.

La aplicación detecta la versión y lee y escribe sus archivos (cuadros de diálogo, notas y el intercambio con el motor) en la codificación correcta.

## Qué hay en la carpeta

| Archivo | Para qué sirve |
|---|---|
| `INSTALAR.bat` / `DESINSTALAR.bat` | Instalan o quitan IHS en AutoCAD con un clic. |
| `CAMBIOS.md` | Registro de versiones, con lo nuevo en cada una. |
| `IHS.lsp` | Es la aplicación completa para AutoCAD 2021–2027: comandos, cuadros de diálogo, bloques y tablas, todo en un solo archivo. |
| `IHS_AutoCAD2017-2020.lsp` | Es la misma aplicación para versiones anteriores. |
| `motor\` | Tu programa Instalaciones NTC (v2.2.0) más el puente `ihs_puente.py`, que calcula sin abrir ventanas. `compilar_exe.bat` genera tu programa y `compilar_puente.bat` el puente, los dos del mismo código. |
| `motor\compilar_puente.bat` | Genera `ihs_puente.exe` para que no haga falta tener Python en cada computadora. |
| `src\`, `tools\` | El código fuente separado por módulos. `tools\build.py` vuelve a armar `IHS.lsp`. |

## 1. Instalación (se hace una sola vez)

1. Cierra AutoCAD, descomprime el zip en cualquier carpeta y haz doble clic en **`INSTALAR.bat`**.
2. Abre AutoCAD. IHS se carga solo en cada dibujo y crea el menú *IHS Instalaciones*. Escribe **IHS** para el menú principal con todos los botones.
3. Si antes cargabas IHS con APPLOAD (conjunto de inicio), quítalo de ahí para que no se cargue dos veces.
4. Si AutoCAD muestra *Security - Unsigned Executable File* para IHS.lsp, elige **Cargar siempre** (Always Load). El instalador ya agrega la carpeta a las ubicaciones de confianza (TRUSTEDPATHS), así que normalmente no vuelve a preguntar.

`INSTALAR.bat` copia todo a `%APPDATA%\Autodesk\ApplicationPlugins\IHS.bundle`, que AutoCAD trata como carpeta de confianza. Carga la versión ANSI en AutoCAD 2017–2020 y la Unicode en 2021–2027. También crea los accesos directos de Instalaciones NTC (Escritorio y menú Inicio) y asocia los `.hidro` para abrirlos con doble clic. Para quitarlo, `DESINSTALAR.bat`.

### Motor de cálculo (puente con Instalaciones NTC)

- Si el zip trae `motor\dist\ihs_puente.exe` e `InstalacionesNTC.exe`, el instalador los usa y la PC no necesita Python.
- Si no los trae, o son de una versión anterior del motor, y la PC tiene Python, `INSTALAR.bat` los compila (unos minutos). Lo práctico es compilarlos una vez en tu PC con Python y copiar la carpeta `motor\dist` al zip para las demás.
- IHS busca el motor primero en su propia carpeta; **IHSMOTOR** sigue sirviendo para elegir otro (`ihs_puente.exe`, o `ihs_puente.py` con el comando de Python).

### Tu biblioteca de bloques

En AutoCAD 2027, tu DWG de bloques (formato 2018) se abre tal como está. Solo si alguna vez lo usas en AutoCAD 2017 tendrás que guardarlo antes como AutoCAD 2013. En **IHSBIBLIO** elige ese archivo y asigna a cada bloque tuyo su símbolo IHS equivalente. A partir de ahí IHS inserta tus bloques, que también salen en la simbología, la cédula y el cálculo.

## 2. Flujo de trabajo de un proyecto

1. **IHSCONFIG**: define la escala, las unidades (metros o mm), el formato de los diámetros y los criterios de cálculo, y captura los datos del cajetín. En *Cálculo con Instalaciones NTC* van la **presión mínima de proyecto** (p. ej. 15 m.c.a. si el cliente la pide), los habitantes por departamento, el número de departamentos, la dotación y los días de reserva.
2. **IHSCAPAS**: crea las capas por sistema, los estilos de texto, los tipos de línea y el estilo de cota.
3. **IHSCAJETIN**: inserta el marco y el cajetín de instalaciones. Insértalo en cada layout: la **clave de plano** es el nombre del layout (001, 002…) y se actualiza sola si lo renombras, y el **título** (INSTALACIÓN HIDRÁULICA / PLANTA BAJA) lo pide al insertarlo. Los demás datos salen de IHSCONFIG; la opción *Actualizar* los pasa a los cajetines de todos los layouts. Con la opción *Archivo* puedes usar tu propia solapa DWG; los atributos que coincidan se llenan solos.
4. Dibuja la red:
   - **IHSTUB** dibuja las tuberías con su sistema, material, Ø, trayectoria y pendiente. También con su **tipo de tramo**, que depende del sistema: en agua y gas, suministro (no se calcula), alimentación general, distribución o ramaleo interior; en sanitario y pluvial, ramaleo interior, bajada, colector general / albañal, descarga a red municipal o ventilación. El ramaleo lleva la clave del departamento. Sirve para el resumen de metros por tipo de tramo. Con la casilla de longitud, el L= va en un texto aparte abajo del tubo.
   - **Toma con presión de suministro:** al insertar la toma escribe la presión disponible (m.c.a. o kg/cm²). El cálculo parte de ahí, sin cisterna ni bombas.
   - **Retorno de agua caliente:** dibuja el R.A.C. desde el final de la red de A.C. hasta el calentador, y pon sobre él la **bomba de recirculación** (IHSSIMB). Puede tener varias ramas que se junten antes del calentador: el cálculo reparte el gasto entre ellas y pide una válvula de balanceo en cada una.
   - **IHSASIGNAR** convierte en tubería IHS las líneas que ya tengas dibujadas. Si seleccionas tuberías que ya tienen datos, junto a cada dato hay una casilla: solo se cambia lo marcado (se marca sola al tocar el dato) y lo demás se queda como estaba en cada tubería.
   - **IHSMUEBLE** coloca las salidas a mueble: agua fría, agua caliente, ambas o desagüe. Cada mueble lleva su ID (LAV-01). Para la otra salida del mismo mueble usa la opción **Igual**, así el cálculo lo toma como un solo mueble.
   - El **calentador** se coloca con **IHSMUEBLE → Calentador** (lleva ID CAL-01, clave y altura). Pregunta si es de paso (L/min) o de depósito (litros) y el cálculo lo compara con el requerido. La tubería de A.F. llega a él y la de A.C. sale del mismo punto, aunque quede a media tubería.
   - **Toma para equipo** (alberca, riego, lavandería): IHSMUEBLE → Toma para equipo. Pide descripción, gasto en l/min, presión mínima y Ø; el gasto se suma continuo al de los muebles.
   - **IHSCISTERNA** dibuja la cisterna a su contorno real con la capacidad útil (área × tirante) y el equipo sumergible o aparte (la succión va como tramo SUM). Si la estiras, *Modificar* recalcula el rótulo.
   - **IHSEQUIPO** pone el tipo y la capacidad a calentadores ya colocados (de paso en L/min o de depósito en litros) o los datos de una toma para equipo. Puedes seleccionar varios con ventana.
   - **Válvulas del agua caliente** (IHSSIMB): la **mezcladora termostática** va a la salida del calentador; la **válvula de balanceo** va en cada rama del retorno, cerca de donde se une con las otras.
   - **IHSAPARATO** coloca los aparatos de gas.
   - Para PEX y multicapa, elige en el cuadro de la tubería si los cambios de dirección van con codo, se doblan con el radio de la ficha o te pregunta en cada esquina. Para tuberías que ya estaban dibujadas usa **IHSCURVAR**.
   - **IHSSIMB** inserta tinacos, cisternas, válvulas, coladeras, bajadas, tanques, etc. En bombas, hidroneumáticos, cisternas y cárcamos pide la potencia, el número de bombas, el arreglo y las de reserva, y los rotula («2 BOMBAS 3/4 HP EN PARALELO + 1 DE RESERVA»). **IHSBOMBA** los cambia después; ahí también puede escribir un **modelo específico** (p. ej. ESYBOX) que pida el cliente: el cálculo lo usa aunque no sea de los más ajustados y avisa si no cumple (L = volver a escoger de la lista). Al calcular aparece una lista con las bombas del catálogo que cumplen (con su % de gasto y de carga contra lo requerido) para escoger la del proyecto, y abajo del símbolo un rótulo MText con la bomba, Q, CDT, control y tanque, que puede mover y partir en renglones.
   - **IHSNICHO** dibuja un nicho de medidores (agua o gas) con el cabezal y una salida con medidor y clave por departamento. Pide la longitud de las salidas y acepta una lista de claves (D-101,D-104,L-3). El texto de la clave sigue a la clave del tramo: cámbiala con IHSASIGNAR y el texto se actualiza. La opción **Ampliar** agrega medidores a un nicho ya dibujado.
   - **Coladera pluvial (C.P.):** al insertarla pide los m² de azotea que capta (número o polilíneas cerradas); **IHSAREA** los cambia en coladeras ya colocadas. El dato «m² de azotea por bajada» de IHSCONFIG solo lo usa el cálculo rápido IHSCALCPLU.
   - **IHSREG** coloca los registros. Propone la medida interior según la profundidad (40x60 hasta 1.00 m, 50x70 hasta 1.50 m, 60x80 más) y acepta otra (60x80, 0.50x1.00). El tubo llega al centro del registro; se pueden poner antes o después de las tuberías.
   - **Nudos (tees):** cuando empiezas o terminas una tubería sobre otra del mismo sistema, IHSTUB ajusta el extremo sobre ella y la parte en ese punto. Así se forma la tee en el dibujo y también en el cálculo. Si cruzas una tubería sin terminar sobre ella, se considera un cruce y no una conexión. Para planos que ya estaban dibujados, usa **IHSNUDOS**.
   - **Puntos de revisión:** en la capa **IHS-NUDOS**, que no se imprime, cada nudo se marca con un punto relleno del color del sistema; el extremo que llega a un mueble, fuente, montante o equipo, con un círculo gris; y el extremo **suelto**, con un círculo naranja con cruz. IHSNUDOS ofrece recorrer los sueltos uno por uno. Antes de entregar el plano, apaga o congela esa capa.
   - **IHSQUITAR** quita la etiqueta o las flechas de una tubería, o un nicho completo. **IHSMONTANTE** cambia la clave de varios montantes a la vez.
   - **Departamentos iguales:** dibuja uno completo y usa **IHSCOPIAR** (o **IHSESPEJO** para el reflejado). Cada copia pide la clave del departamento (D-102…), da ID nuevo a cada mueble, renumera los registros y forma las tees con la red existente. **IHSCLAVE** pone la clave al departamento original.
5. **IHSNIVELES**: encierra cada planta (baja, alta, azotea) en un marco e indica su N.P.T., la altura de entrepiso y un **punto base común**, que debe ser el mismo eje en todas las plantas (por ejemplo A-1).
   - **Montantes (subidas y bajadas):** en cada planta pon el símbolo **S.T.** o **B.T.** (IHSSIMB) en el extremo del tubo y escribe la **clave del montante**: SAF-1, SAC-1, SG-1, BAN-1… El cálculo une los niveles que tienen la misma clave, aunque se salte uno (de PB al nivel 2), y saca el sistema de las letras (SAF/BAF/STAF agua fría, SAC/BAC agua caliente, BAN/BAJ sanitaria, BAP pluvial, SG/BG gas, SCI/BCI contra incendio). Así dos montantes pueden ir pegados. En un nivel por el que solo pasa, usa **P.T. (pasa tubería)**, que es solo dibujo. Para cambiar una clave da doble clic en el símbolo.
6. **IHSCALCULAR**: hace el cálculo completo con tu motor Instalaciones NTC. Con la opción *Seleccionar* calculas un solo edificio o zona; repítelo con cada uno.
   - Cada zona pide su **uso** para la dotación: Vivienda (habitantes por departamento × departamentos de la selección), Comercio (m² × 6 l/m²/día), Oficinas (personas × 50) u Otro. También pide la **cisterna** que la abastece: las zonas con la misma cisterna suman su consumo. Calcula primero las demás zonas y al final la que lleva la cisterna, para que la sume completa.
   - Antes de calcular revisa que el texto visible de cada mueble coincida con su ID; si no, abre una ventana con la lista y la opción *Corregir ahora*.

   Al terminar:
   - Coloca en cada tubería el diámetro calculado y actualiza las etiquetas. Si un tramo dibujado cambia de diámetro a la mitad, lo divide en ese punto.
   - Marca en la capa **IHS-REVISAR**, que no se imprime, los tramos con velocidad fuera de rango y los muebles que no tienen presión suficiente.
   - Ofrece insertar la tabla de registros con su medida y profundidad.
   - Si la bomba colocada es menor que la requerida, abre una ventana con las dos potencias y la opción *Actualizar rótulo*.
   - Muestra un informe con el resumen de cada sistema y los avisos.
   - Guarda junto al DWG la memoria de cálculo Word (`<dibujo>_memoria.docx`) y el proyecto `<dibujo>.hidro`.
   - Pregunta **¿Abrir la red en Instalaciones NTC?** para ver velocidades, presiones y tablas en forma gráfica. Busca `InstalacionesNTC.exe` junto a `ihs_puente.exe`; si está en otro lugar, elige *Ubicar* una vez. Lo que cambies ahí no regresa al dibujo.
7. **IHSREVISION** marca un cambio en rojo (recuadro redondeado, nube o polilínea) con su triángulo, nota y renglón en la tabla REVISIONES del cajetín.
8. **IHSACOMODAR** separa los textos y rótulos IHS encimados (selección o todo el dibujo). Los que no caben quedan marcados en IHS-REVISAR para moverlos a mano. *U* lo regresa.
9. Documentación del plano: **IHSSIMBOLOGIA**, **IHSNOTAS**, **IHSTABLAS**, **IHSCEDULA** (que también exporta CSV), **IHSISO**, **IHSPERFIL** e **IHSNIVTUB** (niveles de arrastre: en *Red* se seleccionan todas las tuberías de drenaje, se da el N.A. del punto de inicio o de la descarga y anota N.A. en cada nodo y L= en cada tramo).
10. Plano final: **IHSROTULO** (rótulo con elipse sobre un grupo de tubos, con Ø en pulgadas y gasto en LPS), **IHSREAL** (tubería a grosor real con codos, tees, yees de 45° y reducciones, en capas *-REAL; se vuelve a correr después de cada cálculo) e **IHSDETALLE** (detalles tipo de `detalles/IHS-Detalles.dwg`: abra una vez `IHS-Detalles.dxf` y guárdelo como DWG). En la ventana de tubería, la casilla **Diámetro fijo** hace que el cálculo respete el diámetro puesto a mano.

Los cálculos rápidos (**IHSCALCAF**, **IHSCALCSAN**, **IHSCALCPLU** e **IHSCALCGAS**) siguen disponibles para revisar un ramal sin llamar al motor.

## 3. Qué reconoce el cálculo

| En el dibujo | En Instalaciones NTC |
|---|---|
| Tuberías A.F., A.C., R.A.C., A.N., A.J., A.P., gas L.P./natural y contra incendio | Sistemas af, ac (con retorno), san, pluv, gas y pci. La ventilación y el agua tratada no se calculan. |
| Salidas a mueble (WC, lavabo, regadera, fregadero, etc.) y aparatos de gas con su consumo | Muebles de tu catálogo. El calentador de agua y el de gas se unen en un solo mueble. |
| Tinaco, cisterna, hidroneumático, toma, descarga a red, cárcamo, pozo de absorción, tanque o cilindro, medidor de gas, bomba contra incendio | Fuentes |
| Válvulas, medidor, filtro, llave de gas, registros y pozos | Accesorios |
| Regulador de 1a etapa (R1), de 2a etapa (R2) y de dos etapas integrado (R1+2) | Regulador: alta regulada, baja, o etapa única (del tanque directo a baja) |
| Sube, baja y bajadas B.A.N., B.A.J. y B.A.P. | Columnas entre niveles: por su clave (SAF-1…) o, si no tienen, por su posición (a menos de 30 cm) |

Los materiales de IHS se traducen a las claves de tu catálogo; por ejemplo, CPVC pasa a cpvc, PP-R a ppr, PVC sanitario a pvc_san y PE-AL-PE a gas_mc. Los diámetros vuelven al plano en milímetros nominales (19, 25, 100…) y se rotulan según el formato elegido en IHSCONFIG.

**Tolerancias**: los extremos de las tuberías se unen si quedan a menos de 2 cm. Los muebles y símbolos se conectan a la tubería más cercana que esté a menos de 50 cm (es la distancia máxima de búsqueda: dos muebles pueden estar más juntos, cada uno se une a su tubo más cercano). Dibuja con referencia a objetos (Osnap) activa para que la red quede conectada.

## 3.1 Catálogos de equipos

La memoria elige la bomba por su curva, el tanque precargado, el control y el calentador comercial a partir de un catálogo. El de fábrica está en `motor\catalogos`. Trae bombas Pedrollo de superficie, sumergibles de pozo y de drenaje, el presurizador DAB ESYBOX, tanques Pedrollo y Altamira, los conjuntos armados HF y EASYPUMP, las estaciones de elevación SAR 40/250/550 y tamaños típicos de calentadores.

**Cómo elige.** En el símbolo de bomba, hidroneumático o cisterna (IHSSIMB o IHSBOMBA) escoges:

- **Control:** *Hidroneumatico* (presóstato y tanque por arranques/hora), *Easy* (control electrónico de presión y flujo tipo EASYPRESS: hasta 170 l/min, monofásica de hasta 2 HP, 10 bar; la versión de arranque sale de la altura del mueble más alto sobre el equipo) o *Variador* (presión constante: velocidad a gasto de diseño y a gasto mínimo, tanque de membrana chico).
- **Bomba:** de superficie o sumergible (pozo o cisterna). En pozo, la succión debe incluir el nivel dinámico.
- **Alimentación:** cualquiera, o solo monofásicas.

En el **cárcamo** escoges el agua (negras, grises, claras o trituradora) y si es de obra o una estación prefabricada **SAR**. La SAR es el cárcamo ya hecho: un depósito de polietileno con la bomba de drenaje y su flotador adentro.

**Tus propios modelos.** Copia el ejemplo de `motor\`, quítale `_EJEMPLO` al nombre, ábrelo en Excel y llena un renglón por modelo:

| Archivo | Columnas |
|---|---|
| `catalogo_bombas.csv` | marca; modelo; hp; fases; q_lmin; h_m; eta; npsh; uso. Los cuatro de curva son puntos de la ficha, separados con espacios y con el mismo número de puntos (q en l/min, h en m, η en %); eta y npsh pueden ir vacíos. fases: 1 = hay versión monofásica. uso: superficie (si va vacío), sumergible o drenaje negras / grises / claras / trituradora. |
| `catalogo_tanques.csv` | marca; modelo; galones; factor_aceptacion (0.30 o 30 %); p_max_bar y precarga_bar (opcionales) |
| `catalogo_calentadores.csv` | marca; modelo; tipo (deposito o paso); capacidad (L o l/min); gas (m³/h) |

Guárdalos en `%APPDATA%\IHS_Instalaciones`, que no se borra al reinstalar, o en la carpeta `motor\dist` del bundle. Un modelo con el mismo nombre que uno de fábrica lo reemplaza. Los de `motor\catalogos` se reemplazan al reinstalar: no los edites ahí.

## 4. Colores y escala de textos

- Las capas IHS se crean en **True Color (RGB)** para que salgan en color con monochrome.ctb. **IHSCOLORES** cambia las capas que ya existen (RGB o color índice).
- Si cambias la escala en IHSCONFIG, IHS ofrece ajustar los textos y símbolos ya dibujados.
- **Anotativos (en prueba):** actívalos en IHSCONFIG o con **IHSANOTATIVO**. En cada ventana del layout elige la escala «IHS 1:xx» que corresponde. Para un detalle a otra escala usa IHSANOTATIVO › Escala y selecciona lo que se ve en el detalle. Para que algo no salga a una escala (por ejemplo, que a 1:100 solo se vea lo general) usa IHSANOTATIVO › **Quitar escala**. Al activar anotativos IHS pone ANNOALLVISIBLE en 0 para que cada ventana muestre solo lo de su escala. Si cambiaste la escala y algunos textos o símbolos se quedaron chicos o grandes (montantes, bombas, coladeras), usa IHSANOTATIVO › **Ajustar**. Pruébalo primero en una copia del dibujo.

## 5. Archivos de notas personalizadas

Si junto al DWG o en la ruta de soporte existe `IHS_NOTAS_HID.txt` (o `_SAN`, `_PLU`, `_GAS`, `_GEN`), IHSNOTAS usa tus notas en lugar de las que trae el programa. Escribe una nota por línea.

## 6. Problemas comunes

- **«El motor no respondió»**: ejecuta IHSMOTOR y revisa la ruta. Para ver el error completo, ejecuta `motor\probar_puente.bat %TEMP%\ihs_red.json`.
- **Tuberías fuera de los marcos de planta**: amplía el marco con IHSNIVELES (opción Borrar y luego Nuevo) o mueve la tubería dentro.
- **Un mueble no se conectó**: revisa que la tubería llegue hasta el punto de inserción del símbolo, a menos de 50 cm.
