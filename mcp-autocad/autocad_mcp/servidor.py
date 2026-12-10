"""Servidor MCP «autocad»: herramientas para dibujar y calcular instalaciones con IHS e IEL en AutoCAD 2027.

Arranque (lo hace la app de Claude):  python -m autocad_mcp.servidor
Coordenadas en el SCU universal y en unidades de dibujo (vea autocad_estado: u_por_metro). Ángulos en grados.
Regla del proyecto: nada del modelador 3D (sin sólidos, regiones ni superficies).
"""
from __future__ import annotations

from typing import Any, Optional

try:  # SDK de MCP 2.x
    from mcp.server.mcpserver import MCPServer as _Servidor
except ImportError:  # SDK 1.x
    from mcp.server.fastmcp import FastMCP as _Servidor

from . import __version__
from .lisp import forma, opciones
from .puente import ErrorAutoCAD, enviar_comando, llamar

INSTRUCCIONES = """Controla el AutoCAD 2027 de XAVIER con sus programas IHS (hidráulica, sanitaria, pluvial y gas)
y IEL (eléctrica).
- Empieza con autocad_estado (escala, unidades) y ihs_catalogo (sistemas, materiales, diámetros, muebles y símbolos válidos).
- Coordenadas en el SCU universal y en unidades de dibujo (u_por_metro dice cuántas son 1 m). Ángulos en grados.
- Gravedad (SAN, VEN, PLU, JAB): dibujar en el sentido del flujo, con pendiente en %.
- Para varias piezas usa ihs_lote: queda en un solo paso de deshacer.
- Para acomodar tuberías ya dibujadas usa ihs_modificar_tuberia (conserva sus datos); no las borres y redibujes.
- Para ver muros y paños usa autocad_leer_arquitectura (solo lectura) en una ventana chica.
- Nomenclatura de tuberías en grupo: ihs_rotulo (elipse + texto), en lugar de etiquetas sueltas encimadas.
- Para cambiar pendiente, diámetro o material de una tubería usa ihs_datos_tuberia (no la borres y redibujes).
- Para cambiar niveles o medida de un registro usa ihs_modificar_registro (no lo borres y vuelvas a poner).
- Pluvial: áreas tributarias = polilíneas cerradas en la capa IP-AREA-TRIB, una por coladera; revisa con
  ihs_areas_tributarias y escribe con aplicar=True. Para cambiar datos de un símbolo usa ihs_modificar_simbolo.
- Nunca uses comandos del modelador 3D (BOX, EXTRUDE, REGION, etc.): truenan AutoCAD en esta PC.
ELÉCTRICA (programa IEL, herramientas iel_*):
- Empieza con iel_estado e iel_catalogo. Primero el tablero (iel_tablero), luego luminarias, apagadores y salidas.
- Circuito = tablero + número (TB.15). Para armar o cambiar circuitos usa iel_datos sobre las salidas ya puestas.
- Zona de apagado: la luminaria lleva la misma clave que su apagador (iel_apagador con luminarias=handles).
- En planos hechos a mano usa iel_reconocer con una ventana de las plantas; revisa con iel_info e iel_resumen.
- Para acomodar símbolos usa iel_mover; no los borres y vuelvas a poner. Varias piezas: iel_lote.
- Tubería: iel_canalizacion (LOSA continua / PISO discontinua, circuitos, cables, curvas con radio NOM). Agrupa
  circuitos que van por la misma ruta en un solo tubo; da los cables y el diámetro sale por llenado NOM.
  Para cambiarla lee iel_canalizaciones_info y usa iel_modificar_canalizacion; no la borres y redibujes.
- Limpieza de lo que no es IEL: iel_borrar_entidades, primero con contar=True.
- El mismo tablero en otra planta: iel_tablero_ref (no lo dupliques con iel_tablero).
- Cuadros de cargas, diagramas unifilares, tablas y detalles armados fuera: genera el DXF en la carpeta del
  proyecto y mételo con autocad_insertar_archivo (queda explotado, con sus capas).
- Minisplits: iel_salida tipo MINISPLIT (condensadora, va en la planta de azotea). Para llegar a otra planta:
  iel_tiro SUBE en la planta de abajo y BAJA en la de arriba, en el mismo punto relativo, y canalización al equipo.
"""

app = _Servidor("autocad", instructions=INSTRUCCIONES)

Punto = list[float]


def _ejecutar(forma_lisp: str, espera_s: float = 90.0) -> dict:
    try:
        r = llamar(forma_lisp, espera_s)
    except ErrorAutoCAD as e:
        return {"ok": False, "error": str(e)}
    return {k: r.get(k) for k in ("ok", "result", "error", "avisos")}


# ---------------------------------------------------------------- formas (también las usa ihs_lote)
def _f_tuberia(sistema: str, material: str, diametro: str, puntos: list[Punto], pendiente=None,
               trayectoria=None, tramo=None, clave=None, etiqueta=None, flechas=None, giro=None,
               fijo=None) -> str:
    o = opciones(pend=pendiente, via=trayectoria, tramo=tramo, clave=clave, etq=etiqueta, flu=flechas,
                 giro=giro, fijo=fijo)
    return forma("ihs:api-tub", sistema, material, str(diametro), [list(map(float, p)) for p in puntos], o)


def _f_mueble(mueble: str, punto: Punto, tipo=None, altura=None, id=None, angulo=None, calentador_tipo=None,
              calentador_capacidad=None, equipo=None, equipo_gasto=None, equipo_pmin=None,
              equipo_diametro=None) -> str:
    o = opciones(tipo=tipo, h=altura, id=id, ang=angulo, cal_tipo=calentador_tipo, cal_cap=calentador_capacidad,
                 teq_desc=equipo, teq_q=equipo_gasto, teq_pmin=equipo_pmin, teq_d=equipo_diametro)
    return forma("ihs:api-mueble", mueble, list(map(float, punto)), o)


def _f_simbolo(nombre: str, punto: Punto, angulo=None, atributos=None, hp=None, nbombas=None, arreglo=None,
               reserva=None, hsucc=None, montante=None, area=None, vertical=None) -> str:
    o = opciones(ang=angulo, atts=atributos or None, hp=hp, nbombas=nbombas, arreglo=arreglo, reserva=reserva,
                 hsucc=hsucc, num=montante, area=area, vertical=vertical)
    return forma("ihs:api-simb", nombre, list(map(float, punto)), o)


def _f_registro(punto: Punto, tipo=None, nt=None, na=None, medida=None, angulo=None, etiqueta_en=None) -> str:
    o = opciones(tipo=tipo, nt=nt, na=na, med=medida, ang=angulo,
                 etq=list(map(float, etiqueta_en)) if etiqueta_en else None)
    return forma("ihs:api-reg", list(map(float, punto)), o)


def _f_modificar(handle: str, puntos=None, vertices=None, dx=None, dy=None, conectadas=None, etiqueta=None,
                 flechas=None, giro=None) -> str:
    vs = None
    if vertices:
        vs = []
        for v in vertices:
            if isinstance(v, dict):
                i, p = v.get("i", v.get("indice")), v.get("punto")
            else:
                i, p = v
            vs.append([int(i), list(map(float, p))])
    o = opciones(puntos=[list(map(float, p)) for p in puntos] if puntos else None, vertices=vs,
                 dx=None if dx is None else float(dx), dy=None if dy is None else float(dy),
                 conectadas=None if conectadas is None else ("T" if conectadas else "NO"),
                 etq=None if etiqueta is None else ("T" if etiqueta else "NO"),
                 flu=None if flechas is None else ("T" if flechas else "NO"), giro=giro)
    return forma("ihs:api-mover-tub", str(handle), o)


def _f_modificar_simbolo(handle: str, area=None, atributos=None) -> str:
    o = opciones(area=None if area is None else float(area), atts=atributos or None)
    return forma("ihs:api-simb-mod", str(handle), o)


def _f_modificar_registro(handle: str, nt=None, na=None, medida=None, tipo=None, limpiar=None) -> str:
    o = opciones(nt=None if nt is None else float(nt), na=None if na is None else float(na), med=medida, tipo=tipo,
                 limpiar="T" if limpiar else None)
    return forma("ihs:api-reg-mod", str(handle), o)


def _f_datos_tuberia(handle: str, pendiente=None, nivel_inicio=None, nivel_final=None, diametro=None,
                     material=None, fijo=None, tramo=None, clave=None) -> str:
    o = opciones(pend=None if pendiente is None else float(pendiente),
                 ni=None if nivel_inicio is None else float(nivel_inicio),
                 nf=None if nivel_final is None else float(nivel_final),
                 dia=None if diametro is None else str(diametro), mat=material,
                 fijo=None if fijo is None else ("T" if fijo else "NO"), tramo=tramo, clave=clave)
    return forma("ihs:api-tub-datos", str(handle), o)


def _f_rotulo(p1: Punto, p2: Punto, texto_en: Punto, quitar_etiquetas=None) -> str:
    o = opciones(quitar_etq=None if quitar_etiquetas is None else ("T" if quitar_etiquetas else "NO"))
    return forma("ihs:api-rotulo", list(map(float, p1)), list(map(float, p2)), list(map(float, texto_en)), o)


_LOTE = {"tuberia": _f_tuberia, "mueble": _f_mueble, "simbolo": _f_simbolo, "registro": _f_registro,
         "modificar": _f_modificar, "rotulo": _f_rotulo, "modificar_simbolo": _f_modificar_simbolo,
         "modificar_registro": _f_modificar_registro,
         "datos_tuberia": _f_datos_tuberia}


# ---------------------------------------------------------------- herramientas
@app.tool()
def autocad_estado() -> dict:
    """Dibujo abierto, escala y unidades de IHS, motor de cálculo y versión de la API. Llamar primero."""
    r = _ejecutar(forma("ihs:api-version"), 30)
    r["servidor_mcp"] = __version__
    return r


@app.tool()
def ihs_catalogo() -> dict:
    """Valores válidos: sistemas (AF AC RAC AT SAN JAB VEN PLU GLP GN PCI) con sus materiales, diámetros y tipos
    de tramo; trayectorias; muebles (abreviaturas LAV, WC, REG...) con su altura de salida; símbolos y atributos."""
    return _ejecutar(forma("ihs:api-catalogo"), 30)


@app.tool()
def ihs_info(sistema: str = "", puntos: bool = False) -> dict:
    """Lo que ya hay de IHS en el espacio modelo: tuberías (handle, sistema, Ø, largo, extremos), salidas a mueble,
    símbolos y registros. sistema filtra tuberías ("AF"...); puntos=True agrega los vértices.
    Las coladeras pluviales (IHS_COLPL) y rejillas (IHS_REJILLA) traen area_m2: el área que capta guardada (null = sin capturar; el cálculo
    toma 50 m2)."""
    return _ejecutar(forma("ihs:api-info", opciones(sistema=sistema or None, puntos=puntos or None)), 60)


@app.tool()
def ihs_tuberia(sistema: str, material: str, diametro: str, puntos: list[Punto], pendiente: Optional[float] = None,
                trayectoria: Optional[str] = None, tramo: Optional[str] = None, clave: Optional[str] = None,
                etiqueta: Optional[bool] = None, flechas: Optional[bool] = None, giro: Optional[str] = None,
                fijo: Optional[bool] = None) -> dict:
    """Dibuja una tubería IHS (como IHSTUB) por los puntos dados [[x,y],...].
    sistema: AF, AC, SAN... ; material: nombre o abreviatura del catálogo; diametro: mm nominal ("19").
    pendiente: % (solo gravedad, 2 por omisión). trayectoria: LO PS MR PL EN (solo presión).
    tramo: SUM GEN DIS RAM (presión) o RAM BAJ COL MUN VEN (gravedad); clave: depto (D-101) si tramo DIS/RAM.
    giro: "C" codo o "R" doblez con radio (PEX). fijo: el cálculo no cambia el Ø."""
    return _ejecutar(_f_tuberia(sistema, material, diametro, puntos, pendiente, trayectoria, tramo, clave,
                                etiqueta, flechas, giro, fijo))


@app.tool()
def ihs_mueble(mueble: str, punto: Punto, tipo: Optional[str] = None, altura: Optional[str] = None,
               id: Optional[str] = None, angulo: Optional[float] = None, calentador_tipo: Optional[str] = None,
               calentador_capacidad: Optional[float] = None, equipo: Optional[str] = None,
               equipo_gasto: Optional[float] = None, equipo_pmin: Optional[float] = None,
               equipo_diametro: Optional[str] = None) -> dict:
    """Coloca una salida a mueble. mueble: LAV WC WCF REG TINA FR LDO LVA LVV MGF MG BEB VER LLN COL CAL TEQ.
    tipo: AF, AC, AFAC (fría y caliente en un símbolo) o DES (desagüe). altura: m sobre N.P.T. ("0.60").
    id: para la segunda salida del mismo mueble (p. ej. la de AC de LAV-01); vacío = siguiente libre.
    Calentador (CAL): calentador_tipo DEP o PASO, calentador_capacidad en L o l/min.
    Toma para equipo (TEQ): equipo (ALBERCA...), equipo_gasto l/min, equipo_pmin m.c.a., equipo_diametro (1")."""
    return _ejecutar(_f_mueble(mueble, punto, tipo, altura, id, angulo, calentador_tipo, calentador_capacidad,
                               equipo, equipo_gasto, equipo_pmin, equipo_diametro))


@app.tool()
def ihs_simbolo(nombre: str, punto: Punto, angulo: Optional[float] = None,
                atributos: Optional[dict[str, str]] = None, hp: Optional[str] = None,
                nbombas: Optional[int] = None, arreglo: Optional[int] = None, reserva: Optional[int] = None,
                hsucc: Optional[float] = None, montante: Optional[str] = None, area: Optional[float] = None,
                vertical: Optional[bool] = None) -> dict:
    """Inserta un símbolo IHS (como IHSSIMB): válvulas, toma domiciliaria (IHS_TOMA, atributo PRES), medidor,
    bombas (hp, nbombas, arreglo 1 paralelo/2 serie, reserva, hsucc m), montantes (montante: SAF-1, BAN-1...),
    coladera pluvial IHS_COLPL o rejilla IHS_REJILLA (area m2), válvulas en vertical (vertical). Nombres en ihs_catalogo."""
    return _ejecutar(_f_simbolo(nombre, punto, angulo, atributos, hp, nbombas, arreglo, reserva, hsucc,
                                montante, area, vertical))


@app.tool()
def ihs_registro(punto: Punto, tipo: Optional[str] = None, nt: Optional[float] = None, na: Optional[float] = None,
                 medida: Optional[str] = None, angulo: Optional[float] = None,
                 etiqueta_en: Optional[Punto] = None) -> dict:
    """Registro sanitario (como IHSREG). tipo: C ciego o K con coladera. nt/na: nivel de tapa y de arrastre (m).
    medida: interior "60x80" (cm); sin dato se escoge por profundidad. etiqueta_en: punto del texto (con línea)."""
    return _ejecutar(_f_registro(punto, tipo, nt, na, medida, angulo, etiqueta_en))


@app.tool()
def ihs_lote(operaciones: list[dict[str, Any]]) -> dict:
    """Varias piezas en un solo paso de deshacer. Cada operación:
    {"operacion": "tuberia"|"mueble"|"simbolo"|"registro"|"modificar"|"modificar_simbolo"|"modificar_registro"|"datos_tuberia"|"rotulo",
    ...los mismos
    parámetros que la herramienta} ("modificar" = ihs_modificar_tuberia, "modificar_simbolo" = ihs_modificar_simbolo,
    "modificar_registro" = ihs_modificar_registro,
    "datos_tuberia" = ihs_datos_tuberia, "rotulo" = ihs_rotulo).
    En un mueble, "tipo" es el de la salida (AF, AC, AFAC, DES). Si una falla, las demás siguen."""
    formas = []
    for i, op in enumerate(operaciones):
        op = dict(op)
        clase = op.pop("operacion", None)
        if clase is None and str(op.get("tipo", "")).lower() in _LOTE:   # forma anterior: "tipo" = operación
            clase = op.pop("tipo")
        f = _LOTE.get(str(clase or "").lower())
        if not f:
            return {"ok": False,
                    "error": f"Operación {i + 1}: falta \"operacion\" (tuberia, mueble, simbolo, registro, modificar, "
                             "modificar_simbolo, modificar_registro, datos_tuberia o rotulo)."}
        try:
            formas.append(f(**op))
        except TypeError as e:
            return {"ok": False, "error": f"Operación {i + 1}: {e}"}
    return _ejecutar("(ihs:api-lote (" + " ".join(formas) + "))", 30 + 10 * len(formas))


@app.tool()
def ihs_modificar_tuberia(handle: str, puntos: Optional[list[Punto]] = None,
                          vertices: Optional[list[dict[str, Any]]] = None, dx: Optional[float] = None,
                          dy: Optional[float] = None, conectadas: Optional[bool] = None,
                          etiqueta: Optional[bool] = None, flechas: Optional[bool] = None,
                          giro: Optional[str] = None) -> dict:
    """Cambia el trazo de una tubería IHS existente sin perder nada (mismo handle, sistema, material, Ø,
    pendiente, tramo, clave, fijo). Usa UNA de estas formas:
    puntos: trazo completo nuevo [[x,y],...]; vertices: [{"i": 0, "punto": [x,y]}, ...] mueve solo esos
    vértices (0 = inicio, -1 = final; los vértices actuales salen en ihs_info con puntos=True);
    dx/dy: desplaza toda la tubería.
    conectadas (True por omisión): las tuberías del mismo sistema que llegaban a un punto movido se estiran
    con él. etiqueta/flechas: rehacerlas (por omisión, las que ya tenía). giro "R": dobleces con radio.
    Las etiquetas y flechas se vuelven a colocar sobre el trazo nuevo."""
    if sum(x is not None for x in (puntos, vertices)) + (dx is not None or dy is not None) != 1:
        return {"ok": False, "error": "Indique solo una forma: puntos, vertices o dx/dy."}
    return _ejecutar(_f_modificar(handle, puntos, vertices, dx, dy, conectadas, etiqueta, flechas, giro))


@app.tool()
def autocad_leer_arquitectura(p1: Punto, p2: Punto, capas: Optional[str] = None, solo_capas: bool = False,
                              maximo: Optional[int] = None) -> dict:
    """SOLO LECTURA. Líneas de la arquitectura (muros, ejes, puertas...) dentro de la ventana p1-p2, también las
    que están dentro de bloques y referencias externas (capa "XREF|CAPA"). Sirve para acomodar tuberías
    respecto a los paños de muro. Devuelve segmentos [x1, y1, x2, y2, capa] (arcos como cuerdas) y cuántos hay
    por capa. Primero usa solo_capas=True para ver qué capas hay en la zona; luego filtra con capas
    (comodines de AutoCAD, p. ej. "*MURO*,*WALL*"). Las capas de IHS no se incluyen. maximo: 3000 por omisión."""
    o = opciones(p1=list(map(float, p1)), p2=list(map(float, p2)), capas=capas or None,
                 solo_capas="T" if solo_capas else None, max=maximo)
    return _ejecutar(forma("ihs:api-geom", o), 120)


@app.tool()
def autocad_leer_polilineas(capas: str = "*", p1: Optional[Punto] = None, p2: Optional[Punto] = None,
                            cerradas: bool = True, vertices: bool = True, maximo: Optional[int] = None) -> dict:
    """SOLO LECTURA. Polilíneas completas (LWPOLYLINE y POLYLINE 2D) del espacio modelo del dibujo, no de xrefs ni
    bloques, y sin las tuberías IHS. capas: comodín de AutoCAD ("IP-AREA-TRIB"). p1/p2: ventana opcional (las que
    la tocan). cerradas (True): solo las cerradas. Cada una: handle, capa, cerrada, area_m2 (arcos incluidos),
    perimetro_m, centro (centroide), caja y vertices [x, y, bulge]. maximo: 500 por omisión.
    Los achurados (HATCH) no se leen: conviértalos antes a polilínea (HATCHGENERATEBOUNDARY)."""
    o = opciones(capas=capas or "*", p1=list(map(float, p1)) if p1 else None,
                 p2=list(map(float, p2)) if p2 else None, cerradas=None if cerradas else "NO",
                 vertices=None if vertices else "NO", max=maximo)
    if (p1 is None) != (p2 is None):
        return {"ok": False, "error": "La ventana necesita p1 y p2."}
    return _ejecutar(forma("ihs:api-polis", o), 120)


@app.tool()
def ihs_modificar_simbolo(handle: str, area: Optional[float] = None,
                          atributos: Optional[dict[str, str]] = None) -> dict:
    """Cambia un símbolo IHS ya insertado sin borrarlo (conserva handle, punto y conexiones).
    area: m2 que capta una coladera pluvial IHS_COLPL o una rejilla IHS_REJILLA (entra al cálculo pluvial). atributos: {"TAG": "valor"}
    de cualquier símbolo. Devuelve los atributos y, en coladeras, el área anterior y la nueva."""
    if area is None and not atributos:
        return {"ok": False, "error": "Indique area o atributos."}
    return _ejecutar(_f_modificar_simbolo(handle, area, atributos))


@app.tool()
def ihs_datos_tuberia(handle: str, pendiente: Optional[float] = None, nivel_inicio: Optional[float] = None,
                      nivel_final: Optional[float] = None, diametro: Optional[str] = None,
                      material: Optional[str] = None, fijo: Optional[bool] = None, tramo: Optional[str] = None,
                      clave: Optional[str] = None) -> dict:
    """Cambia los datos de una tubería IHS ya dibujada sin moverla ni borrarla (mismo handle): pendiente (%),
    diámetro (mm), material, fijo, tramo, clave. En drenaje, la pendiente también se puede dar con
    nivel_inicio y nivel_final (m, en el sentido del flujo): pendiente = desnivel / largo. Rehace sus etiquetas y
    flechas. Avisa si en drenaje queda abajo de 1 %. Para el trazo usa ihs_modificar_tuberia."""
    if all(v is None for v in (pendiente, nivel_inicio, nivel_final, diametro, material, fijo, tramo, clave)):
        return {"ok": False, "error": "Indique qué cambiar: pendiente, niveles, diametro, material, fijo, tramo o clave."}
    if (nivel_inicio is None) != (nivel_final is None):
        return {"ok": False, "error": "Dé los dos niveles: nivel_inicio y nivel_final."}
    if pendiente is not None and nivel_inicio is not None:
        return {"ok": False, "error": "Use pendiente o niveles, no los dos."}
    return _ejecutar(_f_datos_tuberia(handle, pendiente, nivel_inicio, nivel_final, diametro, material, fijo,
                                      tramo, clave))


@app.tool()
def ihs_modificar_registro(handle: str, nt: Optional[float] = None, na: Optional[float] = None,
                           medida: Optional[str] = None, tipo: Optional[str] = None,
                           limpiar: Optional[bool] = None) -> dict:
    """Cambia un registro (IHSREG) ya puesto sin borrarlo: conserva handle, punto, giro y número (R-1...) y rehace su
    etiqueta en el mismo lugar. nt/na: nivel de tapa y de arrastre (m); medida: interior "50x70" (cm); tipo: C ciego
    o K con coladera. Avisa si la medida ya no corresponde a la profundidad. limpiar=True borra etiquetas sueltas
    repetidas del mismo número a menos de 3 m (p. ej. las que quedaron de un registro borrado y vuelto a poner).
    Para bajar o subir toda una línea usa ihs_lote con "modificar_registro"."""
    if all(v is None for v in (nt, na, medida, tipo)) and not limpiar:
        return {"ok": False, "error": "Indique nt, na, medida, tipo o limpiar."}
    return _ejecutar(_f_modificar_registro(handle, nt, na, medida, tipo, limpiar))


@app.tool()
def ihs_areas_tributarias(capa: str = "IP-AREA-TRIB", aplicar: bool = False,
                          intensidad: Optional[float] = None, c: Optional[float] = None) -> dict:
    """Áreas tributarias de las coladeras pluviales: una polilínea cerrada por coladera en la capa (IP-AREA-TRIB),
    con la IHS_COLPL o IHS_REJILLA dentro (por su punto de inserción). Dice qué coladeras hay en cada polígono y su área, y
    avisa de polígonos sin coladera o con varias (no se asignan: dividirlos) y de coladeras fuera de todo polígono
    o en dos. aplicar=False solo informa (revisar primero); aplicar=True guarda el área en cada coladera.
    intensidad (mm/h) y c (0.95 por omisión): agrega q_lps = c·I·A/3600 por coladera."""
    o = opciones(capa=capa or "IP-AREA-TRIB", aplicar="T" if aplicar else None, intensidad=intensidad, c=c)
    return _ejecutar(forma("ihs:api-areas-trib", o), 120)


@app.tool()
def ihs_rotulo(p1: Punto, p2: Punto, texto_en: Punto, quitar_etiquetas: Optional[bool] = None) -> dict:
    """Rótulo de grupo (como IHSROTULO): elipse de p1 a p2 ATRAVESADA a las tuberías (cruza todas las del
    grupo), flecha y texto en texto_en con un renglón por tubería ("TAF-Ø 3/4" - 0.46 LPS"). El gasto sale si ya
    se corrió ihs_calcular y se actualiza al recalcular. quitar_etiquetas (True por omisión) borra las etiquetas
    sueltas de esas tuberías para que no se encimen. Antes revisa ihs_rotulos para no duplicar."""
    return _ejecutar(_f_rotulo(p1, p2, texto_en, quitar_etiquetas))


@app.tool()
def ihs_rotulos() -> dict:
    """Rótulos de grupo que ya existen: handle del texto, extremos de la elipse (p1, p2), punto del texto y texto."""
    return _ejecutar(forma("ihs:api-rotulos", None), 60)


@app.tool()
def ihs_borrar_rotulo(handles: list[str]) -> dict:
    """Borra rótulos de grupo completos (texto, elipse y flecha) por el handle de su texto (ver ihs_rotulos)."""
    return _ejecutar(forma("ihs:api-borrar-rotulo", handles))


@app.tool()
def ihs_rotulos_equipo() -> dict:
    """Rótulos de equipo (MText que el cálculo pone junto a bombas, bombas de recirculación y calentadores):
    símbolos con su rótulo ligado y todos los MText de equipo; huerfano=True si ningún símbolo lo usa (p. ej. quedó
    de un símbolo borrado y ahora se encima con el nuevo)."""
    return _ejecutar(forma("ihs:api-equipos", None), 60)


@app.tool()
def ihs_rotulo_equipo(simbolo: str, adoptar: Optional[str] = None, punto: Optional[Punto] = None,
                      borrar: Optional[list[str]] = None) -> dict:
    """Arregla el rótulo de equipo de un símbolo (bomba o calentador). adoptar: handle de un rótulo huérfano que
    pasa a ser el del símbolo (el que tenía se borra; al recalcular se actualiza ese). punto: mueve el rótulo.
    borrar: handles de rótulos huérfanos a borrar (los ligados a un símbolo no se borran)."""
    o = opciones(adoptar=adoptar, punto=list(map(float, punto)) if punto else None, borrar=borrar or None)
    return _ejecutar(forma("ihs:api-equipo", simbolo, o))


@app.tool()
def ihs_quitar_etiquetas(handles: list[str], etiquetas: bool = True, flechas: bool = False) -> dict:
    """Quita las etiquetas sueltas y/o las flechas de flujo de esas tuberías (como IHSQUITAR)."""
    return _ejecutar(forma("ihs:api-quitar", handles,
                           opciones(etq="T" if etiquetas else "NO", flu="T" if flechas else None)))


@app.tool()
def ihs_borrar(handles: list[str]) -> dict:
    """Borra objetos de IHS por handle (solo tuberías, salidas, símbolos y registros de IHS)."""
    return _ejecutar(forma("ihs:api-borrar", handles))


@app.tool()
def ihs_configurar(valores: dict[str, Any]) -> dict:
    """Cambia la configuración IHS del dibujo, p. ej. {"ESC": 50} (escala), {"UNI": "m"}, {"UMC": "PUB"} (unidades
    mueble públicas). Criterios de cálculo del motor (como IHSCRITERIOS): {"P:vmax_af": 2.5}, {"P:ploc_af": 30},
    {"P:norma": 2}; claves en ihs/src/46_criterios.lsp. Devuelve los valores anteriores."""
    return _ejecutar(forma("ihs:api-config", valores))


@app.tool()
def ihs_calcular(memoria: bool = True, corregir_ids: bool = False, actualizar_bombas: bool = False,
                 tabla_registros: Optional[Punto] = None, seleccion: Optional[list[str]] = None,
                 zona: Optional[str] = None, uso: Optional[str] = None, cantidad: Optional[float] = None,
                 dotacion: Optional[float] = None, cisterna: Optional[str] = None) -> dict:
    """Calcula con el motor Instalaciones NTC (como IHSCALCULAR, sin preguntas): aplica diámetros,
    marca lo que no cumple, escoge bomba/calentador y genera la memoria Word y el .hidro junto al DWG.
    corregir_ids: pone en el ID de la salida lo que dice el plano. actualizar_bombas: sube la potencia del símbolo
    a la requerida. tabla_registros: punto donde insertar la tabla de registros (sanitarios y pluviales).
    Drenaje (sanitario y pluvial): calcula todas las descargas en una corrida, cada una con la red que le llega;
    las rejillas IHS_REJILLA captan con su área como las coladeras, y los registros entran al albañal que pase.
    POR ZONA (como "Seleccionar"): en agua y gas el motor solo toma UNA fuente por sistema; si hay dos bombas o tomas, calcula
    cada red por separado con seleccion = handles de todo lo de esa red (tuberías, salidas, fuente, medidores,
    montantes, calentadores) y zona = nombre para la memoria. uso (Vivienda/Comercio/Oficinas/Otro), cantidad,
    dotacion y cisterna: datos de la zona (si no se dan, se usan los guardados)."""
    o = opciones(memoria=memoria, corregir_ids=corregir_ids or None, actualizar_bombas=actualizar_bombas or None,
                 tabla_registros=list(map(float, tabla_registros)) if tabla_registros else None,
                 seleccion=list(seleccion) if seleccion else None, zona=zona, uso=uso, cantidad=cantidad,
                 dotacion=dotacion, cisterna=cisterna)
    if not memoria:
        o["memoria"] = "NO"
    return _ejecutar(forma("ihs:api-calcular", o), 900)


# ================================================================ ELÉCTRICA (IEL)
# Mismo mecanismo que IHS, con el comando IELAPI y funciones iel:api-*. IEL debe estar cargado en AutoCAD.
def _pt(p) -> list[float]:
    return list(map(float, p))


def _f_iel_tablero(punto: Punto, clave=None, sistema=None, alimenta_de=None, desc=None, angulo=None,
                   activo=None) -> str:
    o = opciones(clave=clave, sistema=sistema, alimenta_de=alimenta_de, desc=desc, ang=angulo,
                 activo=None if activo is None else ("T" if activo else "NO"))
    return forma("iel:api-tablero", _pt(punto), o)


def _f_iel_salida(tipo: str, punto: Punto, angulo=None, w=None, tablero=None, circuito=None, desc=None,
                  polos=None) -> str:
    o = opciones(ang=angulo, w=None if w is None else float(w), tablero=tablero,
                 circuito=None if circuito is None else str(circuito), desc=desc, polos=polos)
    return forma("iel:api-salida", tipo, _pt(punto), o)


def _f_iel_luminaria(bloque: str, punto: Punto, angulo=None, w=None, tablero=None, circuito=None,
                     zona=None) -> str:
    o = opciones(ang=angulo, w=None if w is None else float(w), tablero=tablero,
                 circuito=None if circuito is None else str(circuito), zona=None if zona is None else str(zona))
    return forma("iel:api-lum", bloque, _pt(punto), o)


def _f_iel_apagador(tipo: str, punto: Punto, angulo=None, zona=None, igual=None, luminarias=None) -> str:
    o = opciones(ang=angulo, zona=None if zona is None else str(zona), igual=igual, luminarias=luminarias or None)
    return forma("iel:api-apag", tipo, _pt(punto), o)


def _f_iel_datos(handles: list[str], w=None, tablero=None, circuito=None, zona=None, desc=None, nombre=None,
                 polos=None) -> str:
    o = opciones(w=None if w is None else float(w), tablero=tablero,
                 circuito=None if circuito is None else str(circuito), zona=None if zona is None else str(zona),
                 desc=desc, nombre=nombre, polos=polos)
    return forma("iel:api-datos", list(handles), o)


def _f_iel_mover(handle: str, punto=None, dx=None, dy=None, angulo=None) -> str:
    o = opciones(punto=_pt(punto) if punto else None, dx=None if dx is None else float(dx),
                 dy=None if dy is None else float(dy), ang=angulo)
    return forma("iel:api-mover", str(handle), o)


def _iel_canal_opts(tipo=None, diametro=None, circuitos=None, cables=None, curvas=None, bulge=None,
                    etiqueta=None, texto=None) -> dict:
    if isinstance(circuitos, (list, tuple)):
        circuitos = [str(c) for c in circuitos]
    elif circuitos is not None:
        circuitos = str(circuitos)
    if isinstance(bulge, (list, tuple)):
        bulge = [float(b) for b in bulge]
    elif bulge is not None:
        bulge = float(bulge)
    if diametro is not None:
        diametro = "AUTO" if str(diametro).strip().upper().startswith("AUTO") else int(diametro)
    return opciones(tipo=tipo, diametro=diametro, circuitos=circuitos,
                    cables=cables, curvas=curvas, bulge=bulge,
                    etiqueta=None if etiqueta is None else ("T" if etiqueta else "NO"), texto=texto)


def _f_iel_canalizacion(puntos: list[Punto], tipo="LOSA", diametro=None, circuitos=None, cables=None,
                        curvas="RADIO", bulge=None, etiqueta=True, texto=None) -> str:
    o = _iel_canal_opts(tipo, diametro, circuitos, cables, curvas, bulge, etiqueta, texto)
    return forma("iel:api-canal", [_pt(p) for p in puntos], o)


def _f_iel_modificar_canalizacion(handle: str, puntos=None, dx=None, dy=None, tipo=None, diametro=None,
                                  circuitos=None, cables=None, curvas=None, bulge=None, etiqueta=None,
                                  texto=None) -> str:
    o = _iel_canal_opts(tipo, diametro, circuitos, cables, curvas, bulge, etiqueta, texto)
    if puntos:
        o["puntos"] = [_pt(p) for p in puntos]
    if dx is not None:
        o["dx"] = float(dx)
    if dy is not None:
        o["dy"] = float(dy)
    return forma("iel:api-mod-canal", str(handle), o)


def _f_iel_tiro(punto: Punto, sentido="SUBE", destino=None, circuitos=None, cables=None, diametro=None,
                angulo=None, etiqueta=None, texto=None, handle=None) -> str:
    o = _iel_canal_opts(None, diametro, circuitos, cables, None, None, etiqueta, texto)
    o.update(opciones(sentido=str(sentido).upper(), destino=destino, ang=angulo,
                      handle=None if handle is None else str(handle)))
    return forma("iel:api-tiro", _pt(punto) if punto else None, o)


def _f_iel_tablero_ref(clave: str, punto: Punto, angulo=None) -> str:
    return forma("iel:api-tablero-ref", str(clave), _pt(punto), opciones(ang=angulo))


_LOTE_IEL = {"tablero": _f_iel_tablero, "salida": _f_iel_salida, "luminaria": _f_iel_luminaria,
             "apagador": _f_iel_apagador, "datos": _f_iel_datos, "mover": _f_iel_mover,
             "canalizacion": _f_iel_canalizacion, "modificar_canalizacion": _f_iel_modificar_canalizacion,
             "tablero_ref": _f_iel_tablero_ref, "tiro": _f_iel_tiro}


@app.tool()
def iel_estado() -> dict:
    """ELÉCTRICA. Estado de IEL en el dibujo abierto: versión, escala, unidades, factor de símbolos, sistema y
    tensiones, tablero activo y tableros dibujados. Llamar primero para trabajar en eléctrica."""
    r = _ejecutar(forma("iel:api-version"), 30)
    r["servidor_mcp"] = __version__
    return r


@app.tool()
def iel_catalogo() -> dict:
    """ELÉCTRICA. Valores válidos de IEL: tipos de salida (CONT, CONTEB, GFCI, GFCIEXT, CPISO, CCUB, CBLOSA, C220,
    PERS, EQUIPO, TVD, VYD, CAJA, ISEG, VARILLA) con su bloque, W y polos; apagadores (APAG1, APAG3, APAG4, CVENT,
    FOTOC); luminarias (bloques del catálogo y del dibujo) con su W; sistemas (1F-2H, 1F-3H, 2F-3H, 3F-4H);
    categorías y capas; datos de configuración."""
    return _ejecutar(forma("iel:api-catalogo"), 60)


@app.tool()
def iel_info(p1: Optional[Punto] = None, p2: Optional[Punto] = None, categoria: Optional[str] = None,
             tablero: Optional[str] = None) -> dict:
    """ELÉCTRICA, SOLO LECTURA. Tableros y salidas IEL del modelo: handle, tipo, categoría (LUM, CON, APA, FZA,
    VYD, CAJ, TIE), bloque, punto, ángulo, capa, w, polos, tablero, circuito, zona, nombre, desc. Filtros: ventana
    p1-p2, categoria, tablero. sin_datos_iel = símbolos en capas IE- que aún no tienen datos (usar
    iel_reconocer)."""
    if (p1 is None) != (p2 is None):
        return {"ok": False, "error": "La ventana necesita p1 y p2."}
    o = opciones(p1=_pt(p1) if p1 else None, p2=_pt(p2) if p2 else None, categoria=categoria, tablero=tablero)
    return _ejecutar(forma("iel:api-info", o), 120)


@app.tool()
def iel_configurar(valores: dict[str, Any]) -> dict:
    """ELÉCTRICA. Configuración IEL del dibujo: ESC (escala, 75 por omisión), UNI ("m"/"mm"), TXH (altura de
    texto en mm de papel), FSIMB (factor de símbolos), SEPCTO (separador TB.15), RGB, SISTEMA (1F-3H...),
    VFF/VFN (tensiones), PROY, UBIC, PROP, DISENO, TABACT (tablero activo). Si cambia escala o texto, ajusta las
    etiquetas de circuito. Devuelve los valores anteriores."""
    return _ejecutar(forma("iel:api-config", valores))


@app.tool()
def iel_tablero(punto: Punto, clave: Optional[str] = None, sistema: Optional[str] = None,
                alimenta_de: Optional[str] = None, desc: Optional[str] = None, angulo: Optional[float] = None,
                activo: Optional[bool] = None) -> dict:
    """ELÉCTRICA. Tablero / centro de carga (como IELTABLERO) con su letrero TABLERO "B". clave: TA, TB... (por
    omisión la siguiente libre); sistema: 1F-2H, 1F-3H, 2F-3H, 3F-4H; alimenta_de: clave del tablero que lo
    alimenta ("" = acometida); activo (True): queda como tablero de las salidas nuevas."""
    return _ejecutar(_f_iel_tablero(punto, clave, sistema, alimenta_de, desc, angulo, activo))


@app.tool()
def iel_salida(tipo: str, punto: Punto, angulo: Optional[float] = None, w: Optional[float] = None,
               tablero: Optional[str] = None, circuito: Optional[str] = None, desc: Optional[str] = None,
               polos: Optional[int] = None) -> dict:
    """ELÉCTRICA. Contacto o salida (como IELSALIDA): tipo de iel_catalogo (CONT, GFCI, C220, EQUIPO, VYD, CAJA,
    VARILLA...). Contactos y equipos llevan w (W o VA; por omisión el último usado), tablero (por omisión el
    activo) y circuito ("15"; vacío = sin asignar), y su etiqueta TB.15 queda ligada. EQUIPO: desc ("MINISPLIT
    REC. 1") y polos (1 = 127 V, 2 = 220 V, 3 = trifásico). Ángulo en grados."""
    return _ejecutar(_f_iel_salida(tipo, punto, angulo, w, tablero, circuito, desc, polos))


@app.tool()
def iel_luminaria(bloque: str, punto: Punto, angulo: Optional[float] = None, w: Optional[float] = None,
                  tablero: Optional[str] = None, circuito: Optional[str] = None,
                  zona: Optional[str] = None) -> dict:
    """ELÉCTRICA. Luminaria (como IELLUM): bloque del catálogo o del dibujo (L-01, L-04, TIRALED, SALIDA PLAFON,
    VENT-01...), w, tablero, circuito y zona de apagado (la clave del apagador que la controla). Llena los
    atributos NOMBRE, ZONA y CTO del bloque."""
    return _ejecutar(_f_iel_luminaria(bloque, punto, angulo, w, tablero, circuito, zona))


@app.tool()
def iel_apagador(tipo: str, punto: Punto, angulo: Optional[float] = None, zona: Optional[str] = None,
                 igual: Optional[str] = None, luminarias: Optional[list[str]] = None) -> dict:
    """ELÉCTRICA. Apagador (como IELAPAG): tipo APAG1 (sencillo), APAG3 (3 vías), APAG4, CVENT, FOTOC. zona: clave
    de apagado (por omisión la siguiente libre); igual: handle de otro apagador para usar su zona (escalera);
    luminarias: handles de las luminarias que controla (toman la misma zona)."""
    return _ejecutar(_f_iel_apagador(tipo, punto, angulo, zona, igual, luminarias))


@app.tool()
def iel_datos(handles: list[str], w: Optional[float] = None, tablero: Optional[str] = None,
              circuito: Optional[str] = None, zona: Optional[str] = None, desc: Optional[str] = None,
              nombre: Optional[str] = None, polos: Optional[int] = None) -> dict:
    """ELÉCTRICA. Cambia datos de varias salidas ya puestas sin borrarlas (como IELDATOS): w, tablero, circuito,
    zona, desc, nombre, polos. Rehace sus etiquetas de circuito. Úsalo para armar circuitos: mismo tablero y
    número a las salidas del circuito. Devuelve cuántas cambió."""
    if all(v is None for v in (w, tablero, circuito, zona, desc, nombre, polos)):
        return {"ok": False, "error": "Indique qué cambiar: w, tablero, circuito, zona, desc, nombre o polos."}
    return _ejecutar(_f_iel_datos(handles, w, tablero, circuito, zona, desc, nombre, polos))


@app.tool()
def iel_mover(handle: str, punto: Optional[Punto] = None, dx: Optional[float] = None, dy: Optional[float] = None,
              angulo: Optional[float] = None) -> dict:
    """ELÉCTRICA. Mueve o gira una salida, luminaria, apagador o tablero sin borrarlo (conserva datos y handle):
    punto (nuevo punto de inserción) o dx/dy; angulo en grados. Su etiqueta de circuito o letrero se mueve igual."""
    if punto is not None and (dx is not None or dy is not None):
        return {"ok": False, "error": "Use punto o dx/dy, no los dos."}
    if punto is None and dx is None and dy is None and angulo is None:
        return {"ok": False, "error": "Indique punto, dx/dy o angulo."}
    return _ejecutar(_f_iel_mover(handle, punto, dx, dy, angulo))


@app.tool()
def iel_borrar(handles: list[str]) -> dict:
    """ELÉCTRICA. Borra símbolos por handle junto con su etiqueta de circuito o letrero ligado."""
    return _ejecutar(forma("iel:api-borrar", list(handles)))


@app.tool()
def iel_reconocer(handles: Optional[list[str]] = None, p1: Optional[Punto] = None,
                  p2: Optional[Punto] = None) -> dict:
    """ELÉCTRICA. Da datos IEL a un plano dibujado a mano (como IELRECONOCER): luminarias (atributos NOMBRE/ZONA/
    CTO), apagadores (ZONA), contactos y equipos (toma el texto TB.15 más cercano) y tableros (letrero TABLERO "B").
    Mejor con una ventana p1-p2 de las plantas: si se revisa todo el modelo también cuenta los símbolos de
    simbologías y detalles. Devuelve cuántos reconoció."""
    if (p1 is None) != (p2 is None):
        return {"ok": False, "error": "La ventana necesita p1 y p2."}
    o = opciones(handles=list(handles) if handles else None, p1=_pt(p1) if p1 else None, p2=_pt(p2) if p2 else None)
    return _ejecutar(forma("iel:api-reconocer", o), 180)


@app.tool()
def iel_resumen(csv: bool = False) -> dict:
    """ELÉCTRICA, SOLO LECTURA (salvo csv). Salidas y carga (W) por tablero y circuito, carga total y salidas sin
    circuito (como IELRESUMEN). csv=True guarda <dibujo>_circuitos.csv junto al DWG."""
    return _ejecutar(forma("iel:api-resumen", opciones(csv="T" if csv else None)), 120)


@app.tool()
def iel_etiquetas() -> dict:
    """ELÉCTRICA. Vuelve a escribir todas las etiquetas de circuito (TB.15) del dibujo (como IELETQ)."""
    return _ejecutar(forma("iel:api-etiquetas"), 120)


@app.tool()
def iel_simbologia(punto: Punto, plano: str = "Todo") -> dict:
    """ELÉCTRICA. Cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN (como IELSIMBOLOGIA) con esquina superior izquierda en
    punto. plano: Alumbrado, Contactos, Fuerza o Todo. Devuelve el número de renglones."""
    return _ejecutar(forma("iel:api-simbologia", _pt(punto), opciones(plano=plano)), 120)


@app.tool()
def iel_canalizacion(puntos: list[Punto], tipo: str = "LOSA", diametro: Optional[Any] = None,
                     circuitos: Optional[Any] = None, cables: Optional[str] = None, curvas: str = "RADIO",
                     bulge: Optional[Any] = None, etiqueta: bool = True, texto: Optional[str] = None) -> dict:
    """ELÉCTRICA. Dibuja una tubería conduit como polilínea con datos IEL y devuelve su handle.
    puntos: [[x,y],...] (quiebres, en orden). tipo: "LOSA" (capa IE-CANLZ-LOSA, continua) o "PISO"
    (IE-CANLZ-PISO, discontinua). diametro: 16, 21, 27, 35, 41 o 53 mm, o "AUTO". circuitos: "TA.3, TA.5" o
    lista. Varios circuitos pueden ir en UN solo tubo: da todos sus circuitos y todos sus cables.
    cables: "2-12, 1-12d, 2-10" (cantidad-calibre AWG; d = desnudo). Con cables y sin diametro, el diámetro sale solo
    por llenado NOM Cap. 10 (THW-LS en tubo pared delgada: 53 % un conductor, 31 % dos, 40 % tres o más); si das
    un diámetro que no alcanza, avisa. La respuesta trae llenado_pct. curvas: "RADIO" = curva en cada quiebre con el radio de la NOM-001-SEDE
    Cap. 10 Tabla 2 para ese diámetro (16→102, 21→127, 27→152, 35→203, 41→254, 53→305 mm); "ARCO" = cada tramo
    curvo con bulge (número o lista por tramo; 0.25 por omisión; signo + = curva a la derecha del avance); "NO" =
    recta. etiqueta=True pone circuitos, cables y diámetro sobre el tramo más largo (texto = etiqueta propia)."""
    if len(puntos) < 2:
        return {"ok": False, "error": "Hacen falta al menos 2 puntos."}
    return _ejecutar(_f_iel_canalizacion(puntos, tipo, diametro, circuitos, cables, curvas, bulge, etiqueta, texto))


@app.tool()
def iel_canalizaciones_info(handles: Optional[list[str]] = None, p1: Optional[Punto] = None,
                            p2: Optional[Punto] = None, circuito: Optional[str] = None) -> dict:
    """ELÉCTRICA, SOLO LECTURA. Canalizaciones IEL ya dibujadas: handle, tipo, diámetro, circuitos, cables, curvas,
    longitud, puntos (de control, sin los arcos de las curvas: son los que acepta iel_modificar_canalizacion),
    vértices [x,y,bulge] y etiqueta. Filtros: handles, ventana p1-p2 (algún vértice dentro), circuito (texto que
    contenga, p. ej. "TA.3"). sin_datos_iel = líneas en capas IE-CANLZ* dibujadas a mano."""
    if (p1 is None) != (p2 is None):
        return {"ok": False, "error": "La ventana necesita p1 y p2."}
    o = opciones(handles=list(handles) if handles else None, p1=_pt(p1) if p1 else None,
                 p2=_pt(p2) if p2 else None, circuito=circuito)
    return _ejecutar(forma("iel:api-canales", o), 120)


@app.tool()
def iel_modificar_canalizacion(handle: str, puntos: Optional[list[Punto]] = None, dx: Optional[float] = None,
                               dy: Optional[float] = None, tipo: Optional[str] = None,
                               diametro: Optional[Any] = None, circuitos: Optional[Any] = None,
                               cables: Optional[str] = None, curvas: Optional[str] = None,
                               bulge: Optional[Any] = None, etiqueta: Optional[bool] = None,
                               texto: Optional[str] = None) -> dict:
    """ELÉCTRICA. Cambia una canalización sin borrarla (conserva handle y datos): puntos nuevos (de control) o
    dx/dy para trasladarla, y cualquiera de tipo, diametro, circuitos, cables, curvas, bulge, etiqueta, texto.
    Rehace las curvas y la etiqueta. Un texto vacío ("") quita cables o texto propio."""
    if puntos is not None and (dx is not None or dy is not None):
        return {"ok": False, "error": "Use puntos o dx/dy, no los dos."}
    if puntos is not None and len(puntos) < 2:
        return {"ok": False, "error": "Hacen falta al menos 2 puntos."}
    return _ejecutar(_f_iel_modificar_canalizacion(handle, puntos, dx, dy, tipo, diametro, circuitos, cables,
                                                   curvas, bulge, etiqueta, texto))


@app.tool()
def iel_borrar_entidades(handles: Optional[list[str]] = None, capas: Optional[Any] = None,
                         p1: Optional[Punto] = None, p2: Optional[Punto] = None, modo: str = "DENTRO",
                         tipos: Optional[str] = None, contar: bool = False) -> dict:
    """ELÉCTRICA, LIMPIEZA. Borra entidades cualesquiera del modelo (también las que no son IEL: tuberías y textos
    dibujados a mano). Por handles, o por capas ("IE-CANLZ-NORMAL,IE-*-TEXT" o lista, con comodines) dentro de la
    ventana p1-p2 (obligatoria con capas). modo: "DENTRO" (completa dentro) o "CRUCE" (basta que la toque).
    tipos: filtro DXF opcional ("LWPOLYLINE,LINE,TEXT,MTEXT"). contar=True solo cuenta, no borra: úsalo primero.
    Con un símbolo IEL se borra también su etiqueta ligada. Se deshace con un solo U."""
    if not handles and not capas:
        return {"ok": False, "error": "Indique handles, o capas con la ventana p1 p2."}
    if capas and not handles and (p1 is None or p2 is None):
        return {"ok": False, "error": "Con capas hace falta la ventana p1 y p2."}
    if isinstance(capas, (list, tuple)):
        capas = ",".join(str(c) for c in capas)
    o = opciones(handles=list(handles) if handles else None, capas=capas, p1=_pt(p1) if p1 else None,
                 p2=_pt(p2) if p2 else None, modo=modo, tipos=tipos, contar="T" if contar else None)
    return _ejecutar(forma("iel:api-borrar-ent", o), 120)


@app.tool()
def iel_tiro(punto: Optional[Punto] = None, sentido: str = "SUBE", destino: Optional[str] = None,
             circuitos: Optional[Any] = None, cables: Optional[str] = None, diametro: Optional[Any] = None,
             angulo: Optional[float] = None, etiqueta: Optional[bool] = None, texto: Optional[str] = None,
             handle: Optional[str] = None) -> dict:
    """ELÉCTRICA. Tubería que SUBE o BAJA entre plantas (círculo con punto y flecha hacia fuera = sube, hacia
    dentro = baja), con etiqueta «SUBE A AZOTEA  TA.14-16  4-12, 1-12d  Ø16 mm». En la planta baja pon SUBE donde
    termina el tubo horizontal y en la azotea BAJA (o SUBE DE ...) en el mismo punto, y de ahí la canalización al
    equipo. destino: texto libre («A AZOTEA», «DE PLANTA BAJA»). cables y diametro como en iel_canalizacion
    (sin diametro y con cables, sale por llenado NOM). Con handle cambia los datos de uno ya puesto (sin punto)."""
    if handle is None and punto is None:
        return {"ok": False, "error": "Indique punto (o handle para cambiar uno ya puesto)."}
    return _ejecutar(_f_iel_tiro(punto, sentido, destino, circuitos, cables, diametro, angulo, etiqueta, texto,
                                 handle))


@app.tool()
def iel_anotativo(escala: Optional[int] = None, desactivar: bool = False) -> dict:
    """ELÉCTRICA. Sin parámetros: activa los textos anotativos y convierte los textos IEL ya dibujados (etiquetas de
    circuito, letreros de tablero, etiquetas de tubería) a la escala «IEL 1:xx» del dibujo. escala=15 agrega
    «IEL 1:15» a los textos anotativos (para una ventana de detalle). desactivar=True: los nuevos ya no serán
    anotativos. Los símbolos no son anotativos: se reescalan al cambiar la escala con iel_configurar."""
    o = opciones(escala=escala, desactivar="T" if desactivar else None)
    return _ejecutar(forma("iel:api-anotativo", o), 120)


@app.tool()
def iel_tablero_ref(clave: str, punto: Punto, angulo: Optional[float] = None) -> dict:
    """ELÉCTRICA. Pone el tablero ya existente (TA...) como referencia gráfica en otra planta (p. ej. la de fuerza):
    mismo bloque y letrero, sin duplicar sus datos. No cuenta otra vez en resumen ni simbología."""
    return _ejecutar(_f_iel_tablero_ref(clave, punto, angulo))


@app.tool()
def iel_centrar_bloques(bloques: Optional[list[str]] = None) -> dict:
    """ELÉCTRICA. Pasa el punto base de bloques al centro de su círculo más grande sin mover lo que ya está
    dibujado (corrige cada inserción). Sin bloques: apagadores (sencillo, 3 y 4 vías), control de ventilador y
    fotocelda que haya en el dibujo. Los bloques dinámicos no se tocan (se avisa)."""
    return _ejecutar(forma("iel:api-centrar", opciones(bloques=list(bloques) if bloques else None)), 120)


@app.tool()
def iel_lote(operaciones: list[dict[str, Any]]) -> dict:
    """ELÉCTRICA. Varias piezas en un solo paso de deshacer. Cada operación:
    {"operacion": "tablero"|"salida"|"luminaria"|"apagador"|"datos"|"mover"|"canalizacion"|
    "modificar_canalizacion"|"tablero_ref"|"tiro", ...los mismos parámetros que la herramienta iel_ de ese nombre}.
    Si una falla, las demás siguen.
    Ojo: un apagador en el mismo lote no puede usar los handles de luminarias creadas en ese lote; póngalas antes
    o ligue la zona dando a las luminarias la misma zona."""
    formas = []
    for i, op in enumerate(operaciones):
        op = dict(op)
        f = _LOTE_IEL.get(str(op.pop("operacion", "") or "").lower())
        if not f:
            return {"ok": False, "error": f"Operación {i + 1}: falta \"operacion\" (tablero, salida, luminaria, "
                                          "apagador, datos, mover, canalizacion, modificar_canalizacion, "
                                          "tablero_ref o tiro)."}
        try:
            formas.append(f(**op))
        except TypeError as e:
            return {"ok": False, "error": f"Operación {i + 1}: {e}"}
    return _ejecutar("(iel:api-lote (" + " ".join(formas) + "))", 30 + 10 * len(formas))


@app.tool()
def autocad_insertar_archivo(ruta: str, punto: Punto, escala: float = 1.0, angulo: Optional[float] = None,
                             explotar: bool = True, capa: Optional[str] = None) -> dict:
    """Inserta un DXF o DWG de la PC de XAVIER (ruta completa, p. ej. D:\\...\\cuadro.dxf) con su origen (0,0) en
    punto (SCU universal). Lo explota (explotar=True): cada línea, texto y tabla conserva la capa que traía, y no
    queda bloque. escala: factor (1 = las unidades del archivo son las del dibujo). capa: solo para lo que venga
    en la capa 0. Devuelve objetos, capas y el contorno p1-p2. Para cuadros de cargas, unifilares y detalles
    armados con scripts: guárdalos en la carpeta del proyecto y mételos con esto (se deshace con un solo U)."""
    if not str(ruta).lower().endswith((".dxf", ".dwg")):
        return {"ok": False, "error": "Solo archivos .dxf o .dwg."}
    o = opciones(escala=float(escala), ang=angulo, explotar=None if explotar else "NO", capa=capa)
    return _ejecutar(forma("iel:api-insertar-archivo", str(ruta), _pt(punto), o), 180)


@app.tool()
def autocad_zoom_extension() -> dict:
    """Zoom a la extensión del dibujo (para que XAVIER vea lo dibujado)."""
    try:
        enviar_comando("_.ZOOM _E ")
        return {"ok": True}
    except ErrorAutoCAD as e:
        return {"ok": False, "error": str(e)}


def main() -> None:
    app.run()


if __name__ == "__main__":
    main()
