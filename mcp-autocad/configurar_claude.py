"""Agrega el servidor «autocad» a la configuración de la app de Claude (Windows), con respaldo.
Uso:  py -3 configurar_claude.py      (desde la carpeta mcp-autocad)"""
import json
import os
import shutil
import sys
from pathlib import Path

aqui = Path(__file__).resolve().parent
cfg = Path(os.environ["APPDATA"]) / "Claude" / "claude_desktop_config.json"
cfg.parent.mkdir(parents=True, exist_ok=True)
datos = {}
if cfg.exists():
    shutil.copy2(cfg, cfg.with_suffix(".json.bak"))
    datos = json.loads(cfg.read_text(encoding="utf-8") or "{}")
datos.setdefault("mcpServers", {})["autocad"] = {
    "command": sys.executable,
    "args": ["-m", "autocad_mcp"],
    "env": {"PYTHONPATH": str(aqui)},
}
cfg.write_text(json.dumps(datos, indent=2, ensure_ascii=False), encoding="utf-8")
print(f"Listo: servidor «autocad» agregado a {cfg}")
print("Cierre la app de Claude por completo (también desde la bandeja) y vuelva a abrirla.")
