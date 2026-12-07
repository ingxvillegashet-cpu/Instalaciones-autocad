"""Catálogo de equipos (bombas con curva, tanques hidroneumáticos precargados, conjuntos armados, estaciones de
elevación y calentadores) y selección.

El catálogo de fábrica viene en motor/catalogos/*.csv (Pedrollo superficie, sumergibles/pozo, drenaje, tanques,
conjuntos EASYPUMP/HF y estaciones SAR) más los Altamira y genéricos de este archivo. Se amplía sin programar con
archivos CSV (se abren en Excel), que se buscan junto al programa, en la carpeta motor y en %APPDATA%\\IHS_Instalaciones:

  catalogo_bombas.csv        marca;modelo;hp;fases;q_lmin;h_m;eta;npsh[;uso]
                             (q_lmin, h_m, eta y npsh son listas separadas con espacios, mismo número de puntos;
                             uso = superficie / sumergible / drenaje claras|grises|negras|negras trituradora)
  catalogo_tanques.csv       marca;modelo;galones;factor_aceptacion[;p_max_bar;precarga_bar]
  catalogo_calentadores.csv  marca;modelo;tipo(deposito/paso);capacidad(L o l/min);gas(m3/h)
"""
import csv
import math
import os
import re
import sys

PATM = 10.33          # m.c.a. a nivel del mar
GAL = 3.785           # litros por galón

# ------------------------------------------------------------------ fábrica --
# Pedrollo 2CP 60 Hz (ficha técnica 2CP_ES 60 Hz, curvas HS = 0 m)
_Q_2CP_A = [0, 40, 60, 80, 100, 120, 140, 160, 180, 200, 225, 250]
_Q_2CP_B = [0, 100, 150, 200, 250, 300, 350, 400, 450]
BOMBAS = [
    {"marca": "Pedrollo", "modelo": "2CP 32/200C", "hp": 4.0, "fases": 3, "q_lmin": _Q_2CP_A,
     "h_m": [70, 67, 65, 63, 60.5, 58, 55, 52, 48.5, 45.5, 41, 36]},
    {"marca": "Pedrollo", "modelo": "2CP 32/200B", "hp": 5.5, "fases": 3, "q_lmin": _Q_2CP_A,
     "h_m": [85, 81, 79, 77, 74.5, 71.5, 69, 66, 62.5, 59, 54.5, 49]},
    {"marca": "Pedrollo", "modelo": "2CP 32/210B", "hp": 7.5, "fases": 3, "q_lmin": _Q_2CP_A,
     "h_m": [94, 94, 93, 91, 89, 86, 83, 79, 75, 70, 63.5, 56]},
    {"marca": "Pedrollo", "modelo": "2CP 32/210A", "hp": 10.0, "fases": 3, "q_lmin": _Q_2CP_A,
     "h_m": [112, 111, 110, 109, 107, 105, 102, 99, 95, 90, 82.5, 74]},
    {"marca": "Pedrollo", "modelo": "2CP 40/180C", "hp": 5.5, "fases": 3, "q_lmin": _Q_2CP_B[:7],
     "h_m": [65, 63, 60, 55.5, 50, 43, 35]},
    {"marca": "Pedrollo", "modelo": "2CP 40/180B", "hp": 7.5, "fases": 3, "q_lmin": _Q_2CP_B[:8],
     "h_m": [80, 78, 75, 71, 65.5, 59, 51, 42]},
    {"marca": "Pedrollo", "modelo": "2CP 40/180A", "hp": 10.0, "fases": 3, "q_lmin": _Q_2CP_B,
     "h_m": [92, 90, 87.5, 84, 79, 73.5, 66, 58, 48]},
    {"marca": "Pedrollo", "modelo": "2CP 40/200B", "hp": 12.5, "fases": 3, "q_lmin": _Q_2CP_B,
     "h_m": [96, 95, 93, 91, 87, 83, 77, 69.5, 61]},
    {"marca": "Pedrollo", "modelo": "2CP 40/200A", "hp": 15.0, "fases": 3, "q_lmin": _Q_2CP_B,
     "h_m": [106, 105, 103, 101, 97, 93, 87, 79.5, 71]},
]

# Tanques precargados (catálogo VDE: Altamira ALTAPRO XLB, Aqua Pak XLB). Factor de aceptación máximo.
TANQUES = [
    {"marca": "Altamira", "modelo": "ALTAPRO XLB20", "galones": 20, "fa": 0.61},
    {"marca": "Altamira", "modelo": "ALTAPRO XLB26", "galones": 26, "fa": 0.53},
    {"marca": "Altamira", "modelo": "ALTAPRO XLB45", "galones": 45, "fa": 0.61},
    {"marca": "Altamira", "modelo": "ALTAPRO XLB65", "galones": 65, "fa": 0.60},
    {"marca": "Altamira", "modelo": "ALTAPRO XLB86", "galones": 86, "fa": 0.59},
    {"marca": "Altamira", "modelo": "ALTAPRO XLB119", "galones": 119, "fa": 0.59},
    {"marca": "Aqua Pak", "modelo": "AQUAPAKPRO XLB81", "galones": 81, "fa": 0.54},
]

# Calentadores: medidas comerciales típicas (se sustituyen o amplían con catalogo_calentadores.csv)
CALENTADORES = (
    [{"marca": "", "modelo": f"Depósito {l} L ({g} gal)", "tipo": "deposito", "cap": float(l), "gas": 0.0}
     for l, g in ((38, 10), (57, 15), (76, 20), (114, 30), (151, 40), (189, 50), (284, 75))] +
    [{"marca": "", "modelo": f"De paso {q} l/min", "tipo": "paso", "cap": float(q), "gas": 0.0}
     for q in (6, 10, 13, 16, 20, 26)])


# ------------------------------------------------------------- archivos CSV --
def carpetas():
    r = []
    if getattr(sys, "frozen", False):
        r.append(os.path.dirname(sys.executable))
    r.append(os.path.dirname(os.path.abspath(__file__)))
    ap = os.environ.get("APPDATA")
    if ap:
        r.append(os.path.join(ap, "IHS_Instalaciones"))
    vistos, out = set(), []
    for d in r:
        k = os.path.normcase(d)
        if k not in vistos:
            vistos.add(k)
            out.append(d)
    return out


def _leer_csv(f):
    for enc in ("utf-8-sig", "cp1252"):
        try:
            with open(f, encoding=enc, newline="") as fh:
                txt = fh.read()
            break
        except UnicodeDecodeError:
            continue
    else:
        return
    sep = ";" if txt.count(";") >= txt.count(",") else ","
    for row in csv.DictReader(txt.splitlines(), delimiter=sep):
        yield {(k or "").strip().lower(): (";".join(v) if isinstance(v, list) else (v or "")).strip()
           for k, v in row.items()}


def _filas(nombre):
    for d in carpetas():
        f = os.path.join(d, nombre)
        if os.path.isfile(f):
            yield from _leer_csv(f)


def carpetas_catalogo():
    """Carpetas «catalogos» de fábrica: junto al programa, junto al .exe (motor\\dist) o en la carpeta de arriba."""
    vistos, out = set(), []
    for d in carpetas():
        for c in (os.path.join(d, "catalogos"), os.path.join(os.path.dirname(d), "catalogos")):
            k = os.path.normcase(os.path.abspath(c))
            if k not in vistos and os.path.isdir(c):
                vistos.add(k)
                out.append(c)
    return out[:1]                                   # la primera que exista (no se mezclan versiones)


def _filas_fabrica(prefijo):
    for c in carpetas_catalogo():
        for fn in sorted(os.listdir(c)):
            if fn.lower().startswith(prefijo) and fn.lower().endswith(".csv"):
                for r in _leer_csv(os.path.join(c, fn)):
                    r["_archivo"] = fn.lower()
                    yield r


def _num(s, d=0.0):
    try:
        return float(str(s).replace(",", "."))
    except (TypeError, ValueError):
        return d


def _lista(s):
    return [_num(x) for x in str(s or "").replace(",", " ").split() if x.strip()]


_cache = {}


def clave(modelo):
    """Clave para comparar una bomba entre catálogos: «CP 610» = «CPm610» = «CPm 610»; «3CP 80 / 3CP 80-I» = «3CP80»."""
    m = str(modelo or "").split(" / ")[0].upper().replace(" ", "")
    return re.sub(r"^([0-9]*[A-Z]+)M(?=[0-9])", r"\1", m)


def _marca(m):
    m = (m or "").strip()
    return m.capitalize() if m.isupper() and len(m) > 3 else m


def _uso_archivo(fn):
    return ("sumergible" if "sumerg" in fn or "pozo" in fn else "drenaje" if "drenaje" in fn else "superficie")


def _bomba_csv(r, uso_def):
    q, h = _lista(r.get("q_lmin")), _lista(r.get("h_m"))
    if not (r.get("modelo") and len(q) >= 2 and len(q) == len(h)):
        return None
    x = {"marca": _marca(r.get("marca", "")), "modelo": r["modelo"], "hp": _num(r.get("hp")),
         "kw": _num(r.get("kw")), "fases": int(_num(r.get("fases"), 1)), "q_lmin": q, "h_m": h,
         "uso": (r.get("uso") or uso_def).lower(), "serie": r.get("serie", ""), "ficha": r.get("ficha", ""),
         "control": (r.get("control") or "").lower()}
    for k in ("eta", "npsh"):
        v = _lista(r.get(k))
        if len(v) == len(q):
            x[k] = v
    return x


def _tanque(r, fa_def=0.6):
    fa = _num(r.get("factor_aceptacion"), fa_def)
    t = {"marca": _marca(r.get("marca", "")), "modelo": r["modelo"], "galones": _num(r["galones"]),
         "fa": fa / (100.0 if fa > 1 else 1)}
    for k, c in (("p_max", "p_max_bar"), ("precarga", "precarga_bar")):
        if _num(r.get(c)) > 0:
            t[k] = _num(r.get(c))
    for k in ("serie", "forma", "membrana", "conexion"):
        if r.get(k):
            t[k] = r[k]
    return t


def catalogo():
    if _cache:
        return _cache
    b = [dict(x, uso="superficie") for x in BOMBAS]
    hf, sar = [], []

    def poner(x):
        nonlocal b
        b = [y for y in b if y["modelo"].upper() != x["modelo"].upper()] + [x]
    for r in _filas_fabrica("bombas_"):
        x = _bomba_csv(r, _uso_archivo(r["_archivo"]))
        if x:
            poner(x)
    for r in _filas_fabrica("conjuntos_"):
        ctl = (r.get("control") or "").lower()
        if ctl in ("easy", "integrado"):
            x = _bomba_csv(r, r.get("uso") or "superficie")
            if x:
                x.update(control=ctl, conjunto=True, nota=r.get("presion", ""))
                poner(x)
        elif ctl == "hidroneumatico" and r.get("modelo"):
            hf.append({"modelo": r["modelo"], "marca": _marca(r.get("marca", "")), "bomba": clave(r.get("bomba")),
                       "tanque_l": _num(r.get("tanque_l")), "presion": r.get("presion", ""),
                       "q_max": _num(r.get("q_max")), "salidas": r.get("salidas", ""),
                       "elevacion": r.get("elevacion", ""), "tanque": r.get("tanque", "")})
    for r in _filas_fabrica("estaciones_"):
        if r.get("estacion") and r.get("bomba"):
            sar.append({"estacion": r["estacion"], "litros": _num(r.get("litros")), "n": int(_num(r.get("n_bombas"), 1)),
                        "entrada": r.get("entrada", ""), "impulsion": r.get("impulsion", ""), "bomba": r["bomba"],
                        "kw": _num(r.get("kw")), "hp": _num(r.get("hp")), "q_max": _num(r.get("q_max")),
                        "h_max": _num(r.get("h_max")), "agua": (r.get("agua") or "").lower(),
                        "marca": _marca(r.get("marca", ""))})
    for r in _filas("catalogo_bombas.csv"):                 # las del usuario mandan
        x = _bomba_csv(r, "superficie")
        if x:
            poner(x)
    t = [dict(x) for x in TANQUES]
    for r in list(_filas_fabrica("tanques_")) + list(_filas("catalogo_tanques.csv")):
        if r.get("modelo") and _num(r.get("galones")) > 0:
            x = _tanque(r)
            t = [y for y in t if y["modelo"] != x["modelo"]] + [x]
    c = [dict(x) for x in CALENTADORES]
    for r in _filas_fabrica("calentadores_"):              # catálogos de fábrica (Rheem...): antes que los genéricos
        if r.get("modelo") and _num(r.get("capacidad")) > 0:
            c.append({"marca": _marca(r.get("marca", "")), "modelo": r["modelo"], "serie": r.get("serie", ""),
                      "tipo": "paso" if r.get("tipo", "").lower().startswith("p") else "deposito",
                      "cap": _num(r["capacidad"]), "gas": _num(r.get("gas")), "kw": _num(r.get("kw")),
                      "energia": (r.get("energia") or "gas").lower(), "servicios": r.get("servicios", ""),
                      "ficha": r.get("ficha", "")})
    extra = [r for r in _filas("catalogo_calentadores.csv") if r.get("modelo") and _num(r.get("capacidad")) > 0]
    if extra:
        c = [{"marca": r.get("marca", ""), "modelo": r["modelo"],
              "tipo": "paso" if r.get("tipo", "").lower().startswith("p") else "deposito",
              "cap": _num(r["capacidad"]), "gas": _num(r.get("gas"))} for r in extra] + c
    _cache.update({"bombas": b, "tanques": t, "calentadores": c, "hf": hf, "sar": sar})
    return _cache


# ------------------------------------------------------------------- curvas --
def interp(xs, ys, x):
    if x <= xs[0]:
        return ys[0]
    for i in range(1, len(xs)):
        if x <= xs[i]:
            a, b = xs[i - 1], xs[i]
            return ys[i - 1] + (ys[i] - ys[i - 1]) * (x - a) / (b - a) if b > a else ys[i]
    return None                                     # fuera de la curva


def punto_operacion(bomba, Hs, k):
    """Intersección de la curva de la bomba H(q) con la del sistema Hs + k·q² (q en l/min). Devuelve (q, H) o
    None si la bomba no da la carga estática."""
    qs, hs = bomba["q_lmin"], bomba["h_m"]
    f = lambda q: interp(qs, hs, q) - (Hs + k * q * q)
    if f(qs[0]) < 0:
        return None
    if f(qs[-1]) > 0:                               # la curva termina antes de cruzar: opera fuera de catálogo
        return (qs[-1], interp(qs, hs, qs[-1]), True)
    a, b = qs[0], qs[-1]
    for _ in range(60):
        m = (a + b) / 2
        if f(m) > 0:
            a = m
        else:
            b = m
    q = (a + b) / 2
    return (q, Hs + k * q * q, False)


AGUAS = {"claras": ("claras", "grises", "negras", "trituradora"), "grises": ("grises", "negras"),
         "negras": ("negras",), "trituradora": ("trituradora",)}

# Pedrollo EASYPRESS (ficha EASYPRESS 60 Hz): presión de arranque (bar) y altura máxima del usuario sobre el equipo (m)
EASY_VERSIONES = [(0.8, 5.0), (1.5, 11.0), (2.2, 18.0)]
EASY_QMAX, EASY_HPMAX, EASY_PMAX = 170.0, 2.0, 100.0     # l/min, HP, m (10 bar)


def _sirve(b, uso, fases, control, agua, solo):
    bu = b.get("uso", "superficie")
    if uso == "drenaje":
        if not bu.startswith("drenaje"):
            return False
        tipo = "trituradora" if "tritur" in bu else bu.replace("drenaje", "").strip() or "claras"
        if agua and tipo not in AGUAS.get(agua, (agua,)):
            return False
    elif uso and not bu.startswith(uso):
        return False
    ctl = b.get("control", "")
    if ctl and control != "easy":                          # EASYPUMP / TOP MULTI-TECH solo con control electrónico
        return False
    if control == "easy" and not ctl and (b.get("fases", 1) != 1 or b["hp"] > EASY_HPMAX + 1e-6):
        return False
    if fases == 1 and b.get("fases", 1) != 1:
        return False
    if solo is not None and clave(b["modelo"]) not in solo:
        return False
    return True


def seleccionar_bombas(q1_ls, h1, hf1, n=5, uso="superficie", fases=0, control="ap", agua=None, solo=None,
                       forzada=False):
    """Bombas del catálogo que dan q1 (l/s por bomba) a h1 (m). hf1 = parte de h1 que son pérdidas (crece con Q²).
    uso: superficie / sumergible / drenaje (con agua = claras, grises, negras o trituradora); fases = 1 solo
    monofásicas; control = ap (arranque-paro), easy (control electrónico) o vv (variador). Ordenadas de la más
    ajustada a la más sobrada."""
    qd = q1_ls * 60.0
    Hs = max(h1 - hf1, 0.0)
    k = (h1 - Hs) / (qd * qd) if qd > 0 else 0.0
    r = []
    for b in catalogo()["bombas"]:
        if not _sirve(b, uso, fases, control, agua, solo):
            continue
        hq = interp(b["q_lmin"], b["h_m"], qd)
        # forzada: la bomba que pidió el usuario se evalúa aunque no cumpla o esté muy sobrada (se avisa)
        corta = hq is None or hq < h1 - 1e-6
        if corta and not forzada:
            continue
        # muy sobrada: el punto de diseño queda en el arranque de la curva (gasto o carga muy chicos para ella)
        if not forzada:
            if qd < 0.2 * b["q_lmin"][-1] or (h1 < 0.45 * b["h_m"][0] and uso != "drenaje"):
                continue
            if control == "easy" and b["h_m"][0] > EASY_PMAX:
                continue
            if control == "vv" and hq < 1.05 * h1:           # con variador se deja margen de velocidad
                continue
        po = punto_operacion(b, Hs, k)
        if not po:
            if not forzada:
                continue
            po = (0.0, b["h_m"][0], True)                    # ni a gasto cero llega a la carga estática
        q, H, fuera = po
        x = {"marca": b["marca"], "modelo": b["modelo"], "hp": b["hp"], "fases": b.get("fases", 1),
             "q_op": q / 60.0, "h_op": H, "h_diseno": hq, "sobra": (q / qd - 1.0) if qd else 0.0,
             "fuera": fuera, "curva": b, "serie": b.get("serie", ""), "uso": b.get("uso", ""),
             "control": b.get("control", ""),
             "clave": clave(b["modelo"].replace("EASYPUMP", "").replace("/EP", "").strip())}
        if corta:
            x["corta"] = hq if hq is not None else 0.0     # carga que da al gasto de diseño (menor que la requerida)
        if b.get("eta"):
            x["eta"] = interp(b["q_lmin"], b["eta"], q)
        if b["hp"] > 0:                                    # eficiencia implícita: potencia hidráulica / HP nominal
            x["eta_impl"] = (q / 60.0) * H / 76.0 / b["hp"] * 100.0
        if b.get("npsh"):
            x["npsh"] = interp(b["q_lmin"], b["npsh"], q)
        r.append(x)
    # con control electrónico, el conjunto armado (EASYPUMP) va antes que la misma bomba suelta
    # las de potencia dudosa (eficiencia implícita > 80 %) van al final
    r.sort(key=lambda x: (x["fuera"], (x.get("eta_impl") or 0) > 80, x["hp"], 0 if x["control"] else 1, x["sobra"]))
    vistos, out = set(), []
    for x in r:
        if x["clave"] in vistos:
            continue
        vistos.add(x["clave"])
        out.append(x)
    return out[:n]


# ------------------------------------------------------------------ control --
def conjunto_hf(bomba, v_total):
    """Hidroneumático armado (Pedrollo HF) con la misma bomba y el tanque más chico que cubre v_total (L)."""
    k = clave(bomba)
    c = sorted([h for h in catalogo()["hf"] if h["bomba"] == k], key=lambda h: h["tanque_l"])
    return next((h for h in c if h["tanque_l"] >= (v_total or 0) - 1e-6), None)


def control_easy(sel, qd_lmin, h_desc, altura_usuario, succ=0.0):
    """Control electrónico de presión y flujo (tipo EASYPRESS): versión por altura del usuario más alto sobre el
    equipo y revisiones de gasto, potencia, fases y presión de cierre."""
    r = {"tipo": "easy", "avisos": []}
    v = next(((p, a) for p, a in EASY_VERSIONES if a >= altura_usuario - 1e-6), None)
    if v:
        r["p_arranque_bar"], r["altura_max"] = v
    else:
        r["avisos"].append(f"El mueble más alto queda {altura_usuario:.1f} m arriba del equipo: el control electrónico "
                           f"admite hasta {EASY_VERSIONES[-1][1]:g} m. Use hidroneumático o variador.")
    if qd_lmin > EASY_QMAX + 1e-6:
        r["avisos"].append(f"El gasto ({qd_lmin:.0f} l/min) pasa de los {EASY_QMAX:g} l/min del control electrónico.")
    if sel:
        b = sel["curva"]
        if sel.get("control"):
            r["nombre"] = sel["modelo"]
        else:
            r["nombre"] = f"{sel['modelo']} + EASYPRESS" + (f" {v[0]:g} bar" if v else "")
        if b.get("fases", 1) != 1 and not sel.get("control"):
            r["avisos"].append("El control electrónico es para bombas monofásicas.")
        if b["hp"] > EASY_HPMAX + 1e-6:
            r["avisos"].append(f"El control electrónico admite bombas de hasta {EASY_HPMAX:g} HP.")
        if b["h_m"][0] - succ > EASY_PMAX + 1e-6:
            r["avisos"].append(f"La presión de cierre de la bomba ({b['h_m'][0] - succ:.0f} m) pasa de 10 bar.")
        if "integrado" in sel.get("control", "") and altura_usuario > 10.0 + 1e-6:
            r["avisos"].append("TOP MULTI-TECH: máximo 10 m entre la bomba y el usuario más alto.")
    return r


def _vel(b, q, h):
    """Relación de velocidad s (n/n0) con la que la bomba da h a q: s²·H(q/s) = h (leyes de afinidad)."""
    qs, hs = b["q_lmin"], b["h_m"]

    def f(s):
        x = interp(qs, hs, q / s)
        return (s * s * x if x is not None else -1e9) - h
    if f(1.0) < 0:
        return None
    a, c = 0.05, 1.0
    if f(a) > 0:
        return a
    for _ in range(60):
        m = (a + c) / 2
        if f(m) > 0:
            c = m
        else:
            a = m
    return c


def control_vv(sel, qd_lmin, h1, h_ajuste, q_min_lmin=6.0, n_bombas=1):
    """Presión constante con variador de frecuencia: la bomba trabaja sobre la línea H = ajuste; velocidad a gasto
    de diseño y a gasto mínimo (un mueble) por leyes de afinidad; tanque de membrana chico."""
    r = {"tipo": "vv", "h_ajuste": h_ajuste, "h1": h1, "q_min": q_min_lmin, "avisos": []}
    if not sel:
        return r
    b = sel["curva"]
    s_d = _vel(b, qd_lmin, h1)
    s_m = _vel(b, min(q_min_lmin, qd_lmin), h1)
    r.update(s_d=s_d, s_min=s_m, f_d=(s_d or 0) * 60.0, f_min=(s_m or 0) * 60.0,
             hp_d=b["hp"] * (s_d or 1) ** 3, nombre=f"{sel['modelo']} + variador de frecuencia")
    if s_d and s_d > 0.98:
        r["avisos"].append("A gasto de diseño la bomba trabaja prácticamente a velocidad máxima: no queda margen.")
    if s_m and s_m < 0.5:
        r["avisos"].append(f"A gasto mínimo trabajaría a {s_m * 60:.0f} Hz; abajo de 25-30 Hz el variador para la "
                           f"bomba por bajo flujo (normal: el tanque cubre consumos chicos).")
    # tanque de membrana chico: orientativo ~10 % del gasto máximo en l/min (mínimo 8 L); el definitivo, el del fabricante
    v = max(8.0, 0.10 * qd_lmin * max(n_bombas, 1))
    cierre = b["h_m"][0]
    cands = sorted([t for t in catalogo()["tanques"] if t.get("p_max", 99) * 10.2 >= min(cierre, h_ajuste * 1.3)],
                   key=lambda t: t["galones"])
    t = next((t for t in cands if t["galones"] * GAL >= v), None)
    r.update(v_tanque=v, tanque=t, precarga=max(h_ajuste * 0.7, 0.0))
    return r


def curva_sistema(q1_ls, h1, hf1):
    qd = q1_ls * 60.0
    Hs = max(h1 - hf1, 0.0)
    k = (h1 - Hs) / (qd * qd) if qd > 0 else 0.0
    return Hs, k


# ---------------------------------------------------------------- tanques --
def tanque_hidro(q_lmin, p_arr, p_paro, arranques_h=20.0, n_bombas=1):
    """Tanque precargado: volumen útil = Q·Tc/4 (ciclo más corto cuando la demanda es la mitad del gasto de la
    bomba), con Tc = 60 / arranques por hora (min). Precarga 2 m (0.2 bar) abajo del arranque. Volumen total por
    la ley de Boyle con presiones absolutas."""
    tc = 60.0 / max(arranques_h, 1.0)
    vu = q_lmin * tc / 4.0 / max(n_bombas, 1)
    pre = max(p_arr - 2.0, 0.0)
    a, b, c = pre + PATM, p_arr + PATM, p_paro + PATM
    fe = a / b - a / c                                # factor de extracción
    vt = vu / fe if fe > 0 else None
    r = {"tc_min": tc, "v_util": vu, "precarga": pre, "factor": fe, "v_total": vt, "tanque": None, "n_tanques": 0}
    if vt:
        cands = sorted([t for t in catalogo()["tanques"] if t.get("p_max", 99.0) * 10.2 >= p_paro - 1e-6],
                       key=lambda t: t["galones"])
        sel = next((t for t in cands if t["galones"] * GAL >= vt and fe <= t["fa"] + 1e-9), None)
        if sel:
            r.update(tanque=sel, n_tanques=1)
        elif cands:
            g = cands[-1]
            r.update(tanque=g, n_tanques=int(math.ceil(vt / (g["galones"] * GAL))))
    return r


# ---------------------------------------------------- estaciones de elevación --
def _tipo_agua(t):
    t = (t or "").lower()
    return "trituradora" if "tritur" in t else (t.replace("drenaje", "").strip() or "claras")


def estaciones():
    return sorted({x["estacion"] for x in catalogo()["sar"]}, key=lambda e: _num(e.split()[-1]))


def seleccionar_sar(estacion, agua, q1_ls, h1, hf1, n=5):
    """Bombas que admite la estación prefabricada (SAR) para ese tipo de agua y que dan q1 a h1. Usa la curva del
    catálogo de drenaje si la bomba está; si no, una curva aproximada H = Hmax·(1 − (Q/Qmax)²) con los datos de la
    ficha de la estación (solo traen gasto y altura máximos)."""
    qd = q1_ls * 60.0
    Hs = max(h1 - hf1, 0.0)
    k = (h1 - Hs) / (qd * qd) if qd > 0 else 0.0
    por_clave = {clave(b["modelo"]): b for b in catalogo()["bombas"] if b.get("uso", "").startswith("drenaje")}
    r = []
    for x in catalogo()["sar"]:
        if x["estacion"].upper() != str(estacion).upper():
            continue
        if agua and _tipo_agua(x["agua"]) not in AGUAS.get(agua, (agua,)):
            continue
        b = por_clave.get(clave(x["bomba"]))
        aprox = b is None
        if aprox:
            qs = [x["q_max"] * i / 10 for i in range(11)]
            b = {"marca": x["marca"], "modelo": x["bomba"], "hp": x["hp"], "fases": 1, "q_lmin": qs,
                 "h_m": [x["h_max"] * (1 - (q / x["q_max"]) ** 2) for q in qs]}
        hq = interp(b["q_lmin"], b["h_m"], qd)
        if hq is None or hq < h1 - 1e-6:
            continue
        po = punto_operacion(b, Hs, k)
        if not po:
            continue
        q, H, fuera = po
        r.append({"marca": x["marca"], "modelo": f"{x['estacion']} - {x['bomba']}", "bomba": x["bomba"],
                  "hp": x["hp"], "fases": 1, "q_op": q / 60.0, "h_op": H, "h_diseno": hq,
                  "sobra": (q / qd - 1.0) if qd else 0.0, "fuera": fuera, "curva": b, "aprox": aprox,
                  "estacion": x["estacion"], "litros": x["litros"], "n_est": x["n"], "impulsion": x["impulsion"],
                  "entrada": x["entrada"], "agua": x["agua"], "uso": "drenaje", "control": "flotador"})
    r.sort(key=lambda x: (x["fuera"], x["hp"], x["sobra"]))
    return r[:n]



# ------------------------------------------------- bombas de recirculación --
def recirculacion():
    """Circuladores de agua caliente de los catálogos de fábrica recirculacion_*.csv (y catalogo_recirculacion.csv
    del usuario, que manda)."""
    if "recirc" in _cache:
        return _cache["recirc"]
    out = []
    filas = list(_filas_fabrica("recirculacion_")) + list(_filas("catalogo_recirculacion.csv"))
    for r in filas:
        x = _bomba_csv(r, "recirculacion")
        if x:
            out = [y for y in out if y["modelo"].upper() != x["modelo"].upper()] + [x]
    _cache["recirc"] = out
    return out


def potencia_w(b):
    """Potencia eléctrica (W) para ordenar: kW del catálogo, o HP; sin dato va al final."""
    return b["kw"] * 1000.0 if b.get("kw") else (b["hp"] * 745.7 if b.get("hp") else 1e6)


def seleccionar_recirculacion(q_lmin, h, n=6):
    """Circuladores que dan q (l/min) a h (m). El retorno es un circuito cerrado: la curva del sistema es k·q²
    (sin carga estática). Ordenados del de menor potencia al mayor."""
    if q_lmin <= 0 or h <= 0:
        return []
    k = h / (q_lmin * q_lmin)
    r = []
    for b in recirculacion():
        hq = interp(b["q_lmin"], b["h_m"], q_lmin)
        if hq is None or hq < h - 1e-6:
            continue
        po = punto_operacion(b, 0.0, k)
        if not po:
            continue
        q, H, fuera = po
        r.append({"marca": b["marca"], "modelo": b["modelo"], "hp": b["hp"], "kw": b.get("kw", 0.0),
                  "w": potencia_w(b), "q_op": q / 60.0, "h_op": H, "h_diseno": hq, "sobra": q / q_lmin - 1.0,
                  "fuera": fuera, "curva": b, "serie": b.get("serie", ""), "ficha": b.get("ficha", "")})
    r.sort(key=lambda x: (x["fuera"], x["w"], x["curva"]["h_m"][0]))
    return r[:n]


# ----------------------------------------------------------- calentadores --
def calentador_sugerido(tipo, requerido, energia=None):
    """El más chico del tipo pedido con capacidad >= requerido; a igual capacidad, los de marca antes que las medidas
    genéricas. energia: "gas" / "electrico" filtra (los genéricos y los del usuario cuentan como gas)."""
    c = [x for x in catalogo()["calentadores"] if x["tipo"] == tipo
         and (energia is None or x.get("energia", "gas") == energia)]
    c.sort(key=lambda x: x["cap"])
    ok = [x for x in c if x["cap"] >= requerido - 1e-6]
    return next((x for x in ok if x.get("marca")), None) or next(iter(ok), None)   # de marca; si no alcanza, genérico


def calentadores_opciones(tipo, requerido, n=6):
    """Calentadores de marca del tipo pedido que cubren lo requerido: primero los de gas (del más chico al más
    grande) y luego los eléctricos. Máximo n."""
    c = [x for x in catalogo()["calentadores"] if x["tipo"] == tipo and x.get("marca")
         and x["cap"] >= requerido - 1e-6]
    c.sort(key=lambda x: (x.get("energia", "gas") != "gas", x["cap"], x.get("kw") or 0))
    gas = [x for x in c if x.get("energia", "gas") == "gas"][:4]
    ele = [x for x in c if x.get("energia", "gas") != "gas"]
    return (gas + ele)[:n]


# ---------------------------------------------------------------- gráfica --
def grafica(b, ancho=1400, alto=760):
    """PNG (bytes) con la curva del sistema, las curvas de las bombas sugeridas y el punto de diseño."""
    import io
    from PIL import Image, ImageDraw, ImageFont
    sel = (b.get("seleccion") or [])[:3]
    qd = b["q1"] * 60.0
    Hs, hf = b.get("Hs", b["h1"]), b.get("hf", 0.0)
    k = hf / (qd * qd) if qd > 0 else 0.0
    qmax = max([qd * 1.6] + [s["curva"]["q_lmin"][-1] for s in sel])
    hmax = max([b["h1"] * 1.4] + [max(s["curva"]["h_m"]) for s in sel]) * 1.08
    img = Image.new("RGB", (ancho, alto), "white")
    d = ImageDraw.Draw(img)
    try:
        f = ImageFont.truetype("arial.ttf", 22)
        fs = ImageFont.truetype("arial.ttf", 18)
    except OSError:
        f = fs = ImageFont.load_default()
    x0, y0, x1, y1 = 110, 40, ancho - 330, alto - 90
    X = lambda q: x0 + (x1 - x0) * q / qmax
    Yp = lambda h: y1 - (y1 - y0) * h / hmax
    paso_q = _paso(qmax)
    paso_h = _paso(hmax)
    q = 0.0
    while q <= qmax + 1e-9:
        d.line([(X(q), y0), (X(q), y1)], fill=(225, 225, 225))
        d.text((X(q) - 14, y1 + 8), f"{q:g}", fill="black", font=fs)
        q += paso_q
    h = 0.0
    while h <= hmax + 1e-9:
        d.line([(x0, Yp(h)), (x1, Yp(h))], fill=(225, 225, 225))
        d.text((x0 - 60, Yp(h) - 10), f"{h:g}", fill="black", font=fs)
        h += paso_h
    d.rectangle([x0, y0, x1, y1], outline="black", width=2)
    d.text(((x0 + x1) / 2 - 60, y1 + 40), "Q (l/min)", fill="black", font=f)
    d.text((10, y0 - 34), "H (m)", fill="black", font=f)
    leyenda = []
    pts = [(X(q), Yp(Hs + k * q * q)) for q in [qmax * i / 80 for i in range(81)] if Hs + k * q * q <= hmax]
    if len(pts) > 1:
        d.line(pts, fill=(20, 20, 20), width=4)
    leyenda.append(((20, 20, 20), "Curva del sistema"))
    colores = [(0, 90, 200), (210, 90, 0), (0, 150, 70)]
    for s, c in zip(sel, colores):
        cv = s["curva"]
        d.line([(X(a), Yp(hh)) for a, hh in zip(cv["q_lmin"], cv["h_m"])], fill=c, width=4)
        qo, ho = s["q_op"] * 60.0, s["h_op"]
        d.ellipse([X(qo) - 8, Yp(ho) - 8, X(qo) + 8, Yp(ho) + 8], outline=c, width=4)
        leyenda.append((c, f"{s['modelo']} ({s['hp']:g} HP)"))
    d.ellipse([X(qd) - 9, Yp(b["h1"]) - 9, X(qd) + 9, Yp(b["h1"]) + 9], fill=(200, 0, 0))
    leyenda.append(((200, 0, 0), f"Diseño {qd:.0f} l/min a {b['h1']:.1f} m"))
    ct = b.get("ctl") or {}
    if ct.get("tipo") == "vv" and ct.get("h1") and ct["h1"] <= hmax:
        d.line([(x0, Yp(ct["h1"])), (x1, Yp(ct["h1"]))], fill=(120, 0, 160), width=3)
        leyenda.append(((120, 0, 160), f"Presión constante {ct['h_ajuste']:.1f} m"))
        if ct.get("s_min") and sel:
            cv = sel[0]["curva"]
            for sx in sorted({round(ct["s_min"], 2), round(ct.get("s_d") or 1, 2)}):
                pts2 = [(X(q * sx), Yp(h * sx * sx)) for q, h in zip(cv["q_lmin"], cv["h_m"]) if h * sx * sx <= hmax]
                if len(pts2) > 1:
                    d.line(pts2, fill=(170, 170, 230), width=2)
                    d.text((pts2[0][0] + 6, pts2[0][1] - 22), f"{sx * 60:.0f} Hz", fill=(90, 90, 160), font=fs)
    if b.get("p_arranque") is not None:
        for p, txt, c in ((b["p_arranque"] + b["succ"], "Arranque", (120, 120, 120)),
                          (b["p_paro"] + b["succ"], "Paro", (160, 160, 160))):
            if p <= hmax:
                d.line([(x0, Yp(p)), (x1, Yp(p))], fill=c, width=2)
                d.text((x1 - 110, Yp(p) - 24), txt, fill=c, font=fs)
    yy = y0
    for c, t in leyenda:
        d.line([(x1 + 20, yy + 12), (x1 + 60, yy + 12)], fill=c, width=5)
        d.text((x1 + 70, yy), t, fill="black", font=fs)
        yy += 34
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


def _paso(v):
    for p in (1, 2, 5, 10, 20, 25, 50, 100, 200, 500):
        if v / p <= 10:
            return float(p)
    return 1000.0
