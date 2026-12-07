;;; ---- 00_core.lsp ----
;;; ===========================================================================
;;;  IEL - Instalaciones Eléctricas en Baja Tensión (habitacional) para AutoCAD 2017-2027
;;;  Archivo: IEL.lsp  (generado a partir de /src con tools/build.py)
;;;  Comando principal: IEL
;;;  Hermano de IHS: misma estructura (núcleo, datos, símbolos, interfaz) con prefijo iel:
;;; ===========================================================================
(vl-load-com)
(setq *iel-ver* "0.1.4")
(setq *iel-acad* (vlax-get-acad-object))
(defun iel:doc () (vla-get-activedocument *iel-acad*))
(defun iel:space () (vla-get-block (vla-get-activelayout (iel:doc))))

;;; Carpeta donde está IEL.lsp (para la biblioteca de símbolos que viene con el programa)
(setq *iel-dir*
  (cond ((findfile "IEL.lsp") (vl-filename-directory (findfile "IEL.lsp")))
        ((findfile "IEL_AutoCAD2017-2020.lsp") (vl-filename-directory (findfile "IEL_AutoCAD2017-2020.lsp")))))

;;; ---------------------------------------------------------------------------
;;;  CONFIGURACIÓN (se guarda dentro del DWG) y registro de Windows (por PC)
;;; ---------------------------------------------------------------------------
(defun iel:cfg (k def / v)
  (setq v (vlax-ldata-get "IEL_CFG" k))
  (cond ((equal v "<no>") nil) (v v) (T def)))
(defun iel:setcfg (k v)
  (vl-catch-all-apply 'vlax-ldata-put (list "IEL_CFG" k (if v v "<no>")))
  v)
(setq *iel-regkey* "HKEY_CURRENT_USER\\Software\\IEL_Instalaciones")
(defun iel:reg-get (k def / v) (setq v (vl-registry-read *iel-regkey* k)) (if v v def))
(defun iel:reg-put (k v) (vl-registry-write *iel-regkey* k v))

(defun iel:esc () (iel:cfg "ESC" 75))
;; unidades de dibujo por metro real
(defun iel:u () (if (= (iel:cfg "UNI" "m") "mm") 1000.0 1.0))
;; unidades de dibujo por 1 mm de papel
(defun iel:fe () (* (iel:esc) (iel:u) 0.001))
(defun iel:txh () (* (iel:cfg "TXH" 2.0) (iel:fe)))
;; factor de los símbolos: los bloques de la biblioteca están a tamaño de plano 1:75 en metros
(defun iel:fsimb () (* (/ (iel:esc) 75.0) (iel:u) (iel:cfg "FSIMB" 1.0)))

;;; ---------------------------------------------------------------------------
;;;  UTILERÍAS GENERALES
;;; ---------------------------------------------------------------------------
;; AutoCAD 2021+ (LISPSYS 1): UTF-8; 2017-2020: ANSI
(defun iel:unicode-p (/ v) (setq v (getvar "LISPSYS")) (and v (> v 0)))
(defun iel:open (f m / r)
  (if (and (iel:unicode-p)
           (not (vl-catch-all-error-p (setq r (vl-catch-all-apply 'open (list f m "utf8"))))))
    r
    (open f m)))
(defun iel:str2lst (s del / p l)
  (while (setq p (vl-string-search del s))
    (setq l (cons (substr s 1 p) l) s (substr s (+ p 1 (strlen del)))))
  (reverse (cons s l)))
(defun iel:join (l del / r)
  (setq r "")
  (foreach x l (setq r (if (= r "") x (strcat r del x))))
  r)
(defun iel:trim (s) (vl-string-trim " \t\n" s))
(defun iel:pos (x l / i r)
  (setq i 0)
  (foreach y l (if (and (not r) (equal x y)) (setq r i)) (setq i (1+ i)))
  r)
(defun iel:mid (a b) (mapcar '(lambda (x y) (/ (+ x y) 2.0)) a b))
(defun iel:2d (p) (list (car p) (cadr p)))
(defun iel:3d (p) (list (car p) (cadr p) (if (caddr p) (caddr p) 0.0)))
(defun iel:w (p) (trans p 1 0))
(defun iel:num (x) (rtos x 2 (if (equal x (fix x) 1e-6) 0 1)))
;; palabra clave de getkword con varias mayúsculas: devuelve la forma de la lista
(defun iel:kw (x lst)
  (if x (cond ((car (vl-remove-if-not '(lambda (k) (= (strcase k) (strcase x))) lst))) (x))))
;; número que el usuario escribe (Enter = valor actual)
(defun iel:pedir-num (msg def / v)
  (setq v (getreal (strcat msg " <" (iel:num def) ">: ")))
  (if v v def))
(defun iel:pedir-txt (msg def / v)
  (setq v (getstring T (strcat msg (if (and def (/= def "")) (strcat " <" def ">") "") ": ")))
  (if (= v "") def v))
;; ángulo legible para textos (entre -90 y 90 grados)
(defun iel:legible (a)
  (setq a (rem (+ a (* 4 pi)) (* 2 pi)))
  (if (and (> a (+ (/ pi 2) 1e-6)) (<= a (+ (* 1.5 pi) 1e-6))) (+ a pi) a))

;; inicio / fin de comandos (deshacer, variables, errores)
(defun iel:paso (s) (setq *iel-paso* s))
(defun iel:cmd-fin (/ k)
  (setq k 0)
  (while (and (> (getvar "CMDACTIVE") 0) (< k 6)) (command) (setq k (1+ k))))
(defun iel:start (vars)
  (setq *iel-oldvars* (mapcar '(lambda (v) (cons v (getvar v))) (cons "CMDECHO" vars)))
  (setvar "CMDECHO" 0)
  (setq *iel-paso* nil)
  (vla-startundomark (iel:doc))
  (setq *iel-olderr* *error*)
  (setq *error* iel:error)
  (iel:asegurar))
(defun iel:end ()
  (foreach v *iel-oldvars* (vl-catch-all-apply 'setvar (list (car v) (cdr v))))
  (vl-catch-all-apply 'vla-endundomark (list (iel:doc)))
  (if *iel-olderr* (setq *error* *iel-olderr*))
  (princ))
(defun iel:error (msg)
  (if (not (member msg '("Function cancelled" "quit / exit abort" "Función cancelada" "salir / abandonar")))
    (princ (strcat "\nIEL error: " msg (if *iel-paso* (strcat "  [paso: " *iel-paso* "]") ""))))
  (iel:cmd-fin)
  (grtext) (redraw)
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  CREACIÓN DE ENTIDADES
;;; ---------------------------------------------------------------------------
(defun iel:just (j)
  (list (cons 72 (cond ((wcmatch j "?L") 0) ((wcmatch j "?C") 1) ((wcmatch j "?R") 2) (T 0)))
        (cons 73 (cond ((wcmatch j "B?") 1) ((wcmatch j "M?") 2) ((wcmatch j "T?") 3) (T 0)))))
(defun iel:txt (pt h ang str lay j / jj)
  (iel:estilos)
  (setq pt (iel:3d pt) jj (iel:just j))
  (entmake
    (append
      (list '(0 . "TEXT") (cons 8 lay) (cons 10 pt) (cons 40 h) (cons 1 str) (cons 50 ang) '(7 . "IEL_TXT"))
      (if (equal jj '((72 . 0) (73 . 0))) '() (append jj (list (cons 11 pt))))))
  (entlast))
(defun iel:ln (p1 p2 lay)
  (entmake (list '(0 . "LINE") (cons 8 lay) (cons 10 (iel:3d p1)) (cons 11 (iel:3d p2))))
  (entlast))
(defun iel:pl (pts cerr lay)
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
            (cons 90 (length pts)) (cons 70 (if cerr 1 0)) '(43 . 0.0))
      (mapcar '(lambda (p) (cons 10 (iel:2d p))) pts)))
  (entlast))
(defun iel:rect (p1 p2 lay)
  (iel:pl (list p1 (list (car p2) (cadr p1)) p2 (list (car p1) (cadr p2))) T lay))

;;; ---------------------------------------------------------------------------
;;;  ESTILOS Y CAPAS
;;; ---------------------------------------------------------------------------
(defun iel:estilos ()
  (if (not (tblsearch "STYLE" "IEL_TXT"))
    (entmake '((0 . "STYLE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbTextStyleTableRecord")
               (2 . "IEL_TXT") (70 . 0) (40 . 0.0) (41 . 0.85) (50 . 0.0) (71 . 0)
               (42 . 2.5) (3 . "arial.ttf") (4 . ""))))
  (if (not (tblsearch "STYLE" "IEL_TIT"))
    (entmake '((0 . "STYLE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbTextStyleTableRecord")
               (2 . "IEL_TIT") (70 . 0) (40 . 0.0) (41 . 1.0) (50 . 0.0) (71 . 0)
               (42 . 2.5) (3 . "arialbd.ttf") (4 . ""))))
  T)

;; crea la capa si no existe (nombre color tipolínea grosor descripción [rgb] [noplot])
(defun iel:capa (nm col lt lw desc / lay)
  (if (not (tblsearch "LAYER" nm))
    (progn
      (setq lay (vla-add (vla-get-layers (iel:doc)) nm))
      (vla-put-color lay col)
      (if (and (/= lt "Continuous") (not (tblsearch "LTYPE" lt)))
        (vl-catch-all-apply 'vla-load (list (vla-get-linetypes (iel:doc)) lt "acadiso.lin")))
      (if (tblsearch "LTYPE" lt) (vla-put-linetype lay lt))
      (vl-catch-all-apply 'vla-put-lineweight (list lay lw))
      (vl-catch-all-apply 'vla-put-description (list lay desc))
      (if (iel:cfg "RGB" T) (vl-catch-all-apply 'iel:capa-rgb (list nm)))
      (if (member nm *iel-capas-noplot*) (vla-put-plottable lay :vlax-false))))
  nm)
;; capa por clave lógica (ver *iel-capas* en 10_datos: (clave nombre color tipolínea grosor descripción (r g b)))
(defun iel:capa-k (k / d)
  (if (setq d (assoc k *iel-capas*))
    (iel:capa (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) (nth 5 d))
    (iel:capa k 7 "Continuous" -3 "IEL")))
(defun iel:capa-rgb (nm / d o c)
  (setq d (car (vl-remove-if-not '(lambda (x) (= (strcase (nth 1 x)) (strcase nm))) *iel-capas*)))
  (if (and d (setq d (nth 6 d)))
    (progn
      (setq o (vla-item (vla-get-layers (iel:doc)) nm))
      (setq c (vla-get-truecolor o))
      (vla-setrgb c (car d) (cadr d) (caddr d))
      (vla-put-truecolor o c))))

(defun iel:asegurar ()
  (iel:estilos)
  (foreach a '("IEL" "IEL_ETQ" "IEL_TAB") (if (not (tblsearch "APPID" a)) (regapp a)))
  (if (not (iel:cfg "INIT" nil))
    (progn (iel:escala-vars) (iel:setcfg "INIT" T)))
  T)
(defun iel:escala-vars ()
  (setvar "LTSCALE" (iel:fe))
  (setvar "PSLTSCALE" 1)
  (vl-catch-all-apply 'setvar (list "MSLTSCALE" 1))
  (setvar "CELTSCALE" 1.0)
  (setvar "LWDISPLAY" 1))

;;; ---- 10_datos.lsp ----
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

;;; ---- 20_simbolos.lsp ----
;;; ===========================================================================
;;;  SÍMBOLOS: bloques del usuario (dibujo o biblioteca) y bloques de respaldo
;;;  Orden de búsqueda de un bloque al insertarlo:
;;;    1. ya está definido en el dibujo (p. ej. su plantilla)          -> se usa
;;;    2. está en la biblioteca (IEL-Simbolos.dwg u otra con IELBIBLIO) -> se importa
;;;    3. si no, se inserta el bloque de respaldo IEL_F_... (generado aquí)
;;;  El tipo de salida no depende del nombre del bloque: va en los datos IEL (XDATA).
;;; ===========================================================================

;;; Bloques de respaldo. Geometría en metros a escala 1:75 (como los bloques de Xavier).
;;; Primitivas: (L x1 y1 x2 y2) (C x y r) (A x y r a1 a2) (P cerrado ((x y)...)) (T x y h txt)
;;; Atributos:  (TAG valor x y h)
(setq *iel-respaldo*
  (list
   (list "IEL_F_CONT"   '((C 0 0 0.09) (L -0.09 0.03 0.09 0.03) (L -0.09 -0.03 0.09 -0.03)) nil)
   (list "IEL_F_GFCI"   '((C 0 0 0.09) (L -0.09 0.03 0.09 0.03) (L -0.09 -0.03 0.09 -0.03) (T 0.2 0 0.06 "GFCI")) nil)
   (list "IEL_F_C220"   '((C 0 0 0.11) (C 0 0 0.07) (L -0.11 0.03 0.11 0.03) (L -0.11 -0.03 0.11 -0.03)) nil)
   (list "IEL_F_PERS"   '((C 0 0 0.09) (L -0.09 0 0.09 0) (T 0 0.15 0.06 "P")) nil)
   (list "IEL_F_APAG1"  '((C 0 0 0.06) (L 0.06 0 0.3 0.12)) '(("ZONA" "" 0.32 0.1 0.08)))
   (list "IEL_F_APAG3"  '((C 0 0 0.06) (L 0.06 0 0.3 0.12) (L 0.3 0.12 0.36 0.06)) '(("ZONA" "" 0.38 0.1 0.08)))
   (list "IEL_F_APAG4"  '((C 0 0 0.06) (L 0.06 0 0.3 0.12) (L 0.3 0.12 0.36 0.06) (L 0.25 0.1 0.31 0.04)) '(("ZONA" "" 0.38 0.1 0.08)))
   (list "IEL_F_CVENT"  '((C 0 0 0.06) (L 0.06 0 0.3 0.12) (T 0.2 -0.08 0.06 "V")) '(("ZONA" "" 0.32 0.1 0.08)))
   (list "IEL_F_FOTOC"  '((C 0 0 0.09) (L -0.06 -0.06 0.06 0.06) (L 0.03 0.08 0.1 0.15) (L 0.08 0.03 0.15 0.1)) nil)
   (list "IEL_F_LUM"    '((C 0 0 0.12) (L -0.085 -0.085 0.085 0.085) (L -0.085 0.085 0.085 -0.085))
         '(("NOMBRE" "" 0.16 0.12 0.08) ("ZONA" "" 0.16 -0.02 0.08) ("CTO" "" 0.16 -0.16 0.08)))
   (list "IEL_F_EQUIPO" '((P T ((-0.12 -0.12) (0.12 -0.12) (0.12 0.12) (-0.12 0.12))) (T 0 0 0.1 "E")) nil)
   (list "IEL_F_VYD"    '((C 0 0 0.1) (L -0.1 0 0.1 0) (T 0 0.05 0.06 "D")) nil)
   (list "IEL_F_CAJA"   '((P T ((-0.06 -0.06) (0.06 -0.06) (0.06 0.06) (-0.06 0.06))) (C 0 0 0.03)) nil)
   (list "IEL_F_ISEG"   '((P T ((-0.08 -0.1) (0.08 -0.1) (0.08 0.1) (-0.08 0.1))) (L -0.08 -0.1 0.08 0.1)) nil)
   (list "IEL_F_VARILLA" '((L 0 0 0.3 0) (L 0.3 -0.08 0.3 0.08) (L 0.34 -0.05 0.34 0.05) (L 0.38 -0.02 0.38 0.02)) nil)
   (list "IEL_F_TABLERO" '((P T ((-0.25 0) (0.25 0) (0.25 0.15) (-0.25 0.15))) (L -0.25 0 0.25 0.15)) nil)))

(defun iel:p (x y) (list (float x) (float y) 0.0))
(defun iel:d2r (a) (* pi (/ a 180.0)))
(defun iel:blk-ent (g / k)
  (setq k (car g))
  (cond
    ((= k 'L) (entmake (list '(0 . "LINE") '(8 . "0") (cons 10 (iel:p (nth 1 g) (nth 2 g))) (cons 11 (iel:p (nth 3 g) (nth 4 g))))))
    ((= k 'C) (entmake (list '(0 . "CIRCLE") '(8 . "0") (cons 10 (iel:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g))))))
    ((= k 'A) (entmake (list '(0 . "ARC") '(8 . "0") (cons 10 (iel:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g)))
                             (cons 50 (iel:d2r (nth 4 g))) (cons 51 (iel:d2r (nth 5 g))))))
    ((= k 'P)
     (entmake (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                            (cons 90 (length (nth 2 g))) (cons 70 (if (nth 1 g) 1 0)) '(43 . 0.0))
                      (mapcar '(lambda (p) (list 10 (float (car p)) (float (cadr p)))) (nth 2 g)))))
    ((= k 'T)
     (entmake (list '(0 . "TEXT") '(8 . "0") (cons 10 (iel:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g)))
                    (cons 1 (nth 4 g)) '(7 . "IEL_TXT") '(72 . 1) '(73 . 2) (cons 11 (iel:p (nth 1 g) (nth 2 g))))))))
(defun iel:blk-att (a)
  (entmake (list '(0 . "ATTDEF") '(8 . "0") (cons 10 (iel:p (nth 2 a) (nth 3 a))) (cons 40 (float (nth 4 a)))
                 (cons 1 (nth 1 a)) (cons 3 (nth 0 a)) (cons 2 (nth 0 a)) '(70 . 0) '(7 . "IEL_TXT"))))
(defun iel:mkblock (name geom atts)
  (iel:estilos)
  (entmake (list '(0 . "BLOCK") (cons 2 name) (cons 70 (if atts 2 0)) '(10 0.0 0.0 0.0)))
  (foreach g geom (iel:blk-ent g))
  (foreach a atts (iel:blk-att a))
  (entmake '((0 . "ENDBLK")))
  name)
(defun iel:respaldo (name / s)
  (cond ((tblsearch "BLOCK" name) name)
        ((setq s (assoc name *iel-respaldo*)) (iel:mkblock name (cadr s) (caddr s)))))

;;; ---------------------------------------------------------------------------
;;;  Biblioteca de símbolos (DWG externo, vía ObjectDBX)
;;; ---------------------------------------------------------------------------
(defun iel:bib-archivo (/ f d)
  (setq f (iel:reg-get "BIBDWG" ""))
  (cond
    ((and (/= f "") (findfile f)) f)
    ((and *iel-dir* (findfile (setq d (strcat *iel-dir* "\\biblioteca\\IEL-Simbolos.dwg")))) d)
    ((findfile "IEL-Simbolos.dwg"))
    (T nil)))
(defun iel:dbx-abrir (f / v dbx)
  (setq v (atoi (substr (getvar "ACADVER") 1 2)))
  (setq dbx (vl-catch-all-apply 'vla-getinterfaceobject
              (list *iel-acad* (if (< v 16) "ObjectDBX.AxDbDocument" (strcat "ObjectDBX.AxDbDocument." (itoa v))))))
  (cond
    ((vl-catch-all-error-p dbx) (princ "\nNo se pudo iniciar ObjectDBX.") nil)
    ((vl-catch-all-error-p (vl-catch-all-apply 'vla-open (list dbx f)))
     (vlax-release-object dbx)
     (princ (strcat "\nNo se pudo abrir la biblioteca " f)) nil)
    (T dbx)))
(defun iel:bib-bloques (f / dbx r)
  (if (setq dbx (iel:dbx-abrir f))
    (progn
      (vlax-for b (vla-get-blocks dbx)
        (if (and (= (vla-get-islayout b) :vlax-false) (= (vla-get-isxref b) :vlax-false)
                 (not (wcmatch (vla-get-name b) "`**,_*")))
          (setq r (cons (vla-get-name b) r))))
      (vlax-release-object dbx)))
  (acad_strlsort r))
;; copia bloques de la biblioteca al dibujo; devuelve T si todos quedaron definidos
(defun iel:bib-importar (nombres / f dbx objs arr n)
  (setq nombres (vl-remove-if '(lambda (x) (tblsearch "BLOCK" x)) nombres))
  (if (and nombres (setq f (iel:bib-archivo)) (setq dbx (iel:dbx-abrir f)))
    (progn
      (foreach x nombres
        (if (not (vl-catch-all-error-p (setq n (vl-catch-all-apply 'vla-item (list (vla-get-blocks dbx) x)))))
          (setq objs (cons n objs))))
      (if objs
        (progn
          (setq arr (vlax-make-safearray vlax-vbObject (cons 0 (1- (length objs)))))
          (vlax-safearray-fill arr objs)
          (vl-catch-all-apply 'vla-copyobjects (list dbx arr (vla-get-blocks (iel:doc))))))
      (vlax-release-object dbx)))
  (vl-every '(lambda (x) (tblsearch "BLOCK" x)) nombres))
;; la biblioteca viene como DXF: se abre una vez y se guarda como DWG junto a él
(defun iel:bib-preparar (/ dxf dwg docs d r cur)
  (setq dxf (if *iel-dir* (strcat *iel-dir* "\\biblioteca\\IEL-Simbolos.dxf")))
  (cond
    ((iel:bib-archivo))
    ((not (and dxf (findfile dxf)))
     (princ "\nNo se encontró biblioteca\\IEL-Simbolos.dxf; se usan los símbolos de respaldo.") nil)
    (T
     (setq dwg (strcat (vl-filename-directory dxf) "\\IEL-Simbolos.dwg"))
     (setq docs (vla-get-documents *iel-acad*) cur (iel:doc))
     (setq d (vl-catch-all-apply 'vla-open (list docs dxf :vlax-true)))
     (if (vl-catch-all-error-p d)
       (progn (princ (strcat "\nNo se pudo abrir " dxf ". Ábralo y guárdelo como DWG en la misma carpeta.")) nil)
       (progn
         (setq r (vl-catch-all-apply 'vla-saveas (list d dwg)))
         (vl-catch-all-apply 'vla-close (list d :vlax-false))
         (vl-catch-all-apply 'vla-activate (list cur))
         (if (findfile dwg)
           (progn (princ (strcat "\nBiblioteca preparada: " dwg)) dwg)
           (progn (princ (strcat "\nNo se pudo guardar " dwg ". Abra el DXF y guárdelo como DWG.")) nil)))))))

;;; ---------------------------------------------------------------------------
;;;  Nombre real de un bloque (los dinámicos se insertan como *U..)
;;; ---------------------------------------------------------------------------
(defun iel:blk-nombre (e / o r)
  (setq o (vlax-ename->vla-object e))
  (setq r (vl-catch-all-apply 'vla-get-effectivename (list o)))
  (if (vl-catch-all-error-p r) (cdr (assoc 2 (entget e))) r))

;;; ---------------------------------------------------------------------------
;;;  Atributos
;;; ---------------------------------------------------------------------------
(defun iel:capa-desbloquear (lay / o)
  (setq o (vl-catch-all-apply 'vla-item (list (vla-get-layers (iel:doc)) lay)))
  (if (and (not (vl-catch-all-error-p o)) (= (vla-get-lock o) :vlax-true))
    (vla-put-lock o :vlax-false)))
(defun iel:setatts (obj alist / v)
  (if (= (type obj) 'ENAME) (setq obj (vlax-ename->vla-object obj)))
  (iel:capa-desbloquear (vla-get-layer obj))
  (if (= (vla-get-hasattributes obj) :vlax-true)
    (foreach a (vlax-invoke obj 'GetAttributes)
      (if (setq v (assoc (strcase (vla-get-tagstring a)) alist))
        (vl-catch-all-apply 'vla-put-textstring (list a (cdr v)))))))
(defun iel:getatts (obj)
  (if (= (type obj) 'ENAME) (setq obj (vlax-ename->vla-object obj)))
  (if (= (vla-get-hasattributes obj) :vlax-true)
    (mapcar '(lambda (a) (cons (strcase (vla-get-tagstring a)) (vla-get-textstring a)))
            (vlax-invoke obj 'GetAttributes))))

;;; ---------------------------------------------------------------------------
;;;  Datos IEL en XDATA: cada dato es un 1000 "CLAVE=valor"
;;;  TIPO, BLK, W, POL, TAB, CTO, ZONA, NOMBRE, DESC, H, ETQ (handle del texto de circuito)
;;; ---------------------------------------------------------------------------
(defun iel:dat (e / x r p)
  (setq x (cdr (assoc "IEL" (cdr (assoc -3 (entget e '("IEL")))))))
  (foreach g x
    (if (and (= (car g) 1000) (setq p (vl-string-search "=" (cdr g))))
      (setq r (cons (cons (substr (cdr g) 1 p) (substr (cdr g) (+ p 2))) r))))
  (reverse r))
(defun iel:dat-v (d k def / v) (if (setq v (cdr (assoc k d))) v def))
(defun iel:dat-num (d k def / v) (if (setq v (cdr (assoc k d))) (atof v) def))
(defun iel:dat-put (e d / ed)
  (if (not (tblsearch "APPID" "IEL")) (regapp "IEL"))
  (setq ed (entget e))
  (setq ed (vl-remove-if '(lambda (g) (= (car g) -3)) ed))
  (entmod (append ed
                  (list (list -3 (cons "IEL"
                                       (mapcar '(lambda (x) (cons 1000 (substr (strcat (car x) "=" (cdr x)) 1 250)))
                                               (vl-remove-if '(lambda (x) (or (null (cdr x)) (= (cdr x) ""))) d)))))))
  (entupd e)
  e)
;; cambia o agrega claves en los datos de e
(defun iel:dat-set (e cambios / d)
  (setq d (iel:dat e))
  (foreach c cambios
    (setq d (if (assoc (car c) d) (subst c (assoc (car c) d) d) (append d (list c)))))
  (iel:dat-put e d))
(defun iel:es-iel (e) (and e (assoc -3 (entget e '("IEL")))))

;;; ---------------------------------------------------------------------------
;;;  Inserción
;;; ---------------------------------------------------------------------------
;; nombre del bloque disponible para un bloque deseado y su respaldo
(defun iel:bloque-disponible (deseado respaldo)
  (cond
    ((tblsearch "BLOCK" deseado) deseado)
    ((and (not (wcmatch deseado "IEL_F_*"))
          (or (iel:bib-archivo) (and (not *iel-bib-intento*) (setq *iel-bib-intento* T) (iel:bib-preparar)))
          (iel:bib-importar (list deseado)))
     deseado)
    (T (iel:respaldo respaldo))))
;; inserta sin conversión de unidades (los bloques de Xavier traen unidades distintas)
(defun iel:insertar (name p ang sc lay atts / ins0 obj)
  (setq ins0 (getvar "INSUNITS"))
  (setvar "INSUNITS" 0)
  (setq obj (vl-catch-all-apply 'vla-insertblock
              (list (iel:space) (vlax-3d-point (iel:3d p)) name sc sc sc ang)))
  (setvar "INSUNITS" ins0)
  (if (vl-catch-all-error-p obj)
    (progn (princ (strcat "\nNo se pudo insertar " name ": " (vl-catch-all-error-message obj))) nil)
    (progn
      (iel:capa-desbloquear lay)
      (vl-catch-all-apply 'vla-put-layer (list obj lay))
      (if atts (vl-catch-all-apply 'iel:setatts (list obj atts)))
      (vlax-vla-object->ename obj))))
;; pide rotación con vista previa del ángulo (Enter = 0, o la del último símbolo)
(defun iel:pedir-rot (p / a)
  (setq a (getangle p (strcat "\nRotación <" (angtos (if *iel-rot* *iel-rot* 0.0) 0 0) ">: ")))
  (setq *iel-rot* (if a a (if *iel-rot* *iel-rot* 0.0))))

;;; ---- 30_salidas.lsp ----
;;; ===========================================================================
;;;  SALIDAS, LUMINARIAS, APAGADORES Y TABLEROS
;;;   IELTABLERO : tablero / centro de carga (clave, sistema, de qué tablero se alimenta)
;;;   IELSALIDA  : contactos, salidas 220 V, equipos, voz y datos, cajas, tierras
;;;   IELLUM     : luminarias (tipo, W, zona de apagado, circuito)
;;;   IELAPAG    : apagadores con su zona; liga las luminarias que controla
;;;   IELDATOS   : cambia potencia, tablero, circuito, zona o descripción de varias salidas
;;; ===========================================================================

;;; ---------------------------------------------------------------------------
;;;  Etiqueta de circuito «TB.15»
;;; ---------------------------------------------------------------------------
(defun iel:cto-txt (tab cto)
  (if (and tab cto (/= tab "") (/= cto "")) (strcat tab (iel:cfg "SEPCTO" ".") cto) ""))
;; texto ligado a la salida (si todavía existe)
(defun iel:etq-ent (e / h t1)
  (if (and (setq h (iel:dat-v (iel:dat e) "ETQ" nil)) (setq t1 (handent h)) (entget t1)) t1))
(defun iel:etq-capa (d / c)
  (setq c (iel:cat (iel:cat-de d)))
  (iel:capa-k (if (and c (nth 3 c)) (nth 3 c) "CTOC")))
(defun iel:cat-de (d / tp)
  (setq tp (iel:dat-v d "TIPO" ""))
  (cond ((= tp "LUM") "LUM") ((iel:tipo tp) (nth 2 (iel:tipo tp))) (T "CON")))
;; altura de los atributos visibles CTO y ZONA de una luminaria (misma altura que las etiquetas de texto)
(defun iel:atts-altura (e h / o)
  (setq o (vlax-ename->vla-object e))
  (if (= (vla-get-hasattributes o) :vlax-true)
    (foreach a (vlax-invoke o 'GetAttributes)
      (if (and (member (strcase (vla-get-tagstring a)) '("CTO" "ZONA"))
               (= (vla-get-invisible a) :vlax-false))
        (vl-catch-all-apply 'vla-put-height (list a h))))))
;; pone la etiqueta de circuito: en el atributo CTO si el bloque lo tiene, si no en un texto ligado
(defun iel:etq-actualizar (e / d s tx t1 p o ed)
  (setq d (iel:dat e) s (iel:cto-txt (iel:dat-v d "TAB" "") (iel:dat-v d "CTO" "")))
  (setq t1 (iel:etq-ent e))
  (cond
    ((assoc "CTO" (iel:getatts e))
     (iel:setatts e (list (cons "CTO" s)))
     (iel:atts-altura e (iel:txh))
     (if t1 (progn (entdel t1) (iel:dat-set e '(("ETQ" . ""))))))
    ((= s "")
     (if t1 (progn (entdel t1) (iel:dat-set e '(("ETQ" . ""))))))
    (t1
     (setq ed (entget t1))
     (setq ed (subst (cons 1 s) (assoc 1 ed) ed))
     (if (assoc 40 ed) (setq ed (subst (cons 40 (iel:txh)) (assoc 40 ed) ed)))
     (entmod ed))
    (T
     (setq o (vlax-ename->vla-object e))
     (setq p (cdr (assoc 10 (entget e))))
     (setq p (list (+ (car p) (* 1.6 (iel:txh))) (+ (cadr p) (* 1.6 (iel:txh)))))
     (setq tx (iel:txt p (iel:txh) 0.0 s (iel:etq-capa d) "BL"))
     (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
     (entmod (append (entget tx) (list (list -3 (list "IEL_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
     (iel:dat-set e (list (cons "ETQ" (cdr (assoc 5 (entget tx))))))))
  s)

;;; ---------------------------------------------------------------------------
;;;  Tableros
;;; ---------------------------------------------------------------------------
;; lista de tableros del dibujo: ((clave ename sistema alimentador) ...)
(defun iel:tableros (/ ss i e d r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (iel:dat e))
      (if (= (iel:dat-v d "TIPO" "") "TABLERO")
        (setq r (cons (list (iel:dat-v d "NOMBRE" "?") e (iel:dat-v d "SIS" "1F-3H") (iel:dat-v d "ALIM" "")) r)))))
  (vl-sort r '(lambda (a b) (< (car a) (car b)))))
(defun iel:tab-siguiente (/ l c)
  (setq l (mapcar 'car (iel:tableros)) c 65)
  (while (member (strcat "T" (chr c)) l) (setq c (1+ c)))
  (strcat "T" (chr c)))
(defun iel:tab-letrero (clave)
  (if (and (= (strlen clave) 2) (= (substr clave 1 1) "T"))
    (strcat "TABLERO \"" (substr clave 2) "\"")
    (strcat "TABLERO " clave)))
;; tablero activo para las salidas nuevas
(defun iel:tab-act () (iel:cfg "TABACT" (if (iel:tableros) (car (car (iel:tableros))) "TA")))
(defun iel:pedir-tab (def / l k v)
  (setq l (mapcar 'car (iel:tableros)))
  (setq v (getstring (strcat "\nTablero" (if l (strcat " [" (iel:join l "/") "]") "") " <" def ">: ")))
  (setq v (strcase (iel:trim v)))
  (if (= v "") def v))

(defun c:IELTABLERO (/ p ang clave sis alim desc e tx l k)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (if (setq p (getpoint "\nUbicación del tablero: "))
    (progn
      (setq p (iel:w p) ang (iel:pedir-rot p))
      (setq clave (strcase (iel:pedir-txt "\nClave del tablero (TA, TB...)" (iel:tab-siguiente))))
      (initget "1F-2H 1F-3H 2F-3H 3F-4H")
      (setq sis (getkword (strcat "\nSistema [1F-2H/1F-3H/2F-3H/3F-4H] <" (iel:cfg "SISTEMA" "1F-3H") ">: ")))
      (if (not sis) (setq sis (iel:cfg "SISTEMA" "1F-3H")))
      (setq l (vl-remove clave (mapcar 'car (iel:tableros))))
      (setq alim (strcase (iel:pedir-txt (strcat "\nSe alimenta de" (if l (strcat " [" (iel:join l "/") "]") "")
                                                 " (Enter = acometida / medidor)") "")))
      (setq desc (iel:pedir-txt "\nUbicación o descripción (opcional)" ""))
      (setq k (iel:tipo "TABLERO"))
      (setq e (iel:insertar (iel:bloque-disponible (nth 3 k) (nth 7 k)) p ang (* (nth 4 k) (iel:fsimb))
                            (iel:capa-k "TAB") nil))
      (if e
        (progn
          (iel:dat-put e (list (cons "TIPO" "TABLERO") (cons "NOMBRE" clave) (cons "SIS" sis)
                               (cons "ALIM" alim) (cons "DESC" desc)))
          (setq tx (iel:txt (polar p (+ ang (/ pi 2)) (* 3.0 (iel:txh))) (iel:txh) (iel:legible ang)
                            (iel:tab-letrero clave) (iel:capa-k "TABT") "BC"))
          (entmod (append (entget tx) (list (list -3 (list "IEL_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
          (iel:dat-set e (list (cons "ETQ" (cdr (assoc 5 (entget tx))))))
          (iel:setcfg "TABACT" clave)
          (princ (strcat "\n" (iel:tab-letrero clave) " " sis
                         (if (/= alim "") (strcat ", alimentado desde " alim) ", desde acometida")
                         ". Es el tablero activo para las salidas nuevas."))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Datos de carga que se piden una vez por comando
;;; ---------------------------------------------------------------------------
;; devuelve (W tablero circuito) con valores por omisión del dibujo
(defun iel:pedir-carga (w0 / w tab cto)
  (setq w (iel:pedir-num "\nPotencia por salida (W o VA)" w0))
  (setq tab (iel:pedir-tab (iel:tab-act)))
  (iel:setcfg "TABACT" tab)
  (setq cto (iel:trim (getstring "\nNúmero de circuito (Enter = sin asignar todavía): ")))
  (list w tab cto))

;;; ---------------------------------------------------------------------------
;;;  IELSALIDA
;;; ---------------------------------------------------------------------------
(setq *iel-tipos-salida* '("CONT" "CONTEB" "GFCI" "GFCIEXT" "CPISO" "CCUB" "CBLOSA" "C220" "PERS"
                           "EQUIPO" "TVD" "VYD" "CAJA" "ISEG" "VARILLA"))
(defun iel:salida-loop (tp / k cat carga blk p ang e d desc pol msg go)
  (setq k (iel:tipo tp) cat (iel:cat (nth 2 k)))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (if (nth 4 cat)
    (progn
      (if (= tp "EQUIPO")
        (progn
          (setq desc (iel:pedir-txt "\nDescripción del equipo (MINISPLIT REC. 1, BOMBA...)" (iel:cfg "EQDESC" "EQUIPO")))
          (iel:setcfg "EQDESC" desc)
          (initget 6)
          (setq pol (getint (strcat "\nPolos (1 = 127 V, 2 = 220 V, 3 = trifásico) <" (itoa (iel:cfg "EQPOL" 2)) ">: ")))
          (if (not pol) (setq pol (iel:cfg "EQPOL" 2)))
          (iel:setcfg "EQPOL" pol)))
      (setq carga (iel:pedir-carga (iel:cfg (strcat "W:" tp) (nth 5 k))))
      (iel:setcfg (strcat "W:" tp) (car carga))))
  (setq msg (strcat "\n" (nth 1 k) ": punto de inserción [Datos] <terminar>: ") go T)
  (while go
    (initget "Datos")
    (setq p (getpoint msg))
    (cond
      ((null p) (setq go nil))
      ((= p "Datos")
       (if (nth 4 cat)
         (progn (setq carga (iel:pedir-carga (car carga))) (iel:setcfg (strcat "W:" tp) (car carga)))
         (princ "\nEste tipo de salida no lleva carga ni circuito.")))
      (T
       (setq p (iel:w p) ang (iel:pedir-rot p))
       (if (setq e (iel:insertar blk p ang (* (nth 4 k) (iel:fsimb)) (iel:capa-k (nth 2 cat)) nil))
         (progn
           (setq d (list (cons "TIPO" tp) (cons "BLK" blk)))
           (if (nth 4 cat)
             (setq d (append d (list (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                                     (cons "POL" (itoa (if (= tp "EQUIPO") pol (nth 6 k))))))))
           (if desc (setq d (append d (list (cons "DESC" desc)))))
           (iel:dat-put e d)
           (if (nth 4 cat) (iel:etq-actualizar e))))))))

(defun c:IELSALIDA (/ i)
  (iel:start '("ATTREQ" "OSMODE"))
  (setvar "ATTREQ" 0)
  (setq i (iel:dlg-lista "Tipo de salida"
                         (mapcar '(lambda (k) (strcat (nth 1 (iel:tipo k)) "\t" (nth 3 (iel:tipo k)))) *iel-tipos-salida*)
                         (strcat "Tablero activo: " (iel:tab-act) "   Bloque\t= nombre del bloque que se inserta")))
  (if i (iel:salida-loop (nth i *iel-tipos-salida*)))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELLUM - luminarias
;;; ---------------------------------------------------------------------------
(defun iel:lum-catalogo (/ r ss i n)
  ;; catálogo + bloques del dibujo que tienen atributos NOMBRE/ZONA/CTO (luminarias del usuario)
  (setq r (mapcar 'car *iel-lums*))
  (vlax-for b (vla-get-blocks (iel:doc))
    (if (and (= (vla-get-islayout b) :vlax-false) (= (vla-get-isxref b) :vlax-false)
             (not (wcmatch (vla-get-name b) "`**,_*,IEL_F_*"))
             (not (member (strcase (vla-get-name b)) (mapcar 'strcase r)))
             (iel:blk-tiene-tags (vla-get-name b) '("ZONA" "CTO")))
      (setq r (append r (list (vla-get-name b))))))
  r)
(defun iel:blk-tiene-tags (name tags / e l)
  (setq e (tblobjname "BLOCK" name))
  (while (setq e (entnext e))
    (if (= (cdr (assoc 0 (entget e))) "ATTDEF") (setq l (cons (strcase (cdr (assoc 2 (entget e)))) l))))
  (vl-every '(lambda (x) (member x l)) tags))

(defun iel:zona-siguiente (/ ss i e v mx)
  (setq mx 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (setq v (cdr (assoc "ZONA" (iel:getatts e))))
        (setq mx (max mx (atoi v))))))
  (itoa (1+ mx)))

(defun c:IELLUM (/ cat i b l carga zona go p ang e blk msg)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq cat (iel:lum-catalogo))
  (setq i (iel:dlg-lista "Tipo de luminaria"
                         (mapcar '(lambda (n / x) (setq x (iel:lum n)) (strcat n "\t" (if x (cadr x) "(bloque del dibujo)"))) cat)
                         "Los W de cada tipo se recuerdan en el dibujo."))
  (if i
    (progn
      (setq b (nth i cat) l (iel:lum b))
      (setq blk (iel:bloque-disponible b "IEL_F_LUM"))
      (if (/= blk b) (princ (strcat "\nEl bloque " b " no está en el dibujo ni en la biblioteca: se usa el símbolo de respaldo.")))
      (setq carga (iel:pedir-carga (iel:cfg (strcat "W:" b) (if l (nth 3 l) 10))))
      (iel:setcfg (strcat "W:" b) (car carga))
      (setq zona (iel:pedir-txt "\nZona de apagado (la misma clave que el apagador; Enter = sin zona)" ""))
      (setq msg (strcat "\nLuminaria " b ": punto [Datos/Zona] <terminar>: ") go T)
      (while go
        (initget "Datos Zona")
        (setq p (getpoint msg))
        (cond
          ((null p) (setq go nil))
          ((= p "Datos") (setq carga (iel:pedir-carga (car carga))) (iel:setcfg (strcat "W:" b) (car carga)))
          ((= p "Zona") (setq zona (iel:pedir-txt "\nZona de apagado" zona)))
          (T
           (setq p (iel:w p))
           (if (setq e (iel:insertar blk p (if *iel-rot-lum* *iel-rot-lum* 0.0) (* (if l (nth 2 l) 1.0) (iel:fsimb))
                                     (iel:capa-k "LUM") (list (cons "NOMBRE" b) (cons "ZONA" zona))))
             (progn
               (iel:dat-put e (list (cons "TIPO" "LUM") (cons "BLK" b) (cons "NOMBRE" b)
                                    (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                                    (cons "POL" "1") (cons "ZONA" zona)))
               (iel:etq-actualizar e))))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELAPAG - apagadores y zonas de apagado
;;; ---------------------------------------------------------------------------
(setq *iel-tipos-apag* '("APAG1" "APAG3" "APAG4" "CVENT" "FOTOC"))
(defun iel:es-lum (e / d)
  (setq d (iel:dat e))
  (or (= (iel:dat-v d "TIPO" "") "LUM")
      (and (= (cdr (assoc 0 (entget e))) "INSERT")
           (or (iel:lum (iel:blk-nombre e)) (assoc "CTO" (iel:getatts e))))))
;; pone la zona en luminarias (atributo ZONA y datos IEL); devuelve cuántas
(defun iel:zona-a-lums (ss zona / i e n)
  (setq n 0)
  (if ss
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (iel:es-lum e)
        (progn
          (iel:setatts e (list (cons "ZONA" zona)))
          (if (iel:es-iel e) (iel:dat-set e (list (cons "ZONA" zona))))
          (setq n (1+ n))))))
  n)
(defun c:IELAPAG (/ i tp k blk go p ang zona e s ss n otro)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq i (iel:dlg-lista "Tipo de apagador"
                         (mapcar '(lambda (x) (strcat (nth 1 (iel:tipo x)) "\t" (nth 3 (iel:tipo x)))) *iel-tipos-apag*)
                         "Cada apagador lleva su zona; las luminarias que controla toman la misma zona."))
  (if i
    (progn
      (setq tp (nth i *iel-tipos-apag*) k (iel:tipo tp))
      (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)) go T)
      (while go
        (setq p (getpoint (strcat "\n" (nth 1 k) ": punto de inserción <terminar>: ")))
        (if (null p)
          (setq go nil)
          (progn
            (setq p (iel:w p) ang (iel:pedir-rot p))
            ;; initget 128: acepta la palabra clave o cualquier clave de zona escrita
            (initget 128 "Igual")
            (setq zona (getkword (strcat "\nZona de apagado [Igual a otro apagador] <" (iel:zona-siguiente) ">: ")))
            (cond
              ((= zona "Igual")
               (setq s (entsel "\nSeleccione el otro apagador (escalera): "))
               (setq zona (if (and s (setq otro (cdr (assoc "ZONA" (iel:getatts (car s)))))) otro (iel:zona-siguiente))))
              ((null zona) (setq zona (iel:zona-siguiente)))
              (T (setq zona (strcase (iel:trim zona)))))
            (if (= zona "") (setq zona (iel:zona-siguiente)))
            (if (setq e (iel:insertar blk p ang (* (nth 4 k) (iel:fsimb)) (iel:capa-k "APA") (list (cons "ZONA" zona))))
              (progn
                (iel:dat-put e (list (cons "TIPO" tp) (cons "BLK" blk) (cons "ZONA" zona)))
                (princ (strcat "\nZona " zona ". Seleccione las luminarias que controla (Enter = ninguna / después): "))
                (setq ss (ssget '((0 . "INSERT"))))
                (setq n (iel:zona-a-lums ss zona))
                (princ (strcat "\n" (itoa n) " luminaria(s) en la zona " zona ".")))))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELDATOS - cambiar datos de varias salidas
;;; ---------------------------------------------------------------------------
(defun c:IELDATOS (/ ss i e k v n d)
  (iel:start '())
  (princ "\nSeleccione las salidas: ")
  (if (setq ss (ssget '((0 . "INSERT"))))
    (progn
      (iel:reconocer-ss ss)
      (initget "Potencia Tablero Circuito Zona Descripcion")
      (setq k (getkword "\n¿Qué dato cambia? [Potencia/Tablero/Circuito/Zona/Descripcion]: "))
      (cond
        ((= k "Potencia") (setq v (getreal "\nPotencia por salida (W o VA): ")) (if v (setq v (iel:num v)) (setq k nil)))
        ((= k "Tablero") (setq v (iel:pedir-tab (iel:tab-act))))
        ((= k "Circuito") (setq v (iel:trim (getstring "\nNúmero de circuito (Enter = quitar): "))))
        ((= k "Zona") (setq v (iel:trim (getstring T "\nZona de apagado: "))))
        ((= k "Descripcion") (setq v (getstring T "\nDescripción: "))))
      (setq n 0)
      (if k
        (repeat (setq i (sslength ss))
          (setq e (ssname ss (setq i (1- i))) d (iel:dat e))
          (if (and d (/= (iel:dat-v d "TIPO" "") "TABLERO"))
            (progn
              (iel:dat-set e (list (cons (cdr (assoc k '(("Potencia" . "W") ("Tablero" . "TAB") ("Circuito" . "CTO")
                                                          ("Zona" . "ZONA") ("Descripcion" . "DESC"))))
                                         v)))
              (if (= k "Zona") (iel:setatts e (list (cons "ZONA" v))))
              (if (member k '("Tablero" "Circuito")) (iel:etq-actualizar e))
              (setq n (1+ n))))))
      (princ (strcat "\n" (itoa n) " salida(s) actualizadas."))))
  (iel:end))

;;; IELETQ - vuelve a poner las etiquetas de circuito de todo el dibujo
(defun iel:etq-todas (/ ss i e n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (member (iel:cat-de (iel:dat e)) '("CON" "LUM" "FZA"))
        (progn (iel:etq-actualizar e) (setq n (1+ n))))))
  n)
(defun c:IELETQ (/ n)
  (iel:start '())
  (setq n (iel:etq-todas))
  (princ (strcat "\n" (itoa n) " etiqueta(s) de circuito actualizadas a " (rtos (iel:cfg "TXH" 2.0) 2 2) " mm."))
  (iel:end))

;;; ---- 40_documentacion.lsp ----
;;; ===========================================================================
;;;  RECONOCER PLANOS EXISTENTES, RESUMEN POR CIRCUITO Y SIMBOLOGÍA
;;;   IELRECONOCER  : da datos IEL a los bloques de un plano ya dibujado (Altillo 55)
;;;   IELRESUMEN    : salidas y carga por tablero y circuito (y CSV junto al DWG)
;;;   IELSIMBOLOGIA : cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN con lo que hay en el dibujo
;;; ===========================================================================

;;; «TB.15» -> ("TB" "15");  «TG.1,3» -> ("TG" "1,3");  «A3» -> ("A" "3");  si no parece circuito -> nil
(defun iel:parse-cto (s / s2 i c tab num ok)
  (setq s2 (strcase (iel:trim s)))
  (if (and (> (strlen s2) 1) (< (strlen s2) 12) (not (vl-string-search " " s2)))
    (progn
      (setq i 1 tab "" num "")
      (while (and (<= i (strlen s2)) (wcmatch (setq c (substr s2 i 1)) "@")) (setq tab (strcat tab c) i (1+ i)))
      (if (and (<= i (strlen s2)) (= (substr s2 i 1) ".")) (setq i (1+ i)))
      (setq num (substr s2 i) ok (and (> (strlen num) 0) (wcmatch (substr num 1 1) "#")))
      (setq i 1)
      (while (and ok (<= i (strlen num)))
        (if (not (wcmatch (substr num i 1) "#,`,,-")) (setq ok nil))
        (setq i (1+ i)))
      (if (and ok (> (strlen tab) 0) (< (strlen tab) 4)) (list tab num)))))
;; etiqueta de circuito de plano: el tablero empieza con T (TB.15, TG.1,3); FC.2, LJ03, A29 no cuentan
(defun iel:parse-etq (s / c)
  (if (and (setq c (iel:parse-cto s)) (> (strlen (car c)) 1) (= (substr (car c) 1 1) "T")) c))
;; punto donde se VE el símbolo: centro de su contorno (muchos bloques tienen el punto base lejos del dibujo)
(defun iel:pos-simbolo (e / o mn mx)
  (setq o (vlax-ename->vla-object e))
  (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list o 'mn 'mx)))
    (iel:2d (cdr (assoc 10 (entget e))))
    (progn
      (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
      (list (/ (+ (car mn) (car mx)) 2.0) (/ (+ (cadr mn) (cadr mx)) 2.0)))))
;; la etiqueta de circuito más cercana a e dentro de r: (punto texto ename) o nil
(defun iel:etq-cercana (e textos r / pc best d)
  (setq pc (iel:pos-simbolo e))
  (foreach x textos
    (if (< (setq d (distance pc (car x))) r) (setq r d best x)))
  best)
;; liga el texto de etiqueta con su símbolo y devuelve los datos ETQ
(defun iel:ligar-etq (e best)
  (entmod (append (entget (caddr best)) (list (list -3 (list "IEL_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
  (list (cons "ETQ" (cdr (assoc 5 (entget (caddr best)))))))

;; textos del modelo que parecen etiqueta de circuito: ((punto texto ename) ...)
(defun iel:textos-cto (/ ss i e d s r)
  (if (setq ss (ssget "_X" '((0 . "TEXT,MTEXT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (entget e))
      (setq s (if (= (cdr (assoc 0 d)) "MTEXT") (vla-get-textstring (vlax-ename->vla-object e)) (cdr (assoc 1 d))))
      (if (and (not (iel:etq-dueno e)) (iel:parse-etq (iel:limpiar-mtext s)))
        (setq r (cons (list (iel:2d (cdr (assoc 10 d))) (iel:limpiar-mtext s) e) r)))))
  r)
(defun iel:etq-dueno (t1 / x)
  (setq x (cdr (assoc "IEL_ETQ" (cdr (assoc -3 (entget t1 '("IEL_ETQ")))))))
  (cdr (assoc 1005 x)))
;; quita códigos de formato de MText ({\fArial|b0;TB.15} -> TB.15)
(defun iel:limpiar-mtext (s / p q)
  (setq s (vl-string-trim "{}" s))
  (while (and (= (substr s 1 1) "\\") (setq p (vl-string-search ";" s))) (setq s (substr s (+ p 2))))
  (while (setq q (vl-string-search "}" s)) (setq s (vl-string-subst "" "}" s)))
  (iel:trim s))

;; datos IEL para un bloque que todavía no los tiene; devuelve T si lo reconoció
(defun iel:reconocer-uno (e textos / n tp a d k pc best dmin r c w nom)
  (setq n (iel:blk-nombre e) tp (iel:tipo-de-bloque n) a (iel:getatts e))
  (if (and (not tp) (assoc "ZONA" a) (assoc "CTO" a)) (setq tp "LUM"))
  (if (and tp (not (iel:es-iel e)))
    (progn
      (setq d (list (cons "TIPO" tp) (cons "BLK" n)))
      (cond
        ((= tp "LUM")
         (setq w (iel:cfg (strcat "W:" n) (if (iel:lum n) (nth 3 (iel:lum n)) 10)))
         ;; manda la etiqueta TB.x del plano; el atributo CTO solo si no hay etiqueta cerca
         (setq best (iel:etq-cercana e textos (* 0.9 (iel:fsimb))))
         (setq c (if best (iel:parse-cto (cadr best)) (iel:parse-cto (cond ((cdr (assoc "CTO" a))) ("")))))
         (if (and c (not best) (= (strlen (car c)) 1)) (setq c (list (strcat "T" (car c)) (cadr c))))
         (setq d (append d (list (cons "NOMBRE" (cond ((cdr (assoc "NOMBRE" a))) (n))) (cons "ZONA" (cond ((cdr (assoc "ZONA" a))) ("")))
                                 (cons "W" (iel:num w)) (cons "POL" "1") (cons "TAB" (if c (car c) "")) (cons "CTO" (if c (cadr c) "")))))
         (if best (setq d (append d (iel:ligar-etq e best)))))
        ((= (nth 2 (iel:tipo tp)) "APA")
         (setq d (append d (list (cons "ZONA" (cond ((cdr (assoc "ZONA" a))) ("")))))))
        ((= tp "TABLERO")
         ;; solo los que tienen cerca su letrero TABLERO "B" (los de cuadros y detalles se ignoran)
         (setq pc (iel:pos-simbolo e) dmin (* 2.5 (iel:fsimb)) best nil)
         (foreach x (iel:textos-tablero)
           (if (< (setq r (distance pc (car x))) dmin) (setq dmin r best x)))
         (cond
           ((not best) (setq d nil))
           ;; el mismo tablero dibujado otra vez (diagrama, detalle): no se duplica
           ((member (setq nom (cadr best)) (mapcar 'car (iel:tableros))) (setq d nil))
           (T (setq d (append d (list (cons "NOMBRE" nom) (cons "SIS" (iel:cfg "SISTEMA" "1F-3H"))))))))
        ((nth 4 (iel:cat (nth 2 (iel:tipo tp))))
         ;; contacto / equipo: la etiqueta de circuito más cercana
         (setq k (iel:tipo tp) best (iel:etq-cercana e textos (* 0.9 (iel:fsimb))))
         (setq c (if best (iel:parse-cto (cadr best))))
         (setq d (append d (list (cons "W" (iel:num (iel:cfg (strcat "W:" tp) (nth 5 k)))) (cons "POL" (itoa (if (and c (vl-string-search "," (cadr c))) (max 2 (nth 6 k)) (nth 6 k))))
                                 (cons "TAB" (if c (car c) "")) (cons "CTO" (if c (cadr c) "")))))
         (if best (setq d (append d (iel:ligar-etq e best))))))
      (if d (progn (iel:dat-put e d) T)))))
;; letreros de tablero del modelo: ((punto clave) ...)  TABLERO "B" -> TB
(defun iel:textos-tablero (/ ss i e d s r c)
  (if (not *iel-txtab*)
    (progn
      (if (setq ss (ssget "_X" '((0 . "TEXT,MTEXT") (410 . "Model"))))
        (repeat (setq i (sslength ss))
          (setq e (ssname ss (setq i (1- i))) d (entget e))
          (setq s (strcase (iel:limpiar-mtext (if (= (cdr (assoc 0 d)) "MTEXT") (vla-get-textstring (vlax-ename->vla-object e)) (cdr (assoc 1 d))))))
          (if (wcmatch s "TABLERO *")
            (progn
              (setq c (iel:trim (vl-string-trim "\" '" (substr s 9))))
              (if (and (> (strlen c) 0) (< (strlen c) 4))
                (setq r (cons (list (iel:2d (cdr (assoc 10 d))) (if (= (strlen c) 1) (strcat "T" c) c)) r)))))))
      (setq *iel-txtab* (if r r (list nil)))))
  (vl-remove nil *iel-txtab*))
(defun iel:reconocer-ss (ss / i n textos)
  (setq n 0 textos (iel:textos-cto) *iel-txtab* nil)
  (if ss
    (repeat (setq i (sslength ss))
      (if (iel:reconocer-uno (ssname ss (setq i (1- i))) textos) (setq n (1+ n)))))
  n)

(defun c:IELRECONOCER (/ ss n)
  (iel:start '())
  (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
  (princ "\nSeleccione los símbolos a reconocer (Enter = todo el modelo): ")
  (setq ss (ssget '((0 . "INSERT"))))
  (if (not ss) (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model")))))
  (setq n (iel:reconocer-ss ss))
  (princ (strcat "\n" (itoa n) " símbolo(s) reconocidos y con datos IEL. Revise potencias con IELRESUMEN y cámbielas con IELDATOS."))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Salidas del dibujo con su información: ((ename datos) ...)
;;; ---------------------------------------------------------------------------
(defun iel:salidas (/ ss i e d r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (iel:dat e))
      (setq r (cons (list e d) r))))
  r)
(defun iel:desc-salida (d / tp)
  (setq tp (iel:dat-v d "TIPO" ""))
  (cond ((= tp "LUM") (strcat "Luminaria " (iel:dat-v d "NOMBRE" (iel:dat-v d "BLK" ""))))
        ((and (= tp "EQUIPO") (iel:dat-v d "DESC" nil)))
        ((iel:tipo tp) (nth 1 (iel:tipo tp)))
        (T tp)))
(defun iel:num-cto (s) (if (wcmatch s "#*") (atoi s) 9999))

;;; ---------------------------------------------------------------------------
;;;  IELRESUMEN
;;; ---------------------------------------------------------------------------
(defun iel:resumen-filas (/ l grupos k g w filas tabs)
  ;; agrupa por tablero y circuito las salidas con carga
  (foreach x (iel:salidas)
    (if (member (iel:cat-de (cadr x)) '("CON" "LUM" "FZA"))
      (progn
        (setq k (list (iel:dat-v (cadr x) "TAB" "") (iel:dat-v (cadr x) "CTO" "")))
        (if (setq g (assoc k grupos))
          (setq grupos (subst (cons k (cons (cadr x) (cdr g))) g grupos))
          (setq grupos (cons (list k (cadr x)) grupos))))))
  (setq grupos (vl-sort grupos '(lambda (a b) (if (= (car (car a)) (car (car b)))
                                               (< (iel:num-cto (cadr (car a))) (iel:num-cto (cadr (car b))))
                                               (< (car (car a)) (car (car b)))))))
  (foreach g grupos
    (setq w 0.0 l nil)
    (foreach d (cdr g)
      (setq w (+ w (iel:dat-num d "W" 0.0)))
      (setq k (iel:desc-salida d))
      (setq l (if (assoc k l) (subst (cons k (1+ (cdr (assoc k l)))) (assoc k l) l) (cons (cons k 1) l))))
    (setq filas (cons (list (car (car g)) (cadr (car g)) (length (cdr g)) w
                            (iel:join (mapcar '(lambda (x) (strcat (itoa (cdr x)) " " (car x))) (reverse l)) ", "))
                      filas)))
  (reverse filas))

(defun c:IELRESUMEN (/ filas items tot sin f fh)
  (iel:start '())
  (setq filas (iel:resumen-filas) tot 0.0 sin 0)
  (foreach r filas
    (setq tot (+ tot (nth 3 r)))
    (if (= (nth 1 r) "") (setq sin (+ sin (nth 2 r)))))
  (setq items (mapcar '(lambda (r) (strcat (if (= (nth 0 r) "") "(sin tablero)" (nth 0 r)) "\t"
                                           (if (= (nth 1 r) "") "sin circuito" (nth 1 r)) "\t"
                                           (itoa (nth 2 r)) "\t" (iel:num (nth 3 r)) " W\t" (nth 4 r)))
                      filas))
  (if (null filas)
    (alert "No hay salidas IEL en el dibujo. Use IELSALIDA / IELLUM, o IELRECONOCER en un plano ya dibujado.")
    (progn
      (if (and (iel:dlg-lista "Resumen por tablero y circuito   (tablero, circuito, salidas, carga, detalle)" items
                              (strcat "Carga total " (iel:num tot) " W.  Salidas sin circuito: " (itoa sin)
                                      ".  Aceptar guarda un CSV junto al dibujo."))
               (= (getvar "DWGTITLED") 1)
               (setq f (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")) "_circuitos.csv"))
               (setq fh (iel:open f "w")))
        (progn
          (write-line "Tablero,Circuito,Salidas,Carga W,Detalle" fh)
          (foreach r filas
            (write-line (strcat (nth 0 r) "," (nth 1 r) "," (itoa (nth 2 r)) "," (iel:num (nth 3 r)) ",\"" (nth 4 r) "\"") fh))
          (close fh)
          (princ (strcat "\nResumen guardado en " f))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELSIMBOLOGIA
;;; ---------------------------------------------------------------------------
(defun iel:ajustar-en (obj c w h / mn mx bw bh f cc)
  (vla-getboundingbox obj 'mn 'mx)
  (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
  (setq bw (- (car mx) (car mn)) bh (- (cadr mx) (cadr mn)))
  (setq f (min (if (> bw 0) (/ w bw) 1.0) (if (> bh 0) (/ h bh) 1.0)))
  (setq cc (iel:mid mn mx))
  (vla-scaleentity obj (vlax-3d-point cc) f)
  (vla-move obj (vlax-3d-point cc) (vlax-3d-point (iel:3d c))))

(defun c:IELSIMBOLOGIA (/ cats k pl filas key x p fe rh lay x0 y e)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Alumbrado Contactos Fuerza Todo")
  (setq pl (getkword "\n¿Simbología de qué plano? [Alumbrado/Contactos/Fuerza/Todo] <Todo>: "))
  (setq cats (cond ((= pl "Alumbrado") '("LUM" "APA" "CAJ" "TAB"))
                   ((= pl "Contactos") '("CON" "VYD" "CAJ" "TAB"))
                   ((= pl "Fuerza") '("FZA" "TAB" "TIE"))
                   (T '("LUM" "APA" "CON" "FZA" "VYD" "CAJ" "TIE" "TAB"))))
  ;; filas: ((categoría clave descripción bloque escala cantidad) ...)
  (foreach s (iel:salidas)
    (setq x (cadr s) k (iel:cat-de x))
    (if (= (iel:dat-v x "TIPO" "") "TABLERO") (setq k "TAB"))
    (if (member k cats)
      (progn
        (setq key (if (= k "LUM") (strcat "LUM:" (iel:dat-v x "BLK" "")) (iel:dat-v x "TIPO" "")))
        (if (setq e (assoc key filas))
          (setq filas (subst (append (reverse (cdr (reverse e))) (list (1+ (last e)))) e filas))
          (setq filas (cons (list key k (iel:desc-salida x) (iel:blk-nombre (car s))
                                  (abs (cdr (assoc 41 (entget (car s))))) 1)
                            filas))))))
  (setq filas (vl-sort filas '(lambda (a b) (if (= (cadr a) (cadr b)) (< (caddr a) (caddr b))
                                              (< (iel:pos (cadr a) cats) (iel:pos (cadr b) cats))))))
  (if (null filas)
    (alert "No hay símbolos IEL de ese tipo en el dibujo.")
    (if (setq p (getpoint "\nEsquina superior izquierda del cuadro de simbología: "))
      (progn
        (setq p (iel:w p) fe (iel:fe) rh (* 7.0 fe) lay (iel:capa-k "TABLA") x0 (car p) y (cadr p))
        (iel:rect (list x0 y) (list (+ x0 (* 120 fe)) (- y (* 8 fe))) lay)
        (iel:txt (list (+ x0 (* 60 fe)) (- y (* 4 fe))) (* 1.2 (iel:txh)) 0.0
                 (strcat "SIMBOLOGÍA" (cond ((= pl "Alumbrado") " DE ALUMBRADO") ((= pl "Contactos") " DE CONTACTOS")
                                            ((= pl "Fuerza") " DE FUERZA") (T "")))
                 lay "MC")
        (setq y (- y (* 8 fe)))
        (iel:rect (list x0 y) (list (+ x0 (* 120 fe)) (- y (* 6 fe))) lay)
        (iel:txt (list (+ x0 (* 11 fe)) (- y (* 3 fe))) (* 0.8 (iel:txh)) 0.0 "SÍMBOLO" lay "MC")
        (iel:txt (list (+ x0 (* 30 fe)) (- y (* 3 fe))) (* 0.8 (iel:txh)) 0.0 "CANTIDAD" lay "MC")
        (iel:txt (list (+ x0 (* 40 fe)) (- y (* 3 fe))) (* 0.8 (iel:txh)) 0.0 "DESCRIPCIÓN" lay "ML")
        (setq y (- y (* 6 fe)))
        (foreach r filas
          (iel:rect (list x0 y) (list (+ x0 (* 120 fe)) (- y rh)) lay)
          (iel:ln (list (+ x0 (* 22 fe)) (+ y (* 6 fe))) (list (+ x0 (* 22 fe)) (- y rh)) lay)
          (iel:ln (list (+ x0 (* 38 fe)) (+ y (* 6 fe))) (list (+ x0 (* 38 fe)) (- y rh)) lay)
          (if (setq e (iel:insertar (nth 3 r) (list (+ x0 (* 11 fe)) (- y (/ rh 2))) 0.0 (nth 4 r) lay
                                    (list (cons "NOMBRE" (if (= (cadr r) "LUM") (nth 3 r) "")) '("ZONA" . "") '("CTO" . ""))))
            (iel:ajustar-en (vlax-ename->vla-object e) (list (+ x0 (* 11 fe)) (- y (/ rh 2))) (* 18 fe) (* 5.5 fe)))
          (iel:txt (list (+ x0 (* 30 fe)) (- y (/ rh 2))) (* 0.85 (iel:txh)) 0.0 (itoa (last r)) lay "MC")
          (iel:txt (list (+ x0 (* 40 fe)) (- y (/ rh 2))) (* 0.85 (iel:txh)) 0.0 (strcase (nth 2 r)) lay "ML")
          (setq y (- y rh))))))
  (iel:end))

;;; ---- cuadros de diálogo DCL (embebidos) ----
(setq *iel-dcl* (list
  "// IEL - cuadros de diálogo (se escriben a un archivo temporal al cargar IEL.lsp)"
  "ielbtn : button { fixed_width = true; width = 36; }"
  ""
  "iel_main : dialog {"
  "  label = \"IEL - Instalaciones Eléctricas en Baja Tensión\";"
  "  : row {"
  "    : column {"
  "      : boxed_column { label = \"Proyecto\";"
  "        : ielbtn { key = \"IELCONFIG\";   label = \"Configurar proyecto...\"; }"
  "        : ielbtn { key = \"IELCAPAS\";    label = \"Crear capas y estilos\"; }"
  "        : ielbtn { key = \"IELBIBLIO\";   label = \"Biblioteca de símbolos...\"; }"
  "        : ielbtn { key = \"IELRECONOCER\"; label = \"Reconocer plano ya dibujado\"; }"
  "        : ielbtn { key = \"IELBARRA\";    label = \"Agregar menú IEL a la barra\"; }"
  "      }"
  "      : boxed_column { label = \"Dibujar\";"
  "        : ielbtn { key = \"IELTABLERO\";  label = \"Tablero / centro de carga...\"; }"
  "        : ielbtn { key = \"IELLUM\";      label = \"Luminarias...\"; }"
  "        : ielbtn { key = \"IELAPAG\";     label = \"Apagadores y zonas...\"; }"
  "        : ielbtn { key = \"IELSALIDA\";   label = \"Contactos y salidas...\"; }"
  "      }"
  "    }"
  "    : column {"
  "      : boxed_column { label = \"Datos\";"
  "        : ielbtn { key = \"IELDATOS\";    label = \"Cambiar datos de salidas...\"; }"
  "        : ielbtn { key = \"IELETQ\";      label = \"Actualizar etiquetas de circuito\"; }"
  "        : ielbtn { key = \"IELRESUMEN\";  label = \"Resumen por tablero y circuito\"; }"
  "      }"
  "      : boxed_column { label = \"Documentación\";"
  "        : ielbtn { key = \"IELSIMBOLOGIA\"; label = \"Cuadro de simbología\"; }"
  "      }"
  "      : boxed_column { label = \"Próximas etapas\";"
  "        : text { label = \"2: circuitos automáticos, balanceo, cuadro de cargas\"; }"
  "        : text { label = \"3: cálculo NOM (calibre, ITM, caída, tierra)\"; }"
  "        : text { label = \"4: canalización y cédula de cableado\"; }"
  "      }"
  "      : ielbtn { key = \"IELAYUDA\"; label = \"Ayuda\"; }"
  "    }"
  "  }"
  "  : text { key = \"info1\"; width = 70; }"
  "  : text { key = \"info2\"; width = 70; }"
  "  : text { key = \"info3\"; width = 70; }"
  "  cancel_button;"
  "}"
  ""
  "iel_cfg : dialog {"
  "  label = \"IEL - Configurar proyecto\";"
  "  width = 90;"
  "  : row {"
  "    : boxed_column { label = \"Dibujo\";"
  "      : popup_list { key = \"esc\"; label = \"Escala del plano 1:\"; width = 30; }"
  "      : popup_list { key = \"uni\"; label = \"Unidades de dibujo\"; width = 30; }"
  "      : edit_box { key = \"txh\"; label = \"Altura de texto (mm de papel)\"; edit_width = 6; }"
  "      : edit_box { key = \"fsimb\"; label = \"Factor de tamaño de símbolos\"; edit_width = 6; }"
  "      : edit_box { key = \"sepcto\"; label = \"Separador del circuito (TB.15)\"; edit_width = 3; }"
  "      : toggle { key = \"rgb\"; label = \"Capas en True Color (RGB)\"; }"
  "    }"
  "    : boxed_column { label = \"Alimentación\";"
  "      : text { label = \"Sistema por omisión\"; }"
  "      : popup_list { key = \"sis\"; width = 36; fixed_width = true; }"
  "      : edit_box { key = \"vfn\"; label = \"Tensión fase-neutro (V)\"; edit_width = 6; }"
  "      : edit_box { key = \"vff\"; label = \"Tensión entre fases (V)\"; edit_width = 6; }"
  "    }"
  "  }"
  "  : boxed_column { label = \"Datos del proyecto (cajetín y memoria)\";"
  "    : edit_box { key = \"PROY\"; label = \"Proyecto\"; edit_width = 50; }"
  "    : edit_box { key = \"UBIC\"; label = \"Ubicación\"; edit_width = 50; }"
  "    : edit_box { key = \"PROP\"; label = \"Propietario\"; edit_width = 50; }"
  "    : edit_box { key = \"DISENO\"; label = \"Diseñó\"; edit_width = 50; }"
  "  }"
  "  ok_cancel;"
  "}"
  ""
  "iel_lista : dialog {"
  "  label = \"IEL\";"
  "  : text { key = \"tit\"; width = 70; }"
  "  : list_box { key = \"lst\"; height = 20; width = 100; tabs = \"10 22 30 42\"; }"
  "  : text { key = \"info\"; width = 90; }"
  "  ok_cancel;"
  "}"
  ""
  "iel_bib : dialog {"
  "  label = \"IEL - Biblioteca de símbolos\";"
  "  : text { key = \"file\"; width = 80; }"
  "  : list_box { key = \"lst\"; label = \"Bloques de la biblioteca\"; height = 20; width = 50; }"
  "  : row {"
  "    : button { key = \"otra\"; label = \"Elegir otra biblioteca (DWG)...\"; }"
  "    : button { key = \"ins\"; label = \"Insertar el bloque\"; }"
  "    cancel_button;"
  "  }"
  "}"))

;;; ---- 70_interfaz.lsp ----
;;; ===========================================================================
;;;  INTERFAZ: CUADROS DE DIÁLOGO, CONFIGURACIÓN, CAPAS, BIBLIOTECA, MENÚ, AYUDA
;;; ===========================================================================
(defun iel:dcl-id (/ fh)
  (if (or (not *iel-dcl-file*) (not (findfile *iel-dcl-file*)))
    (progn
      (setq *iel-dcl-file* (vl-filename-mktemp "iel" nil ".dcl"))
      (setq fh (open *iel-dcl-file* "w"))
      (foreach l *iel-dcl* (write-line l fh))
      (close fh)))
  (load_dialog *iel-dcl-file*))
(defun iel:fill (k l) (start_list k) (mapcar 'add_list l) (end_list))

;; lista para escoger; devuelve el índice o nil
(defun iel:dlg-lista (tit items info / id r)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_lista" id)) (exit))
  (set_tile "tit" tit)
  (set_tile "info" (if info info ""))
  (iel:fill "lst" items)
  (set_tile "lst" "0")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (atoi $value)) (done_dialog 1)))")
  (action_tile "accept" "(setq r (atoi (get_tile \"lst\"))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  r)

;;; ---------------------------------------------------------------------------
;;;  IELCONFIG
;;; ---------------------------------------------------------------------------
(setq *iel-escalas* '("20" "25" "50" "75" "100" "125" "150" "200"))
(setq *iel-cfg-txt* '("PROY" "UBIC" "PROP" "DISENO"))
(defun iel:dlg-cfg (/ id ok)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_cfg" id)) (exit))
  (iel:fill "esc" *iel-escalas*)
  (set_tile "esc" (itoa (cond ((iel:pos (itoa (fix (iel:esc))) *iel-escalas*)) (3))))
  (iel:fill "uni" '("Metros" "Milímetros"))
  (set_tile "uni" (if (= (iel:cfg "UNI" "m") "mm") "1" "0"))
  (set_tile "txh" (rtos (iel:cfg "TXH" 2.0) 2 2))
  (set_tile "fsimb" (rtos (iel:cfg "FSIMB" 1.0) 2 2))
  (set_tile "sepcto" (iel:cfg "SEPCTO" "."))
  (set_tile "rgb" (if (iel:cfg "RGB" T) "1" "0"))
  (iel:fill "sis" (mapcar 'cadr *iel-sistemas*))
  (set_tile "sis" (itoa (cond ((iel:pos (iel:cfg "SISTEMA" "1F-3H") (mapcar 'car *iel-sistemas*))) (1))))
  (set_tile "vfn" (rtos (iel:cfg "VFN" 127.0) 2 0))
  (set_tile "vff" (rtos (iel:cfg "VFF" 220.0) 2 0))
  (foreach k *iel-cfg-txt* (set_tile k (iel:cfg k "")))
  (action_tile "accept"
    (strcat "(progn"
            " (iel:setcfg \"ESC\" (atof (nth (atoi (get_tile \"esc\")) *iel-escalas*)))"
            " (iel:setcfg \"UNI\" (if (= (get_tile \"uni\") \"1\") \"mm\" \"m\"))"
            " (iel:setcfg \"TXH\" (max 1.0 (atof (get_tile \"txh\"))))"
            " (iel:setcfg \"FSIMB\" (max 0.1 (atof (get_tile \"fsimb\"))))"
            " (iel:setcfg \"SEPCTO\" (get_tile \"sepcto\"))"
            " (iel:setcfg \"RGB\" (= (get_tile \"rgb\") \"1\"))"
            " (iel:setcfg \"SISTEMA\" (car (nth (atoi (get_tile \"sis\")) *iel-sistemas*)))"
            " (iel:setcfg \"VFN\" (atof (get_tile \"vfn\")))"
            " (iel:setcfg \"VFF\" (atof (get_tile \"vff\")))"
            " (foreach k *iel-cfg-txt* (iel:setcfg k (get_tile k)))"
            " (setq ok T) (done_dialog 1))"))
  (start_dialog)
  (unload_dialog id)
  ok)
(defun c:IELCONFIG (/ h0)
  (iel:start '())
  (setq h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m")))
  (if (iel:dlg-cfg)
    (progn
      (iel:escala-vars)
      ;; si cambió la altura de texto o la escala, las etiquetas de circuito se ajustan solas
      (if (not (equal h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m"))))
        (princ (strcat "\n" (itoa (iel:etq-todas)) " etiqueta(s) de circuito ajustadas a " (rtos (iel:cfg "TXH" 2.0) 2 2) " mm.")))
      (princ (strcat "\nConfiguración guardada en el dibujo. Escala 1:" (itoa (fix (iel:esc)))
                     ", sistema " (iel:cfg "SISTEMA" "1F-3H") " " (iel:num (iel:cfg "VFF" 220.0)) "/"
                     (iel:num (iel:cfg "VFN" 127.0)) " V."))))
  (iel:end))

;;; IELCAPAS - crea todas las capas y estilos
(defun c:IELCAPAS ()
  (iel:start '())
  (foreach c *iel-capas* (iel:capa-k (car c)))
  (iel:escala-vars)
  (princ (strcat "\n" (itoa (length *iel-capas*)) " capas IE-, estilos IEL_TXT / IEL_TIT listos. LTSCALE="
                 (rtos (getvar "LTSCALE") 2 4)))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELBIBLIO - biblioteca de símbolos
;;; ---------------------------------------------------------------------------
(defun iel:dlg-bib (f blks / id r)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_bib" id)) (exit))
  (set_tile "file" f)
  (iel:fill "lst" blks)
  (set_tile "lst" "0")
  (action_tile "otra" "(setq r (list \"OTRA\")) (done_dialog 2)")
  (action_tile "ins" "(setq r (list \"INS\" (nth (atoi (get_tile \"lst\")) blks))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  r)
(defun c:IELBIBLIO (/ f blks res sel)
  (iel:start '("ATTREQ"))
  (setq f (cond ((iel:bib-archivo)) ((iel:bib-preparar))))
  (if (not f)
    (setq f (getfiled "Seleccione su biblioteca de bloques eléctricos (DWG)" "" "dwg" 0)))
  (if f
    (progn
      (if (setq blks (iel:bib-bloques f))
        (progn
          (setq res (iel:dlg-bib f blks))
          (cond
            ((= (car res) "OTRA")
             (if (setq f (getfiled "Seleccione su biblioteca de bloques eléctricos (DWG)" "" "dwg" 0))
               (progn (iel:reg-put "BIBDWG" f) (princ (strcat "\nBiblioteca: " f)))))
            ((= (car res) "INS")
             (setq sel (cadr res))
             (if (iel:bib-importar (list sel))
               (progn
                 (setvar "ATTREQ" 0)
                 (princ (strcat "\nInsertando " sel " a escala " (rtos (iel:fsimb) 2 3)))
                 (command "_.-INSERT" sel "_S" (iel:fsimb))
                 (while (> (getvar "CMDACTIVE") 0) (command pause)))))))
        (princ "\nLa biblioteca no contiene bloques o no se pudo leer."))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Menú desplegable
;;; ---------------------------------------------------------------------------
(setq *iel-menu*
  '(("&Menú principal IEL..." "IEL") ("--")
    ("&Proyecto" (("&Configurar proyecto..." "IELCONFIG") ("Crear &capas y estilos" "IELCAPAS")
                  ("&Biblioteca de símbolos..." "IELBIBLIO") ("&Reconocer plano ya dibujado" "IELRECONOCER")))
    ("--")
    ("&Tablero / centro de carga" "IELTABLERO") ("&Luminarias" "IELLUM") ("&Apagadores y zonas" "IELAPAG")
    ("Contactos y &salidas" "IELSALIDA") ("--")
    ("Cambiar &datos de salidas" "IELDATOS") ("Actualizar &etiquetas de circuito" "IELETQ")
    ("Res&umen por tablero y circuito" "IELRESUMEN") ("--")
    ("Cuadro de &simbología" "IELSIMBOLOGIA") ("--") ("Ayuda" "IELAYUDA")))
(defun iel:menu-llenar (pm l / r sm)
  (setq r 0)
  (foreach it l
    (cond
      ((= (car it) "--") (vla-addseparator pm r))
      ((listp (cadr it))
       (setq sm (vla-addsubmenu pm r (car it)))
       (iel:menu-llenar sm (cadr it)))
      (T (vla-addmenuitem pm r (car it) (strcat "\003\003" (cadr it) " "))))
    (setq r (1+ r))))
(defun iel:menu-construir (barra / mg menus pm r)
  (setq mg (vla-item (vla-get-menugroups *iel-acad*) 0))
  (setq menus (vla-get-menus mg))
  (setq r (vl-catch-all-apply 'vla-item (list menus "IEL Eléctricas")))
  (if (vl-catch-all-error-p r)
    (setq pm (vla-add menus "IEL Eléctricas"))
    (progn
      (setq pm r)
      (while (and (> (vla-get-count pm) 0)
                  (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-delete (list (vla-item pm 0)))))))))
  (iel:menu-llenar pm *iel-menu*)
  (if (and barra (= (vla-get-onmenubar pm) :vlax-false))
    (vla-insertinmenubar pm (vla-get-count (vla-get-menubar *iel-acad*))))
  (iel:reg-put "MENUVER" *iel-ver*)
  pm)
(defun c:IELBARRA ()
  (iel:menu-construir T)
  (setvar "MENUBAR" 1)
  (princ "\nMenú \"IEL Eléctricas\" en la barra de menús.")
  (princ))
(defun iel:menu-al-cargar ()
  (if (/= (iel:reg-get "MENUVER" "") *iel-ver*)
    (progn
      (vl-catch-all-apply 'iel:menu-construir (list T))
      (if (= (getvar "MENUBAR") 0) (setvar "MENUBAR" 1)))))

;;; ---------------------------------------------------------------------------
;;;  Comando principal IEL y ayuda
;;; ---------------------------------------------------------------------------
(defun c:IEL (/ id cmd)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_main" id)) (exit))
  (foreach b '("IELCONFIG" "IELCAPAS" "IELBIBLIO" "IELRECONOCER" "IELBARRA" "IELTABLERO" "IELLUM" "IELAPAG"
               "IELSALIDA" "IELDATOS" "IELETQ" "IELRESUMEN" "IELSIMBOLOGIA" "IELAYUDA")
    (action_tile b (strcat "(setq cmd \"" b "\") (done_dialog 2)")))
  (set_tile "info1" (strcat "Escala 1:" (itoa (fix (iel:esc))) "   Unidades: " (if (= (iel:cfg "UNI" "m") "mm") "mm" "metros")
                            "   Sistema: " (iel:cfg "SISTEMA" "1F-3H")))
  (set_tile "info2" (strcat "Proyecto: " (iel:cfg "PROY" "(sin configurar)") "   Tablero activo: " (iel:tab-act)))
  (set_tile "info3" (strcat "IEL v" *iel-ver* "  -  AutoCAD " (substr (getvar "ACADVER") 1 4)
                            "   Biblioteca: " (cond ((iel:bib-archivo)) ("(símbolos de respaldo)"))))
  (start_dialog)
  (unload_dialog id)
  (if cmd (eval (list (read (strcat "C:" cmd)))))
  (princ))

(defun c:IELAYUDA ()
  (textscr)
  (foreach l
    '("IEL v0.1 - Instalaciones eléctricas en baja tensión (etapa 1)"
      ""
      " IELCONFIG      Escala, unidades, altura de texto, sistema y tensiones, datos del proyecto."
      " IELCAPAS       Crea las capas IE- y los estilos de texto."
      " IELBIBLIO      Biblioteca de símbolos (IEL-Simbolos.dwg, con sus bloques) o una propia."
      " IELRECONOCER   Da datos IEL a un plano ya dibujado: luminarias (NOMBRE/ZONA/CTO),"
      "                apagadores (ZONA), contactos (toma el texto TB.15 más cercano) y tableros."
      " IELTABLERO     Tablero con clave (TA, TB...), sistema y de qué tablero se alimenta."
      " IELLUM         Luminarias: tipo, W, tablero, circuito y zona de apagado."
      " IELAPAG        Apagadores: zona (o Igual a otro, para escalera) y las luminarias que controla."
      " IELSALIDA      Contactos, 220 V, equipos, voz y datos, cajas, varilla de tierra."
      " IELDATOS       Cambia potencia, tablero, circuito, zona o descripción de varias salidas."
      " IELETQ         Vuelve a escribir las etiquetas de circuito (TB.15) de todo el dibujo."
      " IELRESUMEN     Salidas y W por tablero y circuito; guarda <dibujo>_circuitos.csv."
      " IELSIMBOLOGIA  Cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN de alumbrado, contactos o fuerza."
      "")
    (princ (strcat "\n" l)))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  Al cargar
;;; ---------------------------------------------------------------------------
(vl-catch-all-apply 'iel:menu-al-cargar nil)
(princ (strcat "\nIEL v" *iel-ver* " cargado. Escriba IEL para el menú principal."))
(princ)
