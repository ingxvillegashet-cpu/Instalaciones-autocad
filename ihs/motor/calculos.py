# -*- coding: utf-8 -*-
"""Motor de cálculo.

- Agua fría y caliente: método de Hunter (UM → gasto), Darcy-Weisbach con Swamee-Jain y rugosidad del
  fabricante, pérdidas locales como % de la fricción, revisión de velocidad y de presión en cada mueble.
  Si un mueble queda sin presión se aumentan diámetros del recorrido crítico.
- Contra incendio: gasto de los hidrantes activos (simultáneos), mismo método hidráulico.
- Sanitario: unidades de descarga por diámetro y pendiente; bajadas por capacidad de columna.
- Pluvial: método racional Q = C·i·A y Manning a tirante parcial; bajadas por capacidad.
- Gas: baja presión con Dr. Pole (%ΔP = F·L·Q²) o Renouard lineal; alta presión regulada con
  Renouard cuadrática (P1² − P2² = 48.6·S·L·Q^1.82·D^−4.82, presiones absolutas en bar).

Las redes se resuelven como árbol desde la fuente o la descarga.
"""
import math
import re
from collections import defaultdict

import catalogos as K

G = 9.81
MBAR_POR_GCM2 = 0.980665
BAR_POR_KGCM2 = 0.980665
PATM_BAR = 1.01325


# ------------------------------------------------------------------ utilidades --
def interp(tabla, x):
    if x <= tabla[0][0]:
        return tabla[0][1]
    for (x0, y0), (x1, y1) in zip(tabla, tabla[1:]):
        if x <= x1:
            return y0 + (y1 - y0) * (x - x0) / (x1 - x0)
    (x0, y0), (x1, y1) = tabla[-2], tabla[-1]
    return y1 + (y1 - y0) * (x - x1) / (x1 - x0)


def gasto_hunter(um, fluxometro):
    tabla = K.HUNTER_FLUX if fluxometro and um >= 5 else K.HUNTER_TANQUE
    return interp(tabla, um) * K.GPM_A_LPS


def es_inifed(P):
    return K.norma(P) == 1


def gasto_um(P, um, fluxometro):
    """Gasto probable (l/s) para las UM acumuladas según la normativa elegida."""
    if es_inifed(P):
        return interp(K.INIFED_Q_FLUX if fluxometro else K.INIFED_Q_SIN, um)
    return gasto_hunter(um, fluxometro)


def manning_presion(Q_lps, di_mm, L, n):
    """INIFED 2.7: hf = 10.293·n²·L·Q²/d^(16/3) con Q en m³/s y d en m. Devuelve (hf, v)."""
    if Q_lps <= 0 or di_mm <= 0:
        return 0.0, 0.0
    D = di_mm / 1000.0
    Q = Q_lps / 1000.0
    return 10.293 * n * n * L * Q * Q / D ** (16.0 / 3.0), Q / (math.pi * D * D / 4.0)


def k_accesorio(n):
    """Coeficiente K de pérdida local del accesorio en el nodo (0 si no es accesorio)."""
    if n.get("tipo") != "accesorio":
        return 0.0
    k = n.get("K")
    return float(k if k is not None else K.ACCESORIOS.get(n.get("acc"), {}).get("K", 0.0))


def darcy(Q_lps, di_mm, L, eps_mm, nu):
    """Devuelve (hf en m, v en m/s, f)."""
    if Q_lps <= 0 or di_mm <= 0:
        return 0.0, 0.0, 0.0
    D = di_mm / 1000.0
    v = Q_lps / 1000.0 / (math.pi * D * D / 4.0)
    Re = v * D / nu
    if Re < 2300:
        f = 64.0 / Re
    else:
        f = 0.25 / math.log10(eps_mm / 1000.0 / (3.7 * D) + 5.74 / Re ** 0.9) ** 2
    return f * L / D * v * v / (2 * G), v, f


def manning_parcial(di_mm, s_pct, n, yD):
    """Gasto (l/s) y velocidad (m/s) con tirante y/D."""
    D = di_mm / 1000.0
    s = max(s_pct, 1e-6) / 100.0
    yD = min(max(yD, 0.05), 1.0)
    if yD >= 0.999:
        A = math.pi * D * D / 4
        R = D / 4
    else:
        th = 2 * math.acos(1 - 2 * yD)
        A = D * D / 8 * (th - math.sin(th))
        R = A / (D * th / 2)
    v = (1 / n) * R ** (2 / 3) * math.sqrt(s)
    return v * A * 1000.0, v


def nuevo_resultado(sis):
    return {"sis": sis, "tramos": {}, "nodos": {}, "mensajes": [], "ok": True, "resumen": "", "calculado": True}


def msg(res, tipo, texto):
    res["mensajes"].append((tipo, texto))
    if tipo == "error":
        res["ok"] = False


def arbol(pr, sis, raiz):
    ady = defaultdict(list)
    for t in pr.d["tramos"]:
        if t["sis"] == sis and not t.get("retorno"):
            ady[t["a"]].append((t, t["b"]))
            ady[t["b"]].append((t, t["a"]))
    orden, padre, tpadre, hijos = [raiz], {raiz: None}, {}, defaultdict(list)
    en_arbol = set()
    i = 0
    while i < len(orden):
        u = orden[i]
        i += 1
        for t, v in ady[u]:
            if v in padre:
                continue
            padre[v] = u
            tpadre[v] = t["id"]
            en_arbol.add(t["id"])
            hijos[u].append(v)
            orden.append(v)
    tramos_sis = [t for t in pr.d["tramos"] if t["sis"] == sis and not t.get("retorno")]
    lazos = [t["id"] for t in tramos_sis if t["id"] not in en_arbol and t["a"] in padre and t["b"] in padre]
    sueltos = [t["id"] for t in tramos_sis if t["a"] not in padre and t["b"] not in padre]
    return {"orden": orden, "padre": padre, "tpadre": tpadre, "hijos": hijos, "lazos": lazos, "sueltos": sueltos}


def _avisos_arbol(res, A):
    if A["lazos"]:
        msg(res, "aviso", f"La red tiene {len(A['lazos'])} tramo(s) que cierran circuito; se calcularon como "
                          f"ramificada y esos tramos se ignoran: {', '.join(A['lazos'][:8])}.")
    if A["sueltos"]:
        msg(res, "aviso", f"{len(A['sueltos'])} tramo(s) no están conectados a la fuente o descarga: "
                          f"{', '.join(A['sueltos'][:8])}.")


def _indice_diam(sizes, etiqueta):
    for i, s in enumerate(sizes):
        if s[0] == etiqueta:
            return i
    return None


def _nombre_nodo(pr, n):
    if n.get("mueble") and n["mueble"] in pr.mue:
        m = pr.mue[n["mueble"]]
        nom = re.sub(r"\s*\[\d+\]$", "", K.MUEBLES[m['tipo']]['nombre'])
        pp = m.get("props") or {}
        if m["tipo"].startswith("cal_d") and pp.get("litros"):
            nom = f"Calentador de depósito {float(pp['litros']):g} L"
        elif m["tipo"].startswith("cal_p") and pp.get("lmin"):
            nom = f"Calentador de paso {float(pp['lmin']):g} l/min"
        return f"{nom} ({m.get('_id') or m['id']})"
    if n["tipo"] == "fuente":
        return f"Descarga ({n['id']})" if n.get("sis") in ("san", "pluv") else f"Fuente ({n['id']})"
    if n["tipo"] == "regulador":
        return f"Regulador ({n['id']})"
    if n.get("acc") == "registro" and n.get("nombre_reg"):
        return f"registro {n['nombre_reg']}"
    return n["id"]


# ===================================================================== AGUA ===
def raiz_agua(pr, sis):
    fuentes = [n for n in pr.d["nodos"] if n["sis"] == sis and n["tipo"] == "fuente"]
    if sis == "ac":
        for n in pr.d["nodos"]:
            if n["sis"] == "ac" and n.get("mueble") in pr.mue and \
                    K.MUEBLES[pr.mue[n["mueble"]]["tipo"]].get("calentador"):
                fuentes.append(n)
    return fuentes


def calc_agua(pr, sis, ctx=None, raiz_forzada=None):
    ctx = ctx or {}
    P = pr.P
    res = nuevo_resultado(sis)
    fuentes = raiz_agua(pr, sis)
    if raiz_forzada:
        fuentes = [pr.nod[raiz_forzada]]
    tramos_sis = [t for t in pr.d["tramos"] if t["sis"] == sis]
    if not tramos_sis:
        res["calculado"] = False
        res["resumen"] = "Sin tramos dibujados."
        return res
    if not fuentes:
        msg(res, "error", "Coloque una fuente (tinaco, hidroneumático, toma o calentador) para calcular.")
        res["resumen"] = "Falta la fuente."
        return res
    if len(fuentes) > 1:
        msg(res, "aviso", f"Hay {len(fuentes)} fuentes; se calcula desde {fuentes[0]['id']}.")
    raiz = fuentes[0]["id"]
    A = arbol(pr, sis, raiz)
    if raiz_forzada:
        A_av = dict(A)
        A_av["sueltos"] = []                       # los demás tramos son de otra red (otro calentador)
        _avisos_arbol(res, A_av)
    else:
        _avisos_arbol(res, A)

    # ------------------------------------------------------ demanda local --
    loc = {}
    pmin_proy = float(P.get("pmin_proy", 0) or 0) if sis in ("af", "ac") else 0.0
    if pmin_proy > 0:
        msg(res, "info", f"Presión mínima de proyecto en muebles: {pmin_proy:g} m.c.a. (se usa la mayor entre "
                         f"esta y la del mueble).")
    for nid in A["orden"]:
        n = pr.nod[nid]
        d = {"um": 0.0, "q": 0.0, "qc": 0.0, "flux": False, "n": 0, "pmin": None}
        m = pr.mue.get(n.get("mueble")) if n.get("mueble") else None
        if m and nid != raiz:
            cat = K.MUEBLES[m["tipo"]]
            if cat.get("continuo") and sis in ("af", "ac"):
                d["qc"] = float(pr.dato_mueble(m, "q", 1.0))       # equipo: gasto continuo, sin UM
            elif sis == "pci":
                if pr.dato_mueble(m, "activo", True):
                    d["q"] = float(pr.dato_mueble(m, "q", 2.82))
                    d["n"] = 1
            elif cat.get("calentador") and sis == "af":
                d["um"] = float(ctx.get("um_cal", {}).get(m["id"], 0.0)) or float(pr.dato_mueble(m, "umF", 0))
                d["qc"] = float(ctx.get("qc_cal", {}).get(m["id"], 0.0))
                d["q"] = float(ctx.get("q_cal", {}).get(m["id"], 0.0)) or float(pr.dato_mueble(m, "q", 0.25))
                d["n"] = 1
                if d["qc"] > 0 and d["um"] <= 0:      # el calentador solo alimenta equipos de gasto continuo
                    d["n"], d["q"] = 0, 0.0
            else:
                d["um"] = float(pr.dato_mueble(m, "umF" if sis == "af" else "umC", 0))
                if d["um"] > 0 or sis != "ac":
                    d["q"] = float(pr.dato_mueble(m, "q", 0.1))
                    d["n"] = 1 if d["um"] > 0 else 0
                d["flux"] = bool(pr.dato_mueble(m, "fluxometro", False))
            d["pmin"] = float(pr.dato_mueble(m, "pmin", 2.0))
            if pmin_proy > 0 and not cat.get("calentador"):
                d["pmin"] = max(d["pmin"], pmin_proy)
        elif n.get("pmin") is not None:
            d["pmin"] = float(n["pmin"])
        loc[nid] = d

    ntc_pci_sim = 0
    if sis == "pci" and K.norma(P) == 2 and float(P.get("area_construida", 0)) > 0:
        ntc_pci_sim = next(n for lim, n in K.NTC_PCI_SIMULTANEOS if float(P["area_construida"]) <= lim)
        msg(res, "info", f"NTC CDMX 2.6.4: {P['area_construida']:g} m² construidos → {ntc_pci_sim} hidrante(s) "
                         f"simultáneo(s) de 2.82 l/s.")
    acc = {}
    for nid in reversed(A["orden"]):
        d = loc[nid]
        a = {"um": d["um"], "sq": d["q"], "mq": d["q"] if d["n"] else 0.0, "flux": d["flux"], "n": d["n"],
             "qc": d["qc"]}
        for c in A["hijos"][nid]:
            ac = acc[c]
            a["um"] += ac["um"]
            a["qc"] += ac["qc"]
            a["sq"] += ac["sq"]
            a["mq"] = max(a["mq"], ac["mq"])
            a["flux"] = a["flux"] or ac["flux"]
            a["n"] += ac["n"]
        acc[nid] = a

    def gasto(a):
        if a["n"] == 0:
            return a.get("qc", 0.0)             # solo equipos de gasto continuo (o nada)
        if sis == "pci":
            if ntc_pci_sim:
                return min(a["n"], ntc_pci_sim) * (a["mq"] or 2.82)
            return a["sq"]
        qh = gasto_um(P, a["um"], a["flux"])
        return max(a["mq"], min(qh, a["sq"])) + a.get("qc", 0.0)

    vmax = float(P.get(f"vmax_{sis}", 2.0))
    inifed = es_inifed(P) and sis != "pci"
    ntc = K.norma(P) == 2
    vmax_flux = max(vmax, float(P.get("vmax_flux", 3.0)))

    def vlim(v):
        return vmax_flux if inifed and acc[v]["flux"] else vmax
    ploc = float(P.get(f"ploc_{sis}", 25.0)) / 100.0
    nu = float(P.get("nu_ac" if sis == "ac" else "nu_af", 1.01e-6))
    di_min = float(P.get("di_min", 12.0))

    info = {}
    for v in A["orden"][1:]:
        t = pr.tra[A["tpadre"][v]]
        sizes = K.diametros(t["mat"])
        Q = gasto(acc[v])
        fijo = _indice_diam(sizes, t.get("diam")) if t.get("diam") else None
        if fijo is not None:
            idx = fijo
        else:
            idx = len(sizes) - 1
            di_norma = 0.0
            if sis == "pci" and ntc and acc[v]["n"]:
                di_norma = 0.9 * K.NTC_PCI_DIAM[min(acc[v]["n"] if not ntc_pci_sim else
                                                    min(acc[v]["n"], ntc_pci_sim), 4)]
            for i, s in enumerate(sizes):
                if (s[1] < di_min or s[1] < di_norma) and i < len(sizes) - 1:
                    continue
                vv = Q / 1000.0 / (math.pi * (s[1] / 1000) ** 2 / 4) if Q > 0 else 0
                if vv <= vlim(v):
                    idx = i
                    break
        info[v] = {"t": t, "sizes": sizes, "Q": Q, "idx": idx, "fijo": fijo is not None, "L": pr.longitud(t)}

    # diámetros no decrecientes hacia la fuente
    for v in reversed(A["orden"][1:]):
        it = info[v]
        if it["fijo"]:
            continue
        di_req = max((info[c]["sizes"][info[c]["idx"]][1] for c in A["hijos"][v]), default=0)
        while it["idx"] < len(it["sizes"]) - 1 and it["sizes"][it["idx"]][1] < di_req - 0.01:
            it["idx"] += 1

    root = pr.nod[raiz]
    if sis == "ac" and "p_cal" in ctx:
        p0 = ctx["p_cal"]
        msg(res, "info", f"Presión a la salida del calentador = {p0:.2f} m.c.a. (de la red de agua fría menos "
                         f"{P['dp_calentador']:.1f} m.c.a. de pérdida en el equipo).")
    elif sis == "ac" and ctx.get("final") and root.get("mueble"):
        p0 = float(root.get("p0", 10.0) or 10.0)
        msg(res, "aviso", f"El calentador {_nombre_nodo(pr, root)} no está conectado a la red de agua fría; se "
                          f"supuso {p0:g} m.c.a. a su salida. Conéctelo para calcular con la presión real.")
    else:
        p0 = float(root.get("p0", 0.0))
    H = {}
    manning = float(P.get("friccion_agua", 0)) >= 0.5 and sis != "pci"
    n_man = float(P.get("n_agua", 0.009))

    def hidraulica():
        H[raiz] = pr.cota(root) + p0
        for v in A["orden"][1:]:
            it = info[v]
            s = it["sizes"][it["idx"]]
            eps = K.MATERIALES[it["t"]["mat"]]["eps"]
            if manning:
                hf, vel = manning_presion(it["Q"], s[1], it["L"], n_man)
            else:
                hf, vel, f = darcy(it["Q"], s[1], it["L"], eps, nu)
            it["hf"] = hf * (1 + ploc) + k_accesorio(pr.nod[v]) * vel * vel / 19.62
            it["v"] = vel
            H[v] = H[A["padre"][v]] - it["hf"]

    hidraulica()
    deficit_nodos = [nid for nid in A["orden"] if loc[nid]["pmin"] is not None and nid != raiz]

    def peor():
        best, val = None, 0.0
        for nid in deficit_nodos:
            p = H[nid] - pr.cota(pr.nod[nid])
            dfc = loc[nid]["pmin"] - p
            if dfc > val + 1e-6:
                best, val = nid, dfc
        return best, val

    iteraciones = 0
    while iteraciones < 600:
        nid, val = peor()
        if nid is None:
            break
        camino = []
        x = nid
        while A["padre"][x] is not None:
            camino.append(x)
            x = A["padre"][x]
        cand = [v for v in camino if not info[v]["fijo"] and info[v]["idx"] < len(info[v]["sizes"]) - 1
                and info[v]["Q"] > 0]
        if not cand:
            break
        v = max(cand, key=lambda c: info[c]["hf"])
        if info[v]["hf"] < 0.005:
            break
        info[v]["idx"] += 1
        # el aumento sube hacia la fuente: aguas arriba nunca queda un diámetro menor (sin crecer y achicar)
        di_req, x = info[v]["sizes"][info[v]["idx"]][1], A["padre"][v]
        while A["padre"].get(x) is not None:
            it = info[x]
            if not it["fijo"]:
                while it["idx"] < len(it["sizes"]) - 1 and it["sizes"][it["idx"]][1] < di_req - 0.01:
                    it["idx"] += 1
            x = A["padre"][x]
        hidraulica()
        iteraciones += 1
    if iteraciones:
        msg(res, "info", f"Se aumentaron diámetros {iteraciones} vez(es) para dar presión mínima en muebles.")

    for v in A["orden"][1:]:
        it = info[v]
        t = it["t"]
        s = it["sizes"][it["idx"]]
        u = A["padre"][v]
        p_ini = H[u] - pr.cota(pr.nod[u])
        p_fin = H[v] - pr.cota(pr.nod[v])
        ok = it["v"] <= vlim(v) + 1e-6
        res["tramos"][t["id"]] = {
            "de": u, "a": v, "L": it["L"], "um": acc[v]["um"], "Q": it["Q"], "mat": t["mat"], "diam": s[0],
            "di": s[1], "v": it["v"], "hf": it["hf"], "p_ini": p_ini, "p_fin": p_fin, "ok": ok,
            "fijo": it["fijo"], "vertical": pr.es_vertical(t)}
        if not ok:
            msg(res, "error", f"Tramo {t['id']}: velocidad {it['v']:.2f} m/s mayor que {vlim(v):.2f} m/s con {s[0]} "
                              f"fijo.")
    peores = []
    for nid in A["orden"]:
        n = pr.nod[nid]
        p = H[nid] - pr.cota(n)
        r = {"p": p, "H": H[nid], "pmin": loc[nid]["pmin"], "ok": True, "nombre": _nombre_nodo(pr, n),
             "um": acc[nid]["um"], "Q": gasto(acc[nid])}
        if loc[nid]["pmin"] is not None and nid != raiz:
            r["ok"] = p >= loc[nid]["pmin"] - 1e-6
            peores.append((p - loc[nid]["pmin"], nid))
            if not r["ok"]:
                msg(res, "error", f"{r['nombre']}: presión {p:.2f} m.c.a. menor que la mínima "
                                  f"{loc[nid]['pmin']:.2f} m.c.a.")
        res["nodos"][nid] = r
    p_red = float(P.get("p_reductora", 40.0))
    altas = [res["nodos"][nid]["nombre"] for nid in A["orden"]
             if loc[nid]["pmin"] is not None and nid != raiz and res["nodos"][nid]["p"] > p_red]
    if altas and sis != "pci":
        msg(res, "aviso", f"Presión mayor que {p_red:g} m.c.a. ({p_red / 10:g} kg/cm²) en {', '.join(altas[:5])}: "
                          f"coloque válvula reductora de presión" + (" (INIFED 2.5)." if inifed else "."))
    if ntc and sis == "af" and root.get("fuente") == "tinaco":
        cotas = [pr.cota(pr.nod[nid]) for nid in A["orden"] if loc[nid]["pmin"] is not None and nid != raiz]
        if cotas and pr.cota(root) - max(cotas) < 2.0 - 1e-6:
            msg(res, "aviso", f"El tinaco está {pr.cota(root) - max(cotas):.2f} m arriba de la salida más alta; la "
                              f"NTC CDMX 2.6.3 pide al menos 2 m sobre el mueble más alto.")
    if sis == "pci" and ntc:
        pmax = max((res["nodos"][nid]["p"] for nid in A["orden"]), default=0)
        if pmax > 80:
            msg(res, "aviso", f"Presión máxima en la red {pmax:.1f} m.c.a. > 8 kg/cm²: divida la red en zonas "
                              f"(NTC CDMX 2.6.4 D).")
        altos = [res["nodos"][nid]["nombre"] for nid in A["orden"]
                 if loc[nid]["pmin"] is not None and nid != raiz and res["nodos"][nid]["p"] > 42]
        if altos:
            msg(res, "aviso", f"Hidrantes con más de 4.2 kg/cm²: {', '.join(altos[:5])}. Use orificio calibrado "
                              f"para dejar pasar 2.8 l/s (NTC CDMX 2.6.4 D).")
    if sis == "ac" and inifed:
        lmax, x_lejos = 0.0, None
        dist = {raiz: 0.0}
        for v in A["orden"][1:]:
            dist[v] = dist[A["padre"][v]] + info[v]["L"]
            if loc[v]["pmin"] is not None and dist[v] > lmax:
                lmax, x_lejos = dist[v], v
        if x_lejos and lmax > float(P.get("l_retorno", 25.0)):
            msg(res, "aviso", f"Del calentador al mueble más alejado hay {lmax:.1f} m (> {P.get('l_retorno', 25.0):g} m): "
                              f"proyecte tubería de retorno de agua caliente (INIFED 2.8).")
    if peores:
        peores.sort()
        res["critico"] = peores[0][1]
        if not res["nodos"][peores[0][1]]["ok"] and pr.nod[raiz].get("fuente") == "tinaco":
            falta = -peores[0][0]
            msg(res, "aviso", f"Con tinaco: eleve la base del tinaco al menos {falta:.2f} m o use un "
                              f"presurizador para el mueble más desfavorable.")
    Qt = gasto(acc[raiz])
    if root.get("fuente") in K.FUENTES_BOMBA and peores and sis in ("af", "pci"):
        crit = min(peores)[1]
        hf_crit = max(res["nodos"][raiz]["H"] - res["nodos"][crit]["H"] - (pr.cota(root) - pr.cota(pr.nod[crit])), 0.0)
        alt_u = max(pr.cota(pr.nod[nid]) for _, nid in peores) - pr.cota(root)
        res["bombeo"] = calc_bombeo(pr, res, root, p0, min(peores)[0], Qt, hf_crit, alt_u)
    res["Q_total"] = Qt
    res["QC_total"] = acc[raiz].get("qc", 0.0)
    if res["QC_total"] > 0:
        msg(res, "info", f"El gasto incluye {res['QC_total']:.2f} l/s ({res['QC_total'] * 60:.0f} l/min) de tomas para "
                         f"equipo (gasto continuo, se suma al gasto probable de los muebles).")
    res["UM_total"] = acc[raiz]["um"]
    res["raiz"] = raiz
    if peores:
        nid = peores[0][1]
        r = res["nodos"][nid]
        res["resumen"] = (f"Q = {Qt:.2f} l/s · {acc[raiz]['um']:.1f} UM · mueble más desfavorable: "
                          f"{r['nombre']} con {r['p']:.2f} m.c.a. (mín. {r['pmin']:.1f})")
    else:
        res["resumen"] = f"Q = {Qt:.2f} l/s · {acc[raiz]['um']:.1f} UM"
    return res


def _hp_txt(x):
    fr = {0.25: "1/4", 0.33: "1/3", 0.5: "1/2", 0.75: "3/4", 1.5: "1 1/2"}
    k = next((v for kk, v in fr.items() if abs(kk - x) < 0.02), None)
    return f"{k or f'{x:g}'} HP"


def _ctl(fuente):
    c = str(fuente.get("control", "ap") or "ap").lower()
    return c if c in ("ap", "easy", "vv") else "ap"


def _elegida(res, sel, modelo, E, buscar=None):
    """La bomba que el usuario escogió en el plano va primero. Si no está entre las propuestas, se busca en todo el
    catálogo (buscar(claves) -> lista) y se usa de todos modos, con aviso si va sobrada o error si no cumple."""
    if not modelo:
        return sel[:5]
    k = E.clave(str(modelo).replace("EASYPUMP", "").replace("/EP", "").strip())
    i = next((j for j, x in enumerate(sel) if x.get("clave") == k or E.clave(x["modelo"]) == E.clave(modelo)
              or E.clave(x.get("bomba", "")) == E.clave(modelo)), None)
    if i is not None:
        return [sel[i]] + [x for j, x in enumerate(sel) if j != i][:4]
    f = buscar({k, E.clave(modelo)}) if buscar else []
    if not f:
        msg(res, "aviso", f"La bomba escogida en el plano ({modelo}) no está en el catálogo o no es del tipo de este "
                          f"equipo; se proponen otras. Agréguela a catalogo_bombas.csv para usarla.")
        return sel[:5]
    x = f[0]
    x["forzada"] = True
    if x.get("corta") is not None:
        cv = x.get("curva") or {}
        falta = (f"al gasto de diseño da {x['corta']:.1f} m" if x["corta"] else
                 f"su curva no llega al gasto de diseño (termina en {cv.get('q_lmin', [0])[-1]:.0f} l/min)")
        msg(res, "error", f"La bomba escogida ({x['marca']} {x['modelo']}) NO da el gasto y la carga requeridos: "
                          f"{falta}; con este sistema trabajaría a {x['q_op'] * 60:.0f} l/min y {x['h_op']:.1f} m. "
                          f"Se usa porque así se pidió; revise o escoja otra.")
    else:
        msg(res, "aviso", f"Se usa la bomba escogida ({x['marca']} {x['modelo']}) aunque no está entre las más "
                          f"ajustadas para este equipo (punto de operación {x['q_op'] * 60:.0f} l/min a "
                          f"{x['h_op']:.1f} m).")
    return [x] + sel[:4]


def calc_bombeo(pr, res, fuente, p0, margen, Q, hf_crit=0.0, alt_usuario=0.0):
    """Equipo de bombeo: carga necesaria en la descarga para que el mueble más desfavorable tenga su presión
    mínima, más la succión; reparto entre bombas en paralelo (se divide el gasto) o en serie (se divide la carga)."""
    P = pr.P
    H_desc = max(p0 - margen, 0.0)                       # m.c.a. necesarios a la salida del equipo
    succ = float(fuente.get("h_succ", 2.0))              # desnivel + pérdidas en la succión (m)
    CDT = H_desc + succ
    n = max(int(round(float(fuente.get("n_bombas", 1)))), 1)
    arreglo = int(round(float(fuente.get("arreglo", 0 if n == 1 else 1))))
    if n == 1:
        arreglo = 0
    reserva = max(int(round(float(fuente.get("reserva", 0)))), 0)
    q1, h1 = (Q / n, CDT) if arreglo == 1 else ((Q, CDT / n) if arreglo == 2 else (Q, CDT))
    eta = max(float(P.get("bomba_eta", 60.0)), 10.0) / 100.0
    hp = q1 * h1 / (76.0 * eta)
    hp_com = next((h for h in K.HP_COMERCIALES if h >= hp - 1e-9), None)
    b = {"H_desc": H_desc, "succ": succ, "CDT": CDT, "Q": Q, "n": n, "arreglo": arreglo, "reserva": reserva,
         "q1": q1, "h1": h1, "hp": hp, "hp_com": hp_com, "kw": hp * 0.7457, "eta": eta * 100}
    tipo = "Bomba(s)"
    ctl = _ctl(fuente)
    uso = "sumergible" if str(fuente.get("bomba_tipo", "")).upper().startswith("SUM") else "superficie"
    fases = int(float(fuente.get("fases", 0) or 0))
    b.update(control=ctl, uso=uso, fases=fases, alt_usuario=alt_usuario)
    if fuente.get("fuente") == "hidro" and ctl == "ap":
        dif = float(P.get("bomba_dif", 14.0))
        b["p_arranque"], b["p_paro"] = H_desc, H_desc + dif
        tipo = "Hidroneumático"
    elif ctl == "easy":
        tipo = "Bomba con control electrónico de presión"
    elif ctl == "vv":
        tipo = "Bomba de presión constante (variador)"
    # curva del sistema (por bomba): parte estática + pérdidas que crecen con Q²; bombas del catálogo
    hf1 = min(max(hf_crit, 0.0), CDT) * (h1 / CDT if CDT > 0 else 1.0)
    b["hf"], b["Hs"] = hf1, h1 - hf1
    try:
        import equipos as E
        b["seleccion"] = _elegida(res, E.seleccionar_bombas(q1, h1, hf1, n=8, uso=uso, fases=fases, control=ctl),
                                  fuente.get("bomba_modelo"), E,
                                  lambda ks: E.seleccionar_bombas(q1, h1, hf1, n=1, uso=uso, control=ctl, solo=ks,
                                                                  forzada=True))
        if "p_arranque" in b:
            b["tanque"] = E.tanque_hidro(q1 * 60.0, b["p_arranque"], b["p_paro"],
                                         float(P.get("bomba_arranques", 20.0)), n if arreglo == 1 else 1)
        aj = float(fuente.get("p_ajuste", 0) or 0) or H_desc
        # control y conjunto armado para cada bomba propuesta (el usuario escoge una en AutoCAD)
        for x in b["seleccion"]:
            if "p_arranque" in b and n == 1:
                hfx = E.conjunto_hf(x["modelo"], b["tanque"].get("v_total"))
                if hfx:
                    x["conjunto"] = hfx
            elif ctl == "easy":
                x["ctl"] = E.control_easy(x, q1 * 60.0, H_desc, alt_usuario, succ)
            elif ctl == "vv":
                x["ctl"] = E.control_vv(x, q1 * 60.0, (aj + succ) if arreglo != 2 else h1, aj,
                                        float(P.get("vv_q_min", 6.0)), n if arreglo == 1 else 1)
        sel = (b["seleccion"] or [None])[0]
        if sel:
            if sel.get("conjunto"):
                b["conjunto"] = sel["conjunto"]
            if sel.get("ctl"):
                b["ctl"] = sel["ctl"]
        elif ctl == "easy":
            b["ctl"] = E.control_easy(None, q1 * 60.0, H_desc, alt_usuario, succ)
        elif ctl == "vv":
            b["ctl"] = E.control_vv(None, q1 * 60.0, (aj + succ) if arreglo != 2 else h1, aj)
        for a in (b.get("ctl") or {}).get("avisos", []):
            msg(res, "aviso", a)
        if uso == "sumergible" and sel and sel.get("serie"):
            m = re.search(r'(\d)"', sel["serie"])
            if m:
                msg(res, "info", f"Bomba sumergible {sel['modelo']}: pozo o ademe de {m.group(1)}\" como mínimo. "
                                 f"En pozo, la succión (HSUCC) debe incluir el nivel dinámico.")
    except Exception as e:                     # el catálogo nunca detiene el cálculo
        msg(res, "info", f"No se pudo consultar el catálogo de equipos: {e}")
    hp_col = fuente.get("hp_col")
    if hp_col:
        b["hp_col"] = float(hp_col)
        if hp_com and float(hp_col) + 1e-6 < hp_com:
            msg(res, "aviso", f"La bomba del plano ({_hp_txt(float(hp_col))}) es menor que la requerida "
                              f"({_hp_txt(hp_com)} comercial, {hp:.2f} HP teóricos).")
    txt_arr = ["", f"{n} en paralelo", f"{n} en serie"][arreglo]
    msg(res, "info", f"{tipo}: Q = {Q:.2f} l/s ({Q * 60:.0f} l/min), carga en la descarga {H_desc:.1f} m.c.a. + "
                     f"succión {succ:.1f} m = CDT {CDT:.1f} m. " +
        (f"{txt_arr}: cada bomba {q1:.2f} l/s a {h1:.1f} m, " if arreglo else "") +
        f"{hp:.2f} HP por bomba (η {eta * 100:.0f} %) → {hp_com or 'más de 100'} HP"
        + (f" + {reserva} de reserva" if reserva else "") +
        (f". Arranque {b['p_arranque']:.1f} m, paro {b['p_paro']:.1f} m." if "p_arranque" in b else "."))
    nom = (b.get("ctl") or {}).get("nombre") or (b.get("conjunto") or {}).get("modelo")
    if nom:
        msg(res, "info", f"Equipo sugerido: {nom}.")
    return b


def calc_almacenamiento(pr, af):
    """Capacidad de la cisterna o del tinaco: habitantes × dotación × días de reserva (+ reserva contra incendio)."""
    P = pr.P
    raiz = af.get("raiz")
    fu = pr.nod[raiz].get("fuente") if raiz else None
    diaria = float(P.get("alm_usuarios", 5)) * float(P.get("alm_dotacion", 150))
    uu, ud = K.alm_unidades(P)
    r = {"diaria_L": diaria, "fuente": fu}
    if fu == "tinaco":
        V = diaria * float(P.get("alm_dias_tinaco", 1))
        r["tinaco_L"] = V
        r["tinaco_com"] = next((c for c in K.TINACOS_L if c >= V - 1e-6), None)
        msg(af, "info", f"Tinaco: {P.get('alm_usuarios', 5):g} {uu} × {P.get('alm_dotacion', 150):g} {ud} × "
                        f"{P.get('alm_dias_tinaco', 1):g} día(s) = {V:.0f} L → "
                        f"{str(r['tinaco_com']) + ' L comercial' if r['tinaco_com'] else 'varios tinacos'}.")
    elif fu in ("cisterna", "hidro"):
        extra = float(P.get("alm_extra", 0) or 0)       # otras zonas que se abastecen de la misma cisterna
        r["extra_L"] = extra
        V = (diaria + extra) * float(P.get("alm_dias", 2))
        inc = 0.0
        area = float(P.get("area_construida", 0) or 0)
        if area > 0 and any(t["sis"] == "pci" for t in pr.d["tramos"]):
            inc = max(5.0 * area, 20000.0)       # 5 l/m² construido, mínimo 20 000 L (reserva contra incendio)
        r.update({"cisterna_L": V, "incendio_L": inc, "total_L": V + inc})
        r["cisterna_com"] = next((c for c in K.CISTERNAS_L if c >= V + inc - 1e-6), None)
        msg(af, "info", f"Cisterna: ({P.get('alm_usuarios', 5):g} {uu} × {P.get('alm_dotacion', 150):g} {ud}" +
                        (f" + {extra:.0f} L/día de otras zonas" if extra else "") +
                        f") × {P.get('alm_dias', 2):g} días = {V:.0f} L" +
            (f" + {inc:.0f} L de reserva contra incendio (5 l/m², mín. 20 000 L)" if inc else "") +
            f" = {(V + inc) / 1000:.2f} m³ → " +
            (f"{r['cisterna_com']} L prefabricada." if r["cisterna_com"] else "de concreto, medidas a proyecto."))
    return r


def _raices_ac(pr):
    """Calentadores (o fuentes de agua caliente) que tienen tubería conectada: cada uno es una red aparte."""
    return [n["id"] for n in raiz_agua(pr, "ac") if pr.grado(n["id"]) > 0]


def _unir_redes(pr, sis, partes):
    """Junta los resultados de varias redes del mismo sistema (por ejemplo un calentador por planta)."""
    if len(partes) == 1:
        return partes[0][1]
    res = nuevo_resultado(sis)
    def corto(raiz):
        n = pr.nod[raiz]
        m = pr.mue.get(n.get("mueble"))
        if m and m.get("_id"):                 # ID del dibujo (CAL-01 D-03): se ubica en AutoCAD
            return m["_id"]
        return f"{K.MUEBLES[m['tipo']]['abr'] if m else n['id']} {pr.niv[n['nivel']]['nombre']}"
    for raiz, r in partes:
        nombre = corto(raiz)
        res["tramos"].update(r["tramos"])
        res["nodos"].update(r["nodos"])
        res["ok"] = res["ok"] and r["ok"]
        for tipo, txt in r["mensajes"]:
            res["mensajes"].append((tipo, f"[{nombre}] {txt}"))
    usados = set(res["tramos"])
    sueltos = [t["id"] for t in pr.d["tramos"] if t["sis"] == sis and not t.get("retorno") and t["id"] not in usados]
    if sueltos:
        msg(res, "aviso", f"{len(sueltos)} tramo(s) no están conectados a ningún calentador: {', '.join(sueltos[:8])}.")
    res["redes"] = [raiz for raiz, _ in partes]
    res["resumen"] = " | ".join(f"{corto(raiz)}: {r['resumen']}" for raiz, r in partes)
    # el primero manda para los datos de una sola red (raíz, calentador de la tarjeta)
    r0 = partes[0][1]
    for k in ("raiz", "critico", "Q_total", "UM_total"):
        if k in r0:
            res[k] = r0[k]
    return res


def _retornos_por_calentador(pr, ac, partes):
    """Un retorno por calentador: cada grupo de tramos de retorno conectados entre sí se calcula con el
    calentador cuya red de ida toca (un departamento = su calentador, su retorno y su bomba)."""
    rets = [t for t in pr.d["tramos"] if t["sis"] == "ac" and t.get("retorno")]
    # grupos conectados de tramos de retorno
    grupo, ady = {}, {}
    for t in rets:
        ady.setdefault(t["a"], []).append(t)
        ady.setdefault(t["b"], []).append(t)
    grupos = []
    for t in rets:
        if t["id"] in grupo:
            continue
        g, pila = [], [t]
        grupo[t["id"]] = len(grupos)
        while pila:
            x = pila.pop()
            g.append(x)
            for n in (x["a"], x["b"]):
                for y in ady[n]:
                    if y["id"] not in grupo:
                        grupo[y["id"]] = len(grupos)
                        pila.append(y)
        grupos.append(g)
    res, sobran = [], 0
    for g in grupos:
        nodos = {n for t in g for n in (t["a"], t["b"])}
        dueno = None
        for rz, r in partes:
            if rz in nodos or nodos & set(r.get("nodos", {})) or nodos & {x["a"] for x in r.get("tramos", {}).values()}:
                dueno = (rz, r)
                break
        if dueno is None:
            # el retorno no toca la red de ningún calentador: se avisa con su ubicación (no se le asigna al vecino)
            nv = sorted({pr.nod[n]["nivel"] for n in nodos if n in pr.nod})
            cerca = sorted({pr.mue[pr.nod[q["id"]]["mueble"]].get("_id") or pr.mue[pr.nod[q["id"]]["mueble"]]["id"]
                            for q in pr.d["nodos"] if q.get("mueble") in pr.mue and q["nivel"] in nv and
                            min(math.hypot(q["x"] - pr.nod[n]["x"], q["y"] - pr.nod[n]["y"]) for n in nodos) < 1.5})
            ac.setdefault("ret_sin_cal", []).extend(t["id"] for t in g)
            msg(ac, "aviso", f"Retorno sin calentador en {', '.join(pr.niv[x]['nombre'] for x in nv if x in pr.niv)} "
                             f"({len(g)} tramo(s)" + (f", junto a {', '.join(cerca[:4])}" if cerca else "") +
                f"): no toca la red de agua caliente de ningún calentador. Coloque el calentador del departamento o "
                f"una el retorno a su red (marcado en IHS-REVISAR).")
            continue
        rz, r = dueno
        if not r.get("tramos"):
            sobran += len(g)
            continue
        tmp = {"mensajes": []}
        rr = calc_retorno(pr, r, rz, rets=g, dest=tmp)
        n = pr.nod[rz]
        m = pr.mue.get(n.get("mueble")) if n.get("mueble") else None
        rr["calentador_ref"] = (m.get("_id") if m else None) or f"{n['id']} {pr.niv[n['nivel']]['nombre']}"
        res.append((rz, rr))
        for tipo, txt in tmp["mensajes"]:
            ac["mensajes"].append((tipo, f"[Retorno {rr['calentador_ref']}] {txt}"))
    if sobran:
        msg(ac, "aviso", f"{sobran} tramo(s) de retorno no se pudieron asignar a ningún calentador.")
    return res


def calc_hidraulica(pr):
    """Agua caliente primero (para cargar UM a cada calentador), después fría y después caliente con presión."""
    raices = _raices_ac(pr)
    multi = len(raices) > 1
    pre = {rz: calc_agua(pr, "ac", raiz_forzada=rz if multi else None) for rz in raices}
    ctx = {"um_cal": {}, "q_cal": {}, "qc_cal": {}}
    for rz, r in pre.items():
        if pr.nod[rz].get("mueble"):
            mid = pr.nod[rz]["mueble"]
            ctx["um_cal"][mid] = r.get("UM_total", 0)
            ctx["qc_cal"][mid] = r.get("QC_total", 0)
            ctx["q_cal"][mid] = max(r.get("Q_total", 0) - r.get("QC_total", 0), 0)
    af = calc_agua(pr, "af", ctx)
    if af.get("raiz"):
        af["almacenamiento"] = calc_almacenamiento(pr, af)
    partes = []
    for rz in raices:
        ctx2 = {"final": True}
        if pr.nod[rz].get("mueble"):
            mid = pr.nod[rz]["mueble"]
            for nid, r in af["nodos"].items():
                if pr.nod[nid].get("mueble") == mid:
                    ctx2["p_cal"] = r["p"] - float(pr.P["dp_calentador"])
        ac_r = calc_agua(pr, "ac", ctx2, raiz_forzada=rz if multi else None)
        if ac_r.get("tramos"):
            ac_r["calentador"] = dimensionar_calentador(pr, ac_r, rz)
        partes.append((rz, ac_r))
    if not partes:
        ac = calc_agua(pr, "ac")
    else:
        ac = _unir_redes(pr, "ac", partes)
        cals = [(rz, r["calentador"]) for rz, r in partes if r.get("calentador")]
        if cals:
            ac["calentador"] = cals[0][1]
            ac["calentadores"] = cals
        if any(t["sis"] == "ac" and t.get("retorno") for t in pr.d["tramos"]):
            retornos = _retornos_por_calentador(pr, ac, partes)
            if retornos:
                ac["retornos"] = retornos
                ac["retorno"] = max((r for _, r in retornos), key=lambda r: r["H"])
    return {"af": af, "ac": ac}


def _recirc_sugerida(res, dest):
    """Escoge el circulador del catálogo para el retorno calculado (res: Q_lmin y H)."""
    try:
        import equipos as E
        sel = E.seleccionar_recirculacion(res["Q_lmin"], res["H"])
    except Exception:
        sel = []
    res["seleccion"] = sel
    if sel:
        x = sel[0]
        w = f"{x['w']:.0f} W" if x["w"] < 1e5 else (f"{x['hp']:g} HP" if x["hp"] else "")
        msg(dest, "info", f"Bomba de recirculación sugerida: {x['marca']} {x['modelo']}"
                          f"{' (' + w + ')' if w else ''}; opera a {x['q_op'] * 60:.1f} l/min y {x['h_op']:.1f} m.")
    else:
        msg(dest, "aviso", f"Ninguna bomba de recirculación del catálogo da {res['Q_lmin']:.1f} l/min a "
                           f"{res['H']:.1f} m; revise diámetros del retorno o use una bomba mayor.")
    return res


def calc_retorno(pr, ac, raiz, rets=None, dest=None):
    """Recirculación de agua caliente con una o varias ramas de retorno.
    Cada rama arranca en un punto de la red de ida y llega al calentador. El gasto de recirculación total
    (pérdida de calor de la red de ida) se reparte entre las ramas según la pérdida de calor de la parte de la
    red de ida que recircula cada una; en el retorno los gastos se suman donde las ramas se juntan. La carga de
    la bomba es la de la ruta más desfavorable (ida + retorno), no la suma de todas. Si el retorno no forma
    ramas que lleguen al calentador, se usa el método sencillo (todo el gasto en serie, del lado seguro)."""
    P = pr.P
    nu = float(P.get("nu_ac", 4.75e-7))
    hconv = 3.5 if float(P.get("ret_aislado", 1)) >= 0.5 else 10.0
    dT_amb = float(P.get("ret_T_agua", 55.0)) - float(P.get("ret_T_amb", 20.0))
    ploc = 1 + float(P.get("ploc_ac", 25.0)) / 100.0
    if rets is None:
        rets = [t for t in pr.d["tramos"] if t["sis"] == "ac" and t.get("retorno")]
    dest = ac if dest is None else dest
    padre = {r["a"]: (r["de"], tid) for tid, r in ac["tramos"].items()}
    nodos_ret = set()
    ady = {}
    for t in rets:
        nodos_ret |= {t["a"], t["b"]}
        ady.setdefault(t["a"], []).append((t["b"], t))
        ady.setdefault(t["b"], []).append((t["a"], t))
    # llegada al calentador: el calentador mismo, o el punto del retorno (fuera de la red de ida) más cercano a él
    if raiz in nodos_ret:
        llegada = raiz
    else:
        libres = [n for n in nodos_ret if n not in padre and n in pr.nod]
        if not libres:
            return _calc_retorno_simple(pr, ac, raiz, rets, dest)
        rz = pr.nod[raiz]
        llegada = min(libres, key=lambda n: math.hypot(pr.nod[n]["x"] - rz["x"], pr.nod[n]["y"] - rz["y"]))
    # árbol del retorno desde la llegada al calentador
    par_ret, cola = {llegada: None}, [llegada]
    while cola:
        x = cola.pop(0)
        for y, t in ady.get(x, []):
            if y not in par_ret:
                par_ret[y] = (x, t)
                cola.append(y)
    inicios = [n for n in nodos_ret if n not in (raiz, llegada) and n in padre and n in par_ret]
    if not inicios:
        return _calc_retorno_simple(pr, ac, raiz, rets, dest)

    def ruta_ida(n):
        r, x = [], n
        while x in padre:
            u, tid = padre[x]
            r.append(tid)
            x = u
        return r

    def ruta_ret(n):
        r, x = [], n
        while par_ret.get(x):
            u, t = par_ret[x]
            r.append(t["id"])
            x = u
        return r

    rutas_ida = {n: ruta_ida(n) for n in inicios}
    rutas_ret = {n: ruta_ret(n) for n in inicios}
    # pérdida de calor por tramo de ida, repartida entre las ramas que lo recirculan
    perd_t = {tid: math.pi * (r["di"] + 3.0) / 1000.0 * hconv * dT_amb * r["L"] for tid, r in ac["tramos"].items()}
    perd = sum(perd_t.values())
    usa = {}
    for n, ru in rutas_ida.items():
        for tid in ru:
            usa.setdefault(tid, []).append(n)
    perd_r = {n: 0.0 for n in inicios}
    for tid, w in perd_t.items():
        if tid in usa:
            for n in usa[tid]:
                perd_r[n] += w / len(usa[tid])
    asignada = sum(perd_r.values())
    for n in inicios:                       # tramos sin recirculación (ramaleos): se reparten en proporción
        perd_r[n] = perd_r[n] * perd / asignada if asignada > 0 else perd / len(inicios)
    caida = max(float(P.get("ret_dT", 5.0)), 0.5)
    q = max(perd / (4186.0 * caida), float(P.get("ret_q_min", 2.0)) / 60.0)        # l/s
    q_r = {n: q * perd_r[n] / perd if perd > 0 else q / len(inicios) for n in inicios}
    # gastos por tramo: en la ida y en el retorno se suman las ramas que pasan
    q_ida, q_ret = {}, {}
    for n in inicios:
        for tid in rutas_ida[n]:
            q_ida[tid] = q_ida.get(tid, 0.0) + q_r[n]
        for tid in rutas_ret[n]:
            q_ret[tid] = q_ret.get(tid, 0.0) + q_r[n]
    vmax = float(P.get("ret_vmax", 1.0))
    di_min = float(P.get("ret_di_min", 12.0))
    tramos = {}
    for t in rets:
        qt = q_ret.get(t["id"])
        if qt is None:
            continue
        sizes = K.diametros(t["mat"])
        fijo = _indice_diam(sizes, t.get("diam")) if t.get("diam") else None
        if fijo is not None:
            sz = sizes[fijo]
        else:
            sz = next((s for s in sizes if s[1] >= di_min and qt / 1000.0 / (math.pi * (s[1] / 1000) ** 2 / 4) <= vmax),
                      sizes[-1])
        L = pr.longitud(t)
        hf, v, _ = darcy(qt, sz[1], L, K.MATERIALES[t["mat"]]["eps"], nu)
        tramos[t["id"]] = {"diam": sz[0], "di": sz[1], "v": v, "hf": hf * ploc, "L": L, "Q": qt}
    hf_ida_t = {}
    for tid, qt in q_ida.items():
        r = ac["tramos"][tid]
        hf, _, _ = darcy(qt, r["di"], r["L"], K.MATERIALES[r["mat"]]["eps"], nu)
        hf_ida_t[tid] = hf * ploc
    ramas = []
    for n in inicios:
        ret_n = rutas_ret[n]
        nod_n, x = {n}, n
        while par_ret.get(x):
            x = par_ret[x][0]
            nod_n.add(x)
        v_n = max((tramos[tid]["v"] for tid in ret_n if tid in tramos), default=0.0)
        k_n = sum(k_accesorio(pr.nod[m]) for m in nod_n if m in pr.nod)
        hi = sum(hf_ida_t[tid] for tid in rutas_ida[n])
        hr = sum(tramos[tid]["hf"] for tid in ret_n if tid in tramos) + k_n * v_n ** 2 / (2 * 9.81)
        ramas.append({"inicio": n, "Q_lmin": q_r[n] * 60.0, "perdida_W": perd_r[n], "hf_ida": hi, "hf_ret": hr,
                      "h": hi + hr, "tramos_ret": ret_n})
    ramas.sort(key=lambda r: -r["h"])
    crit = ramas[0]
    bombas = [n["id"] for n in pr.d["nodos"] if n["sis"] == "ac" and n.get("tipo") == "accesorio"
              and n.get("acc") == "bomba_rec" and n["id"] in nodos_ret]
    H = crit["h"] + float(P.get("ret_h_extra", 1.0))
    pot = 1000.0 * 9.81 * q / 1000.0 * H / 0.25
    res = {"perdida_W": perd, "Q_lps": q, "Q_lmin": q * 60.0, "tramos": tramos, "hf_ida": crit["hf_ida"],
           "hf_ret": crit["hf_ret"], "H": H, "potencia_W": pot, "punto": crit["inicio"], "bombas": bombas,
           "ramas": ramas}
    diams = [d for _, d in sorted({(x["di"], x["diam"]) for x in tramos.values()})]
    msg(dest, "info", f"Retorno: pérdida de calor {perd:.0f} W → recirculación {q * 60:.1f} l/min (caída de "
                    f"{caida:g} °C); tubería de retorno {', '.join(diams)}; bomba {q * 60:.1f} l/min a {H:.1f} m "
                    f"(≈{pot:.0f} W).")
    if len(ramas) > 1:
        def nombre(nid):
            n = pr.nod[nid]
            m = pr.mue.get(n.get("mueble")) if n.get("mueble") else None
            if m:
                return m.get("_id") or K.MUEBLES.get(m["tipo"], {}).get("nombre", m["id"])
            return f"({n['x']:.2f}, {n['y']:.2f}) {n['nivel']}"
        for r in ramas:
            r["nombre"] = nombre(r["inicio"])
        txt = "; ".join(f"rama desde {r['nombre']}: {r['Q_lmin']:.1f} l/min, {r['h']:.2f} m" for r in ramas)
        msg(dest, "info", f"Retorno con {len(ramas)} ramas ({txt}). La bomba se calcula con la más desfavorable.")
        msg(dest, "aviso", "Coloque una válvula de balanceo en cada rama de retorno y ajústela al gasto indicado; "
                         f"sin balanceo la rama más corta se lleva casi todo el gasto (diferencia de carga entre "
                         f"ramas {ramas[0]['h'] - ramas[-1]['h']:.2f} m).")
    sueltos = [t["id"] for t in rets if t["id"] not in tramos]
    if sueltos:
        msg(dest, "aviso", f"{len(sueltos)} tramo(s) de retorno no forman parte de ninguna rama entre la red de ida y "
                         f"el calentador; revise que estén unidos.")
    if not bombas:
        msg(dest, "aviso", "Coloque la bomba de recirculación en el retorno, cerca del calentador (herramienta "
                         "«Accesorio» → «Bomba de recirculación»).")
    return _recirc_sugerida(res, dest)


def _calc_retorno_simple(pr, ac, raiz, rets=None, dest=None):
    """Recirculación de agua caliente: pérdida de calor de la red de ida → gasto de recirculación → diámetro del
    retorno → carga y potencia de la bomba."""
    P = pr.P
    nu = float(P.get("nu_ac", 4.75e-7))
    h = 3.5 if float(P.get("ret_aislado", 1)) >= 0.5 else 10.0          # W/m²K (aislada / desnuda)
    dT_amb = float(P.get("ret_T_agua", 55.0)) - float(P.get("ret_T_amb", 20.0))
    perd = 0.0
    for tid, r in ac["tramos"].items():
        perd += math.pi * (r["di"] + 3.0) / 1000.0 * h * dT_amb * r["L"]
    caida = max(float(P.get("ret_dT", 5.0)), 0.5)
    q = max(perd / (4186.0 * caida), float(P.get("ret_q_min", 2.0)) / 60.0)   # l/s (kg/s)
    vmax = float(P.get("ret_vmax", 1.0))
    di_min = float(P.get("ret_di_min", 12.0))
    tramos = {}
    hf_ret = 0.0
    nodos_ret = set()
    if rets is None:
        rets = [t for t in pr.d["tramos"] if t["sis"] == "ac" and t.get("retorno")]
    dest = ac if dest is None else dest
    for t in rets:
        nodos_ret |= {t["a"], t["b"]}
        sizes = K.diametros(t["mat"])
        fijo = _indice_diam(sizes, t.get("diam")) if t.get("diam") else None
        if fijo is not None:
            sz = sizes[fijo]
        else:
            sz = next((s for s in sizes if s[1] >= di_min and q / 1000.0 / (math.pi * (s[1] / 1000) ** 2 / 4) <= vmax),
                      sizes[-1])
        L = pr.longitud(t)
        hf, v, _ = darcy(q, sz[1], L, K.MATERIALES[t["mat"]]["eps"], nu)
        hf *= 1 + float(P.get("ploc_ac", 25.0)) / 100.0
        hf_ret += hf
        tramos[t["id"]] = {"diam": sz[0], "di": sz[1], "v": v, "hf": hf, "L": L, "Q": q}
    # recorrido de ida: del calentador al punto más lejano donde arranca el retorno
    padre = {r["a"]: (r["de"], tid) for tid, r in ac["tramos"].items()}
    hf_ida, punto = 0.0, None
    for nid in nodos_ret:
        if nid == raiz or nid not in padre:
            continue
        x, s = nid, 0.0
        while x in padre:
            u, tid = padre[x]
            r = ac["tramos"][tid]
            hf, _, _ = darcy(q, r["di"], r["L"], K.MATERIALES[r["mat"]]["eps"], nu)
            s += hf * (1 + float(P.get("ploc_ac", 25.0)) / 100.0)
            x = u
        if s > hf_ida:
            hf_ida, punto = s, nid
    # accesorios sobre el retorno (válvulas, check): K·v²/2g con la velocidad del retorno
    v_ret = max((x["v"] for x in tramos.values()), default=0.0)
    k_ret = sum(k_accesorio(pr.nod[nid]) for nid in nodos_ret if nid in pr.nod)
    hf_ret += k_ret * v_ret ** 2 / (2 * 9.81)
    bombas = [n["id"] for n in pr.d["nodos"] if n["sis"] == "ac" and n.get("tipo") == "accesorio"
              and n.get("acc") == "bomba_rec" and n["id"] in nodos_ret]
    H = hf_ida + hf_ret + float(P.get("ret_h_extra", 1.0))
    pot = 1000.0 * 9.81 * q / 1000.0 * H / 0.25                      # W, eficiencia 25 % (bomba pequeña)
    res = {"perdida_W": perd, "Q_lps": q, "Q_lmin": q * 60.0, "tramos": tramos, "hf_ida": hf_ida,
           "hf_ret": hf_ret, "H": H, "potencia_W": pot, "punto": punto, "bombas": bombas}
    diams = [d for _, d in sorted({(x["di"], x["diam"]) for x in tramos.values()})]
    msg(dest, "info", f"Retorno: pérdida de calor {perd:.0f} W → recirculación {q * 60:.1f} l/min (caída de "
                    f"{caida:g} °C); tubería de retorno {', '.join(diams)}; bomba {q * 60:.1f} l/min a {H:.1f} m "
                    f"(≈{pot:.0f} W).")
    if not punto:
        msg(dest, "aviso", "El retorno no está conectado a la red de agua caliente; una su extremo a la red de ida.")
    if not bombas:
        msg(dest, "aviso", "Coloque la bomba de recirculación en el retorno, cerca del calentador (herramienta "
                         "«Accesorio» → «Bomba de recirculación»).")
    return _recirc_sugerida(res, dest)


def dimensionar_calentador(pr, ac, raiz):
    """Capacidad necesaria del calentador que alimenta la red de agua caliente (de paso y de depósito)."""
    P = pr.P
    edif = min(max(int(round(float(P.get("cal_edificio", 0)))), 0), len(K.CAL_EDIFICIOS) - 1)
    muebles = []
    for nid in ac["nodos"]:
        m = pr.mue.get(pr.nod[nid].get("mueble")) if pr.nod[nid].get("mueble") else None
        if m and nid != raiz and not K.MUEBLES[m["tipo"]].get("calentador"):
            muebles.append(m)
    # depósito: demanda máxima horaria y capacidad del tanque
    suma = sum(K.CAL_CONSUMO_LH.get(m["tipo"], [0] * 6)[edif] for m in muebles)
    dem = suma * K.CAL_FACTOR_DEMANDA[edif]
    tanque = dem * K.CAL_FACTOR_ALMACEN[edif]
    tanque_com = next((c for c in K.CAL_DEPOSITO_L if c >= tanque - 1e-6), None)
    efi = max(float(P.get("cal_eficiencia", 80.0)), 1.0) / 100.0
    pcs = K.PCS_PROPANO_NOM
    kw_dep = dem * float(P.get("cal_dT_dep", 45.0)) * 1.163 / 1000.0
    # paso: servicios simultáneos (regaderas y tinas, mínimo 1)
    serv = int(round(float(P.get("cal_servicios", 0))))
    auto = serv <= 0
    if auto:
        serv = max(1, min(3, sum(1 for m in muebles if m["tipo"] in ("reg", "tina"))))
    q_paso = serv * K.L_MIN_SERVICIO
    paso = next((c for c in K.CAL_PASO if c[0] >= q_paso - 1e-6), None)
    kw_paso = q_paso * 60.0 * float(P.get("cal_dT_paso", 25.0)) * 1.163 / 1000.0
    r = {"edificio": K.CAL_EDIFICIOS[edif], "muebles": len(muebles), "suma_lh": suma, "demanda_lh": dem,
         "tanque_L": tanque, "tanque_com": tanque_com, "kw_dep": kw_dep, "gas_dep": kw_dep / efi / pcs,
         "servicios": serv, "auto": auto, "q_paso": q_paso, "paso": paso[1] if paso else None,
         "kw_paso": kw_paso, "gas_paso": kw_paso / efi / pcs, "q_hunter_lmin": ac.get("Q_total", 0) * 60.0}
    msg(ac, "info", f"Calentador de paso: {serv} servicio(s) simultáneo(s) = {q_paso:.0f} l/min → "
                    f"{paso[1] if paso else 'varios calentadores en paralelo'}; {kw_paso:.1f} kW.")
    msg(ac, "info", f"Calentador de depósito ({r['edificio']}): demanda máxima {dem:.0f} l/h, tanque "
                    f"{tanque:.0f} L → {f'{tanque_com} L comercial' if tanque_com else 'varios tanques'}, "
                    f"recuperación {dem:.0f} l/h ({kw_dep:.1f} kW).")
    m = pr.mue.get(pr.nod[raiz].get("mueble")) if pr.nod[raiz].get("mueble") else None
    if m:
        t = m["tipo"]
        if t.startswith("cal_p") and "lmin" not in m.get("props", {}) and paso and paso[2] and K.CAL_PASO.index(paso) > \
                next((i for i, c in enumerate(K.CAL_PASO) if c[2] == t), 0):
            msg(ac, "aviso", f"El calentador colocado ({K.MUEBLES[t]['nombre']}) es menor que el requerido: "
                             f"{paso[1]}.")
        cap = m.get("props", {}).get("litros")
        if cap is None:
            cap = {"cal_d": 100.0, "cal_d2": 280.0}.get(t)
        if cap is not None and t.startswith("cal_d") and tanque > float(cap) + 1e-6:
            msg(ac, "aviso", f"Se requieren {tanque:.0f} L de almacenamiento; el calentador colocado es de "
                             f"{'' if 'litros' in m.get('props', {}) else 'hasta '}{float(cap):.0f} L"
                             f"{f' → use {tanque_com} L' if tanque_com else ''}.")
        lmin = m.get("props", {}).get("lmin")
        if lmin is not None and t.startswith("cal_p") and q_paso > float(lmin) + 1e-6:
            msg(ac, "aviso", f"Se requieren {q_paso:.0f} l/min de agua caliente; el calentador de paso colocado es de "
                             f"{float(lmin):g} l/min.")
        r["colocado"] = (f"Depósito {float(cap):.0f} L" if t.startswith("cal_d") and cap is not None else
                         f"Paso {float(lmin):g} l/min" if lmin is not None else K.MUEBLES[t]["nombre"])
    try:
        import equipos as E
        m_tipo = (m or {}).get("tipo", "")
        paso_ = m_tipo.startswith("cal_p")
        tp, req, u = ("paso", q_paso, "l/min") if paso_ else ("deposito", tanque, "L")
        sg = E.calentador_sugerido(tp, req, "gas")
        el = E.calentador_sugerido(tp, req, "electrico")
        if el:
            r["sugerido_electrico"] = f"{el['marca']} {el['modelo']} ({el['cap']:g} {u}, {el['kw']:g} kW)"
            msg(ac, "info", f"Calentador {'de paso' if paso_ else 'de depósito'} eléctrico equivalente: "
                            f"{r['sugerido_electrico']}.")
        # opciones para escoger en AutoCAD (ventana como la de las bombas); la escogida antes va primero
        ops = E.calentadores_opciones(tp, req)
        sel = str(((m or {}).get("props") or {}).get("sel") or "").strip().upper()
        if sel:
            ops.sort(key=lambda x: 0 if f"{x['marca']} {x['modelo']}".upper().startswith(sel)
                     or x["modelo"].upper().startswith(sel) else 1)
            esc = next((x for x in ops if f"{x['marca']} {x['modelo']}".upper().startswith(sel)
                        or x["modelo"].upper().startswith(sel)), None)
            if esc:
                sg = esc
        r["opciones"] = ops
        r["req"], r["unidad"] = req, u
        r["ref"] = (m or {}).get("ref")
        if sg:
            r["sugerido"] = f"{sg['marca']} {sg['modelo']}".strip()
            if sg.get("marca"):
                msg(ac, "info", f"Calentador sugerido: {r['sugerido']} ({sg['cap']:g} "
                                f"{'l/min' if sg['tipo'] == 'paso' else 'L'}"
                                f"{', ' + format(sg['kw'], 'g') + ' kW' if sg.get('kw') else ''}).")
    except Exception:
        pass
    return r


# ================================================================ DESAGÜE ===
def _cap_san(dn, vertical, s, inifed=False, plantas=1):
    dn = int(round(dn))
    if vertical:
        if inifed:
            return (K.INIFED_SAN_BAJADA_3 if plantas <= 3 else K.INIFED_SAN_BAJADA_MAS).get(dn, 0)
        return K.SAN_BAJADA.get(dn, 0)
    col = 4 if s >= 4 - 1e-9 else (2 if s >= 2 - 1e-9 else 1)
    c = K.SAN_COLECTOR[col].get(dn, 0)
    return min(c, (K.INIFED_SAN_RAMAL if inifed else K.SAN_RAMAL).get(dn, float("inf")))


def ventilacion_inifed(dn_bajada, ud, L):
    """Diámetro mínimo de ventilación (mm) según INIFED tabla 3.5, o None si queda fuera de la tabla."""
    filas = [f for f in K.INIFED_VENT if f[0] == int(round(dn_bajada))]
    if not filas:
        return None, None
    fila = next((f for f in filas if ud <= f[1] + 1e-9), filas[-1])
    for dv in sorted(fila[2]):
        if dv >= dn_bajada / 2 - 1e-9 and fila[2][dv] >= L:
            return dv, fila
    return None, fila


def es_registro(n):
    return n.get("tipo") == "accesorio" and K.ACCESORIOS.get(n.get("acc"), {}).get("registro")


def _registros(pr, res, A, sis):
    """Profundidad de plantilla en cada nodo (se acumula aguas abajo con la pendiente), medida de cada registro,
    distancia entre registros (máx. reg_dist_max) y registro en cada cambio de dirección del albañal."""
    P = pr.P
    dmax = float(P.get("reg_dist_max", 10.0))
    raiz = A["orden"][0]
    rt = res["tramos"]
    prof = {}
    for v in reversed(A["orden"]):                       # de aguas arriba hacia la descarga
        n = pr.nod[v]
        p = 0.0 if n.get("fuente") == "carcamo" else max(-float(n.get("h", P["h_" + sis])), 0.0)
        for c in A["hijos"][v]:
            r = rt.get(A["tpadre"][c])
            if r and not r["vertical"] and pr.nod[c]["nivel"] == n["nivel"]:
                p = max(p, prof[c] + (r["pend"] or 0) / 100.0 * r["L"])
        prof[v] = p
    for v, p in prof.items():
        res["nodos"][v]["prof"] = p

    nivel_raiz = pr.nod[raiz]["nivel"]

    def albanal(r):
        """Albañal: horizontal de 100 mm o más en el nivel de la descarga (no el ramal que sale del mueble)."""
        if not r or r["vertical"] or r["dn"] < 100:
            return False
        de = pr.nod[r["de"]]
        return de["nivel"] == nivel_raiz and not de.get("mueble")

    # distancia aguas abajo hasta el siguiente registro (o la descarga) por tramos horizontales
    dist, dest = {raiz: 0.0}, {raiz: raiz}
    for v in A["orden"][1:]:
        u = A["padre"][v]
        r = rt.get(A["tpadre"][v])
        if r is None or r["vertical"]:
            dist[v], dest[v] = 0.0, None                 # pie de bajada: aquí empieza otro albañal
            continue
        punto = u == raiz or es_registro(pr.nod[u])
        dist[v] = r["L"] + (0.0 if punto else dist[u])
        dest[v] = u if punto else dest[u]
    peor = {}
    for v in A["orden"][1:]:
        r = rt.get(A["tpadre"][v])
        if dest[v] is None or not albanal(r):
            continue
        if dist[v] > dmax + 1e-6 and dist[v] > peor.get(dest[v], (0, None))[0]:
            peor[dest[v]] = (dist[v], v)
    for d_, (L, v) in peor.items():
        n_falta = math.ceil(L / dmax) - 1
        res.setdefault("marcas", []).append((v, f"ALBAÑAL {L:.1f} m SIN REGISTRO HASTA AQUI"))
        msg(res, "error", f"Albañal de {L:.1f} m sin registro entre {_nombre_nodo(pr, pr.nod[v])} y "
                          f"{_nombre_nodo(pr, pr.nod[d_])} (máximo {dmax:g} m entre registros): agregue "
                          f"{n_falta} registro{'s' if n_falta > 1 else ''}.")
    # cambios de dirección sin registro
    for v in A["orden"][1:]:
        n = pr.nod[v]
        r_baja = rt.get(A["tpadre"][v])
        if es_registro(n) or not albanal(r_baja):
            continue
        u = pr.nod[A["padre"][v]]
        a1 = math.atan2(u["y"] - n["y"], u["x"] - n["x"])
        for c in A["hijos"][v]:
            r_c = rt.get(A["tpadre"][c])
            q = pr.nod[c]
            if not albanal(r_c) or (q["x"], q["y"]) == (n["x"], n["y"]):
                continue
            a0 = math.atan2(n["y"] - q["y"], n["x"] - q["x"])
            giro = abs((math.degrees(a1 - a0) + 180) % 360 - 180)
            if giro > 30 and len([x for x in A["hijos"][v] if albanal(rt.get(A["tpadre"][x]))]) == 1:
                res.setdefault("marcas", []).append((v, f"CAMBIO DE DIRECCION {giro:.0f} SIN REGISTRO"))
                msg(res, "aviso", f"Cambio de dirección de {giro:.0f}° en {_nombre_nodo(pr, n)} sin registro "
                                  f"(el albañal lleva registro en cada cambio de dirección).")
    regs = []
    for v in A["orden"]:
        n = pr.nod[v]
        if es_registro(n):
            med = K.medida_registro(prof[v])
            if n.get("medida_reg"):                     # medida interior escogida en el plano
                med = _medida_plano(res, pr, n, med, prof[v])
            rr = {"nodo": v, "prof": prof[v], "medida": med,
                  "llega": max((rt[A["tpadre"][c]]["diam"] for c in A["hijos"][v] if A["tpadre"][c] in rt),
                               default="", key=lambda x: str(x)),
                  "dist": max((dist[c] for c in A["hijos"][v] if dest.get(c) == v), default=0.0)}
            hijos_dn = [rt[A["tpadre"][c]]["dn"] for c in A["hijos"][v] if A["tpadre"][c] in rt]
            if hijos_dn:
                k = max(range(len(hijos_dn)), key=lambda i: hijos_dn[i])
                rr["llega"] = rt[A["tpadre"][A["hijos"][v][k]]]["diam"]
            res["nodos"][v]["registro"] = rr
            regs.append(rr)
    res["registros"] = regs
    if regs:
        msg(res, "info", f"{len(regs)} registro{'s' if len(regs) > 1 else ''}: " +
            ", ".join(f"{_nombre_nodo(pr, pr.nod[r['nodo']])} {r['medida']} (prof. {r['prof']:.2f} m)"
                      for r in regs[:8]) + ("…" if len(regs) > 8 else "") + ".")
    elif any(albanal(r) for r in rt.values()):
        msg(res, "aviso", "No hay registros en el albañal. Colóquelos con la herramienta «Registro» "
                          f"(cada {dmax:g} m como máximo y en cada cambio de dirección).")
    res["prof_llegada"] = prof[raiz]


def _medida_plano(res, pr, n, sug, prof):
    """Medida del registro escogida en el plano («40X60», cm). Aviso si es menor que la sugerida por profundidad."""
    try:
        w, l = sorted(float(x) for x in str(n["medida_reg"]).upper().split("X")[:2])
    except (ValueError, TypeError):
        return sug
    try:
        ws, ls = sorted(float(x) for x in sug.replace("cm", "").replace("×", "x").split("x"))
        if w < ws - 0.5 or l < ls - 0.5:
            msg(res, "aviso", f"{_nombre_nodo(pr, n)}: medida de {w:g} × {l:g} cm menor que el sugerido para "
                              f"{prof:.2f} m de profundidad ({sug}).")
    except ValueError:
        pass
    return f"{w:g} × {l:g} cm"


def calc_carcamo(pr, res, n, ud):
    """Cárcamo de bombeo de aguas negras: volumen útil con el ciclo mínimo de la bomba (V = Q·T/4), niveles,
    tubería de impulsión (v 0.6–2.5 m/s, Darcy) y potencia con la carga dinámica total."""
    P = pr.P
    Qin = gasto_hunter(ud, False) if ud > 0 else 0.0
    T = max(float(P.get("car_ciclo", 15.0)), 1.0)
    dmin = float(P.get("car_dmin", 50.0))
    mat = K.MATERIALES["pvc_hid"]
    sizes = [s_ for s_ in K.diametros("pvc_hid") if s_[1] >= dmin - 2.5]
    Q = max(Qin, 0.5)
    sz = None
    for s_ in sizes:
        v = Q / 1000.0 / (math.pi * (s_[1] / 1000.0) ** 2 / 4)
        if v <= 2.5:
            sz = s_
            break
    sz = sz or sizes[-1]
    A_ = math.pi * (sz[1] / 1000.0) ** 2 / 4
    Q_auto = 0.6 * A_ * 1000.0                         # gasto para v = 0.6 m/s (arrastre de sólidos)
    if Q < Q_auto:
        Q = Q_auto
    V = max(Q * 60.0 * T / 4.0 / 1000.0, 0.10)         # m³ útiles
    lado = max(0.80, math.sqrt(V / 0.60))
    h_util = V / (lado * lado)
    prof_ll = float(res.get("prof_llegada", 0.6))
    arranque = prof_ll + 0.15
    paro = arranque + h_util
    fondo = paro + 0.30                               # sumergencia de la bomba
    cota = float(n.get("cota_desc", 1.0))             # m sobre el piso donde descarga (red o registro alto)
    L = max(float(n.get("L_imp", 10.0)), 0.0)
    hf, v, f = darcy(Q, sz[1], L * 1.3, mat["eps"], float(P.get("nu_af", 1.01e-6)))
    Hs = cota + paro
    H = Hs + hf + float(P.get("car_h_extra", 1.5))
    nb = max(int(round(float(n.get("n_bombas", 1)))), 1)
    reserva = max(int(round(float(n.get("reserva", 1)))), 0)
    q1 = Q / nb
    eta = max(float(P.get("car_eta", 50.0)), 10.0) / 100.0
    hp = q1 * H / (76.0 * eta)
    hp_com = next((h for h in K.HP_COMERCIALES if h >= hp - 1e-9), None)
    c = {"ud": ud, "Qin": Qin, "Q": Q, "T": T, "V": V, "lado": lado, "h_util": h_util, "prof_ll": prof_ll,
         "arranque": arranque, "paro": paro, "fondo": fondo, "cota": cota, "L": L, "diam": sz[0], "di": sz[1],
         "v": v, "hf": hf, "Hs": Hs, "H": H, "n": nb, "reserva": reserva, "q1": q1, "hp": hp, "hp_com": hp_com,
         "eta": eta * 100, "h_extra": float(P.get("car_h_extra", 1.5))}
    agua = str(n.get("agua") or "negras").lower()
    sar = int(float(n.get("sar", 0) or 0))
    c["agua"], c["sar"] = agua, sar
    try:
        import equipos as E
        hf1 = hf + float(P.get("car_h_extra", 1.5))
        if sar:
            c["seleccion"] = _elegida(res, E.seleccionar_sar(f"SAR {sar}", agua, q1, H, hf1, n=8),
                                      n.get("bomba_modelo"), E)
            est = [x for x in E.catalogo()["sar"] if x["estacion"] == f"SAR {sar}"]
            if est:
                c["sar_litros"] = est[0]["litros"]
                c["sar_n"] = est[0]["n"]
                vu = est[0]["litros"] * 0.5 / 1000.0             # útil ≈ 50 % del depósito (entre flotadores)
                c["sar_util"] = vu
                t_sar = 4.0 * vu * 1000.0 / max(Q * 60.0, 1e-6)  # min entre arranques en el peor caso
                c["sar_ciclo"] = t_sar
                if vu + 1e-9 < V:
                    msg(res, "aviso", f"La estación SAR {sar} tiene ~{vu * 1000:.0f} L útiles y el cárcamo necesita "
                                      f"{V * 1000:.0f} L: la bomba arrancaría cada {t_sar:.1f} min (mínimo {T:g} min). "
                                      f"Use una estación más grande o un cárcamo de obra.")
                if est[0]["n"] < nb + reserva:
                    msg(res, "info", f"La estación SAR {sar} lleva {est[0]['n']} bomba(s); el proyecto pide {nb} + "
                                     f"{reserva} de reserva.")
            if not c["seleccion"]:
                msg(res, "aviso", f"Ninguna bomba de la estación SAR {sar} para aguas {agua} da {q1 * 60:.0f} l/min a "
                                  f"{H:.1f} m.")
        else:
            c["seleccion"] = _elegida(res, E.seleccionar_bombas(q1, H, hf1, n=8, uso="drenaje", agua=agua),
                                      n.get("bomba_modelo"), E)
    except Exception as e:
        msg(res, "info", f"No se pudo consultar el catálogo de bombas de drenaje: {e}")
    msg(res, "info", f"Cárcamo: {ud:.0f} UD → {Qin:.2f} l/s; bomba de {Q:.2f} l/s · volumen útil "
                     f"{V * 1000:.0f} L ({lado:.2f} × {lado:.2f} × {h_util:.2f} m) · fondo a {fondo:.2f} m · "
                     f"impulsión {sz[0]} ({v:.2f} m/s, {L:g} m) · CDT {H:.1f} m → {hp:.2f} HP "
                     f"({hp_com or 'más de 100'} HP) · {nb} + {reserva} de reserva." +
        (f" Bomba sugerida: {c['seleccion'][0]['marca']} {c['seleccion'][0]['modelo']}." if c.get("seleccion") else ""))
    if Qin <= 0:
        msg(res, "aviso", "El cárcamo no recibe unidades de descarga.")
    return c


def calc_desague(pr, sis):
    """Drenaje sanitario o pluvial. Con varias descargas, cada una calcula la red que llega a ella y los
    resultados se juntan (el pluvial suele salir por varios puntos: calle, estacionamiento, pozo)."""
    res = nuevo_resultado(sis)
    tramos_sis = [t for t in pr.d["tramos"] if t["sis"] == sis]
    if not tramos_sis:
        res["calculado"] = False
        res["resumen"] = "Sin tramos dibujados."
        return res
    fuentes = [n for n in pr.d["nodos"] if n["sis"] == sis and n["tipo"] == "fuente"]
    if not fuentes:
        msg(res, "error", "Coloque la descarga (red municipal, cárcamo o pozo) para calcular.")
        res["resumen"] = "Falta la descarga."
        return res
    if len(fuentes) == 1:
        return _calc_desague_red(pr, sis, fuentes[0]["id"])
    unidad = "UD" if sis == "san" else "l/s"
    partes, vistos = [], {}
    for f in fuentes:
        if f["id"] in vistos:
            msg(res, "aviso", f"{_nombre_nodo(pr, f)} está en la misma red que {_nombre_nodo(pr, vistos[f['id']])}: "
                              f"esa red se calcula hacia la primera y esta descarga se ignora.")
            continue
        r = _calc_desague_red(pr, sis, f["id"], sueltos=False)
        for nid in r["nodos"]:
            vistos.setdefault(nid, f)
        partes.append((f, r))
    res["redes"] = []
    for f, r in partes:
        nom = _nombre_nodo(pr, f)
        res["tramos"].update(r["tramos"])
        res["nodos"].update(r["nodos"])
        res["mensajes"] += [(t, f"{nom}: {x}") for t, x in r["mensajes"]]
        res["ok"] = res["ok"] and r["ok"]
        for k in ("registros", "marcas", "ventilaciones"):
            if r.get(k) is not None:
                res.setdefault(k, [])
                res[k] += r[k]
        if r.get("carcamo") and not res.get("carcamo"):
            res["carcamo"] = r["carcamo"]
        res["redes"].append({"raiz": f["id"], "nombre": nom, "total": r.get("total", 0.0),
                             "prof_llegada": r.get("prof_llegada", 0.0), "resumen": r.get("resumen", "")})
    sueltos = [t["id"] for t in tramos_sis if not t.get("retorno")
               and t["a"] not in res["nodos"] and t["b"] not in res["nodos"]]
    if sueltos:
        msg(res, "aviso", f"{len(sueltos)} tramo(s) no están conectados a ninguna descarga: {', '.join(sueltos[:8])}.")
    res["raiz"] = partes[0][0]["id"]
    res["prof_llegada"] = res["redes"][0]["prof_llegada"]
    res["total"] = sum(x["total"] for x in res["redes"])
    res["resumen"] = (f"{len(partes)} descargas, total {res['total']:.2f} {unidad}: " +
                      " | ".join(f"{x['nombre']} {x['total']:.2f}" for x in res["redes"]))
    return res


def _calc_desague_red(pr, sis, raiz, sueltos=True):
    """Red de drenaje que llega a la descarga «raiz» (árbol desde la descarga)."""
    P = pr.P
    res = nuevo_resultado(sis)
    res["raiz"] = raiz
    A = arbol(pr, sis, raiz)
    _avisos_arbol(res, A if sueltos else dict(A, sueltos=[]))
    C, i_ll = float(P["lluvia_C"]), float(P["lluvia_i"])
    inifed = es_inifed(P)
    plantas = len({m["nivel"] for m in pr.d["muebles"] if "san" in K.MUEBLES[m["tipo"]]["sis"]}) or 1

    loc = {}
    for nid in A["orden"]:
        n = pr.nod[nid]
        m = pr.mue.get(n.get("mueble")) if n.get("mueble") else None
        d = {"u": 0.0, "dmin": 0}
        if m:
            if sis == "san":
                d["u"] = float(pr.dato_mueble(m, "ud", 0))
                d["dmin"] = int(pr.dato_mueble(m, "dmin", 50))
            else:
                area = float(pr.dato_mueble(m, "area", 0))
                d["u"] = C * i_ll * area / 3600.0
                d["dmin"] = 75
        elif sis == "pluv" and n.get("area"):
            d["u"] = C * i_ll * float(n["area"]) / 3600.0
        loc[nid] = d
    acc = {}
    for nid in reversed(A["orden"]):
        a = dict(loc[nid])
        for c in A["hijos"][nid]:
            a["u"] += acc[c]["u"]
            a["dmin"] = max(a["dmin"], acc[c]["dmin"])
        acc[nid] = a

    info = {}
    for v in reversed(A["orden"][1:]):           # de aguas arriba hacia la descarga
        t = pr.tra[A["tpadre"][v]]
        sizes = K.diametros(t["mat"])
        mat = K.MATERIALES[t["mat"]]
        vert = pr.es_vertical(t)
        s = float(t.get("pend") or P["pend_san" if sis == "san" else "pend_pluv"])
        u = acc[v]["u"]
        dn_hijos = max((info[c]["sizes"][info[c]["idx"]][2] for c in A["hijos"][v]), default=0)

        def capacidad(sz):
            if sis == "san":
                return _cap_san(sz[2], vert, s, inifed, plantas)
            if vert:
                return K.PLUV_BAJADA_LPS.get(int(round(sz[2])), 0)
            return manning_parcial(sz[1], s, mat.get("n", 0.009), float(P["pluv_llenado"]))[0]

        fijo = _indice_diam(sizes, t.get("diam")) if t.get("diam") else None
        if fijo is not None:
            idx = fijo
        else:
            idx = len(sizes) - 1
            for k, sz in enumerate(sizes):
                if sz[2] < acc[v]["dmin"] or sz[2] < dn_hijos:
                    continue
                if capacidad(sz) >= u - 1e-9:
                    idx = k
                    break
        sz = sizes[idx]
        cap = capacidad(sz)
        Qll, vll = manning_parcial(sz[1], s, mat.get("n", 0.009), 1.0)
        info[v] = {"t": t, "sizes": sizes, "idx": idx}
        ok = cap >= u - 1e-9 and sz[2] >= acc[v]["dmin"]
        nota = ""
        if not vert:
            if sis == "san" and ((sz[2] < 100 and s < 2) or s < 1):
                nota = "pendiente baja"
                ok = False
        if not ok:
            msg(res, "error", f"Tramo {t['id']}: {sz[0]} no cumple "
                              f"({'UD' if sis == 'san' else 'l/s'} {u:.2f} > capacidad {cap:.2f}"
                              f"{', ' + nota if nota else ''}).")
        # gasto y velocidad reales (sanitario: UD → l/s con la curva de Hunter de tanque)
        Qr = gasto_hunter(u, False) if sis == "san" else u
        vr = yD_r = None
        if not vert and Qr > 0:
            if Qr >= Qll:
                yD_r, vr = 1.0, vll
            else:
                lo, hi = 0.05, 1.0
                for _ in range(40):
                    m = (lo + hi) / 2
                    if manning_parcial(sz[1], s, mat.get("n", 0.009), m)[0] < Qr:
                        lo = m
                    else:
                        hi = m
                yD_r = hi
                vr = manning_parcial(sz[1], s, mat.get("n", 0.009), hi)[1]
        res["tramos"][t["id"]] = {
            "Q": Qr, "v": vr, "yD": yD_r,
            "de": v, "a": A["padre"][v], "L": pr.longitud(t), "u": u, "mat": t["mat"], "diam": sz[0],
            "dn": sz[2], "di": sz[1], "pend": None if vert else s, "cap": cap, "uso": u / cap if cap else 9.99,
            "v_lleno": vll, "Q_lleno": Qll, "vertical": vert, "ok": ok, "fijo": fijo is not None}
    for nid in A["orden"]:
        res["nodos"][nid] = {"u": acc[nid]["u"], "nombre": _nombre_nodo(pr, pr.nod[nid]), "ok": True}
    _registros(pr, res, A, sis)
    if sis == "san" and pr.nod[raiz].get("fuente") == "carcamo":
        res["carcamo"] = calc_carcamo(pr, res, pr.nod[raiz], acc[raiz]["u"])
    if sis == "san" and inifed:
        if plantas > 3:
            msg(res, "info", f"Bajadas con la tabla 3.4 de INIFED (edificio de {plantas} plantas con muebles).")
        res["ventilaciones"] = []
        for v in A["orden"][1:]:
            t = pr.tra[A["tpadre"][v]]
            u_ = A["padre"][v]
            if not pr.es_vertical(t) or (u_ != raiz and pr.es_vertical(pr.tra[A["tpadre"][u_]])):
                continue
            # pie de una bajada: sube por la columna sumando su altura
            L, x = 0.0, v
            while True:
                L += pr.longitud(pr.tra[A["tpadre"][x]])
                arriba = [c for c in A["hijos"][x] if pr.es_vertical(pr.tra[A["tpadre"][c]])]
                if not arriba:
                    break
                x = arriba[0]
            r = res["tramos"][t["id"]]
            Lv = L + float(P.get("vent_extra", 1.0))
            dv, fila = ventilacion_inifed(r["dn"], r["u"], Lv)
            res["ventilaciones"].append({"tramo": t["id"], "dn": r["dn"], "ud": r["u"], "L": Lv, "dv": dv})
            if dv:
                msg(res, "info", f"Bajada {t['id']} ({r['diam']}, {r['u']:.0f} UD, ventilación ≈ {Lv:.1f} m): "
                                 f"ventilación de {dv} mm como mínimo (INIFED tabla 3.5).")
            else:
                msg(res, "aviso", f"Bajada {t['id']} ({r['diam']}, {r['u']:.0f} UD): fuera de la tabla 3.5 de "
                                  f"INIFED; revise la ventilación.")
    unidad = "UD" if sis == "san" else "l/s"
    tot = acc[raiz]["u"]
    sz_d = [r["diam"] for r in res["tramos"].values() if r["a"] == raiz]
    res["resumen"] = f"Total {tot:.2f} {unidad} en la descarga" + (f" · llega con {sz_d[0]}" if sz_d else "")
    res["total"] = tot
    return res


# ===================================================================== GAS ===
def gas_props(P):
    lp = float(P.get("gas_tipo", 0)) < 0.5
    med = float(P.get("gas_medidor", 0)) >= 0.5
    if lp:
        Pb = float(P["gas_P_baja_LP_med"] if med else P["gas_P_baja_LP"])
        dpb = float(P["gas_dp_baja_med"] if med else P["gas_dp_baja"])
    else:
        Pb, dpb = float(P["gas_P_baja_GN"]), float(P["gas_dp_baja"])
    return {
        "lp": lp, "medidor": med, "S": float(P["gas_S_LP"] if lp else P["gas_S_GN"]),
        "PCS": float(P["gas_PCS_LP"] if lp else P["gas_PCS_GN"]),
        "Pbaja": Pb, "dp_baja": dpb,                                   # g/cm², %
    }


def factor_Fb(pr, mat, etiqueta, di_mm, S, medidor=False):
    """Fb del Dr. Pole: captura del usuario, tabla NOM-004 / fabricante, o calculado con C/D⁵."""
    k = 1 if medidor else 0
    usr = pr.d.get("fb", {}).get(mat, {}).get(etiqueta)
    if usr and usr[k]:
        return float(usr[k]), "capturado"
    nom = K.FB_NOM.get(mat, {}).get(etiqueta)
    if nom:
        return nom[k], "NOM-004" if mat != "gas_mc" else "fabricante"
    Dcm = di_mm / 10.0
    f = float(pr.P["pole_C"]) * (S / 1.52) / Dcm ** 5
    return (f * 0.9555 if medidor else f), "calculado"


def factor_Fa(pr, mat, etiqueta):
    usr = pr.d.get("fa", {}).get(mat, {}).get(etiqueta)
    if usr:
        return float(usr)
    return K.FA_NOM.get(mat, {}).get(etiqueta)


def calc_gas(pr):
    P = pr.P
    res = nuevo_resultado("gas")
    tramos_sis = [t for t in pr.d["tramos"] if t["sis"] == "gas"]
    if not tramos_sis:
        res["calculado"] = False
        res["resumen"] = "Sin tramos dibujados."
        return res
    fuentes = [n for n in pr.d["nodos"] if n["sis"] == "gas" and n["tipo"] == "fuente"]
    if not fuentes:
        msg(res, "error", "Coloque el tanque o medidor para calcular.")
        res["resumen"] = "Falta el tanque o medidor."
        return res
    gp = gas_props(P)
    S, PCS = gp["S"], gp["PCS"]
    metodo_baja = "renouard" if float(P.get("gas_metodo_baja", 0)) >= 0.5 else "pole"
    metodo_alta = "renouard" if float(P.get("gas_metodo_alta", 0)) >= 0.5 else "nom"
    if metodo_baja == "pole" and not gp["lp"]:
        msg(res, "aviso", "Los factores Fb de la NOM-004-SEDG son para propano; con gas natural use Renouard.")
    fuera_tabla = set()
    leq = 1 + float(P["gas_leq"]) / 100.0
    raiz = fuentes[0]["id"]
    A = arbol(pr, "gas", raiz)
    _avisos_arbol(res, A)

    # zonas: cada nodo sabe la zona del gas que sale de él y la presión de inicio de esa zona
    zona_sal, p_ini_zona, inicio = {}, {}, {}
    for nid in A["orden"]:
        n = pr.nod[nid]
        if nid == raiz:
            z = n.get("zona", "baja")
            zona_sal[nid] = z
            p_ini_zona[nid] = float(n.get("p0") or (gp["Pbaja"] if z == "baja" else 1.5))
            inicio[nid] = nid
        elif n["tipo"] == "regulador":
            zona_sal[nid] = n.get("zona", "baja")
            p_ini_zona[nid] = float(n.get("p0") or gp["Pbaja"])
            inicio[nid] = nid
        else:
            u = A["padre"][nid]
            zona_sal[nid] = zona_sal[u]
            p_ini_zona[nid] = p_ini_zona[u]
            inicio[nid] = inicio[u]

    # demanda
    qloc = {}
    for nid in A["orden"]:
        n = pr.nod[nid]
        m = pr.mue.get(n.get("mueble")) if n.get("mueble") else None
        q = 0.0
        if m and nid != raiz:
            if "q_m3h" in m.get("props", {}):
                q = float(m["props"]["q_m3h"])
            elif "kw" in m.get("props", {}):
                q = float(m["props"]["kw"]) / PCS
            else:      # consumo típico de la NOM-004 (propano) llevado al gas elegido por poder calorífico
                q = float(pr.dato_mueble(m, "qg", 0)) * K.PCS_PROPANO_NOM / PCS
        qloc[nid] = q
    Q = {}
    for nid in reversed(A["orden"]):
        Q[nid] = qloc[nid] + sum(Q[c] for c in A["hijos"][nid])

    # longitudes equivalentes desde el inicio de zona
    Lz, Le = {raiz: 0.0}, {}
    for v in A["orden"][1:]:
        u = A["padre"][v]
        t = pr.tra[A["tpadre"][v]]
        Le[v] = pr.longitud(t) * leq + 1.25 * k_accesorio(pr.nod[v])   # accesorio: Le = K·D/f, D 25 mm
        Lz[v] = Le[v] + (0.0 if inicio[u] == u else Lz[u])
    Lfin = {}
    for v in reversed(A["orden"]):
        n = pr.nod[v]
        if n["tipo"] == "regulador" or not A["hijos"][v]:
            Lfin[v] = Lz.get(v, 0.0)
        else:
            Lfin[v] = max([Lz.get(v, 0.0)] + [Lfin[c] for c in A["hijos"][v]])

    def zona_de(v):
        return zona_sal[A["padre"][v]]

    def caida(v, di, etiqueta, mat):
        """Caída del tramo que llega a v: en baja %, en alta bar² (P1² − P2²)."""
        q = Q[v]
        if q <= 0:
            return 0.0
        z = zona_de(v)
        if z == "baja":
            if metodo_baja == "pole":
                fb, origen = factor_Fb(pr, mat, etiqueta, di, S, gp["medidor"])
                if origen == "calculado":
                    fuera_tabla.add(f"{K.MATERIALES[mat]['nombre']} {etiqueta}")
                return q * q * fb * Le[v]
            dp_mbar = 23200.0 * S * Le[v] * q ** 1.82 * di ** -4.82
            return dp_mbar / (p_ini_zona[A["padre"][v]] * MBAR_POR_GCM2) * 100.0
        if metodo_alta == "nom":
            fa = factor_Fa(pr, mat, etiqueta)
            if fa is not None:          # (g/cm²)² → bar²
                return q * q * fa * Le[v] * (MBAR_POR_GCM2 / 1000.0) ** 2
            fuera_tabla.add(f"{K.MATERIALES[mat]['nombre']} {etiqueta} (Fa)")
        return 48.6 * S * Le[v] * q ** 1.82 * di ** -4.82

    def presupuesto(v):
        u = A["padre"][v]
        z = zona_de(v)
        p0 = p_ini_zona[u]
        if z == "baja":
            return gp["dp_baja"]                     # %
        P0 = p0 * BAR_POR_KGCM2 + PATM_BAR
        Pmin = P0 - float(P["gas_dp_alta"]) / 100.0 * p0 * BAR_POR_KGCM2
        return P0 * P0 - Pmin * Pmin                  # bar²

    info = {}
    for v in A["orden"][1:]:
        t = pr.tra[A["tpadre"][v]]
        sizes = K.diametros(t["mat"])
        fijo = _indice_diam(sizes, t.get("diam")) if t.get("diam") else None
        if fijo is not None:
            idx = fijo
        else:
            g = presupuesto(v) / max(Lfin[v], 1e-6)
            idx = len(sizes) - 1
            for k, sz in enumerate(sizes):
                if caida(v, sz[1], sz[0], t["mat"]) / max(Le[v], 1e-9) <= g + 1e-12:
                    idx = k
                    break
        info[v] = {"t": t, "sizes": sizes, "idx": idx, "fijo": fijo is not None}
    for v in reversed(A["orden"][1:]):
        it = info[v]
        if it["fijo"] or pr.nod[v]["tipo"] == "regulador":
            continue
        di_req = max((info[c]["sizes"][info[c]["idx"]][1] for c in A["hijos"][v]
                      if zona_de(c) == zona_de(v)), default=0)
        while it["idx"] < len(it["sizes"]) - 1 and it["sizes"][it["idx"]][1] < di_req - 0.01:
            it["idx"] += 1

    # presiones resultantes
    pres, pct = {}, {}

    def recorrer():
        for nid in A["orden"]:
            if nid == raiz:
                pres[nid], pct[nid] = p_ini_zona[nid], 0.0
                continue
            u = A["padre"][nid]
            it = info[nid]
            sz = it["sizes"][it["idx"]]
            z = zona_de(nid)
            d = caida(nid, sz[1], sz[0], it["t"]["mat"])
            it["dp"] = d
            if inicio[u] == u:                  # la fuente o un regulador inician la zona
                p_in, pct_in = p_ini_zona[u], 0.0
            else:
                p_in, pct_in = pres[u], pct[u]
            if z == "baja":
                pct[nid] = pct_in + d
                pres[nid] = p_ini_zona[u] * (1 - pct[nid] / 100.0)
            else:
                P1 = p_in * BAR_POR_KGCM2 + PATM_BAR
                P2 = math.sqrt(max(P1 * P1 - d, 0.0))
                pres[nid] = (P2 - PATM_BAR) / BAR_POR_KGCM2
                pct[nid] = (1 - pres[nid] / p_ini_zona[u]) * 100.0 if p_ini_zona[u] else 0
            it["pres_in"] = p_in

    recorrer()
    for _ in range(300):
        peor, val = None, 0.0
        for nid in A["orden"][1:]:
            lim = gp["dp_baja"] if zona_de(nid) == "baja" else float(P["gas_dp_alta"])
            if pct[nid] - lim > val + 1e-6:
                peor, val = nid, pct[nid] - lim
        if peor is None:
            break
        camino, x = [], peor
        while A["padre"][x] is not None and pr.nod[A["padre"][x]]["tipo"] != "regulador":
            camino.append(x)
            x = A["padre"][x]
        if A["padre"][x] is not None:
            camino.append(x)
        cand = [c for c in camino if not info[c]["fijo"] and info[c]["idx"] < len(info[c]["sizes"]) - 1
                and Q[c] > 0]
        if not cand:
            break
        c = max(cand, key=lambda k: info[k].get("dp", 0))
        info[c]["idx"] += 1
        di_req = info[c]["sizes"][info[c]["idx"]][1]
        for x in camino[camino.index(c) + 1:]:           # aguas arriba (misma zona) no queda menor
            it = info[x]
            if not it["fijo"]:
                while it["idx"] < len(it["sizes"]) - 1 and it["sizes"][it["idx"]][1] < di_req - 0.01:
                    it["idx"] += 1
        recorrer()

    for v in A["orden"][1:]:
        it = info[v]
        t = it["t"]
        sz = it["sizes"][it["idx"]]
        z = zona_de(v)
        lim = gp["dp_baja"] if z == "baja" else float(P["gas_dp_alta"])
        ok = pct[v] <= lim + 1e-6
        vel = 0.0
        if Q[v] > 0:
            area = math.pi * (sz[1] / 1000) ** 2 / 4
            pabs = (pres[v] * BAR_POR_KGCM2 + PATM_BAR) if z == "alta" else PATM_BAR
            vel = Q[v] / 3600.0 / area * PATM_BAR / pabs
        if z == "alta" and vel > float(P["gas_vmax_alta"]):
            ok = False
            msg(res, "error", f"Tramo {t['id']}: velocidad {vel:.1f} m/s mayor que {P['gas_vmax_alta']:.0f} m/s.")
        if Q[v] > 0 and Q[v] / sz[1] >= 150 and (z == "alta" or metodo_baja == "renouard"):
            msg(res, "aviso", f"Tramo {t['id']}: Q/D = {Q[v] / sz[1]:.0f} ≥ 150, fuera del rango de Renouard.")
        res["tramos"][t["id"]] = {
            "de": A["padre"][v], "a": v, "L": pr.longitud(t), "Le": Le[v], "Q": Q[v], "mat": t["mat"],
            "diam": sz[0], "di": sz[1], "zona": z, "dp": it.get("dp", 0.0), "pct": pct[v], "p_fin": pres[v],
            "v": vel, "ok": ok, "fijo": it["fijo"], "vertical": pr.es_vertical(t),
            "unidad": "g/cm²" if z == "baja" else "kg/cm²",
            "metodo": ("Dr. Pole" if metodo_baja == "pole" else "Renouard lineal") if z == "baja"
            else ("NOM-004 Fa" if metodo_alta == "nom" and factor_Fa(pr, t["mat"], sz[0]) is not None
                  else "Renouard cuadrática")}
        if not ok and pct[v] > lim:
            msg(res, "error", f"Tramo {t['id']}: caída acumulada {pct[v]:.2f} % mayor que {lim:.1f} %.")
    for nid in A["orden"]:
        n = pr.nod[nid]
        res["nodos"][nid] = {"p": pres[nid], "pct": pct[nid], "Q": Q[nid], "nombre": _nombre_nodo(pr, n),
                             "zona": zona_sal[nid], "ok": True}
        if n["tipo"] == "regulador":
            f_u = 1.0 if zona_sal[nid] == "alta" else 1000.0          # alta en kg/cm², baja en g/cm²
            if zona_sal.get(A["padre"].get(nid)) == "alta" and pres[nid] * f_u < p_ini_zona[nid]:
                msg(res, "error", f"Regulador {nid}: presión de entrada menor que la de salida.")
            z_in = zona_sal.get(A["padre"].get(nid))
            if z_in == "baja" and zona_sal[nid] == "alta":
                msg(res, "error", f"Regulador {nid}: es de 1.ª etapa (alta regulada) pero le llega baja presión; "
                                  f"debe ir antes del de 2.ª etapa, del lado del tanque.")
            elif z_in == "baja":
                msg(res, "aviso", f"Regulador {nid}: le llega baja presión regulada (dos reguladores de baja en "
                                  f"serie). Revise el tipo de cada regulador o del tanque.")
    for nid in A["orden"]:
        if qloc.get(nid, 0) > 0 and zona_sal.get(nid) == "alta":
            msg(res, "error", f"{_nombre_nodo(pr, pr.nod[nid])}: el aparato recibe alta presión regulada; ponga un "
                              f"regulador de 2.ª etapa (baja) antes de él.")
    if fuera_tabla:
        msg(res, "aviso", "Sin factor en la tabla NOM-004 para: " + ", ".join(sorted(fuera_tabla)) +
            ". Se usó un valor calculado; captúrelo en «Parámetros».")
    finales = [nid for nid in A["orden"] if qloc.get(nid, 0) > 0]
    res["Q_total"] = Q[raiz]
    if finales:
        peor = max(finales, key=lambda k: pct[k])
        res["critico"] = peor
        res["resumen"] = (f"Q = {Q[raiz]:.3f} m³/h ({'LP' if gp['lp'] else 'natural'}) · aparato más "
                          f"desfavorable: {res['nodos'][peor]['nombre']} con {pct[peor]:.4f} % de caída (máx. {gp['dp_baja']:g} %)")
    else:
        res["resumen"] = f"Q = {Q[raiz]:.3f} m³/h"
    return res


# ================================================================ TODO ===
def calcular_todo(pr):
    r = calc_hidraulica(pr)
    r["san"] = calc_desague(pr, "san")
    r["pluv"] = calc_desague(pr, "pluv")
    r["gas"] = calc_gas(pr)
    r["pci"] = calc_agua(pr, "pci")
    return r
