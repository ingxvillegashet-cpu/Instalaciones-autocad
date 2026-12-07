# -*- coding: utf-8 -*-
"""Proyecto de ejemplo: casa de dos niveles con azotea (8 × 10 m)."""
from modelo import Proyecto, proyecto_nuevo


def _rect(x0, y0, x1, y1):
    return [x0, -y0, x1, -y0, x1, -y1, x0, -y1, x0, -y0]


def _plano(muros, textos):
    return {"tipo": "dxf", "prims": {"MUROS": {"p": muros, "t": []},
                                      "TEXTOS": {"p": [], "t": [(x, -y, 0.22, 0, t) for x, y, t in textos]}},
            "s": 1.0, "ox": 0.0, "oy": 0.0, "opacidad": 1.0, "capas": {"MUROS": True, "TEXTOS": True},
            "archivo": "ejemplo (dibujo interno)"}


def crear():
    pr = Proyecto(proyecto_nuevo())
    pr.d["nombre"] = "Casa habitación de ejemplo"
    pb = pr.d["niveles"][0]
    pb["fondo"] = _plano(
        [_rect(0, 0, 8, 10), [0, -2, 2.5, -2, 2.5, 0], [5, 0, 5, -3.5, 8, -3.5], [3, -3.5, 3, -6.5, 4.2, -6.5],
         [0, -6.5, 8, -6.5]],
        [(0.3, 2.4, "BAÑO"), (5.3, 3.0, "COCINA"), (1.0, 4.5, "SALA-COMEDOR"), (5.3, 8.5, "PATIO DE SERVICIO")])
    pa = pr.agregar_nivel("Planta alta", 2.80)
    pa["fondo"] = _plano([_rect(0, 0, 8, 10), [0, -2, 2.5, -2, 2.5, 0], [4, 0, 4, -6.5], [0, -6.5, 8, -6.5]],
                         [(0.3, 2.4, "BAÑO"), (4.6, 3.0, "RECÁMARA 1"), (0.6, 4.5, "RECÁMARA 2")])
    az = pr.agregar_nivel("Azotea", 5.60)
    az["fondo"] = _plano([_rect(0, 0, 8, 10), _rect(2.4, 1.9, 3.6, 3.1)], [(2.3, 3.5, "TINACO"), (5.0, 1.4, "TANQUE GAS")])
    L1, L2, L3 = pb["id"], pa["id"], az["id"]

    def mueble(nivel, tipo, x, y, **props):
        m = pr.agregar_mueble(nivel, x, y, tipo)
        m["props"].update(props)
        return m

    wc1 = mueble(L1, "wc_t", 0.5, 0.4)
    lv1 = mueble(L1, "lav", 1.4, 0.35)
    rg1 = mueble(L1, "reg", 2.1, 1.6)
    fr = mueble(L1, "freg", 6.5, 0.35)
    ld = mueble(L1, "lavd", 7.6, 9.6)
    la = mueble(L1, "lavad", 6.8, 9.6)
    cal = mueble(L1, "cal_p", 7.9, 8.5)
    col = mueble(L1, "col", 7.2, 8.8)
    es = mueble(L1, "estufa", 5.8, 0.35)
    wc2 = mueble(L2, "wc_t", 0.5, 0.4)
    lv2 = mueble(L2, "lav", 1.4, 0.35)
    rg2 = mueble(L2, "reg", 2.1, 1.6)
    cp1 = mueble(L3, "col_pl", 0.5, 9.5, area=40.0)
    cp2 = mueble(L3, "col_pl", 7.5, 9.5, area=40.0)

    def red(sis, nivel, pts):
        """pts: lista de (x, y) o muebles o nodos; los une en secuencia y regresa los nodos."""
        nodos = []
        for p in pts:
            if isinstance(p, dict) and "tipo" in p and p.get("id", "").startswith("M"):
                n = pr.nodo_de_mueble(p, sis)
            elif isinstance(p, dict):
                n = p
            else:
                n = None
                for q in pr.d["nodos"]:
                    if q["sis"] == sis and q["nivel"] == nivel and abs(q["x"] - p[0]) < 1e-6 and abs(q["y"] - p[1]) < 1e-6:
                        n = q
                if n is None:
                    n = pr.agregar_nodo(sis, nivel, p[0], p[1])
            if nodos:
                pr.agregar_tramo(sis, nodos[-1]["id"], n["id"])
            nodos.append(n)
        return nodos

    def nodo(sis, nivel, x, y, **kw):
        return pr.agregar_nodo(sis, nivel, x, y, **kw)

    # ---------------------------------------------------------- agua fría --
    tin = nodo("af", L3, 3.0, 2.5, tipo="fuente", fuente="tinaco", p0=0.0, h=4.0)
    r_pa = nodo("af", L2, 3.0, 2.5, h=0.3)
    r_pb = nodo("af", L1, 3.0, 2.5, h=0.3)
    pr.agregar_tramo("af", tin["id"], r_pa["id"])
    pr.agregar_tramo("af", r_pa["id"], r_pb["id"])
    for L, r, wc, lv, rg in ((L2, r_pa, wc2, lv2, rg2), (L1, r_pb, wc1, lv1, rg1)):
        red("af", L, [r, (2.6, 2.5), (2.6, 1.6), (2.6, 0.9), (1.4, 0.9), (0.5, 0.9), wc])
        red("af", L, [(2.6, 1.6), rg])
        red("af", L, [(1.4, 0.9), lv])
    red("af", L1, [r_pb, (6.5, 2.5), fr])
    red("af", L1, [(6.5, 2.5), (7.6, 2.5), (7.6, 8.5), (7.6, 9.0), ld])
    red("af", L1, [(7.6, 8.5), cal])
    red("af", L1, [(7.6, 9.0), (6.8, 9.0), la])

    # ------------------------------------------------------- agua caliente --
    red("ac", L1, [cal, (7.75, 8.5), (7.75, 2.65), (6.65, 2.65), fr])
    red("ac", L1, [(6.65, 2.65), (3.15, 2.65), (2.75, 2.65), (2.75, 1.6), rg1])
    red("ac", L1, [(2.75, 1.6), (2.75, 1.05), (1.4, 1.05), lv1])
    red("ac", L1, [(7.75, 8.5), (7.75, 9.15), (6.8, 9.15), la])
    h_pa = nodo("ac", L2, 3.15, 2.65, h=0.3)
    n_pb = [q for q in pr.d["nodos"] if q["sis"] == "ac" and q["nivel"] == L1 and q["x"] == 3.15][0]
    pr.agregar_tramo("ac", n_pb["id"], h_pa["id"])
    red("ac", L2, [h_pa, (2.75, 2.65), (2.75, 1.6), rg2])
    red("ac", L2, [(2.75, 1.6), (2.75, 1.05), (1.4, 1.05), lv2])

    # ---------------------------------------------------------- sanitario --
    des = nodo("san", L1, 4.0, -0.8, tipo="fuente", fuente="descarga", h=-0.6)
    for L, wc, lv, rg in ((L2, wc2, lv2, rg2), (L1, wc1, lv1, rg1)):
        red("san", L, [wc, (0.5, 1.3), (1.4, 1.3), (2.1, 1.3), (3.3, 1.3)])
        red("san", L, [lv, (1.4, 1.3)])
        red("san", L, [rg, (2.1, 1.3)])
    b_pa = [q for q in pr.d["nodos"] if q["sis"] == "san" and q["nivel"] == L2 and q["x"] == 3.3][0]
    b_pb = [q for q in pr.d["nodos"] if q["sis"] == "san" and q["nivel"] == L1 and q["x"] == 3.3][0]
    pr.agregar_tramo("san", b_pa["id"], b_pb["id"])
    red("san", L1, [b_pb, (4.0, 1.3), des])
    red("san", L1, [fr, (6.5, 1.3), (4.0, 1.3)])
    red("san", L1, [ld, col, (7.2, 1.3), (6.5, 1.3)])
    red("san", L1, [la, col])
    for q in pr.d["nodos"]:                      # registro en el entronque y cambio de dirección
        if q["sis"] == "san" and q["nivel"] == L1 and (q["x"], q["y"]) == (4.0, 1.3):
            q.update({"tipo": "accesorio", "acc": "registro"})

    # ------------------------------------------------------------ pluvial --
    red("pluv", L3, [cp1, (4.0, 9.5), cp2])
    b_az = [q for q in pr.d["nodos"] if q["sis"] == "pluv" and q["x"] == 4.0][0]
    b_pb = nodo("pluv", L1, 4.0, 9.5)
    pr.agregar_tramo("pluv", b_az["id"], b_pb["id"])
    pozo = nodo("pluv", L1, 4.0, 11.0, tipo="fuente", fuente="descarga", h=-0.6)
    pr.agregar_tramo("pluv", b_pb["id"], pozo["id"])

    # ---------------------------------------------------------------- gas --
    tq = nodo("gas", L3, 5.5, 1.0, tipo="fuente", fuente="tanque", zona="baja", p0=27.91, h=0.0)
    g1 = red("gas", L3, [tq, (7.9, 1.0)])[-1]
    g2 = nodo("gas", L1, 7.9, 1.0)
    pr.agregar_tramo("gas", g1["id"], g2["id"])
    red("gas", L1, [g2, (5.8, 1.0), es])
    red("gas", L1, [g2, cal])
    pr.d["material"]["gas"] = "cu_l"
    # nombre de columna en las subidas y bajadas (SAF-1, BAN-1…)
    for t in pr.d["tramos"]:
        if pr.es_vertical(t):
            a, b = pr.nod[t["a"]], pr.nod[t["b"]]
            nombre = a.get("columna") or b.get("columna") or pr.nombre_columna_nuevo(t["sis"])
            a["columna"] = b["columna"] = nombre
    for m in pr.d["muebles"]:
        pr.recolocar_conexiones(m)
    return pr


if __name__ == "__main__":
    import calculos
    pr = crear()
    r = calculos.calcular_todo(pr)
    for s, x in r.items():
        print(s, "|", x["resumen"])
        for m in x["mensajes"]:
            print("   ", m)
