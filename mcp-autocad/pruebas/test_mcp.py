"""Pruebas sin AutoCAD: traducción a LISP, ida y vuelta de archivos y lista de herramientas.
Correr:  python -m pytest pruebas   (desde mcp-autocad/)"""
import asyncio
import json
import threading
import time

import pytest

from autocad_mcp import puente
from autocad_mcp.lisp import forma, lisp
from autocad_mcp import servidor


def test_lisp_basico():
    assert lisp(None) == "nil" and lisp(True) == "T" and lisp(3) == "3"
    assert lisp(5.0) == "5.0" and lisp(0.125) == "0.125" and lisp(1e-5) == "0.00001"
    assert lisp('a"b\\c') == '"a\\"b\\\\c"'
    assert lisp({"tramo": "RAM", "x": None}) == '(("tramo" . "RAM"))'
    assert lisp([[0, 0], [5.5, 3]]) == "((0 0) (5.5 3))"


def test_forma_solo_api():
    assert forma("ihs:api-version") == "(ihs:api-version)"
    with pytest.raises(ValueError):
        forma("command", "_BOX")


def test_tuberia_igual_a_la_probada_en_autocad():
    f = servidor._f_tuberia("AF", "CPVC", 19, [[0, 0], [5, 0], [5, 3]], tramo="RAM")
    assert f == '(ihs:api-tub "AF" "CPVC" "19" ((0.0 0.0) (5.0 0.0) (5.0 3.0)) (("tramo" . "RAM")))'


def test_ida_y_vuelta(tmp_path, monkeypatch):
    monkeypatch.setattr(puente, "CARPETA", tmp_path)

    def autocad_falso(cmd):
        assert cmd == "IHSAPI\n"
        txt = (tmp_path / "entrada.lsp").read_text(encoding="utf-8")
        rid = txt.split('"')[1]
        def responder():
            time.sleep(0.2)
            (tmp_path / "salida.json").write_text(
                json.dumps({"id": rid, "ok": True, "result": {"handle": "90C"}, "error": None, "avisos": []}),
                encoding="utf-8")
        threading.Thread(target=responder).start()

    r = puente.llamar("(ihs:api-version)", 5, enviar=autocad_falso)
    assert r["ok"] and r["result"]["handle"] == "90C"


def test_herramientas_publicadas():
    nombres = {t.name for t in asyncio.run(servidor.app.list_tools())}
    assert {"autocad_estado", "ihs_catalogo", "ihs_info", "ihs_tuberia", "ihs_mueble", "ihs_simbolo",
            "ihs_registro", "ihs_lote", "ihs_borrar", "ihs_modificar_tuberia", "autocad_leer_arquitectura", "ihs_rotulo", "ihs_rotulos",
            "ihs_borrar_rotulo", "ihs_quitar_etiquetas", "ihs_configurar", "ihs_calcular", "ihs_rotulos_equipo", "ihs_rotulo_equipo",
            "autocad_zoom_extension"} <= nombres


def test_lote_mueble_con_tipo_de_salida(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_lote([{"operacion": "mueble", "mueble": "LAV", "punto": [1, 2], "tipo": "AC"},
                       {"tipo": "tuberia", "sistema": "AF", "material": "CPVC", "diametro": "19",
                        "puntos": [[0, 0], [1, 0]]}])
    assert '(ihs:api-mueble "LAV" (1.0 2.0) (("tipo" . "AC")))' in capturado["f"]
    assert '(ihs:api-tub "AF"' in capturado["f"]


def test_modificar_tuberia():
    f = servidor._f_modificar("91F", vertices=[{"i": -1, "punto": [5, 2]}], conectadas=False)
    assert f == '(ihs:api-mover-tub "91F" (("vertices" (-1 (5.0 2.0))) ("conectadas" . "NO")))'
    f = servidor._f_modificar("91F", dx=0.5)
    assert f == '(ihs:api-mover-tub "91F" (("dx" . 0.5)))'
    f = servidor._f_modificar("91F", puntos=[[0, 0], [3, 0]], etiqueta=True)
    assert f == '(ihs:api-mover-tub "91F" (("puntos" (0.0 0.0) (3.0 0.0)) ("etq" . "T")))'
    assert servidor.ihs_modificar_tuberia("91F", puntos=[[0, 0], [1, 0]], dx=1)["ok"] is False


def test_leer_arquitectura(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.autocad_leer_arquitectura([30, 7], [37, 23], capas="*MURO*", solo_capas=True)
    assert capturado["f"] == ('(ihs:api-geom (("p1" 30.0 7.0) ("p2" 37.0 23.0) ("capas" . "*MURO*") '
                              '("solo_capas" . "T")))')


def test_rotulo():
    f = servidor._f_rotulo([32.2, 17], [32.6, 17], [33.5, 17.4])
    assert f == '(ihs:api-rotulo (32.2 17.0) (32.6 17.0) (33.5 17.4) ())'
    f = servidor._f_rotulo([0, 0], [1, 0], [2, 1], quitar_etiquetas=False)
    assert f.endswith('(("quitar_etq" . "NO")))')


def test_calcular_por_zona(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_calcular(seleccion=["90C", "917"], zona="Departamentos")
    assert '("seleccion" "90C" "917")' in capturado["f"] and '("zona" . "Departamentos")' in capturado["f"]


def test_rotulo_equipo(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_rotulo_equipo("28DC2", adoptar="1A2B", punto=[49.4, 22.0], borrar=["3C4D"])
    assert capturado["f"] == ('(ihs:api-equipo "28DC2" (("adoptar" . "1A2B") ("punto" 49.4 22.0) '
                              '("borrar" "3C4D")))')
