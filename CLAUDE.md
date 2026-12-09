# Instalaciones y estructura en AutoCAD

Repositorio único de los programas y estándares de dibujo de XAVIER, para que todos los proyectos de Claude
trabajen sobre el mismo código.

| Carpeta | Qué hay |
|---|---|
| `ihs/` | IHS v2.2.0: hidrosanitaria, pluvial y gas (AutoLISP) + motor Instalaciones NTC (Python). Incluye la API sin diálogos `src/80_api.lsp` (ver `ihs/api/LEEME_API.md`). |
| `electrica/` | IEL v0.6.1: instalaciones eléctricas en baja tensión (AutoLISP/DCL): salidas, luminarias, apagadores, tableros, canalizaciones, reconocimiento de planos, resumen y simbología. Incluye la API sin diálogos `src/80_api.lsp` (comando IELAPI). Ver `electrica/LEEME.md`. |
| `mcp-autocad/` | Servidor MCP v0.2.4 para que Claude controle AutoCAD 2027: instalaciones con IHS (`ihs_*`) y eléctricas con IEL (`iel_*`) (ver `mcp-autocad/README.md`). |
| `estructural/` | Plantilla estructural GV2B (DXF para guardar como .dwt) y el script que la genera. |

## Reglas para todos los proyectos
- **Antes de dibujar o calcular en una obra, leer `ESTANDARES.md`:** las reglas de dibujo y cálculo que XAVIER
  ya decidió (trazo de tuberías, rótulos, bombas, calentadores, estructural).
- **Nada del modelador 3D (ACIS/ASM):** en el AutoCAD de XAVIER truena. Sin 3DSOLID, REGION, BODY, SURFACE;
  sin BOX, CYLINDER, EXTRUDE, PRESSPULL, REVOLVE, SWEEP, LOFT, UNION/SUBTRACT/INTERSECT, REGION, SLICE,
  SECTION, MASSPROP ni BOUNDARY como región.
- **IHS:** el código fuente está en `ihs/src/`. `IHS.lsp` se genera con `python ihs/tools/build.py`
  (no se edita a mano) y se revisa con `python ihs/tools/lint.py ihs/IHS.lsp`. Después de cambiar `src/`,
  compilar y subir también el `IHS.lsp` nuevo.
- **IEL:** igual que IHS. El código fuente está en `electrica/src/`. `IEL.lsp` se genera con
  `python electrica/tools/build.py` (no se edita a mano) y se revisa con `python electrica/tools/lint.py electrica/IEL.lsp`.
  Después de cambiar `src/`, compilar y subir también el `IEL.lsp` nuevo.
- Cada cambio va en una rama con pull request; XAVIER lo aprueba y lo une a `main`.
- Idioma: español.
- **MCP:** `mcp-autocad/` (Python). Solo llama a las APIs sin diálogos de cada programa (`ihs:api-*`, `iel:api-*`); no manda
  comandos sueltos de AutoCAD salvo zoom. Pruebas: `python -m pytest pruebas` desde `mcp-autocad/`.
