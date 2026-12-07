# -*- coding: utf-8 -*-
"""
Instalaciones NTC — Hidráulica, sanitaria, pluvial, gas y contra incendio sobre planos arquitectónicos.

Ejecutar:  python app.py
Compilar:  ver compilar_exe.bat
"""
import math
import os
import sys
import json
import tkinter as tk
import tkinter.font as tkfont
from tkinter import filedialog, messagebox, ttk

import customtkinter as ctk
from PIL import ImageTk

import calculos as C
import catalogos as K
import dxf as D
import fondo as F
from modelo import Proyecto, proyecto_nuevo, dist_punto_segmento

APP_NOMBRE = "Instalaciones NTC"
APP_VERSION = "2.7.0"
EXT = ".hidro"

# ---------------------------------------------------------------- paleta ---
BG = "#E6E9EC"
PANEL = "#FFFFFF"
PANEL_2 = "#F4F6F8"
INK = "#22272E"
MUTED = "#5B6470"
LINE = "#D6DAE0"
STEEL = "#2F5D7C"
STEEL_H = "#244A63"
OK = "#2E7D4F"
NO = "#C23B22"
WARN = "#B7791F"
SEL = "#F28C28"
FONDO_PAR = "#F2F5F8"


def recurso(nombre):
    base = getattr(sys, "_MEIPASS", os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(base, nombre)


def elegir_fuente(preferidas, respaldo="Helvetica"):
    try:
        disp = set(tkfont.families())
    except Exception:
        return respaldo
    for f in preferidas:
        if f in disp:
            return f
    return respaldo


def aclarar(hexcol, f):
    h = hexcol.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    r, g, b = (int(c + (255 - c) * f) for c in (r, g, b))
    return f"#{r:02x}{g:02x}{b:02x}"


def num(txt, defecto=None):
    try:
        return float(str(txt).replace(",", ".").strip())
    except (ValueError, TypeError):
        return defecto


ETAPAS_REG = ["1.ª etapa · alta regulada", "2.ª etapa · baja regulada", "Etapa única · baja regulada"]

HERRAMIENTAS = {
    "edif": [("sel", "Seleccionar"), ("calibrar", "Calibrar escala"), ("mover", "Mover fondo"),
             ("ajuste", "Punto de ajuste")],
    "hid": [("sel", "Seleccionar"), ("tubo", "Tubería"), ("mueble", "Mueble"), ("fuente", "Fuente"),
            ("vert", "Subida / bajada"), ("acc", "Accesorio"), ("borrar", "Borrar")],
    "sp": [("sel", "Seleccionar"), ("tubo", "Tubería"), ("mueble", "Mueble / coladera"), ("fuente", "Descarga"),
           ("registro", "Registro"), ("vert", "Bajada"), ("borrar", "Borrar")],
    "gas": [("sel", "Seleccionar"), ("tubo", "Tubería"), ("mueble", "Aparato"), ("fuente", "Tanque / medidor"),
            ("regulador", "Regulador"), ("vert", "Subida / bajada"), ("acc", "Accesorio"), ("borrar", "Borrar")],
    "pci": [("sel", "Seleccionar"), ("tubo", "Tubería"), ("mueble", "Hidrante"), ("fuente", "Bomba / tanque"),
            ("vert", "Subida / bajada"), ("acc", "Accesorio"), ("borrar", "Borrar")],
}

AYUDA_HERR = {
    "sel": "Clic para seleccionar y editar. Arrastre para mover un nodo o mueble. Rueda: zoom; botón central o arrastre en vacío: desplazar.",
    "tubo": "Clic en puntos sucesivos para trazar; se une a nodos, muebles y tramos existentes. Orto (F8): Libre / 90° / 45°; Mayús lo invierte un momento. Clic derecho o Esc: terminar.",
    "mueble": "Clic para colocar el mueble elegido en el panel izquierdo.",
    "fuente": "Clic en un nodo o en un punto libre para colocar la fuente o descarga.",
    "regulador": "Clic sobre la tubería de gas para poner un regulador; en sus propiedades elija 1.ª etapa (alta "
                 "regulada), 2.ª etapa (baja regulada) o etapa única. Puede poner los que necesite.",
    "vert": "Clic en un nodo o punto: crea el tramo vertical hacia el nivel destino elegido en el panel izquierdo. "
            "Los dos extremos quedan con el nombre de la columna (SAF-1, BAN-2…).",
    "borrar": "Clic sobre un tramo, nodo o mueble para borrarlo.",
    "ajuste": "Clic en un punto que se repite en todas las plantas (esquina de muro, cruce de ejes, columna). La "
              "primera vez fija el punto base; en los demás niveles, clic en el mismo punto y el plano se empalma.",
    "acc": "Clic sobre una tubería o un nodo para colocar el accesorio elegido en el panel (válvula, medidor…). "
           "Su pérdida es K·v²/2g.",
    "registro": "Clic sobre el albañal para colocar un registro (cada 10 m como máximo y en cada cambio de "
                "dirección). Su medida sale de la profundidad: 40×60 cm hasta 1 m, 50×70 hasta 2 m, 60×80 más.",
    "calibrar": "Clic en dos puntos del plano de distancia conocida; después capture la distancia real.",
    "mover": "Arrastre para mover el plano de fondo de este nivel.",
}


# ======================================================================
class App(ctk.CTk):
    def __init__(self):
        super().__init__()
        ctk.set_appearance_mode("light")
        self.title(f"{APP_NOMBRE} — Instalaciones hidráulicas, sanitarias, pluviales y de gas")
        self.geometry("1500x900")
        self.minsize(1200, 720)
        self.configure(fg_color=BG)
        try:
            if os.name == "nt":
                self.iconbitmap(recurso("icono.ico"))
        except Exception:
            pass
        disp = elegir_fuente(["Bahnschrift", "Segoe UI Semibold", "DejaVu Sans"])
        cuerpo = elegir_fuente(["Segoe UI", "DejaVu Sans"])
        self.f_marca = ctk.CTkFont(family=disp, size=22, weight="bold")
        self.f_h2 = ctk.CTkFont(family=disp, size=15, weight="bold")
        self.f_h3 = ctk.CTkFont(family=disp, size=13)
        self.f_txt = ctk.CTkFont(family=cuerpo, size=12)
        self.f_txt_b = ctk.CTkFont(family=cuerpo, size=12, weight="bold")
        self.f_estado = ctk.CTkFont(family=disp, size=14, weight="bold")
        self.fam_cuerpo = cuerpo

        import ejemplo
        self.pr = ejemplo.crear()
        self.ruta = None
        self.res = {}
        self.pestana = "hid"
        self.sis = "af"
        self.modo_ret = False        # «Retorno»: se dibuja tubería de recirculación de agua caliente
        self._idx_vert = {}          # índice de vértices del DXF de fondo (punto de ajuste)
        self.herr = "sel"
        self.nivel_id = self.pr.d["niveles"][0]["id"]
        self.ref_id = None
        self.z, self.panx, self.pany = 60.0, 80.0, 80.0
        self.sel = None              # ("tramo"|"nodo"|"mueble", id)
        self.ultimo = None           # último nodo al trazar tubería
        self.calib = []
        self.arrastre = None
        self.cache_fondo = {}
        self._foto = None
        self._hist, self._hist_pos = [], -1
        self._pend = None
        self.tipo_mueble = {"hid": "wc_t", "sp": "col", "gas": "estufa", "pci": "hidr"}
        self.tipo_fuente = {s: K.FUENTES[s][0][0] for s in K.FUENTES}
        self.destino_id = None
        self.tipo_acc = "v_comp"
        self.vista_res = "Tramos"
        # qué se muestra en el plano (casillas de «Ver en el plano»)
        self.ver = {k: tk.BooleanVar(value=v) for k, v in (
            ("vel", False), ("pres", False), ("grosor", True), ("num", False), ("diam", True), ("mat", False),
            ("gasto", False), ("datos", False), ("nnod", False))}

        self.grid_columnconfigure(1, weight=1)
        self.grid_rowconfigure(2, weight=1)
        self._estilo_tabla()
        self._construir_encabezado()
        self._construir_pestanas()
        self._construir_panel()
        self._construir_trabajo()
        self._registrar()
        self.cambiar_pestana("Hidráulica")
        self.after(700, self.ajustar_vista)
        self.bind_all("<Control-z>", lambda e: self.deshacer())
        self.bind_all("<Control-y>", lambda e: self.rehacer())
        self.bind_all("<Escape>", lambda e: self.terminar_trazo())
        self.bind_all("<F8>", self._alternar_orto)
        self.bind_all("<Delete>", self._tecla_borrar)

    # ------------------------------------------------------------ estilos --
    def _estilo_tabla(self):
        st = ttk.Style(self)
        try:
            st.theme_use("clam")
        except tk.TclError:
            pass
        st.configure("R.Treeview", background=PANEL, fieldbackground=PANEL, foreground=INK, rowheight=24,
                     font=(self.fam_cuerpo, 10), borderwidth=0)
        st.configure("R.Treeview.Heading", background=PANEL_2, foreground=MUTED, font=(self.fam_cuerpo, 10, "bold"),
                     relief="flat", borderwidth=0)
        st.map("R.Treeview", background=[("selected", "#A9C6DE")], foreground=[("selected", INK)])

    # ------------------------------------------------------------ layout --
    def _construir_encabezado(self):
        top = ctk.CTkFrame(self, fg_color=PANEL, corner_radius=0, height=64)
        top.grid(row=0, column=0, columnspan=2, sticky="ew")
        top.grid_columnconfigure(2, weight=1)
        logo = tk.Canvas(top, width=40, height=34, bg=PANEL, highlightthickness=0)
        logo.grid(row=0, column=0, padx=(20, 10), pady=14)
        logo.create_rectangle(0, 8, 40, 14, fill=K.SISTEMAS["af"]["color"], outline="")
        logo.create_rectangle(0, 20, 40, 26, fill=K.SISTEMAS["ac"]["color"], outline="")
        logo.create_rectangle(26, 0, 32, 34, fill=K.SISTEMAS["san"]["color"], outline="")
        logo.create_oval(6, 0, 18, 12, fill=K.SISTEMAS["pluv"]["color"], outline="")
        logo.create_rectangle(4, 28, 18, 34, fill=K.SISTEMAS["gas"]["color"], outline="")

        marca = ctk.CTkFrame(top, fg_color="transparent")
        marca.grid(row=0, column=1, sticky="w")
        fila = ctk.CTkFrame(marca, fg_color="transparent")
        fila.pack(anchor="w")
        ctk.CTkLabel(fila, text=APP_NOMBRE, font=self.f_marca, text_color=INK).pack(side="left")
        ctk.CTkLabel(fila, text=f" v{APP_VERSION} ", font=self.f_txt_b, text_color="white", fg_color=STEEL,
                     corner_radius=6, height=20).pack(side="left", padx=(8, 0), pady=(4, 0))
        ctk.CTkLabel(marca, text="Hidráulica, sanitaria, pluvial, gas y contra incendio · NTC CDMX / NOM",
                     font=self.f_txt, text_color=MUTED).pack(anchor="w")

        centro = ctk.CTkFrame(top, fg_color="transparent")
        centro.grid(row=0, column=2, sticky="e", padx=10)
        ctk.CTkLabel(centro, text="Proyecto", font=self.f_txt, text_color=MUTED).pack(side="left", padx=(0, 6))
        self.var_nombre = tk.StringVar(value=self.pr.d["nombre"])
        ctk.CTkEntry(centro, textvariable=self.var_nombre, width=220, font=self.f_txt, fg_color=PANEL_2,
                     border_color=LINE).pack(side="left")
        self.var_nombre.trace_add("write", lambda *a: self.pr.d.__setitem__("nombre", self.var_nombre.get()))

        botones = ctk.CTkFrame(top, fg_color="transparent")
        botones.grid(row=0, column=3, sticky="e", padx=(0, 16))
        est = dict(fg_color=PANEL_2, hover_color=LINE, text_color=INK, font=self.f_txt, border_width=1,
                   border_color=LINE, corner_radius=8, height=34)
        b_u = ctk.CTkButton(botones, text="↶", width=38, command=self.deshacer, **est)
        b_u.pack(side="left", padx=(0, 2))
        b_r = ctk.CTkButton(botones, text="↷", width=38, command=self.rehacer, **est)
        b_r.pack(side="left", padx=(0, 10))
        _Tooltip(b_u, "Deshacer (Ctrl+Z)")
        _Tooltip(b_r, "Rehacer (Ctrl+Y)")
        ctk.CTkButton(botones, text="Nuevo", width=70, command=self.nuevo, **est).pack(side="left", padx=3)
        ctk.CTkButton(botones, text="Abrir…", width=70, command=self.abrir, **est).pack(side="left", padx=3)
        ctk.CTkButton(botones, text="Guardar", width=80, command=self.guardar, **est).pack(side="left", padx=3)
        ctk.CTkButton(botones, text="Parámetros", width=96, command=lambda: _DialogoParametros(self),
                      **est).pack(side="left", padx=3)
        self.var_auto = tk.BooleanVar(value=bool(leer_config().get("calculo_auto", False)))
        ctk.CTkCheckBox(botones, text="Auto", variable=self.var_auto, font=self.f_txt, text_color=INK,
                        checkbox_width=16, checkbox_height=16, fg_color=STEEL, width=60,
                        command=self._cambiar_auto).pack(side="left", padx=(10, 0))
        self.btn_calc = ctk.CTkButton(botones, text="Calcular", width=100, height=34, corner_radius=8,
                                      fg_color="#2E7D4F", hover_color="#256641", font=self.f_txt_b,
                                      command=self.calcular)
        self.btn_calc.pack(side="left", padx=(4, 0))
        ctk.CTkButton(botones, text="Memoria (Word)", width=140, height=34, corner_radius=8, fg_color=STEEL,
                      hover_color=STEEL_H, font=self.f_txt_b, command=self.memoria).pack(side="left", padx=(10, 0))

    def _construir_pestanas(self):
        barra = ctk.CTkFrame(self, fg_color=BG, corner_radius=0)
        barra.grid(row=1, column=0, columnspan=2, sticky="ew", padx=16, pady=(10, 0))
        self.var_pestana = tk.StringVar(value="Hidráulica")
        self.sel_pestana = ctk.CTkSegmentedButton(
            barra, values=[p[1] for p in K.PESTANAS], variable=self.var_pestana, command=self.cambiar_pestana,
            font=self.f_txt_b, height=34, corner_radius=8, fg_color=LINE, selected_color="#A9C6DE",
            selected_hover_color="#98BAD6", unselected_color=PANEL_2, unselected_hover_color=LINE, text_color=INK)
        self.sel_pestana.pack(side="left")
        self.lbl_coord = ctk.CTkLabel(barra, text="", font=self.f_txt, text_color=MUTED)
        self.lbl_coord.pack(side="right")
        self.var_orto = tk.StringVar(value=leer_config().get("orto", "90°"))
        ctk.CTkSegmentedButton(
            barra, values=["Libre", "90°", "45°"], variable=self.var_orto, command=self._cambiar_orto,
            font=self.f_txt, height=30, corner_radius=8, fg_color=LINE, selected_color="#A9C6DE",
            selected_hover_color="#98BAD6", unselected_color=PANEL_2, unselected_hover_color=LINE,
            text_color=INK).pack(side="right", padx=(0, 14))
        ctk.CTkLabel(barra, text="Orto (F8):", font=self.f_txt, text_color=MUTED).pack(side="right", padx=(0, 6))

    def _construir_panel(self):
        self.panel = ctk.CTkScrollableFrame(self, width=330, fg_color=BG, corner_radius=0,
                                            scrollbar_button_color=LINE)
        self.panel.grid(row=2, column=0, sticky="nsw", padx=(16, 8), pady=(10, 16))
        self.panel.grid_columnconfigure(0, weight=1)

    def _construir_trabajo(self):
        der = ctk.CTkFrame(self, fg_color="transparent")
        der.grid(row=2, column=1, sticky="nsew", padx=(0, 16), pady=(10, 16))
        der.grid_columnconfigure(0, weight=1)
        der.grid_rowconfigure(2, weight=1)

        # estado
        est = ctk.CTkFrame(der, fg_color=PANEL, corner_radius=10, border_width=1, border_color=LINE)
        est.grid(row=0, column=0, sticky="ew", pady=(0, 10))
        est.grid_columnconfigure(1, weight=1)
        self.punto = tk.Canvas(est, width=14, height=14, bg=PANEL, highlightthickness=0)
        self.punto.grid(row=0, column=0, padx=(16, 8), pady=12)
        self.lbl_estado = ctk.CTkLabel(est, text="", font=self.f_estado, text_color=INK, anchor="w")
        self.lbl_estado.grid(row=0, column=1, sticky="w")
        self.lbl_estado2 = ctk.CTkLabel(est, text="", font=self.f_txt, text_color=MUTED, anchor="e")
        self.lbl_estado2.grid(row=0, column=2, sticky="e", padx=16)

        # barra de herramientas
        hb = ctk.CTkFrame(der, fg_color=PANEL, corner_radius=10, border_width=1, border_color=LINE)
        hb.grid(row=1, column=0, sticky="ew", pady=(0, 10))
        ctk.CTkLabel(hb, text="Nivel", font=self.f_txt, text_color=MUTED).pack(side="left", padx=(14, 6), pady=8)
        self.var_nivel = tk.StringVar()
        self.om_nivel = ctk.CTkOptionMenu(hb, variable=self.var_nivel, values=["-"], width=170, font=self.f_txt,
                                          dropdown_font=self.f_txt, fg_color="#E4EEF5", button_color=STEEL,
                                          button_hover_color=STEEL_H, text_color=STEEL_H, dynamic_resizing=False,
                                          command=self._elegir_nivel)
        self.om_nivel.pack(side="left")
        self.var_herr = tk.StringVar()
        self.sel_herr = ctk.CTkSegmentedButton(hb, values=["-"], variable=self.var_herr, command=self._elegir_herr,
                                               font=self.f_txt, height=30, corner_radius=8, fg_color=LINE,
                                               selected_color=STEEL, selected_hover_color=STEEL_H,
                                               unselected_color=PANEL_2, unselected_hover_color=LINE,
                                               text_color=INK)
        self.sel_herr.pack(side="left", padx=14)
        ctk.CTkButton(hb, text="Ajustar vista", width=100, height=30, fg_color=PANEL_2, hover_color=LINE,
                      text_color=INK, border_width=1, border_color=LINE, font=self.f_txt,
                      command=self.ajustar_vista).pack(side="right", padx=(6, 14))
        ctk.CTkLabel(hb, text="Referencia", font=self.f_txt, text_color=MUTED).pack(side="right", padx=(6, 6))
        self.var_ref = tk.StringVar(value="Ninguna")
        self.om_ref = ctk.CTkOptionMenu(hb, variable=self.var_ref, values=["Ninguna"], width=140, font=self.f_txt,
                                        dropdown_font=self.f_txt, fg_color=PANEL_2, button_color=LINE,
                                        button_hover_color="#9EA6AE", text_color=INK, dynamic_resizing=False,
                                        command=self._elegir_ref)
        self.om_ref.pack(side="right")
        tk.Label(hb, text="", bg=PANEL).pack(side="right")

        # lienzo y resultados en un panel dividido
        self.div = tk.PanedWindow(der, orient="vertical", sashwidth=8, bg=BG, bd=0, sashrelief="flat")
        self.div.grid(row=2, column=0, sticky="nsew")
        marco_cv = ctk.CTkFrame(self.div, fg_color=PANEL, corner_radius=10, border_width=1, border_color=LINE)
        self.cv = tk.Canvas(marco_cv, bg="white", highlightthickness=0, cursor="crosshair")
        self.cv.pack(fill="both", expand=True, padx=4, pady=4)
        self.lbl_ayuda = tk.Label(marco_cv, text="", bg=PANEL, fg=MUTED, anchor="w", font=(self.fam_cuerpo, 9))
        self.lbl_ayuda.pack(fill="x", padx=10, pady=(0, 4))
        self.div.add(marco_cv, stretch="always", minsize=260)

        marco_r = ctk.CTkFrame(self.div, fg_color=PANEL, corner_radius=10, border_width=1, border_color=LINE)
        cab = ctk.CTkFrame(marco_r, fg_color="transparent")
        cab.pack(fill="x", padx=12, pady=(8, 4))
        self.lbl_res = ctk.CTkLabel(cab, text="Resultados", font=self.f_h2, text_color=INK)
        self.lbl_res.pack(side="left")
        self.var_vista = tk.StringVar(value="Tramos")
        ctk.CTkSegmentedButton(cab, values=["Tramos", "Muebles", "Mensajes"], variable=self.var_vista,
                               command=lambda v: self.pintar_resultados(), font=self.f_txt, height=28,
                               corner_radius=8, fg_color=LINE, selected_color="#A9C6DE",
                               selected_hover_color="#98BAD6", unselected_color=PANEL_2,
                               unselected_hover_color=LINE, text_color=INK).pack(side="left", padx=16)
        ctk.CTkButton(cab, text="Copiar a Excel", width=110, height=28, fg_color=PANEL_2, hover_color=LINE,
                      text_color=INK, border_width=1, border_color=LINE, font=self.f_txt,
                      command=self.copiar_tabla).pack(side="right")
        cont = tk.Frame(marco_r, bg=PANEL)
        cont.pack(fill="both", expand=True, padx=10, pady=(0, 10))
        self.tabla = ttk.Treeview(cont, style="R.Treeview", show="headings", selectmode="browse")
        sb = ttk.Scrollbar(cont, orient="vertical", command=self.tabla.yview)
        self.tabla.configure(yscrollcommand=sb.set)
        self.tabla.pack(side="left", fill="both", expand=True)
        sb.pack(side="right", fill="y")
        self.tabla.tag_configure("par", background=FONDO_PAR)
        self.tabla.tag_configure("mal", foreground=NO)
        self.tabla.bind("<<TreeviewSelect>>", self._clic_tabla)
        self.div.add(marco_r, stretch="never", minsize=150, height=250)

        self.cv.bind("<Configure>", lambda e: self.redibujar())
        self.cv.bind("<Button-1>", self._clic)
        self.cv.bind("<B1-Motion>", self._arrastrar)
        self.cv.bind("<ButtonRelease-1>", self._soltar)
        self.cv.bind("<Button-3>", lambda e: self.terminar_trazo())
        self.cv.bind("<Button-2>", self._pan_ini)
        self.cv.bind("<B2-Motion>", self._pan_mov)
        self.cv.bind("<ButtonRelease-2>", lambda e: self.redibujar())
        self.cv.bind("<Motion>", self._mover)
        self.cv.bind("<MouseWheel>", self._rueda)
        self.cv.bind("<Button-4>", lambda e: self._zoom(e.x, e.y, 1.2))
        self.cv.bind("<Button-5>", lambda e: self._zoom(e.x, e.y, 1 / 1.2))

    # ------------------------------------------------------- pestañas --
    def cambiar_pestana(self, nombre):
        for clave, nom, sis in K.PESTANAS:
            if nom == nombre:
                self.pestana = clave
                if sis and self.sis not in sis:
                    self.sis = sis[0]
                if sis and "ac" not in sis:
                    self.modo_ret = False
        self.terminar_trazo()
        self.herr = "sel"
        nombres = [h[1] for h in HERRAMIENTAS[self.pestana]]
        self.sel_herr.configure(values=nombres)
        self.var_herr.set(nombres[0])
        self.sel = None
        self._actualizar_niveles()
        self.construir_panel()
        self.refrescar()
        self._ayuda()

    def _elegir_herr(self, nombre):
        for k, n in HERRAMIENTAS[self.pestana]:
            if n == nombre:
                self.herr = k
        self.terminar_trazo()
        self.calib = []
        self._ayuda()
        self.redibujar()

    def _ayuda(self):
        self.lbl_ayuda.configure(text=AYUDA_HERR.get(self.herr, ""))

    # --------------------------------------------------------- niveles --
    def nivel(self):
        return self.pr.niv[self.nivel_id]

    def _etq_nivel(self, n):
        return f"{n['nombre']}  ({n['elev']:+.2f} m)"

    def _actualizar_niveles(self):
        if self.nivel_id not in self.pr.niv:
            self.nivel_id = self.pr.d["niveles"][0]["id"]
        orden = list(reversed(self.pr.niveles_ordenados()))
        etq = [self._etq_nivel(n) for n in orden]
        self.om_nivel.configure(values=etq)
        self.var_nivel.set(self._etq_nivel(self.nivel()))
        self.om_ref.configure(values=["Ninguna"] + etq)
        if self.ref_id not in self.pr.niv:
            self.ref_id = None
            self.var_ref.set("Ninguna")

    def _elegir_nivel(self, etq):
        for n in self.pr.d["niveles"]:
            if self._etq_nivel(n) == etq:
                self.nivel_id = n["id"]
        self.terminar_trazo()
        self.sel = None
        if self.pestana == "edif":
            self.construir_panel()
        self.redibujar()

    def _elegir_ref(self, etq):
        self.ref_id = None
        for n in self.pr.d["niveles"]:
            if self._etq_nivel(n) == etq:
                self.ref_id = n["id"]
        self.redibujar()

    # ===================================================== panel izquierdo ==
    def _tarjeta(self, titulo):
        t = ctk.CTkFrame(self.panel, fg_color=PANEL, corner_radius=10, border_width=1, border_color=LINE)
        t.grid(row=len(self.panel.grid_slaves()), column=0, sticky="ew", pady=(0, 12))
        t.grid_columnconfigure(1, weight=1)
        ctk.CTkLabel(t, text=titulo, font=self.f_h2, text_color=INK, anchor="w").grid(
            row=0, column=0, columnspan=3, sticky="w", padx=14, pady=(12, 6))
        t._fila = 1
        return t

    def _campo(self, t, etiqueta, valor, unidad="", ayuda=None, ancho=96):
        var = tk.StringVar(value=valor)
        lbl = ctk.CTkLabel(t, text=etiqueta, font=self.f_txt, text_color=MUTED, anchor="w")
        lbl.grid(row=t._fila, column=0, sticky="w", padx=(14, 8), pady=3)
        ctk.CTkEntry(t, textvariable=var, width=ancho, font=self.f_txt, justify="right", fg_color=PANEL_2,
                     border_color=LINE, text_color=INK).grid(row=t._fila, column=1, sticky="e", pady=3)
        ctk.CTkLabel(t, text=unidad, font=self.f_txt, text_color=MUTED, width=50, anchor="w").grid(
            row=t._fila, column=2, sticky="w", padx=(6, 14))
        if ayuda:
            _Tooltip(lbl, ayuda)
        t._fila += 1
        return var

    def _combo(self, t, etiqueta, valores, valor, comando=None, ancho=200):
        var = tk.StringVar(value=valor)
        if etiqueta:
            ctk.CTkLabel(t, text=etiqueta, font=self.f_txt, text_color=MUTED, anchor="w").grid(
                row=t._fila, column=0, sticky="w", padx=(14, 8), pady=3)
        w = ctk.CTkOptionMenu(t, variable=var, values=valores or ["-"], font=self.f_txt, dropdown_font=self.f_txt,
                              fg_color=PANEL_2, button_color=LINE, button_hover_color="#9EA6AE", text_color=INK,
                              width=ancho, dynamic_resizing=False, command=comando)
        w.grid(row=t._fila, column=1 if etiqueta else 0, columnspan=2 if etiqueta else 3, sticky="ew",
               padx=(0 if etiqueta else 14, 14), pady=3)
        t._fila += 1
        return var

    def _boton(self, t, texto, comando, primario=False, col=0, span=3):
        b = ctk.CTkButton(t, text=texto, command=comando, height=30, corner_radius=8, font=self.f_txt_b if primario
                          else self.f_txt, fg_color=STEEL if primario else PANEL_2,
                          hover_color=STEEL_H if primario else LINE, text_color="white" if primario else INK,
                          border_width=0 if primario else 1, border_color=LINE)
        b.grid(row=t._fila, column=col, columnspan=span, sticky="ew", padx=14, pady=3)
        t._fila += 1
        return b

    def _nota(self, t, texto):
        ctk.CTkLabel(t, text=texto, font=self.f_txt, text_color=MUTED, wraplength=290, justify="left",
                     anchor="w").grid(row=t._fila, column=0, columnspan=3, sticky="w", padx=14, pady=(2, 10))
        t._fila += 1

    def construir_panel(self):
        for w in self.panel.winfo_children():
            w.destroy()
        if self.pestana == "edif":
            self._panel_edificio()
        else:
            self._panel_instalacion()
        self.construir_propiedades()

    # ------------------------------------------------------ Conf. Edificio --
    def _panel_edificio(self):
        t = self._tarjeta("Niveles")
        for n in reversed(self.pr.niveles_ordenados()):
            activo = n["id"] == self.nivel_id
            ctk.CTkButton(t, text=f"{n['nombre']}   ·   {n['elev']:+.2f} m", anchor="w", height=28,
                          fg_color="#A9C6DE" if activo else PANEL_2, hover_color=LINE, text_color=INK,
                          font=self.f_txt_b if activo else self.f_txt, corner_radius=6,
                          command=lambda i=n["id"]: self._ir_nivel(i)).grid(
                row=t._fila, column=0, columnspan=3, sticky="ew", padx=14, pady=2)
            t._fila += 1
        n = self.nivel()
        self.v_nnom = self._campo(t, "Nombre de planta", n["nombre"], "", ancho=150)
        self.v_nelev = self._campo(t, "Elevación de piso", f"{n['elev']:g}", "m")
        self.v_nalt = self._campo(t, "Altura de entrepiso", f"{n.get('altura', 2.8):g}", "m")
        self._boton(t, "Aplicar cambios al nivel", self._aplicar_nivel, primario=True)
        self._boton(t, "Agregar nivel arriba", self._agregar_nivel)
        self._boton(t, "Borrar nivel", self._borrar_nivel)

        t = self._tarjeta("Plano de fondo")
        f = n.get("fondo")
        self._nota(t, f"Archivo: {f['archivo']}" if f else "Sin plano. Cargue una imagen, un PDF o un DXF.")
        self._boton(t, "Cargar imagen o PDF…", self.cargar_fondo_imagen)
        self._boton(t, "Cargar DXF…", self.cargar_fondo_dxf)
        if self.pr.d.get("punto_base"):
            self._nota(t, "Punto base fijado (cruz rosa). Con «Punto de ajuste» haga clic en el mismo punto en cada "
                          "nivel para empalmar sus plantas.")
            self._boton(t, "Quitar punto base", lambda: (self.quitar_punto_base(), self.construir_panel()))
        else:
            self._nota(t, "Para empalmar las plantas: herramienta «Punto de ajuste», clic en un punto que se repita "
                          "en todos los niveles (esquina, eje o columna).")
        if f:
            ctk.CTkLabel(t, text="Opacidad" if f["tipo"] == "imagen" else "Escala", font=self.f_txt,
                         text_color=MUTED).grid(row=t._fila, column=0, sticky="w", padx=14)
            if f["tipo"] == "imagen":
                sl = ctk.CTkSlider(t, from_=0.1, to=1.0, number_of_steps=18, button_color=STEEL,
                                   progress_color=STEEL, command=self._opacidad)
                sl.set(f.get("opacidad", 0.55))
                sl.grid(row=t._fila, column=1, columnspan=2, sticky="ew", padx=(0, 14))
            else:
                nom_u = next((k for k, v in D.UNIDADES_DXF if abs(v - f["s"]) < 1e-12), None)
                ctk.CTkLabel(t, text=f"1 unidad = {f['s']:g} m" + (f" ({nom_u})" if nom_u else " (calibrada)"),
                             font=self.f_txt, text_color=INK).grid(row=t._fila, column=1, columnspan=2, sticky="w")
            t._fila += 1
            if f["tipo"] == "dxf":
                self._boton(t, "Unidades del DXF…", lambda: _DialogoUnidadesDXF(self, f))
            self._nota(t, "Use «Calibrar escala» en la barra: dos clics sobre una cota conocida y capture la "
                          "distancia real. «Mover fondo» alinea los niveles entre sí.")
            self._boton(t, "Quitar plano", self.quitar_fondo)
            self._boton(t, "Copiar alineación a todos los niveles", self.copiar_alineacion)
            if f["tipo"] == "dxf":
                t2 = self._tarjeta("Capas visibles")
                for capa in sorted(f["capas"]):
                    var = tk.BooleanVar(value=f["capas"][capa])
                    ctk.CTkCheckBox(t2, text=capa[:40], variable=var, font=self.f_txt, text_color=INK,
                                    checkbox_width=18, checkbox_height=18, fg_color=STEEL,
                                    command=lambda c=capa, v=var: self._capa(c, v)).grid(
                        row=t2._fila, column=0, columnspan=3, sticky="w", padx=14, pady=2)
                    t2._fila += 1
                fila = t2._fila
                ctk.CTkButton(t2, text="Todas", width=80, height=26, fg_color=PANEL_2, text_color=INK,
                              hover_color=LINE, border_width=1, border_color=LINE,
                              command=lambda: self._capas_todas(True)).grid(row=fila, column=0, padx=14, pady=(6, 12),
                                                                            sticky="w")
                ctk.CTkButton(t2, text="Ninguna", width=80, height=26, fg_color=PANEL_2, text_color=INK,
                              hover_color=LINE, border_width=1, border_color=LINE,
                              command=lambda: self._capas_todas(False)).grid(row=fila, column=1, pady=(6, 12),
                                                                             sticky="w")

    def _ir_nivel(self, nid):
        self.nivel_id = nid
        self._actualizar_niveles()
        self.construir_panel()
        self.redibujar()

    def _aplicar_nivel(self):
        n = self.nivel()
        e, a = num(self.v_nelev.get()), num(self.v_nalt.get())
        if e is None or a is None:
            messagebox.showerror(APP_NOMBRE, "Elevación y altura deben ser numéricas.")
            return
        n["nombre"], n["elev"], n["altura"] = self.v_nnom.get().strip() or n["nombre"], e, a
        self._actualizar_niveles()
        self.construir_panel()
        self.recalcular()

    def _agregar_nivel(self):
        sup = self.pr.niveles_ordenados()[-1]
        n = self.pr.agregar_nivel(f"Nivel {len(self.pr.d['niveles']) + 1}", sup["elev"] + sup.get("altura", 2.8))
        self.nivel_id = n["id"]
        self._actualizar_niveles()
        self.construir_panel()
        self.redibujar()

    def _borrar_nivel(self):
        if len(self.pr.d["niveles"]) <= 1:
            return
        if not messagebox.askyesno(APP_NOMBRE, f"¿Borrar «{self.nivel()['nombre']}» con sus tuberías y muebles?"):
            return
        self._registrar()
        self.pr.borrar_nivel(self.nivel_id)
        self.nivel_id = self.pr.d["niveles"][0]["id"]
        self._actualizar_niveles()
        self.construir_panel()
        self.recalcular()

    def cargar_fondo_imagen(self):
        ruta = filedialog.askopenfilename(title="Plano de fondo", filetypes=[
            ("Imagen o PDF", "*.png *.jpg *.jpeg *.bmp *.tif *.tiff *.pdf"), ("Todos", "*.*")])
        if not ruta:
            return
        try:
            if ruta.lower().endswith(".pdf"):
                npag = F.paginas_pdf(ruta)
                pag = 1
                if npag > 1:
                    r = ctk.CTkInputDialog(text=f"El PDF tiene {npag} páginas. ¿Cuál usar?", title=APP_NOMBRE)
                    pag = int(num(r.get_input(), 1) or 1)
                r = ctk.CTkInputDialog(text="Escala del plano en el PDF (1:___). Después puede calibrarla.",
                                       title=APP_NOMBRE)
                esc = num(r.get_input(), 100) or 100
                f = F.desde_pdf(ruta, max(0, min(npag - 1, pag - 1)), esc)
            else:
                f = F.desde_imagen(ruta)
        except Exception as ex:
            messagebox.showerror(APP_NOMBRE, f"No se pudo leer el archivo:\n{ex}")
            return
        self.nivel()["fondo"] = f
        self.cache_fondo = {}
        self.construir_panel()
        self.ajustar_vista()
        if f["tipo"] == "imagen" and not ruta.lower().endswith(".pdf"):
            messagebox.showinfo(APP_NOMBRE, "Plano cargado. Calibre la escala con dos puntos de una cota conocida "
                                            "(herramienta «Calibrar escala»).")

    def cargar_fondo_dxf(self):
        ruta = filedialog.askopenfilename(title="Plano de fondo DXF", filetypes=[("DXF", "*.dxf"), ("Todos", "*.*")])
        if not ruta:
            return
        try:
            f = F.desde_dxf(ruta)
        except Exception as ex:
            messagebox.showerror(APP_NOMBRE, f"No se pudo leer el DXF:\n{ex}")
            return
        self.nivel()["fondo"] = f
        self.cache_fondo = {}
        _DialogoUnidadesDXF(self, f, nuevo=True)

    def quitar_fondo(self):
        self.nivel()["fondo"] = None
        self.cache_fondo = {}
        self.construir_panel()
        self.redibujar()

    def copiar_alineacion(self):
        f = self.nivel().get("fondo")
        if not f:
            return
        for n in self.pr.d["niveles"]:
            g = n.get("fondo")
            if g and g is not f and g["tipo"] == f["tipo"]:
                g["s"], g["ox"], g["oy"] = f["s"], f["ox"], f["oy"]
        self.cache_fondo = {}
        self.redibujar()

    def _opacidad(self, v):
        f = self.nivel().get("fondo")
        if f:
            f["opacidad"] = float(v)
            self.redibujar()

    def _capa(self, capa, var):
        self.nivel()["fondo"]["capas"][capa] = bool(var.get())
        self.redibujar()

    def _capas_todas(self, v):
        f = self.nivel()["fondo"]
        for c in f["capas"]:
            f["capas"][c] = v
        self.construir_panel()
        self.redibujar()

    # ----------------------------------------------------- instalaciones --
    def _panel_instalacion(self):
        sis_tab = [s for p in K.PESTANAS if p[0] == self.pestana for s in p[2]]
        P = self.pr.P
        t = self._tarjeta("Sistema y dibujo")
        if len(sis_tab) > 1:
            valores = [K.SISTEMAS[s]["nombre"] for s in sis_tab] + (["Retorno"] if "ac" in sis_tab else [])
            var = tk.StringVar(value="Retorno" if self.modo_ret else K.SISTEMAS[self.sis]["nombre"])
            ctk.CTkSegmentedButton(t, values=valores, variable=var,
                                   command=self._elegir_sis, font=self.f_txt_b, height=30, corner_radius=8,
                                   fg_color=LINE, selected_color=K.SISTEMAS[self.sis]["color"],
                                   selected_hover_color=K.SISTEMAS[self.sis]["color"], unselected_color=PANEL_2,
                                   unselected_hover_color=LINE, text_color=INK).grid(
                row=t._fila, column=0, columnspan=3, sticky="ew", padx=14, pady=(0, 8))
            t._fila += 1
        mats = K.materiales_de(self.sis)
        nombres = [K.MATERIALES[m]["nombre"] for m in mats]
        self.var_mat = self._combo(t, "Material", nombres,
                                   K.MATERIALES[self.pr.d["material"][self.sis]]["nombre"], self._elegir_mat)
        self._boton(t, "Aplicar material a todo el sistema", self._mat_a_todo)
        tipos = [k for k in K.muebles_de(sis_tab)]
        etq_m = [K.MUEBLES[k]["nombre"] for k in tipos]
        actual = self.tipo_mueble.get(self.pestana)
        if actual not in tipos:
            actual = tipos[0]
            self.tipo_mueble[self.pestana] = actual
        self._combo(t, "Mueble a colocar", etq_m, K.MUEBLES[actual]["nombre"],
                    lambda v: self.tipo_mueble.__setitem__(self.pestana, tipos[etq_m.index(v)]))
        fu = K.FUENTES[self.sis]
        etq_f = [f[1] for f in fu]
        act_f = self.tipo_fuente.get(self.sis, fu[0][0])
        self._combo(t, "Fuente / descarga", etq_f, next((f[1] for f in fu if f[0] == act_f), etq_f[0]),
                    lambda v: self.tipo_fuente.__setitem__(self.sis, fu[etq_f.index(v)][0]))
        otros = [n for n in reversed(self.pr.niveles_ordenados()) if n["id"] != self.nivel_id]
        if otros:
            if self.destino_id not in [n["id"] for n in otros]:
                self.destino_id = otros[0]["id"]
            etq_n = [self._etq_nivel(n) for n in otros]
            self._combo(t, "Nivel destino (vertical)", etq_n, self._etq_nivel(self.pr.niv[self.destino_id]),
                        lambda v: setattr(self, "destino_id", otros[etq_n.index(v)]["id"]))
        if self.pestana in ("hid", "gas", "pci"):
            claves_a = K.accesorios_de(self.sis)
            etq_a = [K.ACCESORIOS[k]["nombre"] for k in claves_a]
            if self.tipo_acc not in claves_a:
                self.tipo_acc = claves_a[0]
            self._combo(t, "Accesorio a colocar", etq_a, K.ACCESORIOS[self.tipo_acc]["nombre"],
                        lambda v: setattr(self, "tipo_acc", claves_a[etq_a.index(v)]))
        self._boton(t, "Importar desde DXF…", lambda: _DialogoImportarDXF(self))
        self._boton(t, "Subidas y bajadas (columnas)…", lambda: _DialogoColumnas(self))
        self._boton(t, "Revisar conexiones", self.revisar_conexiones)

        self._tarjeta_ver()
        if self.pestana == "hid":
            self._tarjeta_almacen()
            self._tarjeta_calentador()

        t = self._tarjeta("Criterios de cálculo")
        self.vars_crit = {}
        if self.pestana in ("hid", "sp", "pci"):
            self.var_norma = self._combo(t, None, ["Normativa: " + n for n in K.NORMAS],
                                         "Normativa: " + K.NORMAS[K.norma(P)])
        if self.pestana == "hid":
            inifed = K.norma(P) == 1
            self.var_fric = self._combo(t, None, ["Fricción: Darcy-Weisbach", "Fricción: Manning"],
                                        "Fricción: Manning" if P.get("friccion_agua", 0) >= 0.5
                                        else "Fricción: Darcy-Weisbach")
            for k, u in (("vmax_af", "m/s"), ("vmax_ac", "m/s"), ("ploc_af", "%"), ("dp_calentador", "m.c.a."),
                         ("pmin_proy", "m.c.a.")):
                self.vars_crit[k] = self._campo(t, K.ETIQUETAS_PARAM[k].split(" (")[0], f"{P[k]:g}", u)
            if inifed:
                self.vars_crit["vmax_flux"] = self._campo(t, "Vel. máx. con fluxómetro", f"{P['vmax_flux']:g}",
                                                          "m/s")
                self._nota(t, "INIFED: UM de la tabla 2.2 y gasto de las tablas 2.3 (sin fluxómetro) y 2.4 (con "
                              "fluxómetro). Presión mínima 0.20 kg/cm² (0.7 con fluxómetro); velocidad 0.6 a 1.5 "
                              "m/s, hasta 3 m/s con fluxómetro. Aviso de válvula reductora arriba de 4 kg/cm² y de "
                              "retorno de agua caliente a más de 25 m.")
            elif K.norma(P) == 2:
                self._nota(t, "NTC CDMX 2.6: UM de la tabla 2-14 y gasto con Hunter; cargas mínimas de la tabla "
                              "2-15 (regadera y fluxómetro 10 m.c.a.); pérdidas con Manning. Revisa que el tinaco "
                              "esté 2 m arriba del mueble más alto.")
            else:
                self._nota(t, "Gasto con el método de Hunter (UM → l/s), pérdidas por Darcy-Weisbach con la "
                              "rugosidad del fabricante. Presión mínima por mueble en sus propiedades.")
        elif self.pestana == "sp":
            for k, u in (("pend_san", "%"), ("pend_pluv", "%"), ("lluvia_i", "mm/h"), ("lluvia_C", ""),
                         ("pluv_llenado", "y/D"), ("reg_dist_max", "m"), ("car_ciclo", "min"), ("car_eta", "%")):
                self.vars_crit[k] = self._campo(t, K.ETIQUETAS_PARAM[k].split(" (")[0], f"{P[k]:g}", u)
            self._nota(t, "Sanitario por unidades de descarga y pendiente; pluvial con Q = C·i·A y Manning. "
                          "La pendiente de cada tramo se puede cambiar en sus propiedades." +
                       (" INIFED: UD de la tabla 3.1, ramales y bajadas de las tablas 3.3 y 3.4 y ventilación "
                        "mínima de cada bajada con la tabla 3.5." if K.norma(P) == 1 else ""))
        elif self.pestana == "gas":
            self.var_gas_tipo = self._combo(t, "Tipo de gas", ["LP", "Natural"],
                                            "LP" if P["gas_tipo"] < 0.5 else "Natural", ancho=150)
            self.var_gas_med = self._combo(t, "Medidor", ["Sin medidor", "Con medidor"],
                                           "Con medidor" if P["gas_medidor"] >= 0.5 else "Sin medidor", ancho=150)
            self.var_gas_met = self._combo(t, "Baja presión", ["Dr. Pole (Fb)", "Renouard lineal"],
                                           "Dr. Pole (Fb)" if P["gas_metodo_baja"] < 0.5 else "Renouard lineal",
                                           ancho=150)
            self.var_gas_alta = self._combo(t, "Alta presión", ["NOM-004 (Fa)", "Renouard cuadrática"],
                                            "NOM-004 (Fa)" if P["gas_metodo_alta"] < 0.5 else "Renouard cuadrática",
                                            ancho=150)
            gp = C.gas_props(P)
            self._nota(t, f"Baja presión regulada: {gp['Pbaja']:g} g/cm², caída máxima {gp['dp_baja']:g} % "
                          f"(NOM-004-SEDG-2004, 6.2.2.2). %Hb = Q²·Fb·L con Fb de la tabla 3.")
            for k, etq, u in (("gas_dp_alta", "Caída máx. alta presión", "%"),
                              ("gas_leq", "Long. equiv. conexiones", "%")):
                self.vars_crit[k] = self._campo(t, etq, f"{P[k]:g}", u)
            self._nota(t, "Alta presión regulada: Pi² − Pf² = Q²·Fa·L (P absolutas en g/cm²). Coloque un "
                          "regulador para pasar a baja presión. Tablas Fb y Fa en «Parámetros».")
        else:
            self.vars_crit["vmax_pci"] = self._campo(t, "Velocidad máxima", f"{P['vmax_pci']:g}", "m/s")
            self.vars_crit["ploc_pci"] = self._campo(t, "Pérdidas locales", f"{P['ploc_pci']:g}", "%")
            if K.norma(P) == 2:
                self.vars_crit["area_construida"] = self._campo(t, "Área construida", f"{P['area_construida']:g}",
                                                                "m²")
                self._nota(t, "NTC CDMX 2.6.4: 2.82 l/s por hidrante; simultáneos por área construida (hasta 2500 m² "
                              "1, 5000 m² 2, 7500 m² 3, más 4; con 0 se usan los marcados). Diámetro mínimo 50, 64 "
                              "y 75 mm para 1, 2 y 3 o 4 hidrantes. Avisos arriba de 4.2 y 8 kg/cm².")
            else:
                self._nota(t, "Gasto = suma de hidrantes marcados como simultáneos (propiedad «activo»). "
                              "Presión mínima en el hidrante más desfavorable.")
        self._boton(t, "Aplicar criterios", self._aplicar_criterios, primario=True)

    def _tarjeta_ver(self):
        t = self._tarjeta("Ver en el plano")
        desague = self.pestana == "sp"
        casillas = [("vel", "Colores por velocidad en tuberías")]
        if not desague:
            casillas.append(("pres", "Colores por caída de presión en nodos" if self.pestana == "gas"
                             else "Colores por presión en nodos"))
        casillas += [("grosor", "Grosor según diámetro"), ("num", "Número de tubo"), ("nnod", "Número de nodo"),
                     ("diam", "Diámetro"), ("mat", "Material"),
                     ("gasto", "Unidades y gasto" if desague else "Gasto"),
                     ("datos", "Resultados (velocidad, pérdidas, presiones)" if not desague
                      else "Resultados (velocidad, tirante, pendiente)")]
        for k, txt in casillas:
            ctk.CTkCheckBox(t, text=txt, variable=self.ver[k], font=self.f_txt, text_color=INK,
                            checkbox_width=18, checkbox_height=18, fg_color=STEEL,
                            command=self.redibujar).grid(row=t._fila, column=0, columnspan=3, sticky="w",
                                                         padx=14, pady=2)
            t._fila += 1
        if self.pestana in ("hid", "pci"):
            unidades = [u[0] for u in K.UNIDADES_PRES]
            self._combo(t, "Unidades de presión", unidades, K.unidad_pres(self.pr.P)[0], self._elegir_u_pres)
        self._nota(t, "Los rangos de colores se cambian en «Parámetros», sección «Colores en el plano».")

    def _elegir_u_pres(self, nombre):
        self.pr.P["u_pres"] = [u[0] for u in K.UNIDADES_PRES].index(nombre)
        self.pintar_resultados()
        self.construir_propiedades()
        self.redibujar()

    def _tarjeta_calentador(self):
        P = self.pr.P
        t = self._tarjeta("Calentador requerido")
        self.var_cal_edif = self._combo(t, "Tipo de edificio", K.CAL_EDIFICIOS,
                                        K.CAL_EDIFICIOS[int(round(P.get("cal_edificio", 0)))],
                                        self._aplicar_calentador, ancho=150)
        self.var_cal_serv = self._campo(t, "Servicios simultáneos", f"{P.get('cal_servicios', 0):g}",
                                        "0 = auto", "Regaderas o tinas que se usan a la vez (1 servicio ≈ 6 l/min). "
                                                    "Con 0 se cuentan las regaderas y tinas de la red, hasta 3.")
        self.lbl_cal = ctk.CTkLabel(t, text="", font=self.f_txt, text_color=INK, wraplength=290, justify="left",
                                    anchor="w")
        self.lbl_cal.grid(row=t._fila, column=0, columnspan=3, sticky="w", padx=14, pady=(4, 4))
        t._fila += 1
        self._boton(t, "Aplicar", self._aplicar_calentador)
        self._pintar_calentador()

    def _aplicar_calentador(self, *_):
        P = self.pr.P
        P["cal_edificio"] = float(K.CAL_EDIFICIOS.index(self.var_cal_edif.get()))
        x = num(self.var_cal_serv.get())
        if x is not None:
            P["cal_servicios"] = max(0.0, round(x))
        self.recalcular(inmediato=True)

    def _pintar_calentador(self):
        lbl = getattr(self, "lbl_cal", None)
        if lbl is None or not lbl.winfo_exists():
            return
        c = self.res.get("ac", {}).get("calentador")
        if not c:
            lbl.configure(text="Dibuje la red de agua caliente desde un calentador para dimensionarlo.")
            return
        def texto(c):
            return (f"De paso: {c['servicios']} servicio(s) = {c['q_paso']:.0f} l/min → "
                    f"{c['paso'] or 'varios en paralelo'}; {c['kw_paso']:.1f} kW, gas {c['gas_paso']:.2f} m³/h.\n"
                    f"De depósito: {c['muebles']} muebles, demanda máxima {c['demanda_lh']:.0f} l/h; tanque "
                    f"{c['tanque_L']:.0f} L → {str(c['tanque_com']) + ' L' if c['tanque_com'] else 'varios tanques'}"
                    f"; recuperación {c['demanda_lh']:.0f} l/h ({c['kw_dep']:.1f} kW, gas {c['gas_dep']:.2f} m³/h)."
                    + (f"\nSugerido: {c['sugerido']}" if c.get("sugerido") else "")
                    + (f"  ·  eléctrico: {c['sugerido_electrico']}" if c.get("sugerido_electrico") else ""))
        cals = self.res.get("ac", {}).get("calentadores") or []
        if len(cals) > 1:
            partes = []
            for rz, cc in cals:
                n = self.pr.nod.get(rz)
                donde = self.pr.niv[n["nivel"]]["nombre"] if n else rz
                partes.append(f"▸ Calentador en {donde}:\n" + texto(cc))
            lbl.configure(text="\n".join(partes) + self._texto_retorno())
        else:
            lbl.configure(text=texto(c) + self._texto_retorno())

    def _tarjeta_almacen(self):
        P = self.pr.P
        t = self._tarjeta("Almacenamiento y bombeo")
        self.vars_alm = {}
        for k, etq, u in (("alm_usuarios", "Habitantes / usuarios", ""), ("alm_dotacion", "Dotación", "l/hab/día"),
                          ("alm_dias", "Reserva cisterna", "días"), ("alm_dias_tinaco", "Reserva tinaco", "días")):
            self.vars_alm[k] = self._campo(t, etq, f"{P.get(k, K.PARAMETROS[k]):g}", u)
        self._boton(t, "Aplicar", self._aplicar_almacen)
        self.lbl_alm = ctk.CTkLabel(t, text="", font=self.f_txt, text_color=INK, wraplength=290, justify="left",
                                    anchor="w")
        self.lbl_alm.grid(row=t._fila, column=0, columnspan=3, sticky="w", padx=14, pady=(4, 4))
        t._fila += 1
        self._nota(t, "La fuente de agua fría decide qué se calcula: tinaco (por gravedad) o cisterna / "
                      "hidroneumático con bombas. Las bombas (cuántas, en paralelo o en serie, de reserva y la "
                      "succión) se capturan seleccionando la fuente en el plano.")
        self._pintar_almacen()

    def _aplicar_almacen(self, *_):
        for k, v in self.vars_alm.items():
            x = num(v.get())
            if x is not None and x >= 0:
                self.pr.P[k] = x
        self.recalcular(inmediato=True)

    def _pintar_almacen(self):
        lbl = getattr(self, "lbl_alm", None)
        if lbl is None or not lbl.winfo_exists():
            return
        af = self.res.get("af", {})
        a = af.get("almacenamiento")
        if not a:
            lbl.configure(text="Coloque la fuente de agua fría (tinaco, cisterna o hidroneumático).")
            return
        txt = f"Consumo diario: {a['diaria_L']:.0f} L."
        if "tinaco_L" in a:
            txt += (f"\nTinaco: {a['tinaco_L']:.0f} L → " +
                    (f"{a['tinaco_com']} L comercial." if a["tinaco_com"] else "varios tinacos."))
        elif "cisterna_L" in a:
            txt += (f"\nCisterna: {a['cisterna_L']:.0f} L" +
                    (f" + {a['incendio_L']:.0f} L contra incendio" if a["incendio_L"] else "") +
                    f" = {a['total_L'] / 1000:.2f} m³ → " +
                    (f"{a['cisterna_com']} L prefabricada." if a["cisterna_com"] else "de concreto."))
        else:
            txt += "\nToma municipal directa: sin almacenamiento."
        if af.get("bombeo"):
            txt += "\n" + self._texto_bombeo(af["bombeo"])
        lbl.configure(text=txt)

    def _retornos(self):
        ac = (self.res or {}).get("ac", {}) or {}
        return ac.get("retornos") or ([(None, ac["retorno"])] if ac.get("retorno") else [])

    def _texto_retorno(self):
        rts = self._retornos()
        if len(rts) > 1:
            return "\nRetornos: " + "; ".join(
                f"{rt.get('calentador_ref', '')} {rt['Q_lmin']:.1f} l/min a {rt['H']:.1f} m" for _, rt in rts) + "."
        rt = self.res.get("ac", {}).get("retorno")
        if not rt:
            return ""
        diams = sorted({(x["di"], x["diam"]) for x in rt["tramos"].values()})
        return (f"\nRetorno: pérdida de calor {rt['perdida_W']:.0f} W → recirculación {rt['Q_lmin']:.1f} l/min; "
                f"tubo {', '.join(d for _, d in diams)}; bomba {rt['Q_lmin']:.1f} l/min a {rt['H']:.1f} m "
                f"(≈{rt['potencia_W']:.0f} W)."
                + (f" Sugerida: {rt['seleccion'][0]['marca']} {rt['seleccion'][0]['modelo']}." if rt.get("seleccion") else ""))

    # ------------------------------------------------- colores de resultados --
    AZUL_V, VERDE_V, AMBAR_V, ROJO_V, MORADO_V, GRIS_V = \
        "#2F6FD0", "#2E9E5B", "#E39B0B", "#D2462F", "#8E44AD", "#8A939C"

    def _bandas_vel(self, sis):
        """Lista de (límite superior, color, texto) para la velocidad del sistema."""
        P = self.pr.P
        if sis in ("san", "pluv"):
            return [(P["ver_vd1"], self.AMBAR_V, f"< {P['ver_vd1']:g} m/s (no autolimpia)"),
                    (P["ver_vd2"], self.VERDE_V, f"{P['ver_vd1']:g} – {P['ver_vd2']:g} m/s"),
                    (math.inf, self.ROJO_V, f"> {P['ver_vd2']:g} m/s")]
        a, b, c = (P["ver_vg1"], P["ver_vg2"], P["ver_vg3"]) if sis == "gas" else \
            (P["ver_va1"], P["ver_va2"], P["ver_va3"])
        return [(a, self.AZUL_V, f"< {a:g} m/s"), (b, self.VERDE_V, f"{a:g} – {b:g} m/s"),
                (c, self.AMBAR_V, f"{b:g} – {c:g} m/s"), (math.inf, self.ROJO_V, f"> {c:g} m/s")]

    def _bandas_pres(self, sis):
        P = self.pr.P
        if sis == "gas":
            return [(0.5, self.VERDE_V, "< 50 % de la caída permitida"), (1.0, self.AMBAR_V, "50 – 100 %"),
                    (math.inf, self.ROJO_V, "> caída permitida")]
        p1, p2, p3, p4 = P["ver_p1"], P["ver_p2"], P["ver_p3"], P["ver_p4"]
        u = K.unidad_pres(self.pr.P)[0]
        f = lambda v: K.fmt_p(v, self.pr.P, unidad=False).rstrip("0").rstrip(".")  # noqa: E731
        return [(p1, self.ROJO_V, f"< {f(p1)} {u}"), (p2, self.AMBAR_V, f"{f(p1)} – {f(p2)} {u}"),
                (p3, self.VERDE_V, f"{f(p2)} – {f(p3)} {u}"), (p4, self.AZUL_V, f"{f(p3)} – {f(p4)} {u}"),
                (math.inf, self.MORADO_V, f"> {f(p4)} {u}")]

    @staticmethod
    def _banda(bandas, x):
        for lim, col, _ in bandas:
            if x < lim:
                return col
        return bandas[-1][1]

    def _col_vel(self, sis, r):
        v = r.get("v")
        if v is None:
            return self.GRIS_V
        return self._banda(self._bandas_vel(sis), v)

    def _col_pres(self, sis, rn):
        if sis == "gas":
            gp = C.gas_props(self.pr.P)
            lim = gp["dp_baja"] if rn.get("zona") == "baja" else self.pr.P["gas_dp_alta"]
            return self._banda(self._bandas_pres(sis), rn["pct"] / lim if lim else 0)
        return self._banda(self._bandas_pres(sis), rn["p"])

    def _etq_tramo(self, t, r):
        """Texto de la etiqueta de un tramo según las casillas marcadas."""
        V = {k: v.get() for k, v in self.ver.items()}
        sis = t["sis"]
        l1 = []
        if V["num"]:
            l1.append(t["id"])
        if V["diam"] and r:
            l1.append(r["diam"])
        if V["mat"]:
            l1.append(K.MATERIALES[t["mat"]]["nombre"])
        lineas = [" · ".join(l1)] if l1 else []
        if r and V["gasto"]:
            if sis == "san":
                lineas.append(f"{r['u']:.1f} UD · Q {r['Q']:.2f} l/s")
            elif sis == "pluv":
                lineas.append(f"Q {r['u']:.2f} l/s")
            elif sis == "gas":
                lineas.append(f"Q {r['Q']:.4f} m³/h")
            else:
                lineas.append(f"Q {r['Q']:.3f} l/s · {r['um']:.1f} UM")
        if r and V["datos"]:
            if sis in ("san", "pluv"):
                if r.get("v") is not None:
                    lineas.append(f"v {r['v']:.2f} m/s · y/D {r['yD']:.2f} · s {r['pend']:g} %")
                else:
                    lineas.append(f"uso {r['uso'] * 100:.0f} % de capacidad")
            elif sis == "gas":
                lineas.append(f"v {r['v']:.1f} m/s · {r['pct']:.4f} % · {r['p_fin']:.3f} {r['unidad']}")
            else:
                lineas.append(f"v {r['v']:.2f} m/s · hf {r['hf']:.3f} m · P {self._p(r['p_fin'])}")
        return "\n".join(lineas)

    def _texto_libre(self, cv, txt, col, fnt, opciones, fondo=True):
        """Coloca el texto en la primera posición que no se encime con otro; si ninguna sirve, lo omite."""
        for (ex, ey, anc, just) in opciones:
            idt = cv.create_text(ex, ey, text=txt, fill=col, anchor=anc, justify=just, font=fnt)
            bb = cv.bbox(idt)
            if any(bb[0] < q[2] and q[0] < bb[2] and bb[1] < q[3] and q[1] < bb[3] for q in self._puestas):
                cv.delete(idt)
                continue
            self._puestas.append(bb)
            if fondo:
                caja = cv.create_rectangle(bb[0] - 2, bb[1] - 1, bb[2] + 2, bb[3] + 1, fill="white", outline="")
                cv.tag_lower(caja, idt)
            return idt
        return None

    def _leyenda(self, cv, grupos):
        """grupos: [(título, bandas)] dibujados arriba a la izquierda del plano."""
        fnt = (self.fam_cuerpo, 8)
        fnt_b = (self.fam_cuerpo, 8, "bold")
        x0, y = 12, 12
        ids = []
        for titulo, bandas in grupos:
            ids.append(cv.create_text(x0 + 8, y + 8, text=titulo, anchor="w", font=fnt_b, fill=INK))
            y += 18
            for _, col, txt in bandas:
                ids.append(cv.create_rectangle(x0 + 8, y + 3, x0 + 24, y + 11, fill=col, outline=""))
                ids.append(cv.create_text(x0 + 30, y + 7, text=txt, anchor="w", font=fnt, fill=INK))
                y += 15
            y += 4
        bb = cv.bbox(*ids)
        fondo = cv.create_rectangle(bb[0] - 8, bb[1] - 6, bb[2] + 10, bb[3] + 6, fill="white", outline=LINE)
        cv.tag_lower(fondo, ids[0])

    def _elegir_sis(self, nombre):
        self.modo_ret = nombre == "Retorno"
        if self.modo_ret:
            self.sis = "ac"
        for s, d in K.SISTEMAS.items():
            if d["nombre"] == nombre:
                self.sis = s
        self.terminar_trazo()
        self.construir_panel()
        self.pintar_resultados()
        self.pintar_estado()
        self.redibujar()

    def _elegir_mat(self, nombre):
        for k, m in K.MATERIALES.items():
            if m["nombre"] == nombre:
                self.pr.d["material"][self.sis] = k

    def _mat_a_todo(self):
        mat = self.pr.d["material"][self.sis]
        self._registrar()
        for t in self.pr.d["tramos"]:
            if t["sis"] == self.sis:
                t["mat"] = mat
                t["diam"] = None
        self.recalcular()

    def _aplicar_criterios(self):
        P = self.pr.P
        for k, v in self.vars_crit.items():
            x = num(v.get())
            if x is None:
                messagebox.showerror(APP_NOMBRE, f"Valor no numérico en «{K.ETIQUETAS_PARAM.get(k, k)}».")
                return
            P[k] = x
        if self.pestana in ("hid", "sp", "pci"):
            norma = float(K.NORMAS.index(self.var_norma.get().split(": ", 1)[1]))
            if norma != P.get("norma", 0):
                P["norma"] = norma
                P.update(K.PRESET_NORMA[int(norma)])
                self.recalcular(inmediato=True)
                self.construir_panel()
                return
        if self.pestana == "hid":
            P["vmax_ac"] = P.get("vmax_ac", P["vmax_af"])
            P["ploc_ac"] = P["ploc_af"]
            P["friccion_agua"] = 1.0 if self.var_fric.get().endswith("Manning") else 0.0
        if self.pestana == "gas":
            P["gas_tipo"] = 0.0 if self.var_gas_tipo.get() == "LP" else 1.0
            P["gas_metodo_baja"] = 0.0 if self.var_gas_met.get().startswith("Dr. Pole") else 1.0
            P["gas_metodo_alta"] = 0.0 if self.var_gas_alta.get().startswith("NOM") else 1.0
            P["gas_medidor"] = 1.0 if self.var_gas_med.get() == "Con medidor" else 0.0
            pb = C.gas_props(P)["Pbaja"]
            for n in self.pr.d["nodos"]:      # presión de servicio de la zona de baja según el medidor
                if n["sis"] == "gas" and n["tipo"] in ("fuente", "regulador") and n.get("zona", "baja") == "baja":
                    n["p0"] = pb
            self.construir_panel()
        self.recalcular(inmediato=True)

    # --------------------------------------------------------- propiedades --
    def construir_propiedades(self):
        if getattr(self, "tarj_prop", None) is not None:
            try:
                self.tarj_prop.destroy()
            except Exception:
                pass
        self.tarj_prop = None
        if not self.sel:
            return
        tipo, eid = self.sel
        t = self._tarjeta("Propiedades del elemento")
        self.tarj_prop = t
        self.vars_prop = {}
        if tipo == "tramo" and eid in self.pr.tra:
            tr = self.pr.tra[eid]
            self._nota(t, f"Tramo {tr['id']} · {K.SISTEMAS[tr['sis']]['nombre']} · L = {self.pr.longitud(tr):.2f} m"
                          + ("  (vertical)" if self.pr.es_vertical(tr) else ""))
            mats = K.materiales_de(tr["sis"])
            self.vars_prop["mat"] = self._combo(t, "Material", [K.MATERIALES[m]["nombre"] for m in mats],
                                                K.MATERIALES[tr["mat"]]["nombre"], lambda v: self._prop_mat())
            diams = ["Automático"] + [d[0] for d in K.diametros(tr["mat"])]
            self.vars_prop["diam"] = self._combo(t, "Diámetro", diams, tr.get("diam") or "Automático")
            if tr["sis"] in ("san", "pluv"):
                self.vars_prop["pend"] = self._campo(t, "Pendiente", "" if tr.get("pend") is None else
                                                     f"{tr['pend']:g}", "%", "Vacío = pendiente por omisión")
            if tr["sis"] == "ac":
                self.vars_prop["retorno"] = self._combo(t, "Uso", ["Alimentación", "Retorno (no se calcula)"],
                                                        "Retorno (no se calcula)" if tr.get("retorno")
                                                        else "Alimentación")
            r = self.res.get(tr["sis"], {}).get("tramos", {}).get(eid)
            if r:
                self._nota(t, self._texto_res_tramo(tr["sis"], r))
        elif tipo == "nodo" and eid in self.pr.nod:
            n = self.pr.nod[eid]
            nombre = {"fuente": "Fuente / descarga", "regulador": "Regulador", "mueble": "Conexión de mueble",
                      "paso": "Nodo", "accesorio": "Accesorio"}[n["tipo"]]
            self._nota(t, f"{nombre} {n['id']} · {K.SISTEMAS[n['sis']]['nombre']} · cota "
                          f"{self.pr.cota(n):.2f} m")
            self.vars_prop["h"] = self._campo(t, "Altura sobre piso", f"{n.get('h', 0):g}", "m")
            if n["tipo"] == "fuente":
                fu = K.FUENTES[n["sis"]]
                etq = [f[1] for f in fu]
                act = next((f[1] for f in fu if f[0] == n.get("fuente")), etq[0])
                self.vars_prop["fuente"] = self._combo(t, "Tipo", etq, act)
                if n["sis"] == "gas":
                    self.vars_prop["zona"] = self._combo(t, "Presión de salida", ["Baja regulada", "Alta regulada"],
                                                         "Alta regulada" if n.get("zona") == "alta" else "Baja regulada")
                    self.vars_prop["p0"] = self._campo(t, "Presión", f"{n.get('p0', 27.91):g}",
                                                       "kg/cm²" if n.get("zona") == "alta" else "g/cm²")
                elif n["sis"] in ("af", "ac", "pci"):
                    self.vars_prop["p0"] = self._campo(t, "Presión en la salida", f"{n.get('p0', 0):g}", "m.c.a.",
                                                       "Tinaco: 0 (la carga es la altura). Bomba o toma: presión.")
                    if n.get("fuente") in K.FUENTES_BOMBA:
                        self.vars_prop["h_succ"] = self._campo(t, "Succión", f"{n.get('h_succ', 2.0):g}", "m",
                                                               "Desnivel del nivel mínimo del agua al eje de la "
                                                               "bomba más pérdidas en la succión.")
                        self.vars_prop["n_bombas"] = self._campo(t, "Bombas trabajando", f"{n.get('n_bombas', 1):g}",
                                                                 "")
                        n_b = int(n.get("n_bombas", 1))
                        self.vars_prop["arreglo"] = self._combo(
                            t, "Arreglo", K.ARREGLOS_BOMBA[1:],
                            K.ARREGLOS_BOMBA[int(n.get("arreglo", 1)) if n_b > 1 else 1])
                        self.vars_prop["reserva"] = self._campo(t, "Bombas de reserva", f"{n.get('reserva', 0):g}",
                                                                "", "Paralelo: se reparte el gasto. Serie: se "
                                                                    "reparte la carga.")
                        b = self.res.get(n["sis"], {}).get("bombeo")
                        if b:
                            self._nota(t, self._texto_bombeo(b))
                elif n["sis"] == "san" and n.get("fuente") == "carcamo":
                    self.vars_prop["cota_desc"] = self._campo(
                        t, "Altura de descarga", f"{n.get('cota_desc', 1.0):g}", "m",
                        "Altura sobre el piso a la que se eleva el agua (registro o colector de la red).")
                    self.vars_prop["L_imp"] = self._campo(t, "Long. de impulsión", f"{n.get('L_imp', 10.0):g}", "m")
                    self.vars_prop["n_bombas"] = self._campo(t, "Bombas trabajando", f"{n.get('n_bombas', 1):g}", "")
                    self.vars_prop["reserva"] = self._campo(t, "Bombas de reserva", f"{n.get('reserva', 1):g}", "",
                                                            "Lo usual: 1 + 1 alternando (bombas sumergibles).")
                    c = self.res.get("san", {}).get("carcamo")
                    if c:
                        self._nota(t, self._texto_carcamo(c))
            elif n["tipo"] == "regulador":
                et = ETAPAS_REG[self._etapa(n)]
                self.vars_prop["etapa"] = self._combo(t, "Tipo", ETAPAS_REG, et)
                alta = n.get("zona") == "alta"
                self.vars_prop["p0"] = self._campo(t, "Presión de salida", f"{n.get('p0', 1.5 if alta else 27.91):g}",
                                                   "kg/cm²" if alta else "g/cm²",
                                                   "1.ª etapa: junto al tanque, entrega alta regulada. 2.ª etapa: "
                                                   "en la casa, de alta regulada a baja. Etapa única: del tanque "
                                                   "directo a baja regulada.")
            elif n["tipo"] == "accesorio":
                etq_a = [K.ACCESORIOS[k]["nombre"] for k in K.accesorios_de(n["sis"])]
                self.vars_prop["acc"] = self._combo(t, "Tipo", etq_a, K.ACCESORIOS.get(n.get("acc"), {}).get(
                    "nombre", etq_a[0]))
                kc = K.ACCESORIOS.get(n.get("acc"), {}).get("K", 0)
                if n["sis"] in ("san", "pluv"):
                    rg = self.res.get(n["sis"], {}).get("nodos", {}).get(eid, {}).get("registro")
                    self._nota(t, f"Registro {rg['medida']} · profundidad de plantilla {rg['prof']:.2f} m · llega "
                                  f"{rg['llega']} · {rg['dist']:.1f} m hasta el registro anterior" if rg else
                               "Registro sanitario: la medida se obtiene de la profundidad al calcular.")
                else:
                    self.vars_prop["K"] = self._campo(t, "Coeficiente K", "" if n.get("K") is None
                                                      else f"{n['K']:g}", "",
                                                      f"Vacío = valor típico {kc:g}. Pérdida = K·v²/2g.")
            if n["tipo"] in ("paso", "accesorio", "mueble"):
                self.vars_prop["columna"] = self._campo(t, "Columna", n.get("columna", ""), "",
                                                        "Nombre de la subida o bajada (SAF-1, BAN-2…). Los nodos "
                                                        "con el mismo nombre en otros niveles se unen.", ancho=110)
            r = self.res.get(n["sis"], {}).get("nodos", {}).get(eid)
            if r and "p" in r:
                if n["sis"] in ("af", "ac", "pci"):
                    self._nota(t, f"Presión calculada: {self._p(r['p'])}")
                else:
                    u = "g/cm²" if r.get("zona", "baja") == "baja" else "kg/cm²"
                    self._nota(t, f"Presión calculada: {r['p']:.2f} {u}")
        elif tipo == "mueble" and eid in self.pr.mue:
            m = self.pr.mue[eid]
            cat = K.MUEBLES[m["tipo"]]
            self._nota(t, f"{cat['nombre']} ({m['id']}). Deje vacío un campo para usar el valor del catálogo.")
            campos = [("umF", "UM agua fría", ""), ("umC", "UM agua caliente", ""), ("q", "Gasto propio", "l/s"),
                      ("pmin", "Presión mínima", "m.c.a."), ("h", "Altura de salida", "m"),
                      ("ud", "Unidades de descarga", "UD"), ("dmin", "Descarga mínima", "mm"),
                      ("q_m3h", "Consumo (propano)", "m³/h"), ("kw", "o potencia", "kW"),
                      ("area", "Área tributaria", "m²")]
            for k, etq, u in campos:
                if k in cat or (k in ("q_m3h", "kw") and "qg" in cat):
                    if k == "q_m3h":
                        val = m["props"].get(k, "")
                        self.vars_prop["p:" + k] = self._campo(t, etq, "" if val == "" else f"{val:g}", u,
                                                               f"NOM-004 tabla 2: {cat['qg']:g} m³/h")
                        continue
                    val = m["props"].get(k, "")
                    self.vars_prop["p:" + k] = self._campo(
                        t, etq, "" if val == "" else f"{val:g}", u,
                        f"{['Catálogo', 'INIFED', 'NTC CDMX'][K.norma(self.pr.P)]}: "
                        f"{self.pr.valor_catalogo(m['tipo'], k, '—')}")
            if {"af", "ac"} <= set(cat["sis"]):
                self.vars_prop["salidas"] = self._combo(t, "Conexiones", self.pr.SALIDAS,
                                                        self.pr.SALIDAS[int(m.get("salidas", 0)) % 4])
            if "pci" in cat["sis"]:
                self.vars_prop["activo"] = self._combo(t, "Simultáneo", ["Sí", "No"],
                                                       "Sí" if m["props"].get("activo", True) else "No")
            for s in cat["sis"]:
                for nid, r in self.res.get(s, {}).get("nodos", {}).items():
                    if self.pr.nod.get(nid, {}).get("mueble") == eid and r.get("pmin") is not None:
                        self._nota(t, f"{K.SISTEMAS[s]['nombre']}: {self._p(r['p'])} "
                                      f"(mín. {self._p(r['pmin'])}) {'cumple' if r['ok'] else 'NO cumple'}")
        else:
            self.sel = None
            t.destroy()
            self.tarj_prop = None
            return
        self._boton(t, "Aplicar", self._aplicar_prop, primario=True)
        self._boton(t, "Borrar elemento", self._borrar_sel)
        # la tarjeta va hasta arriba del panel para que se vea al seleccionar
        for w in self.panel.grid_slaves():
            if w is not t:
                w.grid_configure(row=int(w.grid_info()["row"]) + 1)
        t.grid_configure(row=0)
        try:
            self.panel._parent_canvas.yview_moveto(0)
        except Exception:
            pass

    def _texto_bombeo(self, b):
        arr = ["", f"{b['n']} en paralelo, cada una {b['q1']:.2f} l/s a {b['h1']:.1f} m",
               f"{b['n']} en serie, cada una {b['q1']:.2f} l/s a {b['h1']:.1f} m"][b["arreglo"]]
        txt = (f"Equipo: Q = {b['Q']:.2f} l/s · carga en la descarga {self._p(b['H_desc'])} · "
               f"CDT {b['CDT']:.1f} m" + (f" · {arr}" if arr else "") +
               f" · {b['hp']:.2f} HP por bomba → {b['hp_com'] or '>100'} HP" +
               (f" + {b['reserva']} de reserva" if b["reserva"] else ""))
        if "p_arranque" in b:
            txt += f" · arranque {self._p(b['p_arranque'])}, paro {self._p(b['p_paro'])}"
        sel = b.get("seleccion") or []
        if sel:
            txt += "\nBombas del catálogo: " + "; ".join(
                f"{x['modelo']} ({x['hp']:g} HP) opera a {x['q_op'] * 60:.0f} l/min y {x['h_op']:.1f} m" for x in sel[:3])
        elif b.get("hf") is not None:
            txt += "\nNinguna bomba del catálogo cubre este punto (agregue fichas en catalogo_bombas.csv)."
        t = b.get("tanque") or {}
        if t.get("tanque"):
            txt += (f"\nTanque precargado: {t['v_total']:.0f} L, precarga {self._p(t['precarga'])} → "
                    f"{(str(t['n_tanques']) + ' × ') if t['n_tanques'] > 1 else ''}{t['tanque']['modelo']}")
        return txt

    @staticmethod
    def _etapa(n):
        """0 = 1.ª etapa (alta regulada), 1 = 2.ª etapa (baja), 2 = etapa única (baja)."""
        if n.get("zona") == "alta":
            return 0
        return int(n.get("etapa", 1)) if int(n.get("etapa", 1)) in (1, 2) else 1

    def _texto_carcamo(self, c):
        return (f"Entrada {c['ud']:.0f} UD → {c['Qin']:.2f} l/s · bomba {c['Q']:.2f} l/s · volumen útil "
                f"{c['V'] * 1000:.0f} L ({c['lado']:.2f} × {c['lado']:.2f} m, {c['h_util']:.2f} m útiles) · "
                f"arranque a {c['arranque']:.2f} m, paro a {c['paro']:.2f} m, fondo a {c['fondo']:.2f} m · "
                f"impulsión {c['diam']} ({c['v']:.2f} m/s) · CDT {c['H']:.1f} m · {c['hp']:.2f} HP → "
                f"{c['hp_com'] or '>100'} HP · {c['n']} + {c['reserva']} de reserva")

    def _texto_res_tramo(self, sis, r):
        if sis in ("af", "ac", "pci"):
            return (f"Q = {r['Q']:.3f} l/s · {r['diam']} (di {r['di']:.1f} mm) · v = {r['v']:.2f} m/s · "
                    f"hf = {r['hf']:.3f} m · P final = {self._p(r['p_fin'])}")
        if sis == "san":
            return f"{r['u']:.1f} UD · {r['diam']} · capacidad {r['cap']:.0f} UD · uso {r['uso'] * 100:.0f} %"
        if sis == "pluv":
            return f"Q = {r['u']:.2f} l/s · {r['diam']} · capacidad {r['cap']:.2f} l/s · uso {r['uso'] * 100:.0f} %"
        return (f"Q = {r['Q']:.3f} m³/h · {r['diam']} · {r['metodo']} · caída acumulada {r['pct']:.2f} % · "
                f"P = {r['p_fin']:.3f} {r['unidad']}")

    def _prop_mat(self):
        tipo, eid = self.sel
        tr = self.pr.tra[eid]
        for k, m in K.MATERIALES.items():
            if m["nombre"] == self.vars_prop["mat"].get():
                tr["mat"] = k
                tr["diam"] = None
        self.construir_propiedades()

    def _aplicar_prop(self):
        if not self.sel:
            return
        tipo, eid = self.sel
        self._registrar()
        if tipo == "tramo":
            tr = self.pr.tra[eid]
            d = self.vars_prop["diam"].get()
            tr["diam"] = None if d == "Automático" else d
            if "pend" in self.vars_prop:
                tr["pend"] = num(self.vars_prop["pend"].get())
            if "retorno" in self.vars_prop:
                if self.vars_prop["retorno"].get().startswith("Retorno"):
                    tr["retorno"] = True
                else:
                    tr.pop("retorno", None)
        elif tipo == "nodo":
            n = self.pr.nod[eid]
            h = num(self.vars_prop["h"].get())
            if h is not None:
                if n.get("mueble"):
                    for q in self.pr.d["nodos"]:
                        if q.get("mueble") == n["mueble"] and q["sis"] == n["sis"]:
                            q["h"] = h
                else:
                    n["h"] = h
            if "fuente" in self.vars_prop:
                fu = K.FUENTES[n["sis"]]
                for f in fu:
                    if f[1] == self.vars_prop["fuente"].get():
                        n["fuente"] = f[0]
            if "etapa" in self.vars_prop:
                k = ETAPAS_REG.index(self.vars_prop["etapa"].get())
                if k != self._etapa(n):
                    n["etapa"] = k
                    n["zona"] = "alta" if k == 0 else "baja"
                    n["p0"] = 1.5 if k == 0 else C.gas_props(self.pr.P)["Pbaja"]
                    self.vars_prop.pop("p0", None)
                    if k == 0:                     # la 1.ª etapa recibe la presión del tanque: el tanque va en alta
                        for q in self.pr.d["nodos"]:
                            if q["sis"] == "gas" and q["tipo"] == "fuente" and (q.get("zona", "baja") != "alta"
                                                                                or float(q.get("p0") or 0) < 2.0):
                                q["zona"], q["p0"] = "alta", 5.0     # presión del tanque (vapor de LP), kg/cm²
            if "zona" in self.vars_prop:
                nueva = "alta" if self.vars_prop["zona"].get().startswith("Alta") else "baja"
                if nueva != n.get("zona", "baja"):
                    n["zona"] = nueva
                    n["p0"] = 1.5 if nueva == "alta" else C.gas_props(self.pr.P)["Pbaja"]
                    self.vars_prop.pop("p0", None)
            if "p0" in self.vars_prop:
                p0 = num(self.vars_prop["p0"].get())
                if p0 is not None:
                    n["p0"] = p0
            for k in ("h_succ", "n_bombas", "reserva", "cota_desc", "L_imp"):
                if k in self.vars_prop:
                    x = num(self.vars_prop[k].get())
                    if x is not None:
                        n[k] = (x if k == "cota_desc" else max(x, 0) if k in ("h_succ", "L_imp")
                                else max(int(round(x)), 1 if k == "n_bombas" else 0))
            if "arreglo" in self.vars_prop:
                n["arreglo"] = K.ARREGLOS_BOMBA.index(self.vars_prop["arreglo"].get())
            if "acc" in self.vars_prop:
                nuevo = next(k for k, a in K.ACCESORIOS.items() if a["nombre"] == self.vars_prop["acc"].get())
                if nuevo != n.get("acc"):
                    n["acc"] = nuevo
                    n.pop("K", None)
                elif "K" in self.vars_prop:
                    kx = num(self.vars_prop["K"].get())
                    if kx is None:
                        n.pop("K", None)
                    else:
                        n["K"] = kx
            if "columna" in self.vars_prop:
                c = self.vars_prop["columna"].get().strip().upper()
                if c:
                    n["columna"] = c
                    self.pr.conectar_columnas()
                else:
                    n.pop("columna", None)
        elif tipo == "mueble":
            m = self.pr.mue[eid]
            for k, v in self.vars_prop.items():
                if k.startswith("p:"):
                    x = num(v.get())
                    if x is None:
                        m["props"].pop(k[2:], None)
                    else:
                        m["props"][k[2:]] = x
            if "activo" in self.vars_prop:
                m["props"]["activo"] = self.vars_prop["activo"].get() == "Sí"
            if "salidas" in self.vars_prop:
                nueva = self.pr.SALIDAS.index(self.vars_prop["salidas"].get())
                if nueva != int(m.get("salidas", 0)):
                    m["salidas"] = nueva
                    m["salidas_fijas"] = True
                    self.pr.recolocar_conexiones(m)
            if "h" in m["props"]:
                for q in self.pr.d["nodos"]:
                    if q.get("mueble") == eid and q["sis"] in ("af", "ac", "pci"):
                        q["h"] = m["props"]["h"]
        self.recalcular(inmediato=True)
        self.construir_propiedades()

    def _borrar_sel(self):
        if not self.sel:
            return
        self._registrar()
        tipo, eid = self.sel
        if tipo == "tramo":
            self.pr.borrar_tramo(eid)
        elif tipo == "nodo":
            if self.pr.nod.get(eid, {}).get("tipo") == "accesorio":
                self.pr.quitar_accesorio(eid)
            else:
                self.pr.borrar_nodo(eid)
                self.pr.limpiar_huerfanos()
        elif tipo == "mueble":
            self.pr.borrar_mueble(eid)
        self.sel = None
        self.construir_propiedades()
        self.recalcular()

    def _tecla_borrar(self, ev):
        if isinstance(ev.widget, (tk.Entry,)) or "entry" in str(ev.widget).lower():
            return
        self._borrar_sel()

    # ============================================================ cálculo ==
    def recalcular(self, inmediato=False):
        """Se llama después de cada cambio. Con «Auto» calcula; si no, marca los resultados como pendientes."""
        if getattr(self, "var_auto", None) is not None and not self.var_auto.get():
            self.pendiente = True
            self.pintar_estado()
            self.redibujar()
            return
        if self._pend:
            self.after_cancel(self._pend)
        self._pend = self.after(10 if inmediato else 120, self._recalcular)

    def calcular(self):
        self.terminar_trazo()
        self._recalcular()

    def refrescar(self):
        """Vuelve a pintar sin calcular (cambio de pestaña, de sistema o de vista)."""
        self.pintar_estado()
        self.pintar_resultados()
        self._pintar_calentador()
        self._pintar_almacen()
        self.redibujar()

    def revisar_conexiones(self):
        """Une los extremos sueltos que quedaron cerca de la red y avisa lo que sigue sin conectar."""
        sis = self.sistemas_pestana() or None
        self._registrar()
        hechos = self.pr.unir_extremos(tol=0.40, sistemas=sis)
        libres = [n for n in self.pr.extremos_libres() if not sis or n["sis"] in sis]
        sueltas = [c for c in self.pr.columnas_sin_pareja() if not sis or any(f"({K.SISTEMAS[s]['corto']}," in c
                                                                              for s in sis)]
        txt = (f"Se unieron {len(hechos)} extremo(s):\n• " + "\n• ".join(hechos[:15]) if hechos
               else "No había extremos sueltos a menos de 40 cm de la red.")
        if libres:
            txt += (f"\n\nQuedan {len(libres)} extremo(s) sin conectar (marcados con un círculo rojo): "
                    + ", ".join(f"{n['id']} ({self.pr.niv[n['nivel']]['nombre']})" for n in libres[:12]) + ".")
        if sueltas:
            txt += "\n\nSubidas o bajadas que no llegan a otro nivel: " + ", ".join(sueltas) + "."
        self.recalcular(inmediato=True)
        messagebox.showinfo(APP_NOMBRE, txt)

    def _cambiar_auto(self):
        cfg = leer_config()
        cfg["calculo_auto"] = bool(self.var_auto.get())
        guardar_config(cfg)
        if self.var_auto.get() and getattr(self, "pendiente", False):
            self._recalcular()

    def _recalcular(self):
        self._pend = None
        self.pendiente = False
        try:
            self.res = C.calcular_todo(self.pr)
        except Exception as ex:
            self.res = {}
            messagebox.showerror(APP_NOMBRE, f"Error en el cálculo:\n{ex}")
        self.pintar_estado()
        self.pintar_resultados()
        self._pintar_calentador()
        self._pintar_almacen()
        self.redibujar()

    def sistemas_pestana(self):
        for p in K.PESTANAS:
            if p[0] == self.pestana:
                return p[2]
        return []

    def pintar_estado(self):
        sis = self.sistemas_pestana()
        self.punto.delete("all")
        if not sis:
            n = len(self.pr.d["niveles"])
            self.lbl_estado.configure(text=f"Edificio con {n} nivel(es)")
            f = self.nivel().get("fondo")
            self.lbl_estado2.configure(text=f"{self.nivel()['nombre']} · fondo: {f['archivo'] if f else 'sin plano'}")
            self.punto.create_oval(2, 2, 12, 12, fill=STEEL, outline="")
            return
        ok_tot, hay = True, False
        for s in sis:
            r = self.res.get(s)
            if not r or not r.get("calculado", True):
                continue
            hay = True
            ok_tot = ok_tot and r["ok"]
        r = self.res.get(self.sis, {})
        nombre = K.SISTEMAS[self.sis]["nombre"]
        if not hay:
            self.lbl_estado.configure(text="Presione «Calcular»" if getattr(self, "pendiente", False) else
                                      "Dibuje la red y coloque la fuente o descarga para calcular")
            self.punto.create_oval(2, 2, 12, 12, fill=MUTED, outline="")
            self.lbl_estado2.configure(text="")
            return
        if r.get("calculado", True) and r:
            txt = f"{nombre} {'cumple' if r['ok'] else 'no cumple'}"
        else:
            txt = f"{nombre}: sin red"
        otros = [f"{K.SISTEMAS[s]['nombre']} {'✓' if self.res[s]['ok'] else '✗'}" for s in sis
                 if s != self.sis and self.res.get(s, {}).get("calculado", True) and s in self.res]
        self.lbl_estado.configure(text=txt + ("   ·   " + "   ".join(otros) if otros else ""))
        self.lbl_estado2.configure(text=r.get("resumen", ""))
        col = OK if r.get("ok", True) else NO
        if getattr(self, "pendiente", False):
            self.lbl_estado.configure(text="Hay cambios sin calcular: presione «Calcular»")
            self.lbl_estado2.configure(text="Los resultados que se ven son del último cálculo.")
            col = "#E39B0B"
        self.punto.create_oval(2, 2, 12, 12, fill=col, outline="")

    COLS = {
        "agua": [("t", "Tramo", 60), ("nod", "Nodos", 110), ("niv", "Nivel", 110), ("L", "L (m)", 60), ("um", "UM", 60),
                 ("Q", "Q (l/s)", 70), ("mat", "Material", 200), ("d", "Diámetro", 110), ("v", "v (m/s)", 70),
                 ("hf", "hf (m)", 70), ("p", "P final (m.c.a.)", 110), ("e", "Estado", 80)],
        "san": [("t", "Tramo", 60), ("nod", "Nodos", 110), ("niv", "Nivel", 110), ("L", "L (m)", 60), ("u", "UD", 60),
                ("d", "Diámetro", 120), ("s", "Pend. (%)", 70), ("cap", "Capacidad (UD)", 110),
                ("uso", "Uso (%)", 70), ("vl", "v lleno (m/s)", 90), ("e", "Estado", 80)],
        "pluv": [("t", "Tramo", 60), ("nod", "Nodos", 110), ("niv", "Nivel", 110), ("L", "L (m)", 60), ("u", "Q (l/s)", 70),
                 ("d", "Diámetro", 120), ("s", "Pend. (%)", 70), ("cap", "Capacidad (l/s)", 110),
                 ("uso", "Uso (%)", 70), ("vl", "v lleno (m/s)", 90), ("e", "Estado", 80)],
        "gas": [("t", "Tramo", 60), ("nod", "Nodos", 110), ("niv", "Nivel", 110), ("z", "Zona", 60), ("m", "Método", 130),
                ("L", "L (m)", 60), ("Le", "Le (m)", 60), ("Q", "Q (m³/h)", 80), ("mat", "Material", 190),
                ("d", "Diámetro", 110), ("pct", "Caída acum. (%)", 110), ("p", "P final", 110), ("e", "Estado", 80)],
        "mue": [("n", "Mueble / aparato", 280), ("niv", "Nivel", 120), ("um", "UM / Q", 80), ("p", "Presión", 110),
                ("min", "Mínima", 90), ("e", "Estado", 80)],
        "msg": [("tipo", "Tipo", 80), ("txt", "Mensaje", 1100)],
    }

    def _nivel_tramo(self, tid):
        tr = self.pr.tra.get(tid)
        if not tr:
            return ""
        a, b = self.pr.nod[tr["a"]], self.pr.nod[tr["b"]]
        if a["nivel"] == b["nivel"]:
            return self.pr.niv[a["nivel"]]["nombre"]
        return f"{self.pr.niv[a['nivel']]['nombre'][:10]}–{self.pr.niv[b['nivel']]['nombre'][:10]}"

    def pintar_resultados(self):
        vista = self.var_vista.get()
        self.tabla.delete(*self.tabla.get_children())
        sis = self.sis if self.pestana != "edif" else None
        if not sis:
            self._columnas("msg")
            self.lbl_res.configure(text="Resultados")
            for s in ("af", "ac", "san", "pluv", "gas", "pci"):
                r = self.res.get(s)
                if r and r.get("calculado", True):
                    self.tabla.insert("", "end", values=(K.SISTEMAS[s]["corto"], r["resumen"]),
                                      tags=("mal",) if not r["ok"] else ())
            return
        r = self.res.get(sis, {})
        self.lbl_res.configure(text=f"Resultados · {K.SISTEMAS[sis]['nombre']}")
        if vista == "Mensajes":
            self._columnas("msg")
            for i, (tipo, txt) in enumerate(r.get("mensajes", [])):
                self.tabla.insert("", "end", values=(tipo.capitalize(), txt),
                                  tags=("mal",) if tipo == "error" else (("par",) if i % 2 else ()))
            return
        if vista == "Muebles":
            self._columnas("mue")
            for i, (nid, x) in enumerate(r.get("nodos", {}).items()):
                n = self.pr.nod.get(nid)
                if not n or not (n.get("mueble") or n["tipo"] == "fuente"):
                    continue
                niv = self.pr.niv[n["nivel"]]["nombre"]
                if sis in ("af", "ac", "pci"):
                    vals = (x["nombre"], niv, f"{x['um']:.2f}" if sis != "pci" else f"{x['Q']:.2f} l/s",
                            self._p(x["p"]), "—" if x["pmin"] is None else self._p(x["pmin"], False),
                            "Cumple" if x["ok"] else "No cumple")
                elif sis == "gas":
                    u = "g/cm²" if x["zona"] == "baja" else "kg/cm²"
                    vals = (x["nombre"], niv, f"{x['Q']:.3f} m³/h", f"{x['p']:.2f} {u}", f"{x['pct']:.2f} % caída",
                            "")
                else:
                    vals = (x["nombre"], niv, f"{x['u']:.2f}", "", "", "")
                tags = ["iid:" + nid]
                if not x.get("ok", True):
                    tags.append("mal")
                elif i % 2:
                    tags.append("par")
                self.tabla.insert("", "end", values=vals, tags=tuple(tags))
            return
        clave = "agua" if sis in ("af", "ac", "pci") else sis
        self._columnas(clave)
        for i, (tid, x) in enumerate(sorted(r.get("tramos", {}).items(), key=lambda kv: int(kv[0][1:]))):
            niv = self._nivel_tramo(tid)
            nodos = f"{x.get('de', '')} → {x.get('a', '')}"
            fijo = " *" if x.get("fijo") else ""
            est = "Cumple" if x["ok"] else "No cumple"
            if clave == "agua":
                vals = (tid, nodos, niv, f"{x['L']:.2f}", f"{x['um']:.2f}", f"{x['Q']:.3f}",
                        K.MATERIALES[x["mat"]]["nombre"], x["diam"] + fijo, f"{x['v']:.2f}", f"{x['hf']:.3f}",
                        self._p(x["p_fin"], False), est)
            elif clave in ("san", "pluv"):
                vals = (tid, nodos, niv, f"{x['L']:.2f}", f"{x['u']:.2f}", x["diam"] + fijo,
                        "vertical" if x["vertical"] else f"{x['pend']:g}", f"{x['cap']:.2f}",
                        f"{x['uso'] * 100:.0f}", f"{x['v_lleno']:.2f}", est)
            else:
                vals = (tid, nodos, niv, x["zona"], x["metodo"], f"{x['L']:.2f}", f"{x['Le']:.2f}", f"{x['Q']:.3f}",
                        K.MATERIALES[x["mat"]]["nombre"], x["diam"] + fijo, f"{x['pct']:.2f}",
                        f"{x['p_fin']:.3f} {x['unidad']}", est)
            tags = ["iid:" + tid]
            if not x["ok"]:
                tags.append("mal")
            elif i % 2:
                tags.append("par")
            self.tabla.insert("", "end", values=vals, tags=tuple(tags))

    def _p(self, mca, unidad=True, dec=None):
        """Presión (calculada en m.c.a.) en la unidad elegida en «Ver en el plano»."""
        return K.fmt_p(mca, self.pr.P, unidad, dec)

    def _columnas(self, clave):
        cols = self.COLS[clave]
        self.tabla.configure(columns=[c[0] for c in cols])
        for c, t, w in cols:
            if clave == "agua" and c == "p":
                t = f"P final ({K.unidad_pres(self.pr.P)[0]})"
            self.tabla.heading(c, text=t)
            self.tabla.column(c, width=w, minwidth=40, anchor="w" if c in ("mat", "txt", "n", "niv", "m") else "e",
                              stretch=c in ("txt", "mat", "n"))

    def _clic_tabla(self, ev):
        s = self.tabla.selection()
        if not s:
            return
        for tag in self.tabla.item(s[0], "tags"):
            if tag.startswith("iid:"):
                eid = tag[4:]
                if eid in self.pr.tra:
                    self.sel = ("tramo", eid)
                    nodo = self.pr.nod[self.pr.tra[eid]["a"]]
                elif eid in self.pr.nod:
                    n = self.pr.nod[eid]
                    self.sel = ("mueble", n["mueble"]) if n.get("mueble") else ("nodo", eid)
                    nodo = n
                else:
                    return
                if nodo["nivel"] != self.nivel_id:
                    self.nivel_id = nodo["nivel"]
                    self._actualizar_niveles()
                self.construir_propiedades()
                self.redibujar()

    def copiar_tabla(self):
        cols = self.tabla["columns"]
        filas = ["\t".join(self.tabla.heading(c)["text"] for c in cols)]
        for it in self.tabla.get_children():
            filas.append("\t".join(str(v) for v in self.tabla.item(it, "values")))
        self.clipboard_clear()
        self.clipboard_append("\n".join(filas))

    # ============================================================= lienzo ==
    def a_pantalla(self, x, y):
        return x * self.z + self.panx, y * self.z + self.pany

    def a_mundo(self, sx, sy):
        return (sx - self.panx) / self.z, (sy - self.pany) / self.z

    def ajustar_vista(self):
        import render
        W, H = max(self.cv.winfo_width(), 200), max(self.cv.winfo_height(), 200)
        x0, y0, x1, y1 = render.extension_nivel(self.pr, self.nivel_id, self.cache_fondo)
        m = 40
        self.z = min((W - 2 * m) / max(x1 - x0, 1.0), (H - 2 * m) / max(y1 - y0, 1.0))
        self.panx = m - x0 * self.z + ((W - 2 * m) - (x1 - x0) * self.z) / 2
        self.pany = m - y0 * self.z + ((H - 2 * m) - (y1 - y0) * self.z) / 2
        self.redibujar()

    def _rueda(self, ev):
        self._zoom(ev.x, ev.y, 1.2 if ev.delta > 0 else 1 / 1.2)

    def _zoom(self, sx, sy, f):
        nz = min(max(self.z * f, 0.5), 3000)
        f = nz / self.z
        self.panx = sx - (sx - self.panx) * f
        self.pany = sy - (sy - self.pany) * f
        self.z = nz
        self.redibujar()

    def _pan_ini(self, ev):
        self._pan = (ev.x, ev.y)

    def _pan_mov(self, ev):
        dx, dy = ev.x - self._pan[0], ev.y - self._pan[1]
        self._pan = (ev.x, ev.y)
        self.panx += dx
        self.pany += dy
        self.cv.move("all", dx, dy)

    def redibujar(self):
        cv = self.cv
        cv.delete("all")
        self._puestas = []           # cajas de texto ya colocadas (para no encimar etiquetas)
        W, H = cv.winfo_width(), cv.winfo_height()
        if W < 10 or H < 10:
            return
        niv = self.nivel()
        f = niv.get("fondo")
        if f:
            try:
                img = F.dibujar(f, self.cache_fondo, self.z, self.panx, self.pany, W, H)
                self._foto = ImageTk.PhotoImage(img)
                cv.create_image(0, 0, image=self._foto, anchor="nw")
            except Exception:
                self._foto = None
        else:
            paso = 1.0
            while paso * self.z < 25:
                paso *= 5
            x0, y0 = self.a_mundo(0, 0)
            x1, y1 = self.a_mundo(W, H)
            x = math.floor(x0 / paso) * paso
            while x <= x1:
                sx = self.a_pantalla(x, 0)[0]
                cv.create_line(sx, 0, sx, H, fill="#EEF1F4")
                x += paso
            y = math.floor(y0 / paso) * paso
            while y <= y1:
                sy = self.a_pantalla(0, y)[1]
                cv.create_line(0, sy, W, sy, fill="#EEF1F4")
                y += paso
        sis_tab = self.sistemas_pestana()
        pr = self.pr
        # nivel de referencia (tenue, punteado)
        if self.ref_id and self.ref_id != self.nivel_id:
            for t in pr.d["tramos"]:
                a, b = pr.nod[t["a"]], pr.nod[t["b"]]
                if a["nivel"] == self.ref_id and b["nivel"] == self.ref_id:
                    pa, pb = self.a_pantalla(a["x"], a["y"]), self.a_pantalla(b["x"], b["y"])
                    cv.create_line(*pa, *pb, fill=aclarar(K.SISTEMAS[t["sis"]]["color"], 0.6), width=2, dash=(4, 3))
        # tramos
        etiquetas = []
        conexiones = []              # puntos donde AF y AC entran al mueble (se dibujan sobre el círculo)
        r_mueble = self._r_mueble()
        for t in pr.d["tramos"]:
            a, b = pr.nod[t["a"]], pr.nod[t["b"]]
            if a["nivel"] != self.nivel_id and b["nivel"] != self.nivel_id:
                continue
            base = K.SISTEMAS[t["sis"]]["color"]
            if self.pestana == "edif":
                col, w = base, 2
            elif t["sis"] == self.sis:
                col, w = base, 4
            elif t["sis"] in sis_tab:
                col, w = aclarar(base, 0.35), 3
            else:
                col, w = aclarar(base, 0.75), 2
            r = self.res.get(t["sis"], {}).get("tramos", {}).get(t["id"])
            if r and t["sis"] == self.sis and self.pestana != "edif" and self.ver["vel"].get():
                col = self._col_vel(t["sis"], r)
            elif r and not r["ok"] and t["sis"] in sis_tab:
                col = NO
            rret = next((rt["tramos"][t["id"]] for _, rt in self._retornos() if t["id"] in rt["tramos"]), None) \
                if t.get("retorno") else None
            if (r or rret) and t["sis"] == self.sis and self.pestana != "edif" and self.ver["grosor"].get():
                w = max(2.0, min(10.0, 2.5 + 2.2 * math.log(max((r or rret)["di"], 10.0) / 10.0)))
            seleccionado = self.sel == ("tramo", t["id"])
            if a["nivel"] == self.nivel_id and b["nivel"] == self.nivel_id:
                pa, pb = self.a_pantalla(a["x"], a["y"]), self.a_pantalla(b["x"], b["y"])
                pts = [c for q in self._ruta_tramo(a, b, pa, pb, r_mueble, col, conexiones) for c in q]
                if seleccionado:
                    cv.create_line(*pts, fill=SEL, width=w + 6, capstyle="round", joinstyle="round")
                alta_gas = t["sis"] == "gas" and r and r.get("zona") == "alta"
                if t.get("retorno"):
                    cv.create_line(*pts, fill=col, width=max(2, w - 1), dash=(8, 5), tags=("tramo",))
                elif alta_gas:                     # alta presión regulada: línea de trazo y punto
                    cv.create_line(*pts, fill=col, width=w + 1, dash=(14, 4, 3, 4), tags=("tramo",))
                else:
                    cv.create_line(*pts, fill=col, width=w, capstyle="round", joinstyle="round", tags=("tramo",))
                largo = math.hypot(pb[0] - pa[0], pb[1] - pa[1])
                if t["sis"] == self.sis and self.pestana != "edif" and largo > 45:
                    txt = self._etq_tramo(t, r) if not t.get("retorno") else (
                        "RET" + (f" {rret['diam']}" if rret and self.ver["diam"].get() else "") +
                        (f" · {rret['Q'] * 60:.1f} l/min" if rret and self.ver["gasto"].get() else "") +
                        (f" · v {rret['v']:.2f} m/s · hf {rret['hf']:.3f} m" if rret and self.ver["datos"].get()
                         else ""))
                    if t["sis"] == "gas" and r and r.get("zona"):
                        txt = ("APR" if r["zona"] == "alta" else "BPR") + (" · " + txt if txt else "")
                    if txt:
                        etiquetas.append(((pa[0] + pb[0]) / 2, (pa[1] + pb[1]) / 2, txt, col,
                                          abs(pb[0] - pa[0]) >= abs(pb[1] - pa[1]), largo))
            else:
                n = a if a["nivel"] == self.nivel_id else b
                otro = b if n is a else a
                p = self.a_pantalla(n["x"], n["y"])
                sube = pr.niv[otro["nivel"]]["elev"] > pr.niv[n["nivel"]]["elev"]
                rr = 8
                cv.create_oval(p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr, outline=SEL if seleccionado else col,
                               width=3, fill="white")
                cv.create_text(p[0], p[1], text="↑" if sube else "↓", fill=col, font=(self.fam_cuerpo, 9, "bold"))
                if t["sis"] == self.sis or self.pestana == "edif":
                    txt = (f"{n['columna']} · " if n.get("columna") else "") + \
                        f"{'SUBE' if sube else 'BAJA'} a {pr.niv[otro['nivel']]['nombre']}"
                    extra = self._etq_tramo(t, r) if self.pestana != "edif" else (r["diam"] if r else "")
                    self._texto_libre(cv, txt + (" · " + extra if extra else ""), col, (self.fam_cuerpo, 8),
                                      [(p[0] + 11, p[1] - 4, "sw", "left"), (p[0] + 11, p[1] + 4, "nw", "left"),
                                       (p[0] - 11, p[1] - 4, "se", "right"), (p[0] - 11, p[1] + 4, "ne", "right")],
                                      fondo=False)
        # etiquetas de tramos: primero los más largos; si chocan con otra se prueba del otro lado o se omiten
        for (x, y, txt, col, horiz, largo) in sorted(etiquetas, key=lambda e: -e[5]):
            fnt = (self.fam_cuerpo, 9 if "\n" not in txt else 8, "bold")
            self._texto_libre(cv, txt, col, fnt, [(x, y - 6, "s", "center"), (x, y + 6, "n", "center")] if horiz
                              else [(x + 7, y, "w", "left"), (x - 7, y, "e", "right")])
        # nodos (sus textos se ponen después de los muebles, que tienen prioridad)
        diferidos = []
        grado = {}
        for t in pr.d["tramos"]:
            grado[t["a"]] = grado.get(t["a"], 0) + 1
            grado[t["b"]] = grado.get(t["b"], 0) + 1
        ver_nnod = self.ver["nnod"].get() and self.pestana != "edif"
        fnt_nodo = (self.fam_cuerpo, 7)
        for n in pr.d["nodos"]:
            if n["nivel"] != self.nivel_id:
                continue
            p = self.a_pantalla(n["x"], n["y"])
            if n["sis"] == self.sis and self.pestana != "edif" and n["tipo"] in ("paso", "accesorio") \
                    and grado.get(n["id"], 0) == 1:
                cv.create_oval(p[0] - 7, p[1] - 7, p[0] + 7, p[1] + 7, outline=NO, width=2)   # extremo sin conectar
            if ver_nnod and n["sis"] == self.sis and n["tipo"] != "mueble":
                diferidos.append((n["id"], aclarar(K.SISTEMAS[n["sis"]]["color"], 0.15), fnt_nodo,
                                  [(p[0] + 5, p[1] - 4, "sw", "left"), (p[0] - 5, p[1] - 4, "se", "right"),
                                   (p[0] + 5, p[1] + 4, "nw", "left"), (p[0] - 5, p[1] + 4, "ne", "right")]))
            base = K.SISTEMAS[n["sis"]]["color"]
            activo = n["sis"] == self.sis or self.pestana == "edif"
            col = base if activo else aclarar(base, 0.6)
            sel = self.sel == ("nodo", n["id"])
            rn = self.res.get(n["sis"], {}).get("nodos", {}).get(n["id"]) if self.pestana != "edif" else None
            rn_col = self._col_pres(n["sis"], rn) if (rn and n["sis"] == self.sis and self.ver["pres"].get()
                                                      and n["sis"] not in ("san", "pluv") and "p" in rn) else None
            if n["tipo"] == "fuente":
                r = 9
                cv.create_rectangle(p[0] - r, p[1] - r, p[0] + r, p[1] + r, fill=col, outline=SEL if sel else "white",
                                    width=2)
                letra = {"tinaco": "T", "hidro": "H", "cisterna": "Ci", "toma": "M", "descarga": "D", "carcamo": "CB", "tanque": "G",
                         "medidor": "M", "bomba": "B", "cal_fuente": "C"}.get(n.get("fuente"), "F")
                cv.create_text(p[0], p[1], text=letra, fill="white", font=(self.fam_cuerpo, 9, "bold"))
            elif n["tipo"] == "regulador":
                cv.create_polygon(p[0], p[1] - 10, p[0] + 9, p[1] + 7, p[0] - 9, p[1] + 7, fill=col,
                                  outline=SEL if sel else "white", width=2)
                if activo:
                    self._texto_libre(cv, ("APR", "BPR", "BPR")[self._etapa(n)], col,
                                      (self.fam_cuerpo, 7, "bold"),
                                      [(p[0] + 12, p[1], "w", "left"), (p[0] - 12, p[1], "e", "right"),
                                       (p[0], p[1] - 13, "s", "center"), (p[0], p[1] + 10, "n", "center")])
            elif n["tipo"] == "accesorio":
                ang = 0.0
                for tt in pr.tramos_de(n["id"]):
                    o = pr.nod[tt["b"] if tt["a"] == n["id"] else tt["a"]]
                    if o["nivel"] == n["nivel"] and (o["x"], o["y"]) != (n["x"], n["y"]):
                        ang = math.atan2(-(o["y"] - n["y"]), o["x"] - n["x"])
                        break
                L, A = 9, 6
                ca, sa = math.cos(ang), math.sin(ang)
                info_acc = K.ACCESORIOS.get(n.get("acc"), {})
                if info_acc.get("registro"):
                    rr = 9
                    cv.create_rectangle(p[0] - rr, p[1] - rr, p[0] + rr, p[1] + rr, fill="white",
                                        outline=SEL if sel else col, width=2)
                    cv.create_line(p[0] - rr + 3, p[1] - rr + 3, p[0] + rr - 3, p[1] + rr - 3, fill=col, width=1)
                    cv.create_line(p[0] - rr + 3, p[1] + rr - 3, p[0] + rr - 3, p[1] - rr + 3, fill=col, width=1)
                elif info_acc.get("bomba"):
                    rb = 10
                    cv.create_oval(p[0] - rb, p[1] - rb, p[0] + rb, p[1] + rb, fill="white",
                                   outline=SEL if sel else col, width=2)
                    pts = []
                    for (u, v) in ((6, 0), (-4, 5), (-4, -5)):
                        pts += [p[0] + u * ca - v * sa, p[1] - (u * sa + v * ca)]
                    cv.create_polygon(*pts, fill=col, outline="")
                else:
                    pts = []
                    for (u, v) in ((-L, -A), (L, A), (L, -A), (-L, A)):
                        pts += [p[0] + u * ca - v * sa, p[1] - (u * sa + v * ca)]
                    cv.create_polygon(*pts, fill="white", outline=SEL if sel else (rn_col or col), width=2)
                if activo:
                    abr = info_acc.get("abr", "A")
                    ret = next((rt for _, rt in self._retornos() if n["id"] in rt.get("bombas", [])),
                               self.res.get("ac", {}).get("retorno")) if n.get("acc") == "bomba_rec" else None
                    if ret and self.pestana != "edif":
                        abr += f" · {ret['Q_lmin']:.1f} l/min · {ret['H']:.1f} m"
                    rg = rn.get("registro") if rn else None
                    if rg and self.pestana != "edif":
                        abr += f" {rg['medida'].replace(' cm', '')} · p {rg['prof']:.2f}"
                    self._texto_libre(cv, abr, col, (self.fam_cuerpo, 7, "bold"),
                                      [(p[0], p[1] - 12, "s", "center"), (p[0], p[1] + 12, "n", "center"),
                                       (p[0] + 13, p[1], "w", "left"), (p[0] - 13, p[1], "e", "right"),
                                       (p[0] + 12, p[1] - 12, "sw", "left"), (p[0] + 12, p[1] + 12, "nw", "left"),
                                       (p[0] - 12, p[1] - 12, "se", "right"), (p[0] - 12, p[1] + 12, "ne", "right"),
                                       (p[0], p[1] - 26, "s", "center"), (p[0], p[1] + 26, "n", "center")])
            elif n["tipo"] == "paso" and rn_col and n["sis"] == self.sis:
                r = 5.5 if sel else 4.5
                cv.create_oval(p[0] - r, p[1] - r, p[0] + r, p[1] + r, fill=rn_col, outline=SEL if sel else "white",
                               width=1.5)
            elif n["tipo"] == "paso" and activo and (self.herr in ("tubo", "sel", "vert") or sel or ver_nnod):
                r = 4 if sel else 2.5
                cv.create_oval(p[0] - r, p[1] - r, p[0] + r, p[1] + r, fill=SEL if sel else col, outline="")
            if rn and n["sis"] == self.sis and self.ver["datos"].get() and n["tipo"] == "paso" \
                    and self.sis not in ("san", "pluv") and "p" in rn:
                txt = f"{rn['pct']:.3f} %" if self.sis == "gas" else self._p(rn["p"])
                diferidos.append((txt, rn_col or MUTED, (self.fam_cuerpo, 8),
                                  [(p[0] + 6, p[1] + 5, "nw", "left"), (p[0] - 6, p[1] + 5, "ne", "right"),
                                   (p[0] + 6, p[1] - 5, "sw", "left"), (p[0] - 6, p[1] - 5, "se", "right")]))
        # muebles
        for m in pr.d["muebles"]:
            if m["nivel"] != self.nivel_id:
                continue
            cat = K.MUEBLES[m["tipo"]]
            p = self.a_pantalla(m["x"], m["y"])
            activo = self.pestana == "edif" or any(s in sis_tab for s in cat["sis"])
            r = self._r_mueble()
            sel = self.sel == ("mueble", m["id"])
            borde = SEL if sel else (INK if activo else "#C4CAD2")
            ancho_b = 3 if sel else 2
            if activo and not sel and self.ver["pres"].get() and self.sis not in ("san", "pluv") \
                    and self.pestana != "edif":
                for nid, rr in self.res.get(self.sis, {}).get("nodos", {}).items():
                    if pr.nod.get(nid, {}).get("mueble") == m["id"] and pr.nod[nid]["sis"] == self.sis:
                        borde, ancho_b = self._col_pres(self.sis, rr), 4
            cv.create_oval(p[0] - r, p[1] - r, p[0] + r, p[1] + r, fill="white", outline=borde, width=ancho_b)
            self._puestas.append((p[0] - r, p[1] - r, p[0] + r, p[1] + r))
            cv.create_text(p[0], p[1], text=cat["abr"], fill=INK if activo else "#AEB5BE",
                           font=(self.fam_cuerpo, 9, "bold"))
            if activo and self.pestana != "edif":
                for nid, rr in self.res.get(self.sis, {}).get("nodos", {}).items():
                    # al lado del círculo (abajo suelen llegar las tuberías)
                    lugares = [(p[0] + r + 4, p[1] - r + 4, "w", "left"), (p[0] - r - 4, p[1] - r + 4, "e", "right"),
                               (p[0], p[1] - r - 3, "s", "center"), (p[0] + r + 4, p[1] + r - 2, "w", "left"),
                               (p[0], p[1] + r + 8, "n", "center")]
                    if pr.nod.get(nid, {}).get("mueble") == m["id"] and rr.get("pmin") is not None:
                        self._texto_libre(cv, self._p(rr["p"], dec=1), OK if rr["ok"] else NO,
                                          (self.fam_cuerpo, 8, "bold"), lugares)
                    elif self.sis == "gas" and pr.nod.get(nid, {}).get("mueble") == m["id"] \
                            and pr.nod[nid]["sis"] == "gas" and self.ver["datos"].get():
                        self._texto_libre(cv, f"{rr['pct']:.3f} %", self._col_pres("gas", rr),
                                          (self.fam_cuerpo, 8, "bold"), lugares)
        for (x, y, col, nid) in conexiones:
            cv.create_oval(x - 3.5, y - 3.5, x + 3.5, y + 3.5, fill=col, outline="white", width=1)
            if ver_nnod and pr.nod[nid]["sis"] == self.sis:
                diferidos.append((nid, col, fnt_nodo, [(x + 5, y + 3, "nw", "left"), (x - 5, y + 3, "ne", "right"),
                                                       (x + 5, y - 3, "sw", "left"), (x - 5, y - 3, "se", "right")]))
        for d in diferidos:
            self._texto_libre(cv, *d)
        # leyenda de colores
        if self.pestana != "edif" and self.res.get(self.sis, {}).get("tramos"):
            grupos = []
            if self.ver["vel"].get():
                bandas = self._bandas_vel(self.sis)
                if self.sis in ("san", "pluv"):
                    bandas = bandas + [(None, self.GRIS_V, "Bajada (vertical)")]
                grupos.append((f"Velocidad · {K.SISTEMAS[self.sis]['nombre']}", bandas))
            if self.ver["pres"].get() and self.sis not in ("san", "pluv"):
                grupos.append(("Caída de presión en nodos" if self.sis == "gas" else "Presión en nodos",
                               self._bandas_pres(self.sis)))
            if grupos:
                self._leyenda(cv, grupos)
        # punto base (para empalmar las plantas de todos los niveles)
        pb = pr.d.get("punto_base")
        if pb:
            X, Y = self.a_pantalla(*pb)
            cm = "#C2185B"
            cv.create_oval(X - 9, Y - 9, X + 9, Y + 9, outline=cm, width=2)
            cv.create_line(X - 14, Y, X + 14, Y, fill=cm, width=1.5)
            cv.create_line(X, Y - 14, X, Y + 14, fill=cm, width=1.5)
            cv.create_text(X + 12, Y + 12, text="Punto base", anchor="nw", fill=cm, font=(self.fam_cuerpo, 8, "bold"))
        # calibración
        for i, (x, y) in enumerate(self.calib):
            p = self.a_pantalla(x, y)
            cv.create_oval(p[0] - 5, p[1] - 5, p[0] + 5, p[1] + 5, outline=SEL, width=2)
        self.cv.create_line(0, 0, 0, 0, fill=K.SISTEMAS.get(self.sis, {}).get("color", STEEL), width=2, dash=(5, 3),
                            tags=("previa",))

    def _r_mueble(self):
        """Radio del círculo del mueble en pantalla; abarca las conexiones de fría y caliente."""
        return max(11.0, min(22.0, 0.22 * self.z), self.pr.SEP_CONEXION * self.z + 5)

    def _ruta_tramo(self, a, b, pa, pb, rm, col, conexiones):
        """Puntos en pantalla del tramo a-b. Donde el tramo entra al círculo de un mueble se marca un punto del
        color del sistema (la fría y la caliente tienen cada una su conexión)."""
        for n, p, q in ((a, pa, pb), (b, pb, pa)):
            m = self.pr.mue.get(n.get("mueble")) if n.get("mueble") else None
            if not m or n["sis"] not in ("af", "ac"):
                continue
            c = self.a_pantalla(m["x"], m["y"])
            dx, dy = q[0] - p[0], q[1] - p[1]
            L = math.hypot(dx, dy)
            if L < 1e-6:
                continue
            ux, uy = dx / L, dy / L
            wx, wy = p[0] - c[0], p[1] - c[1]
            bw = wx * ux + wy * uy
            disc = bw * bw - (wx * wx + wy * wy - rm * rm)
            if disc < 0:
                continue
            t = -bw + math.sqrt(disc)
            if 0 <= t < L:
                conexiones.append((p[0] + ux * t, p[1] + uy * t, col, n["id"]))
        return [pa, pb]

    # ---------------------------------------------------------- búsquedas --
    def _tol(self, px=9):
        return px / self.z

    def buscar_nodo(self, x, y, sis=None, px=9):
        mejor, dmin = None, self._tol(px)
        for n in self.pr.d["nodos"]:
            if n["nivel"] != self.nivel_id or (sis and n["sis"] != sis):
                continue
            d = math.hypot(n["x"] - x, n["y"] - y)
            if d < dmin:
                mejor, dmin = n, d
        return mejor

    def buscar_mueble(self, x, y, sistemas=None):
        mejor, dmin = None, max(self._tol(13), 0.22)
        for m in self.pr.d["muebles"]:
            if m["nivel"] != self.nivel_id:
                continue
            if sistemas and not any(s in K.MUEBLES[m["tipo"]]["sis"] for s in sistemas):
                continue
            d = math.hypot(m["x"] - x, m["y"] - y)
            if d < dmin:
                mejor, dmin = m, d
        return mejor

    def buscar_tramo(self, x, y, sis=None, px=7):
        mejor, dmin, tt = None, self._tol(px), 0
        for t in self.pr.d["tramos"]:
            if sis and t["sis"] != sis:
                continue
            a, b = self.pr.nod[t["a"]], self.pr.nod[t["b"]]
            if a["nivel"] != self.nivel_id or b["nivel"] != self.nivel_id:
                continue
            d, s = dist_punto_segmento(x, y, a["x"], a["y"], b["x"], b["y"])
            if d < dmin:
                mejor, dmin, tt = t, d, s
        return mejor, tt

    def nodo_en(self, x, y, crear=True):
        """Nodo del sistema activo en (x, y): existente, de mueble, sobre un tramo (lo divide) o nuevo."""
        n = self.buscar_nodo(x, y, self.sis)
        if n:
            return n
        m = self.buscar_mueble(x, y, [self.sis])
        if m:
            return self.pr.nodo_de_mueble(m, self.sis)
        t, s = self.buscar_tramo(x, y, self.sis)
        if t:
            a, b = self.pr.nod[t["a"]], self.pr.nod[t["b"]]
            return self.pr.dividir_tramo(t["id"], a["x"] + (b["x"] - a["x"]) * s, a["y"] + (b["y"] - a["y"]) * s)
        if not crear:
            return None
        return self.pr.agregar_nodo(self.sis, self.nivel_id, x, y)

    def _cambiar_orto(self, valor=None):
        cfg = leer_config()
        cfg["orto"] = self.var_orto.get()
        guardar_config(cfg)

    def _alternar_orto(self, ev=None):
        """F8: alterna Libre → 90° → 45° → Libre."""
        orden = ["Libre", "90°", "45°"]
        self.var_orto.set(orden[(orden.index(self.var_orto.get()) + 1) % 3] if self.var_orto.get() in orden
                          else "90°")
        self._cambiar_orto()
        self.lbl_coord.configure(text=f"Orto: {self.var_orto.get()}")

    def _destino_fijo(self, x, y):
        """Nodo del sistema activo o mueble que está bajo el cursor (al trazar se conecta ahí aunque haya Orto)."""
        n = self.buscar_nodo(x, y, self.sis)
        if n and n["id"] != self.ultimo:
            return n
        return self.buscar_mueble(x, y, [self.sis])

    def _alinear_con_mueble(self, u, n, ev):
        """Con Orto, al llegar a un mueble el nodo anterior se corre sobre su propia línea para que el último
        tramo quede a escuadra con el mueble (sin quiebres). Solo si el nodo anterior es de paso y está alineado."""
        modo = self.var_orto.get()
        if ev is not None and (ev.state & 0x0001):
            modo = "90°" if modo == "Libre" else "Libre"
        if modo == "Libre" or u["tipo"] != "paso" or u.get("columna") or u["nivel"] != n["nivel"]:
            return
        ts = self.pr.tramos_de(u["id"])
        if not ts or len(ts) > 2:
            return
        otros = [self.pr.nod[t["b"] if t["a"] == u["id"] else t["a"]] for t in ts]
        if any(o["nivel"] != u["nivel"] for o in otros):
            return
        o1 = otros[0]
        dx, dy = u["x"] - o1["x"], u["y"] - o1["y"]
        L = math.hypot(dx, dy)
        if L < 1e-6:
            return
        ux, uy = dx / L, dy / L
        if len(otros) == 2:
            o2 = otros[1]
            if abs((o2["x"] - u["x"]) * uy - (o2["y"] - u["y"]) * ux) > 0.02 * max(L, 1e-6):
                return                                   # no están alineados: es un codo
        s = (n["x"] - o1["x"]) * ux + (n["y"] - o1["y"]) * uy
        if len(otros) == 2:
            L2 = (otros[1]["x"] - o1["x"]) * ux + (otros[1]["y"] - o1["y"]) * uy
            lo, hi = min(0.0, L2), max(0.0, L2)
            if not (lo + 0.02 < s < hi - 0.02):
                return
        elif s <= 0.02:
            return
        if abs(s - L) > 1.5:                             # no se mueve más de 1.5 m
            return
        u["x"], u["y"] = o1["x"] + ux * s, o1["y"] + uy * s

    def _orto(self, x, y, ev):
        """Bloquea la dirección del trazo a 0/90° o a múltiplos de 45° (Mayús invierte Libre ↔ 90°)."""
        if not (self.ultimo and self.ultimo in self.pr.nod):
            return x, y
        modo = self.var_orto.get()
        if ev is not None and (ev.state & 0x0001):
            modo = "90°" if modo == "Libre" else "Libre"
        if modo == "Libre":
            return x, y
        u = self.pr.nod[self.ultimo]
        dx, dy = x - u["x"], y - u["y"]
        L = math.hypot(dx, dy)
        if L < 1e-9:
            return x, y
        paso = math.pi / 2 if modo == "90°" else math.pi / 4
        ang = round(math.atan2(dy, dx) / paso) * paso
        ux, uy = round(math.cos(ang), 12), round(math.sin(ang), 12)
        d = dx * ux + dy * uy                      # proyección sobre la dirección permitida
        return u["x"] + d * ux, u["y"] + d * uy

    # ------------------------------------------------------------ ratón --
    def _objetivo(self, x, y, ev=None):
        """Lo que pasaría al hacer clic en (x, y) con la herramienta actual: ("nodo", nodo, punto),
        ("mueble", mueble, punto de conexión), ("tramo", tramo, punto de la tee) o ("libre", None, punto)."""
        if self.herr == "tubo":
            fijo = self._destino_fijo(x, y)
            if fijo is None:
                x, y = self._orto(x, y, ev)
        n = self.buscar_nodo(x, y, self.sis)
        if n and n["id"] != self.ultimo:
            if n.get("mueble") and n["mueble"] in self.pr.mue:
                return "mueble", self.pr.mue[n["mueble"]], (n["x"], n["y"])
            return "nodo", n, (n["x"], n["y"])
        m = self.buscar_mueble(x, y, [self.sis])
        if m:
            return "mueble", m, self.pr.pos_conexion(m, self.sis)
        t, sp = self.buscar_tramo(x, y, self.sis)
        if t and self.ultimo not in (t["a"], t["b"]):
            a, b = self.pr.nod[t["a"]], self.pr.nod[t["b"]]
            return "tramo", t, (a["x"] + (b["x"] - a["x"]) * sp, a["y"] + (b["y"] - a["y"]) * sp)
        return "libre", None, (x, y)

    def _marcar_objetivo(self, obj):
        """Marcador tipo OSNAP: cuadro verde = nodo, círculo = mueble, X = tee sobre tubería."""
        cv = self.cv
        cv.delete("snap")
        tipo, o, (wx, wy) = obj
        if tipo == "libre":
            cv.configure(cursor="crosshair")
            return
        cv.configure(cursor="target")
        X, Y = self.a_pantalla(wx, wy)
        col = "#18A558"
        if tipo == "nodo":
            cv.create_rectangle(X - 7, Y - 7, X + 7, Y + 7, outline=col, width=2.5, tags=("snap",))
            txt = f"Unir a {o['id']}" + (f" ({o['columna']})" if o.get("columna") else "")
        elif tipo == "mueble":
            cv.create_oval(X - 8, Y - 8, X + 8, Y + 8, outline=col, width=2.5, tags=("snap",))
            txt = f"Conectar a {K.MUEBLES[o['tipo']]['abr']} ({K.SISTEMAS[self.sis]['corto']})"
        else:
            cv.create_line(X - 7, Y - 7, X + 7, Y + 7, fill=col, width=2.5, tags=("snap",))
            cv.create_line(X - 7, Y + 7, X + 7, Y - 7, fill=col, width=2.5, tags=("snap",))
            txt = f"Tee sobre {o['id']}"
        idt = cv.create_text(X + 12, Y - 12, text=txt, anchor="sw", fill="white",
                             font=(self.fam_cuerpo, 8, "bold"), tags=("snap",))
        bb = cv.bbox(idt)
        caja = cv.create_rectangle(bb[0] - 4, bb[1] - 2, bb[2] + 4, bb[3] + 2, fill=col, outline="", tags=("snap",))
        cv.tag_lower(caja, idt)

    def _punto_plano(self, x, y):
        """Punto del plano bajo el cursor: si hay un vértice del DXF de fondo cerca, ese vértice."""
        v = F.vertice_cercano(self.nivel().get("fondo"), x, y, self._tol(12), self._idx_vert)
        return v or (x, y)

    def _punto_ajuste(self, x, y):
        pb = self.pr.d.get("punto_base")
        niv = self.nivel()
        if not pb:
            self.pr.d["punto_base"] = [x, y]
            self.redibujar()
            messagebox.showinfo(APP_NOMBRE, "Punto base fijado. Ahora vaya a otro nivel y, con «Punto de ajuste», "
                                            "haga clic en el mismo punto de su plano para empalmarlo.")
            return
        dx, dy = pb[0] - x, pb[1] - y
        if math.hypot(dx, dy) < 1e-6:
            messagebox.showinfo(APP_NOMBRE, "Este nivel ya coincide con el punto base.")
            return
        hay = any(n["nivel"] == niv["id"] for n in self.pr.d["nodos"]) or \
            any(m["nivel"] == niv["id"] for m in self.pr.d["muebles"])
        mover_red = False
        if hay:
            r = messagebox.askyesnocancel(
                APP_NOMBRE, f"Se moverá el plano de «{niv['nombre']}» {dx:+.3f} m en X y {dy:+.3f} m en Y para que "
                            "coincida con el punto base.\n\n¿Mover también las tuberías y muebles dibujados en este "
                            "nivel? (Sí, si los dibujó sobre este plano.)")
            if r is None:
                return
            mover_red = r
        self._registrar()
        f = niv.get("fondo")
        if f:
            f["ox"] += dx
            f["oy"] += dy
        if mover_red:
            for n in self.pr.d["nodos"]:
                if n["nivel"] == niv["id"]:
                    n["x"] += dx
                    n["y"] += dy
            for m in self.pr.d["muebles"]:
                if m["nivel"] == niv["id"]:
                    m["x"] += dx
                    m["y"] += dy
        self.cache_fondo = {}
        chuecas = []
        for t in self.pr.d["tramos"]:
            a, b = self.pr.nod[t["a"]], self.pr.nod[t["b"]]
            if a["nivel"] != b["nivel"] and math.hypot(a["x"] - b["x"], a["y"] - b["y"]) > 0.01:
                chuecas.append(a.get("columna") or b.get("columna") or t["id"])
        self.recalcular()
        txt = f"Plano de «{niv['nombre']}» empalmado con el punto base."
        if chuecas:
            txt += ("\n\nEstas subidas o bajadas ya no quedan una sobre otra entre niveles: " + ", ".join(chuecas)
                    + ". Muévalas (con Seleccionar, arrastrando el nodo) para que coincidan.")
        messagebox.showinfo(APP_NOMBRE, txt)

    def quitar_punto_base(self):
        self.pr.d.pop("punto_base", None)
        self.redibujar()

    def _mover(self, ev):
        x, y = self.a_mundo(ev.x, ev.y)
        self.lbl_coord.configure(text=f"x = {x:.2f} m   y = {y:.2f} m   ·   zoom {self.z:.0f} px/m")
        if self.herr == "ajuste":
            self.cv.delete("snap")
            v = F.vertice_cercano(self.nivel().get("fondo"), x, y, self._tol(12), self._idx_vert)
            if v:
                X, Y = self.a_pantalla(*v)
                self.cv.create_rectangle(X - 6, Y - 6, X + 6, Y + 6, outline="#18A558", width=2.5, tags=("snap",))
                self.cv.configure(cursor="target")
            else:
                self.cv.configure(cursor="crosshair")
            return
        if self.herr in ("tubo", "acc", "registro", "fuente", "vert", "regulador") and self.pestana != "edif":
            obj = self._objetivo(x, y, ev)
            if self.herr in ("acc", "registro") and obj[0] == "mueble":
                obj = ("libre", None, obj[2])
            self._marcar_objetivo(obj)
        else:
            self.cv.delete("snap")
            self.cv.configure(cursor="crosshair")
        if self.herr == "tubo" and self.ultimo and self.ultimo in self.pr.nod:
            u = self.pr.nod[self.ultimo]
            x, y = obj[2]
            p = self.a_pantalla(u["x"], u["y"])
            q = self.a_pantalla(x, y)
            self.cv.coords("previa", p[0], p[1], q[0], q[1])
        elif self.herr == "calibrar" and len(self.calib) == 1:
            p = self.a_pantalla(*self.calib[0])
            self.cv.coords("previa", p[0], p[1], ev.x, ev.y)

    def _clic(self, ev):
        x, y = self.a_mundo(ev.x, ev.y)
        h = self.herr
        self.arrastre = None
        if h == "sel" or self.pestana == "edif" and h not in ("calibrar", "mover", "ajuste"):
            obj = self._objeto_en(x, y)
            self.sel = obj
            if obj and obj[0] in ("nodo", "mueble"):
                self.arrastre = {"tipo": obj[0], "id": obj[1], "x": x, "y": y, "movido": False}
            elif not obj:
                self.arrastre = {"tipo": "pan", "sx": ev.x, "sy": ev.y}
            self.construir_propiedades()
            self.redibujar()
        elif h == "mover":
            self.arrastre = {"tipo": "fondo", "x": x, "y": y}
        elif h == "ajuste":
            self._punto_ajuste(*self._punto_plano(x, y))
        elif h == "calibrar":
            if not self.nivel().get("fondo"):
                messagebox.showinfo(APP_NOMBRE, "Primero cargue un plano de fondo en este nivel.")
                return
            self.calib.append((x, y))
            if len(self.calib) == 2:
                d = math.hypot(self.calib[1][0] - self.calib[0][0], self.calib[1][1] - self.calib[0][1])
                r = ctk.CTkInputDialog(text=f"Distancia medida: {d:.3f} m.\nDistancia real entre los dos puntos (m):",
                                       title="Calibrar escala")
                real = num(r.get_input())
                if real and real > 0:
                    F.calibrar(self.nivel()["fondo"], self.calib[0], self.calib[1], real)
                    self.cache_fondo = {}
                    self.construir_panel()
                self.calib = []
            self.redibujar()
        elif h == "tubo":
            if not self._destino_fijo(x, y):        # un nodo o mueble bajo el cursor manda sobre el Orto
                x, y = self._orto(x, y, ev)
            if not self.ultimo:
                self._registrar()
            n = self.nodo_en(x, y)
            if self.ultimo and self.ultimo in self.pr.nod and self.ultimo != n["id"] and n.get("mueble"):
                self._alinear_con_mueble(self.pr.nod[self.ultimo], n, ev)
            if self.ultimo and self.ultimo in self.pr.nod and self.ultimo != n["id"]:
                if self.modo_ret and self.sis == "ac":
                    self.pr.agregar_tramo(self.sis, self.ultimo, n["id"], retorno=True)
                else:
                    self.pr.agregar_tramo(self.sis, self.ultimo, n["id"])
                for q in (self.pr.nod[self.ultimo], n):
                    mq = self.pr.mue.get(q.get("mueble")) if q.get("mueble") else None
                    if mq and q["sis"] in ("af", "ac") and not mq.get("salidas_fijas"):
                        antes = int(mq.get("salidas", 0))
                        self.pr.auto_salidas(mq)
                        if int(mq.get("salidas", 0)) != antes:
                            self.pr.recolocar_conexiones(mq)
                self.recalcular()
            self.ultimo = n["id"]
            self.redibujar()
        elif h == "mueble":
            self._registrar()
            self.pr.agregar_mueble(self.nivel_id, x, y, self.tipo_mueble[self.pestana])
            self.recalcular()
        elif h == "fuente":
            self._registrar()
            n = self.nodo_en(x, y)
            clave = self.tipo_fuente.get(self.sis, K.FUENTES[self.sis][0][0])
            info = next(f for f in K.FUENTES[self.sis] if f[0] == clave)
            if n["tipo"] == "mueble":
                messagebox.showinfo(APP_NOMBRE, "La fuente no puede estar sobre un mueble. Colóquela en un nodo libre.")
                return
            for q in self.pr.d["nodos"]:          # una sola fuente por sistema
                if q["sis"] == self.sis and q["tipo"] == "fuente" and q is not n:
                    q["tipo"] = "paso"
            n.update({"tipo": "fuente", "fuente": clave, "p0": info[2], "h": info[3]})
            if self.sis == "gas":
                n["zona"] = "baja"
                n["p0"] = C.gas_props(self.pr.P)["Pbaja"]
            self.sel = ("nodo", n["id"])
            self.construir_propiedades()
            self.recalcular()
        elif h == "regulador":
            self._registrar()
            n = self.nodo_en(x, y)
            if n["tipo"] in ("paso", "regulador"):
                if n["tipo"] == "paso":
                    n.update({"tipo": "regulador", "zona": "baja", "p0": C.gas_props(self.pr.P)["Pbaja"]})
                self.sel = ("nodo", n["id"])
                self.construir_propiedades()
            else:
                que = {"accesorio": "una válvula o accesorio", "fuente": "el tanque o medidor",
                       "mueble": "un aparato"}.get(n["tipo"], "ese punto")
                messagebox.showinfo(APP_NOMBRE, f"Ahí está {que}. Coloque el regulador en otro punto de la tubería "
                                                f"(entre el tanque y los aparatos), no encima de {que}.")
            self.recalcular()
        elif h == "vert":
            if not self.destino_id or self.destino_id not in self.pr.niv:
                messagebox.showinfo(APP_NOMBRE, "Agregue otro nivel en «Conf. Edificio» para trazar verticales.")
                return
            self._registrar()
            n1 = self.nodo_en(x, y)
            n2 = None
            for q in self.pr.d["nodos"]:
                if q["sis"] == self.sis and q["nivel"] == self.destino_id and math.hypot(q["x"] - n1["x"],
                                                                                        q["y"] - n1["y"]) < 0.01:
                    n2 = q
            if n2 is None:
                n2 = self.pr.agregar_nodo(self.sis, self.destino_id, n1["x"], n1["y"])
            nombre = n1.get("columna") or n2.get("columna") or self.pr.nombre_columna_nuevo(self.sis)
            n1["columna"] = n2["columna"] = nombre
            self.pr.agregar_tramo(self.sis, n1["id"], n2["id"])
            self.recalcular()
        elif h in ("acc", "registro"):
            self._registrar()
            n = self.nodo_en(x, y, crear=False)
            que = "el registro" if h == "registro" else "el accesorio"
            if n is None or not self.pr.tramos_de(n["id"]):
                messagebox.showinfo(APP_NOMBRE, f"Coloque {que} sobre una tubería del sistema activo.")
                return
            if n["tipo"] in ("paso", "accesorio"):
                n.update({"tipo": "accesorio", "acc": "registro" if h == "registro" else self.tipo_acc})
                n.pop("K", None)
                self.sel = ("nodo", n["id"])
                self.construir_propiedades()
            else:
                messagebox.showinfo(APP_NOMBRE, "Coloque el accesorio sobre una tubería o un nodo de paso.")
            self.recalcular()
        elif h == "borrar":
            obj = self._objeto_en(x, y)
            if obj:
                self.sel = obj
                self._borrar_sel()

    def _objeto_en(self, x, y):
        sis_tab = self.sistemas_pestana() or None
        n = self.buscar_nodo(x, y, None, px=9)
        if n and n["tipo"] in ("fuente", "regulador", "paso", "accesorio") and (not sis_tab or n["sis"] in sis_tab):
            if n["tipo"] != "paso" or n["sis"] == self.sis or not sis_tab:
                return ("nodo", n["id"])
        m = self.buscar_mueble(x, y, sis_tab)
        if m:
            return ("mueble", m["id"])
        prefer = self.sis if sis_tab else None
        t, _ = self.buscar_tramo(x, y, prefer)
        if not t and sis_tab:
            for s in sis_tab:
                t, _ = self.buscar_tramo(x, y, s)
                if t:
                    break
        if t:
            return ("tramo", t["id"])
        return None

    def _arrastrar(self, ev):
        a = self.arrastre
        if not a:
            return
        x, y = self.a_mundo(ev.x, ev.y)
        if a["tipo"] == "pan":
            dx, dy = ev.x - a["sx"], ev.y - a["sy"]
            a["sx"], a["sy"] = ev.x, ev.y
            self.panx += dx
            self.pany += dy
            self.cv.move("all", dx, dy)
            return
        if a["tipo"] == "fondo":
            f = self.nivel().get("fondo")
            if f:
                f["ox"] += x - a["x"]
                f["oy"] += y - a["y"]
                a["x"], a["y"] = x, y
                self.redibujar()
            return
        if not a["movido"]:
            self._registrar()
            a["movido"] = True
        dx, dy = x - a["x"], y - a["y"]
        a["x"], a["y"] = x, y
        if a["tipo"] == "mueble":
            m = self.pr.mue[a["id"]]
            m["x"] += dx
            m["y"] += dy
            for n in self.pr.d["nodos"]:
                if n.get("mueble") == m["id"]:
                    n["x"], n["y"] = self.pr.pos_conexion(m, n["sis"])
        else:
            n = self.pr.nod[a["id"]]
            if n.get("mueble"):
                return
            n["x"] += dx
            n["y"] += dy
            # los nodos verticales alineados se mueven juntos
            for t in self.pr.tramos_de(n["id"]):
                o = self.pr.nod[t["b"] if t["a"] == n["id"] else t["a"]]
                if o["nivel"] != n["nivel"]:
                    o["x"], o["y"] = n["x"], n["y"]
        self.redibujar()

    def _soltar(self, ev):
        a = self.arrastre
        self.arrastre = None
        if a and a["tipo"] == "pan":
            self.redibujar()
        elif a and a.get("movido"):
            self.recalcular()

    def terminar_trazo(self):
        if self.ultimo:
            self.ultimo = None
            self.pr.limpiar_huerfanos()
            self.cv.coords("previa", 0, 0, 0, 0)

    # ===================================================== deshacer / rehacer ==
    def _registrar(self):
        self._hist = self._hist[:self._hist_pos + 1]
        self._hist.append(self.pr.estado())
        if len(self._hist) > 60:
            self._hist.pop(0)
        self._hist_pos = len(self._hist) - 1

    def deshacer(self):
        if self._hist_pos < 0:
            return
        actual = self.pr.estado()
        st = self._hist[self._hist_pos]
        if self._hist_pos == len(self._hist) - 1:
            self._hist.append(actual)
        self._hist_pos -= 1
        self.pr.restaurar(st)
        self.cache_fondo = {}
        self.sel = None
        self.ultimo = None
        self.construir_propiedades()
        self.recalcular(inmediato=True)

    def rehacer(self):
        if self._hist_pos + 2 >= len(self._hist):
            return
        self._hist_pos += 1
        self.pr.restaurar(self._hist[self._hist_pos + 1])
        self.cache_fondo = {}
        self.sel = None
        self.construir_propiedades()
        self.recalcular(inmediato=True)

    # =========================================================== archivos ==
    def nuevo(self):
        if not messagebox.askyesno(APP_NOMBRE, "¿Iniciar un proyecto nuevo? Se perderán los cambios no guardados."):
            return
        self._cargar_proyecto(Proyecto(proyecto_nuevo()), None)

    def _cargar_proyecto(self, pr, ruta):
        self.pr = pr
        self.ruta = ruta
        self.var_nombre.set(pr.d.get("nombre", "Proyecto"))
        self.nivel_id = pr.d["niveles"][0]["id"]
        self.cache_fondo = {}
        self.sel = None
        self.ultimo = None
        self._hist, self._hist_pos = [], -1
        self._actualizar_niveles()
        self.construir_panel()
        self._recalcular()
        self.after(50, self.ajustar_vista)

    def guardar(self):
        ruta = filedialog.asksaveasfilename(title="Guardar proyecto", defaultextension=EXT,
                                            initialfile=os.path.basename(self.ruta) if self.ruta else
                                            f"{self.pr.d['nombre']}{EXT}",
                                            filetypes=[("Proyecto de instalaciones", f"*{EXT}")])
        if not ruta:
            return
        try:
            self.pr.guardar(ruta)
            self.ruta = ruta
        except Exception as ex:
            messagebox.showerror(APP_NOMBRE, f"No se pudo guardar:\n{ex}")

    def abrir(self):
        ruta = filedialog.askopenfilename(title="Abrir proyecto", filetypes=[("Proyecto de instalaciones", f"*{EXT}"),
                                                                             ("Todos", "*.*")])
        if not ruta:
            return
        try:
            self._cargar_proyecto(Proyecto.abrir(ruta), ruta)
        except Exception as ex:
            messagebox.showerror(APP_NOMBRE, f"No se pudo abrir:\n{ex}")

    def memoria(self):
        ruta = filedialog.asksaveasfilename(title="Memoria de cálculo", defaultextension=".docx",
                                            initialfile=f"Memoria {self.pr.d['nombre']}.docx",
                                            filetypes=[("Word", "*.docx")])
        if not ruta:
            return
        try:
            import memoria_word
            self.res = C.calcular_todo(self.pr)
            memoria_word.generar(self.pr, self.res, ruta)
        except Exception as ex:
            messagebox.showerror(APP_NOMBRE, f"No se pudo generar la memoria:\n{ex}")
            return
        try:
            if os.name == "nt":
                os.startfile(ruta)
        except Exception:
            pass


# ======================================================================
class _DialogoParametros(ctk.CTkToplevel):
    def __init__(self, app):
        super().__init__(app)
        self.app = app
        self.title("Parámetros de cálculo")
        self.geometry("700x720")
        self.configure(fg_color=BG)
        self.transient(app)
        ctk.CTkLabel(self, text="Criterios y valores usados en el cálculo", font=app.f_h2,
                     text_color=INK).pack(anchor="w", padx=18, pady=(16, 2))
        ctk.CTkLabel(self, text="Verifíquelos contra la NTC vigente, la NOM aplicable y la ficha del fabricante. "
                                "Se guardan junto con el proyecto.", font=app.f_txt, text_color=MUTED,
                     wraplength=580, justify="left").pack(anchor="w", padx=18, pady=(0, 8))
        marco = ctk.CTkScrollableFrame(self, fg_color=PANEL, corner_radius=10)
        marco.pack(fill="both", expand=True, padx=16, pady=4)
        marco.grid_columnconfigure(0, weight=1)
        self.vars, self.vars_Fb, self.vars_Fa = {}, {}, {}
        fila = 0
        P = app.pr.P
        inifed = ("vmax_flux", "n_agua", "p_reductora", "l_retorno", "vent_extra", "area_construida")
        grupos = [("Agua", [k for k in K.PARAMETROS if (k.split("_")[0] in ("vmax", "ploc", "di", "nu", "dp")
                                                         or k == "pmin_proy") and k not in inifed]),
                  ("Normativa (INIFED, NTC CDMX) y avisos", list(inifed)),
                  ("Almacenamiento y bombeo", [k for k in K.PARAMETROS if k.startswith(("alm_", "bomba_"))]),
                  ("Calentador", ["cal_servicios", "cal_dT_paso", "cal_dT_dep", "cal_eficiencia"]),
                  ("Retorno de agua caliente", [k for k in K.PARAMETROS if k.startswith("ret_")]),
                  ("Alturas de tubería", [k for k in K.PARAMETROS if k.startswith("h_")]),
                  ("Sanitario y pluvial", [k for k in K.PARAMETROS if k.split("_")[0] in ("pend", "lluvia", "pluv", "reg", "car")]),
                  ("Gas", [k for k in K.PARAMETROS if k.startswith("gas_") or k == "pole_C"]),
                  ("Colores en el plano", [k for k in K.PARAMETROS if k.startswith("ver_")])]
        for titulo, claves in grupos:
            ctk.CTkLabel(marco, text=titulo, font=app.f_h3, text_color=STEEL_H, anchor="w").grid(
                row=fila, column=0, sticky="w", padx=10, pady=(10, 2))
            fila += 1
            for k in claves:
                ctk.CTkLabel(marco, text=K.ETIQUETAS_PARAM.get(k, k), font=app.f_txt, text_color=MUTED,
                             anchor="w").grid(row=fila, column=0, sticky="w", padx=10, pady=3)
                var = tk.StringVar(value=f"{P[k]:g}")
                ctk.CTkEntry(marco, textvariable=var, width=100, justify="right", font=app.f_txt, fg_color=PANEL_2,
                             border_color=LINE).grid(row=fila, column=1, padx=10, pady=3)
                self.vars[k] = var
                fila += 1
        ctk.CTkLabel(marco, text="Factor Fb del Dr. Pole   %Hb = Q² · Fb · L", font=app.f_h3,
                     text_color=STEEL_H, anchor="w").grid(row=fila, column=0, columnspan=3, sticky="w", padx=10,
                                                          pady=(14, 2))
        fila += 1
        ctk.CTkLabel(marco, text="Valores de la NOM-004-SEDG-2004 tabla 3 (multicapa: manual Coflex PRO Gas). Escriba "
                                 "un valor para reemplazarlo; vacío = valor de tabla.", font=app.f_txt,
                     text_color=MUTED, anchor="w", wraplength=560, justify="left").grid(
            row=fila, column=0, columnspan=3, sticky="w", padx=10)
        fila += 1
        for j, h in enumerate(("Sin medidor", "Con medidor")):
            ctk.CTkLabel(marco, text=h, font=app.f_txt_b, text_color=MUTED).grid(row=fila, column=1 + j, padx=6)
        fila += 1
        gp = C.gas_props(P)
        for mat in K.materiales_de("gas"):
            ctk.CTkLabel(marco, text=K.MATERIALES[mat]["nombre"], font=app.f_txt_b, text_color=INK, anchor="w").grid(
                row=fila, column=0, sticky="w", padx=10, pady=(6, 2))
            fila += 1
            for etq, di, _ in K.diametros(mat):
                ctk.CTkLabel(marco, text=f"   {etq}", font=app.f_txt, text_color=MUTED, anchor="w").grid(
                    row=fila, column=0, sticky="w", padx=10, pady=2)
                usr = app.pr.d.get("fb", {}).get(mat, {}).get(etq, [None, None])
                for k in (0, 1):
                    base, origen = C.factor_Fb(app.pr, mat, etq, di, gp["S"], bool(k)) if not usr[k] else \
                        (None, "")
                    var = tk.StringVar(value=f"{usr[k]:g}" if usr[k] else "")
                    e = ctk.CTkEntry(marco, textvariable=var, width=110, justify="right", font=app.f_txt,
                                     fg_color=PANEL_2, border_color=LINE,
                                     placeholder_text=f"{base:.5g}" + ("*" if origen == "calculado" else "")
                                     if base else "")
                    e.grid(row=fila, column=1 + k, padx=6, pady=2)
                    self.vars_Fb[(mat, etq, k)] = var
                fila += 1
        ctk.CTkLabel(marco, text="* calculado (sin valor en la tabla).", font=app.f_txt, text_color=MUTED,
                     anchor="w").grid(row=fila, column=0, columnspan=3, sticky="w", padx=10)
        fila += 1
        ctk.CTkLabel(marco, text="Factor Fa, alta presión regulada   Pi² − Pf² = Q² · Fa · L", font=app.f_h3,
                     text_color=STEEL_H, anchor="w").grid(row=fila, column=0, columnspan=3, sticky="w", padx=10,
                                                          pady=(14, 2))
        fila += 1
        for mat in K.materiales_de("gas"):
            ctk.CTkLabel(marco, text=K.MATERIALES[mat]["nombre"], font=app.f_txt_b, text_color=INK, anchor="w").grid(
                row=fila, column=0, sticky="w", padx=10, pady=(6, 2))
            fila += 1
            for etq, di, _ in K.diametros(mat):
                ctk.CTkLabel(marco, text=f"   {etq}", font=app.f_txt, text_color=MUTED, anchor="w").grid(
                    row=fila, column=0, sticky="w", padx=10, pady=2)
                usr = app.pr.d.get("fa", {}).get(mat, {}).get(etq)
                base = K.FA_NOM.get(mat, {}).get(etq)
                var = tk.StringVar(value=f"{usr:g}" if usr else "")
                ctk.CTkEntry(marco, textvariable=var, width=110, justify="right", font=app.f_txt, fg_color=PANEL_2,
                             border_color=LINE, placeholder_text=f"{base:g}" if base else "Renouard").grid(
                    row=fila, column=1, padx=6, pady=2)
                self.vars_Fa[(mat, etq)] = var
                fila += 1
        pie = ctk.CTkFrame(self, fg_color="transparent")
        pie.pack(fill="x", padx=16, pady=12)
        ctk.CTkButton(pie, text="Aplicar", fg_color=STEEL, hover_color=STEEL_H, width=110,
                      command=self.aplicar).pack(side="right")
        ctk.CTkButton(pie, text="Cancelar", fg_color=PANEL_2, text_color=INK, hover_color=LINE, width=100,
                      border_width=1, border_color=LINE, command=self.destroy).pack(side="right", padx=8)
        ctk.CTkButton(pie, text="Valores por omisión", fg_color=PANEL_2, text_color=INK, hover_color=LINE, width=140,
                      border_width=1, border_color=LINE, command=self.omision).pack(side="left")
        self.after(150, self.grab_set)

    def omision(self):
        for k, v in self.vars.items():
            v.set(f"{K.PARAMETROS[k]:g}")

    def aplicar(self):
        try:
            nuevos = {k: float(v.get().replace(",", ".")) for k, v in self.vars.items()}
        except ValueError:
            messagebox.showerror(APP_NOMBRE, "Todos los parámetros deben ser numéricos.", parent=self)
            return
        self.app.pr.P.update(nuevos)
        fb, fa = {}, {}
        for (mat, etq, k), v in self.vars_Fb.items():
            x = num(v.get())
            if x is not None:
                fb.setdefault(mat, {}).setdefault(etq, [None, None])[k] = x
        for (mat, etq), v in self.vars_Fa.items():
            x = num(v.get())
            if x is not None:
                fa.setdefault(mat, {})[etq] = x
        self.app.pr.d["fb"], self.app.pr.d["fa"] = fb, fa
        self.destroy()
        self.app.construir_panel()
        self.app.recalcular(inmediato=True)


CONFIG = os.path.join(os.path.expanduser("~"), ".instalaciones_ntc.json")


def leer_config():
    try:
        with open(CONFIG, encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {}


def guardar_config(cfg):
    try:
        with open(CONFIG, "w", encoding="utf-8") as f:
            json.dump(cfg, f, ensure_ascii=False, indent=1)
    except Exception:
        pass


class _DialogoImportarDXF(ctk.CTkToplevel):
    """Importa del DXF, en el nivel actual: tuberías por capa y sistema, y bloques como muebles, fuentes,
    accesorios y subidas o bajadas."""

    SIS_CAPA = [(None, "No importar"), ("af", "Agua fría"), ("ac", "Agua caliente"), ("ret", "Retorno agua caliente"),
                ("san", "Sanitario"), ("pluv", "Pluvial"), ("gas", "Gas"), ("pci", "Contra incendio")]

    def __init__(self, app):
        ruta = filedialog.askopenfilename(title="DXF con tuberías y bloques", filetypes=[("DXF", "*.dxf")])
        if not ruta:
            return
        try:
            self.doc, self.prims = D.abrir(ruta)
            self.ins = [i for i in D.insertos(self.doc) if i[0] and not i[0].startswith("*")]
        except Exception as ex:
            messagebox.showerror(APP_NOMBRE, f"No se pudo leer el DXF:\n{ex}")
            return
        super().__init__(app)
        self.app = app
        self.title("Importar desde DXF")
        self.geometry("920x760")
        self.configure(fg_color=BG)
        self.transient(app)
        self.cfg = leer_config()
        ctk.CTkLabel(self, text=f"{os.path.basename(ruta)}  →  {app.nivel()['nombre']}", font=app.f_h2,
                     text_color=INK).pack(anchor="w", padx=18, pady=(14, 2))
        ctk.CTkLabel(self, text="Cada capa de tubería va a un sistema (se reconoce por su nombre: AF, AC, RET, SAN, PLUV, "
                                "GAS, PCI). Los bloques se vuelven muebles, fuentes, accesorios o subidas/bajadas según su "
                                "nombre; cambie lo que haga falta, se recuerda para la próxima vez.", font=app.f_txt,
                     text_color=MUTED, wraplength=880, justify="left").pack(anchor="w", padx=18)
        cuerpo = ctk.CTkFrame(self, fg_color="transparent")
        cuerpo.pack(fill="both", expand=True, padx=12, pady=6)
        cuerpo.grid_columnconfigure((0, 1), weight=1)
        cuerpo.grid_rowconfigure(1, weight=1)
        ctk.CTkLabel(cuerpo, text="Capas con líneas", font=app.f_h3, text_color=STEEL_H).grid(row=0, column=0,
                                                                                            sticky="w", padx=6)
        ctk.CTkLabel(cuerpo, text="Bloques insertados", font=app.f_h3, text_color=STEEL_H).grid(row=0, column=1,
                                                                                              sticky="w", padx=6)
        mc = ctk.CTkScrollableFrame(cuerpo, fg_color=PANEL, corner_radius=10)
        mc.grid(row=1, column=0, sticky="nsew", padx=4)
        mb = ctk.CTkScrollableFrame(cuerpo, fg_color=PANEL, corner_radius=10)
        mb.grid(row=1, column=1, sticky="nsew", padx=4)
        etq_sis = [e for _, e in self.SIS_CAPA]
        self.vcapas = {}
        capas = sorted(self.prims, key=lambda c: (K.adivinar_capa(c) is None, c))
        for i, capa in enumerate(capas):
            bl = self.prims[capa].get("b", [])
            nseg = sum(len(p) // 2 - 1 for k, p in enumerate(self.prims[capa]["p"]) if not (k < len(bl) and bl[k]))
            if nseg == 0:
                continue
            g = self.cfg.get("capas", {}).get(capa, K.adivinar_capa(capa))
            ctk.CTkLabel(mc, text=f"{capa[:22]} ({nseg})", font=app.f_txt, text_color=INK, anchor="w").grid(
                row=i, column=0, sticky="w", padx=6, pady=2)
            var = tk.StringVar(value=next((e for k, e in self.SIS_CAPA if k == g), "No importar"))
            ctk.CTkOptionMenu(mc, variable=var, values=etq_sis, width=160, font=app.f_txt, fg_color=PANEL_2,
                              button_color=LINE, text_color=INK, dynamic_resizing=False).grid(row=i, column=1, padx=4,
                                                                                            pady=2)
            self.vcapas[capa] = var
        cuenta = {}
        for nombre, *_ in self.ins:
            cuenta[nombre] = cuenta.get(nombre, 0) + 1
        self.destinos = K.destinos_bloque()
        etq_dest = [K.nombre_destino(d) for d in self.destinos]
        self.vbloques = {}
        bloques = sorted(cuenta, key=lambda b: (K.adivinar_bloque(b) is None and b not in self.cfg.get("bloques", {}),
                                                b))
        for i, nombre in enumerate(bloques):
            g = self.cfg.get("bloques", {}).get(nombre, K.adivinar_bloque(nombre))
            if g == "f:san:descarga" and K.adivinar_bloque(nombre) == "a:registro":
                g = "a:registro"                 # antes de la v2.0 el registro se tomaba como descarga
            if g not in self.destinos:
                g = None
            ctk.CTkLabel(mb, text=f"{nombre[:22]} ({cuenta[nombre]})", font=app.f_txt, text_color=INK,
                         anchor="w").grid(row=i, column=0, sticky="w", padx=6, pady=2)
            var = tk.StringVar(value=K.nombre_destino(g))
            ctk.CTkOptionMenu(mb, variable=var, values=etq_dest, width=270, font=app.f_txt, fg_color=PANEL_2,
                              button_color=LINE, text_color=INK, dynamic_resizing=False).grid(row=i, column=1, padx=4,
                                                                                            pady=2)
            self.vbloques[nombre] = var
        if not bloques:
            ctk.CTkLabel(mb, text="El DXF no tiene bloques.", font=app.f_txt, text_color=MUTED).grid(padx=8, pady=8)

        opc = ctk.CTkFrame(self, fg_color=PANEL, corner_radius=10)
        opc.pack(fill="x", padx=16, pady=4)
        opc.grid_columnconfigure((1, 3), weight=1)
        u = D.unidades_sugeridas(self.doc, self.prims)
        self.unidades = dict(D.UNIDADES_DXF)
        self.v_u = tk.StringVar(value=next((k for k, v in self.unidades.items() if abs(v - u) < 1e-9), "metros"))
        self._fila(opc, 0, 0, "Unidades del dibujo", ctk.CTkOptionMenu(opc, variable=self.v_u, width=130,
                                                                        values=list(self.unidades), fg_color=PANEL_2,
                                                                        button_color=LINE, text_color=INK))
        self.v_tol = tk.StringVar(value="0.02")
        self._fila(opc, 0, 2, "Tolerancia de unión (m)", ctk.CTkEntry(opc, textvariable=self.v_tol, width=80,
                                                                       justify="right", fg_color=PANEL_2))
        self.v_radio = tk.StringVar(value="0.50")
        self._fila(opc, 1, 0, "Radio de conexión a bloques (m)", ctk.CTkEntry(opc, textvariable=self.v_radio,
                                                                               width=80, justify="right",
                                                                               fg_color=PANEL_2))
        f = app.nivel().get("fondo")
        self.v_mismo = tk.BooleanVar(value=bool(f and f["tipo"] == "dxf"))
        cb = ctk.CTkCheckBox(opc, text="Misma ubicación y escala que el fondo DXF", variable=self.v_mismo,
                             font=app.f_txt, text_color=INK, fg_color=STEEL)
        cb.grid(row=1, column=2, columnspan=2, sticky="w", padx=12, pady=4)
        if not (f and f["tipo"] == "dxf"):
            cb.configure(state="disabled")
        self.v_col = tk.BooleanVar(value=True)
        ctk.CTkCheckBox(opc, text="Unir subidas y bajadas con los otros niveles (por nombre o por posición)",
                        variable=self.v_col, font=app.f_txt, text_color=INK, fg_color=STEEL).grid(
            row=2, column=0, columnspan=4, sticky="w", padx=12, pady=(2, 8))
        pie = ctk.CTkFrame(self, fg_color="transparent")
        pie.pack(fill="x", padx=16, pady=10)
        ctk.CTkButton(pie, text="Importar", fg_color=STEEL, hover_color=STEEL_H, width=110,
                      command=self.importar).pack(side="right")
        ctk.CTkButton(pie, text="Cancelar", fg_color=PANEL_2, text_color=INK, hover_color=LINE, width=100,
                      border_width=1, border_color=LINE, command=self.destroy).pack(side="right", padx=8)
        self.after(150, self.grab_set)

    def _fila(self, padre, fila, col, etq, w):
        ctk.CTkLabel(padre, text=etq, font=self.app.f_txt, text_color=MUTED).grid(row=fila, column=col, sticky="w",
                                                                                  padx=12, pady=4)
        w.grid(row=fila, column=col + 1, sticky="w", padx=6, pady=4)

    def importar(self):
        app, pr = self.app, self.app.pr
        sis_de = {e: k for k, e in self.SIS_CAPA}
        capas = {c: sis_de[v.get()] for c, v in self.vcapas.items() if sis_de[v.get()]}
        dest_de = {K.nombre_destino(d): d for d in self.destinos}
        bloques = {b: dest_de[v.get()] for b, v in self.vbloques.items()}
        if not capas and not any(bloques.values()):
            messagebox.showinfo(APP_NOMBRE, "Asigne al menos una capa o un bloque.", parent=self)
            return
        self.cfg.setdefault("capas", {}).update({c: sis_de[v.get()] for c, v in self.vcapas.items()})
        self.cfg.setdefault("bloques", {}).update(bloques)
        guardar_config(self.cfg)
        f = app.nivel().get("fondo")
        if self.v_mismo.get() and f and f["tipo"] == "dxf":
            a_mundo = F.a_mundo(f)
        else:
            u = self.unidades[self.v_u.get()]
            x0, y0, x1, y1 = D.extension(self.prims)
            a_mundo = lambda x, y: ((x - x0) * u, (y1 - y) * u)
        tol = num(self.v_tol.get(), 0.02) or 0.02
        radio = num(self.v_radio.get(), 0.5) or 0.5
        niv = app.nivel_id
        app._registrar()
        rep = {"tramos": 0, "muebles": 0, "fuentes": 0, "acc": 0, "col": 0, "sin": 0}

        # 1) muebles
        otros = []
        for nombre, capa, x, y, rot, atrib in self.ins:
            d = bloques.get(nombre)
            if not d:
                continue
            X, Y = a_mundo(x, y)
            if d.startswith("m:"):
                tipo = d[2:]
                if not any(m["nivel"] == niv and m["tipo"] == tipo and math.hypot(m["x"] - X, m["y"] - Y) < 0.1
                           for m in pr.d["muebles"]):
                    pr.agregar_mueble(niv, X, Y, tipo)
                    rep["muebles"] += 1
            else:
                otros.append((d, capa, X, Y, nombre, atrib))

        # 2) tuberías por sistema
        por_sis = {}
        for c, s in capas.items():
            por_sis.setdefault(s, []).append(c)
        for s, cs in por_sis.items():
            sis = "ac" if s == "ret" else s
            segs = D.segmentos(self.prims, cs, a_mundo)
            puntos, aristas = D.red_desde_segmentos(segs, tol)
            grado = [0] * len(puntos)
            for i, j in aristas:
                grado[i] += 1
                grado[j] += 1
            ids = []
            for k, (x, y) in enumerate(puntos):
                n = next((q for q in pr.d["nodos"] if q["sis"] == sis and q["nivel"] == niv and
                          math.hypot(q["x"] - x, q["y"] - y) < tol), None)
                if n is None and grado[k] == 1 and s != "ret":
                    cand = [(math.hypot(m["x"] - x, m["y"] - y), m) for m in pr.d["muebles"]
                            if m["nivel"] == niv and sis in K.MUEBLES[m["tipo"]]["sis"]]
                    cand = [c for c in cand if c[0] <= radio]
                    if cand:
                        n = pr.nodo_de_mueble(min(cand, key=lambda c: c[0])[1], sis)
                if n is None and grado[k] == 1 and s == "ret":      # el retorno arranca de la red de ida
                    cand = [(math.hypot(q["x"] - x, q["y"] - y), q) for q in pr.d["nodos"]
                            if q["sis"] == "ac" and q["nivel"] == niv]
                    cand = [c for c in cand if c[0] <= radio]
                    if cand:
                        n = min(cand, key=lambda c: c[0])[1]
                if n is None:
                    n = pr.agregar_nodo(sis, niv, x, y)
                ids.append(n["id"])
            for i, j in aristas:
                t = pr.agregar_tramo(sis, ids[i], ids[j], **({"retorno": True} if s == "ret" else {}))
                if t:
                    rep["tramos"] += 1

        def nodo_cercano(sis, X, Y, r):
            c = [(math.hypot(q["x"] - X, q["y"] - Y), q) for q in pr.d["nodos"]
                 if q["nivel"] == niv and (sis is None or q["sis"] == sis)]
            c = [x for x in c if x[0] <= r]
            return min(c, key=lambda x: x[0])[1] if c else None

        def tramo_cercano(sis, X, Y, r):
            from modelo import dist_punto_segmento
            mejor = None
            for t in pr.d["tramos"]:
                if sis and t["sis"] != sis or t.get("retorno"):
                    continue
                a, b = pr.nod[t["a"]], pr.nod[t["b"]]
                if a["nivel"] != niv or b["nivel"] != niv:
                    continue
                dd, u = dist_punto_segmento(X, Y, a["x"], a["y"], b["x"], b["y"])
                if dd <= r and (mejor is None or dd < mejor[0]):
                    mejor = (dd, t, u)
            return mejor

        textos = []
        for c in self.prims.values():
            for (tx, ty, th, trot, txt) in c.get("t", []):
                X, Y = a_mundo(tx, ty)
                textos.append((X, Y, txt.strip().upper()))

        # 3) fuentes, reguladores, accesorios y columnas
        for d, capa, X, Y, nombre, atrib in otros:
            s_capa = K.adivinar_capa(capa) or K.adivinar_capa(nombre)
            s_capa = "ac" if s_capa == "ret" else s_capa
            if d.startswith("f:"):
                _, sis, clave = d.split(":")
                sis = s_capa if s_capa in K.FUENTES and any(f[0] == clave for f in K.FUENTES[s_capa]) else sis
                info = next(f for f in K.FUENTES[sis] if f[0] == clave)
                n = nodo_cercano(sis, X, Y, radio)
                if n is None or n["tipo"] == "mueble":
                    n = pr.agregar_nodo(sis, niv, X, Y)
                    rep["sin"] += 1
                for q in pr.d["nodos"]:
                    if q["sis"] == sis and q["tipo"] == "fuente" and q is not n:
                        q["tipo"] = "paso"
                n.update({"tipo": "fuente", "fuente": clave, "p0": info[2], "h": info[3]})
                if sis == "gas":
                    n.update({"zona": "baja", "p0": C.gas_props(pr.P)["Pbaja"]})
                rep["fuentes"] += 1
            elif d == "r":
                n = nodo_cercano("gas", X, Y, radio)
                if n and n["tipo"] == "paso":
                    n.update({"tipo": "regulador", "zona": "baja", "p0": C.gas_props(pr.P)["Pbaja"]})
                    rep["acc"] += 1
            elif d.startswith("a:"):
                n = nodo_cercano(s_capa, X, Y, max(tol, 0.05))
                if n is None or n["tipo"] not in ("paso", "accesorio"):
                    tc = tramo_cercano(s_capa, X, Y, radio)
                    if tc is None:
                        rep["sin"] += 1
                        continue
                    _, t, u = tc
                    a, b = pr.nod[t["a"]], pr.nod[t["b"]]
                    n = pr.dividir_tramo(t["id"], a["x"] + (b["x"] - a["x"]) * u, a["y"] + (b["y"] - a["y"]) * u)
                n.update({"tipo": "accesorio", "acc": d[2:]})
                rep["acc"] += 1
            elif d == "c":
                cerca = [(math.hypot(tx - X, ty - Y), t) for tx, ty, t in textos if 0 < len(t) <= 12]
                cerca = [c for c in cerca if c[0] <= max(1.0, radio * 2)]
                nombre_col = min(cerca, key=lambda c: c[0])[1].replace(" ", "") if cerca else None
                if atrib:
                    nombre_col = atrib[0].upper().replace(" ", "")
                sis = s_capa
                if nombre_col and not sis:
                    sis = next((s for p, s in K.PREFIJOS_COLUMNA if nombre_col.startswith(p)), None)
                n = nodo_cercano(sis, X, Y, radio)
                if n is None:
                    if not sis:
                        rep["sin"] += 1
                        continue
                    n = pr.agregar_nodo(sis, niv, X, Y)
                if nombre_col:
                    n["columna"] = nombre_col
                else:
                    n["es_columna"] = True
                rep["col"] += 1
        unidas = 0
        if self.v_col.get():
            pr.nombrar_columnas_por_posicion()
            unidas = pr.conectar_columnas()
        for m in pr.d["muebles"]:
            if m["nivel"] == niv:
                pr.auto_salidas(m)
                pr.recolocar_conexiones(m)
        self.destroy()
        app.construir_panel()
        app.recalcular(inmediato=True)
        app.ajustar_vista()
        messagebox.showinfo(APP_NOMBRE, f"Importado en {app.nivel()['nombre']}: {rep['tramos']} tramos, "
                                        f"{rep['muebles']} muebles, {rep['fuentes']} fuentes, {rep['acc']} accesorios "
                                        f"y {rep['col']} subidas/bajadas ({unidas} tramos verticales nuevos)." +
                            (f"\n{rep['sin']} bloque(s) no quedaron conectados a una tubería; revíselos."
                             if rep["sin"] else ""))


class _DialogoUnidadesDXF(ctk.CTkToplevel):
    """Pregunta en qué unidades se dibujó el DXF (mm, cm, m, km…) mostrando cuánto mediría el dibujo."""

    def __init__(self, app, f, nuevo=False):
        super().__init__(app)
        self.app, self.f, self.nuevo = app, f, nuevo
        self.title("Unidades del DXF")
        self.geometry("520x420")
        self.configure(fg_color=BG)
        self.transient(app)
        x0, y0, x1, y1 = D.extension(f["prims"])
        ancho, alto = x1 - x0, y1 - y0
        ctk.CTkLabel(self, text="¿En qué unidades está dibujado el DXF?", font=app.f_h2, text_color=INK).pack(
            anchor="w", padx=18, pady=(16, 2))
        ctk.CTkLabel(self, text=f"{f['archivo']}: el dibujo mide {ancho:,.2f} × {alto:,.2f} unidades. Elija la "
                                "opción con la que el plano tiene un tamaño real razonable.",
                     font=app.f_txt, text_color=MUTED, wraplength=480, justify="left").pack(anchor="w", padx=18)
        actual = next((k for k, v in D.UNIDADES_DXF if abs(v - f["s"]) < 1e-12), None)
        self.var = tk.StringVar(value=actual or "")
        caja = ctk.CTkFrame(self, fg_color=PANEL, corner_radius=10)
        caja.pack(fill="x", padx=16, pady=10)
        caja.grid_columnconfigure(1, weight=1)
        for i, (nom, u) in enumerate(D.UNIDADES_DXF):
            ctk.CTkRadioButton(caja, text=nom.capitalize() + ("  (detectado)" if nom == actual else ""),
                               variable=self.var, value=nom, font=app.f_txt, text_color=INK, fg_color=STEEL,
                               radiobutton_width=18, radiobutton_height=18).grid(row=i, column=0, sticky="w",
                                                                                 padx=14, pady=4)
            ctk.CTkLabel(caja, text=f"{ancho * u:,.2f} × {alto * u:,.2f} m", font=app.f_txt,
                         text_color=MUTED).grid(row=i, column=1, sticky="e", padx=14)
        ctk.CTkLabel(self, text="Lo detectado viene del encabezado del archivo ($INSUNITS) o del tamaño del dibujo. "
                                "Después puede afinar con «Calibrar escala» sobre una cota conocida.",
                     font=app.f_txt, text_color=MUTED, wraplength=480, justify="left").pack(anchor="w", padx=18)
        pie = ctk.CTkFrame(self, fg_color="transparent")
        pie.pack(fill="x", padx=16, pady=(8, 14))
        ctk.CTkButton(pie, text="Aceptar", fg_color=STEEL, hover_color=STEEL_H, width=110,
                      command=self.aceptar).pack(side="right")
        ctk.CTkButton(pie, text="Cancelar", fg_color=PANEL_2, text_color=INK, hover_color=LINE, width=90,
                      command=self.cancelar).pack(side="right", padx=8)
        self.protocol("WM_DELETE_WINDOW", self.cancelar)
        self.after(100, self._modal)

    def _modal(self):
        try:
            self.grab_set()
        except Exception:
            pass

    def aceptar(self):
        u = dict(D.UNIDADES_DXF).get(self.var.get())
        if u:
            F.cambiar_unidades(self.f, u)
        self._cerrar()

    def cancelar(self):
        self._cerrar()

    def _cerrar(self):
        app = self.app
        self.destroy()
        app.cache_fondo = {}
        app.construir_panel()
        if self.nuevo:
            app.ajustar_vista()
        app.redibujar()


class _DialogoColumnas(ctk.CTkToplevel):
    """Lista de subidas y bajadas (columnas) y unión entre niveles."""

    def __init__(self, app):
        super().__init__(app)
        self.app = app
        self.title("Subidas y bajadas")
        self.geometry("620x520")
        self.configure(fg_color=BG)
        self.transient(app)
        ctk.CTkLabel(self, text="Subidas y bajadas (columnas)", font=app.f_h2, text_color=INK).pack(
            anchor="w", padx=18, pady=(16, 2))
        ctk.CTkLabel(self, text="Los nodos con el mismo nombre de columna (SAF-1, SAC-1, BAN-1…) en distintos niveles "
                                "se unen con tramos verticales. El nombre se pone en «Propiedades» de cada nodo, con la "
                                "herramienta «Subida / bajada» o desde el DXF.", font=app.f_txt, text_color=MUTED,
                     wraplength=580, justify="left").pack(anchor="w", padx=18)
        self.tabla = ttk.Treeview(self, columns=("col", "sis", "niv", "est"), show="headings", height=12,
                                  style="R.Treeview")
        for c, t, w in (("col", "Columna", 110), ("sis", "Sistema", 120), ("niv", "Niveles", 250),
                        ("est", "Estado", 90)):
            self.tabla.heading(c, text=t)
            self.tabla.column(c, width=w, anchor="w")
        self.tabla.pack(fill="both", expand=True, padx=16, pady=10)
        pie = ctk.CTkFrame(self, fg_color="transparent")
        pie.pack(fill="x", padx=16, pady=(0, 14))
        ctk.CTkButton(pie, text="Cerrar", fg_color=PANEL_2, text_color=INK, hover_color=LINE, width=90,
                      border_width=1, border_color=LINE, command=self.destroy).pack(side="right")
        ctk.CTkButton(pie, text="Unir por nombre", fg_color=STEEL, hover_color=STEEL_H, width=140,
                      command=self.unir).pack(side="right", padx=8)
        ctk.CTkButton(pie, text="Nombrar por posición", fg_color=PANEL_2, text_color=INK, hover_color=LINE,
                      border_width=1, border_color=LINE, width=160, command=self.por_posicion).pack(side="right")
        self.llenar()

    def llenar(self):
        pr = self.app.pr
        self.tabla.delete(*self.tabla.get_children())
        for (sis, nombre), nodos in sorted(pr.columnas().items(), key=lambda kv: (kv[0][0], kv[0][1])):
            unidos = all(any({t["a"], t["b"]} == {a["id"], b["id"]} for t in pr.d["tramos"])
                         for a, b in zip(nodos, nodos[1:]) if a["nivel"] != b["nivel"])
            niveles = " → ".join(pr.niv[n["nivel"]]["nombre"] for n in nodos if n["nivel"] in pr.niv)
            estado = "Unida" if unidos and len(nodos) > 1 else ("Un solo nivel" if len(nodos) < 2 else "Sin unir")
            self.tabla.insert("", "end", values=(nombre, K.SISTEMAS[sis]["nombre"], niveles, estado))

    def unir(self):
        self.app._registrar()
        k = self.app.pr.conectar_columnas()
        self.llenar()
        self.app.recalcular(inmediato=True)
        messagebox.showinfo(APP_NOMBRE, f"Se crearon {k} tramo(s) vertical(es).", parent=self)

    def por_posicion(self):
        self.app._registrar()
        k = self.app.pr.nombrar_columnas_por_posicion()
        self.llenar()
        messagebox.showinfo(APP_NOMBRE, f"Se nombraron {k} marca(s) de subida o bajada por su posición. Revise y use "
                                        "«Unir por nombre».", parent=self)


class _Tooltip:
    def __init__(self, widget, texto):
        self.w, self.texto, self.tip = widget, texto, None
        widget.bind("<Enter>", self.mostrar)
        widget.bind("<Leave>", self.ocultar)

    def mostrar(self, _):
        x = self.w.winfo_rootx() + 10
        y = self.w.winfo_rooty() + self.w.winfo_height() + 4
        self.tip = tk.Toplevel(self.w)
        self.tip.wm_overrideredirect(True)
        self.tip.wm_geometry(f"+{x}+{y}")
        tk.Label(self.tip, text=self.texto, bg=INK, fg="white", padx=8, pady=5, wraplength=280,
                 justify="left", font=("Segoe UI", 9)).pack()

    def ocultar(self, _):
        if self.tip:
            self.tip.destroy()
            self.tip = None


if __name__ == "__main__":
    app = App()
    # InstalacionesNTC.exe "ruta.hidro": abre ese proyecto (lo usa IHSCALCULAR desde AutoCAD)
    _args = [a for a in sys.argv[1:] if a.lower().endswith(EXT) and os.path.isfile(a)]
    if _args:
        def _abrir_arg(r=_args[0]):
            try:
                app._cargar_proyecto(Proyecto.abrir(r), r)
            except Exception as ex:
                messagebox.showerror(APP_NOMBRE, f"No se pudo abrir:\n{ex}")
        app.after(300, _abrir_arg)
    app.mainloop()
