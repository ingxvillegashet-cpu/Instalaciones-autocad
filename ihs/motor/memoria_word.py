# -*- coding: utf-8 -*-
"""Memoria de cálculo en Word (.docx) de las instalaciones, lista para anexarse a la memoria general."""
import datetime
import io

from docx import Document

from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Pt, RGBColor

import catalogos as K
import calculos as C
import render

AZUL = RGBColor(0x2F, 0x5D, 0x7C)
GRIS = RGBColor(0x5B, 0x64, 0x70)
VERDE = RGBColor(0x2E, 0x7D, 0x4F)
ROJO = RGBColor(0xC2, 0x3B, 0x22)
FUENTE = "Arial"


def _documento():
    doc = Document()
    sec = doc.sections[0]
    sec.page_width, sec.page_height = Cm(21.59), Cm(27.94)
    for m in ("left_margin", "right_margin"):
        setattr(sec, m, Cm(2.0))
    sec.top_margin = sec.bottom_margin = Cm(2.0)
    st = doc.styles["Normal"]
    st.font.name = FUENTE
    st.font.size = Pt(10)
    st.element.rPr.rFonts.set(qn("w:eastAsia"), FUENTE)
    st.paragraph_format.space_after = Pt(4)
    for nivel, tam in ((1, 14), (2, 12), (3, 11)):
        h = doc.styles[f"Heading {nivel}"]
        h.font.name = FUENTE
        h.font.size = Pt(tam)
        h.font.bold = True
        h.font.color.rgb = AZUL
        h.element.rPr.rFonts.set(qn("w:eastAsia"), FUENTE)
        h.paragraph_format.space_before = Pt(12 if nivel == 1 else 8)
        h.paragraph_format.space_after = Pt(4)
    return doc


def _sombrear(celda, color):
    tcPr = celda._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:val"), "clear")
    shd.set(qn("w:color"), "auto")
    shd.set(qn("w:fill"), color)
    tcPr.append(shd)


def _memoria_equipos(doc, b, P):
    """Equipo colocado, curva del sistema, bombas del catálogo con su punto de operación y tanque precargado."""
    import equipos as E
    if b.get("hp_col"):
        ok = b.get("hp_com") is not None and b["hp_col"] + 1e-6 >= b["hp_com"]
        doc.add_paragraph(f"Equipo colocado en el plano: {b['hp_col']:g} HP por bomba → "
                          f"{'cumple' if ok else 'NO cumple (se requieren ' + format(b['hp_com'] or 0, 'g') + ' HP)'}.")
    if b.get("hf") is not None:
        doc.add_paragraph(
            f"Curva del sistema por bomba: H(Q) = {b['Hs']:.1f} m (desnivel, presión mínima y succión) + "
            f"{b['hf']:.1f} m de pérdidas a {b['q1'] * 60:.0f} l/min, que crecen con Q². El punto de operación de "
            f"cada bomba es donde su curva cruza la del sistema.")
    sel = b.get("seleccion") or []
    if sel:
        filas = [[f"{x['marca']} {x['modelo']}".strip(), f"{x['hp']:g}", f"{x['q_op'] * 60:.0f}",
                  f"{x['h_op']:.1f}", f"{x['h_diseno']:.1f}" if x.get("h_diseno") else "no llega",
                  (f"{x['eta']:.0f}" if x.get("eta") is not None else
                   f"~{x['eta_impl']:.0f} †" if x.get("eta_impl") else "—") + (" *" if x["fuera"] else "")]
                 for x in sel]
        _tabla(doc, ["Bomba del catálogo", "HP", "Q operación (l/min)", "H operación (m)",
                     f"H a {b['q1'] * 60:.0f} l/min (m)", "η (%)"], filas)
        if any(x["fuera"] for x in sel):
            doc.add_paragraph("* Opera al final de su curva: revise con el fabricante.")
        if sel[0].get("forzada"):
            doc.add_paragraph(f"La primera es la bomba especificada en el proyecto ({sel[0]['marca']} {sel[0]['modelo']}); "
                              + ("NO da el gasto y la carga requeridos." if sel[0].get("corta") is not None else
                                 "no es de las más ajustadas, pero cumple.") + " Las demás son alternativas del catálogo.")
        if any(x.get("eta") is None and x.get("eta_impl") for x in sel):
            doc.add_paragraph("† Eficiencia implícita = potencia hidráulica en el punto de operación (Q·H/76) entre los HP "
                              "nominales de la ficha. Arriba de 80 % la potencia de la ficha es dudosa para ese punto: "
                              "confírmela con el fabricante.")
        doc.add_paragraph("La primera bomba de la tabla es la del proyecto (la que se escogió en el plano o la más "
                          "ajustada); las demás también cumplen.")
        try:
            buf = io.BytesIO(E.grafica(b))
            doc.add_picture(buf, width=Cm(16))
        except Exception:
            pass
    else:
        doc.add_paragraph(f"Ninguna bomba del catálogo da {b['q1'] * 60:.0f} l/min a {b['h1']:.1f} m en un punto "
                          f"razonable de su curva. Agregue fichas técnicas en catalogo_bombas.csv.")
    t = b.get("tanque")
    if t and t.get("v_total"):
        tq = t.get("tanque")
        doc.add_paragraph(
            f"Tanque hidroneumático precargado: con {P.get('bomba_arranques', 20):g} arranques por hora el ciclo más "
            f"corto es {t['tc_min']:.1f} min; volumen útil = Q·Tc/4 = {t['v_util']:.0f} L. Precarga "
            f"{K.fmt_p(t['precarga'], P)} (2 m abajo del arranque); factor de extracción {t['factor']:.2f}; volumen "
            f"total {t['v_total']:.0f} L ({t['v_total'] / E.GAL:.0f} gal)" +
            (f" → {t['n_tanques']} × " if tq and t['n_tanques'] > 1 else " → " if tq else ".") +
            (f"{tq['marca']} {tq['modelo']} ({tq['galones']:g} gal)." if tq else ""))
        if tq and tq.get("precarga"):
            doc.add_paragraph(f"El tanque viene precargado de fábrica a {tq['precarga']:g} bar "
                              f"({tq['precarga'] * 10.2:.1f} m); ajústelo a {t['precarga']:.1f} m al instalar.")
    hf = b.get("conjunto")
    if hf:
        doc.add_paragraph(
            f"Equipo armado equivalente: {hf['marca']} {hf['modelo']} (misma bomba, tanque de {hf['tanque_l']:g} L, "
            f"presóstato {hf['presion']} psi, {hf['q_max']:g} l/min máx., {hf['elevacion']}). Si se usa, revise que el "
            f"presóstato dé el arranque calculado ({b['p_arranque']:.1f} m = {b['p_arranque'] / 0.703:.0f} psi).")
    _memoria_control(doc, b, P)


def _memoria_control(doc, b, P):
    import equipos as E
    c = b.get("ctl") or {}
    if c.get("tipo") == "easy":
        doc.add_paragraph(
            "Control electrónico de presión y flujo (tipo Pedrollo EASYPRESS) en lugar de tanque hidroneumático: "
            "arranca la bomba cuando la presión baja de la de arranque al abrir una llave y la para cuando el flujo baja "
            "de unos 2 l/min. No se dimensiona tanque por arranques; se recomienda un vaso de expansión chico.")
        if c.get("p_arranque_bar"):
            doc.add_paragraph(
                f"El mueble más alto está {b.get('alt_usuario', 0):.1f} m arriba del equipo → versión de arranque "
                f"{c['p_arranque_bar']:g} bar (hasta {c['altura_max']:g} m sobre el equipo). Límites del control: "
                f"{E.EASY_QMAX:g} l/min, bombas monofásicas de hasta {E.EASY_HPMAX:g} HP, 10 bar.")
        if c.get("nombre"):
            doc.add_paragraph(f"Equipo: {c['nombre']}.")
    elif c.get("tipo") == "vv":
        doc.add_paragraph(
            f"Presión constante con variador de frecuencia: la presión en la descarga se mantiene en "
            f"{c['h_ajuste']:.1f} m (ajuste) y la bomba cambia de velocidad según la demanda, sobre la línea "
            f"H = {c['h1']:.1f} m (ajuste + succión). Velocidad por leyes de afinidad: Q ∝ n, H ∝ n², P ∝ n³.")
        if c.get("s_d"):
            doc.add_paragraph(
                f"A gasto de diseño ({b['q1'] * 60:.0f} l/min) trabaja a {c['s_d'] * 100:.0f} % de la velocidad "
                f"({c['f_d']:.0f} Hz) y ~{c['hp_d']:.2f} HP; a gasto mínimo ({c['q_min']:g} l/min, un mueble) a "
                f"{c['s_min'] * 100:.0f} % ({c['f_min']:.0f} Hz).")
        tq = c.get("tanque")
        if "v_tanque" not in c:                # no hubo bomba del catálogo para este equipo
            doc.add_paragraph("No hay bomba del catálogo que dé el gasto y la carga con variador: no se calculan "
                              "velocidades ni tanque.")
            return
        doc.add_paragraph(
            f"Tanque de membrana chico para cubrir consumos pequeños y fugas sin arrancar la bomba: ~{c['v_tanque']:.0f} L "
            f"(orientativo, 10 % del gasto máximo en l/min; use el que indique el fabricante del variador)" +
            (f" → {tq['marca']} {tq['modelo']}" if tq else "") + f", precarga 0.7 × ajuste = {c['precarga']:.1f} m.")
        if c.get("nombre"):
            doc.add_paragraph(f"Equipo: {c['nombre']}.")
    for a in c.get("avisos", []):
        doc.add_paragraph(f"Aviso: {a}")


def _tabla(doc, encabezado, filas, tam=8, malas=()):
    t = doc.add_table(rows=1, cols=len(encabezado))
    t.style = "Table Grid"
    t.alignment = WD_TABLE_ALIGNMENT.CENTER
    for j, h in enumerate(encabezado):
        c = t.rows[0].cells[j]
        c.text = ""
        r = c.paragraphs[0].add_run(str(h))
        r.bold = True
        r.font.size = Pt(tam)
        r.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
        _sombrear(c, "2F5D7C")
    trPr = t.rows[0]._tr.get_or_add_trPr()
    th = OxmlElement("w:tblHeader")
    th.set(qn("w:val"), "true")
    trPr.append(th)
    for i, fila in enumerate(filas):
        cells = t.add_row().cells
        for j, v in enumerate(fila):
            cells[j].text = ""
            r = cells[j].paragraphs[0].add_run(str(v))
            r.font.size = Pt(tam)
            if i in malas:
                r.font.color.rgb = ROJO
            if i % 2:
                _sombrear(cells[j], "F2F5F8")
    doc.add_paragraph()
    return t


def _parrafo(doc, texto, color=None, negrita=False, tam=10):
    p = doc.add_paragraph()
    r = p.add_run(texto)
    r.bold = negrita
    r.font.size = Pt(tam)
    if color:
        r.font.color.rgb = color
    return p


def _estado(doc, res):
    if not res.get("calculado", True):
        return
    ok = res["ok"]
    ne = sum(1 for t, _ in res.get("mensajes", []) if t == "error")
    motivo = f"NO CUMPLE ({ne} error{'es' if ne > 1 else ''}: vea los mensajes al final de esta sección) · " if ne \
        else "NO CUMPLE · "
    _parrafo(doc, ("CUMPLE · " if ok else motivo) + res["resumen"], VERDE if ok else ROJO, True)


def _mensajes(doc, res):
    for tipo, txt in res["mensajes"]:
        if tipo == "info":
            continue
        _parrafo(doc, f"{tipo.capitalize()}: {txt}", ROJO if tipo == "error" else GRIS, tam=9)


def _niveles_de(pr, sistemas):
    usados = set()
    for n in pr.d["nodos"]:
        if n["sis"] in sistemas:
            usados.add(n["nivel"])
    return [n for n in pr.niveles_ordenados() if n["id"] in usados]


def _planos(doc, pr, res, sistemas, titulo):
    cache = {}
    for niv in _niveles_de(pr, sistemas):
        img = render.imagen_nivel(pr, niv["id"], sistemas, res, cache=cache)
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        buf.seek(0)
        doc.add_picture(buf, width=Cm(17))
        doc.paragraphs[-1].alignment = WD_ALIGN_PARAGRAPH.CENTER
        cap = doc.add_paragraph(f"{titulo} · {niv['nombre']} (N {niv['elev']:+.2f} m)")
        cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
        cap.runs[0].font.size = Pt(9)
        cap.runs[0].font.color.rgb = GRIS


def _nivel_tramo(pr, tid):
    t = pr.tra[tid]
    a, b = pr.nod[t["a"]], pr.nod[t["b"]]
    if a["nivel"] == b["nivel"]:
        return pr.niv[a["nivel"]]["nombre"]
    return f"{pr.niv[a['nivel']]['nombre']}–{pr.niv[b['nivel']]['nombre']}"


def _orden(d):
    return sorted(d.items(), key=lambda kv: int("".join(ch for ch in kv[0] if ch.isdigit()) or 0))


def _seccion_agua(doc, pr, res, sis, num):
    P = pr.P
    r = res[sis]
    doc.add_heading(f"{num}. {K.SISTEMAS[sis]['nombre']}", 1)
    _estado(doc, r)
    if sis == "pci":
        doc.add_paragraph("Gasto de diseño: suma de los gastos de los hidrantes que operan simultáneamente. "
                          f"Velocidad máxima {P['vmax_pci']:g} m/s; pérdidas locales {P['ploc_pci']:g} % de la "
                          "fricción.")
    elif K.norma(P) == 1:
        doc.add_paragraph("Criterios de INIFED, Normas y Especificaciones Vol. 5 Tomo II Instalaciones "
                          "Hidrosanitarias (revisión 2014): unidades de consumo de la tabla 2.2 y máximo consumo "
                          "probable de las tablas 2.3 (muebles sin fluxómetro) y 2.4 (con fluxómetro); en ramales "
                          "con pocos muebles se limita a la suma de los gastos propios. Presión mínima de servicio "
                          "0.20 kg/cm² (0.7 kg/cm² con fluxómetro).")
        doc.add_paragraph(f"Velocidad máxima {P['vmax_' + sis]:g} m/s ({P['vmax_flux']:g} m/s en tramos que "
                          f"alimentan fluxómetros); pérdidas locales {P['ploc_' + sis]:g} % de la fricción; "
                          f"diámetro interior mínimo {P['di_min']:g} mm.")
    elif K.norma(P) == 2:
        doc.add_paragraph("Criterios de las Normas Técnicas Complementarias para el Diseño y Ejecución de Obras e "
                          "Instalaciones Hidráulicas (CDMX), sección 2.6: unidades mueble de la tabla 2-14 "
                          "acumuladas desde el punto más alejado y convertidas a gasto con el diagrama de Hunter; "
                          "cargas mínimas de trabajo de la tabla 2-15.")
        doc.add_paragraph(f"Velocidad máxima {P['vmax_' + sis]:g} m/s; pérdidas locales "
                          f"{P['ploc_' + sis]:g} % de la fricción; diámetro interior mínimo {P['di_min']:g} mm.")
    else:
        doc.add_paragraph("Gasto probable por el método de Hunter: las unidades mueble acumuladas aguas abajo de "
                          "cada tramo se convierten a gasto con la curva de muebles de tanque o de fluxómetro; en "
                          "ramales con pocos muebles se limita a la suma de los gastos propios.")
        doc.add_paragraph(f"Velocidad máxima {P['vmax_' + sis]:g} m/s; pérdidas locales "
                          f"{P['ploc_' + sis]:g} % de la fricción; diámetro interior mínimo {P['di_min']:g} mm.")
    if P.get("friccion_agua", 0) >= 0.5 and sis != "pci":
        doc.add_paragraph(f"Pérdidas por fricción con Manning (INIFED 2.7)  hf = 10.293·n²·L·Q²/d^(16/3), con Q en "
                          f"m³/s, d en m y n = {P['n_agua']:g}.")
    else:
        doc.add_paragraph("Pérdidas por fricción: Darcy-Weisbach  hf = f·(L/D)·v²/2g, con f de Swamee-Jain  "
                          "f = 0.25 / [log10(ε/3.7D + 5.74/Re^0.9)]²  y la rugosidad ε del fabricante.")
    filas, malas = [], []
    for i, (tid, x) in enumerate(_orden(r["tramos"])):
        filas.append((tid, f"{x['de']}–{x['a']}", _nivel_tramo(pr, tid), f"{x['L']:.2f}",
                      f"{x['um']:.2f}" if sis != "pci" else "—",
                      f"{x['Q']:.3f}", K.MATERIALES[x["mat"]]["nombre"], x["diam"], f"{x['di']:.1f}",
                      f"{x['v']:.2f}", f"{x['hf']:.3f}", K.fmt_p(x["p_fin"], P, unidad=False)))
        if not x["ok"]:
            malas.append(i)
    if filas:
        _tabla(doc, ("Tramo", "Nodos", "Nivel", "L (m)", "UM", "Q (l/s)", "Material", "Diámetro", "di (mm)", "v (m/s)",
                     "hf (m)", f"P ({K.unidad_pres(P)[0]})"), filas, tam=7, malas=malas)
    filas, malas = [], []
    for nid, x in r["nodos"].items():
        if x.get("pmin") is None:
            continue
        filas.append((x["nombre"], pr.niv[pr.nod[nid]["nivel"]]["nombre"], K.fmt_p(x["p"], P, unidad=False),
                      K.fmt_p(x["pmin"], P, unidad=False),
                      "Cumple" if x["ok"] else "No cumple"))
        if not x["ok"]:
            malas.append(len(filas) - 1)
    if filas:
        doc.add_heading("Presión en muebles", 3)
        u = K.unidad_pres(P)[0]
        if float(P.get("pmin_proy", 0) or 0) > 0 and sis in ("af", "ac"):
            doc.add_paragraph(f"Presión mínima de proyecto en muebles: {K.fmt_p(float(P['pmin_proy']), P)} "
                              f"(requisito del proyecto). En cada mueble se usa la mayor entre esta y la mínima "
                              f"del mueble; el equipo de bombeo se dimensiona para darla en el más desfavorable.")
        _tabla(doc, ("Mueble", "Nivel", f"P disponible ({u})", f"P mínima ({u})", "Estado"), filas, malas=malas)
    a = r.get("almacenamiento")
    if a and ("tinaco_L" in a or "cisterna_L" in a):
        doc.add_heading("Almacenamiento", 3)
        uu, ud = K.alm_unidades(P)
        base = (f"Consumo diario = {P['alm_usuarios']:g} {uu} × {P['alm_dotacion']:g} {ud} = "
                f"{a['diaria_L']:.0f} L. ")
        if "tinaco_L" in a:
            doc.add_paragraph(base + f"Tinaco por gravedad con reserva de {P['alm_dias_tinaco']:g} día(s): "
                              f"{a['tinaco_L']:.0f} L → " +
                              (f"{a['tinaco_com']} L comercial." if a["tinaco_com"] else "varios tinacos."))
        else:
            ex = a.get("extra_L", 0) or 0
            if ex:
                base += (f"La misma cisterna abastece otras zonas con {ex:.0f} L/día: consumo total "
                         f"{a['diaria_L'] + ex:.0f} L/día. ")
            doc.add_paragraph(base + f"Cisterna con reserva de {P['alm_dias']:g} días: {a['cisterna_L']:.0f} L" +
                              (f" más {a['incendio_L']:.0f} L de reserva exclusiva contra incendio (5 l/m² "
                               f"construido, mínimo 20 000 L)" if a["incendio_L"] else "") +
                              f"; total {a['total_L'] / 1000:.2f} m³ → " +
                              (f"{a['cisterna_com']} L prefabricada." if a["cisterna_com"]
                               else "cisterna de concreto, dimensiones a proyecto."))
    b = r.get("bombeo")
    if b:
        doc.add_heading("Equipo de bombeo", 3)
        arr = ["una bomba", f"{b['n']} bombas en paralelo (cada una lleva Q/{b['n']} con la carga total)",
               f"{b['n']} bombas en serie (cada una da CDT/{b['n']} con el gasto total)"][b["arreglo"]]
        doc.add_paragraph(
            f"Gasto de diseño Q = {b['Q']:.2f} l/s ({b['Q'] * 60:.0f} l/min). Carga necesaria en la descarga para "
            f"que el mueble más desfavorable tenga su presión mínima: {K.fmt_p(b['H_desc'], P)}; más "
            f"{b['succ']:.1f} m de succión: CDT = {b['CDT']:.1f} m. Arreglo: {arr}" +
            (f", más {b['reserva']} de reserva" if b["reserva"] else "") +
            f". Potencia por bomba P = Q·H / (76·η) = {b['q1']:.2f} × {b['h1']:.1f} / (76 × {b['eta'] / 100:.2f}) = "
            f"{b['hp']:.2f} HP → {b['hp_com'] or 'más de 100'} HP comercial." +
            (f" Hidroneumático: presión de arranque {K.fmt_p(b['p_arranque'], P)}, de paro "
             f"{K.fmt_p(b['p_paro'], P)}." if "p_arranque" in b else ""))
        _memoria_equipos(doc, b, P)
    cals = r.get("calentadores") or ([(None, r["calentador"])] if r.get("calentador") else [])
    for rz, c in cals:
        donde = f" en {pr.niv[pr.nod[rz]['nivel']]['nombre']}" if rz and len(cals) > 1 and rz in pr.nod else ""
        mc = pr.mue.get(pr.nod[rz].get("mueble")) if rz and rz in pr.nod else None
        if mc and mc.get("_id"):
            donde = f" {mc['_id']}" + donde
        doc.add_heading("Calentador" + donde, 3)
        if c.get("colocado"):
            doc.add_paragraph(f"Calentador colocado en el plano: {c['colocado']}.")
        if c.get("sugerido"):
            doc.add_paragraph(f"Modelo comercial sugerido: {c['sugerido']}.")
        if c.get("sugerido_electrico"):
            doc.add_paragraph(f"Opción eléctrica equivalente: {c['sugerido_electrico']}.")
        doc.add_paragraph(f"De paso: {c['servicios']} servicio(s) simultáneo(s) de {K.L_MIN_SERVICIO:g} l/min = "
                          f"{c['q_paso']:.0f} l/min con incremento de {P['cal_dT_paso']:g} °C → "
                          f"{c['paso'] or 'varios calentadores en paralelo'}; potencia {c['kw_paso']:.1f} kW, "
                          f"consumo de gas L.P. {c['gas_paso']:.2f} m³/h (eficiencia {P['cal_eficiencia']:g} %). "
                          f"Como referencia, el gasto probable de agua caliente es {c['q_hunter_lmin']:.0f} l/min.")
        doc.add_paragraph(f"De depósito ({c['edificio']}, INIFED tabla 2.6): suma de consumos {c['suma_lh']:.0f} l/h "
                          f"de {c['muebles']} muebles; demanda máxima horaria {c['demanda_lh']:.0f} l/h; capacidad "
                          f"del tanque {c['tanque_L']:.0f} L → "
                          f"{str(c['tanque_com']) + ' L comercial' if c['tanque_com'] else 'varios tanques'}; "
                          f"recuperación {c['demanda_lh']:.0f} l/h con incremento de {P['cal_dT_dep']:g} °C = "
                          f"{c['kw_dep']:.1f} kW ({c['gas_dep']:.2f} m³/h de gas L.P.).")
    lista = r.get("retornos") or ([(None, r["retorno"])] if r.get("retorno") else [])
    for _rz, rt in lista:
        doc.add_heading("Retorno de agua caliente" + (f" – {rt['calentador_ref']}" if len(lista) > 1 and
                                                       rt.get("calentador_ref") else ""), 3)
        doc.add_paragraph(f"Pérdida de calor de la red de ida ({'aislada' if P['ret_aislado'] >= 0.5 else 'sin aislar'}"
                          f", agua a {P['ret_T_agua']:g} °C, ambiente {P['ret_T_amb']:g} °C): {rt['perdida_W']:.0f} W. "
                          f"Gasto de recirculación Q = pérdida / (ρ·cp·ΔT) con ΔT = {P['ret_dT']:g} °C: "
                          f"{rt['Q_lmin']:.1f} l/min (mínimo {P['ret_q_min']:g} l/min). Bomba de recirculación"
                          f"{' (BR en el plano)' if rt.get('bombas') else ''}: "
                          f"{rt['Q_lmin']:.1f} l/min a {rt['H']:.1f} m (ida {rt['hf_ida']:.2f} m + retorno "
                          f"{rt['hf_ret']:.2f} m{' de la rama más desfavorable' if len(rt.get('ramas', [])) > 1 else ''} + {P['ret_h_extra']:g} m de válvulas), potencia aprox. "
                          f"{rt['potencia_W']:.0f} W.")
        if rt.get("seleccion"):
            x = rt["seleccion"][0]
            w = f"{x['w']:.0f} W" if x["w"] < 1e5 else (f"{x['hp']:g} HP" if x["hp"] else "")
            doc.add_paragraph(f"Bomba de recirculación sugerida: {x['marca']} {x['modelo']}"
                              f"{' (' + w + ')' if w else ''}, que opera a {x['q_op'] * 60:.1f} l/min y "
                              f"{x['h_op']:.1f} m. Otras que cumplen: "
                              + (", ".join(f"{y['marca']} {y['modelo']}" for y in rt["seleccion"][1:4]) or "ninguna")
                              + ".")
        if len(rt.get("ramas", [])) > 1:
            doc.add_paragraph("El retorno tiene varias ramas: el gasto de recirculación se reparte según la pérdida "
                              "de calor de la red de ida que recircula cada una, los gastos se suman donde las ramas "
                              "se juntan y la carga de la bomba es la de la rama más desfavorable. Cada rama lleva "
                              "válvula de balanceo ajustada a su gasto.")
            _tabla(doc, ("Rama (inicio)", "Pérdida (W)", "Q (l/min)", "hf ida (m)", "hf retorno (m)", "Carga (m)"),
                   [(r.get("nombre", r["inicio"]), f"{r['perdida_W']:.0f}", f"{r['Q_lmin']:.2f}", f"{r['hf_ida']:.2f}",
                     f"{r['hf_ret']:.2f}", f"{r['h']:.2f}") for r in rt["ramas"]])
        _tabla(doc, ("Tramo", "L (m)", "Diámetro", "Q (l/min)", "v (m/s)", "hf (m)"),
               [(tid, f"{x['L']:.2f}", x["diam"], f"{x.get('Q', rt['Q_lps']) * 60:.2f}", f"{x['v']:.2f}",
                 f"{x['hf']:.3f}") for tid, x in _orden(rt["tramos"])])
    _mensajes(doc, r)
    _planos(doc, pr, res, [sis], K.SISTEMAS[sis]["nombre"])


def _seccion_desague(doc, pr, res, sis, num):
    P = pr.P
    r = res[sis]
    doc.add_heading(f"{num}. {K.SISTEMAS[sis]['nombre']}", 1)
    _estado(doc, r)
    if sis == "san":
        doc.add_paragraph(f"Diámetros por unidades de descarga acumuladas: ramales y colectores según su pendiente "
                          f"(por omisión {P['pend_san']:g} %), bajadas por capacidad de columna. El diámetro no "
                          f"disminuye en el sentido del flujo y respeta el mínimo de cada mueble.")
        if K.norma(P) == 1:
            doc.add_paragraph("Criterios de INIFED Vol. 5 Tomo II (2014): unidades de descarga y conexión mínima "
                              "de la tabla 3.1; ramales y bajadas de la tabla 3.3 (1 a 3 plantas) o 3.4 (más de 3 "
                              "plantas); ventilación de la tabla 3.5, nunca menor que la mitad del diámetro de la "
                              "bajada.")
        enc = ("Tramo", "Nivel", "L (m)", "UD", "Diámetro", "Pend. (%)", "Capacidad (UD)", "Uso (%)", "v lleno (m/s)")
    else:
        doc.add_paragraph(f"Gasto por el método racional Q = C·i·A/3600 con C = {P['lluvia_C']:g} e "
                          f"i = {P['lluvia_i']:g} mm/h. Horizontales con Manning (n del material) a tirante "
                          f"y/D = {P['pluv_llenado']:g}; bajadas por capacidad.")
        enc = ("Tramo", "Nivel", "L (m)", "Q (l/s)", "Diámetro", "Pend. (%)", "Capacidad (l/s)", "Uso (%)",
               "v lleno (m/s)")
    filas, malas = [], []
    for i, (tid, x) in enumerate(_orden(r["tramos"])):
        filas.append((tid, _nivel_tramo(pr, tid), f"{x['L']:.2f}", f"{x['u']:.2f}", x["diam"],
                      "vertical" if x["vertical"] else f"{x['pend']:g}", f"{x['cap']:.2f}",
                      f"{x['uso'] * 100:.0f}", f"{x['v_lleno']:.2f}"))
        if not x["ok"]:
            malas.append(i)
    if filas:
        _tabla(doc, enc, filas, tam=7, malas=malas)
    if r.get("ventilaciones"):
        doc.add_heading("Ventilación de bajadas (INIFED tabla 3.5)", 3)
        _tabla(doc, ("Bajada", "Diámetro (mm)", "UD", "Longitud (m)", "Ventilación mínima (mm)"),
               [(x["tramo"], f"{x['dn']:g}", f"{x['ud']:.0f}", f"{x['L']:.1f}", f"{x['dv']}" if x["dv"] else "Revisar")
                for x in r["ventilaciones"]])
    raiz = pr.nod.get(r.get("raiz")) if r.get("raiz") else None
    if raiz is None:
        raiz = next((n for n in pr.d["nodos"] if n["sis"] == sis and n["tipo"] == "fuente"), None)
    if r.get("redes"):
        doc.add_heading("Descargas", 3)
        for x in r["redes"]:
            doc.add_paragraph(f"{x['nombre']}: total {x['total']:.2f} {'UD' if sis == 'san' else 'l/s'}; la "
                              f"plantilla del albañal llega a {x['prof_llegada']:.2f} m bajo el piso.")
    elif raiz is not None:
        doc.add_heading("Descarga", 3)
        nom = next((f[1] for f in K.FUENTES[sis] if f[0] == raiz.get("fuente")), "Descarga")
        doc.add_paragraph(f"{nom} en {pr.niv[raiz['nivel']]['nombre']}: total {r.get('total', 0):.2f} "
                          f"{'UD' if sis == 'san' else 'l/s'}; la plantilla del albañal llega a "
                          f"{r.get('prof_llegada', 0):.2f} m bajo el piso.")
    if r.get("registros") is not None and (r["registros"] or sis == "san"):
        doc.add_heading("Registros", 3)
        doc.add_paragraph(f"Registros a no más de {P.get('reg_dist_max', 10):g} m entre sí y en cada cambio de "
                          f"dirección del albañal. Medida interior según la profundidad: 40 × 60 cm hasta 1.00 m, "
                          f"50 × 70 cm de 1.00 a 2.00 m y 60 × 80 cm a más de 2.00 m. La profundidad se obtiene "
                          f"acumulando la pendiente de cada tramo desde el punto más alto.")
        if r["registros"]:
            _tabla(doc, ("Registro", "Nivel", "Profundidad (m)", "Medida", "Llega", "Dist. al anterior (m)"),
                   [(pr.nod[x["nodo"]].get("nombre_reg") or x["nodo"], pr.niv[pr.nod[x["nodo"]]["nivel"]]["nombre"], f"{x['prof']:.2f}", x["medida"],
                     x["llega"], f"{x['dist']:.1f}") for x in r["registros"]])
    c = r.get("carcamo")
    if c:
        doc.add_heading("Cárcamo de bombeo", 3)
        doc.add_paragraph(
            f"Gasto de entrada con Hunter (tanque) para {c['ud']:.0f} UD: {c['Qin']:.2f} l/s. Gasto de la bomba "
            f"{c['Q']:.2f} l/s (mínimo para 0.6 m/s en la impulsión, arrastre de sólidos). Volumen útil con un ciclo "
            f"mínimo de {c['T']:g} min entre arranques: V = Q·T/4 = {c['V'] * 1000:.0f} L; planta de "
            f"{c['lado']:.2f} × {c['lado']:.2f} m con {c['h_util']:.2f} m útiles.")
        doc.add_paragraph(
            f"Niveles bajo el piso: llegada del albañal {c['prof_ll']:.2f} m, arranque {c['arranque']:.2f} m, paro "
            f"{c['paro']:.2f} m, fondo {c['fondo']:.2f} m (0.30 m de sumergencia).")
        doc.add_paragraph(
            f"Impulsión de PVC cédula 40 de {c['diam']} (v = {c['v']:.2f} m/s), {c['L']:g} m más 30 % por piezas "
            f"especiales: hf = {c['hf']:.2f} m (Darcy-Weisbach). Carga estática del nivel de paro a la descarga "
            f"({c['cota']:g} m sobre el piso): {c['Hs']:.2f} m. CDT = {c['Hs']:.2f} + {c['hf']:.2f} + "
            f"{c['h_extra']:g} = {c['H']:.1f} m.")
        doc.add_paragraph(
            f"Potencia por bomba P = Q·H / (76·η) = {c['q1']:.2f} × {c['H']:.1f} / (76 × {c['eta'] / 100:.2f}) = "
            f"{c['hp']:.2f} HP → {c['hp_com'] or 'más de 100'} HP comercial. {c['n']} bomba(s) sumergible(s) para "
            f"aguas negras trabajando + {c['reserva']} de reserva, alternando, con paso de sólidos de "
            f"{P.get('car_dmin', 50):g} mm, válvula check y de compuerta en la descarga y control por flotadores.")
        if c.get("sar"):
            doc.add_paragraph(
                f"Estación de elevación prefabricada Pedrollo SAR {c['sar']}: depósito de polietileno de "
                f"{c.get('sar_litros', 0):g} L (útil ~{c.get('sar_util', 0) * 1000:.0f} L entre flotadores) con "
                f"{c.get('sar_n', 1)} bomba(s) sumergible(s), flotador y bocas de entrada, impulsión y ventilación; "
                f"ciclo mínimo con esa capacidad {c.get('sar_ciclo', 0):.1f} min. Tapa para paso peatonal (100 kg), no "
                f"vehicular.")
        sel = c.get("seleccion") or []
        if sel:
            _tabla(doc, ["Bomba de drenaje", "HP", "Q operación (l/min)", "H operación (m)", "Agua"],
                   [[f"{x['marca']} {x['modelo']}".strip() + (" (curva aprox.)" if x.get("aprox") else ""),
                     f"{x['hp']:g}", f"{x['q_op'] * 60:.0f}", f"{x['h_op']:.1f}",
                     (x.get("agua") or x.get("uso", "")).replace("drenaje", "").strip() or "—"] for x in sel])
        else:
            doc.add_paragraph(f"Ninguna bomba de drenaje del catálogo para aguas {c.get('agua', 'negras')} da "
                              f"{c['q1'] * 60:.0f} l/min a {c['H']:.1f} m.")
    _mensajes(doc, r)
    _planos(doc, pr, res, [sis], K.SISTEMAS[sis]["nombre"])


def _seccion_gas(doc, pr, res, num):
    P = pr.P
    r = res["gas"]
    gp = C.gas_props(P)
    doc.add_heading(f"{num}. Gas {'L.P.' if gp['lp'] else 'natural'}", 1)
    _estado(doc, r)
    doc.add_paragraph(f"Cálculo según NOM-004-SEDG-2004. Densidad relativa S = {gp['S']:g}; poder calorífico "
                      f"{gp['PCS']:g} kWh/m³. Consumo de cada aparato de la Tabla 2 de la NOM (propano) o "
                      f"Q = potencia / poder calorífico. Longitud equivalente = L × {1 + P['gas_leq'] / 100:g} "
                      f"por conexiones. Instalación {'con' if gp['medidor'] else 'sin'} medidor.")
    if P["gas_metodo_baja"] < 0.5:
        doc.add_paragraph(f"Baja presión ({gp['Pbaja']:g} g/cm²): fórmula del Dr. Pole (6.2.2.2)  %Hb = Q²·Fb·L, "
                          f"con Q en m³/h, L en m y el factor Fb de la Tabla 3 por material y diámetro "
                          f"({'con' if gp['medidor'] else 'sin'} medidor). Caída máxima {gp['dp_baja']:g} %.")
    else:
        doc.add_paragraph(f"Baja presión ({gp['Pbaja']:g} g/cm²): Renouard lineal  ΔP(mbar) = 23 200·S·L·Q^1.82·"
                          f"D^−4.82. Caída máxima {gp['dp_baja']:g} %.")
    if P["gas_metodo_alta"] < 0.5:
        doc.add_paragraph(f"Alta presión regulada (6.2.2.3): Pi² − Pf² = Q²·Fa·L con presiones absolutas en g/cm² y el "
                          f"factor Fa de la NOM; donde no hay factor se usa Renouard cuadrática. Caída máxima "
                          f"{P['gas_dp_alta']:g} %; velocidad máxima {P['gas_vmax_alta']:g} m/s.")
    else:
        doc.add_paragraph(f"Alta presión regulada: Renouard cuadrática  P1² − P2² = 48.6·S·L·Q^1.82·D^−4.82 con "
                          f"presiones absolutas en bar. Caída máxima {P['gas_dp_alta']:g} %; velocidad máxima "
                          f"{P['gas_vmax_alta']:g} m/s.")
    filas, malas = [], []
    for i, (tid, x) in enumerate(_orden(r["tramos"])):
        filas.append((tid, _nivel_tramo(pr, tid), x["zona"], f"{x['L']:.2f}", f"{x['Le']:.2f}", f"{x['Q']:.4f}",
                      K.MATERIALES[x["mat"]]["nombre"], x["diam"], x.get("metodo", ""), f"{x['pct']:.4f}",
                      f"{x['p_fin']:.3f} {x['unidad']}"))
        if not x["ok"]:
            malas.append(i)
    if filas:
        _tabla(doc, ("Tramo", "Nivel", "Zona", "L (m)", "Le (m)", "Q (m³/h)", "Material", "Diámetro",
                     "Método", "Caída acum. (%)", "P final"), filas, tam=7, malas=malas)
    filas = []
    for nid, x in r["nodos"].items():
        n = pr.nod[nid]
        if n.get("mueble"):
            filas.append((x["nombre"], pr.niv[n["nivel"]]["nombre"], f"{x['Q']:.4f}", f"{x['pct']:.4f}"))
    if filas:
        doc.add_heading("Aparatos de consumo", 3)
        _tabla(doc, ("Aparato", "Nivel", "Consumo (m³/h)", "Caída acum. (%)"), filas)
    _mensajes(doc, r)
    _planos(doc, pr, res, ["gas"], "Gas")


def generar(pr, res, ruta):
    doc = _documento()
    p = doc.add_paragraph()
    r = p.add_run("Memoria de cálculo de instalaciones")
    r.bold = True
    r.font.size = Pt(18)
    r.font.color.rgb = AZUL
    p = doc.add_paragraph()
    r = p.add_run(f"{pr.d['nombre']}  ·  {datetime.date.today():%d/%m/%Y}")
    r.font.color.rgb = GRIS
    doc.add_paragraph("Instalaciones hidráulica, sanitaria, pluvial, de gas y contra incendio. Normativa de cálculo "
                      f"hidráulico y sanitario: {K.NORMA_CORTA[K.norma(pr.P)]}; gas según NOM-004-SEDG-2004; "
                      "materiales con datos de los fabricantes.")
    doc.add_heading("Niveles del edificio", 2)
    _tabla(doc, ("Nivel", "Elevación (m)", "Entrepiso (m)"),
           [(n["nombre"], f"{n['elev']:+.2f}", f"{n.get('altura', 0):.2f}") for n in reversed(pr.niveles_ordenados())])
    k = 1
    for sis in ("af", "ac"):
        if res.get(sis, {}).get("calculado", False) and res[sis]["tramos"]:
            _seccion_agua(doc, pr, res, sis, k)
            k += 1
    for sis in ("san", "pluv"):
        if res.get(sis, {}).get("calculado", False) and res[sis]["tramos"]:
            _seccion_desague(doc, pr, res, sis, k)
            k += 1
    if res.get("gas", {}).get("calculado", False) and res["gas"]["tramos"]:
        _seccion_gas(doc, pr, res, k)
        k += 1
    if res.get("pci", {}).get("calculado", False) and res["pci"]["tramos"]:
        _seccion_agua(doc, pr, res, "pci", k)
        k += 1
    doc.add_heading("Materiales", 2)
    usados = sorted({t["mat"] for t in pr.d["tramos"]})
    _tabla(doc, ("Material", "Rugosidad (mm)", "Fuente de datos"),
           [(K.MATERIALES[m]["nombre"], f"{K.MATERIALES[m]['eps']:g}", K.MATERIALES[m]["fuente"]) for m in usados])
    p = doc.add_paragraph()
    r = p.add_run("Los valores normativos (UM, UD, presiones mínimas, velocidades, intensidad de lluvia, caídas de "
                  "presión de gas y factores Fb y Fa) son editables en el programa. Verifíquelos contra la NTC y NOM "
                  "vigentes y las fichas técnicas del fabricante.")
    r.italic = True
    r.font.size = Pt(8)
    r.font.color.rgb = GRIS
    doc.save(ruta)
