;;; ---- 00_core.lsp ----
;;; ===========================================================================
;;;  IEL - Instalaciones Eléctricas en Baja Tensión (habitacional) para AutoCAD 2017-2027
;;;  Archivo: IEL.lsp  (generado a partir de /src con tools/build.py)
;;;  Comando principal: IEL
;;;  Hermano de IHS: misma estructura (núcleo, datos, símbolos, interfaz) con prefijo iel:
;;; ===========================================================================
(vl-load-com)
(setq *iel-ver* "0.6.1")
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
  (setq *iel-paso* nil *iel-anot-listo* nil)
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
  ;; textos del plano anotativos (ver 60_anot.lsp); los cuadros no
  (if (and iel:anot-capa-p (iel:anot-capa-p lay)) (vl-catch-all-apply 'iel:anot-texto (list (entlast))))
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
  (if (/= (iel:cfg "RESPVER" 1) *iel-resp-ver*) (vl-catch-all-apply 'iel:respaldo-actualizar nil))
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
    ("CANL"  "IE-CANLZ-LOSA"      150 "Continuous" -3 "Canalización por losa"              (0 120 230))
    ("CANP"  "IE-CANLZ-PISO"      150 "DASHED"     -3 "Canalización por piso"              (0 120 230))
    ("CANT"  "IE-CANLZ-TEXT"      7   "Continuous" -3 "Circuitos y cables de canalizaciones" nil)
    ("CANS"  "IE-CANLZ-SIMB"      150 "Continuous" -3 "Tubería que sube o baja entre plantas" (0 120 230))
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
    ("TAB" "Tableros"             "TAB" nil    nil)
    ("CAN" "Canalizaciones"       "CANS" nil   nil)))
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
    ("MINISPLIT" "Minisplit (unidad condensadora)"        "FZA" "IEL_F_MINISPLIT"    1.0  1100 2 "IEL_F_MINISPLIT")
    ("SUBE"    "Tubería que sube"                         "CAN" "IEL_F_SUBE"         1.0     0 0 "IEL_F_SUBE")
    ("BAJA"    "Tubería que baja"                         "CAN" "IEL_F_BAJA"         1.0     0 0 "IEL_F_BAJA")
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
;;; Primitivas: (L x1 y1 x2 y2) (C x y r) (A x y r a1 a2) (P cerrado ((x y)...)) (T x y h txt) (D x y r) punto relleno
;;;             (W x1 y1 x2 y2 ancho) punta de flecha: ancho en el primer punto, 0 en el segundo
;;; Atributos:  (TAG valor x y h)
(setq *iel-respaldo*
  (list
   (list "IEL_F_CONT"   '((C 0 0 0.1875) (L -0.1875 0.06249 0.1875 0.06249) (L -0.1875 -0.06249 0.1875 -0.06249)) nil)
   (list "IEL_F_GFCI"   '((C 0 0 0.1875) (L -0.1875 0.06249 0.1875 0.06249) (L -0.1875 -0.06249 0.1875 -0.06249) (T 0.4166 0 0.125 "GFCI")) nil)
   (list "IEL_F_C220"   '((C 0 0 0.1876) (C 0 0 0.1194) (L -0.1876 0.05115 0.1876 0.05115) (L -0.1876 -0.05115 0.1876 -0.05115)) nil)
   (list "IEL_F_PERS"   '((C 0 0 0.1875) (L -0.1875 0 0.1875 0) (T 0 0.3125 0.125 "P")) nil)
   ;; v3: apagadores y luminarias del mismo tamaño (círculo r 0.1875 = 5 mm de diámetro en el plano)
   (list "IEL_F_APAG1"  '((C 0 0 0.1875) (L -0.094 -0.162 0.094 0.162) (D 0.068 -0.068 0.04) (D -0.068 0.068 0.04))
         '(("ZONA" "" 0.24 0.03 0.15)))
   (list "IEL_F_APAG3"  '((C 0 0 0.1875) (L 0 0 -0.1624 0.0938) (L 0 0 0.1624 0.0938) (L 0 0 0 -0.1875)
                          (D 0 0.095 0.035) (D 0.082 -0.047 0.035) (D -0.082 -0.047 0.035))
         '(("ZONA" "" 0.24 0.03 0.15)))
   (list "IEL_F_APAG4"  '((C 0 0 0.1875) (L 0 0.1875 0 -0.1875) (L -0.1875 0 0.1875 0)
                          (D -0.077 0.077 0.033) (D 0.077 0.077 0.033) (D -0.077 -0.077 0.033) (D 0.077 -0.077 0.033))
         '(("ZONA" "" 0.24 0.03 0.15)))
   (list "IEL_F_CVENT"  '((C 0 0 0.1875) (T 0 0 0.14 "CV")) '(("ZONA" "" 0.24 0.03 0.15)))
   (list "IEL_F_FOTOC"  '((C 0 0 0.1875) (L -0.1326 -0.1326 0.1326 0.1326) (L 0.06 0.2 0.17 0.31) (L 0.2 0.06 0.31 0.17)
                          (W 0.12 0.26 0.06 0.2 0.05) (W 0.26 0.12 0.2 0.06 0.05)) nil)
   (list "IEL_F_LUM"    '((C 0 0 0.1875) (L -0.1326 -0.1326 0.1326 0.1326) (L -0.1326 0.1326 0.1326 -0.1326))
         '(("NOMBRE" "" 0.24 0.17 0.12) ("ZONA" "" 0.24 -0.03 0.15) ("CTO" "" 0.24 -0.23 0.15)))
   (list "IEL_F_MINISPLIT" '((P T ((-0.3 -0.2) (0.3 -0.2) (0.3 0.2) (-0.3 0.2))) (C 0.1 0 0.15)
                             (L -0.006 -0.106 0.206 0.106) (L -0.006 0.106 0.206 -0.106) (T -0.17 0 0.1 "MS")) nil)
   (list "IEL_F_SUBE"   '((C 0 0 0.12) (D 0 0 0.045) (L 0.0855 0.0855 0.375 0.375) (W 0.375 0.375 0.495 0.495 0.105)) nil)
   (list "IEL_F_BAJA"   '((C 0 0 0.12) (D 0 0 0.045) (L 0.495 0.495 0.2055 0.2055) (W 0.2055 0.2055 0.0855 0.0855 0.105)) nil)
   (list "IEL_F_EQUIPO" '((P T ((-0.1875 -0.1875) (0.1875 -0.1875) (0.1875 0.1875) (-0.1875 0.1875))) (T 0 0 0.1562 "E")) nil)
   (list "IEL_F_VYD"    '((C 0 0 0.1875) (L -0.1875 0 0.1875 0) (T 0 0.09375 0.1125 "D")) nil)
   (list "IEL_F_CAJA"   '((P T ((-0.09 -0.09) (0.09 -0.09) (0.09 0.09) (-0.09 0.09))) (C 0 0 0.045)) nil)
   (list "IEL_F_ISEG"   '((P T ((-0.12 -0.15) (0.12 -0.15) (0.12 0.15) (-0.12 0.15))) (L -0.12 -0.15 0.12 0.15)) nil)
   (list "IEL_F_VARILLA" '((L 0 0 0.45 0) (L 0.45 -0.12 0.45 0.12) (L 0.51 -0.075 0.51 0.075) (L 0.57 -0.03 0.57 0.03)) nil)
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
    ((= k 'W)
     (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                    '(90 . 2) '(70 . 0)
                    (list 10 (float (nth 1 g)) (float (nth 2 g))) (cons 40 (float (nth 5 g))) '(41 . 0.0)
                    (list 10 (float (nth 3 g)) (float (nth 4 g))) '(40 . 0.0) '(41 . 0.0))))
    ((= k 'D)
     (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                    '(90 . 2) '(70 . 1) (cons 43 (float (nth 3 g)))
                    (list 10 (- (nth 1 g) (/ (nth 3 g) 2.0)) (float (nth 2 g))) '(42 . 1.0)
                    (list 10 (+ (nth 1 g) (/ (nth 3 g) 2.0)) (float (nth 2 g))) '(42 . 1.0))))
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
;; versión de los bloques de respaldo: al subirla se redefinen en los dibujos los de *iel-resp-cambiados*
;; (v2: apagadores como en los planos de Xavier, círculo con línea inclinada y dos puntos)
(setq *iel-resp-ver* 4)
;; v4: contactos, fuerza, voz y datos, cajas, tierras y subidas al mismo tamaño que luminarias y apagadores
(setq *iel-resp-cambiados* '("IEL_F_APAG1" "IEL_F_APAG3" "IEL_F_APAG4" "IEL_F_CVENT" "IEL_F_FOTOC" "IEL_F_LUM"
                             "IEL_F_CONT" "IEL_F_GFCI" "IEL_F_C220" "IEL_F_PERS" "IEL_F_EQUIPO" "IEL_F_VYD"
                             "IEL_F_CAJA" "IEL_F_ISEG" "IEL_F_VARILLA" "IEL_F_SUBE" "IEL_F_BAJA"))
;; v3 además: los respaldo van todos a escala 1 (= iel:fsimb), sin el factor del bloque del catálogo
(defun iel:respaldo-actualizar (/ s n ss i e o f l)
  (setq n 0)
  (foreach nm *iel-resp-cambiados*
    (if (and (tblsearch "BLOCK" nm) (setq s (assoc nm *iel-respaldo*)))
      (progn (iel:mkblock nm (cadr s) (caddr s)) (setq n (1+ n) l (cons nm l)))))
  ;; mismo tamaño para todos los símbolos de respaldo ya puestos (p. ej. AFRODITA iba a 3 veces)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (2 . "IEL_F_*"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) f (abs (cdr (assoc 41 (entget e)))))
      (if (and (> f 0) (not (equal f (iel:fsimb) (* 1e-6 (iel:fsimb)))))
        (progn
          (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
          (setq o (vlax-ename->vla-object e))
          (vl-catch-all-apply 'vla-scaleentity (list o (vla-get-insertionpoint o) (/ (iel:fsimb) f)))))))
  ;; atributos de los bloques redefinidos a su nueva posición (conserva sus valores)
  (foreach nm l
    (if (and (assoc nm *iel-respaldo*) (caddr (assoc nm *iel-respaldo*)))
      (progn (vl-catch-all-apply 'vl-cmdf (list "_.ATTSYNC" "_N" nm)) (iel:cmd-fin))))
  (if l (vl-catch-all-apply 'iel:etq-todas nil))
  (iel:setcfg "RESPVER" *iel-resp-ver*)
  (if (> n 0) (vl-catch-all-apply 'vla-regen (list (iel:doc) acAllViewports)))
  n)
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
  ;; los símbolos de respaldo van todos al mismo tamaño (el factor del catálogo es para los bloques del usuario)
  (if (wcmatch (strcase name) "IEL_F_*") (setq sc (iel:fsimb)))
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
  (cond ((= tp "LUM") "LUM") ((= tp "TABREF") "TAB") ((= tp "CAN") "CAN") ((iel:tipo tp) (nth 2 (iel:tipo tp))) (T "CON")))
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
     (if (and (assoc 40 ed) (not (iel:es-anot t1))) (setq ed (subst (cons 40 (iel:txh)) (assoc 40 ed) ed)))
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
                           "EQUIPO" "MINISPLIT" "TVD" "VYD" "CAJA" "ISEG" "VARILLA"))
(defun iel:salida-loop (tp / k cat carga blk p ang e d desc pol msg go)
  (setq k (iel:tipo tp) cat (iel:cat (nth 2 k)))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (if (nth 4 cat)
    (progn
      (if (member tp '("EQUIPO" "MINISPLIT"))
        (progn
          (setq desc (iel:pedir-txt "\nDescripción del equipo (MINISPLIT REC. 1, BOMBA...)" (iel:cfg "EQDESC" (if (= tp "MINISPLIT") "MINISPLIT" "EQUIPO"))))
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
                                     (cons "POL" (itoa (if (member tp '("EQUIPO" "MINISPLIT")) pol (nth 6 k))))))))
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
          (if (and d (not (member (iel:dat-v d "TIPO" "") '("TABLERO" "TABREF"))))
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
           ;; el mismo tablero dibujado otra vez (otra planta, diagrama): referencia, no se duplica
           ((member (setq nom (cadr best)) (mapcar 'car (iel:tableros)))
            (setq d (list (cons "TIPO" "TABREF") (cons "BLK" n) (cons "NOMBRE" nom))))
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
        ((and (member tp '("EQUIPO" "MINISPLIT")) (iel:dat-v d "DESC" nil)) (iel:dat-v d "DESC" ""))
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

;; cuadro de simbología del plano pl ("Alumbrado" "Contactos" "Fuerza" o nil = todo) con esquina superior
;; izquierda en p (WCS); con p nil lo pide. Devuelve el número de renglones, o nil si no hay símbolos.
(defun iel:simbologia (pl p / cats k filas key x fe rh lay x0 y e ref)
  (setq cats (cond ((= pl "Alumbrado") '("LUM" "APA" "CAJ" "TAB" "CAN"))
                   ((= pl "Contactos") '("CON" "VYD" "CAJ" "TAB" "CAN"))
                   ((= pl "Fuerza") '("FZA" "TAB" "TIE" "CAN"))
                   (T '("LUM" "APA" "CON" "FZA" "VYD" "CAJ" "TIE" "TAB" "CAN"))))
  ;; filas: ((categoría clave descripción bloque escala cantidad) ...)
  (foreach s (iel:salidas)
    (setq x (cadr s) k (iel:cat-de x))
    (if (= (iel:dat-v x "TIPO" "") "TABLERO") (setq k "TAB"))
    (if (member k cats)
      (progn
        ;; la referencia de un tablero (TABREF) se dibuja pero no se cuenta otra vez
        (setq key (cond ((= k "LUM") (strcat "LUM:" (iel:dat-v x "BLK" ""))) ((= (iel:dat-v x "TIPO" "") "TABREF") "TABLERO") (T (iel:dat-v x "TIPO" ""))))
        (setq ref (= (iel:dat-v x "TIPO" "") "TABREF"))
        (cond
          ((and ref (assoc key filas)))
          ((setq e (assoc key filas))
           (setq filas (subst (append (reverse (cdr (reverse e))) (list (1+ (last e)))) e filas)))
          (T
           (setq filas (cons (list key k (if ref (nth 1 (iel:tipo "TABLERO")) (iel:desc-salida x)) (iel:blk-nombre (car s))
                                   (abs (cdr (assoc 41 (entget (car s))))) (if ref 0 1))
                             filas)))))))
  (setq filas (vl-sort filas '(lambda (a b) (if (= (cadr a) (cadr b)) (< (caddr a) (caddr b))
                                              (< (iel:pos (cadr a) cats) (iel:pos (cadr b) cats))))))
  (if filas
    (if (or p (and (setq p (getpoint "\nEsquina superior izquierda del cuadro de simbología: ")) (setq p (iel:w p))))
      (progn
        (setq fe (iel:fe) rh (* 7.0 fe) lay (iel:capa-k "TABLA") x0 (car p) y (cadr p))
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
          (setq y (- y rh)))
        (length filas))
      0)))

(defun c:IELSIMBOLOGIA (/ pl)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Alumbrado Contactos Fuerza Todo")
  (setq pl (getkword "\n¿Simbología de qué plano? [Alumbrado/Contactos/Fuerza/Todo] <Todo>: "))
  (if (not (iel:simbologia pl nil))
    (alert "No hay símbolos IEL de ese tipo en el dibujo."))
  (iel:end))

;;; ---- 50_canalizacion.lsp ----
;;; ===========================================================================
;;;  CANALIZACIONES, TABLEROS DE REFERENCIA Y PUNTO BASE DE BLOQUES
;;;   Canalización: tubería conduit como LWPOLYLINE con datos IEL (TIPO=CAN):
;;;     CAN = LOSA | PISO, D = diámetro mm, CTOS = circuitos («TA.3, TA.5»), CAB = cables,
;;;     CURVAS = RADIO | ARCO | NO, BULGE = curvatura para ARCO, ETQON = 1|0, TXT = texto propio,
;;;     ETQ = handle del texto ligado.
;;;   IELTABREF  : el mismo tablero dibujado en otra planta, sin duplicar sus datos (TIPO=TABREF)
;;;   IELCENTRAR : pasa el punto base de apagadores, control de ventilador y fotocelda al centro
;;;                de su círculo, sin mover lo que ya está dibujado
;;;  Nada de este archivo usa el modelador 3D.
;;; ===========================================================================

;;; NOM-001-SEDE-2012, Capítulo 10, Tabla 2 (radio de curvatura del tubo conduit), columna «otras curvas»:
;;; (diámetro mm . radio mm)
(setq *iel-radios-tubo* '((16 . 102) (21 . 127) (27 . 152) (35 . 203) (41 . 254) (53 . 305)))
(setq *iel-diam-tubo* (mapcar 'car *iel-radios-tubo*))

;;; Llenado (NOM-001-SEDE-2012, Cap. 10): Tabla 1 (53 % un conductor, 31 % dos, 40 % tres o más),
;;; Tabla 4 (área interior del tubo conduit metálico pared delgada, mm²) y Tabla 5 (THW / THW-LS, mm²).
;;; Desnudo: Tabla 8. Calibres AWG.
(setq *iel-area-tubo* '((16 . 196) (21 . 343) (27 . 556) (35 . 968) (41 . 1314) (53 . 2165)))
(setq *iel-area-cond* '((14 . 8.968) (12 . 11.68) (10 . 15.68) (8 . 28.19) (6 . 46.84) (4 . 62.77)))
(setq *iel-area-desn* '((14 . 2.08) (12 . 3.31) (10 . 5.26) (8 . 10.9) (6 . 17.3) (4 . 27.2)))
;; «2-12, 1-12d + 3-10» -> ((n calibre desnudo) ...) y los que no se entienden: (lista no-entendidos)
(defun iel:cables-lista (s / r malos tok p n rest cal)
  (foreach tok (iel:str2lst (vl-string-translate "+;" ",," (if s s "")) ",")
    (setq tok (strcase (vl-string-subst "" " " (iel:trim tok))))
    (if (/= tok "")
      (progn
        (setq p (cond ((vl-string-search "-" tok)) ((vl-string-search "#" tok)) ((vl-string-search "X" tok))))
        (if p (setq n (atoi (substr tok 1 p)) rest (substr tok (+ p 2))) (setq n 1 rest tok))
        (setq cal (atoi rest))
        (if (and (> n 0) (assoc cal *iel-area-cond*))
          (setq r (cons (list n cal (and (wcmatch rest "*D*") T)) r))
          (setq malos (cons tok malos))))))
  (list (reverse r) (reverse malos)))
;; (área-mm² número-de-conductores) de una lista de cables
(defun iel:cables-area (l / a n)
  (setq a 0.0 n 0)
  (foreach c l
    (setq n (+ n (car c))
          a (+ a (* (car c) (cdr (assoc (cadr c) (if (caddr c) *iel-area-desn* *iel-area-cond*)))))))
  (list a n))
(defun iel:llenado-max (n) (cond ((= n 1) 0.53) ((= n 2) 0.31) (T 0.40)))
;; diámetro mínimo para área a con n conductores, o nil si no cabe ni en el mayor
(defun iel:diam-min (a n / r)
  (foreach t1 *iel-area-tubo*
    (if (and (not r) (<= a (* (iel:llenado-max n) (cdr t1)))) (setq r (car t1))))
  r)

(defun iel:canal-capa (tipo) (iel:capa-k (if (= tipo "PISO") "CANP" "CANL")))
(defun iel:ang-norm (a)
  (while (> a pi) (setq a (- a (* 2 pi))))
  (while (<= a (- pi)) (setq a (+ a (* 2 pi))))
  a)
(defun iel:dat-sub (d k v)
  (if (assoc k d) (subst (cons k v) (assoc k d) d) (append d (list (cons k v)))))

;; puntos de control -> ((vértice bulge) ...) con curvas de radio r en cada quiebre.
;; Devuelve (vértices reducido) ; reducido = T si algún tramo era corto y la curva se hizo más chica.
(defun iel:canal-redondear (pts r / n i a v c d1 d2 defl t0 tmax usado res chico)
  (setq n (length pts) usado 0.0 res (list (list (iel:2d (car pts)) 0.0)) i 1)
  (while (< i (1- n))
    (setq a (nth (1- i) pts) v (nth i pts) c (nth (1+ i) pts))
    (setq d1 (angle a v) d2 (angle v c) defl (iel:ang-norm (- d2 d1)))
    (if (or (< (abs defl) 1e-4) (> (abs defl) (- pi 1e-4)))
      (setq res (cons (list (iel:2d v) 0.0) res) usado 0.0)
      (progn
        (setq t0 (* r (/ (sin (/ (abs defl) 2.0)) (cos (/ (abs defl) 2.0)))))
        (setq tmax (min (- (distance a v) usado) (* (if (= i (- n 2)) 1.0 0.5) (distance v c))))
        (if (> t0 tmax) (setq chico T t0 (max tmax 0.0)))
        (setq res (cons (list (iel:2d (polar v (+ d1 pi) t0)) (/ (sin (/ defl 4.0)) (cos (/ defl 4.0)))) res))
        (setq res (cons (list (iel:2d (polar v d2 t0)) 0.0) res))
        (setq usado t0)))
    (setq i (1+ i)))
  (setq res (cons (list (iel:2d (last pts)) 0.0) res))
  (list (reverse res) chico))

;; curvatura de cada tramo para ARCO: "0.25" o "0.25,-0.3,..." (si faltan, se repite la última)
(defun iel:canal-bulges (s n / l r ult)
  (setq l (mapcar 'atof (iel:str2lst s ",")) ult 0.25)
  (repeat n
    (if l (setq ult (car l) l (cdr l)))
    (setq r (cons ult r)))
  (reverse r))

;; vértices de la polilínea: ((pt bulge) ...)
(defun iel:canal-verts (e / r)
  (foreach g (entget e)
    (cond ((= (car g) 10) (setq r (cons (list (cdr g) 0.0) r)))
          ((and (= (car g) 42) r) (setq r (cons (list (car (car r)) (cdr g)) (cdr r))))))
  (reverse r))

;; puntos de control de una canalización con curvas RADIO (quita los arcos de los quiebres)
(defun iel:canal-control (vs / n i r c)
  (setq n (length vs) i 0)
  (while (< i n)
    (if (and (not (equal (cadr (nth i vs)) 0.0 1e-9)) (> i 0) (< (+ i 2) n)
             (setq c (inters (car (nth (1- i) vs)) (car (nth i vs)) (car (nth (1+ i) vs)) (car (nth (+ i 2) vs)) nil)))
      (setq r (cons (iel:2d c) r) i (+ i 2))
      (setq r (cons (car (nth i vs)) r) i (1+ i))))
  (reverse r))
(defun iel:canal-puntos (e / d vs)
  (setq d (iel:dat e) vs (iel:canal-verts e))
  (if (= (iel:dat-v d "CURVAS" "") "RADIO") (iel:canal-control vs) (mapcar 'car vs)))

;; vértices a dibujar para los puntos de control y los datos d
(defun iel:canal-geom (pts d / cur r res)
  (setq cur (iel:dat-v d "CURVAS" "RADIO"))
  (cond
    ((= cur "ARCO")
     (append (mapcar '(lambda (p b) (list (iel:2d p) b))
                     (reverse (cdr (reverse pts)))
                     (iel:canal-bulges (iel:dat-v d "BULGE" "0.25") (1- (length pts))))
             (list (list (iel:2d (last pts)) 0.0))))
    ((= cur "RADIO")
     (setq r (* (cdr (assoc (atoi (iel:dat-v d "D" "16")) *iel-radios-tubo*)) 0.001 (iel:u)))
     (setq res (iel:canal-redondear pts r))
     (if (cadr res) (iel:api-aviso "Algún tramo es más corto que el radio de curvatura: esa curva se dibujó más cerrada."))
     (car res))
    (T (mapcar '(lambda (p) (list (iel:2d p) 0.0)) pts))))

;; texto de la etiqueta: circuitos, cables y diámetro (o el texto propio TXT)
(defun iel:canal-texto (d / tx)
  (setq tx (iel:dat-v d "TXT" ""))
  (if (/= tx "")
    tx
    (iel:join (vl-remove "" (list (iel:dat-v d "CTOS" "") (iel:dat-v d "CAB" "")
                                  (if (iel:dat-v d "D" nil) (strcat "%%c" (iel:dat-v d "D" "") " mm") "")))
              "  ")))
;; punto medio y ángulo del tramo más largo (los tramos rectos tienen preferencia)
(defun iel:canal-donde (vs / i a b l le best m)
  (setq i 0 best nil)
  (repeat (1- (length vs))
    (setq a (nth i vs) b (nth (1+ i) vs) l (distance (car a) (car b)))
    (setq le (if (equal (cadr a) 0.0 1e-9) l (* 0.001 l)))
    (if (or (not best) (> le (car best))) (setq best (list le a b l)))
    (setq i (1+ i)))
  (setq a (nth 1 best) b (nth 2 best) l (nth 3 best))
  (setq m (polar (iel:mid (car a) (car b)) (- (angle (car a) (car b)) (/ pi 2)) (* (cadr a) l 0.5)))
  (list m (angle (car a) (car b))))
;; pone (o quita) la etiqueta ligada de la canalización
(defun iel:canal-etq (e / d s t1 m ang)
  (setq d (iel:dat e) s (iel:canal-texto d))
  (if (setq t1 (iel:etq-ent e)) (entdel t1))
  (if (and (= (iel:dat-v d "ETQON" "1") "1") (/= s ""))
    (progn
      (setq m (iel:canal-donde (iel:canal-verts e)) ang (iel:legible (cadr m)))
      (setq t1 (iel:txt (polar (car m) (+ ang (/ pi 2)) (* 0.6 (iel:txh))) (iel:txh) ang s (iel:capa-k "CANT") "BC"))
      (iel:api-ligar-etq e t1))
    (if t1 (iel:dat-set e '(("ETQ" . "")))))
  e)

;; crea (e = nil) o rehace la polilínea conservando su handle; d = datos IEL completos
(defun iel:canal-hacer (e pts d / vs lay o arr i)
  (setq vs (iel:canal-geom pts d) lay (iel:canal-capa (iel:dat-v d "CAN" "LOSA")))
  (if e
    (progn
      (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
      (setq o (vlax-ename->vla-object e))
      (setq arr (vlax-make-safearray vlax-vbDouble (cons 0 (1- (* 2 (length vs))))))
      (vlax-safearray-fill arr (apply 'append (mapcar '(lambda (v) (list (car (car v)) (cadr (car v)))) vs)))
      (vla-put-coordinates o arr)
      (setq i 0)
      (foreach v vs (vla-setbulge o i (cadr v)) (setq i (1+ i)))
      (vla-put-layer o lay)
      (vl-catch-all-apply 'vla-put-linetypegeneration (list o :vlax-true)))
    (progn
      (entmake
        (append
          (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
                (cons 90 (length vs)) '(70 . 128) '(43 . 0.0))
          (apply 'append (mapcar '(lambda (v) (list (cons 10 (car v)) (cons 42 (cadr v)))) vs))))
      (setq e (entlast))))
  (iel:dat-put e d)
  (iel:canal-etq e))

;; canalizaciones del modelo
(defun iel:canales (/ ss i e r)
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE") (410 . "Model") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (= (iel:dat-v (iel:dat e) "TIPO" "") "CAN") (setq r (cons e r)))))
  r)

;;; ---------------------------------------------------------------------------
;;;  Tablero de referencia (el mismo tablero en otra planta)
;;; ---------------------------------------------------------------------------
(defun iel:tabref-insertar (clave p ang / t0 e tx)
  (setq t0 (cadr (assoc clave (iel:tableros))))
  (if (setq e (iel:insertar (iel:blk-nombre t0) p ang (abs (cdr (assoc 41 (entget t0)))) (iel:capa-k "TAB") nil))
    (progn
      (iel:dat-put e (list (cons "TIPO" "TABREF") (cons "NOMBRE" clave) (cons "BLK" (iel:blk-nombre t0))))
      (setq tx (iel:txt (polar p (+ ang (/ pi 2)) (* 3.0 (iel:txh))) (iel:txh) (iel:legible ang)
                        (iel:tab-letrero clave) (iel:capa-k "TABT") "BC"))
      (iel:api-ligar-etq e tx)
      e)))

(defun c:IELTABREF (/ l clave p ang)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq l (mapcar 'car (iel:tableros)))
  (cond
    ((not l) (princ "\nNo hay tableros en el dibujo: póngalos primero con IELTABLERO."))
    ((not (member (setq clave (iel:pedir-tab (iel:tab-act))) l)) (princ (strcat "\nNo hay tablero " clave " en el dibujo.")))
    ((setq p (getpoint (strcat "\nUbicación de la referencia de " (iel:tab-letrero clave) ": ")))
     (setq p (iel:w p) ang (iel:pedir-rot p))
     (if (iel:tabref-insertar clave p ang)
       (princ (strcat "\nReferencia de " (iel:tab-letrero clave) " puesta: solo se ve, no cuenta otra vez en resumen ni simbología.")))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Punto base al centro del círculo (apagadores, control de ventilador, fotocelda)
;;; ---------------------------------------------------------------------------
(setq *iel-blk-centrar* '("APAG1" "APAG3" "APAG4" "CVENT" "FOTOC"))
;; centro del círculo más grande de la definición del bloque (coordenadas del bloque), o nil
(defun iel:blk-circulo (name / e d r c)
  (setq e (tblobjname "BLOCK" name) r 0.0)
  (while (setq e (entnext e))
    (setq d (entget e))
    (if (and (= (cdr (assoc 0 d)) "CIRCLE") (> (cdr (assoc 40 d)) r))
      (setq r (cdr (assoc 40 d)) c (cdr (assoc 10 d)))))
  c)
;; mueve el punto base de name al centro de su círculo y corrige las inserciones para que nada se mueva.
;; Devuelve (nombre estado desplazamiento inserciones)
(defun iel:blk-centrar (name / blk o0 c dx dy ss i e ed sx sy r wx wy n)
  (setq blk (vl-catch-all-apply 'vla-item (list (vla-get-blocks (iel:doc)) name)))
  (cond
    ((vl-catch-all-error-p blk) (list name "no está en el dibujo" 0.0 0))
    ((= (vl-catch-all-apply 'vla-get-isdynamicblock (list blk)) :vlax-true)
     (list name "es bloque dinámico: cambie su punto base con BEDIT" 0.0 0))
    ((not (setq c (iel:blk-circulo name))) (list name "no tiene círculo" 0.0 0))
    (T
     (setq o0 (vlax-safearray->list (vlax-variant-value (vla-get-origin blk))))
     (setq dx (- (car c) (car o0)) dy (- (cadr c) (cadr o0)))
     (if (< (distance '(0.0 0.0) (list dx dy)) 1e-9)
       (list name "ya estaba en el centro" 0.0 0)
       (progn
         (vla-put-origin blk (vlax-3d-point (list (car c) (cadr c) (if (caddr o0) (caddr o0) 0.0))))
         (setq n 0)
         (if (setq ss (ssget "_X" (list '(0 . "INSERT") (cons 2 name))))
           (repeat (setq i (sslength ss))
             (setq e (ssname ss (setq i (1- i))) ed (entget e))
             (setq sx (cdr (assoc 41 ed)) sy (cdr (assoc 42 ed)) r (cdr (assoc 50 ed)))
             (setq wx (- (* sx dx (cos r)) (* sy dy (sin r))) wy (+ (* sx dx (sin r)) (* sy dy (cos r))))
             (iel:capa-desbloquear (cdr (assoc 8 ed)))
             (setq ed (subst (list 10 (+ (car (cdr (assoc 10 ed))) wx) (+ (cadr (cdr (assoc 10 ed))) wy)
                                   (caddr (cdr (assoc 10 ed))))
                             (assoc 10 ed) ed))
             (entmod ed)
             (setq n (1+ n))))
         (list name "centrado" (distance '(0.0 0.0) (list dx dy)) n))))))
;; bloques de apagadores del dibujo (los del catálogo y los de respaldo)
(defun iel:blk-centrar-def (/ r)
  (foreach k *iel-blk-centrar*
    (foreach b (list (nth 3 (iel:tipo k)) (nth 7 (iel:tipo k)))
      (if (and (tblsearch "BLOCK" b) (not (member b r))) (setq r (cons b r)))))
  (reverse r))

(defun c:IELCENTRAR (/ l)
  (iel:start '())
  (foreach x (iel:blk-centrar-def)
    (setq l (iel:blk-centrar x))
    (princ (strcat "\n" (nth 0 l) ": " (nth 1 l)
                   (if (> (nth 3 l) 0) (strcat " (" (itoa (nth 3 l)) " inserciones corregidas, no se movieron)") ""))))
  (iel:end))

;;; ---- 60_anot.lsp ----
;;; ===========================================================================
;;;  TEXTOS ANOTATIVOS Y CAMBIO DE ESCALA
;;;   - Con ANOT activado (por omisión desde v0.4.0) los textos IEL del plano (circuito de contactos,
;;;     letreros de tablero, etiquetas de canalización) se crean anotativos con la escala «IEL 1:xx»:
;;;     en cada ventana del layout toman el tamaño de su escala.
;;;   - Los símbolos y sus atributos (ZONA, CTO, NOMBRE) no son anotativos (AutoCAD no deja atributos
;;;     anotativos en bloques normales): al cambiar la escala del dibujo se reescalan solos.
;;;   - Los cuadros (IE-TABLAS) no son anotativos: van a la escala del dibujo.
;;;   IELANOTATIVO: Convertir lo ya dibujado / agregar Escala / Desactivar
;;; ===========================================================================

(defun iel:anot-p () (and (iel:cfg "ANOT" T) (= (getvar "TILEMODE") 1)))
(defun iel:esc-nombre (esc) (strcat "IEL 1:" (itoa (fix (+ 0.5 esc)))))
(defun iel:escala-existe (nm / d e r)
  (if (setq d (dictsearch (namedobjdict) "ACAD_SCALELIST"))
    (foreach g d
      (if (and (= (car g) 350) (setq e (entget (cdr g))) (cdr (assoc 300 e))
               (= (strcase (cdr (assoc 300 e))) (strcase nm)))
        (setq r T))))
  r)
;; escala de anotación «IEL 1:esc»: 1 mm de papel = esc × unidades por mm. Devuelve el nombre o nil.
;; Se escribe directo en el diccionario ACAD_SCALELIST (objeto SCALE), sin comandos: funciona igual
;; desde IELAPI, desde un cuadro de diálogo o en un layout. Si eso falla, se intenta con -SCALELISTEDIT.
(defun iel:escala-dic ()
  (cdr (assoc -1 (dictsearch (namedobjdict) "ACAD_SCALELIST"))))
(defun iel:escala-crear-dic (nm du / d e k i)
  (if (setq d (iel:escala-dic))
    (progn
      (setq i 0)
      (while (dictsearch d (setq k (strcat "IEL" (itoa i)))) (setq i (1+ i)))
      (setq e (entmakex (list '(0 . "SCALE") '(100 . "AcDbScale") '(70 . 0)
                              (cons 300 nm) '(140 . 1.0) (cons 141 du) '(290 . 0))))
      (if e (dictadd d k e)))))
(defun iel:escala-crear (esc / nm du)
  (setq nm (iel:esc-nombre esc) du (* esc (iel:u) 0.001))
  (if (not (iel:escala-existe nm))
    (vl-catch-all-apply 'iel:escala-crear-dic (list nm du)))
  (if (and (not (iel:escala-existe nm)) (= (getvar "CMDACTIVE") 0))
    (progn
      (vl-catch-all-apply 'vl-cmdf
        (list "_.-SCALELISTEDIT" "_A" nm (strcat "1:" (rtos du 2 6)) "_E"))
      (iel:cmd-fin)))
  (if (iel:escala-existe nm) nm))

;; todas las escalas de anotación «IEL 1:xx» (como IHS): se crean de una vez las que falten
(setq *iel-escalas-anot* '(1 2 5 10 15 20 25 30 40 50 75 100 125 150 200 250 300 400 500 750 1000))
(defun iel:escalas-crear-todas (/ n)
  (setq n 0)
  (foreach x *iel-escalas-anot*
    (if (or (iel:escala-existe (iel:esc-nombre x))
            (and (not (vl-catch-all-error-p
                        (vl-catch-all-apply 'iel:escala-crear-dic (list (iel:esc-nombre x) (* x (iel:u) 0.001)))))
                 (iel:escala-existe (iel:esc-nombre x))))
      (setq n (1+ n))))
  n)

(defun iel:es-anot (e / r)
  (and e (entget e)
       (or (assoc -3 (entget e '("AcadAnnotative")))
           (progn (setq r (vl-catch-all-apply 'getpropertyvalue (list e "Annotative")))
                  (and (not (vl-catch-all-error-p r)) (equal r 1))))))

;; escala del dibujo como escala de anotación actual (una vez por comando)
(defun iel:anot-preparar (/ nm)
  (if (not *iel-anot-listo*)
    (progn
      (iel:escalas-crear-todas)
      (setq nm (iel:escala-crear (iel:esc)))
      (if (and nm (/= (strcase (getvar "CANNOSCALE")) (strcase nm)))
        (vl-catch-all-apply 'setvar (list "CANNOSCALE" nm)))
      (setq *iel-anot-listo* (if (and nm (= (strcase (getvar "CANNOSCALE")) (strcase nm))) T 'NO))))
  (= *iel-anot-listo* T))

;; vuelve anotativo un texto conservando su tamaño en el modelo a la escala actual
(defun iel:anot-texto (e / h)
  (if (and e (not (iel:es-anot e)) (iel:anot-preparar))
    (progn
      (setq h (cdr (assoc 40 (entget e))))
      (vl-catch-all-apply 'setpropertyvalue (list e "Annotative" 1))
      (if (and h (iel:es-anot e)) (vl-catch-all-apply 'vla-put-height (list (vlax-ename->vla-object e) h)))))
  (iel:es-anot e))
;; ¿va anotativo un texto nuevo en esta capa?
(defun iel:anot-capa-p (lay) (and (iel:anot-p) lay (wcmatch (strcase lay) "IE-*") (/= (strcase lay) "IE-TABLAS")))

;; textos IEL del modelo que deben ser anotativos (estilo IEL_TXT en capas IE-, sin los cuadros)
(defun iel:textos-iel (/ ss i e r)
  (if (setq ss (ssget "_X" '((0 . "TEXT") (410 . "Model") (7 . "IEL_TXT") (8 . "IE-*"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (/= (strcase (cdr (assoc 8 (entget e)))) "IE-TABLAS") (setq r (cons e r)))))
  r)
(defun iel:anot-convertir (/ n)
  (setq n 0)
  (foreach e (iel:textos-iel)
    (if (and (not (iel:es-anot e)) (iel:anot-texto e)) (setq n (1+ n))))
  n)
;; agrega la escala nm a los textos anotativos IEL
(defun iel:anot-agregar-escala (nm / ss)
  (setq ss (ssadd))
  (foreach e (iel:textos-iel) (if (iel:es-anot e) (ssadd e ss)))
  (if (> (sslength ss) 0)
    (progn
      (vl-catch-all-apply 'vl-cmdf (list "_.-OBJECTSCALE" ss "" "_A" nm ""))
      (iel:cmd-fin)))
  (sslength ss))

;; símbolos IEL del modelo (no anotativos) reescalados por k desde su punto de inserción
(defun iel:reescalar-simbolos (k / ss i e o n)
  (setq n 0)
  (if (and (> k 0) (not (equal k 1.0 1e-9))
           (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (-3 ("IEL"))))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) o (vlax-ename->vla-object e))
      (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
      (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-scaleentity (list o (vla-get-insertionpoint o) k))))
        (setq n (1+ n)))))
  n)

;; después de cambiar escala o unidades (fs0 = factor de símbolos anterior). Devuelve un mensaje.
(defun iel:cambio-escala (fs0 / ns nt na nm)
  (setq *iel-anot-listo* nil)
  (setq ns (iel:reescalar-simbolos (/ (iel:fsimb) fs0)))
  (setq nt (iel:etq-todas))
  (if (and (iel:anot-p) (iel:anot-preparar))
    (setq nm (iel:esc-nombre (iel:esc)) na (iel:anot-agregar-escala nm)))
  (strcat (itoa ns) " símbolo(s) reescalados, " (itoa nt) " etiqueta(s) ajustadas"
          (if na (strcat ", escala " nm " agregada a " (itoa na) " texto(s) anotativos") "") "."))

(defun c:IELANOTATIVO (/ k s nm n)
  (iel:start '())
  (initget "Convertir Escala Desactivar")
  (setq k (getkword "\nTextos IEL anotativos [Convertir el dibujo/agregar Escala/Desactivar] <Convertir>: "))
  (cond
    ((= k "Desactivar")
     (iel:setcfg "ANOT" nil)
     (princ "\nLos textos nuevos ya no serán anotativos. Los que ya lo son se quedan así."))
    ((= k "Escala")
     (if (and (setq s (getint "\nEscala adicional  1:")) (> s 0) (setq nm (iel:escala-crear s)))
       (princ (strcat "\nEscala " nm " agregada a " (itoa (iel:anot-agregar-escala nm)) " texto(s). Úsela en la ventana del detalle."))))
    (T
     (iel:setcfg "ANOT" T)
     (setq *iel-anot-listo* nil)
     (if (iel:anot-preparar)
       (progn
         (setq n (iel:anot-convertir))
         (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
         (princ (strcat "\n" (itoa n) " texto(s) convertidos a anotativos. En cada ventana del layout elija la escala «"
                        (iel:esc-nombre (iel:esc)) "».")))
       (progn
         (iel:setcfg "ANOT" nil)
         (princ "\nNo se pudo crear la escala de anotación; se deja como estaba.")))))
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
(setq *iel-escalas* '("5" "10" "15" "20" "25" "30" "40" "50" "75" "100" "125" "150" "200" "250" "300" "400" "500" "750" "1000"))
(setq *iel-cfg-txt* '("PROY" "UBIC" "PROP" "DISENO"))
(defun iel:dlg-cfg (/ id ok)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_cfg" id)) (exit))
  (iel:fill "esc" *iel-escalas*)
  (set_tile "esc" (itoa (cond ((iel:pos (itoa (fix (iel:esc))) *iel-escalas*)) ((iel:pos "75" *iel-escalas*)))))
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
(defun c:IELCONFIG (/ h0 fs0)
  (iel:start '())
  (setq h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0)) fs0 (iel:fsimb))
  (if (iel:dlg-cfg)
    (progn
      (iel:escala-vars)
      ;; si cambió la altura de texto o la escala, las etiquetas de circuito se ajustan solas
      (if (not (equal h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0))))
        (princ (strcat "\n" (iel:cambio-escala fs0))))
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
    ("&Tablero / centro de carga" "IELTABLERO") ("Tablero de &referencia (otra planta)" "IELTABREF")
    ("&Luminarias" "IELLUM") ("&Apagadores y zonas" "IELAPAG")
    ("Contactos y &salidas" "IELSALIDA") ("--")
    ("Cambiar &datos de salidas" "IELDATOS") ("Actualizar &etiquetas de circuito" "IELETQ")
    ("Res&umen por tablero y circuito" "IELRESUMEN") ("--")
    ("Cuadro de &simbología" "IELSIMBOLOGIA") ("Punto base de apagadores al &centro" "IELCENTRAR")
    ("Textos a&notativos..." "IELANOTATIVO")
    ("--") ("Ayuda" "IELAYUDA")))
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
    '("IEL v0.5 - Instalaciones eléctricas en baja tensión"
      ""
      " IELCONFIG      Escala, unidades, altura de texto, sistema y tensiones, datos del proyecto."
      " IELCAPAS       Crea las capas IE- y los estilos de texto."
      " IELBIBLIO      Biblioteca de símbolos (IEL-Simbolos.dwg, con sus bloques) o una propia."
      " IELRECONOCER   Da datos IEL a un plano ya dibujado: luminarias (NOMBRE/ZONA/CTO),"
      "                apagadores (ZONA), contactos (toma el texto TB.15 más cercano) y tableros."
      " IELTABLERO     Tablero con clave (TA, TB...), sistema y de qué tablero se alimenta."
      " IELTABREF      El mismo tablero en otra planta (solo se ve; no cuenta dos veces)."
      " IELLUM         Luminarias: tipo, W, tablero, circuito y zona de apagado."
      " IELAPAG        Apagadores: zona (o Igual a otro, para escalera) y las luminarias que controla."
      " IELSALIDA      Contactos, 220 V, equipos, voz y datos, cajas, varilla de tierra."
      " IELDATOS       Cambia potencia, tablero, circuito, zona o descripción de varias salidas."
      " IELETQ         Vuelve a escribir las etiquetas de circuito (TB.15) de todo el dibujo."
      " IELRESUMEN     Salidas y W por tablero y circuito; guarda <dibujo>_circuitos.csv."
      " IELSIMBOLOGIA  Cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN de alumbrado, contactos o fuerza."
      " IELANOTATIVO   Textos anotativos (escala IEL 1:xx en cada ventana): convertir, agregar escala o desactivar."
      " IELCENTRAR     Punto base de apagadores, control de ventilador y fotocelda al centro del círculo."
      "")
    (princ (strcat "\n" l)))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  Al cargar
;;; ---------------------------------------------------------------------------
(vl-catch-all-apply 'iel:menu-al-cargar nil)
(princ (strcat "\nIEL v" *iel-ver* " cargado. Escriba IEL para el menú principal."))
(princ)

;;; ---- 80_api.lsp ----
;;; ===========================================================================
;;;  API SIN DIÁLOGOS (para el MCP de AutoCAD y para scripts)
;;;
;;;  Lo que hacen IELTABLERO, IELSALIDA, IELLUM, IELAPAG, IELDATOS, IELRECONOCER, IELRESUMEN,
;;;  IELETQ e IELSIMBOLOGIA, pero con los datos como argumentos: no abre cuadros de diálogo ni
;;;  pregunta nada en la línea de comandos.
;;;
;;;  Uso desde fuera (MCP), igual que IHSAPI pero con su propia carpeta:
;;;    1) escribir UNA forma LISP en  %TEMP%\iel_api\entrada.lsp, por ejemplo
;;;         ("id-123" (iel:api-salida "CONT" (2.5 4.0) (("tab" . "TB") ("cto" . "15"))))
;;;    2) mandar el comando IELAPI a AutoCAD
;;;    3) leer %TEMP%\iel_api\salida.json : {"id":..,"ok":true|false,"result":..,"error":..,"avisos":[..]}
;;;  Desde LISP: (iel:api-ejecutar '(iel:api-info nil))  -> cadena JSON
;;;
;;;  Seguridad: solo se ejecutan las funciones de *iel-api-funcs*, con APPLY (los argumentos son
;;;  datos, nunca se evalúan).
;;;  Coordenadas: SIEMPRE en el SCU universal (WCS), en unidades de dibujo. Ángulos en GRADOS.
;;;  Nada de este archivo usa el modelador 3D.
;;; ===========================================================================

(setq *iel-api-ver* "1.3")
(setq *iel-api* nil)
(setq *iel-api-avisos* nil)
(setq *iel-api-msg* nil)
(setq *iel-api-funcs*
  '(iel:api-version iel:api-catalogo iel:api-config iel:api-info iel:api-tablero iel:api-salida
    iel:api-lum iel:api-apag iel:api-datos iel:api-mover iel:api-borrar iel:api-reconocer
    iel:api-resumen iel:api-etiquetas iel:api-simbologia iel:api-lote
    iel:api-canal iel:api-canales iel:api-mod-canal iel:api-borrar-ent iel:api-tablero-ref iel:api-centrar
    iel:api-tiro iel:api-anotativo iel:api-insertar-archivo))

;;; ---------------------------------------------------------------------------
;;;  Utilerías
;;; ---------------------------------------------------------------------------
(defun iel:api-falla (msg) (setq *iel-api-msg* msg) (exit))
(defun iel:api-aviso (msg) (setq *iel-api-avisos* (cons msg *iel-api-avisos*)) msg)
(defun iel:api-obj (al) (cons 'OBJ al))
(defun iel:api-get (al k def / r)
  (foreach p (if (listp al) al nil)
    (if (and (not r) (listp p) (= (type (car p)) 'STR) (= (strcase (car p)) (strcase k)))
      (setq r p)))
  (if r (cdr r) def))
(defun iel:api-txt (x)
  (cond ((= (type x) 'STR) (vl-string-trim " " x))
        ((= (type x) 'INT) (itoa x))
        ((= (type x) 'REAL) (if (equal x (fix x) 1e-9) (itoa (fix x)) (rtos x 2 2)))
        ((not x) "")
        (T (vl-princ-to-string x))))
(defun iel:api-num (x def)
  (cond ((numberp x) (float x))
        ((and (= (type x) 'STR) (/= (vl-string-trim " " x) "")) (atof (vl-string-translate "," "." x)))
        (T def)))
(defun iel:api-pt (p)
  (if (and (listp p) (>= (length p) 2) (numberp (car p)) (numberp (cadr p)))
    (list (float (car p)) (float (cadr p)) (if (numberp (caddr p)) (float (caddr p)) 0.0))
    (iel:api-falla (strcat "Punto no válido: " (vl-prin1-to-string p) ". Use (x y) en el SCU universal."))))
;; ángulo en grados de opts -> radianes (def: 0)
(defun iel:api-ang (opts def / a)
  (setq a (iel:api-get opts "ang" nil))
  (if (numberp a) (* pi (/ (float a) 180.0)) def))
(defun iel:api-sino (x)
  (cond ((not x) nil)
        ((= x 'FALSE) nil)
        ((= (type x) 'STR) (not (member (strcase (vl-string-trim " " x)) '("" "NO" "0" "FALSE" "NIL"))))
        ((numberp x) (/= x 0))
        (T T)))
(defun iel:handle (e) (if e (cdr (assoc 5 (entget e))) ""))
(defun iel:api-ent (h / e)
  (if (and (= (type h) 'STR) (setq e (handent h)) (entget e)) e
    (iel:api-falla (strcat "No existe la entidad con handle " (iel:api-txt h) "."))))
(defun iel:api-r (x) (/ (fix (+ (* x 1000.0) (if (< x 0) -0.5 0.5))) 1000.0))
(defun iel:api-ptj (p) (list (iel:api-r (car p)) (iel:api-r (cadr p))))
(defun iel:api-grados (a) (iel:api-r (* 180.0 (/ a pi))))

;;; ---------------------------------------------------------------------------
;;;  JSON
;;; ---------------------------------------------------------------------------
(defun iel:jnum (x / s)
  (setq s (rtos (float x) 2 4))
  (cond ((= (substr s 1 1) ".") (strcat "0" s))
        ((wcmatch s "-.*") (strcat "-0" (substr s 2)))
        (T s)))
(defun iel:jesc (s / r)
  (setq r "")
  (foreach c (vl-string->list (if s s ""))
    (setq r (strcat r (cond ((= c 92) "\\\\") ((= c 34) "\\\"") ((< c 32) " ") (T (chr c))))))
  (strcat "\"" r "\""))
(defun iel:api-json (x / l)
  (cond
    ((not x) "null")
    ((= x T) "true")
    ((= x 'FALSE) "false")
    ((= x 'VACIO) "[]")
    ((= (type x) 'STR) (iel:jesc x))
    ((= (type x) 'INT) (itoa x))
    ((= (type x) 'REAL) (iel:jnum x))
    ((= (type x) 'ENAME) (iel:jesc (iel:handle x)))
    ((and (listp x) (= (car x) 'OBJ))
     (foreach p (cdr x)
       (setq l (cons (strcat (iel:jesc (iel:api-txt (car p))) ":" (iel:api-json (cdr p))) l)))
     (strcat "{" (iel:join (reverse l) ",") "}"))
    ((and (listp x) (cdr x) (atom (cdr x)))
     (strcat "[" (iel:api-json (car x)) "," (iel:api-json (cdr x)) "]"))
    ((listp x)
     (foreach v x (setq l (cons (iel:api-json v) l)))
     (strcat "[" (iel:join (reverse l) ",") "]"))
    (T (iel:jesc (vl-princ-to-string x)))))
(defun iel:api-lista (l) (if l l 'VACIO))

;;; ---------------------------------------------------------------------------
;;;  DESPACHADOR
;;; ---------------------------------------------------------------------------
(defun iel:api-aplicar (forma / r)
  (cond
    ((not (and (listp forma) forma (member (car forma) *iel-api-funcs*)))
     (list nil (strcat "Función no permitida: " (vl-prin1-to-string (if (listp forma) (car forma) forma))
                       ". Use una de: " (iel:join (mapcar 'vl-princ-to-string *iel-api-funcs*) ", "))))
    (T
     (setq *iel-api-msg* nil)
     (setq r (vl-catch-all-apply (car forma) (cdr forma)))
     (if (vl-catch-all-error-p r)
       (list nil (cond (*iel-api-msg*) (T (vl-catch-all-error-message r))))
       (list T r)))))

(defun iel:api-ejecutar (forma / id r)
  (if (and (listp forma) (= (type (car forma)) 'STR))
    (setq id (car forma) forma (cadr forma)))
  (setq *iel-api-avisos* nil)
  (iel:start '("ATTREQ" "OSMODE"))
  (setvar "ATTREQ" 0)
  (setvar "OSMODE" 0)
  (setq *iel-api* T)
  (setq r (vl-catch-all-apply 'iel:api-aplicar (list forma)))
  (setq *iel-api* nil)
  (if (vl-catch-all-error-p r) (setq r (list nil (vl-catch-all-error-message r))))
  (iel:end)
  (iel:api-json
    (iel:api-obj
      (list (cons "id" id)
            (cons "ok" (if (car r) T 'FALSE))
            (cons "result" (if (car r) (cadr r)))
            (cons "error" (if (not (car r)) (cadr r)))
            (cons "avisos" (if *iel-api-avisos* (reverse *iel-api-avisos*) 'VACIO))))))

(defun iel:api-dir (/ d)
  (setq d (strcat (getenv "TEMP") "\\iel_api"))
  (if (not (vl-file-directory-p d)) (vl-mkdir d))
  (strcat d "\\"))
(defun iel:api-leer (f / fh l s)
  (setq s "")
  (if (setq fh (iel:open f "r"))
    (progn
      (while (setq l (read-line fh)) (setq s (strcat s l " ")))
      (close fh)))
  s)
(defun iel:api-escribir (f txt / tmp fh)
  (setq tmp (strcat f ".tmp"))
  (if (findfile tmp) (vl-file-delete tmp))
  (if (setq fh (iel:open tmp "w"))
    (progn
      (write-line txt fh)
      (close fh)
      (if (findfile f) (vl-file-delete f))
      (vl-file-rename tmp f))))

;;; IELAPI - ejecuta %TEMP%\iel_api\entrada.lsp y deja la respuesta en salida.json
(defun c:IELAPI (/ d fin fout s forma r)
  (setq d (iel:api-dir) fin (strcat d "entrada.lsp") fout (strcat d "salida.json"))
  (setq s (if (findfile fin) (iel:api-leer fin) ""))
  (setq forma (if (/= (vl-string-trim " " s) "") (vl-catch-all-apply 'read (list s))))
  (setq r
    (cond
      ((= (vl-string-trim " " s) "")
       (iel:api-json (iel:api-obj (list (cons "ok" 'FALSE) (cons "error" (strcat "No hay petición en " fin))))))
      ((vl-catch-all-error-p forma)
       (iel:api-json (iel:api-obj (list (cons "ok" 'FALSE)
                                        (cons "error" (strcat "La petición no se pudo leer: " (vl-catch-all-error-message forma)))))))
      (T (iel:api-ejecutar forma))))
  (iel:api-escribir fout r)
  (vl-file-delete fin)
  (princ (strcat "\nIELAPI: respuesta en " fout))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  FUNCIONES DE LA API
;;; ---------------------------------------------------------------------------
;; varias formas en un solo grupo de deshacer; si una falla, las demás siguen
(defun iel:api-lote (formas / l)
  (foreach f formas
    (setq l (cons (iel:api-obj (list (cons "ok" (if (car (setq f (iel:api-aplicar f))) T 'FALSE))
                                     (cons "result" (if (car f) (cadr f)))
                                     (cons "error" (if (not (car f)) (cadr f)))))
                  l)))
  (reverse l))

(defun iel:api-version ()
  (iel:api-obj
    (list (cons "iel" *iel-ver*) (cons "api" *iel-api-ver*)
          (cons "dibujo" (getvar "DWGNAME")) (cons "carpeta" (getvar "DWGPREFIX"))
          (cons "escala" (iel:esc)) (cons "unidades" (iel:cfg "UNI" "m"))
          (cons "u_por_metro" (iel:u)) (cons "u_por_mm_papel" (iel:fe)) (cons "factor_simbolos" (iel:fsimb))
          (cons "altura_texto_mm" (iel:cfg "TXH" 2.0))
          (cons "sistema" (iel:cfg "SISTEMA" "1F-3H")) (cons "tension_ff" (iel:cfg "VFF" 220.0))
          (cons "tension_fn" (iel:cfg "VFN" 127.0)) (cons "separador_circuito" (iel:cfg "SEPCTO" "."))
          (cons "tablero_activo" (iel:tab-act)) (cons "tableros" (iel:api-lista (mapcar 'car (iel:tableros))))
          (cons "biblioteca" (iel:bib-archivo))
          (cons "funciones" (mapcar 'vl-princ-to-string *iel-api-funcs*)))))

(defun iel:api-catalogo (/ dib)
  (setq dib (vl-remove-if '(lambda (b) (iel:lum b)) (iel:lum-catalogo)))
  (iel:api-obj
    (list
      (cons "salidas"
            (mapcar '(lambda (k / x)
                       (setq x (iel:tipo k))
                       (iel:api-obj (list (cons "tipo" k) (cons "nombre" (nth 1 x)) (cons "categoria" (nth 2 x))
                                          (cons "bloque" (nth 3 x)) (cons "w" (iel:cfg (strcat "W:" k) (nth 5 x)))
                                          (cons "polos" (nth 6 x))
                                          (cons "lleva_circuito" (if (nth 4 (iel:cat (nth 2 x))) T 'FALSE)))))
                    *iel-tipos-salida*))
      (cons "apagadores"
            (mapcar '(lambda (k / x) (setq x (iel:tipo k))
                       (iel:api-obj (list (cons "tipo" k) (cons "nombre" (nth 1 x)) (cons "bloque" (nth 3 x)))))
                    *iel-tipos-apag*))
      (cons "luminarias"
            (append
              (mapcar '(lambda (l) (iel:api-obj (list (cons "bloque" (nth 0 l)) (cons "nombre" (nth 1 l))
                                                      (cons "w" (iel:cfg (strcat "W:" (nth 0 l)) (nth 3 l)))
                                                      (cons "del_dibujo" 'FALSE))))
                      *iel-lums*)
              (mapcar '(lambda (b) (iel:api-obj (list (cons "bloque" b) (cons "nombre" "(bloque del dibujo)")
                                                      (cons "w" (iel:cfg (strcat "W:" b) 10)) (cons "del_dibujo" T))))
                      dib)))
      (cons "sistemas" (mapcar '(lambda (s) (iel:api-obj (list (cons "clave" (car s)) (cons "nombre" (cadr s))
                                                              (cons "fases" (caddr s)))))
                               *iel-sistemas*))
      (cons "categorias" (mapcar '(lambda (c) (iel:api-obj (list (cons "clave" (nth 0 c)) (cons "nombre" (nth 1 c))
                                                                (cons "capa" (nth 1 (assoc (nth 2 c) *iel-capas*))))))
                                 *iel-cats*))
      (cons "config" '("ESC" "UNI" "TXH" "FSIMB" "SEPCTO" "RGB" "SISTEMA" "VFF" "VFN" "PROY" "UBIC" "PROP" "DISENO" "TABACT" "ANOT")))))

;; (iel:api-config (("ESC" . 75) ("TXH" . 2.0) ...)) -> valores anteriores
(defun iel:api-config (al / ant k v h0 fs0)
  (setq h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0)) fs0 (iel:fsimb))
  (foreach p al
    (if (and (listp p) (= (type (car p)) 'STR))
      (progn
        (setq k (strcase (car p)) v (cdr p))
        (if (not (member k '("ESC" "UNI" "TXH" "FSIMB" "SEPCTO" "RGB" "SISTEMA" "VFF" "VFN"
                             "PROY" "UBIC" "PROP" "DISENO" "TABACT" "ANOT")))
          (iel:api-falla (strcat "Dato de configuración «" k "» no existe. Vea iel:api-catalogo (config).")))
        (cond
          ((member k '("ESC" "TXH" "FSIMB" "VFF" "VFN")) (setq v (iel:api-num v nil))
           (if (not (and v (> v 0))) (iel:api-falla (strcat k " debe ser un número mayor que 0."))))
          ((= k "UNI") (setq v (if (= (strcase (iel:api-txt v)) "MM") "mm" "m")))
          ((member k '("RGB" "ANOT")) (setq v (iel:api-sino v)))
          ((= k "SISTEMA") (setq v (strcase (iel:api-txt v)))
           (if (not (assoc v *iel-sistemas*))
             (iel:api-falla (strcat "Sistema «" v "» no existe: " (iel:join (mapcar 'car *iel-sistemas*) " ")))))
          ((= k "TABACT") (setq v (strcase (iel:api-txt v))))
          (T (setq v (iel:api-txt v))))
        (setq ant (cons (cons k (iel:cfg k nil)) ant))
        (iel:setcfg k v))))
  (iel:escala-vars)
  (if (not (equal h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0))))
    (iel:api-aviso (iel:cambio-escala fs0)))
  (iel:api-obj (reverse ant)))

;; datos de una salida para el JSON
(defun iel:api-salida-obj (e / d ed)
  (setq d (iel:dat e) ed (entget e))
  (iel:api-obj
    (append
      (list (cons "handle" (iel:handle e)) (cons "tipo" (iel:dat-v d "TIPO" ""))
            (cons "categoria" (if (= (iel:dat-v d "TIPO" "") "TABLERO") "TAB" (iel:cat-de d)))
            (cons "bloque" (iel:blk-nombre e)) (cons "pt" (iel:api-ptj (cdr (assoc 10 ed))))
            (cons "ang" (iel:api-grados (cdr (assoc 50 ed)))) (cons "capa" (cdr (assoc 8 ed))))
      (vl-remove nil
        (mapcar '(lambda (k / v) (if (setq v (iel:dat-v d (car k) nil)) (cons (cdr k) (if (= (car k) "W") (atof v) v))))
                '(("W" . "w") ("POL" . "polos") ("TAB" . "tablero") ("CTO" . "circuito") ("ZONA" . "zona")
                  ("NOMBRE" . "nombre") ("DESC" . "desc") ("SIS" . "sistema") ("ALIM" . "alimenta_de")
                  ("CTOS" . "circuitos") ("CAB" . "cables") ("D" . "diametro") ("DEST" . "destino")))))))

;; dentro de la ventana opcional (p1 p2)
(defun iel:api-en-ventana (e p1 p2 / p)
  (or (not p1)
      (progn (setq p (cdr (assoc 10 (entget e))))
             (and (<= (min (car p1) (car p2)) (car p) (max (car p1) (car p2)))
                  (<= (min (cadr p1) (cadr p2)) (cadr p) (max (cadr p1) (cadr p2)))))))

;; (iel:api-info opts)  opts: p1 p2 (ventana), categoria ("LUM" "CON" "APA" "FZA" "VYD" "CAJ" "TIE" "TAB"), tablero
(defun iel:api-info (opts / p1 p2 cat tab tbs sal n ss i e d c)
  (setq p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil))
  (if (or p1 p2) (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2)))
  (setq cat (strcase (iel:api-txt (iel:api-get opts "categoria" "")))
        tab (strcase (iel:api-txt (iel:api-get opts "tablero" ""))))
  (foreach x (iel:salidas)
    (setq e (car x) d (cadr x))
    (setq c (if (= (iel:dat-v d "TIPO" "") "TABLERO") "TAB" (iel:cat-de d)))
    (if (and (iel:api-en-ventana e p1 p2) (or (= cat "") (= cat c))
             (or (= tab "") (= tab (strcase (iel:dat-v d (if (= c "TAB") "NOMBRE" "TAB") "")))))
      (if (= c "TAB")
        (setq tbs (cons (iel:api-salida-obj e) tbs))
        (setq sal (cons (iel:api-salida-obj e) sal)))))
  ;; símbolos en capas IE- sin datos IEL (para IELRECONOCER)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (8 . "IE-*"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (and (not (iel:es-iel e)) (iel:api-en-ventana e p1 p2)) (setq n (1+ n)))))
  (iel:api-obj
    (list (cons "tableros" (iel:api-lista (reverse tbs)))
          (cons "salidas" (iel:api-lista (reverse sal)))
          (cons "sin_datos_iel" n))))

;; etiqueta ligada (texto) a e por la clave ETQ
(defun iel:api-ligar-etq (e tx)
  (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
  (entmod (append (entget tx) (list (list -3 (list "IEL_ETQ" (cons 1005 (iel:handle e)))))))
  (iel:dat-set e (list (cons "ETQ" (iel:handle tx)))))

;; (iel:api-tablero punto opts)  opts: clave, sistema, alimenta_de, desc, ang, activo
(defun iel:api-tablero (p opts / clave sis alim desc ang k e tx)
  (setq p (iel:api-pt p) ang (iel:api-ang opts 0.0))
  (setq clave (strcase (iel:api-txt (iel:api-get opts "clave" (iel:tab-siguiente)))))
  (if (= clave "") (setq clave (iel:tab-siguiente)))
  (if (member clave (mapcar 'car (iel:tableros)))
    (iel:api-falla (strcat "Ya hay un tablero " clave ". Use otra clave o iel:api-mover.")))
  (setq sis (strcase (iel:api-txt (iel:api-get opts "sistema" (iel:cfg "SISTEMA" "1F-3H")))))
  (if (not (assoc sis *iel-sistemas*))
    (iel:api-falla (strcat "Sistema «" sis "» no existe: " (iel:join (mapcar 'car *iel-sistemas*) " "))))
  (setq alim (strcase (iel:api-txt (iel:api-get opts "alimenta_de" "")))
        desc (iel:api-txt (iel:api-get opts "desc" "")))
  (if (and (/= alim "") (not (member alim (mapcar 'car (iel:tableros)))))
    (iel:api-aviso (strcat "El tablero " alim " todavía no está en el dibujo.")))
  (setq k (iel:tipo "TABLERO"))
  (if (not (setq e (iel:insertar (iel:bloque-disponible (nth 3 k) (nth 7 k)) p ang (* (nth 4 k) (iel:fsimb))
                                 (iel:capa-k "TAB") nil)))
    (iel:api-falla "No se pudo insertar el tablero."))
  (iel:dat-put e (list (cons "TIPO" "TABLERO") (cons "NOMBRE" clave) (cons "SIS" sis) (cons "ALIM" alim) (cons "DESC" desc)))
  (setq tx (iel:txt (polar p (+ ang (/ pi 2)) (* 3.0 (iel:txh))) (iel:txh) (iel:legible ang)
                    (iel:tab-letrero clave) (iel:capa-k "TABT") "BC"))
  (iel:api-ligar-etq e tx)
  (if (iel:api-sino (iel:api-get opts "activo" T)) (iel:setcfg "TABACT" clave))
  (iel:api-salida-obj e))

;; datos de carga de opts: (W tablero circuito)
(defun iel:api-carga (opts w0 / w tab cto)
  (setq w (iel:api-num (iel:api-get opts "w" nil) w0)
        tab (strcase (iel:api-txt (iel:api-get opts "tablero" (iel:tab-act))))
        cto (iel:api-txt (iel:api-get opts "circuito" "")))
  (if (= tab "") (setq tab (iel:tab-act)))
  (if (not (member tab (mapcar 'car (iel:tableros))))
    (iel:api-aviso (strcat "El tablero " tab " no está dibujado todavía (póngalo con iel:api-tablero).")))
  (list w tab cto))

;; (iel:api-salida tipo punto opts)  opts: ang, w, tablero, circuito, desc, polos
(defun iel:api-salida (tp p opts / k cat blk carga e d desc pol)
  (setq tp (strcase (iel:api-txt tp)))
  (if (not (member tp *iel-tipos-salida*))
    (iel:api-falla (strcat "Tipo de salida «" tp "» no existe. Opciones: " (iel:join *iel-tipos-salida* " ")
                           (if (member tp *iel-tipos-apag*) ". Los apagadores van con iel:api-apag." ""))))
  (setq p (iel:api-pt p) k (iel:tipo tp) cat (iel:cat (nth 2 k)))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (nth 4 k) (iel:fsimb)) (iel:capa-k (nth 2 cat)) nil)))
    (iel:api-falla (strcat "No se pudo insertar " blk ".")))
  (setq d (list (cons "TIPO" tp) (cons "BLK" blk)))
  (if (nth 4 cat)
    (progn
      (setq carga (iel:api-carga opts (iel:cfg (strcat "W:" tp) (nth 5 k))))
      (setq pol (if (= tp "EQUIPO")
                  (fix (iel:api-num (iel:api-get opts "polos" nil) (iel:cfg "EQPOL" 2)))
                  (fix (iel:api-num (iel:api-get opts "polos" nil) (nth 6 k)))))
      (setq d (append d (list (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                              (cons "POL" (itoa pol)))))))
  (setq desc (iel:api-txt (iel:api-get opts "desc" (cond ((= tp "EQUIPO") (iel:cfg "EQDESC" "EQUIPO")) ((= tp "MINISPLIT") "MINISPLIT") (T "")))))
  (if (/= desc "") (setq d (append d (list (cons "DESC" desc)))))
  (iel:dat-put e d)
  (if (nth 4 cat) (iel:etq-actualizar e))
  (iel:api-salida-obj e))

;; (iel:api-lum bloque punto opts)  opts: ang, w, tablero, circuito, zona
(defun iel:api-lum (b p opts / l blk carga zona e)
  (setq b (iel:api-txt b) p (iel:api-pt p))
  (if (= b "") (iel:api-falla "Falta el bloque de la luminaria (vea luminarias en iel:api-catalogo)."))
  (setq l (iel:lum b))
  (if (and (not l) (not (tblsearch "BLOCK" b)))
    (iel:api-aviso (strcat "La luminaria " b " no está en el catálogo ni en el dibujo: se busca en la biblioteca.")))
  (setq blk (iel:bloque-disponible (if l (car l) b) "IEL_F_LUM"))
  (if (/= (strcase blk) (strcase (if l (car l) b)))
    (iel:api-aviso (strcat "El bloque " b " no está en el dibujo ni en la biblioteca: se usó el símbolo de respaldo.")))
  (setq carga (iel:api-carga opts (iel:cfg (strcat "W:" b) (if l (nth 3 l) 10)))
        zona (strcase (iel:api-txt (iel:api-get opts "zona" ""))))
  (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (if l (nth 2 l) 1.0) (iel:fsimb))
                                 (iel:capa-k "LUM") (list (cons "NOMBRE" b) (cons "ZONA" zona)))))
    (iel:api-falla (strcat "No se pudo insertar " blk ".")))
  (iel:dat-put e (list (cons "TIPO" "LUM") (cons "BLK" b) (cons "NOMBRE" b)
                       (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                       (cons "POL" "1") (cons "ZONA" zona)))
  (iel:etq-actualizar e)
  (iel:api-salida-obj e))

;; (iel:api-apag tipo punto opts)  opts: ang, zona (o "igual" = handle de otro apagador), luminarias (handles)
(defun iel:api-apag (tp p opts / k blk zona igual e n ss)
  (setq tp (strcase (iel:api-txt tp)))
  (if (not (member tp *iel-tipos-apag*))
    (iel:api-falla (strcat "Tipo de apagador «" tp "» no existe. Opciones: " (iel:join *iel-tipos-apag* " "))))
  (setq p (iel:api-pt p) k (iel:tipo tp))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (setq zona (strcase (iel:api-txt (iel:api-get opts "zona" "")))
        igual (iel:api-get opts "igual" nil))
  (if igual (setq zona (cond ((cdr (assoc "ZONA" (iel:getatts (iel:api-ent igual))))) (zona))))
  (if (= zona "") (setq zona (iel:zona-siguiente)))
  (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (nth 4 k) (iel:fsimb)) (iel:capa-k "APA")
                                 (list (cons "ZONA" zona)))))
    (iel:api-falla (strcat "No se pudo insertar " blk ".")))
  (iel:dat-put e (list (cons "TIPO" tp) (cons "BLK" blk) (cons "ZONA" zona)))
  (setq ss (ssadd))
  (foreach h (iel:api-get opts "luminarias" nil) (ssadd (iel:api-ent h) ss))
  (setq n (iel:zona-a-lums ss zona))
  (if (< n (sslength ss)) (iel:api-aviso (strcat (itoa (- (sslength ss) n)) " de las entidades dadas no son luminarias.")))
  (iel:api-obj (append (cdr (iel:api-salida-obj e)) (list (cons "luminarias_en_zona" n)))))

;; (iel:api-datos (handles) opts)  opts: w, tablero, circuito, zona, desc, nombre, polos
(defun iel:api-datos (hs opts / cam n e d etq w v)
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (foreach k '(("w" . "W") ("tablero" . "TAB") ("circuito" . "CTO") ("zona" . "ZONA") ("desc" . "DESC")
               ("nombre" . "NOMBRE") ("polos" . "POL"))
    (if (setq v (iel:api-get opts (car k) nil))
      (setq cam (cons (cons (cdr k)
                            (cond ((= (cdr k) "W") (iel:num (iel:api-num v 0.0)))
                                  ((member (cdr k) '("TAB" "ZONA")) (strcase (iel:api-txt v)))
                                  (T (iel:api-txt v))))
                      cam))))
  (if (not cam) (iel:api-falla "No hay datos que cambiar: w, tablero, circuito, zona, desc, nombre o polos."))
  (setq n 0 etq (or (assoc "TAB" cam) (assoc "CTO" cam)))
  (foreach h hs
    (setq e (iel:api-ent h) d (iel:dat e))
    (cond
      ((not d) (iel:api-aviso (strcat h ": no tiene datos IEL (use iel:api-reconocer).")))
      ((member (iel:dat-v d "TIPO" "") '("TABLERO" "TABREF")) (iel:api-aviso (strcat h ": es un tablero; no se cambia aquí.")))
      ((= (iel:dat-v d "TIPO" "") "CAN") (iel:api-aviso (strcat h ": es una canalización; use iel:api-mod-canal.")))
      (T
       (iel:dat-set e cam)
       (if (assoc "ZONA" cam) (iel:setatts e (list (assoc "ZONA" cam))))
       (if (assoc "NOMBRE" cam) (iel:setatts e (list (assoc "NOMBRE" cam))))
       (if etq (iel:etq-actualizar e))
       (setq n (1+ n)))))
  n)

;; (iel:api-mover handle opts)  opts: punto | dx dy, ang. La etiqueta ligada se mueve igual.
(defun iel:api-mover (h opts / e o p0 p1 dx dy t1 a)
  (setq e (iel:api-ent h) o (vlax-ename->vla-object e) p0 (iel:3d (cdr (assoc 10 (entget e)))))
  (cond
    ((iel:api-get opts "punto" nil) (setq p1 (iel:api-pt (iel:api-get opts "punto" nil))))
    (T (setq dx (iel:api-num (iel:api-get opts "dx" nil) 0.0) dy (iel:api-num (iel:api-get opts "dy" nil) 0.0)
             p1 (list (+ (car p0) dx) (+ (cadr p0) dy) (caddr p0)))))
  (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
  (vla-move o (vlax-3d-point p0) (vlax-3d-point p1))
  (if (setq t1 (iel:etq-ent e))
    (vla-move (vlax-ename->vla-object t1) (vlax-3d-point p0) (vlax-3d-point p1)))
  (if (and (setq a (iel:api-get opts "ang" nil)) (= (cdr (assoc 0 (entget e))) "INSERT"))
    (vla-put-rotation o (* pi (/ (iel:api-num a 0.0) 180.0))))
  (if (= (iel:dat-v (iel:dat e) "TIPO" "") "CAN") (iel:canal-obj e) (iel:api-salida-obj e)))

;; borra salidas y su etiqueta ligada
(defun iel:api-borrar (hs / n e t1)
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (setq n 0)
  (foreach h hs
    (setq e (iel:api-ent h))
    (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
    (if (and (iel:es-iel e) (setq t1 (iel:etq-ent e))) (entdel t1))
    (entdel e)
    (setq n (1+ n)))
  n)

;; (iel:api-reconocer opts)  opts: handles (si no, todo el modelo) o p1 p2 (ventana)
(defun iel:api-reconocer (opts / hs p1 p2 ss i e)
  (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
  (setq hs (iel:api-get opts "handles" nil) p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil))
  (cond
    (hs (setq ss (ssadd)) (foreach h hs (ssadd (iel:api-ent h) ss)))
    (T
     (if (or p1 p2) (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2)))
     (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
       (if p1
         (repeat (setq i (sslength ss))
           (setq e (ssname ss (setq i (1- i))))
           (if (not (iel:api-en-ventana e p1 p2)) (ssdel e ss)))))))
  (if (and (not hs) (not p1))
    (iel:api-aviso "Se revisó todo el modelo: los símbolos de simbologías y detalles también cuentan; use una ventana (p1 p2) para solo las plantas."))
  (iel:reconocer-ss ss))

;; resumen por tablero y circuito; opts: csv (T = guarda <dibujo>_circuitos.csv)
(defun iel:api-resumen (opts / filas tot sin f fh)
  (setq filas (iel:resumen-filas) tot 0.0 sin 0)
  (foreach r filas
    (setq tot (+ tot (nth 3 r)))
    (if (= (nth 1 r) "") (setq sin (+ sin (nth 2 r)))))
  (if (and (iel:api-sino (iel:api-get opts "csv" nil)) (= (getvar "DWGTITLED") 1)
           (setq f (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")) "_circuitos.csv"))
           (setq fh (iel:open f "w")))
    (progn
      (write-line "Tablero,Circuito,Salidas,Carga W,Detalle" fh)
      (foreach r filas
        (write-line (strcat (nth 0 r) "," (nth 1 r) "," (itoa (nth 2 r)) "," (iel:num (nth 3 r)) ",\"" (nth 4 r) "\"") fh))
      (close fh))
    (setq f nil))
  (iel:api-obj
    (list (cons "circuitos" (iel:api-lista (mapcar '(lambda (r) (iel:api-obj (list (cons "tablero" (nth 0 r)) (cons "circuito" (nth 1 r))
                                                                                  (cons "salidas" (nth 2 r)) (cons "w" (nth 3 r))
                                                                                  (cons "detalle" (nth 4 r)))))
                                                   filas)))
          (cons "carga_total_w" tot) (cons "salidas_sin_circuito" sin) (cons "csv" f))))

(defun iel:api-etiquetas () (iel:etq-todas))

;; (iel:api-simbologia punto opts)  opts: plano ("Alumbrado" "Contactos" "Fuerza" o "Todo")
(defun iel:api-simbologia (p opts / pl n)
  (setq p (iel:api-pt p) pl (iel:api-txt (iel:api-get opts "plano" "Todo")))
  (setq pl (cond ((wcmatch (strcase pl) "ALUM*") "Alumbrado") ((wcmatch (strcase pl) "CONT*") "Contactos")
                 ((wcmatch (strcase pl) "FUER*") "Fuerza") (T nil)))
  (if (not (setq n (iel:simbologia pl p)))
    (iel:api-falla "No hay símbolos IEL de ese tipo en el dibujo."))
  n)

;;; ---------------------------------------------------------------------------
;;;  CANALIZACIONES (API 1.1)
;;; ---------------------------------------------------------------------------
;; texto de una lista o cadena: ("TA.3" "TA.5") -> "TA.3, TA.5"
(defun iel:api-txt-lista (v sep)
  (if (and v (listp v) (not (and (cdr v) (atom (cdr v)))))
    (iel:join (mapcar 'iel:api-txt v) sep)
    (iel:api-txt v)))
(defun iel:api-canal-pts (pts / l)
  (if (not (and (listp pts) (listp (car pts))))
    (iel:api-falla "puntos debe ser una lista de puntos ((x y) (x y) ...)."))
  (setq l (mapcar 'iel:api-pt pts))
  (if (< (length l) 2) (iel:api-falla "Una canalización necesita al menos 2 puntos."))
  l)
;; datos de la canalización: los de d0 (o los de omisión) cambiados por opts
(defun iel:canal-datos (opts d0 / d v x)
  (setq d (if d0 d0 (list (cons "TIPO" "CAN") (cons "CAN" "LOSA") (cons "D" (itoa (iel:cfg "CAND" 16)))
                          (cons "CURVAS" "RADIO") (cons "ETQON" "1"))))
  (if (setq v (iel:api-get opts "tipo" nil))
    (progn
      (setq x (strcase (iel:api-txt v)))
      (if (not (member x '("LOSA" "PISO"))) (iel:api-falla "tipo debe ser LOSA o PISO."))
      (setq d (iel:dat-sub d "CAN" x))))
  (if (and (setq v (iel:api-get opts "diametro" nil)) (not (and (= (type v) 'STR) (wcmatch (strcase v) "AUTO*"))))
    (progn
      (setq x (fix (+ 0.5 (iel:api-num v 0.0))))
      (if (not (member x *iel-diam-tubo*))
        (iel:api-falla (strcat "Diámetro " (itoa x) " mm no está en la tabla: "
                               (iel:join (mapcar 'itoa *iel-diam-tubo*) ", ") " mm.")))
      (iel:setcfg "CAND" x)
      (setq d (iel:dat-sub d "D" (itoa x)))))
  (if (setq v (assoc "circuitos" (mapcar '(lambda (p) (if (and (listp p) (= (type (car p)) 'STR)) (cons (strcase (car p) T) (cdr p)) p))
                                         (if (listp opts) opts nil))))
    (setq d (iel:dat-sub d "CTOS" (strcase (iel:api-txt-lista (cdr v) ", ")))))
  (if (setq v (assoc "cables" (mapcar '(lambda (p) (if (and (listp p) (= (type (car p)) 'STR)) (cons (strcase (car p) T) (cdr p)) p))
                                      (if (listp opts) opts nil))))
    (setq d (iel:dat-sub d "CAB" (iel:api-txt-lista (cdr v) " + "))))
  (if (setq v (iel:api-get opts "curvas" nil))
    (progn
      (setq x (strcase (iel:api-txt v)))
      (setq x (cond ((wcmatch x "RADIO*") "RADIO") ((wcmatch x "ARCO*") "ARCO") ((wcmatch x "NO,RECT*,NINGUNA,SIN") "NO")
                    (T (iel:api-falla "curvas debe ser RADIO, ARCO o NO."))))
      (setq d (iel:dat-sub d "CURVAS" x))))
  (if (setq v (iel:api-get opts "bulge" nil))
    (setq d (iel:dat-sub d "BULGE" (if (listp v) (iel:join (mapcar '(lambda (b) (rtos (iel:api-num b 0.0) 2 4)) v) ",")
                                     (rtos (iel:api-num v 0.25) 2 4)))))
  (if (assoc "etiqueta" (mapcar '(lambda (p) (if (and (listp p) (= (type (car p)) 'STR)) (cons (strcase (car p) T) (cdr p)) p))
                                (if (listp opts) opts nil)))
    (setq d (iel:dat-sub d "ETQON" (if (iel:api-sino (iel:api-get opts "etiqueta" nil)) "1" "0"))))
  (if (setq v (iel:api-get opts "texto" nil)) (setq d (iel:dat-sub d "TXT" (iel:api-txt v))))
  ;; diámetro por llenado: automático si no se dio (y hay cables) o si se pidió AUTO; si se dio y no alcanza, aviso
  (setq v (iel:api-get opts "diametro" nil))
  (iel:canal-diam-auto d (or (and (= (type v) 'STR) (wcmatch (strcase v) "AUTO*"))
                             (and (not v) (iel:api-get opts "cables" nil)))))
;; revisa (y si auto, fija) el diámetro de d por el llenado de sus cables; devuelve d
(defun iel:canal-diam-auto (d auto / cl ar dm)
  (setq cl (iel:cables-lista (iel:dat-v d "CAB" "")))
  (if (cadr cl) (iel:api-aviso (strcat "No se entendieron estos cables (use «2-12, 1-12d»): " (iel:join (cadr cl) ", "))))
  (if (car cl)
    (progn
      (setq ar (iel:cables-area (car cl)) dm (iel:diam-min (car ar) (cadr ar)))
      (cond
        ((not dm) (iel:api-aviso (strcat "Los cables (" (rtos (car ar) 2 1) " mm²) no caben ni en tubo de 53 mm: divida la ruta."))
                  (if auto (setq d (iel:dat-sub d "D" "53"))))
        (auto (setq d (iel:dat-sub d "D" (itoa dm))))
        ((< (atoi (iel:dat-v d "D" "0")) dm)
         (iel:api-aviso (strcat "Con esos cables el tubo debe ser de " (itoa dm) " mm como mínimo (llenado NOM)."))))))
  d)
;; % de llenado del tubo con sus cables (nil si no hay cables legibles)
(defun iel:canal-llenado (d / cl ar t1)
  (setq cl (car (iel:cables-lista (iel:dat-v d "CAB" ""))))
  (if (and cl (setq t1 (assoc (atoi (iel:dat-v d "D" "0")) *iel-area-tubo*)))
    (progn (setq ar (iel:cables-area cl)) (iel:api-r (* 100.0 (/ (car ar) (cdr t1)))))))

;; datos de una canalización para el JSON
(defun iel:canal-obj (e / d vs)
  (setq d (iel:dat e) vs (iel:canal-verts e))
  (iel:api-obj
    (list (cons "handle" (iel:handle e)) (cons "tipo" (iel:dat-v d "CAN" ""))
          (cons "diametro" (atoi (iel:dat-v d "D" "0"))) (cons "circuitos" (iel:dat-v d "CTOS" ""))
          (cons "cables" (iel:dat-v d "CAB" "")) (cons "curvas" (iel:dat-v d "CURVAS" ""))
          (cons "capa" (cdr (assoc 8 (entget e))))
          (cons "longitud" (iel:api-r (vlax-curve-getdistatparam e (vlax-curve-getendparam e))))
          (cons "puntos" (mapcar 'iel:api-ptj (iel:canal-puntos e)))
          (cons "vertices" (mapcar '(lambda (v) (append (iel:api-ptj (car v)) (list (iel:api-r (cadr v))))) vs))
          (cons "etiqueta" (iel:handle (iel:etq-ent e))) (cons "texto" (iel:canal-texto d))
          (cons "llenado_pct" (iel:canal-llenado d)))))

;; (iel:api-canal puntos opts)  opts: tipo (LOSA|PISO), diametro (16 21 27 35 41 53), circuitos, cables,
;;   curvas (RADIO = curvas con el radio de la NOM en cada quiebre | ARCO = tramos curvos con bulge | NO),
;;   bulge (número o lista, para ARCO), etiqueta (T|NO), texto (etiqueta propia)
(defun iel:api-canal (pts opts)
  (setq pts (iel:api-canal-pts pts))
  (iel:canal-obj (iel:canal-hacer nil pts (iel:canal-datos opts nil))))

;; (iel:api-mod-canal handle opts)  opts: puntos | dx dy, y los mismos datos que iel:api-canal.
;; Conserva el handle; sin puntos rehace la geometría desde sus puntos de control actuales.
(defun iel:api-mod-canal (h opts / e d pts dx dy)
  (setq e (iel:api-ent h) d (iel:dat e))
  (if (/= (iel:dat-v d "TIPO" "") "CAN") (iel:api-falla (strcat h ": no es una canalización IEL.")))
  (setq pts (if (iel:api-get opts "puntos" nil) (iel:api-canal-pts (iel:api-get opts "puntos" nil)) (iel:canal-puntos e)))
  (setq dx (iel:api-num (iel:api-get opts "dx" nil) 0.0) dy (iel:api-num (iel:api-get opts "dy" nil) 0.0))
  (if (or (/= dx 0.0) (/= dy 0.0))
    (setq pts (mapcar '(lambda (p) (list (+ (car p) dx) (+ (cadr p) dy))) pts)))
  (iel:canal-obj (iel:canal-hacer e pts (iel:canal-datos opts d))))

;; (iel:api-canales opts)  opts: handles | p1 p2 (algún vértice dentro), circuito (texto que contenga)
(defun iel:api-canales (opts / hs p1 p2 cto l r ss i e n)
  (setq hs (iel:api-get opts "handles" nil) p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil)
        cto (strcase (iel:api-txt (iel:api-get opts "circuito" ""))))
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (if (or p1 p2) (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2)))
  (setq l (if hs (mapcar 'iel:api-ent hs) (iel:canales)))
  (foreach e l
    (if (and (= (iel:dat-v (iel:dat e) "TIPO" "") "CAN")
             (or (= cto "") (vl-string-search cto (strcase (iel:dat-v (iel:dat e) "CTOS" ""))))
             (or (not p1)
                 (vl-some '(lambda (v) (and (<= (min (car p1) (car p2)) (car (car v)) (max (car p1) (car p2)))
                                            (<= (min (cadr p1) (cadr p2)) (cadr (car v)) (max (cadr p1) (cadr p2)))))
                          (iel:canal-verts e))))
      (setq r (cons (iel:canal-obj e) r))))
  ;; polilíneas en capas de canalización sin datos IEL (dibujadas a mano)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE,POLYLINE,LINE,ARC") (410 . "Model") (8 . "IE-CANLZ*"))))
    (repeat (setq i (sslength ss))
      (if (not (iel:es-iel (ssname ss (setq i (1- i))))) (setq n (1+ n)))))
  (iel:api-obj (list (cons "canalizaciones" (iel:api-lista (reverse r))) (cons "sin_datos_iel" n))))

;;; ---------------------------------------------------------------------------
;;;  BORRAR ENTIDADES CUALESQUIERA (limpieza de tuberías y textos que no son IEL)
;;; ---------------------------------------------------------------------------
;; contorno de e dentro de la ventana (cruce = T: basta que la toque)
(defun iel:ent-en-ventana (e p1 p2 cruce / o mn mx x1 y1 x2 y2 p)
  (setq x1 (min (car p1) (car p2)) x2 (max (car p1) (car p2)) y1 (min (cadr p1) (cadr p2)) y2 (max (cadr p1) (cadr p2)))
  (setq o (vlax-ename->vla-object e))
  (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list o 'mn 'mx)))
    (and (setq p (cdr (assoc 10 (entget e)))) (<= x1 (car p) x2) (<= y1 (cadr p) y2))
    (progn
      (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
      (if cruce
        (and (<= (car mn) x2) (>= (car mx) x1) (<= (cadr mn) y2) (>= (cadr mx) y1))
        (and (>= (car mn) x1) (<= (car mx) x2) (>= (cadr mn) y1) (<= (cadr mx) y2))))))

;; (iel:api-borrar-ent opts)  opts: handles | capas ("A,B" o lista, con comodines) + p1 p2,
;;   modo (DENTRO = completa dentro | CRUCE = la toca), tipos ("LWPOLYLINE,TEXT"...), contar (T = solo cuenta)
(defun iel:api-borrar-ent (opts / hs capas p1 p2 modo tipos contar fl ss i e l n nb cuenta tp t1)
  (setq hs (iel:api-get opts "handles" nil) p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil)
        capas (iel:api-txt-lista (iel:api-get opts "capas" nil) ",")
        tipos (strcase (iel:api-txt-lista (iel:api-get opts "tipos" nil) ","))
        modo (strcase (iel:api-txt (iel:api-get opts "modo" "DENTRO")))
        contar (iel:api-sino (iel:api-get opts "contar" nil)))
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (cond
    (hs (setq l (mapcar 'iel:api-ent hs)))
    ((= capas "") (iel:api-falla "Indique handles, o capas con una ventana p1 p2."))
    ((not (and p1 p2)) (iel:api-falla "Con capas hace falta la ventana p1 p2 (para no borrar la capa completa por error)."))
    (T
     (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2))
     (setq fl (list (cons 8 capas) '(410 . "Model")))
     (if (/= tipos "") (setq fl (cons (cons 0 tipos) fl)))
     (if (setq ss (ssget "_X" fl))
       (repeat (setq i (sslength ss))
         (setq e (ssname ss (setq i (1- i))))
         (if (iel:ent-en-ventana e p1 p2 (= modo "CRUCE")) (setq l (cons e l)))))))
  (setq n 0 nb 0)
  (foreach e l
    (if (entget e)
      (progn
        (setq tp (cdr (assoc 0 (entget e))))
        (setq cuenta (if (assoc tp cuenta) (subst (cons tp (1+ (cdr (assoc tp cuenta)))) (assoc tp cuenta) cuenta)
                       (cons (cons tp 1) cuenta)))
        (if (not contar)
          (progn
            (setq t1 (if (iel:es-iel e) (iel:etq-ent e)))
            (if (entdel e)
              (progn (setq n (1+ n)) (if (and t1 (entget t1)) (entdel t1)))
              (setq nb (1+ nb))))))))
  (if (> nb 0) (iel:api-aviso (strcat (itoa nb) " entidad(es) no se borraron (capa bloqueada).")))
  (iel:api-obj (list (cons "encontradas" (length l)) (cons "borradas" n) (cons "solo_contar" (if contar T 'FALSE))
                     (cons "por_tipo" (if cuenta (iel:api-obj (reverse cuenta)) 'VACIO)))))

;;; ---------------------------------------------------------------------------
;;;  TABLERO DE REFERENCIA Y PUNTO BASE DE BLOQUES
;;; ---------------------------------------------------------------------------
;; (iel:api-tablero-ref clave punto opts)  opts: ang. El mismo tablero en otra planta: solo se ve.
(defun iel:api-tablero-ref (clave p opts / e)
  (setq clave (strcase (iel:api-txt clave)) p (iel:api-pt p))
  (if (not (member clave (mapcar 'car (iel:tableros))))
    (iel:api-falla (strcat "No hay tablero " clave " en el dibujo: póngalo primero con iel:api-tablero.")))
  (if (not (setq e (iel:tabref-insertar clave p (iel:api-ang opts 0.0))))
    (iel:api-falla "No se pudo insertar la referencia del tablero."))
  (iel:api-salida-obj e))

;; (iel:api-centrar opts)  opts: bloques (nombres; por omisión los de apagadores, control de ventilador y fotocelda)
(defun iel:api-centrar (opts / bs)
  (setq bs (iel:api-get opts "bloques" nil))
  (if (= (type bs) 'STR) (setq bs (list bs)))
  (if (not bs) (setq bs (iel:blk-centrar-def)))
  (iel:api-lista
    (mapcar '(lambda (b / r) (setq r (iel:blk-centrar (iel:api-txt b)))
               (iel:api-obj (list (cons "bloque" (nth 0 r)) (cons "estado" (nth 1 r))
                                  (cons "desplazamiento" (iel:api-r (nth 2 r))) (cons "inserciones" (nth 3 r)))))
            bs)))

;;; ---------------------------------------------------------------------------
;;;  TUBERÍA QUE SUBE O BAJA ENTRE PLANTAS (API 1.2)
;;; ---------------------------------------------------------------------------
;; texto de la etiqueta del tiro: «SUBE A AZOTEA  TA.14-16  2-12, 1-12d  Ø16 mm»
(defun iel:tiro-texto (d / tx)
  (setq tx (iel:dat-v d "TXT" ""))
  (if (/= tx "") tx
    (iel:join (vl-remove "" (list (iel:trim (strcat (iel:dat-v d "TIPO" "") " " (iel:dat-v d "DEST" "")))
                                  (iel:dat-v d "CTOS" "") (iel:dat-v d "CAB" "")
                                  (strcat "%%c" (iel:dat-v d "D" "16") " mm")))
              "  ")))
(defun iel:tiro-etq (e / d t1 p o)
  (setq d (iel:dat e))
  (if (setq t1 (iel:etq-ent e)) (entdel t1))
  (if (= (iel:dat-v d "ETQON" "1") "1")
    (progn
      (setq p (cdr (assoc 10 (entget e))))
      (setq t1 (iel:txt (list (+ (car p) (* 0.4 (iel:fsimb))) (+ (cadr p) (* 0.3 (iel:fsimb))))
                        (iel:txh) 0.0 (iel:tiro-texto d) (iel:capa-k "CANT") "BL"))
      (iel:api-ligar-etq e t1))
    (if t1 (iel:dat-set e '(("ETQ" . "")))))
  e)

;; (iel:api-tiro punto opts)  opts: sentido (SUBE|BAJA), destino («A AZOTEA», «DE PLANTA BAJA»), circuitos, cables,
;;   diametro (o AUTO), ang, etiqueta, texto, handle (cambia uno ya puesto en vez de poner otro)
(defun iel:api-tiro (p opts / h e d sen k blk d0)
  (setq h (iel:api-get opts "handle" nil))
  (if h
    (progn
      (setq e (iel:api-ent h) d0 (iel:dat e))
      (if (not (member (iel:dat-v d0 "TIPO" "") '("SUBE" "BAJA"))) (iel:api-falla (strcat h ": no es una subida o bajada.")))
      (if (and (iel:api-get opts "sentido" nil)
               (/= (strcase (iel:api-txt (iel:api-get opts "sentido" nil))) (iel:dat-v d0 "TIPO" "")))
        (iel:api-falla "Para cambiar de SUBE a BAJA bórrelo y póngalo otra vez.")))
    (progn
      (setq p (iel:api-pt p) sen (strcase (iel:api-txt (iel:api-get opts "sentido" "SUBE"))))
      (if (not (member sen '("SUBE" "BAJA"))) (iel:api-falla "sentido debe ser SUBE o BAJA."))
      (setq k (iel:tipo sen) blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
      (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (nth 4 k) (iel:fsimb)) (iel:capa-k "CANS") nil)))
        (iel:api-falla (strcat "No se pudo insertar " blk ".")))
      (setq d0 (list (cons "TIPO" sen) (cons "BLK" blk) (cons "D" (itoa (iel:cfg "CAND" 16))) (cons "ETQON" "1")))))
  (setq d (iel:canal-datos opts d0))
  (if (iel:api-get opts "destino" nil) (setq d (iel:dat-sub d "DEST" (strcase (iel:api-txt (iel:api-get opts "destino" nil))))))
  (iel:dat-put e d)
  (iel:tiro-etq e)
  (iel:api-salida-obj e))

;; (iel:api-anotativo opts)  opts: escala (agrega «IEL 1:n» a los textos anotativos) | desactivar T.
;; Sin opciones: activa y convierte a anotativos los textos IEL ya dibujados.
(defun iel:api-anotativo (opts / s nm)
  (cond
    ((iel:api-sino (iel:api-get opts "desactivar" nil))
     (iel:setcfg "ANOT" nil)
     (iel:api-obj (list (cons "anotativo" 'FALSE))))
    ((setq s (iel:api-get opts "escala" nil))
     (if (not (setq nm (iel:escala-crear (iel:api-num s 0.0)))) (iel:api-falla "No se pudo crear esa escala."))
     (iel:api-obj (list (cons "escala" nm) (cons "textos" (iel:anot-agregar-escala nm)))))
    (T
     (iel:setcfg "ANOT" T)
     (setq *iel-anot-listo* nil)
     (if (not (iel:anot-preparar)) (iel:api-falla "No se pudo crear la escala de anotación."))
     (setq s (iel:anot-convertir))
     (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
     (iel:api-obj (list (cons "anotativo" T) (cons "escala" (iel:esc-nombre (iel:esc))) (cons "convertidos" s)
                        (cons "escalas_iel" (iel:escalas-crear-todas)))))))

;;; ---------------------------------------------------------------------------
;;;  INSERTAR UN DXF O DWG (cuadros, unifilares y detalles armados fuera) (API 1.3)
;;; ---------------------------------------------------------------------------
;; inserta el archivo como bloque temporal; devuelve el objeto o nil
(defun iel:archivo-insertar (f p sc ang / ins0 o r e0)
  (setq ins0 (getvar "INSUNITS"))
  (setvar "INSUNITS" 0)
  (setq o (vl-catch-all-apply 'vla-insertblock (list (iel:space) (vlax-3d-point p) f sc sc sc ang)))
  (if (vl-catch-all-error-p o)
    ;; DXF: -INSERT también lo acepta en AutoCAD reciente
    (progn
      (setq e0 (entlast) o nil)
      (setq r (vl-catch-all-apply 'vl-cmdf
                (list "_.-INSERT" f "_S" (rtos sc 2 8) "_R" (angtos ang 0 8) "_non" (trans p 0 1))))
      (iel:cmd-fin)
      (if (and (not (vl-catch-all-error-p r)) (entlast) (not (eq (entlast) e0))
               (= (cdr (assoc 0 (entget (entlast)))) "INSERT"))
        (setq o (vlax-ename->vla-object (entlast))))))
  (setvar "INSUNITS" ins0)
  o)
;; DXF -> DWG temporal abriéndolo en AutoCAD (último recurso)
(defun iel:dxf-a-dwg (f / docs cur d dwg)
  (setq dwg (vl-filename-mktemp "ielins" nil ".dwg") docs (vla-get-documents *iel-acad*) cur (iel:doc))
  (setq d (vl-catch-all-apply 'vla-open (list docs f :vlax-true)))
  (if (not (vl-catch-all-error-p d))
    (progn
      (vl-catch-all-apply 'vla-saveas (list d dwg))
      (vl-catch-all-apply 'vla-close (list d :vlax-false))
      (vl-catch-all-apply 'vla-activate (list cur))))
  (if (findfile dwg) dwg))

;; (iel:api-insertar-archivo ruta punto opts)  opts: escala (1), ang (grados), explotar (T), capa (para lo que
;; venga en la capa 0). Inserta el DXF/DWG con su origen en punto, lo explota (cada objeto conserva su capa) y
;; borra la definición de bloque temporal. Devuelve cuántos objetos, sus capas y el contorno.
(defun iel:api-insertar-archivo (f p opts / ext sc ang o objs nb blk capas mn mx x0 y0 x1 y1 tmp lay0 n)
  (setq f (iel:api-txt f) ext (strcase (cond ((vl-filename-extension f)) (""))))
  (if (not (member ext '(".DWG" ".DXF"))) (iel:api-falla "Solo se insertan archivos .dwg o .dxf."))
  (if (not (findfile f)) (iel:api-falla (strcat "No existe el archivo " f)))
  (setq p (iel:api-pt p) sc (iel:api-num (iel:api-get opts "escala" nil) 1.0) ang (iel:api-ang opts 0.0)
        lay0 (iel:api-txt (iel:api-get opts "capa" "")))
  (setq nb (vl-filename-base f))
  (if (tblsearch "BLOCK" nb)
    ;; copia con otro nombre para no tomar una definición vieja del mismo nombre
    (progn
      (setq tmp (vl-filename-mktemp "ielins" nil ext))
      (vl-file-copy f tmp)
      (setq f tmp nb (vl-filename-base tmp))))
  (if (not (setq o (iel:archivo-insertar f p sc ang)))
    (if (and (= ext ".DXF") (setq tmp (iel:dxf-a-dwg f)))
      (setq nb (vl-filename-base tmp) o (iel:archivo-insertar tmp p sc ang))))
  (if (not o) (iel:api-falla (strcat "AutoCAD no pudo insertar " f ". Pruebe guardarlo como DWG.")))
  (if (/= lay0 "") (progn (iel:capa lay0 7 "Continuous" -3 "Insertado por IEL") (vla-put-layer o lay0)))
  (setq blk (vla-get-name o))
  (cond
    ((iel:api-sino (iel:api-get opts "explotar" T))
     (setq objs (vl-catch-all-apply 'vlax-invoke (list o 'Explode)))
     (if (vl-catch-all-error-p objs)
       (progn (iel:api-aviso "No se pudo explotar: queda como bloque.") (setq objs (list o)))
       (progn
         (vla-delete o)
         (vl-catch-all-apply 'vla-delete (list (vla-item (vla-get-blocks (iel:doc)) blk))))))
    (T (setq objs (list o))))
  (if (and tmp (findfile tmp)) (vl-file-delete tmp))
  (setq n 0)
  (foreach x objs
    (setq n (1+ n))
    (if (not (member (vla-get-layer x) capas)) (setq capas (cons (vla-get-layer x) capas)))
    (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list x 'mn 'mx))))
      (progn
        (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
        (setq x0 (if x0 (min x0 (car mn)) (car mn)) y0 (if y0 (min y0 (cadr mn)) (cadr mn))
              x1 (if x1 (max x1 (car mx)) (car mx)) y1 (if y1 (max y1 (cadr mx)) (cadr mx))))))
  (iel:api-obj
    (list (cons "objetos" n) (cons "explotado" (if (and objs (not (equal objs (list o)))) T 'FALSE))
          (cons "capas" (iel:api-lista (acad_strlsort capas)))
          (cons "p1" (if x0 (iel:api-ptj (list x0 y0)))) (cons "p2" (if x1 (iel:api-ptj (list x1 y1)))))))
