# -*- coding: utf-8 -*-
"""Puente AutoCAD (IHS.lsp) <-> motor de cálculo Instalaciones NTC, sin ventanas.

Uso:  python ihs_puente.py entrada.json salida.txt [memoria.docx] [proyecto.hidro] [utf8|ansi]

entrada.json lo escribe el comando IHSCALCULAR de AutoCAD con la red dibujada (coordenadas en metros,
y hacia arriba como en AutoCAD). El puente arma el proyecto igual que «Importar desde DXF» de la aplicación,
ejecuta calculos.calcular_todo y escribe salida.txt (texto separado por |, Windows-1252) que AutoCAD lee
para poner diámetros, etiquetas, registros y mensajes. Opcional: memoria Word y archivo .hidro para abrir la
misma red en Instalaciones NTC.
"""
import json
import math
import os
import sys
import traceback

AQUI = os.path.dirname(os.path.abspath(sys.executable if getattr(sys, "frozen", False) else __file__))
sys.path.insert(0, AQUI)

import catalogos as K          # noqa: E402
import calculos as C           # noqa: E402
from modelo import Proyecto, proyecto_nuevo, dist_punto_segmento  # noqa: E402


# ------------------------------------------------- materiales y diámetros IHS --
# IHS (AutoCAD) guarda el nombre del material y el diámetro nominal en mm («19», «100»).
PULG_MM = {"3/8": 9, "1/2": 13, "3/4": 19, "1": 25, "1 1/4": 32, "1 1/2": 38, "2": 50, "2 1/2": 64,
           "3": 75, "3 1/2": 89, "4": 100, "6": 150, "8": 200, "10": 250, "12": 300, "15": 380, "18": 450}
PPR_EXT = {20: 13, 25: 19, 32: 25, 40: 32, 50: 38, 63: 50, 75: 64, 90: 75, 110: 100, 160: 150}
_MAPA_MAT = [("PP-R CONTRA", "ppr_pci"), ("PP-R", "ppr"), ("PEX COFLEX", "coflex_pex"), ("COFLEX PRO AGUA", "coflex_pex"), ("PEX", "pexa"), ("CPVC", "cpvc"),
             ("COBRE TIPO M", "cu_m"), ("COBRE", "cu_l"), ("PVC HIDR", "pvc_hid"), ("GALVANIZADO", "acero40"),
             ("ACERO", "acero40"), ("PE-AL-PE", "gas_mc"), ("MULTICAPA", "gas_mc"), ("POLIETILENO PE", "gas_mc"),
             ("FIERRO FUNDIDO", "fofo"), ("PVC SANITARIO", "pvc_san"), ("POLIPROPILENO", "pvc_san"),
             ("PEAD CORRUGADO", "pvc_san")]


def _hp(x):
    fr = {0.25: "1/4", 0.33: "1/3", 0.5: "1/2", 0.75: "3/4", 1.25: "1 1/4", 1.5: "1 1/2", 1.75: "1 3/4"}
    k = next((v for kk, v in fr.items() if abs(kk - x) < 0.02), None)
    return f"{k or f'{x:g}'} HP"


def opcion_txt(x, b):
    """Renglón de la lista para escoger bomba: modelo, HP, punto de operación y notas."""
    nota = []
    if x.get("fuera"):
        nota.append("al final de su curva")
    if x.get("aprox"):
        nota.append("curva aproximada")
    ct = x.get("ctl") or {}
    if ct.get("tipo") == "vv" and ct.get("s_d"):
        nota.append(f"{ct['f_d']:.0f} Hz / {ct['f_min']:.0f} Hz")
    if x.get("conjunto"):
        nota.append(f"armado {x['conjunto']['modelo']}")
    if ct.get("avisos"):
        nota.append("ver avisos")
    if (x.get("eta_impl") or 0) > 80:
        nota.append(f"potencia dudosa (eficiencia implícita {x['eta_impl']:.0f} %)")
    eta = x.get("eta")
    # porcentaje del punto de operación contra lo requerido por el sistema (100 % = exacto)
    # gasto: el de operación entre el requerido por bomba; carga: la que da la bomba al gasto requerido entre la CDT
    hr = b.get("CDT") or b.get("H") or 0.0
    pq = f"{(1.0 + (x.get('sobra') or 0.0)) * 100:.0f} %"
    ph = f"{x['h_diseno'] / hr * 100:.0f} %" if hr and x.get("h_diseno") else ""
    return (f"{x['marca']} {x['modelo']}".strip() + f"\t{x['hp']:g} HP\t{x['q_op'] * 60:.0f} l/min\t{pq}"
            f"\t{x['h_op']:.1f} m\t{ph}\t" + (f"{eta:.0f} %" if eta else "") + ("\t" + ", ".join(nota) if nota else ""))


def rotulo_bomba(b, sel, tqt):
    """Texto del rótulo (MText, renglones con \\P) del equipo de bombeo elegido por el cálculo."""
    n, arr, res = b.get("n", 1), b.get("arreglo", 0), b.get("reserva", 0)
    ct = b.get("ctl") or {}
    tipo = "SUMERGIBLE" if b.get("uso") == "sumergible" else ""
    l = []
    if ct.get("tipo") == "easy" and sel and sel.get("control"):
        l.append(f"{sel['modelo']} ({_hp(sel['hp'])})")
    elif b.get("conjunto"):
        l.append(f"HIDRONEUMATICO {b['conjunto']['modelo']}")
    if sel and not (ct.get("tipo") == "easy" and sel.get("control")):
        l.append(f"{'BOMBA' if n == 1 else str(n) + ' BOMBAS'} {tipo + ' ' if tipo else ''}"
                 f"{sel['marca'].upper()} {sel['modelo']} ({_hp(sel['hp'])})".replace("  ", " "))
    elif not sel:
        l.append(f"{'BOMBA' if n == 1 else str(n) + ' BOMBAS'} {tipo + ' ' if tipo else ''}"
                 f"{_hp(b['hp_com'] or b['hp'])}".replace("  ", " "))
    if n > 1:
        l[-1] += " EN SERIE" if arr == 2 else " EN PARALELO"
    if res:
        l[-1] += f" + {res} DE RESERVA"
    l.append(f"Q = {b['Q']:.2f} l/s ({b['Q'] * 60:.0f} l/min)  CDT = {b['CDT']:.1f} m")
    if ct.get("tipo") == "vv":
        l.append(f"PRESION CONSTANTE CON VARIADOR, AJUSTE {ct['h_ajuste']:.1f} m.c.a.")
    elif ct.get("tipo") == "easy":
        l.append("CONTROL ELECTRONICO DE PRESION" + (f", ARRANQUE {ct['p_arranque_bar']:g} bar" if ct.get("p_arranque_bar") else ""))
    elif b.get("p_arranque") is not None:
        l.append(f"PRESOSTATO: ARRANQUE {b['p_arranque']:.1f} m, PARO {b['p_paro']:.1f} m")
    if tqt:
        l.append(tqt)
    return "\\P".join(l)


def _w_txt(x):
    return f"{x['w']:.0f} W" if x.get("w", 1e6) < 1e5 else (_hp(x["hp"]) if x.get("hp") else "")


def rotulo_cal(c, x):
    """Rótulo (MText) del calentador escogido."""
    u = c.get("unidad", "")
    if not x:
        return "CALENTADOR"
    l = [f"CALENTADOR {x['marca'].upper()} {x['modelo']}".strip(),
         f"{'GAS' if x.get('energia', 'gas') == 'gas' else 'ELECTRICO'}  {x['cap']:g} {u}"
         + (f"  {x['kw']:g} kW" if x.get("kw") else "")
         + f"  (requerido {c.get('req', 0):.0f} {u})"]
    return "\\P".join(l)


def opcion_cal(x, c):
    u = c.get("unidad", "")
    pq = f"{x['cap'] / c['req'] * 100:.0f} %" if c.get("req") else ""
    return (f"{x['marca']} {x['modelo']}".strip() + f"\t{'Gas' if x.get('energia', 'gas') == 'gas' else 'Eléctrico'}"
            f"\t{x['cap']:g} {u}\t{pq}\t" + (f"{x['kw']:g} kW" if x.get("kw") else "") + "\t\t\t" + (x.get("serie") or ""))


def rotulo_recirc(rt, sel):
    """Rótulo (MText) de la bomba de recirculación de agua caliente."""
    l = []
    if sel:
        w = _w_txt(sel)
        l.append(f"BOMBA DE RECIRCULACION {sel['marca'].upper()} {sel['modelo']}" + (f" ({w})" if w else ""))
    else:
        l.append("BOMBA DE RECIRCULACION")
    l.append(f"Q = {rt['Q_lmin']:.1f} l/min  H = {rt['H']:.1f} m")
    return "\\P".join(l)


def opcion_recirc(x):
    pq = f"{(1.0 + (x.get('sobra') or 0.0)) * 100:.0f} %"
    nota = "al final de su curva" if x.get("fuera") else ""
    return (f"{x['marca']} {x['modelo']}".strip() + f"\t{_w_txt(x)}\t{x['q_op'] * 60:.1f} l/min\t{pq}"
            f"\t{x['h_op']:.1f} m\t\t" + (f"\t{nota}" if nota else ""))


def rotulo_carcamo(c, sel):
    l = []
    if sel:
        l.append(f"{'2 BOMBAS' if c.get('n', 1) + c.get('reserva', 0) == 2 else 'BOMBA'} DE DRENAJE "
                 f"{sel['marca'].upper()} {sel.get('bomba') or sel['modelo']} ({_hp(sel['hp'])})"
                 + (f", {c['n']} + {c['reserva']} DE RESERVA" if c.get("reserva") else ""))
        if c.get("sar"):
            l.append(f"ESTACION DE ELEVACION PEDROLLO SAR {c['sar']}")
    else:
        l.append(f"BOMBA DE DRENAJE {_hp(c['hp_com'] or c['hp'])}")
    l.append(f"Q = {c['Q']:.2f} l/s  CDT = {c['H']:.1f} m  IMPULSION {c['diam']}")
    return "\\P".join(l)

def material_motor(sis, mat):
    """Nombre de material IHS (o clave del motor) -> clave de catalogos.MATERIALES válida para el sistema."""
    if not mat:
        return None
    if mat in K.MATERIALES:
        return mat if sis in K.MATERIALES[mat]["uso"] else None
    M = str(mat).upper()
    for clave, k in _MAPA_MAT:
        if clave in M and sis in K.MATERIALES[k]["uso"]:
            return k
    return None


def mm_de_etiqueta(lbl):
    """'3/4\"' -> 19 ; '100 mm (4\")' -> 100 ; '20 mm (1/2\")' -> 13 ; '3/8\" (1216)' -> 9 ; '25 mm' (PP-R) -> 19."""
    import re
    s = str(lbl)
    m = re.search(r'(\d+(?: \d/\d)?|\d/\d)"', s)
    if m and m.group(1) in PULG_MM:
        return PULG_MM[m.group(1)]
    m = re.match(r"\s*(\d+)\s*mm", s)
    if m:
        v = int(m.group(1))
        return PPR_EXT.get(v, v)
    return None


def etiqueta_de_mm(mat, mm):
    """Diámetro nominal IHS en mm -> etiqueta del catálogo del material (para diámetros fijados)."""
    try:
        mm = int(float(mm))
    except (TypeError, ValueError):
        return None
    for lbl, *_ in K.diametros(mat):
        if mm_de_etiqueta(lbl) == mm:
            return lbl
    return None


# Muebles IHS: atributo MUEBLE de IHS_SAM («IHS:WC») y APA de IHS_APGAS («GAS:EST») -> clave de catalogos.MUEBLES
_MAPA_MUEBLE = {"IHS:WC": "wc_t", "IHS:WCF": "wc_f", "IHS:LAV": "lav", "IHS:REG": "reg", "IHS:TINA": "tina",
                "IHS:FR": "freg", "IHS:LDO": "lavd", "IHS:LVA": "lavad", "IHS:LVV": "lavaj", "IHS:MGF": "ming_f",
                "IHS:MG": "ming_l", "IHS:BEB": "beb", "IHS:VER": "freg", "IHS:LLN": "llave", "IHS:COL": "col",
                "IHS:CAL": "cal_d", "IHS:TEQ": "equipo_h", "GAS:EST": "estufa", "GAS:PAR": "quem", "GAS:HOR": "horno", "GAS:CAL": "cal_d",
                "GAS:CAP": "cal_p", "GAS:SEC": "secad", "GAS:CLF": "calef", "GAS:AP": "equipo"}


def mueble_motor(tipo, desc=""):
    if tipo in K.MUEBLES:
        return tipo
    k = _MAPA_MUEBLE.get(str(tipo).upper())
    D = str(desc).upper()
    if k == "cal_d" and ("200" in D or "280" in D):
        k = "cal_d2"
    elif k == "cal_p" and ("16" in D or "TRIPLE" in D):
        k = "cal_p3"
    elif k == "cal_p" and ("7 L" in D or "DOBLE" in D):
        k = "cal_p2"
    elif k == "estufa" and "COMAL" in D:
        k = "estufa_c"
    return k


def datos_eq(tipo, eq):
    """Datos de equipo capturados en AutoCAD (atributo EQ de la salida o TIPO del símbolo de calentador).
    Calentador: «DEP 114», «DEPOSITO 114 L», «PASO 16 L/MIN» -> tipo del motor y litros o l/min.
    Toma para equipo: «Q=60;PMIN=10;D=25;DESC=ALBERCA» (Q en l/min) -> gasto continuo y presión mínima."""
    import re
    E = str(eq or "").upper().strip()
    if not E or tipo is None:
        return tipo, {}
    props = {}
    if K.MUEBLES.get(tipo, {}).get("calentador"):
        m = re.search(r"(\d+(?:[.,]\d+)?)", E)
        num = float(m.group(1).replace(",", ".")) if m else None
        if num and ("PASO" in E or "MIN" in E or "INSTANT" in E):
            props["lmin"] = num
            tipo = "cal_p" if num <= 6 else ("cal_p2" if num <= 13 else "cal_p3")
        elif num and ("DEP" in E or "ALM" in E or re.search(r"\d\s*L\b", E) or "LITROS" in E):
            props["litros"] = num
            tipo = "cal_d" if num <= 100 else "cal_d2"
        return tipo, props
    if tipo == "equipo_h":
        for par in E.split(";"):
            if "=" in par:
                k, v = par.split("=", 1)
                try:
                    x = float(v.strip().replace(",", "."))
                except ValueError:
                    continue
                if k.strip() == "Q" and x > 0:
                    props["q"] = x / 60.0                 # l/min -> l/s
                elif k.strip() == "PMIN" and x > 0:
                    props["pmin"] = x
    return tipo, props


# ----------------------------------------------------------------- topología --
def red_con_origen(segs, tol):
    """Como dxf.red_desde_segmentos, pero recuerda de qué segmento (y fracción) sale cada arista.
    segs: [((x1,y1),(x2,y2)), ...]. Devuelve puntos, aristas[(i, j, k_seg, t0, t1)]."""
    extremos = [p for s in segs for p in s]
    cortes = [[] for _ in segs]
    for k, (a, b) in enumerate(segs):
        for p in extremos:
            d, t = dist_punto_segmento(p[0], p[1], a[0], a[1], b[0], b[1])
            if d < tol and 1e-3 < t < 1 - 1e-3:
                L = math.hypot(b[0] - a[0], b[1] - a[1])
                if t * L > tol and (1 - t) * L > tol:
                    cortes[k].append(t)
    piezas = []
    for k, (a, b) in enumerate(segs):
        ts = [0.0] + sorted(set(round(t, 6) for t in cortes[k])) + [1.0]
        for t0, t1 in zip(ts, ts[1:]):
            piezas.append(((a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0),
                           (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1), k, t0, t1))
    puntos, aristas, rejilla, vistos = [], [], {}, set()

    def idx(p):
        gx, gy = int(math.floor(p[0] / tol)), int(math.floor(p[1] / tol))
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                for j in rejilla.get((gx + dx, gy + dy), []):
                    q = puntos[j]
                    if math.hypot(p[0] - q[0], p[1] - q[1]) < tol:
                        return j
        puntos.append(p)
        rejilla.setdefault((gx, gy), []).append(len(puntos) - 1)
        return len(puntos) - 1

    for a, b, k, t0, t1 in piezas:
        i, j = idx(a), idx(b)
        if i != j and (min(i, j), max(i, j)) not in vistos:
            vistos.add((min(i, j), max(i, j)))
            aristas.append((i, j, k, t0, t1))
    return puntos, aristas


def construir(d):
    """Arma el Proyecto a partir de la red exportada por AutoCAD."""
    base = proyecto_nuevo()
    base["nombre"] = d.get("nombre") or "Proyecto AutoCAD"
    base["niveles"] = [{"id": n["id"], "nombre": n["nombre"], "elev": float(n["elev"]),
                        "altura": float(n.get("altura", 2.8)), "fondo": None} for n in d["niveles"]]
    pr = Proyecto(base)
    pr.P.update({k: v for k, v in d.get("parametros", {}).items() if k in pr.P})
    op = d.get("opciones", {})
    tol = float(op.get("tol", 0.02))
    radio = float(op.get("radio", 0.5))
    Y = lambda y: -float(y)                                   # AutoCAD (y arriba) -> modelo (y abajo)
    rep = {"tramos": 0, "muebles": 0, "fuentes": 0, "acc": 0, "col": 0, "sin": []}
    origen = {}                                               # id de tramo -> (ref, seg, t0, t1)

    # 1) muebles
    for m in d.get("muebles", []):
        props = dict(m.get("props") or {})
        tipo = mueble_motor(m["tipo"], props.pop("desc", ""))
        if tipo is None:
            rep["sin"].append(f"Mueble desconocido {m['tipo']}")
            continue
        tipo, extra = datos_eq(tipo, m.get("eq"))
        props.update(extra)
        X, Yy = float(m["x"]), Y(m["y"])
        ident = (m.get("id") or "").strip().upper()
        if ident:       # salidas del mismo mueble (AF, AC, desagüe) con el mismo ID: un solo mueble
            otro = next((q for q in pr.d["muebles"] if q.get("_id") == ident and q["nivel"] == m["nivel"]), None)
            if otro:
                otro["_pts"].append((X, Yy))
                if extra:
                    otro["tipo"] = tipo
                    otro["props"].update(extra)
                if m.get("h") not in (None, "") and m.get("sal") in ("AF", "AC", "AFAC"):
                    otro["props"].setdefault("h", float(m["h"]))
                continue
        if K.MUEBLES[tipo].get("calentador"):    # el calentador suele dibujarse dos veces (agua y gas): se une
            otro = next((q for q in pr.d["muebles"] if q["nivel"] == m["nivel"] and
                         K.MUEBLES[q["tipo"]].get("calentador") and math.hypot(q["x"] - X, q["y"] - Yy) <= radio * 2),
                        None)
            if otro:
                if "q_m3h" in props:
                    otro["tipo"] = tipo
                    otro["props"].update(props)
                elif extra and not ({"litros", "lmin"} & set(otro["props"])):
                    otro["tipo"] = tipo                  # el símbolo trae el tipo/capacidad del calentador
                    otro["props"].update(extra)
                if m.get("sel"):                         # calentador escogido en AutoCAD
                    otro["props"]["sel"] = m["sel"]
                if ident and not otro.get("_id"):        # la salida IHSMUEBLE trae el ID (CAL-01 D-03)
                    otro["_id"] = ident
                    otro["ref"] = m.get("ref")
                if m.get("h") not in (None, "") and "h" not in otro["props"]:
                    otro["props"]["h"] = float(m["h"])
                if not str(m["tipo"]).upper().startswith("GAS:") and "q_m3h" not in props:
                    rep["sin"].append(f"Calentador {ident or ''} dibujado dos veces (salida a mueble y símbolo) en el "
                                      f"mismo lugar: se cuenta una sola vez".replace("  ", " "))
                continue
        mu = pr.agregar_mueble(m["nivel"], X, Yy, tipo)
        mu["ref"] = m.get("ref")
        if m.get("sel"):
            props["sel"] = m["sel"]
        mu["_pts"] = [(X, Yy)]
        if ident:
            mu["_id"] = ident
        if m.get("sal") == "DES":       # la altura de una salida de desagüe no es la de alimentación
            m = dict(m, h="")
        if m.get("h") not in (None, ""):
            props["h"] = float(m["h"])
        if props:
            mu["props"].update(props)
        rep["muebles"] += 1

    # 2) tuberías por nivel y sistema
    grupos = {}
    for t in d.get("tramos", []):
        grupos.setdefault((t["nivel"], t["sis"], bool(t.get("ret"))), []).append(t)
    for (niv, s, ret), lista in sorted(grupos.items(), key=lambda g: g[0][2]):   # el retorno al final: se une a nodos de A.C. ya creados
        segs = [((float(t["x1"]), Y(t["y1"])), (float(t["x2"]), Y(t["y2"]))) for t in lista]
        puntos, aristas = red_con_origen(segs, tol)
        grado = [0] * len(puntos)
        for i, j, *_ in aristas:
            grado[i] += 1
            grado[j] += 1
        ids = []
        for k, (x, y) in enumerate(puntos):
            n = next((q for q in pr.d["nodos"] if q["sis"] == s and q["nivel"] == niv and
                      math.hypot(q["x"] - x, q["y"] - y) < tol), None)
            if n is None and grado[k] == 1 and not ret:
                cand = [(min(math.hypot(px - x, py - y) for px, py in m.get("_pts", [(m["x"], m["y"])])), m)
                        for m in pr.d["muebles"] if m["nivel"] == niv and s in K.MUEBLES[m["tipo"]]["sis"]]
                cand = [c for c in cand if c[0] <= radio]
                if cand:
                    n = pr.nodo_de_mueble(min(cand, key=lambda c: c[0])[1], s)
            if n is None and grado[k] == 1 and ret:
                cand = [(math.hypot(q["x"] - x, q["y"] - y), q) for q in pr.d["nodos"]
                        if q["sis"] == "ac" and q["nivel"] == niv]
                cand = [c for c in cand if c[0] <= radio]
                if cand:
                    n = min(cand, key=lambda c: c[0])[1]
            if n is None:
                n = pr.agregar_nodo(s, niv, x, y)
            ids.append(n["id"])
        for i, j, k, t0, t1 in aristas:
            src = lista[k]
            extra = {"retorno": True} if ret else {}
            if src.get("pend") not in (None, "", 0, 0.0) and s in ("san", "pluv"):
                extra["pend"] = float(src["pend"])
            tr = pr.agregar_tramo(s, ids[i], ids[j], mat=material_motor(s, src.get("mat")), **extra)
            if tr:
                if src.get("fijo") and src.get("diam"):     # diámetro bloqueado por el usuario en AutoCAD
                    lbl = etiqueta_de_mm(tr["mat"], src["diam"])
                    if lbl:
                        tr["diam"] = lbl
                origen[tr["id"]] = (src["ref"], int(src["seg"]), t0, t1, src["x1"], src["y1"], src["x2"], src["y2"])
                rep["tramos"] += 1

    def nodo_cercano(sis, niv, X, Yy, r):
        c = [(math.hypot(q["x"] - X, q["y"] - Yy), q) for q in pr.d["nodos"]
             if q["nivel"] == niv and (sis is None or q["sis"] == sis)]
        c = [x for x in c if x[0] <= r]
        return min(c, key=lambda x: x[0])[1] if c else None

    def tramo_cercano(sis, niv, X, Yy, r, ret=False):
        mejor = None
        for t in pr.d["tramos"]:
            if (sis and t["sis"] != sis) or bool(t.get("retorno")) != ret:
                continue
            a, b = pr.nod[t["a"]], pr.nod[t["b"]]
            if a["nivel"] != niv or b["nivel"] != niv:
                continue
            dd, u = dist_punto_segmento(X, Yy, a["x"], a["y"], b["x"], b["y"])
            if dd <= r and (mejor is None or dd < mejor[0]):
                mejor = (dd, t, u)
        return mejor

    # 3) fuentes
    # sin sistema fijo (descarga a red municipal): una por cada sistema que admite esa fuente
    # y tiene tubería cerca (sanitario, pluvial o los dos si llegan juntos)
    fuentes = []
    for f in d.get("fuentes", []):
        if f.get("sis"):
            fuentes.append(f)
            continue
        X0, Y0 = float(f["x"]), Y(f["y"])
        sist = [s for s in K.FUENTES if any(x[0] == f.get("clave") for x in K.FUENTES[s])
                and nodo_cercano(s, f["nivel"], X0, Y0, radio * 2)]
        fuentes += [dict(f, sis=s) for s in sist] or [f]
    for f in sorted(fuentes, key=lambda f: f.get("clave") != "medidor"):
        niv, X, Yy = f["nivel"], float(f["x"]), Y(f["y"])
        sis = f.get("sis") or None
        if sis is None:
            n0 = nodo_cercano(None, niv, X, Yy, radio * 2)
            sis = n0["sis"] if n0 else None
        if sis not in K.FUENTES or not any(x[0] == f["clave"] for x in K.FUENTES[sis]):
            cl = next((s for s in K.FUENTES if any(x[0] == f["clave"] for x in K.FUENTES[s])), None)
            sis = sis if sis in K.FUENTES and cl is None else cl
        if not sis:
            rep["sin"].append(f"Fuente {f['clave']} sin tubería cercana")
            continue
        info = next((x for x in K.FUENTES[sis] if x[0] == f["clave"]), K.FUENTES[sis][0])
        n = nodo_cercano(sis, niv, X, Yy, radio)
        if n is None or n["tipo"] == "mueble":
            rep["sin"].append(f"Fuente {info[1]} sin tubería de {K.SISTEMAS[sis]['nombre']} a menos de {radio} m")
            n = pr.agregar_nodo(sis, niv, X, Yy)
        if sis not in ("san", "pluv"):      # agua y gas: una sola fuente; el drenaje admite varias descargas
            for q in pr.d["nodos"]:
                if q["sis"] == sis and q["tipo"] == "fuente" and q is not n:
                    q["tipo"] = "paso"
        n.update({"tipo": "fuente", "fuente": info[0], "p0": info[2], "h": info[3], "ref": f.get("ref")})
        if f.get("p0") not in (None, ""):
            n["p0"] = float(f["p0"])
        for k, v in (f.get("props") or {}).items():       # datos de bombeo capturados en el plano
            if k in ("h_succ", "n_bombas", "arreglo", "reserva", "hp_col", "fases", "p_ajuste", "sar"):
                n[k] = float(v)
            elif k in ("control", "agua"):                         # control ap/easy/vv, agua del cárcamo
                n[k] = str(v).lower()
            elif k == "tipo":                                      # bomba SUP/SUM (no pisar el tipo del nodo)
                n["bomba_tipo"] = str(v).upper()
            elif k == "modelo" and v:                              # bomba escogida por el usuario
                n["bomba_modelo"] = str(v)
        if sis == "gas":
            n.update({"zona": "baja", "p0": C.gas_props(pr.P)["Pbaja"]})
        rep["fuentes"] += 1

    def punto_en_red(sis, niv, X, Yy, ret=False, tipos=("paso", "accesorio")):
        """Nodo de la red en (X, Yy): uno existente muy cercano o uno nuevo partiendo el tramo más cercano."""
        n = nodo_cercano(sis, niv, X, Yy, max(tol, 0.05))
        if n is not None and n["tipo"] in tipos:
            return n
        tc = tramo_cercano(sis, niv, X, Yy, radio, ret)
        if tc is None:
            return None
        _, t, u = tc
        pa, pb = pr.nod[t["a"]], pr.nod[t["b"]]
        o = origen.get(t["id"])
        n = pr.dividir_tramo(t["id"], pa["x"] + (pb["x"] - pa["x"]) * u, pa["y"] + (pb["y"] - pa["y"]) * u)
        if o:      # el tramo original queda a->n y el nuevo n->b: se reparte la fracción del segmento
            tm = o[2] + (o[3] - o[2]) * u
            nuevo = next(tt for tt in pr.tramos_de(n["id"]) if tt["id"] != t["id"])
            origen[t["id"]] = (o[0], o[1], o[2], tm) + o[4:]
            origen[nuevo["id"]] = (o[0], o[1], tm, o[3]) + o[4:]
        return n

    # 4) reguladores de gas: etapa 0 = 1.ª etapa (alta regulada), 1 = 2.ª etapa (baja), 2 = etapa única (baja)
    hay_alta = False
    for g in d.get("reguladores", []):
        n = punto_en_red("gas", g["nivel"], float(g["x"]), Y(g["y"]), tipos=("paso", "regulador"))
        if n is None:
            rep["sin"].append("Regulador lejos de la tubería de gas")
            continue
        try:
            etapa = int(float(g.get("etapa", 1)))
        except (TypeError, ValueError):
            etapa = 1
        if etapa == 0:
            n.update({"tipo": "regulador", "zona": "alta", "etapa": 0, "p0": 1.5, "ref": g.get("ref")})
            hay_alta = True
        else:
            n.update({"tipo": "regulador", "zona": "baja", "etapa": etapa, "p0": C.gas_props(pr.P)["Pbaja"],
                      "ref": g.get("ref")})
        rep["acc"] += 1
    if hay_alta:        # con regulador de 1.ª etapa, el tanque entrega alta presión (vapor de L.P.)
        for q in pr.d["nodos"]:
            if q["sis"] == "gas" and q["tipo"] == "fuente":
                q["zona"], q["p0"] = "alta", 5.0

    # 5) accesorios (válvulas, medidores, registros, bomba de recirculación) sobre la tubería
    for a in d.get("accesorios", []):
        niv, X, Yy, sis = a["nivel"], float(a["x"]), Y(a["y"]), a.get("sis") or None
        if a["acc"] not in K.ACCESORIOS:
            continue
        if a["acc"] == "registro" and not sis:
            # registro sin sistema: el del albañal (sanitario o pluvial) que pase más cerca
            cand = [(tc[0], s_) for s_ in ("san", "pluv")
                    if (tc := tramo_cercano(s_, niv, X, Yy, radio)) is not None]
            sis = min(cand)[1] if cand else "san"
        n = punto_en_red(sis, niv, X, Yy, ret=(a["acc"] == "bomba_rec"))
        if n is None:
            rep["sin"].append(f"{K.ACCESORIOS[a['acc']]['nombre']} lejos de la tubería")
            continue
        n.update({"tipo": "accesorio", "acc": a["acc"], "ref": a.get("ref")})
        if a["acc"] == "registro" and a.get("medida"):          # medida interior escogida en el plano (cm)
            n["medida_reg"] = str(a["medida"])
        if a["acc"] == "registro" and a.get("nombre"):          # R-1 del plano
            n["nombre_reg"] = str(a["nombre"])
        rep["acc"] += 1

    # 5b) muebles que quedaron a media tubería (no en un extremo libre): se unen al tramo más cercano con un
    #     tramo corto, para que no queden sin conectar (p. ej. calentador sobre la línea de A.F. que sigue)
    for m in pr.d["muebles"]:
        for s_m in K.MUEBLES[m["tipo"]]["sis"]:
            if s_m not in ("af", "ac", "gas", "san") or any(n.get("mueble") == m["id"] and n["sis"] == s_m
                                                       for n in pr.d["nodos"]):
                continue
            mejor = None
            for px, py in m.get("_pts", [(m["x"], m["y"])]):
                tc = tramo_cercano(s_m, m["nivel"], px, py, radio)
                if tc and (mejor is None or tc[0] < mejor[0]):
                    mejor = (tc[0], px, py)
            if mejor is None:
                continue
            n = punto_en_red(s_m, m["nivel"], mejor[1], mejor[2])
            if n is None:
                continue
            vecinos = pr.tramos_de(n["id"])
            mn = pr.nodo_de_mueble(m, s_m)
            if mn["id"] == n["id"]:
                continue
            extra = {}
            if s_m == "san" and vecinos and vecinos[0].get("pend"):   # descarga corta con la pendiente del tubo
                extra["pend"] = vecinos[0]["pend"]
            pr.agregar_tramo(s_m, n["id"], mn["id"], mat=vecinos[0]["mat"] if vecinos else None, **extra)
            rep["sin"].append(f"{m.get('_id') or K.MUEBLES[m['tipo']]['nombre']} ({pr.niv[m['nivel']]['nombre'] if m['nivel'] in pr.niv else m['nivel']}): "
                              f"queda a media tubería de {K.SISTEMAS[s_m]['nombre']}; se conectó al tramo más "
                              f"cercano. Revise que lleve su tee" + (" o yee." if s_m == "san" else "."))

    # 6) subidas y bajadas
    for c in d.get("columnas", []):
        niv, X, Yy = c["nivel"], float(c["x"]), Y(c["y"])
        sis = c.get("sis") or None
        nombre = (c.get("nombre") or "").upper().replace(" ", "").replace(".", "") or None
        if nombre and not sis:
            sis = next((s for p, s in K.PREFIJOS_COLUMNA if nombre.startswith(p)), None)
        n = nodo_cercano(sis, niv, X, Yy, radio)
        if n is None:
            if nombre:
                rep["sin"].append(f"Montante {nombre} en {niv}: sin tubería a menos de {radio:g} m (se toma solo como dibujo)")
            continue
        if nombre:
            n["columna"] = nombre
        else:
            n["es_columna"] = True
        rep["col"] += 1
    pr.nombrar_columnas_por_posicion()
    rep["verticales"] = pr.conectar_columnas()
    for txt in pr.columnas_sin_pareja():
        rep["sin"].append(f"Montante {txt} aparece en un solo nivel: no se une con ningún otro")
    for (sis_c, nom), nodos in pr.columnas().items():
        for a, b in zip(nodos, nodos[1:]):
            dd = math.hypot(a["x"] - b["x"], a["y"] - b["y"])
            if a["nivel"] != b["nivel"] and dd > 0.30:
                rep["sin"].append(f"Montante {nom}: entre {a['nivel']} y {b['nivel']} no coincide en planta "
                                  f"({dd:.2f} m); se une igual, revise la posición")
    for m in pr.d["muebles"]:
        pr.auto_salidas(m)
        pr.recolocar_conexiones(m)
    # orígenes de tramos creados al dividir (accesorios) que no se registraron
    return pr, origen, rep


# ------------------------------------------------------------------ salida --
_ANSI = {"→": "->", "←": "<-", "≈": "~", "≥": ">=", "≤": "<=", "≠": "<>", "∑": "S", "Δ": "D", "√": "raiz ",
         "–": "-", "—": "-", "•": "-"}


def limpio(s):
    s = str(s).replace("|", "/").replace("\n", " ").replace("\r", " ")
    for a, b in _ANSI.items():
        s = s.replace(a, b)
    return s


def escribir(ruta, lineas, cod="cp1252"):
    """cp1252 para AutoCAD 2017-2020; utf-8 para AutoCAD 2021+ (LISPSYS 1)."""
    with open(ruta, "w", encoding=cod, errors="replace", newline="\r\n") as f:
        for l in lineas:
            f.write("|".join(limpio(x) for x in l) + "\n")


def principal(argv):
    if len(argv) < 3:
        print(__doc__)
        return 2
    entrada, salida = argv[1], argv[2]
    docx = argv[3] if len(argv) > 3 and argv[3] not in ("", "-") else None
    hidro = argv[4] if len(argv) > 4 and argv[4] not in ("", "-") else None
    out = []
    try:
        with open(entrada, "rb") as f:
            crudo = f.read()
        try:
            texto = crudo.decode("utf-8-sig")
        except UnicodeDecodeError:              # AutoCAD 2017 escribe en ANSI (Windows-1252)
            texto = crudo.decode("cp1252")
        d = json.loads(texto)
        pr, origen, rep = construir(d)
        res = C.calcular_todo(pr)
        out.append(("OK", rep["tramos"], rep["muebles"], rep["fuentes"], rep["acc"], rep["col"],
                    rep.get("verticales", 0)))
        for s in rep["sin"]:
            out.append(("MSG", "imp", "aviso", s))
        Yv = lambda y: -y
        for sis in ("af", "ac", "san", "pluv", "gas", "pci"):
            r = res.get(sis)
            if not r:
                continue
            out.append(("SIS", sis, 1 if r.get("ok") else 0, 1 if r.get("calculado") else 0, r.get("resumen", "")))
            for tipo, texto in r.get("mensajes", []):
                out.append(("MSG", sis, tipo, texto))
            a = r.get("almacenamiento")
            if sis == "af" and a and a.get("diaria_L") is not None:
                out.append(("ALM", f"{a['diaria_L']:.0f}", f"{a.get('total_L', a.get('tinaco_L', 0)) or 0:.0f}",
                            a.get("fuente") or ""))
            b = r.get("bombeo")
            if b:
                ref = (pr.nod.get(r.get("raiz")) or {}).get("ref") or ""
                sel = (b.get("seleccion") or [None])[0]
                tq = b.get("tanque") or {}
                tqt = ""
                if tq.get("tanque"):
                    tqt = (f"{tq['n_tanques']} x " if tq["n_tanques"] > 1 else "") + \
                          f"TANQUE {tq['tanque']['modelo']} ({tq['v_total']:.0f} L, PRECARGA {tq['precarga']:.1f} m.c.a. = {tq['precarga'] / 10.2:.1f} bar)"
                ct = b.get("ctl") or {}
                if ct.get("tipo") == "vv" and ct.get("tanque"):
                    tqt = f"TANQUE {ct['tanque']['modelo']} ({ct['tanque']['galones'] * 3.785:.0f} L, DE MEMBRANA, PRECARGA {ct['precarga']:.1f} m.c.a. = {ct['precarga'] / 10.2:.1f} bar)"
                ctxt = ""
                if ct.get("tipo") == "easy":
                    ctxt = f"{ct.get('nombre', '')}" + (f" · arranque {ct['p_arranque_bar']:g} bar" if ct.get("p_arranque_bar") else "")
                elif ct.get("tipo") == "vv":
                    ctxt = (f"{ct.get('nombre', '')} · ajuste {ct['h_ajuste']:.1f} m" +
                            (f" · {ct['f_d']:.0f} Hz a gasto de diseño, {ct['f_min']:.0f} Hz a gasto mínimo" if ct.get("s_d") else ""))
                elif b.get("conjunto"):
                    ctxt = f"Armado: {b['conjunto']['marca']} {b['conjunto']['modelo']} (presóstato {b['conjunto']['presion']} psi)"
                out.append(("BOMBA", ref, f"{b['hp']:.2f}", f"{b['hp_com']:g}" if b.get("hp_com") else "",
                            f"{b['hp_col']:g}" if b.get("hp_col") else "", f"{b['Q']:.2f}", f"{b['CDT']:.1f}",
                            f"{sel['marca']} {sel['modelo']}".strip() if sel else "", tqt, ctxt,
                            rotulo_bomba(b, sel, tqt)))
                for i, x in enumerate(b.get("seleccion") or []):
                    bx = dict(b, ctl=x.get("ctl") or b.get("ctl"), conjunto=x.get("conjunto"))
                    tx = tqt
                    if (x.get("ctl") or {}).get("tipo") == "vv" and x["ctl"].get("tanque"):
                        tx = f"TANQUE {x['ctl']['tanque']['modelo']} ({x['ctl']['tanque']['galones'] * 3.785:.0f} L, DE MEMBRANA, PRECARGA {x['ctl']['precarga']:.1f} m.c.a. = {x['ctl']['precarga'] / 10.2:.1f} bar)"
                    out.append(("OPC", ref, i, opcion_txt(x, bx), x["modelo"], rotulo_bomba(bx, x, tx)))
            c = r.get("carcamo")
            if c:
                ref = (pr.nod.get(r.get("raiz")) or {}).get("ref") or ""
                sel = (c.get("seleccion") or [None])[0]
                out.append(("BOMBA", ref, f"{c['hp']:.2f}", f"{c['hp_com']:g}" if c.get("hp_com") else "",
                            f"{c['hp_col']:g}" if c.get("hp_col") else "", f"{c['Q']:.2f}", f"{c['H']:.1f}",
                            f"{sel['marca']} {sel['modelo']}".strip() if sel else "", "", "",
                            rotulo_carcamo(c, sel)))
                for i, x in enumerate(c.get("seleccion") or []):
                    out.append(("OPC", ref, i, opcion_txt(x, c), x.get("bomba") or x["modelo"], rotulo_carcamo(c, x)))
            for tid, x in r.get("tramos", {}).items():
                o = origen.get(tid)
                if not o:
                    continue
                t = pr.tra.get(tid)
                a, b = pr.nod[t["a"]], pr.nod[t["b"]]
                q = x.get("Q", 0) or 0
                out.append(("T", o[0], o[1], f"{o[2]:.6f}", f"{o[3]:.6f}", x.get("diam", ""), x.get("mat", ""),
                            f"{q:.4f}", f"{(x.get('v') or 0):.3f}", 1 if x.get("ok", True) else 0,
                            "" if x.get("pend") is None else f"{x['pend']:g}",
                            f"{a['x']:.4f}", f"{Yv(a['y']):.4f}", f"{b['x']:.4f}", f"{Yv(b['y']):.4f}",
                            a["nivel"], f"{(x.get('L') or 0):.3f}", 1 if x.get("vertical") else 0,
                            mm_de_etiqueta(x.get("diam", "")) or "", K.MATERIALES.get(t["mat"], {}).get("nombre", "")))
            # tuberías de retorno (un retorno por calentador)
            lista_ret = r.get("retornos") or ([(None, r["retorno"])] if r.get("retorno") else [])
            for _rz, rt in lista_ret if sis == "ac" else []:
                for tid, x in rt.get("tramos", {}).items():
                    o = origen.get(tid)
                    if not o:
                        continue
                    t = pr.tra.get(tid)
                    a, b = pr.nod[t["a"]], pr.nod[t["b"]]
                    out.append(("T", o[0], o[1], f"{o[2]:.6f}", f"{o[3]:.6f}", x.get("diam", ""), t["mat"],
                                f"{(x.get('Q') or 0):.4f}", f"{(x.get('v') or 0):.3f}", 1, "",
                                f"{a['x']:.4f}", f"{Yv(a['y']):.4f}", f"{b['x']:.4f}", f"{Yv(b['y']):.4f}",
                                a["nivel"], f"{(x.get('L') or 0):.3f}", 0,
                                mm_de_etiqueta(x.get("diam", "")) or "", K.MATERIALES.get(t["mat"], {}).get("nombre", "")))
            # bomba de recirculación de cada retorno: rótulo y opciones como la bomba de agua fría
            for _rz, rt in lista_ret if sis == "ac" else []:
                for bid in rt.get("bombas") or []:
                    ref = (pr.nod.get(bid) or {}).get("ref") or ""
                    if not ref:
                        continue
                    sel = (rt.get("seleccion") or [None])[0]
                    out.append(("BOMBA", ref, "", "", "", f"{rt['Q_lps']:.3f}", f"{rt['H']:.1f}",
                                f"{sel['marca']} {sel['modelo']}".strip() if sel else "", "", "",
                                rotulo_recirc(rt, sel)))
                    for i, x in enumerate(rt.get("seleccion") or []):
                        out.append(("OPC", ref, i, opcion_recirc(x), x["modelo"], rotulo_recirc(rt, x)))
            # calentador: opciones de catálogo para escoger en AutoCAD y rótulo junto al símbolo
            lista_cal = r.get("calentadores") or ([(None, r["calentador"])] if r.get("calentador") else [])
            for _rz, cr in lista_cal if sis == "ac" else []:
                if not cr.get("ref") or not cr.get("opciones"):
                    continue
                sel = cr["opciones"][0]
                out.append(("BOMBA", cr["ref"], "CAL", "", "", f"{cr.get('req', 0):g}", cr.get("unidad", ""),
                            f"{sel['marca']} {sel['modelo']}".strip(), "", "", rotulo_cal(cr, sel)))
                for i, x in enumerate(cr["opciones"]):
                    out.append(("OPC", cr["ref"], i, opcion_cal(x, cr), x["modelo"], rotulo_cal(cr, x)))
            for rr in r.get("registros", []) or []:
                n = pr.nod[rr["nodo"]]
                out.append(("REG", sis, n["nivel"], f"{n['x']:.4f}", f"{Yv(n['y']):.4f}", f"{rr['prof']:.3f}",
                            rr["medida"], rr.get("llega", ""), f"{rr.get('dist', 0):.2f}"))
            for nid, nr in r.get("nodos", {}).items():
                n = pr.nod.get(nid)
                if n and n.get("tipo") == "mueble" and "p" in nr:
                    m = pr.mue.get(n.get("mueble"))
                    out.append(("NOD", sis, n["nivel"], f"{n['x']:.4f}", f"{Yv(n['y']):.4f}",
                                f"{nr['p']:.2f}", 1 if nr.get("ok", True) else 0, m.get("ref", "") if m else ""))
        # marcas en IHS-REVISAR para lo que el informe nombra con IDs internos (tramos sueltos, retorno sin
        # calentador): así se ubica en el dibujo
        vistos = set()

        def marca_tramo(tid, txt):
            t = pr.tra.get(tid)
            if not t or tid in vistos:
                return 0
            vistos.add(tid)
            a, b = pr.nod[t["a"]], pr.nod[t["b"]]
            x, y = ((a["x"] + b["x"]) / 2, (a["y"] + b["y"]) / 2) if a["nivel"] == b["nivel"] else (a["x"], a["y"])
            out.append(("MARK", a["nivel"], f"{x:.4f}", f"{Yv(y):.4f}", txt))
            return 1
        nmarcas = 0
        for sis in ("af", "ac", "san", "pluv", "gas", "pci"):
            r = res.get(sis)
            if not r or not r.get("calculado") or not r.get("tramos"):
                continue
            txt = {"ac": "SIN CALENTADOR", "san": "SIN DESCARGA", "pluv": "SIN DESCARGA"}.get(sis, "SIN FUENTE")
            for t in pr.d["tramos"]:
                if t["sis"] == sis and not t.get("retorno") and t["id"] not in r["tramos"] and not \
                        (t["a"] in r.get("nodos", {}) and t["b"] in r.get("nodos", {})):   # los que cierran circuito sí están unidos
                    nmarcas += marca_tramo(t["id"], txt)
            for tid in r.get("ret_sin_cal", []):
                nmarcas += marca_tramo(tid, "RETORNO SIN CALENTADOR")
        # puntos del drenaje que piden registro (albañal largo o cambio de dirección)
        for sis in ("san", "pluv"):
            for nid, txt in (res.get(sis) or {}).get("marcas", []):
                n = pr.nod.get(nid)
                if n:
                    out.append(("MARK", n["nivel"], f"{n['x']:.4f}", f"{Yv(n['y']):.4f}", txt))
                    nmarcas += 1
        if nmarcas:
            out.append(("MSG", "imp", "aviso", f"{nmarcas} punto(s) a revisar (tramos sin fuente, sin calentador o sin "
                                               f"descarga; registros que faltan): se marcaron en la capa IHS-REVISAR con su motivo."))
        if hidro:
            pr.guardar(hidro)
            out.append(("HIDRO", hidro))
        if docx:
            try:
                import memoria_word
                memoria_word.generar(pr, res, docx)
                out.append(("DOCX", docx))
            except Exception as e:       # la memoria no detiene el regreso de resultados
                out.append(("MSG", "doc", "aviso", f"No se generó la memoria Word: {e}"))
    except Exception as e:
        out = [("ERR", f"{type(e).__name__}: {e}")] + [("MSG", "err", "error", l) for l in
                                                      traceback.format_exc().splitlines()[-6:]]
    escribir(salida, out, "utf-8" if len(argv) > 5 and argv[5].lower().startswith("utf") else "cp1252")
    return 0 if out and out[0][0] == "OK" else 1


if __name__ == "__main__":
    sys.exit(principal(sys.argv))
