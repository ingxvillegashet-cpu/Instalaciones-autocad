# MCP para AutoCAD (v0.2.4)

Servidor MCP para que Claude dibuje y calcule en el AutoCAD 2027 de XAVIER: **instalaciones con IHS**
(hidráulica, sanitaria, pluvial y gas, API `../ihs/src/80_api.lsp`) y **eléctricas con IEL** (desde la 0.2.0,
API `../electrica/src/80_api.lsp`). Después se agrega estructura.

Nada usa el modelador 3D.

## Cómo funciona
Claude llama una herramienta → el servidor escribe la petición en `%TEMP%\ihs_api\entrada.lsp` → manda
`IHSAPI` a AutoCAD por COM → IHS dibuja o calcula → el servidor lee `%TEMP%\ihs_api\salida.json` y se lo
regresa a Claude. Todo lo de una llamada se deshace con un solo `U`. Las herramientas `iel_*` hacen lo mismo con
`%TEMP%\iel_api\` y el comando `IELAPI` (IEL tiene que estar cargado).

## Herramientas
| Herramienta | Qué hace |
|---|---|
| `autocad_estado` | dibujo abierto, escala, unidades, motor, versión |
| `ihs_catalogo` | sistemas, materiales, diámetros, tramos, muebles y símbolos válidos |
| `ihs_info` | lo que ya hay dibujado de IHS |
| `ihs_tuberia` | tubería (como IHSTUB) |
| `ihs_mueble` | salida a mueble, calentador o toma para equipo |
| `ihs_simbolo` | símbolos, bombas, montantes, coladeras |
| `ihs_registro` | registro sanitario (como IHSREG) |
| `ihs_lote` | varias piezas en un solo deshacer |
| `ihs_modificar_tuberia` | acomoda una tubería existente (trazo nuevo, mover vértices o desplazar) sin perder sus datos; estira las que llegan a ella |
| `autocad_leer_arquitectura` | solo lectura: líneas de muros/ejes en una ventana (también dentro de xrefs y bloques) |
| `autocad_leer_polilineas` | solo lectura: polilíneas completas del dibujo por capa (área en m², perímetro, centroide, vértices con bulge) |
| `ihs_modificar_simbolo` | cambia el área de una coladera pluvial o los atributos de un símbolo sin borrarlo |
| `ihs_datos_tuberia` | cambia pendiente (en % o con niveles de inicio y final), diámetro, material o «fijo» de una tubería sin moverla |
| `ihs_modificar_registro` | cambia N.T., N.A., medida o tipo de un registro ya puesto y rehace su etiqueta |
| `ihs_areas_tributarias` | asigna a cada coladera pluvial el área de la polilínea cerrada que la contiene (capa IP-AREA-TRIB); primero solo revisa |
| `ihs_rotulo` / `ihs_rotulos` / `ihs_borrar_rotulo` | rótulo de grupo con elipse (como IHSROTULO), lista y borra |
| `ihs_quitar_etiquetas` | quita etiquetas sueltas o flechas de tuberías |
| `ihs_rotulos_equipo` / `ihs_rotulo_equipo` | lista y arregla los rótulos de equipo de bombas y calentadores (duplicados, posición) |
| `ihs_borrar` | borra objetos de IHS por handle |
| `ihs_configurar` | escala, unidades y demás configuración del dibujo |
| `ihs_calcular` | IHSCALCULAR completo, con memoria Word y .hidro |
| `autocad_zoom_extension` | zoom extensión |

### Eléctrica (IEL)
| Herramienta | Qué hace |
|---|---|
| `iel_estado` / `iel_catalogo` | versión, escala, sistema, tableros; tipos de salida, apagadores, luminarias y sistemas válidos |
| `iel_info` | solo lectura: tableros y salidas con su W, tablero, circuito y zona (filtros por ventana, categoría, tablero) |
| `iel_configurar` | escala, unidades, altura de texto, sistema, tensiones, datos del proyecto, tablero activo |
| `iel_tablero` | tablero / centro de carga con su letrero (como IELTABLERO) |
| `iel_salida` | contactos, 220 V, equipos, voz y datos, cajas, varilla (como IELSALIDA) |
| `iel_luminaria` | luminaria con W, circuito y zona (como IELLUM) |
| `iel_apagador` | apagador con su zona y las luminarias que controla (como IELAPAG) |
| `iel_datos` | cambia W, tablero, circuito, zona, descripción de varias salidas (como IELDATOS) |
| `iel_mover` / `iel_borrar` | mueve o gira un símbolo con su etiqueta; borra símbolos con su etiqueta |
| `iel_reconocer` | da datos IEL a un plano hecho a mano (como IELRECONOCER) |
| `iel_resumen` / `iel_etiquetas` / `iel_simbologia` | resumen por circuito (y CSV), rehace etiquetas TB.15, cuadro de simbología |
| `iel_canalizacion` | tubería conduit (LOSA/PISO, diámetro, circuitos, cables; curvas con radio NOM o en arco) con su etiqueta |
| `iel_canalizaciones_info` / `iel_modificar_canalizacion` | leer tuberías dibujadas y cambiarlas sin redibujar (conserva el handle) |
| `iel_borrar_entidades` | limpiar por handles o por capas en una ventana, también lo que no es IEL (`contar=True` primero) |
| `iel_tablero_ref` | el mismo tablero en otra planta, solo como referencia gráfica |
| `iel_centrar_bloques` | punto base de apagadores, control de ventilador y fotocelda al centro de su círculo |
| `iel_tiro` | tubería que sube o baja entre plantas (p. ej. a la azotea, para minisplits) |
| `iel_anotativo` | textos IEL anotativos: convertir lo dibujado, agregar escala o desactivar |
| `iel_lote` | varias piezas eléctricas en un solo deshacer |
| `autocad_insertar_archivo` | mete un DXF/DWG (cuadro de cargas, unifilar, detalle) explotado y con sus capas |

Desde la 0.2.1 (IEL 0.3.0, API 1.1). Para actualizar: Pull, cerrar AutoCAD, `electrica\INSTALAR.bat` y reiniciar Claude.

## Instalación (una vez)
1. IHS instalado desde este repositorio (`ihs\INSTALAR.bat`), con AutoCAD abierto y un dibujo.
2. Doble clic en `mcp-autocad\INSTALAR_MCP.bat`: instala `mcp` y `pywin32` y agrega el servidor «autocad» a la
   configuración de la app de Claude (deja respaldo `claude_desktop_config.json.bak`).
3. Cierre la app de Claude por completo y ábrala. En una conversación nueva, en el menú de herramientas debe
   aparecer **autocad**.
4. Prueba: pida «¿Qué dibujo tengo abierto en AutoCAD?» (usa `autocad_estado`).

## Pruebas sin AutoCAD
```
pip install mcp pytest
python -m pytest pruebas      (desde mcp-autocad/)
```
