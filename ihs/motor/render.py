# -*- coding: utf-8 -*-
"""Dibujo de un nivel en imagen (PIL) para la memoria: plano de fondo, tramos, muebles y diámetros."""
from PIL import Image, ImageDraw, ImageFont

import catalogos as K
import fondo as F


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def aclarar(rgb, f):
    return tuple(int(c + (255 - c) * f) for c in rgb)


def _fuente(px, negrita=False):
    nombres = ["arialbd.ttf", "DejaVuSans-Bold.ttf"] if negrita else ["arial.ttf", "DejaVuSans.ttf"]
    for n in nombres:
        try:
            return ImageFont.truetype(n, px)
        except Exception:
            continue
    return ImageFont.load_default()


def extension_nivel(pr, nivel_id, cache):
    xs, ys = [], []
    for n in pr.d["nodos"]:
        if n["nivel"] == nivel_id:
            xs.append(n["x"])
            ys.append(n["y"])
    for m in pr.d["muebles"]:
        if m["nivel"] == nivel_id:
            xs.append(m["x"])
            ys.append(m["y"])
    f = pr.niv[nivel_id].get("fondo")
    if f:
        try:
            x0, y0, x1, y1 = F.extension_mundo(f, cache)
            xs += [x0, x1]
            ys += [y0, y1]
        except Exception:
            pass
    if not xs:
        return 0, 0, 10, 10
    return min(xs), min(ys), max(xs), max(ys)


def imagen_nivel(pr, nivel_id, sistemas, resultados=None, W=1800, H=1300, cache=None):
    cache = cache if cache is not None else {}
    x0, y0, x1, y1 = extension_nivel(pr, nivel_id, cache)
    m = 60
    z = min((W - 2 * m) / max(x1 - x0, 0.5), (H - 2 * m) / max(y1 - y0, 0.5))
    panx = m - x0 * z + ((W - 2 * m) - (x1 - x0) * z) / 2
    pany = m - y0 * z + ((H - 2 * m) - (y1 - y0) * z) / 2
    img = Image.new("RGB", (W, H), (255, 255, 255))
    f = pr.niv[nivel_id].get("fondo")
    if f:
        F.dibujar(f, cache, z, panx, pany, W, H, lienzo=img, color_linea=(150, 155, 162))
    dr = ImageDraw.Draw(img)
    S = lambda x, y: (x * z + panx, y * z + pany)
    fnt = _fuente(18)
    fnt_b = _fuente(16, True)
    resultados = resultados or {}
    for t in pr.d["tramos"]:
        if t["sis"] not in sistemas:
            continue
        a, b = pr.nod[t["a"]], pr.nod[t["b"]]
        col = hex_rgb(K.SISTEMAS[t["sis"]]["color"])
        if a["nivel"] == nivel_id and b["nivel"] == nivel_id:
            pa, pb = S(a["x"], a["y"]), S(b["x"], b["y"])
            dr.line([pa, pb], fill=col, width=5)
            r = resultados.get(t["sis"], {}).get("tramos", {}).get(t["id"])
            if r and abs(pa[0] - pb[0]) + abs(pa[1] - pb[1]) > 70:
                txt = r["diam"]
                mx, my = (pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2
                bb = dr.textbbox((mx, my), txt, font=fnt_b, anchor="mm")
                dr.rectangle([bb[0] - 3, bb[1] - 2, bb[2] + 3, bb[3] + 2], fill=(255, 255, 255))
                dr.text((mx, my), txt, fill=col, font=fnt_b, anchor="mm")
        elif a["nivel"] == nivel_id or b["nivel"] == nivel_id:
            n = a if a["nivel"] == nivel_id else b
            otro = b if n is a else a
            p = S(n["x"], n["y"])
            sube = pr.niv[otro["nivel"]]["elev"] > pr.niv[n["nivel"]]["elev"]
            dr.ellipse([p[0] - 11, p[1] - 11, p[0] + 11, p[1] + 11], outline=col, width=4, fill=(255, 255, 255))
            dr.text((p[0] + 14, p[1] - 10), ("SUBE " if sube else "BAJA ") + K.SISTEMAS[t["sis"]]["corto"],
                    fill=col, font=fnt)
    for n in pr.d["nodos"]:
        if n["nivel"] != nivel_id or n["sis"] not in sistemas:
            continue
        col = hex_rgb(K.SISTEMAS[n["sis"]]["color"])
        p = S(n["x"], n["y"])
        if n["tipo"] == "fuente":
            dr.rectangle([p[0] - 12, p[1] - 12, p[0] + 12, p[1] + 12], fill=col)
        elif n["tipo"] == "regulador":
            dr.polygon([(p[0], p[1] - 13), (p[0] + 12, p[1] + 10), (p[0] - 12, p[1] + 10)], fill=col)
    for mu in pr.d["muebles"]:
        if mu["nivel"] != nivel_id:
            continue
        cat = K.MUEBLES[mu["tipo"]]
        if not any(s in sistemas for s in cat["sis"]):
            continue
        p = S(mu["x"], mu["y"])
        r = 16
        dr.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=(255, 255, 255), outline=(40, 45, 52), width=2)
        dr.text(p, cat["abr"], fill=(40, 45, 52), font=_fuente(14, True), anchor="mm")
    return img
