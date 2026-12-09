#!/usr/bin/env python3
"""Genera ihs/src/46_criterios.lsp (tabla de criterios de cálculo) a partir de motor/catalogos.py.
Correr después de agregar o cambiar un parámetro en PARAMETROS / ETIQUETAS_PARAM."""
import os, sys
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(base, 'motor'))
import catalogos as K  # noqa: E402

# los que ya se fijan desde IHSCONFIG, la zona de cálculo o el dibujo (no van en la ventana de criterios)
FUERA = {"u_pres", "cal_edificio", "alm_usuarios", "alm_dotacion", "alm_uso", "alm_extra", "alm_dias",
         "pmin_proy", "gas_tipo", "gas_medidor", "gas_metodo_baja", "lluvia_i", "gas_leq"}
EXTRA = {"norma": "Norma (0 práctica general, 1 INIFED, 2 NTC CDMX)",
         "friccion_agua": "Fricción en agua (0 Darcy-Weisbach, 1 Manning)"}
INIFED = ("vmax_flux", "n_agua", "p_reductora", "l_retorno", "vent_extra", "area_construida")
P = K.PARAMETROS
GRUPOS = [
    ("Agua", ["norma", "friccion_agua"] + [k for k in P if (k.split("_")[0] in ("vmax", "ploc", "di", "nu", "dp"))
                                            and k not in INIFED]),
    ("Normativa (INIFED, NTC CDMX) y avisos", list(INIFED)),
    ("Almacenamiento y bombeo", [k for k in P if k.startswith(("alm_", "bomba_")) or k == "vv_q_min"]),
    ("Calentador", ["cal_servicios", "cal_dT_paso", "cal_dT_dep", "cal_eficiencia"]),
    ("Retorno de agua caliente", [k for k in P if k.startswith("ret_")]),
    ("Alturas de tubería", [k for k in P if k.startswith("h_")]),
    ("Sanitario y pluvial", [k for k in P if k.split("_")[0] in ("pend", "lluvia", "pluv", "reg", "car")]),
    ("Gas", [k for k in P if k.startswith("gas_") or k == "pole_C"]),
    ("Colores en el plano", [k for k in P if k.startswith("ver_")]),
]
SUST = {"⁵": "^5", "≥": ">=", "≤": "<=", "→": "->", "Ø": "Ø"}

def txt(s):
    for a, b in SUST.items(): s = s.replace(a, b)
    s.encode('cp1252')
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

def num(v):
    v = float(v)
    s = repr(v)
    if 'e' in s:
        m, e = s.split('e'); s = f"{float(m)}e{int(e)}"
    return s

vistos, lineas = set(), []
for g, claves in GRUPOS:
    items = []
    for k in claves:
        if k in FUERA or k in vistos or k not in P: continue
        vistos.add(k)
        items.append(f"     ({txt(k)} {txt(EXTRA.get(k) or K.ETIQUETAS_PARAM.get(k, k))} {num(P[k])})")
    if items:
        lineas.append(f"    ({txt(g)}\n" + "\n".join(items) + ")")
faltan = [k for k in P if k not in FUERA and k not in vistos]
if faltan: sys.exit(f"Parámetros sin grupo: {faltan}")
out = f''';;; ===========================================================================
;;;  CRITERIOS DE CÁLCULO (IHSCRITERIOS, también desde IHSCONFIG)
;;;   Archivo GENERADO por tools/gen_criterios.py desde motor/catalogos.py: no editar a mano.
;;;   Cada criterio cambiado se guarda en el dibujo como «P:clave» y se manda al motor en «parametros».
;;; ===========================================================================
(setq *ihs-criterios*
  (list
{chr(10).join(l.replace("    (", "    (list ", 1).replace("     (", "     (list ") for l in lineas)}))
'''
open(os.path.join(base, 'src', '46_criterios.lsp'), 'w', encoding='utf-8').write(out)
print(f"{len(vistos)} criterios en {len(lineas)} grupos")
