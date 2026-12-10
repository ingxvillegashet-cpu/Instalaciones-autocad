# API de IHS sin diálogos (src/80_api.lsp), v1.9

Sirve para que el MCP (o cualquier script) dibuje y calcule con IHS sin abrir ventanas ni hacer preguntas.
Todo lo que hace la API cabe en un solo paso de deshacer (U).

## Cómo se llama
1. Se escribe UNA forma LISP en `%TEMP%\ihs_api\entrada.lsp`, por ejemplo
   `("a1" (ihs:api-tub "AF" "CPVC" "19" ((0 0) (5 0) (5 3)) (("tramo" . "RAM"))))`
2. Se manda el comando `IHSAPI` a AutoCAD.
3. La respuesta queda en `%TEMP%\ihs_api\salida.json`:
   `{"id":"a1","ok":true,"result":{...},"error":null,"avisos":[...]}`

Desde LISP también se puede: `(ihs:api-ejecutar '(ihs:api-info nil))` devuelve el texto JSON.
Solo se ejecutan las funciones `ihs:api-*` de la lista; los argumentos son datos (APPLY, nunca EVAL).
Coordenadas en el SCU universal (WCS) y en unidades de dibujo; ángulos en grados.

## Funciones
| Función | Qué hace |
|---|---|
| `(ihs:api-version)` | versión, escala, unidades, motor encontrado |
| `(ihs:api-catalogo)` | sistemas, materiales, diámetros, tramos, trayectorias, muebles y símbolos válidos |
| `(ihs:api-info opts)` | tuberías, salidas, símbolos y registros del dibujo. opts: `puntos` T, `sistema` "AF". Las coladeras IHS_COLPL y rejillas IHS_REJILLA traen `area_m2` (null = sin capturar) |
| `(ihs:api-config alist)` | cambia la configuración del dibujo, p. ej. `(("ESC" . 50) ("UMC" . "PUB"))`. `("CALENER" . "ELE")`: calentadores eléctricos (el cálculo escoge primero el eléctrico; `"GAS"` por omisión) |
| `(ihs:api-tub sis mat dia pts opts)` | tubería como IHSTUB. opts: `pend` `via` `tramo` `clave` `etq` `flu` `giro` ("C"/"R") `cal` `fijo` |
| `(ihs:api-mueble abr pt opts)` | salida a mueble. opts: `tipo` (AF AC AFAC DES) `h` `id` `ang`; calentador `cal_tipo` `cal_cap`; toma para equipo `teq_desc` `teq_q` `teq_pmin` `teq_d` |
| `(ihs:api-simb nombre pt opts)` | símbolo como IHSSIMB. opts: `ang` `atts`; bombas `hp` `nbombas` `arreglo` `reserva` `hsucc` `bom`; montantes `num`; coladera o rejilla `area`; válvulas `vertical` |
| `(ihs:api-reg pt opts)` | registro sanitario. opts: `tipo` (C/K) `nt` `na` `med` ("60x80") `ang` `etq` (punto) |
| `(ihs:api-borrar handles)` | borra objetos IHS (solo IHS) por handle |
| `(ihs:api-mover-tub handle opts)` | cambia el trazo de una tubería y conserva handle y datos. opts: `puntos` ((x y) ...) o `vertices` ((i (x y)) ...; -1 = final) o `dx` `dy`; `conectadas` (T: arrastra los extremos de las tuberías del mismo sistema), `etq` `flu` (por omisión las que tenía), `giro` "R". Rehace etiquetas, flechas, tees y puntos de revisión |
| `(ihs:api-geom opts)` | solo lectura: segmentos [x1 y1 x2 y2 capa] de la arquitectura en la ventana `p1` `p2`, también dentro de bloques y xrefs. opts: `capas` (comodín), `solo_capas` T, `max` |
| `(ihs:api-polis opts)` | solo lectura: polilíneas completas (LWPOLYLINE y POLYLINE 2D) del espacio modelo, sin tuberías IHS ni xrefs: handle, capa, cerrada, `area_m2` (arcos incluidos), `perimetro_m`, `centro`, `caja`, `vertices` [x y bulge]. opts: `capas` (comodín), `p1` `p2` (ventana), `cerradas` (T), `vertices` (T), `max` (500) |
| `(ihs:api-simb-mod handle opts)` | cambia un símbolo IHS ya insertado sin borrarlo. opts: `area` (m2, solo IHS_COLPL o IHS_REJILLA), `atts` (("TAG" . "valor") ...) |
| `(ihs:api-tub-datos handle opts)` | cambia datos de una tubería sin moverla (mismo handle) y rehace etiquetas/flechas. opts: `pend` (%) o `ni` `nf` (niveles inicio/final, m), `dia`, `mat`, `fijo`, `tramo`, `clave` |
| `(ihs:api-reg-mod handle opts)` | cambia un registro ya puesto sin borrarlo (handle, punto, giro y número iguales) y rehace su etiqueta. opts: `nt` `na` (m), `med` ("50x70"), `tipo` (C/K), `limpiar` (T: borra etiquetas repetidas del mismo número a menos de 3 m) |
| `(ihs:api-areas-trib opts)` | áreas tributarias: una polilínea cerrada por coladera IHS_COLPL o rejilla IHS_REJILLA en la capa `capa` ("IP-AREA-TRIB"); punto en polígono por la inserción. Avisa polígonos sin coladera o con varias y coladeras fuera o en dos polígonos (esas no se asignan). opts: `aplicar` (T guarda las áreas), `intensidad` (mm/h) y `c` (0.95) para `q_lps` |
| `(ihs:api-rotulo p1 p2 p3 opts)` | rótulo de grupo como IHSROTULO (elipse p1-p2 atravesada, texto en p3). opts: `quitar_etq` (T) |
| `(ihs:api-rotulos nil)` / `(ihs:api-borrar-rotulo handles)` | lista / borra rótulos de grupo |
| `(ihs:api-quitar handles opts)` | quita etiquetas (`etq` T) y/o flechas (`flu`) de tuberías |
| `(ihs:api-equipos opts)` | rótulos de equipo (MText de bombas y calentadores): símbolos con su rótulo y MText huérfanos |
| `(ihs:api-equipo handle opts)` | rótulo de equipo de un símbolo: `adoptar` (MText huérfano pasa a ser el suyo), `punto` (lo mueve), `borrar` (huérfanos) |
| `(ihs:api-calcular opts)` | IHSCALCULAR de todo el dibujo. opts: `memoria` (T), `corregir_ids`, `actualizar_bombas`, `tabla_registros` (punto); por zona (como Seleccionar): `seleccion` (handles), `zona`, `uso`, `cantidad`, `dotacion`, `cisterna` |
| `(ihs:api-lote ((f1 ...) (f2 ...)))` | varias en un solo deshacer |

## Cambios fuera de 80_api.lsp
Solo `src/45_puente.lsp`, y solo cuando `*ihs-api*` es T (dentro de IHSAPI). Con los comandos normales IHS se comporta igual que antes:
- No pregunta Todo/Seleccionar (calcula todo el dibujo) ni si genera la memoria (opción `memoria`).
- Salidas con texto distinto de su ID: aviso en vez de ventana (`corregir_ids` decide).
- Bomba o calentador del proyecto: la primera opción del cálculo, sin ventana.
- Bomba menor que la requerida: aviso (`actualizar_bombas` decide).
- Informe del motor: va en `result.informe` en vez de la ventana.
- No pregunta si abre la memoria ni Instalaciones NTC.

Nada usa el modelador 3D.
