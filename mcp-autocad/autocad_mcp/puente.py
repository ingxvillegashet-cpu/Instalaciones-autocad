"""Comunicación con AutoCAD: escribe la petición, manda IHSAPI o IELAPI por COM y lee la respuesta JSON.

Intercambio en %TEMP%\\ihs_api\\ (IHS) o %TEMP%\\iel_api\\ (IEL eléctrica): entrada.lsp -> salida.json.
Nada de esto usa el modelador 3D.
"""
from __future__ import annotations

import json
import os
import tempfile
import time
import uuid
from pathlib import Path
from typing import Any, Callable

TEMP = Path(os.environ.get("TEMP") or tempfile.gettempdir())
CARPETA = TEMP / "ihs_api"          # IHS (comando IHSAPI)
CARPETA_IEL = TEMP / "iel_api"      # IEL eléctrica (comando IELAPI)
RPC_E_CALL_REJECTED = -2147418111


class ErrorAutoCAD(RuntimeError):
    pass


def _acad():
    try:
        import pythoncom  # type: ignore
        import win32com.client  # type: ignore
    except ImportError as e:  # fuera de Windows
        raise ErrorAutoCAD("Falta pywin32 (pip install pywin32) o no es Windows.") from e
    # El servidor MCP atiende cada herramienta en un hilo de trabajo distinto: COM debe iniciarse en cada
    # hilo antes de usarse (si no, GetActiveObject falla con «CoInitialize has not been called»).
    try:
        pythoncom.CoInitialize()
    except pythoncom.com_error:
        pass
    ultimo = None
    for progid in ("AutoCAD.Application", "AutoCAD.Application.26"):
        try:
            return win32com.client.GetActiveObject(progid)
        except Exception as e:
            ultimo = e
    raise ErrorAutoCAD(f"AutoCAD no está abierto o no responde por COM ({ultimo}).")


def _reintentar(fn: Callable[[], Any], intentos: int = 40) -> Any:
    """AutoCAD rechaza llamadas COM mientras está ocupado: se reintenta unos segundos."""
    ultimo = None
    for _ in range(intentos):
        try:
            return fn()
        except Exception as e:  # pywintypes.com_error
            ultimo = e
            if getattr(e, "hresult", None) == RPC_E_CALL_REJECTED or "rejected" in str(e).lower():
                time.sleep(0.25)
                continue
            raise
    raise ErrorAutoCAD(f"AutoCAD está ocupado: {ultimo}")


def documento():
    acad = _acad()
    doc = _reintentar(lambda: acad.ActiveDocument)
    if doc is None:
        raise ErrorAutoCAD("No hay un dibujo abierto en AutoCAD.")
    return doc


def enviar_comando(texto: str) -> None:
    """Manda texto a la línea de comandos. Cancela antes cualquier comando a medias."""
    doc = documento()
    if _reintentar(lambda: doc.GetVariable("CMDACTIVE")) != 0:
        _reintentar(lambda: doc.SendCommand("\x03\x03"))
        time.sleep(0.2)
    _reintentar(lambda: doc.SendCommand(texto))


def llamar(forma_lisp: str, espera_s: float = 90.0, enviar: Callable[[str], None] | None = None) -> dict:
    """Ejecuta una forma de la API de IHS (ihs:api-*) o de IEL (iel:api-*) y devuelve el JSON de respuesta.

    enviar: para pruebas; por omisión manda IHSAPI / IELAPI a AutoCAD por COM.
    """
    iel = forma_lisp.lstrip("(").startswith("iel:api-")
    carpeta, comando = (CARPETA_IEL, "IELAPI") if iel else (CARPETA, "IHSAPI")
    carpeta.mkdir(parents=True, exist_ok=True)
    fin, fout = carpeta / "entrada.lsp", carpeta / "salida.json"
    if fout.exists():
        fout.unlink()
    rid = uuid.uuid4().hex[:10]
    tmp = carpeta / "entrada.tmp"
    tmp.write_text(f'("{rid}" {forma_lisp})', encoding="utf-8")
    os.replace(tmp, fin)
    (enviar or enviar_comando)(comando + "\n")
    t0 = time.time()
    while time.time() - t0 < espera_s:
        if fout.exists():
            try:
                r = json.loads(fout.read_text(encoding="utf-8"))
            except (json.JSONDecodeError, OSError):
                time.sleep(0.1)
                continue
            if r.get("id") in (rid, None):
                return r
        time.sleep(0.15)
    prog = "IEL" if iel else "IHS"
    raise ErrorAutoCAD(
        f"AutoCAD no respondió a {comando}. Revise que {prog} esté cargado (escriba {comando} en AutoCAD) "
        "y que no haya un cuadro de diálogo abierto."
    )
