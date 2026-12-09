;;; ===========================================================================
;;;  IHS - Instalaciones Hidrosanitarias, Pluviales y de Gas para AutoCAD 2017-2027
;;;  Archivo: IHS.lsp  (generado a partir de /src)
;;;  Carga:  APPLOAD -> IHS.lsp   (o agregar al "Conjunto de inicio")
;;;  Comando principal: IHS
;;; ===========================================================================
(vl-load-com)
(setq *ihs-ver* "2.2.3")
(setq *ihs-acad* (vlax-get-acad-object))
(defun ihs:doc () (vla-get-activedocument *ihs-acad*))
(defun ihs:space () (vla-get-block (vla-get-activelayout (ihs:doc))))

;;; Carpeta donde está IHS.lsp (si está en la ruta de búsqueda de soporte)
(setq *ihs-dir*
  (if (findfile "IHS.lsp") (vl-filename-directory (findfile "IHS.lsp")) nil))

;;; ---------------------------------------------------------------------------
;;;  CONFIGURACIÓN (se guarda dentro del DWG)
;;; ---------------------------------------------------------------------------
;; vlax-ldata no acepta nil como valor: un «no» se guarda como la marca "<no>"
(defun ihs:cfg (k def / v)
  (setq v (vlax-ldata-get "IHS_CFG" k))
  (cond ((equal v "<no>") nil) (v v) (T def)))
(defun ihs:setcfg (k v)
  (vl-catch-all-apply 'vlax-ldata-put (list "IHS_CFG" k (if v v "<no>")))
  v)

(defun ihs:esc () (ihs:cfg "ESC" 100))
;; unidades de dibujo por metro real
(defun ihs:u () (if (= (ihs:cfg "UNI" "m") "mm") 1000.0 1.0))
;; unidades de dibujo por 1 mm de papel
(defun ihs:fe () (* (ihs:esc) (ihs:u) 0.001))
(defun ihs:txh () (* (ihs:cfg "TXH" 2.0) (ihs:fe)))

;;; ---------------------------------------------------------------------------
;;;  UTILERÍAS GENERALES
;;; ---------------------------------------------------------------------------
;; AutoCAD 2021+ (LISPSYS 1): archivos de intercambio y notas en UTF-8. Los .dcl y .lin se escriben
;; con open sin codificación (MBCS/ANSI), que es lo que leen load_dialog y los tipos de línea.
;; AutoCAD 2017-2020 (sin LISPSYS o LISPSYS 0): ANSI / Windows-1252.
(defun ihs:unicode-p (/ v) (setq v (getvar "LISPSYS")) (and v (> v 0)))
(defun ihs:open (f m / r)
  (if (and (ihs:unicode-p)
           (not (vl-catch-all-error-p (setq r (vl-catch-all-apply 'open (list f m "utf8"))))))
    r
    (open f m)))
(defun ihs:rtos (x d) (rtos x 2 d))
(defun ihs:nivstr (x / s)
  ;; formato de nivel: +0.00 / -0.45 / ±0.00
  (setq s (rtos (abs x) 2 2))
  (cond ((equal x 0.0 0.004) "%%p0.00")
        ((> x 0) (strcat "+" s))
        (T (strcat "-" s))))
(defun ihs:str2lst (s del / p l)
  (while (setq p (vl-string-search del s))
    (setq l (cons (substr s 1 p) l) s (substr s (+ p 1 (strlen del)))))
  (reverse (cons s l)))
(defun ihs:join (l del / r)
  (setq r "")
  (foreach x l (setq r (if (= r "") x (strcat r del x))))
  r)
;; palabra clave de getkword escrita con varias mayúsculas para que no se repitan las letras
;; («CIego COladera»): devuelve la forma normal de la lista (strcase igual), o x si no está
(defun ihs:kw (x lst)
  (if x (cond ((car (vl-remove-if-not '(lambda (k) (= (strcase k) (strcase x))) lst))) (x))))

(defun ihs:subst-all (new old s)
  (while (vl-string-search old s) (setq s (vl-string-subst new old s)))
  s)
(defun ihs:nth-or (i l def) (if (and i (< -1 i (length l))) (nth i l) def))
(defun ihs:pos (x l / i r)
  (setq i 0)
  (foreach y l (if (and (not r) (equal x y)) (setq r i)) (setq i (1+ i)))
  r)
(defun ihs:ceil (x) (if (equal x (fix x) 1e-9) (fix x) (1+ (fix x))))
(defun ihs:polar2 (p a d) (polar p a d))
(defun ihs:mid (a b) (mapcar '(lambda (x y) (/ (+ x y) 2.0)) a b))
(defun ihs:2d (p) (list (car p) (cadr p)))
(defun ihs:3d (p) (list (car p) (cadr p) (if (caddr p) (caddr p) 0.0)))
(defun ihs:w (p) (trans p 1 0))

;; ángulo legible para textos (entre -90 y 90 grados)
(defun ihs:legible (a)
  (setq a (rem (+ a (* 4 pi)) (* 2 pi)))
  (if (and (> a (+ (/ pi 2) 1e-6)) (<= a (+ (* 1.5 pi) 1e-6))) (+ a pi) a))

;; inicio / fin de comandos (deshacer, variables, errores)
;; ihs:paso anota en qué parte va el comando, para que un error diga dónde ocurrió
(defun ihs:paso (s) (setq *ihs-paso* s))
;; termina (cancela) un comando de AutoCAD que haya quedado a medias
(defun ihs:cmd-fin (/ k)
  (setq k 0)
  (while (and (> (getvar "CMDACTIVE") 0) (< k 6)) (command) (setq k (1+ k))))
(defun ihs:start (vars)
  (setq *ihs-oldvars* (mapcar '(lambda (v) (cons v (getvar v))) (cons "CMDECHO" vars)))
  (setvar "CMDECHO" 0)
  (setq *ihs-paso* nil *ihs-anot-listo* nil *ihs-anot-no* nil *ihs-nivt-v* nil)
  (vla-startundomark (ihs:doc))
  (setq *ihs-olderr* *error*)
  (setq *error* ihs:error)
  (ihs:asegurar))
(defun ihs:end ()
  (foreach v *ihs-oldvars* (vl-catch-all-apply 'setvar (list (car v) (cdr v))))
  (vl-catch-all-apply 'vla-endundomark (list (ihs:doc)))
  (if *ihs-olderr* (setq *error* *ihs-olderr*))
  (princ))
(defun ihs:error (msg)
  (if (not (member msg '("Function cancelled" "quit / exit abort" "Función cancelada" "salir / abandonar")))
    (princ (strcat "\nIHS error: " msg (if *ihs-paso* (strcat "  [paso: " *ihs-paso* "]") ""))))
  (grtext) (redraw)
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  CREACIÓN DE ENTIDADES
;;; ---------------------------------------------------------------------------
(defun ihs:just (j)
  ;; devuelve (72 . h) (73 . v)
  (list (cons 72 (cond ((wcmatch j "?L") 0) ((wcmatch j "?C") 1) ((wcmatch j "?R") 2) (T 0)))
        (cons 73 (cond ((wcmatch j "B?") 1) ((wcmatch j "M?") 2) ((wcmatch j "T?") 3) (T 0)))))

(defun ihs:txt (pt h ang str lay j / jj e)
  (ihs:estilos)
  (setq pt (ihs:3d pt))
  (setq jj (ihs:just j))
  (if (and (ihs:anot-en lay) (setq e (ihs:txt-anot pt h ang str lay j)))
    e
    (ihs:txt-normal pt h ang str lay jj)))
(defun ihs:txt-normal (pt h ang str lay jj)
  (entmake
    (append
      (list '(0 . "TEXT") (cons 8 lay) (cons 10 pt) (cons 40 h) (cons 1 str)
            (cons 50 ang) '(7 . "IHS_TXT"))
      (if (equal jj '((72 . 0) (73 . 0)))
        '()
        (append jj (list (cons 11 pt))))))
  (entlast))

(defun ihs:mtxt (pt h w str lay / l chunks)
  (ihs:estilos)
  (setq chunks '())
  (while (> (strlen str) 250)
    (setq chunks (cons (cons 3 (substr str 1 250)) chunks)
          str (substr str 251)))
  (entmake
    (append
      (list '(0 . "MTEXT") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbMText")
            (cons 10 (ihs:3d pt)) (cons 40 h) (cons 41 w) '(71 . 1) '(7 . "IHS_TXT"))
      (reverse chunks)
      (list (cons 1 str))))
  ;; con anotativos activados, el MText de las capas IHS también es anotativo (etiqueta de registro, rótulos)
  (if (and (ihs:anot-en lay) (= (cdr (assoc 0 (entget (entlast)))) "MTEXT"))
    (vl-catch-all-apply 'ihs:anot-mtexto (list (entlast))))
  (entlast))

(defun ihs:ln (p1 p2 lay)
  (entmake (list '(0 . "LINE") (cons 8 lay) (cons 10 (ihs:3d p1)) (cons 11 (ihs:3d p2))))
  (entlast))

(defun ihs:pl (pts cerr lay / )
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
            (cons 90 (length pts)) (cons 70 (if cerr 1 0)) '(43 . 0.0))
      (mapcar '(lambda (p) (cons 10 (ihs:2d p))) pts)))
  (entlast))

(defun ihs:rect (p1 p2 lay)
  (ihs:pl (list p1 (list (car p2) (cadr p1)) p2 (list (car p1) (cadr p2))) T lay))

(defun ihs:circ (c r lay)
  (entmake (list '(0 . "CIRCLE") (cons 8 lay) (cons 10 (ihs:3d c)) (cons 40 r)))
  (entlast))

(defun ihs:solid3 (a b c lay)
  (entmake (list '(0 . "SOLID") (cons 8 lay) (cons 10 (ihs:3d a)) (cons 11 (ihs:3d b))
                 (cons 12 (ihs:3d c)) (cons 13 (ihs:3d c))))
  (entlast))

;;; ---------------------------------------------------------------------------
;;;  ESTILOS, TIPOS DE LÍNEA, CAPAS
;;; ---------------------------------------------------------------------------
(defun ihs:estilos ()
  (if (not (tblsearch "STYLE" "IHS_TXT"))
    (entmake '((0 . "STYLE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbTextStyleTableRecord")
               (2 . "IHS_TXT") (70 . 0) (40 . 0.0) (41 . 0.85) (50 . 0.0) (71 . 0)
               (42 . 2.5) (3 . "arial.ttf") (4 . ""))))
  (if (not (tblsearch "STYLE" "IHS_TIT"))
    (entmake '((0 . "STYLE") (100 . "AcDbSymbolTableRecord") (100 . "AcDbTextStyleTableRecord")
               (2 . "IHS_TIT") (70 . 0) (40 . 0.0) (41 . 1.0) (50 . 0.0) (71 . 0)
               (42 . 2.5) (3 . "arialbd.ttf") (4 . ""))))
  T)

;; Tipos de línea definidos en mm de papel (LTSCALE = factor de escala)
(setq *ihs-lin*
  '("*IHS_AC,Agua caliente __ __ __"
    "A,6,-2"
    "*IHS_RAC,Retorno de agua caliente __ . __ ."
    "A,6,-1.5,0.5,-1.5"
    "*IHS_JAB,Aguas jabonosas -- -- --"
    "A,4,-1.5"
    "*IHS_VEN,Ventilacion - - - -"
    "A,1.5,-1.5"
    "*IHS_AT,Agua tratada ---- AT ----"
    "A,10,-1,[\"AT\",STANDARD,S=1.8,R=0.0,X=0,Y=-0.9],-4"
    "*IHS_PLU,Pluvial ---- PL ----"
    "A,10,-1,[\"PL\",STANDARD,S=1.8,R=0.0,X=0,Y=-0.9],-4"
    "*IHS_GAS,Gas LP ---- G ----"
    "A,10,-1,[\"G\",STANDARD,S=1.8,R=0.0,X=0,Y=-0.9],-2.6"
    "*IHS_GN,Gas natural ---- GN ----"
    "A,10,-1,[\"GN\",STANDARD,S=1.8,R=0.0,X=0,Y=-0.9],-4.2"
    "*IHS_PCI,Contra incendio ---- CI ----"
    "A,10,-1,[\"CI\",STANDARD,S=1.8,R=0.0,X=0,Y=-0.9],-3.8"
    "*IHS_REV,Revision __  __  __"
    "A,4,-2"))

(defun ihs:tiposlinea (/ f fh lts n)
  (setq lts (vla-get-linetypes (ihs:doc)))
  (if (vl-some '(lambda (s) (and (= (substr s 1 1) "*")
                                 (not (tblsearch "LTYPE" (substr s 2 (1- (vl-string-search "," s)))))))
               *ihs-lin*)
    (progn
      (setq f (vl-filename-mktemp "ihs" nil ".lin"))
      (setq fh (open f "w"))
      (foreach s *ihs-lin* (write-line s fh))
      (close fh)
      (foreach s *ihs-lin*
        (if (= (substr s 1 1) "*")
          (progn
            (setq n (substr s 2 (1- (vl-string-search "," s))))
            (if (not (tblsearch "LTYPE" n))
              (vl-catch-all-apply 'vla-load (list lts n f))))))
      (vl-file-delete f)))
  T)

;;; capas extra (nombre color tipo grosor descripción)
(setq *ihs-capas-extra*
  '(("IH-SIMB"   5  "Continuous" 25 "Simbolos de instalacion hidraulica")
    ("IH-SIMB-AC" 1 "Continuous" 25 "Salidas de agua caliente")
    ("IS-SIMB"   34 "Continuous" 25 "Simbolos de instalacion sanitaria")
    ("IP-SIMB"   4  "Continuous" 25 "Simbolos de instalacion pluvial")
    ("IG-SIMB"   52 "Continuous" 25 "Simbolos de instalacion de gas")
    ("IH-PCI-SIMB" 10 "Continuous" 25 "Simbolos red contra incendio")
    ("IS-REG"    34 "Continuous" 35 "Registros sanitarios")
    ("IS-PERFIL" 34 "Continuous" 25 "Corte longitudinal de drenaje")
    ("I-NIVELES" 7  "Continuous" 18 "Niveles y cotas de instalaciones")
    ("I-MARCOS"  8  "Continuous" 13 "Marcos de planta para el calculo (no se imprime)")
    ("I-ANOTA"   7  "Continuous" 18 "Anotaciones generales de instalaciones")
    ("I-TABLAS"  7  "Continuous" 18 "Tablas, cuadros y memorias")
    ("I-NOTAS"   7  "Continuous" 18 "Notas generales")
    ("I-CAJETIN" 7  "Continuous" 35 "Marco y cajetin")
    ("I-CAJETIN-DELG" 8 "Continuous" 13 "Lineas delgadas del cajetin")
    ("I-REVISION" 1 "IHS_REV" 35 "Recuadros y notas de revision (rojo True Color 230,0,0)")
    ("I-DETALLE" 7 "Continuous" 0 "Llamadas a detalle (el grueso va en la polilinea)")
    ("IH-CISTERNA" 5 "Continuous" 35 "Cisternas y tanques a contorno real")))

(defun ihs:capa (nm col lt lw desc / lay)
  (if (not (tblsearch "LAYER" nm))
    (progn
      (if (not (tblsearch "LTYPE" lt)) (ihs:tiposlinea))
      (setq lay (vla-add (vla-get-layers (ihs:doc)) nm))
      (vla-put-color lay col)
      (if (tblsearch "LTYPE" lt) (vla-put-linetype lay lt))
      (vl-catch-all-apply 'vla-put-lineweight (list lay lw))
      (vl-catch-all-apply 'vla-put-description (list lay desc))
      (if (ihs:cfg "RGB" T) (vl-catch-all-apply 'ihs:capa-rgb (list nm)))))
  nm)

(defun ihs:capa-extra (nm / d)
  (if (setq d (assoc nm *ihs-capas-extra*))
    (apply 'ihs:capa d)
    (ihs:capa nm 7 "Continuous" 18 "IHS")))

(defun ihs:asegurar ()
  (ihs:estilos)
  (ihs:tiposlinea)
  (if (not (tblsearch "APPID" "IHS")) (regapp "IHS"))
  (if (not (tblsearch "APPID" "IHS_ETQ")) (regapp "IHS_ETQ"))
  (if (not (tblsearch "APPID" "IHS_REG")) (regapp "IHS_REG"))
  (if (not (tblsearch "APPID" "IHS_SIMB")) (regapp "IHS_SIMB"))
  (if (not (tblsearch "APPID" "IHS_NIV")) (regapp "IHS_NIV"))
  (if (not (ihs:cfg "INIT" nil))
    (progn (ihs:escala-vars) (ihs:setcfg "INIT" T)))
  T)

(defun ihs:escala-vars ()
  ;; con objetos anotativos la escala de anotación del modelo ya escala los tipos de línea (MSLTSCALE)
  (setvar "LTSCALE" (if (ihs:anot-p) 1.0 (ihs:fe)))
  (setvar "PSLTSCALE" 1)
  (vl-catch-all-apply 'setvar (list "MSLTSCALE" 1))
  (setvar "CELTSCALE" 1.0)
  (setvar "LWDISPLAY" 1))
