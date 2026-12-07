# -*- coding: utf-8 -*-
"""Planos de fondo por nivel: imagen (PNG/JPG), PDF (se rasteriza una página) o DXF (vectorial con capas).

Transformación de origen a mundo (m):
  imagen / PDF:  X = ox + s·u      Y = oy + s·v       (u, v en píxeles)
  DXF:           X = ox + s·x      Y = oy − s·y       (x, y en unidades del dibujo)
"""
import base64
import io
import math

from PIL import Image, ImageDraw, ImageFont

import dxf as D

MAX_LADO = 7000


def _a_base64(img):
    buf = io.BytesIO()
    if img.mode not in ("RGB", "L"):
        img = img.convert("RGB")
    img.save(buf, format="PNG", optimize=True)
    return base64.b64encode(buf.getvalue()).decode("ascii")


def desde_imagen(ruta):
    img = Image.open(ruta)
    img.load()
    if max(img.size) > MAX_LADO:
        f = MAX_LADO / max(img.size)
        img = img.resize((int(img.width * f), int(img.height * f)), Image.LANCZOS)
    img = img.convert("L")
    return {"tipo": "imagen", "png": _a_base64(img), "s": 0.01, "ox": 0.0, "oy": 0.0,
            "opacidad": 0.55, "archivo": ruta.replace("\\", "/").split("/")[-1]}


def paginas_pdf(ruta):
    try:
        import pymupdf as fitz
    except ImportError:
        import fitz
    with fitz.open(ruta) as doc:
        return doc.page_count


def desde_pdf(ruta, pagina=0, escala_plano=100.0):
    try:
        import pymupdf as fitz
    except ImportError:
        import fitz
    with fitz.open(ruta) as doc:
        pg = doc.load_page(pagina)
        r = pg.rect
        zoom = min(4.0, 5000.0 / max(r.width, r.height))
        pix = pg.get_pixmap(matrix=fitz.Matrix(zoom, zoom), colorspace=fitz.csGRAY, alpha=False)
        img = Image.open(io.BytesIO(pix.tobytes("png"))).convert("L")
    # 1 punto PDF = 1/72 in de papel; con escala 1:escala_plano
    s = 0.0254 / 72.0 / zoom * escala_plano
    return {"tipo": "imagen", "png": _a_base64(img), "s": s, "ox": 0.0, "oy": 0.0, "opacidad": 0.55,
            "archivo": f"{ruta.replace(chr(92), '/').split('/')[-1]} (pág. {pagina + 1})"}


def desde_dxf(ruta):
    doc, prims = D.abrir(ruta)
    u = D.unidades_sugeridas(doc, prims)
    x0, y0, x1, y1 = D.extension(prims)
    # redondear coordenadas para un archivo de proyecto más ligero
    for c in prims.values():
        c["p"] = [[round(v, 4) for v in p] for p in c["p"]]
    return {"tipo": "dxf", "prims": prims, "s": u, "ox": -x0 * u, "oy": y1 * u, "opacidad": 1.0,
            "capas": {c: True for c in sorted(prims)}, "archivo": ruta.replace("\\", "/").split("/")[-1]}


def cambiar_unidades(f, u):
    """Cambia los metros por unidad de un fondo DXF dejando fija la esquina superior izquierda del dibujo."""
    if f["tipo"] != "dxf" or u <= 0:
        return
    x0, y0, x1, y1 = D.extension(f["prims"])
    wx, wy = f["ox"] + f["s"] * x0, f["oy"] - f["s"] * y1
    f["s"] = u
    f["ox"], f["oy"] = wx - u * x0, wy + u * y1


def a_mundo(f):
    s, ox, oy = f["s"], f["ox"], f["oy"]
    if f["tipo"] == "dxf":
        return lambda x, y: (ox + s * x, oy - s * y)
    return lambda u, v: (ox + s * u, oy + s * v)


def de_mundo(f):
    s, ox, oy = f["s"], f["ox"], f["oy"]
    if f["tipo"] == "dxf":
        return lambda X, Y: ((X - ox) / s, (oy - Y) / s)
    return lambda X, Y: ((X - ox) / s, (Y - oy) / s)


def calibrar(f, p1, p2, distancia_real):
    """Ajusta la escala para que p1–p2 (mundo, m) midan distancia_real, dejando p1 fijo."""
    d = math.hypot(p2[0] - p1[0], p2[1] - p1[1])
    if d < 1e-9 or distancia_real <= 0:
        return False
    src = de_mundo(f)(*p1)
    f["s"] *= distancia_real / d
    if f["tipo"] == "dxf":
        f["ox"] = p1[0] - f["s"] * src[0]
        f["oy"] = p1[1] + f["s"] * src[1]
    else:
        f["ox"] = p1[0] - f["s"] * src[0]
        f["oy"] = p1[1] - f["s"] * src[1]
    return True


def extension_mundo(f, cache):
    if f["tipo"] == "dxf":
        x0, y0, x1, y1 = D.extension(f["prims"])
        a = a_mundo(f)
        X0, Y0 = a(x0, y1)
        X1, Y1 = a(x1, y0)
        return X0, Y0, X1, Y1
    img = imagen(f, cache)
    a = a_mundo(f)
    X0, Y0 = a(0, 0)
    X1, Y1 = a(img.width, img.height)
    return X0, Y0, X1, Y1


# ------------------------------------------------------------------ dibujo --
def imagen(f, cache):
    clave = ("img", id(f), f["png"][:64], f.get("opacidad"))
    if cache.get("clave_img") != clave:
        img = Image.open(io.BytesIO(base64.b64decode(f["png"]))).convert("L")
        a = float(f.get("opacidad", 0.55))
        img = img.point(lambda v: int(255 - (255 - v) * a))
        cache["clave_img"] = clave
        cache["img"] = img
    return cache["img"]


def _cajas(f, cache):
    clave = ("caj", id(f), len(f["prims"]))
    if cache.get("clave_caj") != clave:
        cajas = {}
        for capa, c in f["prims"].items():
            lst = []
            for p in c["p"]:
                xs, ys = p[0::2], p[1::2]
                lst.append((min(xs), min(ys), max(xs), max(ys), p))
            cajas[capa] = lst
        cache["clave_caj"] = clave
        cache["cajas"] = cajas
    return cache["cajas"]


_FUENTES = {}


def _fuente(px):
    px = max(6, min(int(px), 120))
    if px not in _FUENTES:
        try:
            _FUENTES[px] = ImageFont.truetype("arial.ttf", px)
        except Exception:
            try:
                _FUENTES[px] = ImageFont.truetype("DejaVuSans.ttf", px)
            except Exception:
                _FUENTES[px] = ImageFont.load_default()
    return _FUENTES[px]


def dibujar(f, cache, z, panx, pany, W, H, lienzo=None, color_linea=(70, 76, 86), fondo=(255, 255, 255)):
    """Devuelve una imagen RGB W×H con el plano visto con zoom z (px/m) y desplazamiento (panx, pany)."""
    out = lienzo or Image.new("RGB", (W, H), fondo)
    if not f:
        return out
    if f["tipo"] == "imagen":
        img = imagen(f, cache)
        s, ox, oy = f["s"], f["ox"], f["oy"]
        # ventana visible en píxeles de origen
        u0 = ((0 - panx) / z - ox) / s
        v0 = ((0 - pany) / z - oy) / s
        u1 = ((W - panx) / z - ox) / s
        v1 = ((H - pany) / z - oy) / s
        cu0, cv0 = max(0, int(math.floor(u0))), max(0, int(math.floor(v0)))
        cu1, cv1 = min(img.width, int(math.ceil(u1))), min(img.height, int(math.ceil(v1)))
        if cu1 <= cu0 or cv1 <= cv0:
            return out
        rec = img.crop((cu0, cv0, cu1, cv1))
        sx0 = (ox + s * cu0) * z + panx
        sy0 = (oy + s * cv0) * z + pany
        sw = max(1, int(round((cu1 - cu0) * s * z)))
        sh = max(1, int(round((cv1 - cv0) * s * z)))
        if sw * sh > 6e7:
            return out
        rec = rec.resize((sw, sh), Image.BILINEAR if sw < rec.width else Image.NEAREST)
        out.paste(rec.convert("RGB"), (int(round(sx0)), int(round(sy0))))
        return out

    # DXF
    dr = ImageDraw.Draw(out)
    s, ox, oy = f["s"], f["ox"], f["oy"]
    k = s * z
    tx, ty = ox * z + panx, oy * z + pany
    # ventana visible en unidades del dibujo
    xa, xb = (0 - tx) / k, (W - tx) / k
    yb, ya = (ty - 0) / k, (ty - H) / k
    capas = f.get("capas", {})
    for capa, lst in _cajas(f, cache).items():
        if not capas.get(capa, True):
            continue
        for bx0, by0, bx1, by1, p in lst:
            if bx1 < xa or bx0 > xb or by1 < ya or by0 > yb:
                continue
            if (bx1 - bx0) * k < 0.6 and (by1 - by0) * k < 0.6:
                continue
            pts = [(tx + k * p[i], ty - k * p[i + 1]) for i in range(0, len(p) - 1, 2)]
            dr.line(pts, fill=color_linea, width=1)
        for (x, y, h, rot, txt) in f["prims"].get(capa, {}).get("t", []):
            hp = h * k
            if hp < 7:
                continue
            X, Y = tx + k * x, ty - k * y
            if -200 < X < W + 50 and -50 < Y < H + 50:
                dr.text((X, Y - hp), txt, fill=(110, 116, 126), font=_fuente(hp))
    return out


def vertice_cercano(f, X, Y, tol, cache):
    """Vértice del DXF de fondo (capas visibles) más cercano a (X, Y) en metros, a menos de tol; o None.
    cache: diccionario del programa donde se guarda un índice por celdas para buscar rápido."""
    if not f or f["tipo"] != "dxf":
        return None
    clave = (id(f), tuple(sorted(c for c, v in f["capas"].items() if v)))
    idx = cache.get(clave)
    if idx is None:
        x0, y0, x1, y1 = D.extension(f["prims"])
        celda = max(x1 - x0, y1 - y0, 1e-9) / 400.0
        idx = {"celda": celda, "g": {}}
        for capa, c in f["prims"].items():
            if not f["capas"].get(capa, True):
                continue
            for pl in c["p"]:
                for i in range(0, len(pl) - 1, 2):
                    k = (int(pl[i] // celda), int(pl[i + 1] // celda))
                    idx["g"].setdefault(k, []).append((pl[i], pl[i + 1]))
        cache.clear()
        cache[clave] = idx
    x, y = de_mundo(f)(X, Y)
    r = tol / f["s"]
    celda = idx["celda"]
    n = int(r // celda) + 1
    cx, cy = int(x // celda), int(y // celda)
    mejor, dmin = None, r
    for i in range(cx - n, cx + n + 1):
        for j in range(cy - n, cy + n + 1):
            for (px, py) in idx["g"].get((i, j), ()):
                d = math.hypot(px - x, py - y)
                if d < dmin:
                    mejor, dmin = (px, py), d
    return a_mundo(f)(*mejor) if mejor else None
