# -*- coding: utf-8 -*-
"""Lectura de DXF de texto: capas, bloques (INSERT anidados), cotas, líneas, polilíneas con arcos,
círculos, arcos, elipses, splines y textos. Todo se aplana a polilíneas por capa.

También convierte las líneas de capas elegidas en una red de tramos (nodos unidos por coincidencia de
extremos y divididos en las uniones en T).
"""
import math

UNIDADES_INSUNITS = {1: 0.0254, 2: 0.3048, 4: 0.001, 5: 0.01, 6: 1.0}
MAX_PRIMITIVAS = 400000
# unidades en que pudo dibujarse el DXF → metros por unidad
UNIDADES_DXF = [("milímetros", 0.001), ("centímetros", 0.01), ("metros", 1.0), ("kilómetros", 1000.0),
                ("pulgadas", 0.0254), ("pies", 0.3048)]


def _pares(texto):
    lineas = texto.splitlines()
    pares = []
    i = 0
    n = len(lineas)
    while i + 1 < n:
        c = lineas[i].strip()
        try:
            cod = int(c)
        except ValueError:
            i += 1
            continue
        pares.append((cod, lineas[i + 1].strip()))
        i += 2
    return pares


def _g(e, cod, defecto=None):
    for c, v in e["p"]:
        if c == cod:
            return v
    return defecto


def _gf(e, cod, defecto=0.0):
    v = _g(e, cod)
    try:
        return float(v) if v is not None else defecto
    except ValueError:
        return defecto


def leer(texto):
    """Devuelve {'insunits', 'entidades', 'bloques', 'capas'}."""
    if texto.startswith("AutoCAD Binary DXF"):
        raise ValueError("El DXF es binario. Guárdelo como DXF de texto (ASCII).")
    pares = _pares(texto)
    cab, bloques, ents, capas = {}, {}, [], set()
    i, n = 0, len(pares)

    def entidad(i):
        tipo = pares[i][1]
        p = []
        i += 1
        while i < n and pares[i][0] != 0:
            p.append(pares[i])
            i += 1
        return {"tipo": tipo, "p": p}, i

    while i < n:
        c, v = pares[i]
        if c == 0 and v == "SECTION" and i + 1 < n:
            nombre = pares[i + 1][1]
            i += 2
            if nombre == "HEADER":
                while i < n and not (pares[i][0] == 0 and pares[i][1] == "ENDSEC"):
                    if pares[i][0] == 9 and pares[i][1] == "$INSUNITS" and i + 1 < n:
                        try:
                            cab["insunits"] = int(pares[i + 1][1])
                        except ValueError:
                            pass
                    i += 1
            elif nombre in ("BLOCKS", "ENTITIES"):
                blk = None
                while i < n:
                    if pares[i][0] == 0 and pares[i][1] == "ENDSEC":
                        break
                    if pares[i][0] != 0:
                        i += 1
                        continue
                    e, i = entidad(i)
                    if e["tipo"] == "BLOCK":
                        blk = {"nombre": _g(e, 2, ""), "bx": _gf(e, 10), "by": _gf(e, 20), "ents": []}
                        continue
                    if e["tipo"] == "ENDBLK":
                        if blk:
                            bloques[blk["nombre"]] = blk
                        blk = None
                        continue
                    if e["tipo"] == "POLYLINE":
                        e["verts"] = []
                        while i < n and pares[i][0] == 0 and pares[i][1] in ("VERTEX", "SEQEND"):
                            vtx, i = entidad(i)
                            if vtx["tipo"] == "SEQEND":
                                break
                            e["verts"].append(vtx)
                    (blk["ents"] if blk is not None else ents).append(e)
            else:
                while i < n and not (pares[i][0] == 0 and pares[i][1] == "ENDSEC"):
                    i += 1
        i += 1
    return {"insunits": cab.get("insunits", 0), "entidades": ents, "bloques": bloques}


# ----------------------------------------------------------------- afines --
def _mul(A, B):
    a, b, c, d, e, f = A
    a2, b2, c2, d2, e2, f2 = B
    return (a * a2 + c * b2, b * a2 + d * b2, a * c2 + c * d2, b * c2 + d * d2,
            a * e2 + c * f2 + e, b * e2 + d * f2 + f)


def _ap(T, x, y):
    return T[0] * x + T[2] * y + T[4], T[1] * x + T[3] * y + T[5]


ID = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)


def _arco_pts(cx, cy, r, a0, a1, paso=10.0):
    if a1 < a0:
        a1 += 360.0
    nseg = max(4, int(math.ceil((a1 - a0) / paso)))
    out = []
    for k in range(nseg + 1):
        a = math.radians(a0 + (a1 - a0) * k / nseg)
        out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return out


def _bulge(p1, p2, b):
    """Puntos intermedios de un segmento con bulge (sin incluir p1, sí p2)."""
    if abs(b) < 1e-9:
        return [p2]
    x1, y1 = p1
    x2, y2 = p2
    th = 4 * math.atan(b)
    c = math.hypot(x2 - x1, y2 - y1)
    if c < 1e-12:
        return [p2]
    mx, my = (x1 + x2) / 2, (y1 + y2) / 2
    s = c / (2 * math.tan(th / 2))
    nx, ny = -(y2 - y1) / c, (x2 - x1) / c
    cx, cy = mx + nx * s, my + ny * s
    R = math.hypot(x1 - cx, y1 - cy)
    a0 = math.atan2(y1 - cy, x1 - cx)
    nseg = max(2, int(abs(math.degrees(th)) / 10))
    pts = []
    for k in range(1, nseg + 1):
        a = a0 + th * k / nseg
        pts.append((cx + R * math.cos(a), cy + R * math.sin(a)))
    pts[-1] = p2
    return pts


def _verts_lw(e):
    vs = []
    for c, v in e["p"]:
        try:
            if c == 10:
                vs.append([float(v), 0.0, 0.0])
            elif c == 20 and vs:
                vs[-1][1] = float(v)
            elif c == 42 and vs:
                vs[-1][2] = float(v)
        except ValueError:
            pass
    return vs


def _polilinea(vs, cerrada):
    if not vs:
        return []
    pts = [(vs[0][0], vs[0][1])]
    m = len(vs)
    rng = range(m if cerrada else m - 1)
    for k in rng:
        a = vs[k]
        b = vs[(k + 1) % m]
        pts.extend(_bulge((a[0], a[1]), (b[0], b[1]), a[2]))
    return pts


def aplanar(doc):
    """{capa: {'p': [[x0,y0,x1,y1,...], ...], 't': [(x, y, h, rot, texto)]}} en unidades del dibujo."""
    out = {}
    cuenta = [0]
    bloques = doc["bloques"]

    def capa_de(e, heredada):
        c = _g(e, 8, "0")
        return heredada if (c == "0" and heredada) else c

    def poner(capa, pts, T):
        if len(pts) < 2 or cuenta[0] > MAX_PRIMITIVAS:
            return
        flat = []
        for x, y in pts:
            X, Y = _ap(T, x, y)
            flat.extend((X, Y))
        c = out.setdefault(capa, {"p": [], "t": [], "b": []})
        c["p"].append(flat)
        c.setdefault("b", []).append(T is not ID)      # True: viene de un bloque (no es tubería)
        cuenta[0] += 1

    def rec(ents, T, heredada, prof):
        if prof > 12:
            return
        for e in ents:
            t = e["tipo"]
            capa = capa_de(e, heredada)
            try:
                if t == "LINE":
                    poner(capa, [(_gf(e, 10), _gf(e, 20)), (_gf(e, 11), _gf(e, 21))], T)
                elif t == "LWPOLYLINE":
                    poner(capa, _polilinea(_verts_lw(e), int(_gf(e, 70)) & 1), T)
                elif t == "POLYLINE":
                    vs = [[_gf(v, 10), _gf(v, 20), _gf(v, 42)] for v in e.get("verts", [])
                          if not (int(_gf(v, 70)) & 16)]
                    poner(capa, _polilinea(vs, int(_gf(e, 70)) & 1), T)
                elif t == "CIRCLE":
                    poner(capa, _arco_pts(_gf(e, 10), _gf(e, 20), _gf(e, 40), 0, 360), T)
                elif t == "ARC":
                    poner(capa, _arco_pts(_gf(e, 10), _gf(e, 20), _gf(e, 40), _gf(e, 50), _gf(e, 51)), T)
                elif t == "ELLIPSE":
                    cx, cy = _gf(e, 10), _gf(e, 20)
                    mx, my = _gf(e, 11), _gf(e, 21)
                    ra = _gf(e, 40, 1.0)
                    t0, t1 = _gf(e, 41, 0.0), _gf(e, 42, 2 * math.pi)
                    if t1 < t0:
                        t1 += 2 * math.pi
                    nseg = max(8, int((t1 - t0) / math.radians(10)))
                    pts = []
                    for k in range(nseg + 1):
                        a = t0 + (t1 - t0) * k / nseg
                        pts.append((cx + mx * math.cos(a) - my * ra * math.sin(a),
                                    cy + my * math.cos(a) + mx * ra * math.sin(a)))
                    poner(capa, pts, T)
                elif t == "SPLINE":
                    fx = [float(v) for c, v in e["p"] if c == 11]
                    fy = [float(v) for c, v in e["p"] if c == 21]
                    if len(fx) < 2:
                        fx = [float(v) for c, v in e["p"] if c == 10]
                        fy = [float(v) for c, v in e["p"] if c == 20]
                    poner(capa, list(zip(fx, fy)), T)
                elif t in ("TEXT", "MTEXT"):
                    txt = _g(e, 1, "") or ""
                    if t == "MTEXT":
                        txt = txt.replace("\\P", " ")
                        while "\\" in txt and ";" in txt:
                            a = txt.find("\\")
                            b = txt.find(";", a)
                            if b < 0:
                                break
                            txt = txt[:a] + txt[b + 1:]
                        txt = txt.replace("{", "").replace("}", "")
                    x, y = _ap(T, _gf(e, 10), _gf(e, 20))
                    esc = math.sqrt(abs(T[0] * T[3] - T[1] * T[2]))
                    rot = _gf(e, 50) + math.degrees(math.atan2(T[1], T[0]))
                    if txt.strip():
                        out.setdefault(capa, {"p": [], "t": []})["t"].append(
                            (x, y, _gf(e, 40, 0.2) * esc, rot, txt.strip()[:80]))
                elif t in ("INSERT", "DIMENSION"):
                    b = bloques.get(_g(e, 2, ""))
                    if not b:
                        continue
                    if t == "DIMENSION":
                        rec(b["ents"], T, capa, prof + 1)
                        continue
                    x, y = _gf(e, 10), _gf(e, 20)
                    sx, sy = _gf(e, 41, 1.0) or 1.0, _gf(e, 42, 1.0) or 1.0
                    rot = math.radians(_gf(e, 50))
                    ncol, nfil = int(_gf(e, 70, 1)) or 1, int(_gf(e, 71, 1)) or 1
                    dc, df = _gf(e, 44), _gf(e, 45)
                    cr, sr = math.cos(rot), math.sin(rot)
                    for ci in range(min(ncol, 50)):
                        for fi in range(min(nfil, 50)):
                            ox, oy = ci * dc, fi * df
                            M = (cr * sx, sr * sx, -sr * sy, cr * sy,
                                 x + cr * ox - sr * oy, y + sr * ox + cr * oy)
                            M = _mul(M, (1, 0, 0, 1, -b["bx"], -b["by"]))
                            rec(b["ents"], _mul(T, M), capa, prof + 1)
            except (ValueError, ZeroDivisionError):
                continue

    rec(doc["entidades"], ID, None, 0)
    return out


def insertos(doc, max_prof=4):
    """Bloques insertados: [(nombre, capa, x, y, rot_grados, atributos)] en unidades del dibujo (también
    anidados); atributos = textos de los ATTRIB que siguen al INSERT."""
    out = []
    bloques = doc["bloques"]

    def rec(ents, T, heredada, prof):
        if prof > max_prof:
            return
        for k, e in enumerate(ents):
            if e["tipo"] != "INSERT":
                continue
            atrib = []
            for e2 in ents[k + 1:]:
                if e2["tipo"] != "ATTRIB":
                    break
                v = (_g(e2, 1, "") or "").strip()
                if v:
                    atrib.append(v)
            nombre = _g(e, 2, "")
            b = bloques.get(nombre)
            c = _g(e, 8, "0")
            capa = heredada if (c == "0" and heredada) else c
            try:
                x, y = _gf(e, 10), _gf(e, 20)
                sx, sy = _gf(e, 41, 1.0) or 1.0, _gf(e, 42, 1.0) or 1.0
                rot = math.radians(_gf(e, 50))
            except ValueError:
                continue
            X, Y = _ap(T, x, y)
            out.append((nombre, capa, X, Y, math.degrees(rot + math.atan2(T[1], T[0])), atrib))
            if b and not nombre.startswith("*"):
                cr, sr = math.cos(rot), math.sin(rot)
                M = _mul((cr * sx, sr * sx, -sr * sy, cr * sy, x, y), (1, 0, 0, 1, -b["bx"], -b["by"]))
                rec(b["ents"], _mul(T, M), capa, prof + 1)

    rec(doc["entidades"], ID, None, 0)
    return out


def extension(prims):
    xs, ys = [], []
    for c in prims.values():
        for p in c["p"]:
            xs.extend(p[0::2])
            ys.extend(p[1::2])
    if not xs:
        return 0, 0, 1, 1
    xs.sort()
    ys.sort()
    k = len(xs) // 100      # recorta 1 % de puntos lejanos para ignorar basura del dibujo
    return xs[k], ys[k], xs[-1 - k], ys[-1 - k]


def unidades_sugeridas(doc, prims):
    u = UNIDADES_INSUNITS.get(doc.get("insunits", 0))
    if u:
        return u
    x0, y0, x1, y1 = extension(prims)
    ancho = max(x1 - x0, y1 - y0)
    if ancho > 2000:
        return 0.001
    if ancho > 200:
        return 0.01
    return 1.0


def abrir(ruta):
    with open(ruta, "rb") as f:
        crudo = f.read()
    for cod in ("utf-8", "cp1252", "latin-1"):
        try:
            texto = crudo.decode(cod)
            break
        except UnicodeDecodeError:
            continue
    doc = leer(texto)
    prims = aplanar(doc)
    return doc, prims


# ------------------------------------------------- líneas → red de tramos --
def segmentos(prims, capas, a_mundo):
    """Lista de segmentos ((x1,y1),(x2,y2)) en metros de las capas elegidas."""
    segs = []
    for c in capas:
        dc = prims.get(c, {})
        for k, p in enumerate(dc.get("p", [])):
            if k < len(dc.get("b", [])) and dc["b"][k]:
                continue                                  # geometría de bloques: símbolos, no tuberías
            pts = [a_mundo(p[k], p[k + 1]) for k in range(0, len(p) - 1, 2)]
            for a, b in zip(pts, pts[1:]):
                if math.hypot(a[0] - b[0], a[1] - b[1]) > 1e-4:
                    segs.append((a, b))
    return segs


def red_desde_segmentos(segs, tol=0.02):
    """Une extremos cercanos y divide segmentos en uniones en T. Devuelve (puntos, aristas)."""
    from modelo import dist_punto_segmento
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
                           (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)))
    puntos, aristas = [], []
    rejilla = {}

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

    vistos = set()
    for a, b in piezas:
        i, j = idx(a), idx(b)
        if i != j and (min(i, j), max(i, j)) not in vistos:
            vistos.add((min(i, j), max(i, j)))
            aristas.append((i, j))
    return puntos, aristas
