# -*- coding: utf-8 -*-
"""Modelo del proyecto: niveles con fondo, muebles, nodos y tramos por sistema.

Coordenadas en metros. x a la derecha, y hacia abajo (como la pantalla). Cada nodo pertenece a un
sistema y a un nivel; su cota es elevación del nivel + h. Un tramo une dos nodos del mismo sistema;
si están en niveles distintos es una subida o bajada.
"""
import copy
import json
import math

import catalogos as K

VERSION_ARCHIVO = 1


def proyecto_nuevo():
    return {
        "version": VERSION_ARCHIVO,
        "nombre": "Proyecto",
        "seq": 0,
        "niveles": [{"id": "L1", "nombre": "Planta baja", "elev": 0.0, "altura": 2.80, "fondo": None}],
        "muebles": [],
        "nodos": [],
        "tramos": [],
        "parametros": dict(K.PARAMETROS),
        "material": dict(K.MATERIAL_DEFECTO),
        "fb": {}, "fa": {},
        "ver_conexiones": 2,
    }


class Proyecto:
    def __init__(self, datos=None):
        self.d = datos or proyecto_nuevo()
        p = dict(K.PARAMETROS)
        p.update(self.d.get("parametros", {}))
        self.d["parametros"] = p
        m = dict(K.MATERIAL_DEFECTO)
        m.update(self.d.get("material", {}))
        self.d["material"] = m
        self.d.setdefault("fb", {}); self.d.setdefault("fa", {}); self.d.pop("pole_F", None)
        self.reindexar()
        if self.d.get("ver_conexiones", 1) < 2:
            # v1.7: agua fría y caliente se conectan en puntos separados del mueble
            for mu in self.d["muebles"]:
                self.auto_salidas(mu)
                self.recolocar_conexiones(mu)
            self.d["ver_conexiones"] = 2

    # ------------------------------------------------------------- índices --
    def reindexar(self):
        self.niv = {n["id"]: n for n in self.d["niveles"]}
        self.mue = {m["id"]: m for m in self.d["muebles"]}
        self.nod = {n["id"]: n for n in self.d["nodos"]}
        self.tra = {t["id"]: t for t in self.d["tramos"]}

    @property
    def P(self):
        return self.d["parametros"]

    def nuevo_id(self, pref):
        existentes = set(self.niv) | set(self.mue) | set(self.nod) | set(self.tra)
        while True:
            self.d["seq"] += 1
            nid = f"{pref}{self.d['seq']}"
            if nid not in existentes:
                return nid

    # ------------------------------------------------------------- niveles --
    def nivel_por_indice(self, i):
        return self.d["niveles"][i]

    def niveles_ordenados(self):
        return sorted(self.d["niveles"], key=lambda n: n["elev"])

    def agregar_nivel(self, nombre, elev, altura=2.8):
        n = {"id": self.nuevo_id("L"), "nombre": nombre, "elev": float(elev), "altura": float(altura), "fondo": None}
        self.d["niveles"].append(n)
        self.niv[n["id"]] = n
        return n

    def borrar_nivel(self, nid):
        if len(self.d["niveles"]) <= 1:
            return False
        for n in [n for n in self.d["nodos"] if n["nivel"] == nid]:
            self.borrar_nodo(n["id"])
        self.d["muebles"] = [m for m in self.d["muebles"] if m["nivel"] != nid]
        self.d["niveles"] = [n for n in self.d["niveles"] if n["id"] != nid]
        self.reindexar()
        return True

    # ------------------------------------------------------------- geometría --
    def cota(self, nodo):
        return self.niv[nodo["nivel"]]["elev"] + nodo.get("h", 0.0)

    def longitud(self, t):
        a, b = self.nod[t["a"]], self.nod[t["b"]]
        dz = self.cota(a) - self.cota(b)
        return math.sqrt((a["x"] - b["x"]) ** 2 + (a["y"] - b["y"]) ** 2 + dz * dz)

    def longitud_planta(self, t):
        a, b = self.nod[t["a"]], self.nod[t["b"]]
        return math.hypot(a["x"] - b["x"], a["y"] - b["y"])

    def es_vertical(self, t):
        a, b = self.nod[t["a"]], self.nod[t["b"]]
        return a["nivel"] != b["nivel"] or self.longitud_planta(t) < 0.05

    # ------------------------------------------------------------- muebles --
    def agregar_mueble(self, nivel, x, y, tipo):
        m = {"id": self.nuevo_id("M"), "nivel": nivel, "x": x, "y": y, "tipo": tipo, "props": {}}
        self.d["muebles"].append(m)
        self.mue[m["id"]] = m
        return m

    def dato_mueble(self, m, clave, defecto=None):
        """Valor del mueble: primero lo capturado en el elemento, luego la normativa elegida, luego el catálogo."""
        if clave in m.get("props", {}):
            return m["props"][clave]
        return self.valor_catalogo(m["tipo"], clave, defecto)

    def valor_catalogo(self, tipo, clave, defecto=None):
        ov = K.NORMA_MUEBLES.get(K.norma(self.P), {}).get(tipo, {})
        if clave in ov:
            return ov[clave]
        return K.MUEBLES[tipo].get(clave, defecto)

    def borrar_mueble(self, mid):
        for n in [n for n in self.d["nodos"] if n.get("mueble") == mid]:
            self.borrar_nodo(n["id"])
        self.d["muebles"] = [m for m in self.d["muebles"] if m["id"] != mid]
        self.reindexar()

    # --------------------------------------------------------------- nodos --
    def h_defecto(self, sis):
        return float(self.P.get(f"h_{sis}", 0.3))

    def agregar_nodo(self, sis, nivel, x, y, tipo="paso", h=None, **extra):
        n = {"id": self.nuevo_id("N"), "sis": sis, "nivel": nivel, "x": x, "y": y, "tipo": tipo,
             "h": self.h_defecto(sis) if h is None else h}
        n.update(extra)
        self.d["nodos"].append(n)
        self.nod[n["id"]] = n
        return n

    # ------------------------------------------- conexiones de agua en muebles --
    SEP_CONEXION = 0.10          # m del centro del mueble a cada conexión (fría y caliente)
    SALIDAS = ["Caliente a la izquierda", "Caliente a la derecha", "Caliente arriba", "Caliente abajo"]

    def pos_conexion(self, m, sis):
        """Punto donde se conecta el sistema al mueble. Con agua fría y caliente cada una tiene su punto
        (por omisión la caliente a la izquierda y la fría a la derecha, como se instalan las llaves)."""
        if sis not in ("af", "ac") or not {"af", "ac"} <= set(K.MUEBLES[m["tipo"]]["sis"]):
            return m["x"], m["y"]
        dx, dy = [(-1, 0), (1, 0), (0, -1), (0, 1)][int(m.get("salidas", 0)) % 4]
        k = self.SEP_CONEXION * (1 if sis == "ac" else -1)
        return m["x"] + dx * k, m["y"] + dy * k

    def auto_salidas(self, m):
        """Elige de qué lado va cada conexión según por dónde llegan las tuberías, para que no se encimen:
        si llegan de lado se acomodan una arriba de otra; si llegan de arriba o abajo, una junto a otra."""
        if m.get("salidas_fijas") or not {"af", "ac"} <= set(K.MUEBLES[m["tipo"]]["sis"]):
            return
        llega = {}
        for n in self.d["nodos"]:
            if n.get("mueble") == m["id"] and n["sis"] in ("af", "ac"):
                for t in self.tramos_de(n["id"]):
                    v = self.nod[t["b"] if t["a"] == n["id"] else t["a"]]
                    if v["nivel"] == n["nivel"] and (v["x"], v["y"]) != (m["x"], m["y"]):
                        llega[n["sis"]] = (v["x"] - m["x"], v["y"] - m["y"])
                        break
        if not llega:
            return
        horiz = {s: abs(d[0]) > abs(d[1]) for s, d in llega.items()}
        f, c = llega.get("af"), llega.get("ac")
        if f and c and horiz["af"] and horiz["ac"]:
            m["salidas"] = 2 if c[1] <= f[1] else 3          # caliente arriba / abajo
        elif f and c and not horiz["af"] and not horiz["ac"]:
            m["salidas"] = 0 if c[0] <= f[0] else 1          # caliente izquierda / derecha
        elif f and horiz["af"]:
            m["salidas"] = 0 if f[0] > 0 else 1              # la fría del lado por donde llega
        elif c and horiz["ac"]:
            m["salidas"] = 1 if c[0] > 0 else 0
        else:
            m["salidas"] = 0

    def recolocar_conexiones(self, m):
        """Lleva los nodos de agua del mueble a su punto de conexión y endereza los tramos que llegan."""
        for n in self.d["nodos"]:
            if n.get("mueble") == m["id"] and n["sis"] in ("af", "ac"):
                n["x"], n["y"] = self.pos_conexion(m, n["sis"])
                self.enderezar_desde(n)

    def enderezar_desde(self, n, max_desv=0.30):
        """Si un tramo que sale de n quedó casi horizontal o casi vertical, corre el otro extremo (y los que
        dependan de él) para dejarlo a escuadra, siempre que se puedan mover sin torcer otros tramos."""
        for t in self.tramos_de(n["id"]):
            v = self.nod[t["b"] if t["a"] == n["id"] else t["a"]]
            if v["nivel"] != n["nivel"]:
                continue
            dx, dy = v["x"] - n["x"], v["y"] - n["y"]
            casi = self.SEP_CONEXION * 1.1
            if abs(dx) < abs(dy) and 1e-6 < abs(dx) <= max_desv and (abs(dx) <= casi or abs(dx) < 0.25 * abs(dy)):
                self.mover_en_cadena(v, (-dx, 0.0), {n["id"]})
            elif abs(dy) <= abs(dx) and 1e-6 < abs(dy) <= max_desv and (abs(dy) <= casi or abs(dy) < 0.25 * abs(dx)):
                self.mover_en_cadena(v, (0.0, -dy), {n["id"]})

    def mover_en_cadena(self, v, d, fijos):
        """Mueve v por d; los tramos de v paralelos a d solo cambian de largo, los demás arrastran a su otro
        extremo. Si algún nodo que habría que mover no se puede (mueble, fuente, columna) no se mueve nada."""
        L = math.hypot(*d)
        if L < 1e-9:
            return False
        mover, pila = [], [v["id"]]
        vistos = set(fijos)
        while pila:
            nid = pila.pop()
            if nid in vistos:
                continue
            vistos.add(nid)
            q = self.nod[nid]
            if q["tipo"] not in ("paso", "accesorio") or q.get("columna") or len(mover) >= 8:
                return False
            mover.append(q)
            for t in self.tramos_de(nid):
                w = self.nod[t["b"] if t["a"] == nid else t["a"]]
                if w["id"] in vistos:
                    continue
                if w["nivel"] != q["nivel"]:
                    return False
                ex, ey = w["x"] - q["x"], w["y"] - q["y"]
                le = math.hypot(ex, ey)
                if le < 1e-9 or abs(ex * d[1] - ey * d[0]) / (le * L) < 0.05:
                    continue                       # paralelo: el tramo solo se alarga o acorta
                pila.append(w["id"])
        for q in mover:
            q["x"] += d[0]
            q["y"] += d[1]
        return True

    def nodo_de_mueble(self, mueble, sis):
        for n in self.d["nodos"]:
            if n.get("mueble") == mueble["id"] and n["sis"] == sis:
                return n
        if sis in ("af", "ac", "pci"):
            h = self.dato_mueble(mueble, "h", 0.5)
        elif sis == "gas":
            h = 0.6
        else:
            h = self.h_defecto(sis)
        x, y = self.pos_conexion(mueble, sis)
        return self.agregar_nodo(sis, mueble["nivel"], x, y, "mueble", h=h, mueble=mueble["id"])

    def grado(self, nid):
        return sum(1 for t in self.d["tramos"] if t["a"] == nid or t["b"] == nid)

    def tramos_de(self, nid):
        return [t for t in self.d["tramos"] if t["a"] == nid or t["b"] == nid]

    def borrar_nodo(self, nid):
        self.d["tramos"] = [t for t in self.d["tramos"] if t["a"] != nid and t["b"] != nid]
        self.d["nodos"] = [n for n in self.d["nodos"] if n["id"] != nid]
        self.reindexar()

    def limpiar_huerfanos(self):
        usados = {t["a"] for t in self.d["tramos"]} | {t["b"] for t in self.d["tramos"]}
        self.d["nodos"] = [n for n in self.d["nodos"] if n["id"] in usados or n["tipo"] != "paso"]
        self.reindexar()

    # -------------------------------------------------------------- tramos --
    def agregar_tramo(self, sis, a, b, mat=None, **extra):
        if a == b:
            return None
        for t in self.d["tramos"]:
            if {t["a"], t["b"]} == {a, b}:
                return t
        t = {"id": self.nuevo_id("T"), "sis": sis, "a": a, "b": b,
             "mat": mat or self.d["material"].get(sis, K.MATERIAL_DEFECTO[sis]), "diam": None}
        t.update(extra)
        self.d["tramos"].append(t)
        self.tra[t["id"]] = t
        return t

    # ------------------------------------------------- subidas y bajadas --
    PREFIJO_COLUMNA = {"af": "SAF", "ac": "SAC", "san": "BAN", "pluv": "BAP", "gas": "SG", "pci": "SCI"}

    def nombre_columna_nuevo(self, sis):
        pre = self.PREFIJO_COLUMNA.get(sis, "COL")
        usados = {n.get("columna") for n in self.d["nodos"]}
        k = 1
        while f"{pre}-{k}" in usados:
            k += 1
        return f"{pre}-{k}"

    def columnas(self):
        """{(sis, nombre): [nodos ordenados por elevación del nivel]}"""
        g = {}
        for n in self.d["nodos"]:
            if n.get("columna"):
                g.setdefault((n["sis"], n["columna"]), []).append(n)
        for k in g:
            g[k].sort(key=lambda n: self.niv[n["nivel"]]["elev"] if n["nivel"] in self.niv else 0)
        return g

    def conectar_columnas(self):
        """Une con tramos verticales los nodos de la misma columna en niveles consecutivos. Devuelve cuántos creó."""
        nuevos = 0
        for (sis, _), nodos in self.columnas().items():
            for a, b in zip(nodos, nodos[1:]):
                if a["nivel"] == b["nivel"]:
                    continue
                if not any({t["a"], t["b"]} == {a["id"], b["id"]} for t in self.d["tramos"]):
                    self.agregar_tramo(sis, a["id"], b["id"])
                    nuevos += 1
        return nuevos

    def nombrar_columnas_por_posicion(self, tol=0.30):
        """Da nombre a las marcas de subida/bajada sin nombre: las que coinciden en planta (misma X, Y) en otros
        niveles comparten nombre. Devuelve cuántas nombró."""
        marcas = [n for n in self.d["nodos"] if n.get("es_columna") or n.get("columna")]
        k = 0
        for n in marcas:
            if n.get("columna"):
                continue
            par = next((q for q in marcas if q is not n and q["sis"] == n["sis"] and q["nivel"] != n["nivel"]
                        and q.get("columna") and math.hypot(q["x"] - n["x"], q["y"] - n["y"]) < tol), None)
            n["columna"] = par["columna"] if par else self.nombre_columna_nuevo(n["sis"])
            k += 1
        return k

    def dividir_tramo(self, tid, x, y):
        t = self.tra[tid]
        a, b = self.nod[t["a"]], self.nod[t["b"]]
        h = a["h"] if a["nivel"] == b["nivel"] and abs(a["h"] - b["h"]) < 1e-6 else self.h_defecto(t["sis"])
        if a["tipo"] == "paso":
            h = a["h"]
        n = self.agregar_nodo(t["sis"], a["nivel"], x, y, "paso", h=h)
        nuevo = dict(t)
        nuevo["id"] = self.nuevo_id("T")
        nuevo["a"] = n["id"]
        t["b"] = n["id"]
        self.d["tramos"].append(nuevo)
        self.tra[nuevo["id"]] = nuevo
        return n

    def quitar_accesorio(self, nid):
        """Borra un accesorio sin cortar la tubería: si une dos tramos alineados del mismo nivel los vuelve a
        juntar; si no, el nodo queda como nodo de paso. Un accesorio suelto (sin tramos) se elimina."""
        n = self.nod[nid]
        ts = self.tramos_de(nid)
        if not ts:
            self.borrar_nodo(nid)
            return
        n["tipo"] = "paso"
        n.pop("acc", None)
        n.pop("K", None)
        if len(ts) == 2 and ts[0]["sis"] == ts[1]["sis"] and not n.get("columna"):
            t1, t2 = ts
            o1 = self.nod[t1["b"] if t1["a"] == nid else t1["a"]]
            o2 = self.nod[t2["b"] if t2["a"] == nid else t2["a"]]
            if o1["nivel"] == n["nivel"] == o2["nivel"] and o1["id"] != o2["id"]:
                ax, ay = n["x"] - o1["x"], n["y"] - o1["y"]
                bx, by = o2["x"] - n["x"], o2["y"] - n["y"]
                la, lb = math.hypot(ax, ay), math.hypot(bx, by)
                if la > 1e-9 and lb > 1e-9 and abs(ax * by - ay * bx) / (la * lb) < 0.02 \
                        and bool(t1.get("retorno")) == bool(t2.get("retorno")):
                    if t1["a"] == nid:
                        t1["a"] = o2["id"]
                    else:
                        t1["b"] = o2["id"]
                    self.d["tramos"] = [t for t in self.d["tramos"] if t["id"] != t2["id"]]
                    self.d["nodos"] = [q for q in self.d["nodos"] if q["id"] != nid]
                    self.reindexar()

    def extremos_libres(self, sis=None):
        """Nodos de paso con un solo tramo (la tubería termina ahí sin llegar a nada)."""
        return [n for n in self.d["nodos"] if n["tipo"] in ("paso", "accesorio") and (sis is None or n["sis"] == sis)
                and self.grado(n["id"]) == 1]

    def unir_extremos(self, tol=0.40, sistemas=None):
        """Une a la red los extremos libres que quedaron cerca de otro nodo o tramo del mismo sistema y nivel.
        Muy cerca (≤ 15 cm) el extremo se mueve al punto; más lejos (subidas y bajadas) se agrega un tramo corto.
        Devuelve la lista de textos de lo que hizo."""
        hechos = []
        for n in list(self.extremos_libres()):
            if n["id"] not in self.nod or self.grado(n["id"]) != 1 or (sistemas and n["sis"] not in sistemas):
                continue
            propio = self.tramos_de(n["id"])[0]
            vecino = propio["b"] if propio["a"] == n["id"] else propio["a"]
            mejor = None
            for q in self.d["nodos"]:
                if q["sis"] != n["sis"] or q["nivel"] != n["nivel"] or q["id"] in (n["id"], vecino):
                    continue
                if q["tipo"] == "mueble":
                    continue
                d = math.hypot(q["x"] - n["x"], q["y"] - n["y"])
                if d <= tol and (mejor is None or d < mejor[0]):
                    mejor = (d, "nodo", q, None)
            for t in self.d["tramos"]:
                if t["sis"] != n["sis"] or n["id"] in (t["a"], t["b"]) or bool(t.get("retorno")) != bool(propio.get("retorno")):
                    continue
                a, b = self.nod[t["a"]], self.nod[t["b"]]
                if a["nivel"] != n["nivel"] or b["nivel"] != n["nivel"]:
                    continue
                dx, dy = b["x"] - a["x"], b["y"] - a["y"]
                L2 = dx * dx + dy * dy
                if L2 < 1e-12:
                    continue
                u = ((n["x"] - a["x"]) * dx + (n["y"] - a["y"]) * dy) / L2
                if u <= 0.0 or u >= 1.0:
                    continue
                px, py = a["x"] + u * dx, a["y"] + u * dy
                d = math.hypot(px - n["x"], py - n["y"])
                if d <= tol and (mejor is None or d < mejor[0] - 1e-6):
                    mejor = (d, "tramo", t, (px, py))
            if not mejor:
                continue
            d, clase, obj, pt = mejor
            destino = obj if clase == "nodo" else self.dividir_tramo(obj["id"], *pt)
            texto = f"{n['id']} ({K.SISTEMAS[n['sis']]['corto']}, {self.niv[n['nivel']]['nombre']})"
            if d <= 0.15 and not n.get("columna"):
                if propio["a"] == n["id"]:
                    propio["a"] = destino["id"]
                else:
                    propio["b"] = destino["id"]
                self.d["nodos"] = [q for q in self.d["nodos"] if q["id"] != n["id"]]
                self.reindexar()
                hechos.append(f"{texto} se unió a {destino['id']} (estaba a {d * 100:.0f} cm)")
            else:
                t = self.agregar_tramo(n["sis"], n["id"], destino["id"])
                if propio.get("retorno"):
                    t["retorno"] = True
                hechos.append(f"{texto} se unió a {destino['id']} con un tramo de {d * 100:.0f} cm")
        return hechos

    def columnas_sin_pareja(self):
        """Nombres de columna que aparecen en un solo nivel (subida o bajada que no llega a otro nivel)."""
        por = {}
        for n in self.d["nodos"]:
            if n.get("columna"):
                por.setdefault((n["sis"], n["columna"]), set()).add(n["nivel"])
        sueltas = []
        for (sis, c), nivs in por.items():
            verticales = any(self.es_vertical(t) for n in self.d["nodos"] if n.get("columna") == c and n["sis"] == sis
                             for t in self.tramos_de(n["id"]))
            if len(nivs) == 1 and not verticales:
                sueltas.append(f"{c} ({K.SISTEMAS[sis]['corto']}, {self.niv[next(iter(nivs))]['nombre']})")
        return sueltas

    def borrar_tramo(self, tid):
        self.d["tramos"] = [t for t in self.d["tramos"] if t["id"] != tid]
        self.reindexar()
        self.limpiar_huerfanos()

    # ---------------------------------------------------------- persistencia --
    def estado(self):
        """Copia ligera para deshacer (sin imágenes de fondo)."""
        st = copy.deepcopy({k: self.d[k] for k in ("seq", "muebles", "nodos", "tramos")})
        st["_pb"] = copy.deepcopy(self.d.get("punto_base"))
        st["_fondos"] = {n["id"]: (n["fondo"]["s"], n["fondo"]["ox"], n["fondo"]["oy"])
                         for n in self.d["niveles"] if n.get("fondo")}
        return st

    def restaurar(self, st):
        for k, v in st.items():
            if k.startswith("_"):
                continue
            self.d[k] = copy.deepcopy(v)
        if "_pb" in st:
            if st["_pb"]:
                self.d["punto_base"] = copy.deepcopy(st["_pb"])
            else:
                self.d.pop("punto_base", None)
        for n in self.d["niveles"]:
            f = n.get("fondo")
            if f and n["id"] in st.get("_fondos", {}):
                f["s"], f["ox"], f["oy"] = st["_fondos"][n["id"]]
        self.reindexar()

    def guardar(self, ruta):
        with open(ruta, "w", encoding="utf-8") as f:
            json.dump(self.d, f, ensure_ascii=False)

    @classmethod
    def abrir(cls, ruta):
        with open(ruta, "r", encoding="utf-8") as f:
            return cls(json.load(f))


def dist_punto_segmento(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    if L2 < 1e-12:
        return math.hypot(px - ax, py - ay), 0.0
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / L2))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy)), t
