;;; ===========================================================================
;;;  DATOS: CAPAS, TIPOS DE SALIDA, LUMINARIAS, SISTEMAS
;;;  Los nombres de capa y de bloque son los de los planos de Xavier (Altillo 55).
;;; ===========================================================================

;;; (clave nombre color tipolínea grosor descripción (r g b))
(setq *iel-capas*
  '(("LUM"   "IE-NIL-LAMP"        10  "Continuous" -3 "Luminarias"                         (220 40 40))
    ("APA"   "IE-NIL-ACCE"        5   "Continuous" -3 "Apagadores y controles de alumbrado" (0 70 220))
    ("CAJ"   "IE-NIL-CAJAS"       251 "Continuous" -3 "Cajas y salidas de centro"          (110 110 110))
    ("CTOL"  "IE-NIL-TEXT-CIRC"   7   "Continuous" -3 "Circuito de alumbrado (TB.2)"        nil)
    ("ZONA"  "IE-NIL-TEXT-ZONAS"  7   "Continuous" -3 "Grupo de apagado (zona)"            nil)
    ("CON"   "IE-NCO-CONT"        180 "Continuous" -3 "Contactos"                          (110 40 220))
    ("CTOC"  "IE-NCO-TEXT-CIRC"   7   "Continuous" -3 "Circuito de contactos (TB.15)"       nil)
    ("FZA"   "IE-FZA-EQUIPOS"     123 "Continuous" -3 "Fuerza, aire acondicionado y equipos" (0 150 120))
    ("CTOF"  "IE-FZA-TEXT-CIRC"   7   "Continuous" -3 "Circuito de fuerza"                 nil)
    ("VYD"   "IE-VYD"             92  "Continuous" -3 "Voz, datos y TV"                    (0 150 60))
    ("TAB"   "IE-TABLEROS"        14  "Continuous" 35 "Tableros y centros de carga"        (150 30 30))
    ("TABT"  "IE-TABLEROS-TEXT"   7   "Continuous" -3 "Nombre y datos de tableros"         nil)
    ("TIE"   "IE-TIERRAS"         14  "Continuous" -3 "Sistema de tierras"                 (0 130 0))
    ("CAN"   "IE-CANLZ-NORMAL"    150 "DASHED"     -3 "Canalización (etapa 4)"             (0 120 230))
    ("TABLA" "IE-TABLAS"          7   "Continuous" 18 "Simbología, cuadros y cédulas"      nil)
    ("REV"   "IE-REVISAR"         1   "Continuous" -3 "Avisos del programa (no se imprime)" (230 0 0))))
(setq *iel-capas-noplot* '("IE-REVISAR"))

;;; Categorías: (clave nombre capa-símbolo capa-texto-circuito tiene-carga)
(setq *iel-cats*
  '(("CON" "Contactos"            "CON" "CTOC" T)
    ("LUM" "Alumbrado"            "LUM" "CTOL" T)
    ("APA" "Apagadores"           "APA" nil    nil)
    ("FZA" "Fuerza y equipos"     "FZA" "CTOF" T)
    ("VYD" "Voz, datos y TV"      "VYD" nil    nil)
    ("CAJ" "Cajas"                "CAJ" nil    nil)
    ("TIE" "Tierras"              "TIE" nil    nil)
    ("TAB" "Tableros"             "TAB" nil    nil)))
(defun iel:cat (k) (assoc k *iel-cats*))

;;; Tipos de salida (no luminarias):
;;; (clave descripción categoría bloque escala-a-1:75 W/VA polos respaldo)
;;; respaldo = bloque generado por IEL si el bloque no está en el dibujo ni en la biblioteca
(setq *iel-tipos*
  '(("CONT"    "Contacto dúplex 127 V"                    "CON" "ss"                 1.0   180 1 "IEL_F_CONT")
    ("CONTEB"  "Contacto dúplex 127 V (EB)"               "CON" "SSL"                1.0   180 1 "IEL_F_CONT")
    ("GFCI"    "Contacto dúplex 127 V GFCI"               "CON" "CONT GFCI"          0.5   180 1 "IEL_F_GFCI")
    ("GFCIEXT" "Contacto dúplex 127 V GFCI para exterior" "CON" "CONT GFCI EXTERIOR" 1.0   180 1 "IEL_F_GFCI")
    ("CPISO"   "Contacto dúplex 127 V en piso"            "CON" "ddkd"               1.0   180 1 "IEL_F_CONT")
    ("CCUB"    "Contacto dúplex 127 V sobre cubierta"     "CON" "SC"                 0.7   180 1 "IEL_F_CONT")
    ("CBLOSA"  "Contacto dúplex 127 V bajo losa"          "CON" "BL"                 0.5   180 1 "IEL_F_CONT")
    ("C220"    "Contacto o salida 220 V"                  "CON" "CONT 220V"          1.2  1500 2 "IEL_F_C220")
    ("PERS"    "Salida 127 V para persianas"              "CON" "IEL_F_PERS"         1.0   100 1 "IEL_F_PERS")
    ("APAG1"   "Apagador sencillo"                        "APA" "APAGADOR SENCILLO"  1.0     0 0 "IEL_F_APAG1")
    ("APAG3"   "Apagador de 3 vías (escalera)"            "APA" "APAGADOR DE 3 VIAS" 1.0     0 0 "IEL_F_APAG3")
    ("APAG4"   "Apagador de 4 vías"                       "APA" "APAG 4"             1.647   0 0 "IEL_F_APAG4")
    ("CVENT"   "Control de ventilador"                    "APA" "CONTROL VENTILADOR" 1.0     0 0 "IEL_F_CVENT")
    ("FOTOC"   "Fotocelda"                                "APA" "FOTOCELDA"          1.2     0 0 "IEL_F_FOTOC")
    ("EQUIPO"  "Salida para equipo (fuerza)"              "FZA" "IEL_F_EQUIPO"       1.0  1000 1 "IEL_F_EQUIPO")
    ("TVD"     "Salida TV y datos"                        "VYD" "TV Y DATOS"         1.0     0 0 "IEL_F_VYD")
    ("VYD"     "Salida voz y datos"                       "VYD" "VOZ Y DATOS"        0.5     0 0 "IEL_F_VYD")
    ("CAJA"    "Caja registro 4\"x4\""                    "CAJ" "CAJA 4X4"           1.0     0 0 "IEL_F_CAJA")
    ("CAJAM"   "Caja 4\"x4\" en muro"                      "CAJ" "CAJA 4X4 EN MURO"   1.0     0 0 "IEL_F_CAJA")
    ("CAJAMI"  "Caja 4\"x4\" en muro (iluminación)"        "CAJ" "CAJA 4X4 EN MURO ILUM" 1.0  0 0 "IEL_F_CAJA")
    ("ISEG"    "Interruptor de seguridad"                 "TAB" "CORTACIRCUITOS"     0.63    0 0 "IEL_F_ISEG")
    ("VARILLA" "Varilla de puesta a tierra"               "TIE" "VARRILLA"           1.7     0 0 "IEL_F_VARILLA")
    ("TABLERO" "Tablero / centro de carga"                "TAB" "CENTRO DE CARGA"    1.0     0 0 "IEL_F_TABLERO")))

;;; Luminarias: (bloque descripción escala-a-1:75 W-por-omisión)
;;; La potencia de cada tipo se recuerda en el dibujo (la última que se capturó).
(setq *iel-lums*
  '(("L-01"          "Luminaria L-01 (spot interior)"      1.0   10)
    ("L-04"          "Luminaria L-04"                      1.0   10)
    ("L-05"          "Luminaria L-05"                      1.0   10)
    ("TIRALED"       "Tira LED"                            1.0   15)
    ("L08"           "Luminaria L08"                       1.84  10)
    ("SALIDA PLAFON" "Salida de centro en plafón"          1.0   60)
    ("BOTE INTEGRAL" "Bote integral"                       1.0   10)
    ("CAN-GRANDE"    "Bote grande"                         1.0   15)
    ("DOWNLIGHT"     "Downlight"                           1.379 12)
    ("VENT-01"       "Ventilador de techo"                 1.0   75)
    ("EXTRACTOR"     "Extractor"                           1.0   30)
    ("AFRODITA"      "Arbotante decorativo de fachada"     3.0    8)
    ("ESTACA 12V"    "Estaca 12 V"                         3.0    5)
    ("ODESSA 3324"   "Empotrado en piso"                   4.0    5)
    ("EMB PARMA"     "Empotrado en muro"                   3.0    5)
    ("farolas"       "Farola"                              2.16  20)))

;;; Sistemas de alimentación de tableros: (clave descripción fases)
(setq *iel-sistemas*
  '(("1F-2H" "1 fase, 2 hilos (127 V)" ("A"))
    ("1F-3H" "1 fase, 3 hilos (220/127 V)" ("A" "B"))
    ("2F-3H" "2 fases, 3 hilos (220/127 V)" ("A" "B"))
    ("3F-4H" "3 fases, 4 hilos (220/127 V)" ("A" "B" "C"))))

(defun iel:tipo (k) (assoc k *iel-tipos*))
(defun iel:lum (b / r)
  (setq r (car (vl-remove-if-not '(lambda (x) (= (strcase (car x)) (strcase b))) *iel-lums*))))
;; tipo IEL de un bloque del usuario (por nombre de bloque); las luminarias dan "LUM"
(defun iel:tipo-de-bloque (b / r)
  (setq b (strcase b))
  (cond
    ((setq r (car (vl-remove-if-not '(lambda (x) (= (strcase (nth 3 x)) b)) *iel-tipos*))) (car r))
    ((setq r (car (vl-remove-if-not '(lambda (x) (= (strcase (nth 7 x)) b)) *iel-tipos*))) (car r))
    ((iel:lum b) "LUM")
    ((= b "IEL_F_LUM") "LUM")))
