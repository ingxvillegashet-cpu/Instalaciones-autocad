"""Cliente mínimo de la API de IHS (lo usará el MCP). Windows + AutoCAD abierto con IHS.lsp cargado.
Requiere: pip install pywin32

    from ihs_api_cliente import ihs
    print(ihs("ihs:api-version"))
    print(ihs("ihs:api-tub", "AF", "CPVC", "19", [(0, 0), (5, 0), (5, 3)], {"tramo": "RAM"}))
"""
import json, os, time, uuid
import win32com.client

DIR = os.path.join(os.environ["TEMP"], "ihs_api")


def lisp(v):
    """Valor de Python -> texto LISP (datos, nunca código)."""
    if v is None or v is False:
        return "nil"
    if v is True:
        return "T"
    if isinstance(v, (int, float)):
        return repr(float(v)) if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, dict):  # opciones -> ((\"clave\" . valor) ...)
        return "(" + " ".join(f"({lisp(k)} . {lisp(x)})" for k, x in v.items()) + ")"
    return "(" + " ".join(lisp(x) for x in v) + ")"


def ihs(funcion, *args, timeout=300):
    os.makedirs(DIR, exist_ok=True)
    fin, fout = os.path.join(DIR, "entrada.lsp"), os.path.join(DIR, "salida.json")
    if os.path.exists(fout):
        os.remove(fout)
    rid = uuid.uuid4().hex[:8]
    with open(fin, "w", encoding="utf-8") as f:
        f.write(f'("{rid}" ({funcion} {" ".join(lisp(a) for a in args)}))')
    acad = win32com.client.Dispatch("AutoCAD.Application")
    acad.ActiveDocument.SendCommand("IHSAPI\n")
    t0 = time.time()
    while time.time() - t0 < timeout:
        if os.path.exists(fout):
            with open(fout, encoding="utf-8") as f:
                r = json.load(f)
            if r.get("id") in (rid, None):
                return r
        time.sleep(0.2)
    raise TimeoutError("AutoCAD no respondió a IHSAPI")


if __name__ == "__main__":
    print(json.dumps(ihs("ihs:api-version"), indent=2, ensure_ascii=False))
