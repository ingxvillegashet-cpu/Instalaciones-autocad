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


def test_herramientas_areas_tributarias():
    nombres = {t.name for t in asyncio.run(servidor.app.list_tools())}
    assert {"autocad_leer_polilineas", "ihs_modificar_simbolo", "ihs_areas_tributarias"} <= nombres


def test_leer_polilineas(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.autocad_leer_polilineas("IP-AREA-TRIB")
    assert capturado["f"] == '(ihs:api-polis (("capas" . "IP-AREA-TRIB")))'
    capturado.clear()
    servidor.autocad_leer_polilineas("*AREA*", p1=[380, 5], p2=[400, 30], cerradas=False, vertices=False)
    assert capturado["f"] == ('(ihs:api-polis (("capas" . "*AREA*") ("p1" 380.0 5.0) ("p2" 400.0 30.0) '
                              '("cerradas" . "NO") ("vertices" . "NO")))')
    assert servidor.autocad_leer_polilineas(p1=[0, 0])["ok"] is False


def test_modificar_simbolo(monkeypatch):
    assert servidor._f_modificar_simbolo("2A1F", area=71) == '(ihs:api-simb-mod "2A1F" (("area" . 71.0)))'
    assert (servidor._f_modificar_simbolo("2A1F", atributos={"NUM": "BAP-2"})
            == '(ihs:api-simb-mod "2A1F" (("atts" . (("NUM" . "BAP-2")))))')
    assert servidor.ihs_modificar_simbolo("2A1F")["ok"] is False
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_lote([{"operacion": "modificar_simbolo", "handle": "2A1F", "area": 71.0}])
    assert capturado["f"] == '(ihs:api-lote ((ihs:api-simb-mod "2A1F" (("area" . 71.0)))))'


def test_areas_tributarias(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_areas_tributarias()
    assert capturado["f"] == '(ihs:api-areas-trib (("capa" . "IP-AREA-TRIB")))'
    capturado.clear()
    servidor.ihs_areas_tributarias(aplicar=True, intensidad=133)
    assert capturado["f"] == '(ihs:api-areas-trib (("capa" . "IP-AREA-TRIB") ("aplicar" . "T") ("intensidad" . 133)))'


def test_modificar_registro(monkeypatch):
    assert (servidor._f_modificar_registro("1185", na=-0.42)
            == '(ihs:api-reg-mod "1185" (("na" . -0.42)))')
    assert (servidor._f_modificar_registro("1185", nt=-0.1, medida="50x70", tipo="K", limpiar=True)
            == '(ihs:api-reg-mod "1185" (("nt" . -0.1) ("med" . "50x70") ("tipo" . "K") ("limpiar" . "T")))')
    assert servidor.ihs_modificar_registro("1185")["ok"] is False
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_lote([{"operacion": "modificar_registro", "handle": "1185", "na": -0.42, "limpiar": True}])
    assert capturado["f"] == '(ihs:api-lote ((ihs:api-reg-mod "1185" (("na" . -0.42) ("limpiar" . "T")))))'
    nombres = {t.name for t in asyncio.run(servidor.app.list_tools())}
    assert "ihs_modificar_registro" in nombres


def test_datos_tuberia(monkeypatch):
    assert (servidor._f_datos_tuberia("E7A", nivel_inicio=-0.15, nivel_final=-0.35)
            == '(ihs:api-tub-datos "E7A" (("ni" . -0.15) ("nf" . -0.35)))')
    assert (servidor._f_datos_tuberia("F60", pendiente=0.5, diametro=200, fijo=True)
            == '(ihs:api-tub-datos "F60" (("pend" . 0.5) ("dia" . "200") ("fijo" . "T")))')
    assert servidor.ihs_datos_tuberia("E7A")["ok"] is False
    assert servidor.ihs_datos_tuberia("E7A", nivel_inicio=-0.15)["ok"] is False
    assert servidor.ihs_datos_tuberia("E7A", pendiente=1, nivel_inicio=-0.1, nivel_final=-0.2)["ok"] is False
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.ihs_lote([{"operacion": "datos_tuberia", "handle": "E9A", "nivel_inicio": -0.15, "nivel_final": -0.27}])
    assert capturado["f"] == '(ihs:api-lote ((ihs:api-tub-datos "E9A" (("ni" . -0.15) ("nf" . -0.27)))))'
    assert "ihs_datos_tuberia" in {t.name for t in asyncio.run(servidor.app.list_tools())}


# ---------------------------------------------------------------- eléctrica (IEL)
def test_forma_iel_permitida():
    assert forma("iel:api-version") == "(iel:api-version)"
    with pytest.raises(ValueError):
        forma("iel:otra")


def test_ida_y_vuelta_iel_usa_ielapi(tmp_path, monkeypatch):
    monkeypatch.setattr(puente, "CARPETA_IEL", tmp_path)

    def autocad_falso(cmd):
        assert cmd == "IELAPI\n"
        txt = (tmp_path / "entrada.lsp").read_text(encoding="utf-8")
        assert "(iel:api-version)" in txt
        rid = txt.split('"')[1]
        (tmp_path / "salida.json").write_text(json.dumps({"id": rid, "ok": True, "result": {"iel": "0.2.0"}}),
                                              encoding="utf-8")

    r = puente.llamar("(iel:api-version)", 5, enviar=autocad_falso)
    assert r["ok"] and r["result"]["iel"] == "0.2.0"


def test_herramientas_iel_publicadas():
    nombres = {t.name for t in asyncio.run(servidor.app.list_tools())}
    assert {"iel_estado", "iel_catalogo", "iel_info", "iel_configurar", "iel_tablero", "iel_salida",
            "iel_luminaria", "iel_apagador", "iel_datos", "iel_mover", "iel_borrar", "iel_reconocer",
            "iel_resumen", "iel_etiquetas", "iel_simbologia", "iel_lote"} <= nombres


def test_formas_iel():
    assert servidor._f_iel_salida("CONT", [2, 4], tablero="TB", circuito=15) == \
        '(iel:api-salida "CONT" (2.0 4.0) (("tablero" . "TB") ("circuito" . "15")))'
    assert servidor._f_iel_luminaria("L-01", [1, 1], w=10, zona=3) == \
        '(iel:api-lum "L-01" (1.0 1.0) (("w" . 10.0) ("zona" . "3")))'
    assert servidor._f_iel_apagador("APAG1", [0, 0], luminarias=["2A1", "2A5"]) == \
        '(iel:api-apag "APAG1" (0.0 0.0) (("luminarias" "2A1" "2A5")))'
    assert servidor._f_iel_tablero([5, 5], clave="TB", activo=False) == \
        '(iel:api-tablero (5.0 5.0) (("clave" . "TB") ("activo" . "NO")))'
    assert servidor._f_iel_datos(["2A1"], circuito="3") == '(iel:api-datos ("2A1") (("circuito" . "3")))'
    assert servidor._f_iel_mover("2A1", dx=0.3) == '(iel:api-mover "2A1" (("dx" . 0.3)))'


def test_iel_lote_y_validaciones(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, s=90: capturado.setdefault("f", f) and {"ok": True})
    servidor.iel_lote([{"operacion": "tablero", "punto": [0, 0], "clave": "TA"},
                       {"operacion": "salida", "tipo": "CONT", "punto": [1, 0], "circuito": "1"}])
    assert capturado["f"].startswith("(iel:api-lote ((iel:api-tablero (0.0 0.0)")
    assert '(iel:api-salida "CONT" (1.0 0.0) (("circuito" . "1")))' in capturado["f"]
    assert servidor.iel_lote([{"operacion": "tuberia"}])["ok"] is False
    assert servidor.iel_datos(["2A1"])["ok"] is False
    assert servidor.iel_mover("2A1", punto=[0, 0], dx=1)["ok"] is False
    assert servidor.iel_info(p1=[0, 0])["ok"] is False


def test_formas_canalizacion():
    f = servidor._f_iel_canalizacion([[0, 0], [2, 0], [2, 3]], "PISO", 21, ["TA.3", "TA.5"], "2-12, 1-12d")
    assert f.startswith('(iel:api-canal ((0.0 0.0) (2.0 0.0) (2.0 3.0)) (("tipo" . "PISO") ("diametro" . 21) '
                        '("circuitos" "TA.3" "TA.5") ("cables" . "2-12, 1-12d") ("curvas" . "RADIO")')
    assert '("etiqueta" . "T")' in f
    f = servidor._f_iel_canalizacion([[0, 0], [1, 1]], curvas="ARCO", bulge=0.3, etiqueta=False)
    assert '("bulge" . 0.3)' in f and '("etiqueta" . "NO")' in f
    f = servidor._f_iel_modificar_canalizacion("2B1", puntos=[[0, 0], [5, 0]], diametro=27)
    assert f == '(iel:api-mod-canal "2B1" (("diametro" . 27) ("puntos" (0.0 0.0) (5.0 0.0))))'
    assert servidor._f_iel_tablero_ref("TA", [1, 2]) == '(iel:api-tablero-ref "TA" (1.0 2.0) ())'


def test_validaciones_canalizacion_y_borrado(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, *a: capturado.setdefault("f", f) and {"ok": True})
    assert servidor.iel_canalizacion([[0, 0]])["ok"] is False
    assert servidor.iel_borrar_entidades()["ok"] is False
    assert servidor.iel_borrar_entidades(capas="IE-CANLZ-NORMAL")["ok"] is False
    assert servidor.iel_modificar_canalizacion("2B1", puntos=[[0, 0], [1, 0]], dx=1)["ok"] is False
    servidor.iel_borrar_entidades(capas=["IE-CANLZ-NORMAL", "IE-*-TEXT"], p1=[0, 0], p2=[10, 10], contar=True)
    assert capturado["f"] == ('(iel:api-borrar-ent (("capas" . "IE-CANLZ-NORMAL,IE-*-TEXT") ("p1" 0.0 0.0) '
                              '("p2" 10.0 10.0) ("modo" . "DENTRO") ("contar" . "T")))')


def test_herramientas_canalizacion_publicadas():
    nombres = {t.name for t in asyncio.run(servidor.app.list_tools())}
    assert {"iel_canalizacion", "iel_canalizaciones_info", "iel_modificar_canalizacion", "iel_borrar_entidades",
            "iel_tablero_ref", "iel_centrar_bloques"} <= nombres


def test_canalizacion_diametro_auto():
    f = servidor._f_iel_canalizacion([[0, 0], [1, 0]], diametro="auto", cables="2-12, 1-12d")
    assert '("diametro" . "AUTO")' in f and '("cables" . "2-12, 1-12d")' in f


def test_tiro():
    f = servidor._f_iel_tiro([3, 4], "sube", "A AZOTEA", "TA.14-16", "4-12, 1-12d")
    assert f.startswith('(iel:api-tiro (3.0 4.0) (("circuitos" . "TA.14-16") ("cables" . "4-12, 1-12d") '
                        '("sentido" . "SUBE") ("destino" . "A AZOTEA")')
    assert servidor.iel_tiro()["ok"] is False
    assert "tiro" in servidor._LOTE_IEL


def test_insertar_archivo(monkeypatch):
    capturado = {}
    monkeypatch.setattr(servidor, "_ejecutar", lambda f, *a: capturado.setdefault("f", f) and {"ok": True})
    assert servidor.autocad_insertar_archivo("D:\\x\\cuadro.pdf", [0, 0])["ok"] is False
    servidor.autocad_insertar_archivo("D:\\Obra\\cuadro.dxf", [10, 5])
    assert capturado["f"] == '(iel:api-insertar-archivo "D:\\\\Obra\\\\cuadro.dxf" (10.0 5.0) (("escala" . 1.0)))'
