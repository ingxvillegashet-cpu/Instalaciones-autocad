# -*- coding: utf-8 -*-
"""Catálogos: sistemas, materiales (tuberías del mercado mexicano), muebles y aparatos, y tablas de diseño.

Todos los valores son editables desde «Parámetros» o desde las propiedades de cada elemento.
Verifíquelos contra la norma vigente y la ficha técnica del fabricante antes de firmar un proyecto.
"""

# --------------------------------------------------------------------- sistemas --
SISTEMAS = {
    "af":   {"nombre": "Agua fría",       "corto": "AF",  "color": "#1F6FD1", "pestana": "hid"},
    "ac":   {"nombre": "Agua caliente",   "corto": "AC",  "color": "#D1361F", "pestana": "hid"},
    "san":  {"nombre": "Sanitario",       "corto": "SAN", "color": "#7A5A2B", "pestana": "sp"},
    "pluv": {"nombre": "Pluvial",         "corto": "PLU", "color": "#11928A", "pestana": "sp"},
    "gas":  {"nombre": "Gas",             "corto": "GAS", "color": "#D99A00", "pestana": "gas"},
    "pci":  {"nombre": "Contra incendio", "corto": "PCI", "color": "#B0123B", "pestana": "pci"},
}

PESTANAS = [
    ("edif", "Conf. Edificio", []),
    ("hid", "Hidráulica", ["af", "ac"]),
    ("sp", "Sanitaria y Pluvial", ["san", "pluv"]),
    ("gas", "Gas", ["gas"]),
    ("pci", "Contra incendio", ["pci"]),
]

# -------------------------------------------------------------------- materiales --
# sizes: (etiqueta, diámetro interior mm, diámetro nominal mm para tablas de desagüe)
MATERIALES = {
    "cu_m": {
        "nombre": "Cobre tipo M", "uso": ["af", "ac", "pci"], "eps": 0.0015,
        "fuente": "ASTM B88 / NMX-W-018 (diámetro interior calculado con espesor nominal)",
        "diametros": [("3/8\"", 11.43), ("1/2\"", 14.45), ("3/4\"", 20.60), ("1\"", 26.80),
                      ("1 1/4\"", 32.79), ("1 1/2\"", 38.79), ("2\"", 51.03), ("2 1/2\"", 63.37),
                      ("3\"", 75.72), ("4\"", 99.95)]},
    "cu_l": {
        "nombre": "Cobre tipo L", "uso": ["af", "ac", "pci", "gas"], "eps": 0.0015,
        "fuente": "ASTM B88 / NMX-W-018",
        "diametros": [("3/8\"", 10.92), ("1/2\"", 13.84), ("3/4\"", 19.94), ("1\"", 26.04),
                      ("1 1/4\"", 32.13), ("1 1/2\"", 38.23), ("2\"", 50.42), ("2 1/2\"", 62.61),
                      ("3\"", 74.80), ("4\"", 98.39)]},
    "pvc_hid": {
        "nombre": "PVC hidráulico cédula 40 (cementar)", "uso": ["af", "pci"], "eps": 0.0015,
        "fuente": "Serie inglesa cédula 40",
        "diametros": [("1/2\"", 15.80), ("3/4\"", 20.93), ("1\"", 26.64), ("1 1/4\"", 35.05),
                      ("1 1/2\"", 40.89), ("2\"", 52.50), ("2 1/2\"", 62.71), ("3\"", 77.93),
                      ("4\"", 102.26), ("6\"", 154.05)]},
    "cpvc": {
        "nombre": "CPVC hidráulico (CTS)", "uso": ["af", "ac"], "eps": 0.0015,
        "fuente": "Rotoplas, tabla de correspondencias de diámetros internos (catálogo PEX-a)",
        "diametros": [("1/2\"", 13.32), ("3/4\"", 19.43), ("1\"", 25.12), ("1 1/4\"", 32.21)]},
    "ppr": {
        "nombre": "Tuboplus Hidráulico PP-R SDR 7.4 (Rotoplas)", "uso": ["af", "ac"], "eps": 0.007,
        "fuente": "Manual de productos Tuboplus: SDR 7.4, rugosidad 0.007 mm, NMX-E-226/2-CNCP",
        "diametros": [("20 mm (1/2\")", 14.4), ("25 mm (3/4\")", 18.0), ("32 mm (1\")", 23.2),
                      ("40 mm (1 1/4\")", 29.0), ("50 mm (1 1/2\")", 36.2), ("63 mm (2\")", 45.8),
                      ("75 mm (2 1/2\")", 54.4), ("90 mm (3\")", 65.4), ("110 mm (4\")", 79.8)]},
    "pprct": {
        "nombre": "Tuboplus Alta Presión / Fortech-CT PPR-CT SDR 7.4", "uso": ["af", "ac", "pci"], "eps": 0.007,
        "fuente": "Ficha técnica Tuboplus Fortech-CT / catálogo Alta Presión",
        "diametros": [("90 mm (3\")", 65.4), ("110 mm (3 1/2\")", 79.8), ("125 mm (4\")", 90.8),
                      ("160 mm (6\")", 116.2), ("200 mm (8\")", 145.2)]},
    "ppr_pci": {
        "nombre": "Tuboplus Contra Incendios PP-R CT (FM)", "uso": ["pci"], "eps": 0.003,
        "fuente": "Ficha Tuboplus contra incendios: SDR 7.4 (20–32) y SDR 11 (40–125), rugosidad 0.003 mm",
        "diametros": [("20 mm", 14.4), ("25 mm", 18.0), ("32 mm", 23.2), ("40 mm", 32.6), ("50 mm", 40.8),
                      ("63 mm", 51.4), ("75 mm", 61.4), ("90 mm", 73.6), ("110 mm", 90.0), ("125 mm", 102.2)]},
    "ppr_clima": {
        "nombre": "Tuboplus Clima | Agua Helada PP-R CT", "uso": ["af", "ac"], "eps": 0.003,
        "fuente": "Ficha Tuboplus Clima: SDR 7.4 (20–32) y SDR 11 (40–355)",
        "diametros": [("20 mm", 14.4), ("25 mm", 18.0), ("32 mm", 23.2), ("40 mm", 32.6), ("50 mm", 40.8),
                      ("63 mm", 51.4), ("75 mm", 61.4), ("90 mm", 73.6), ("110 mm", 90.0), ("125 mm", 102.2),
                      ("160 mm", 130.8), ("200 mm", 163.6), ("250 mm", 204.6), ("315 mm", 257.6),
                      ("355 mm", 290.6)]},
    "pexa": {
        "nombre": "Tuboplus Ultraflex PEX-a (Rotoplas)", "uso": ["af", "ac"], "eps": 0.007,
        "fuente": "Catálogo PEX-a Rotoplas: 16×1.8, 20×1.9, 25×2.3 mm",
        "diametros": [("16 mm (3/8\")", 12.4), ("20 mm (1/2\")", 16.2), ("25 mm (3/4\")", 20.4)]},
    "coflex_pex": {
        "nombre": "Coflex PRO Agua PEX", "uso": ["af", "ac"], "eps": 0.007,
        "fuente": "Manual Coflex PRO Agua 2020 (diámetro interno promedio)",
        "diametros": [("1/2\"", 12.07), ("3/4\"", 17.04), ("1\"", 21.89), ("1 1/4\"", 26.77),
                      ("1 1/2\"", 31.60), ("2\"", 41.38)]},
    "gas_mc": {
        "nombre": "Multicapa PE-AL-PE gas (Coflex PRO Gas / Durman Gas)", "uso": ["gas"], "eps": 0.0015,
        "fuente": "Manual Coflex PRO Gas (NMX-X-021-SCFI-2007); Durman Gas mismas medidas",
        "diametros": [("3/8\" (1216)", 12.0), ("1/2\" (1620)", 16.0), ("3/4\" (2025)", 20.0),
                      ("1\" (2532)", 25.0)]},
    "acero40": {
        "nombre": "Acero cédula 40", "uso": ["gas", "pci"], "eps": 0.046,
        "fuente": "ASME B36.10 cédula 40",
        "diametros": [("3/8\"", 12.52), ("1/2\"", 15.80), ("3/4\"", 20.93), ("1\"", 26.64), ("1 1/4\"", 35.05),
                      ("1 1/2\"", 40.89), ("2\"", 52.50), ("2 1/2\"", 62.71), ("3\"", 77.93),
                      ("4\"", 102.26), ("6\"", 154.05)]},
    "pvc_san": {
        "nombre": "PVC sanitario", "uso": ["san", "pluv"], "eps": 0.0015, "n": 0.009,
        "fuente": "PVC sanitario serie inglesa (diámetro interior aproximado)",
        "diametros": [("38 mm (1 1/2\")", 36.0, 38), ("50 mm (2\")", 47.0, 50), ("75 mm (3\")", 72.0, 75),
                      ("100 mm (4\")", 97.0, 100), ("150 mm (6\")", 145.0, 150), ("200 mm (8\")", 192.0, 200),
                      ("250 mm (10\")", 240.0, 250), ("300 mm (12\")", 286.0, 300)]},
    "fofo": {
        "nombre": "Fierro fundido", "uso": ["san", "pluv"], "eps": 0.26, "n": 0.013,
        "fuente": "Fierro fundido sanitario",
        "diametros": [("50 mm (2\")", 50.0, 50), ("75 mm (3\")", 75.0, 75), ("100 mm (4\")", 100.0, 100),
                      ("150 mm (6\")", 150.0, 150), ("200 mm (8\")", 200.0, 200)]},
}

MATERIAL_DEFECTO = {"af": "cu_m", "ac": "cu_m", "san": "pvc_san", "pluv": "pvc_san", "gas": "cu_l", "pci": "acero40"}


def materiales_de(sis):
    return [k for k, m in MATERIALES.items() if sis in m["uso"]]


def diametros(mat):
    """Lista ordenada de (etiqueta, di_mm, dn_mm)."""
    out = []
    for d in MATERIALES[mat]["diametros"]:
        out.append((d[0], float(d[1]), float(d[2]) if len(d) > 2 else float(d[1])))
    return sorted(out, key=lambda x: x[1])


# ------------------------------------------------------------ muebles y aparatos --
# umF / umC: unidades mueble de agua fría / caliente (uso privado); q: gasto propio (l/s);
# pmin: presión mínima (m.c.a.); h: altura de la salida sobre el piso (m); ud: unidades de descarga;
# dmin: diámetro mínimo de descarga (mm); kw: consumo de gas; area: área tributaria (m²); fluxometro.
MUEBLES = {
    "wc_t":   {"nombre": "WC con tanque", "abr": "WC", "sis": ["af", "san"], "umF": 3, "umC": 0, "q": 0.10,
               "pmin": 2.0, "h": 0.20, "ud": 4, "dmin": 100},
    "wc_f":   {"nombre": "WC con fluxómetro", "abr": "WCf", "sis": ["af", "san"], "umF": 6, "umC": 0, "q": 1.50,
               "pmin": 10.0, "h": 0.35, "ud": 4, "dmin": 100, "fluxometro": True},
    "ming_f": {"nombre": "Mingitorio con fluxómetro", "abr": "Mf", "sis": ["af", "san"], "umF": 5, "umC": 0,
               "q": 0.75, "pmin": 7.0, "h": 1.10, "ud": 4, "dmin": 50, "fluxometro": True},
    "ming_l": {"nombre": "Mingitorio con llave", "abr": "Mi", "sis": ["af", "san"], "umF": 3, "umC": 0,
               "q": 0.10, "pmin": 2.0, "h": 1.10, "ud": 2, "dmin": 50},
    "lav":    {"nombre": "Lavabo", "abr": "Lv", "sis": ["af", "ac", "san"], "umF": 0.75, "umC": 0.75, "q": 0.10,
               "pmin": 2.0, "h": 0.55, "ud": 1, "dmin": 38},
    "reg":    {"nombre": "Regadera", "abr": "Rg", "sis": ["af", "ac", "san"], "umF": 1.5, "umC": 1.5, "q": 0.15,
               "pmin": 3.0, "h": 1.90, "ud": 2, "dmin": 50},
    "tina":   {"nombre": "Tina", "abr": "Tn", "sis": ["af", "ac", "san"], "umF": 1.5, "umC": 1.5, "q": 0.20,
               "pmin": 2.0, "h": 0.60, "ud": 2, "dmin": 50},
    "freg":   {"nombre": "Fregadero", "abr": "Fr", "sis": ["af", "ac", "san"], "umF": 1.5, "umC": 1.5, "q": 0.15,
               "pmin": 2.0, "h": 0.60, "ud": 2, "dmin": 50},
    "lavd":   {"nombre": "Lavadero", "abr": "Ld", "sis": ["af", "san"], "umF": 3, "umC": 0, "q": 0.20,
               "pmin": 2.0, "h": 0.90, "ud": 2, "dmin": 50},
    "lavad":  {"nombre": "Lavadora", "abr": "La", "sis": ["af", "ac", "san"], "umF": 1.5, "umC": 1.5, "q": 0.20,
               "pmin": 3.0, "h": 1.00, "ud": 3, "dmin": 50},
    "lavaj":  {"nombre": "Lavavajillas", "abr": "Lj", "sis": ["ac", "san"], "umF": 0, "umC": 1.5, "q": 0.15,
               "pmin": 3.0, "h": 0.40, "ud": 2, "dmin": 50},
    "beb":    {"nombre": "Bebedero", "abr": "Bb", "sis": ["af", "san"], "umF": 1, "umC": 0, "q": 0.05,
               "pmin": 2.0, "h": 0.90, "ud": 1, "dmin": 38},
    "llave":  {"nombre": "Llave de jardín / servicio", "abr": "Ll", "sis": ["af"], "umF": 1.5, "umC": 0, "q": 0.20,
               "pmin": 2.0, "h": 0.60},
    # toma para equipo (alberca, riego, lavandería...): gasto continuo que se suma al gasto probable, sin UM
    "equipo_h": {"nombre": "Toma para equipo (gasto continuo)", "abr": "TE", "sis": ["af", "ac"], "umF": 0,
                 "umC": 0, "q": 1.0, "pmin": 10.0, "h": 0.30, "continuo": True},
    "col":    {"nombre": "Coladera de piso", "abr": "Co", "sis": ["san"], "ud": 2, "dmin": 50},
    # gas: qg = consumo típico en m³ std/h de propano (NOM-004-SEDG-2004, tabla 2; esprea entre corchetes)
    "cal_p":  {"nombre": "Calentador de paso sencillo [35]", "abr": "CP", "sis": ["af", "ac", "gas"], "umF": 0,
               "umC": 0, "q": 0.25, "pmin": 3.0, "h": 1.50, "qg": 1.1098, "calentador": True},
    "cal_p2": {"nombre": "Calentador de paso doble [29]", "abr": "CP2", "sis": ["af", "ac", "gas"], "umF": 0,
               "umC": 0, "q": 0.30, "pmin": 3.0, "h": 1.50, "qg": 1.6964, "calentador": True},
    "cal_p3": {"nombre": "Calentador de paso triple [20]", "abr": "CP3", "sis": ["af", "ac", "gas"], "umF": 0,
               "umC": 0, "q": 0.40, "pmin": 3.0, "h": 1.50, "qg": 2.3773, "calentador": True},
    "cal_d":  {"nombre": "Calentador de almacenamiento hasta 100 L [54]", "abr": "CD", "sis": ["af", "ac", "gas"],
               "umF": 0, "umC": 0, "q": 0.25, "pmin": 2.0, "h": 1.50, "qg": 0.2774, "calentador": True},
    "cal_d2": {"nombre": "Calentador de almacenamiento hasta 280 L [48]", "abr": "CD2", "sis": ["af", "ac", "gas"],
               "umF": 0, "umC": 0, "q": 0.30, "pmin": 2.0, "h": 1.50, "qg": 0.5297, "calentador": True},
    "estufa": {"nombre": "Estufa doméstica 4 quemadores y horno", "abr": "Es", "sis": ["gas"], "qg": 0.4859},
    "estufa_c": {"nombre": "Estufa doméstica 4 quemadores, comal y horno", "abr": "Es", "sis": ["gas"], "qg": 0.5578},
    "quem":   {"nombre": "Quemador doméstico / comal [70]", "abr": "Q", "sis": ["gas"], "qg": 0.0719},
    "horno":  {"nombre": "Horno doméstico / asador / rosticero [56]", "abr": "Ho", "sis": ["gas"], "qg": 0.1983},
    "secad":  {"nombre": "Secadora de ropa doméstica [35]", "abr": "Sc", "sis": ["gas"], "qg": 0.3939},
    "calef":  {"nombre": "Calefactor para 120 m² [56]", "abr": "Cf", "sis": ["gas"], "qg": 0.1983},
    "q_rest": {"nombre": "Quemador de restaurante [66]", "abr": "QR", "sis": ["gas"], "qg": 0.0999},
    "h_rest": {"nombre": "Horno de restaurante [50]", "abr": "HR", "sis": ["gas"], "qg": 0.4494},
    "tortill": {"nombre": "Máquina tortilladora [19]", "abr": "Tt", "sis": ["gas"], "qg": 2.5273},
    "equipo": {"nombre": "Equipo de gas (capturar consumo)", "abr": "Eq", "sis": ["gas"], "qg": 1.0},
    "col_pl": {"nombre": "Coladera pluvial", "abr": "CPl", "sis": ["pluv"], "area": 50.0},
    "hidr":   {"nombre": "Gabinete / hidrante (manguera 38 mm)", "abr": "H", "sis": ["pci"], "q": 2.82,
               "pmin": 25.0, "h": 1.50},
}


def muebles_de(sistemas):
    return [k for k, m in MUEBLES.items() if any(s in m["sis"] for s in sistemas)]


# Fuentes / descargas por sistema: (clave, nombre, presión inicial por omisión, altura del nodo)
FUENTES = {
    "af":  [("tinaco", "Tinaco (salida por gravedad)", 0.0, 1.0),
            ("hidro", "Equipo hidroneumático / bomba", 30.0, 0.30),
            ("cisterna", "Cisterna / tanque de almacenamiento + bombas", 30.0, 0.30),
            ("toma", "Toma municipal", 10.0, 0.30)],
    "ac":  [("cal_fuente", "Salida de calentador (presión capturada)", 10.0, 1.50)],
    "san": [("descarga", "Descarga a red municipal", 0.0, -0.60),
            ("carcamo", "Cárcamo de bombeo (eleva a la red)", 0.0, -1.50)],
    "pluv": [("descarga", "Descarga pluvial / pozo de absorción", 0.0, -0.60)],
    "gas": [("tanque", "Tanque estacionario / cilindros", 0.0, 0.0),
            ("medidor", "Medidor (gas natural)", 0.0, 0.30)],
    "pci": [("bomba", "Bomba contra incendio", 50.0, 0.30),
            ("tinaco", "Tanque elevado", 0.0, 1.0)],
}

# ------------------------------------------------------------------ Hunter (gpm) --
HUNTER_TANQUE = [(0, 0), (1, 3.0), (2, 5.0), (3, 6.5), (4, 8.0), (5, 9.4), (6, 10.7), (7, 11.8), (8, 12.8),
                 (9, 13.7), (10, 14.6), (11, 15.4), (12, 16.0), (13, 16.5), (14, 17.0), (15, 17.5), (16, 18.0),
                 (17, 18.4), (18, 18.8), (19, 19.2), (20, 19.6), (25, 21.5), (30, 23.3), (35, 24.9),
                 (40, 26.3), (45, 27.7), (50, 29.1), (60, 32.0), (70, 35.0), (80, 38.0), (90, 41.0),
                 (100, 43.5), (120, 48.0), (140, 52.5), (160, 57.0), (180, 61.0), (200, 65.0), (225, 70.0),
                 (250, 75.0), (275, 80.0), (300, 85.0), (400, 105.0), (500, 124.0), (750, 170.0),
                 (1000, 208.0), (1250, 239.0), (1500, 269.0), (1750, 297.0), (2000, 325.0), (2500, 380.0),
                 (3000, 433.0), (4000, 525.0), (5000, 593.0)]
HUNTER_FLUX = [(0, 0), (5, 15.0), (6, 17.4), (7, 18.8), (8, 20.4), (9, 21.8), (10, 23.4), (11, 24.5),
               (12, 25.6), (13, 26.8), (14, 28.0), (15, 29.1), (16, 30.2), (17, 31.3), (18, 32.4), (19, 33.3),
               (20, 34.2), (25, 38.0), (30, 42.0), (35, 44.0), (40, 46.0), (45, 48.0), (50, 50.0), (60, 54.0),
               (70, 58.0), (80, 61.2), (90, 64.3), (100, 67.5), (120, 73.0), (140, 77.0), (160, 81.0),
               (180, 85.5), (200, 90.0), (225, 95.5), (250, 101.0), (275, 104.5), (300, 108.0), (400, 127.0),
               (500, 143.0), (750, 177.0), (1000, 208.0), (1250, 239.0), (1500, 269.0), (1750, 297.0),
               (2000, 325.0), (2500, 380.0), (3000, 433.0), (4000, 525.0), (5000, 593.0)]
GPM_A_LPS = 0.0630902

# ------------------------------------------------------------- desagüe (UD) --
# Capacidad en unidades de descarga por diámetro nominal (mm)
SAN_RAMAL = {38: 3, 50: 6, 75: 20, 100: 160, 150: 620}
SAN_COLECTOR = {   # por pendiente (%)
    1: {75: 36, 100: 180, 150: 700, 200: 1600, 250: 2900, 300: 4600},
    2: {38: 3, 50: 21, 75: 42, 100: 216, 150: 840, 200: 1920, 250: 3500, 300: 5600},
    4: {38: 3, 50: 26, 75: 50, 100: 250, 150: 1000, 200: 2300, 250: 4200, 300: 6700},
}
SAN_BAJADA = {38: 4, 50: 10, 75: 48, 100: 240, 150: 960, 200: 2200, 250: 3800, 300: 6000}
PLUV_BAJADA_LPS = {50: 1.89, 75: 5.80, 100: 12.11, 150: 35.5, 200: 76.2, 250: 138.0, 300: 224.0}

# --------------------------------------------------------- unidades de presión --
# (nombre, factor desde m.c.a., decimales). El cálculo trabaja en m.c.a.; solo cambia lo que se muestra.
UNIDADES_PRES = [("m.c.a.", 1.0, 2), ("psi", 1.4223343, 1), ("bar", 0.0980665, 2), ("kg/cm²", 0.1, 2),
                 ("kPa", 9.80665, 1), ("MPa", 0.00980665, 3)]


def unidad_pres(P):
    i = int(round(float(P.get("u_pres", 0) or 0)))
    return UNIDADES_PRES[min(max(i, 0), len(UNIDADES_PRES) - 1)]


def fmt_p(mca, P, unidad=True, dec=None):
    """Presión en m.c.a. → texto en la unidad elegida en el proyecto."""
    nom, f, d = unidad_pres(P)
    if dec is not None and nom == "m.c.a.":
        d = dec
    return f"{mca * f:.{d}f}" + (f" {nom}" if unidad else "")


# ----------------------------------------------------------------- parámetros --
PARAMETROS = {
    # agua
    "norma": 0,                                                  # 0 práctica general, 1 INIFED, 2 NTC CDMX
    "u_pres": 0,                                                 # índice de UNIDADES_PRES (solo para mostrar)
    # almacenamiento y bombeo
    "alm_usuarios": 5.0, "alm_dotacion": 150.0, "alm_uso": 0.0, "alm_extra": 0.0,                  # habitantes / usuarios; l/hab/día
    "alm_dias": 2.0,                                             # días de reserva en cisterna
    "alm_dias_tinaco": 1.0,                                      # días de reserva en tinaco (por gravedad)
    "bomba_eta": 60.0,                                           # eficiencia de la bomba (%)
    "bomba_dif": 14.0,                                           # hidroneumático: diferencial arranque-paro (m)
    "bomba_arranques": 20.0,                                     # hidroneumático: arranques por hora (tanque)
    "vv_q_min": 6.0,                                             # variador: gasto mínimo (un mueble), l/min
    "vmax_af": 2.0, "vmax_ac": 2.0, "vmax_pci": 3.0,
    "vmax_flux": 3.0,                                            # INIFED: tramos que alimentan fluxómetros
    "friccion_agua": 0, "n_agua": 0.009,                         # 0 Darcy-Weisbach, 1 Manning (INIFED 2.7)
    "pmin_proy": 0.0,                                            # m.c.a.; mínima de proyecto en muebles (0 = la del mueble)
    "p_reductora": 40.0,                                         # m.c.a.; INIFED 2.5: válvula reductora > 4 kg/cm²
    "area_construida": 0.0,                                      # m²; NTC CDMX: hidrantes simultáneos (0 = marcados)
    "cal_edificio": 0,                                           # índice de CAL_EDIFICIOS
    "cal_servicios": 0,                                          # servicios simultáneos de paso (0 = automático)
    "ret_aislado": 1, "ret_T_agua": 55.0, "ret_T_amb": 20.0, "ret_dT": 5.0, "ret_q_min": 2.0,
    "ret_vmax": 1.0, "ret_di_min": 12.0, "ret_h_extra": 1.0,
    "cal_dT_paso": 25.0, "cal_dT_dep": 45.0, "cal_eficiencia": 80.0,
    "vent_extra": 1.0,                                           # m que se suman a la bajada para la ventilación
    "l_retorno": 25.0,                                           # m; INIFED 2.8: retorno de agua caliente
    "ploc_af": 25.0, "ploc_ac": 25.0, "ploc_pci": 20.0,          # % de pérdidas locales sobre fricción
    "di_min": 12.0,                                              # mm
    "nu_af": 1.01e-6, "nu_ac": 4.75e-7,
    "dp_calentador": 2.0,                                        # m.c.a.
    # alturas por omisión de nodos de paso (m sobre el piso)
    "h_af": 0.30, "h_ac": 0.30, "h_san": -0.30, "h_pluv": -0.20, "h_gas": 0.30, "h_pci": 2.60,
    # sanitario / pluvial
    "pend_san": 2.0, "pend_pluv": 1.0,                           # %
    "reg_dist_max": 10.0,                                        # m; NTC: distancia máxima entre registros
    "car_ciclo": 15.0,                                           # min; ciclo mínimo arranque-arranque de la bomba
    "car_eta": 50.0,                                             # % eficiencia bomba sumergible de aguas negras
    "car_dmin": 50.0,                                            # mm; paso de sólidos / impulsión mínima
    "car_h_extra": 1.5,                                          # m; carga de salida y válvulas no contadas
    "lluvia_i": 150.0, "lluvia_C": 0.95,                         # mm/h, coef. escurrimiento
    "pluv_llenado": 0.75,                                        # tirante de diseño y/D
    # gas
    "gas_tipo": 0.0,                                             # 0 = LP, 1 = natural
    "gas_metodo_baja": 0.0,                                      # 0 = Pole (NOM-004), 1 = Renouard lineal
    "gas_metodo_alta": 0.0,                                      # 0 = NOM-004 factor Fa, 1 = Renouard cuadrática
    "gas_medidor": 0.0,                                          # 0 = sin medidor, 1 = con medidor
    "gas_P_baja_LP": 27.91, "gas_P_baja_LP_med": 29.16, "gas_P_baja_GN": 18.0,   # g/cm²
    "gas_dp_baja": 5.0, "gas_dp_baja_med": 9.0, "gas_dp_alta": 10.0,             # % máximo
    "gas_PCS_LP": 26.04, "gas_PCS_GN": 10.5,                     # kWh/m³ (propano NOM-004: 22 390.6 kcal/m³)
    "gas_S_LP": 1.52, "gas_S_GN": 0.60,                          # densidad relativa
    "gas_leq": 20.0,                                             # % longitud equivalente por conexiones
    "gas_vmax_alta": 20.0,                                       # m/s
    "pole_C": 2.314,                                             # Fb fuera de tabla = C·(S/1.52)/D(cm)^5
    # rangos de colores en el plano
    "ver_va1": 0.5, "ver_va2": 1.5, "ver_va3": 2.0,              # velocidad agua (m/s)
    "ver_vd1": 0.6, "ver_vd2": 5.0,                              # desagüe (m/s); máx. PVC 5 m/s, CONAGUA MAPAS Libro 20 tabla 3.2
    "ver_vg1": 5.0, "ver_vg2": 10.0, "ver_vg3": 20.0,            # velocidad gas (m/s)
    "ver_p1": 3.0, "ver_p2": 7.0, "ver_p3": 25.0, "ver_p4": 40.0,  # presión agua (m.c.a.)
}

ETIQUETAS_PARAM = {
    "alm_usuarios": "Habitantes / usuarios", "alm_dotacion": "Dotación (l/hab/día)",
    "alm_extra": "Consumo de otras zonas que comparten la cisterna (L/día)",
    "alm_uso": "Uso para el almacenamiento (0 vivienda, 1 comercio por m², 2 oficinas, 3 otro)",
    "alm_dias": "Reserva en cisterna (días)", "alm_dias_tinaco": "Reserva en tinaco por gravedad (días)",
    "bomba_eta": "Eficiencia de la bomba (%)", "bomba_dif": "Hidroneumático: diferencial arranque-paro (m.c.a.)",
    "bomba_arranques": "Hidroneumático: arranques por hora para el tanque precargado",
    "vv_q_min": "Presión constante (variador): gasto mínimo, un mueble (l/min)",
    "vmax_flux": "Velocidad máxima con fluxómetro, INIFED (m/s)", "n_agua": "n de Manning para agua a presión",
    "p_reductora": "Presión para válvula reductora (m.c.a.)",
    "pmin_proy": "Presión mínima de proyecto en muebles (m.c.a., 0 = la de cada mueble)", "l_retorno": "Longitud para retorno de agua caliente (m)",
    "area_construida": "Área construida para hidrantes simultáneos, NTC (m²)",
    "cal_servicios": "Calentador de paso: servicios simultáneos (0 = automático)",
    "ret_aislado": "Retorno: red de ida aislada (1 sí, 0 no)", "ret_T_agua": "Retorno: temperatura del agua (°C)",
    "ret_T_amb": "Retorno: temperatura ambiente (°C)", "ret_dT": "Retorno: caída de temperatura permitida (°C)",
    "ret_q_min": "Retorno: gasto mínimo de recirculación (l/min)", "ret_vmax": "Retorno: velocidad máxima (m/s)",
    "ret_di_min": "Retorno: diámetro interior mínimo (mm)", "ret_h_extra": "Retorno: carga adicional por válvulas (m)",
    "cal_dT_paso": "Calentador de paso: incremento de temperatura (°C)",
    "cal_dT_dep": "Calentador de depósito: incremento de temperatura (°C)",
    "cal_eficiencia": "Eficiencia del calentador (%)",
    "vent_extra": "Ventilación: longitud adicional sobre la bajada (m)",
    "vmax_af": "Velocidad máxima agua fría (m/s)", "vmax_ac": "Velocidad máxima agua caliente (m/s)",
    "vmax_pci": "Velocidad máxima contra incendio (m/s)",
    "ploc_af": "Pérdidas locales agua fría (% de fricción)", "ploc_ac": "Pérdidas locales agua caliente (%)",
    "ploc_pci": "Pérdidas locales contra incendio (%)", "di_min": "Diámetro interior mínimo (mm)",
    "nu_af": "Viscosidad agua fría (m²/s)", "nu_ac": "Viscosidad agua caliente (m²/s)",
    "dp_calentador": "Pérdida en el calentador (m.c.a.)",
    "h_af": "Altura de tubería AF sobre piso (m)", "h_ac": "Altura de tubería AC sobre piso (m)",
    "h_san": "Altura de tubería sanitaria (m)", "h_pluv": "Altura de tubería pluvial (m)",
    "h_gas": "Altura de tubería de gas (m)", "h_pci": "Altura de tubería contra incendio (m)",
    "pend_san": "Pendiente sanitaria por omisión (%)", "pend_pluv": "Pendiente pluvial por omisión (%)",
    "reg_dist_max": "Distancia máxima entre registros (m)",
    "car_ciclo": "Cárcamo: ciclo mínimo de la bomba (min)", "car_eta": "Cárcamo: eficiencia de la bomba (%)",
    "car_dmin": "Cárcamo: diámetro mínimo de impulsión (mm)", "car_h_extra": "Cárcamo: carga adicional (m)",
    "lluvia_i": "Intensidad de lluvia (mm/h)", "lluvia_C": "Coeficiente de escurrimiento C",
    "pluv_llenado": "Tirante de diseño pluvial y/D",
    "gas_tipo": "Tipo de gas (0 = LP, 1 = natural)",
    "gas_metodo_baja": "Método baja presión (0 = Dr. Pole, 1 = Renouard)",
    "gas_metodo_alta": "Método alta presión (0 = NOM factor Fa, 1 = Renouard)",
    "gas_medidor": "Medidor volumétrico (0 = sin, 1 = con)",
    "gas_P_baja_LP": "Presión baja regulada LP sin medidor (g/cm²)",
    "gas_P_baja_LP_med": "Presión baja regulada LP con medidor (g/cm²)",
    "gas_P_baja_GN": "Presión baja regulada natural (g/cm²)",
    "gas_dp_baja": "Caída máxima baja presión sin medidor (%)",
    "gas_dp_baja_med": "Caída máxima baja presión con medidor (%)", "gas_dp_alta": "Caída máxima alta presión (%)",
    "gas_PCS_LP": "Poder calorífico LP (kWh/m³)", "gas_PCS_GN": "Poder calorífico natural (kWh/m³)",
    "gas_S_LP": "Densidad relativa LP", "gas_S_GN": "Densidad relativa natural",
    "gas_leq": "Longitud equivalente por conexiones (%)", "gas_vmax_alta": "Velocidad máxima alta presión (m/s)",
    "pole_C": "Constante para Fb fuera de tabla (Fb = C/D⁵, D en cm)",
    "ver_va1": "Agua: velocidad baja hasta (m/s)", "ver_va2": "Agua: velocidad recomendable hasta (m/s)",
    "ver_va3": "Agua: velocidad alta hasta (m/s)",
    "ver_vd1": "Desagüe: velocidad de autolimpieza (m/s)", "ver_vd2": "Desagüe: velocidad máxima (m/s, MAPAS tabla 3.2)",
    "ver_vg1": "Gas: velocidad baja hasta (m/s)", "ver_vg2": "Gas: velocidad media hasta (m/s)",
    "ver_vg3": "Gas: velocidad máxima (m/s)",
    "ver_p1": "Agua: presión insuficiente bajo (m.c.a.)", "ver_p2": "Agua: presión baja hasta (m.c.a.)",
    "ver_p3": "Agua: presión adecuada hasta (m.c.a.)", "ver_p4": "Agua: presión alta hasta (m.c.a.)",
}

# Factor Fb del Dr. Pole, %Hb = Q²·Fb·L  (sin medidor 2.737 kPa / con medidor 2.86 kPa)
# Acero y cobre: NOM-004-SEDG-2004, tabla 3. Multicapa PE-AL-PE: manual Coflex PRO Gas, tabla 9.
FB_NOM = {
    "acero40": {"3/8\"": (2.5502, 2.43710), "1/2\"": (0.79039, 0.75521), "3/4\"": (0.04879, 0.04662),
                "1\"": (0.01496, 0.01430), "1 1/4\"": (0.00309, 0.00295), "1 1/2\"": (0.00144, 0.00138),
                "2\"": (0.00035, 0.00033), "3\"": (0.000041, 0.000039), "4\"": (0.000010, 0.000009)},
    "cu_l": {"3/8\"": (5.0074, 4.7846), "1/2\"": (1.5310, 1.4629), "3/4\"": (0.06323, 0.06041),
             "1\"": (0.01666, 0.01592), "1 1/4\"": (0.00481, 0.00460), "1 1/2\"": (0.00202, 0.00193),
             "2\"": (0.00042, 0.00041), "3\"": (0.000050, 0.000048), "4\"": (0.000011, 0.0000109)},
    "gas_mc": {"3/8\" (1216)": (1.7118, 1.6369), "1/2\" (1620)": (0.49291, 0.47105),
               "3/4\" (2025)": (0.04046, 0.03866), "1\" (2532)": (0.01178, 0.01126)},
}
# Factor Fa para alta presión regulada, Pi² − Pf² = Q²·Fa·L (P absolutas en g/cm²). NOM-004-SEDG-2004.
FA_NOM = {
    "acero40": {"3/8\"": 1121.504, "1/2\"": 347.588, "3/4\"": 21.456, "1\"": 6.580, "1 1/4\"": 1.359,
                "1 1/2\"": 0.6328, "2\"": 0.1526, "3\"": 0.0181, "4\"": 0.0043},
    "cu_l": {"3/8\"": 2202.072, "1/2\"": 673.289, "3/4\"": 27.806, "1\"": 7.326, "1 1/4\"": 2.115,
             "1 1/2\"": 0.8872, "2\"": 0.1868, "3\"": 0.0221, "4\"": 0.0050},
}
PCS_PROPANO_NOM = 26.04          # kWh/m³ std (22 390.6 kcal/m³), base de la tabla 2 de la NOM-004


# ============================================================ NORMATIVA ===
# 0 = práctica general (Hunter, tablas de UD de este archivo)
# 1 = INIFED, Normas y Especificaciones, Vol. 5 Instalaciones de Servicio, Tomo II Instalaciones Hidrosanitarias
#     (revisión 2014)
# 2 = NTC para el Diseño y Ejecución de Obras e Instalaciones Hidráulicas (CDMX, 2004), sección 2.6
NORMAS = ["Práctica general", "INIFED 2014", "NTC CDMX"]
NORMA_CORTA = ["práctica general", "INIFED Vol. 5 Tomo II (2014)",
               "NTC para el Diseño y Ejecución de Obras e Instalaciones Hidráulicas (CDMX)"]


def norma(P):
    return int(round(float(P.get("norma", 0))))

# Tabla 2.3 (muebles sin fluxómetro) y 2.4 (con fluxómetro): máximo consumo probable, UM → l/s
INIFED_Q_SIN = [
    (0, 0), (1, 0.1), (2, 0.2), (3, 0.26), (4, 0.32), (5, 0.38), (6, 0.42), (7, 0.46), (8, 0.49), (9, 0.53),
    (10, 0.57), (11, 0.6), (12, 0.63), (13, 0.67), (14, 0.7), (15, 0.73), (16, 0.76), (17, 0.8), (18, 0.83),
    (19, 0.86), (20, 0.89), (21, 0.93), (22, 0.96), (23, 1), (24, 1.04), (25, 1.08), (26, 1.11), (27, 1.15),
    (28, 1.19), (29, 1.23), (30, 1.26), (31, 1.29), (32, 1.31), (33, 1.34), (34, 1.36), (35, 1.39), (36, 1.42),
    (37, 1.44), (38, 1.46), (39, 1.49), (40, 1.52), (41, 1.55), (42, 1.58), (43, 1.61), (44, 1.63), (45, 1.66),
    (46, 1.69), (47, 1.72), (48, 1.74), (49, 1.77), (50, 1.8), (51, 1.83), (52, 1.86), (53, 1.88), (54, 1.91),
    (55, 1.94), (56, 1.97), (57, 2), (58, 2.02), (59, 2.05), (60, 2.08), (61, 2.1), (62, 2.12), (63, 2.14), (64,
    2.16), (65, 2.18), (66, 2.2), (67, 2.22), (68, 2.23), (69, 2.25), (70, 2.27), (71, 2.28), (72, 2.3), (73,
    2.31), (74, 2.33), (75, 2.34), (76, 2.35), (77, 2.36), (78, 2.38), (79, 2.39), (80, 2.4), (81, 2.42), (82,
    2.43), (83, 2.45), (84, 2.46), (86, 2.5), (88, 2.53), (90, 2.57), (92, 2.61), (94, 2.66), (95, 2.68), (96,
    2.7), (110, 2.97), (120, 3.15), (130, 3.28), (140, 3.41), (150, 3.54), (200, 4.15), (250, 4.64), (255,
    4.71), (800, 11.2)]
INIFED_Q_FLUX = [
    (0, 0), (1, 1), (2, 1.13), (3, 1.26), (4, 1.38), (5, 1.51), (6, 1.56), (7, 1.61), (8, 1.67), (9, 1.71), (10,
    1.77), (11, 1.82), (12, 1.86), (13, 1.91), (14, 1.95), (15, 1.99), (16, 2.03), (17, 2.08), (18, 2.12), (19,
    2.17), (20, 2.21), (21, 2.25), (22, 2.29), (23, 2.33), (24, 2.36), (26, 2.44), (28, 2.51), (30, 2.59), (35,
    2.75), (38, 2.84), (40, 2.9), (45, 3.06), (50, 3.22), (55, 3.35), (60, 3.47), (65, 3.57), (70, 3.66), (75,
    3.78), (80, 3.91), (85, 4), (90, 4.1), (95, 4.2), (100, 4.29), (105, 4.36), (110, 4.42), (115, 4.52), (120,
    4.61), (125, 4.71), (130, 4.8), (138, 4.9), (140, 4.92), (160, 5.24), (180, 5.48), (200, 5.63), (220, 5.84),
    (240, 6.2), (260, 6.48), (280, 6.71), (300, 6.94), (320, 7.13), (340, 7.32), (365, 7.57), (380, 7.71), (400,
    7.9), (420, 8.09), (440, 8.28), (460, 8.47), (480, 8.66), (500, 8.85), (520, 9.02), (540, 9.2), (560, 9.37),
    (580, 9.55), (600, 9.72), (620, 9.89), (640, 10.05), (660, 10.21), (680, 10.38), (700, 10.55), (720, 10.74),
    (730, 10.8), (740, 10.93), (840, 11.82), (900, 12.3), (940, 12.62), (1000, 13.1), (1050, 13.5), (1100,
    13.9), (1150, 14.38), (1200, 14.85), (1250, 15.18), (1300, 15.5), (1350, 15.9), (1400, 16.2), (1450, 16.6),
    (1500, 17), (1550, 17.4), (1600, 17.7), (1650, 18.1), (1700, 18.5), (1740, 18.82)]

# Tabla 2.2 (UM), 2.2 presión mínima (0.20 kg/cm²; 0.7 kg/cm² con fluxómetro), tabla 3.1 (UD y conexión mínima)
INIFED_MUEBLES = {
    "wc_t": {"umF": 1, "pmin": 2.0, "ud": 6, "dmin": 100},
    "wc_f": {"umF": 5, "pmin": 7.0, "ud": 6, "dmin": 100},
    "ming_f": {"umF": 3, "pmin": 7.0, "ud": 3, "dmin": 50},
    "ming_l": {"umF": 1, "pmin": 2.0, "ud": 3, "dmin": 50},
    "lav": {"umF": 1, "umC": 1, "pmin": 2.0, "ud": 1, "dmin": 32},
    "reg": {"umF": 1, "umC": 1, "pmin": 2.0, "ud": 3, "dmin": 50},
    "tina": {"umF": 1, "umC": 1, "pmin": 2.0},
    "freg": {"umF": 1, "umC": 1, "pmin": 2.0},
    "lavd": {"umF": 1, "pmin": 2.0, "ud": 2, "dmin": 38},
    "lavad": {"umF": 1, "umC": 1, "pmin": 2.0},
    "lavaj": {"umC": 1, "pmin": 2.0},
    "beb": {"umF": 1, "pmin": 2.0, "ud": 1, "dmin": 32},
    "llave": {"umF": 1, "pmin": 2.0},
    "col": {"ud": 3, "dmin": 50},
}
# NTC CDMX: tabla 2-14 (UM agua fría / caliente) y tabla 2-15 (carga mínima de trabajo, m.c.a.)
NTC_MUEBLES = {
    "wc_t": {"umF": 1, "pmin": 3.0},
    "wc_f": {"umF": 3, "pmin": 10.0},
    "ming_f": {"umF": 3, "pmin": 10.0},
    "ming_l": {"umF": 2, "pmin": 5.0},
    "lav": {"umF": 1, "umC": 1, "pmin": 3.0},
    "reg": {"umF": 1.5, "umC": 1.5, "pmin": 10.0},
    "freg": {"umF": 1.5, "umC": 1.5, "pmin": 3.0},
    "lavd": {"pmin": 3.0},
    "lavad": {"umF": 2, "umC": 2},
    "beb": {"umF": 1.5},
    "llave": {"pmin": 17.0},
}
NORMA_MUEBLES = {1: INIFED_MUEBLES, 2: NTC_MUEBLES}
# NTC CDMX 2.6.4: hidrantes simultáneos por área construida y diámetro de alimentación por número de hidrantes
NTC_PCI_SIMULTANEOS = [(2500, 1), (5000, 2), (7500, 3), (float("inf"), 4)]
NTC_PCI_DIAM = {1: 50, 2: 64, 3: 75, 4: 75}

INIFED_UM_BATERIA = "Inodoros con fluxómetro en batería: la última alimentación 5 UM, las otras 3 UM; mingitorios 3 y 2 UM."

# Tabla 3.3: ramales y bajadas en edificios de 1 a 3 plantas (UD); tabla 3.4: UD por bajada en más de 3 plantas
INIFED_SAN_RAMAL = {32: 1, 38: 3, 50: 6, 75: 32, 100: 160, 150: 640, 200: 1200, 250: 1800}
INIFED_SAN_BAJADA_3 = {32: 2, 38: 4, 50: 10, 75: 48, 100: 240, 150: 960, 200: 1620, 250: 2820}
INIFED_SAN_BAJADA_MAS = {32: 2, 38: 8, 50: 24, 75: 80, 100: 600, 150: 2800, 200: 5400, 250: 8000, 300: 14000}

# Tabla 3.5: ventilación. (diámetro de bajada mm, UD máximas, {diámetro de ventilación mm: longitud máxima m})
INIFED_VENT = [
    (32, 2, {32: 22.85}),
    (38, 8, {32: 21.35, 38: 45.70}),
    (50, 24, {32: 8.50, 38: 21.35, 50: 91.40}),
    (75, 40, {38: 6.10, 50: 24.40, 63: 79.25, 75: 198.10}),
    (75, 80, {38: 5.50, 50: 22.85, 63: 73.15, 75: 182.90}),
    (100, 300, {50: 9.15, 63: 28.95, 75: 73.15, 100: 305.0}),
    (100, 600, {50: 6.70, 63: 21.35, 75: 28.95, 100: 230.0}),
    (150, 1400, {75: 21.35, 100: 28.95, 125: 73.15, 150: 305.0}),
    (150, 2800, {100: 21.35, 125: 55.0, 150: 230.0}),
    (200, 2700, {100: 9.15, 125: 24.40, 150: 105.0, 200: 335.0}),
    (200, 5400, {100: 7.60, 125: 18.30, 150: 76.0, 200: 240.0}),
]

# valores que se proponen al elegir cada normativa (se pueden editar después)
PRESET_NORMA = {
    0: {"vmax_af": 2.0, "vmax_ac": 2.0, "vmax_flux": 3.0, "ver_va1": 0.5, "ver_va2": 1.5, "ver_va3": 2.0,
         "ver_p1": 3.0, "ver_p2": 7.0, "ver_p3": 25.0, "ver_p4": 40.0, "friccion_agua": 0, "p_reductora": 40.0},
    1: {"vmax_af": 1.5, "vmax_ac": 1.5, "vmax_flux": 3.0, "ver_va1": 0.6, "ver_va2": 1.5, "ver_va3": 3.0,
         "ver_p1": 2.0, "ver_p2": 7.0, "ver_p3": 25.0, "ver_p4": 40.0, "friccion_agua": 1, "p_reductora": 40.0},
    2: {"vmax_af": 2.0, "vmax_ac": 2.0, "vmax_flux": 3.0, "ver_va1": 0.5, "ver_va2": 1.5, "ver_va3": 2.0,
         "ver_p1": 3.0, "ver_p2": 10.0, "ver_p3": 25.0, "ver_p4": 42.0, "friccion_agua": 1, "p_reductora": 42.0},
}


# ========================================================== CALENTADORES ===
# Consumo de agua caliente por mueble, l/h a 60 °C (INIFED Vol. 5 Tomo II, tabla 2.6; vivienda: ASHRAE,
# departamentos). Lavaplatos: punto medio del rango de la tabla.
CAL_EDIFICIOS = ["Vivienda", "Gimnasio", "Internado", "Oficinas", "Escuela", "Hospital"]
CAL_CONSUMO_LH = {
    "lav":   [8, 25, 30, 25, 57, 23],
    "tina":  [75, 75, 75, 0, 0, 76],
    "lavaj": [57, 380, 475, 0, 228, 380],
    "freg":  [38, 76, 114, 76, 76, 76],
    "lavd":  [76, 106, 106, 0, 0, 106],
    "lavad": [76, 106, 106, 0, 0, 106],
    "reg":   [114, 570, 284, 114, 852, 284],
}
CAL_FACTOR_DEMANDA = [0.30, 0.30, 1.25, 0.30, 0.40, 0.25]       # coeficiente de consumo máximo
CAL_FACTOR_ALMACEN = [1.25, 0.90, 0.80, 2.00, 1.00, 0.60]       # capacidad del tanque / demanda máxima horaria
# calentadores de paso: (l/min a ΔT 25 °C, descripción, tipo de mueble del catálogo)
CAL_PASO = [(6.0, "1 servicio (≈6 l/min)", "cal_p"), (13.0, "2 servicios (≈11 a 13 l/min)", "cal_p2"),
            (16.0, "3 servicios (≈16 l/min)", "cal_p3"), (26.0, "alta capacidad (≈26 l/min)", None)]
TINACOS_L = [450, 600, 750, 1100, 1200, 1700, 2500, 5000, 10000]   # capacidades comerciales (L)
CISTERNAS_L = [1200, 2800, 5000, 10000]                             # prefabricadas (L); mayores, de concreto
HP_COMERCIALES = [0.5, 0.75, 1, 1.5, 2, 3, 5, 7.5, 10, 15, 20, 25, 30, 40, 50, 60, 75, 100]
FUENTES_BOMBA = ("hidro", "cisterna", "bomba")                     # fuentes con equipo de bombeo
ARREGLOS_BOMBA = ["Una bomba", "En paralelo", "En serie"]
CAL_DEPOSITO_L = [38, 57, 76, 114, 151, 190, 280, 380, 500]     # capacidades comerciales (L)
L_MIN_SERVICIO = 6.0


# ============================================================ ACCESORIOS ===
# Pérdida local hf = K·v²/2g (agua) o longitud equivalente Le = K·D/0.02 (gas). Valores típicos (Crane TP-410);
# se pueden cambiar en las propiedades de cada accesorio.
ACCESORIOS = {
    "v_comp":   {"nombre": "Válvula de compuerta", "abr": "VC", "K": 0.20},
    "v_esf":    {"nombre": "Válvula de esfera (bola)", "abr": "VE", "K": 0.05},
    "v_globo":  {"nombre": "Válvula de globo", "abr": "VG", "K": 10.0},
    "v_check":  {"nombre": "Válvula check (retención)", "abr": "CH", "K": 2.0},
    "v_ang":    {"nombre": "Válvula angular", "abr": "VA", "K": 5.0},
    "v_mar":    {"nombre": "Válvula de mariposa", "abr": "VM", "K": 0.90},
    "v_flot":   {"nombre": "Válvula de flotador", "abr": "VF", "K": 6.0},
    "v_red":    {"nombre": "Válvula reductora de presión", "abr": "VR", "K": 8.0},
    "medidor":  {"nombre": "Medidor de agua", "abr": "MD", "K": 7.0},
    "filtro":   {"nombre": "Filtro tipo Y", "abr": "FY", "K": 3.0},
    "codo90":   {"nombre": "Codo 90°", "abr": "C9", "K": 0.75},
    "codo45":   {"nombre": "Codo 45°", "abr": "C4", "K": 0.40},
    "tee":      {"nombre": "Tee (paso lateral)", "abr": "T", "K": 1.50},
    "llave_g":  {"nombre": "Llave de paso de gas", "abr": "LG", "K": 0.30},
    "bomba_rec": {"nombre": "Bomba de recirculación (agua caliente)", "abr": "BR", "K": 0.0, "bomba": True},
    "registro": {"nombre": "Registro sanitario", "abr": "R", "K": 0.0, "registro": True, "sis": ("san", "pluv")},
}


def accesorios_de(sis):
    """Accesorios que se pueden colocar en el sistema (el registro solo en desagüe)."""
    return [k for k, a in ACCESORIOS.items() if sis in a.get("sis", ("af", "ac", "gas", "pci"))]


# Registros: medidas interiores mínimas según la profundidad (Reglamento de Construcciones CDMX / NTC).
# (profundidad hasta en m, medida en cm)
REGISTRO_MEDIDAS = [(1.0, "40 × 60 cm"), (2.0, "50 × 70 cm"), (99.0, "60 × 80 cm")]


def medida_registro(prof):
    return next(m for h, m in REGISTRO_MEDIDAS if prof <= h + 1e-9)

# ======================================================= RECONOCIMIENTO DXF ===
# Capas: palabras (separadas por guion, espacio, punto o guion bajo) que indican el sistema. "ret" = retorno de AC.
CAPAS_DXF = [("ret", ("RET", "RETORNO", "RAC", "RECIRC")),
             ("ac", ("AC", "CALIENTE", "ACAL", "HOT")),
             ("af", ("AF", "FRIA", "AFRIA", "AGUA", "HID", "HIDRAULICA", "COLD")),
             ("san", ("SAN", "SANITARIA", "DREN", "DRENAJE", "NEGRAS", "DESAGUE", "JABONOSAS")),
             ("pluv", ("PLUV", "PLUVIAL", "LLUVIA")),
             ("gas", ("GAS", "LP", "GN")),
             ("pci", ("PCI", "INCENDIO", "CI", "HIDRANTE", "CONTRAINCENDIO"))]
# Bloques: (destino, palabras). Destino "m:<mueble>", "a:<accesorio>", "f:<sis>:<fuente>" o "r" (regulador).
BLOQUES_DXF = [
    ("c", ("SUBIDA", "BAJADA", "SUBE", "BAJA", "COLUMNA", "SAF", "SAC", "BAF", "BAC", "BAN", "BAP", "RISER")),
    ("m:wc_f", ("WCF", "FLUXOMETRO", "WC-F", "INODORO-F")), ("m:ming_f", ("MINGF", "MING-F")),
    ("m:ming_l", ("MING", "MINGITORIO", "URINAL")), ("m:wc_t", ("WC", "INODORO", "EXCUSADO", "SANITARIO", "TOILET")),
    ("m:lav", ("LAV", "LAVABO", "LAVAMANOS", "OVALIN", "SINK-BATH")), ("m:reg", ("REG", "REGADERA", "DUCHA", "SHOWER")),
    ("m:tina", ("TINA", "BANERA", "BATHTUB", "JACUZZI")), ("m:freg", ("FREG", "FREGADERO", "TARJA", "SINK")),
    ("m:lavd", ("LAVADERO",)), ("m:lavad", ("LAVADORA", "WASHER")), ("m:lavaj", ("LAVAVAJILLAS", "LAVALOZA")),
    ("m:beb", ("BEBEDERO",)), ("m:llave", ("LLAVE-JARDIN", "LLAVEJARDIN", "NARIZ", "MANGUERA")),
    ("m:col", ("COL", "COLADERA", "COLADERA-PISO", "DRAIN")), ("m:col_pl", ("COLPL", "COLADERA-PLUVIAL", "BAP")),
    ("m:cal_p", ("CALENTADOR-PASO", "CAL-PASO", "BOILER-PASO", "CALP")),
    ("m:cal_d", ("CALENTADOR", "BOILER", "CALENTADOR-DEPOSITO", "CALD")),
    ("m:estufa", ("ESTUFA", "STOVE")), ("m:secad", ("SECADORA", "DRYER")), ("m:hidr", ("HIDRANTE", "GABINETE")),
    ("a:v_comp", ("VC", "COMPUERTA", "VALV-COMP", "GATE")), ("a:v_esf", ("VE", "ESFERA", "BOLA", "BALL")),
    ("a:v_globo", ("VG", "GLOBO", "GLOBE")), ("a:v_check", ("CHECK", "RETENCION", "VCH")),
    ("a:v_ang", ("ANGULAR",)), ("a:v_mar", ("MARIPOSA", "BUTTERFLY")), ("a:v_flot", ("FLOTADOR",)),
    ("a:v_red", ("REDUCTORA", "VRP")), ("a:medidor", ("MEDIDOR", "METER")), ("a:filtro", ("FILTRO",)),
    ("a:llave_g", ("LLAVE-GAS", "LLAVEGAS")), ("a:v_comp", ("VALVULA", "VALV", "LLAVE")),
    ("f:af:tinaco", ("TINACO", "TANQUE-ELEVADO")), ("f:af:hidro", ("HIDRONEUMATICO", "BOMBA", "PUMP")),
    ("f:af:toma", ("TOMA", "TOMA-MUNICIPAL")), ("f:san:descarga", ("DESCARGA", "RED-MUNICIPAL", "ACOMETIDA")),
    ("f:san:carcamo", ("CARCAMO", "CARCAMO-BOMBEO")), ("a:registro", ("REGISTRO", "REG")),
    ("f:gas:tanque", ("TANQUE-GAS", "TANQUE-ESTACIONARIO", "CILINDRO")), ("f:pci:bomba", ("BOMBA-PCI", "BOMBA-CI")),
    ("r", ("REGULADOR",)),
]


def _tokens(nombre):
    import re
    import unicodedata
    t = unicodedata.normalize("NFKD", nombre).encode("ascii", "ignore").decode().upper()
    partes = [p for p in re.split(r"[^A-Z0-9]+", t) if p]
    return partes, "-".join(partes)


def adivinar_capa(nombre):
    """Sistema de una capa por su nombre ('ret' = retorno de agua caliente) o None."""
    partes, junto = _tokens(nombre)
    for sis, palabras in CAPAS_DXF:
        if any(p in partes or ("-" in p and p in junto) for p in palabras):
            return sis
    return None


def adivinar_bloque(nombre):
    """Destino de un bloque ('m:<mueble>', 'a:<accesorio>', 'f:<sis>:<fuente>', 'r') o None."""
    partes, junto = _tokens(nombre)
    flux = any(p.startswith("FLUX") for p in partes)
    if flux and any(p.startswith("MING") for p in partes):
        return "m:ming_f"
    if flux and any(p in ("WC", "INODORO", "EXCUSADO") for p in partes):
        return "m:wc_f"
    for destino, palabras in BLOQUES_DXF:
        if any(p in partes or ("-" in p and p in junto) or p == junto for p in palabras):
            return destino
    return None


def nombre_destino(destino):
    if not destino:
        return "Ignorar"
    if destino == "r":
        return "Regulador de gas"
    if destino == "c":
        return "Subida / bajada (columna)"
    tipo, _, resto = destino.partition(":")
    if tipo == "m":
        return "Mueble: " + MUEBLES[resto]["nombre"]
    if tipo == "a":
        return "Accesorio: " + ACCESORIOS[resto]["nombre"]
    sis, _, f = resto.partition(":")
    return f"Fuente {SISTEMAS[sis]['corto']}: " + next(x[1] for x in FUENTES[sis] if x[0] == f)


def destinos_bloque():
    d = [None] + [f"m:{k}" for k in MUEBLES] + [f"a:{k}" for k in ACCESORIOS]
    d += [f"f:{s}:{f[0]}" for s in FUENTES for f in FUENTES[s]] + ["r", "c"]
    return d


# prefijos de nombre de columna → sistema
PREFIJOS_COLUMNA = [("SAF", "af"), ("BAF", "af"), ("SAC", "ac"), ("BAC", "ac"), ("BAN", "san"), ("SAN", "san"),
                    ("BAP", "pluv"), ("SG", "gas"), ("BG", "gas"), ("SCI", "pci"), ("BCI", "pci"),
                    ("STAF", "af"), ("BTAF", "af"), ("STAC", "ac"), ("BTAC", "ac"), ("BAJ", "san"), ("TV", "san")]


# unidades del almacenamiento según el uso (alm_uso): (usuarios, dotación)
ALM_USOS = [("habitantes", "l/hab/día"), ("m² de comercio", "l/m²/día"), ("personas", "l/persona/día"),
            ("usuarios", "l/usuario/día")]


def alm_unidades(P):
    i = int(round(float(P.get("alm_uso", 0) or 0)))
    return ALM_USOS[min(max(i, 0), len(ALM_USOS) - 1)]
