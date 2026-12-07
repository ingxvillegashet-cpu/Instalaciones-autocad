"""Agrega el servidor «autocad» a la configuración de la app de Claude (Windows), con respaldo.
Uso:  py -3 configurar_claude.py      (desde la carpeta mcp-autocad)

La app guarda su configuración en lugares distintos según la versión:
  %APPDATA%\\Claude\\claude_desktop_config.json                         (clásica)
  %LOCALAPPDATA%\\Claude-Data\\<perfil>\\claude_desktop_config.json        (versiones nuevas)
  %LOCALAPPDATA%\\Packages\\Claude_*\\LocalCache\\Roaming\\Claude\\...      (Microsoft Store)
Se actualiza cada archivo que exista; solo se cambia "mcpServers" -> "autocad", lo demás queda igual."""
import json
import os
import shutil
import sys
from pathlib import Path

aqui = Path(__file__).resolve().parent
appdata = Path(os.environ.get("APPDATA", ""))
local = Path(os.environ.get("LOCALAPPDATA", ""))

candidatos = [appdata / "Claude" / "claude_desktop_config.json"]
candidatos += sorted((local / "Claude-Data").glob("*/claude_desktop_config.json"))
candidatos += sorted((local / "Packages").glob("Claude_*/LocalCache/Roaming/Claude/claude_desktop_config.json"))
existentes = [c for c in dict.fromkeys(candidatos) if c.exists()]
if not existentes:
    existentes = [candidatos[0]]

entrada = {
    "command": sys.executable,
    "args": ["-m", "autocad_mcp"],
    "env": {"PYTHONPATH": str(aqui)},
}

for cfg in existentes:
    cfg.parent.mkdir(parents=True, exist_ok=True)
    datos = {}
    if cfg.exists():
        texto = cfg.read_text(encoding="utf-8-sig").strip()
        try:
            datos = json.loads(texto) if texto else {}
        except json.JSONDecodeError as e:
            print(f"AVISO: no se modificó {cfg}: no es JSON válido ({e}).")
            continue
        shutil.copy2(cfg, cfg.with_name(cfg.name + ".bak"))
    datos.setdefault("mcpServers", {})["autocad"] = entrada
    cfg.write_text(json.dumps(datos, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"Listo: servidor «autocad» agregado a {cfg}")

print("Cierre la app de Claude por completo (también desde la bandeja) y vuelva a abrirla.")
