# MCP para AutoCAD (v0.1.0)

Servidor MCP para que Claude dibuje y calcule en el AutoCAD 2027 de XAVIER. Esta primera versión cubre
**instalaciones con IHS** (hidráulica, sanitaria, pluvial y gas) a través de su API sin diálogos
(`../ihs/src/80_api.lsp`). Después se agregan IEL (eléctrica) y estructura.

Nada usa el modelador 3D.

## Cómo funciona
Claude llama una herramienta → el servidor escribe la petición en `%TEMP%\ihs_api\entrada.lsp` → manda
`IHSAPI` a AutoCAD por COM → IHS dibuja o calcula → el servidor lee `%TEMP%\ihs_api\salida.json` y se lo
regresa a Claude. Todo lo de una llamada se deshace con un solo `U`.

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
