# IEL – Instalaciones Eléctricas en Baja Tensión para AutoCAD (v0.1, etapa 1)

Hecho para **AutoCAD 2027** y compatible desde AutoCAD 2017 (no funciona en LT). Es hermano de IHS: se instala aparte, tiene su propio menú (*IEL Eléctricas*) y sus comandos empiezan con **IEL**. Los dos pueden estar cargados a la vez.

## Instalación

1. Cierra AutoCAD, descomprime el zip y haz doble clic en **INSTALAR.bat**.
2. Abre AutoCAD y escribe **IEL** para el menú principal.
3. Si AutoCAD pregunta por IEL.lsp, elige **Cargar siempre**.

## Biblioteca de símbolos

`biblioteca\IEL-Simbolos.dxf` trae 39 bloques sacados de tus planos de Altillo 55 (contactos ss, SSL, GFCI, 220 V, en piso, cubierta, bajo losa; apagadores sencillo, 3 y 4 vías; luminarias L-01, L-04, L-05, TIRALED, botes, ventilador, extractor, fachada y jardín; centro de carga, interruptor de seguridad, varilla, cajas, TV/voz y datos). Se les quitó el desfase del punto base que traían algunos y las unidades, para que entren a la escala correcta.

- La primera vez que hace falta, IEL intenta guardarla como `IEL-Simbolos.dwg`. Si no puede, ábrela una vez en AutoCAD y guárdala como DWG en la misma carpeta.
- Al insertar, IEL usa primero el bloque si ya está en tu dibujo o plantilla, luego la biblioteca y, si no hay, un símbolo de respaldo sencillo (IEL_F_...).
- **IELBIBLIO** muestra los bloques de la biblioteca y permite escoger otra (tu propia biblioteca DWG).

## Flujo de la etapa 1

1. **IELCONFIG**: escala (1:75 por omisión), unidades, altura de texto, factor de símbolos, separador del circuito (TB**.**15), sistema y tensiones (1F-3H 220/127 V), datos del proyecto.
2. **IELCAPAS**: capas IE- (IE-NIL-LAMP, IE-NIL-ACCE, IE-NIL-CAJAS, IE-NCO-CONT, IE-FZA-EQUIPOS, IE-TABLEROS, IE-CANLZ-NORMAL…) en True Color.
3. **IELTABLERO**: clave (TA, TB…), sistema y de qué tablero se alimenta (TB desde TA). El último es el *tablero activo*.
4. **IELLUM**: escoges el tipo de luminaria, su potencia (se recuerda por tipo), tablero, circuito (opcional) y zona. Llena los atributos NOMBRE, ZONA y CTO de tus bloques.
5. **IELAPAG**: apagador con su zona (siguiente número, o *Igual* a otro para escalera) y seleccionas las luminarias que controla; toman la misma zona.
6. **IELSALIDA**: contactos, 220 V, persianas, equipos (con descripción y polos), voz y datos, cajas, varilla. El circuito sale como texto **TB.15** ligado al símbolo.
7. **IELDATOS**: cambia potencia, tablero, circuito, zona o descripción de varias salidas. **IELETQ** vuelve a escribir todas las etiquetas.
8. **IELRESUMEN**: salidas y W por tablero y circuito, y guarda `<dibujo>_circuitos.csv`.
9. **IELSIMBOLOGIA**: cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN para alumbrado, contactos o fuerza.

## Planos ya dibujados

**IELRECONOCER** da datos IEL a un plano hecho a mano: luminarias por su bloque o porque tienen atributos ZONA y CTO; apagadores por su ZONA; contactos y equipos por su bloque, tomando el texto de circuito más cercano (TB.15) a menos de 0.9 m; tableros solo si tienen cerca su letrero TABLERO "B". Selecciona solo las plantas: si eliges todo el modelo también cuenta los símbolos de las simbologías y detalles.

## Datos que guarda cada símbolo

En XDATA (aplicación IEL): TIPO, BLK, W, POL, TAB, CTO, ZONA, NOMBRE, DESC, ETQ (texto de circuito ligado). Los tableros: NOMBRE, SIS, ALIM, DESC.

## Desde Claude (MCP)

IEL tiene una API sin diálogos (`src/80_api.lsp`, comando **IELAPI**) que usa el MCP de AutoCAD: con IEL cargado, Claude puede poner tableros, luminarias, apagadores y salidas, armar circuitos (IELDATOS), reconocer planos, sacar el resumen y la simbología. Herramientas `iel_*` en `mcp-autocad/README.md`.

## Siguientes etapas

2. Armar circuitos seleccionando salidas, propuesta automática, numeración, balanceo de fases y cuadro de cargas como DU-01.
3. Cálculo con el motor de Cargas BT: calibre, ITM, caída, tierra, alimentadores, memoria.
4. Canalización, conductores por tramo y cédula de cableado.
5. Revisión NOM (210-52, 210-8, 210-12), unifilar dibujado, detalles.
