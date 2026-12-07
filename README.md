# Instalaciones y estructura en AutoCAD

Repositorio único de los programas y estándares de dibujo de XAVIER, para que todos los proyectos de Claude
trabajen sobre el mismo código.

| Carpeta | Qué hay |
|---|---|
| `ihs/` | IHS v2.2.0: hidrosanitaria, pluvial y gas (AutoLISP) + motor Instalaciones NTC (Python). Incluye la API sin diálogos `src/80_api.lsp` (ver `ihs/api/LEEME_API.md`). |
| `electrica/` | Programa de instalaciones eléctricas (pendiente de subir). |
| `mcp-autocad/` | Servidor MCP para que Claude controle AutoCAD 2027 (en desarrollo). |
| `estructural/` | Plantilla estructural GV2B (DXF para guardar como .dwt) y el script que la genera. |

## Reglas para todos los proyectos
- **Nada del modelador 3D (ACIS/ASM):** en el AutoCAD de XAVIER truena. Sin 3DSOLID, REGION, BODY, SURFACE;
  sin BOX, CYLINDER, EXTRUDE, PRESSPULL, REVOLVE, SWEEP, LOFT, UNION/SUBTRACT/INTERSECT, REGION, SLICE,
  SECTION, MASSPROP ni BOUNDARY como región.
- **IHS:** el código fuente está en `ihs/src/`. `IHS.lsp` se genera con `python ihs/tools/build.py`
  (no se edita a mano) y se revisa con `python ihs/tools/lint.py ihs/IHS.lsp`. Después de cambiar `src/`,
  compilar y subir también el `IHS.lsp` nuevo.
- Cada cambio va en una rama con pull request; XAVIER lo aprueba y lo une a `main`.
- Idioma: español.
