;;; ---- 00_core.lsp ----
;;; ===========================================================================
;;;  IHS - Instalaciones Hidrosanitarias, Pluviales y de Gas para AutoCAD 2017-2027
;;;  Archivo: IHS.lsp  (generado a partir de /src)
;;;  Carga:  APPLOAD -> IHS.lsp   (o agregar al "Conjunto de inicio")
;;;  Comando principal: IHS
;;; ===========================================================================
(vl-load-com)
(setq *ihs-ver* "2.2.7")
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

;;; ---- 05_anot.lsp ----
;;; ===========================================================================
;;;  ESCALA DEL DIBUJO: OBJETOS ANOTATIVOS, REESCALADO Y COLORES RGB
;;;   - Anotativo (IHSANOTATIVO o IHSCONFIG): textos de etiquetas y niveles y los
;;;     símbolos se crean anotativos con la escala «IHS 1:xx» (1 mm de papel =
;;;     escala × unidades). En cada ventana del layout se elige su escala IHS y
;;;     los textos y símbolos toman el tamaño correcto (planta 1:75, detalle 1:15).
;;;   - Sin anotativo: al cambiar la escala en IHSCONFIG se reescalan los textos y
;;;     símbolos ya dibujados.
;;;   - IHSCOLORES: capas IHS en True Color (RGB) o en color índice.
;;; ===========================================================================

;; *ihs-anot-no*: mientras se dibujan las piezas de un grupo que después se vuelve bloque anotativo
(defun ihs:anot-p () (and (not *ihs-anot-no*) (ihs:cfg "ANOT" nil)))

;; capas IHS cuyos textos y símbolos van a escala (no tablas, notas ni cajetín)
(setq *ihs-capas-escala* "IH-*,IS-*,IP-*,IG-*,I-NIVELES,I-ANOTA,I-DETALLE,I-REVISION,I-ROTULOS")
(defun ihs:capa-escala-p (lay) (and lay (wcmatch (strcase lay) *ihs-capas-escala*)))
;; ¿se crea anotativo un objeto en esta capa?
(defun ihs:anot-en (lay) (and (ihs:anot-p) (= (getvar "TILEMODE") 1) (ihs:capa-escala-p lay)))

;;; ---------------------------------------------------------------- escalas --
(defun ihs:esc-nombre (esc) (strcat "IHS 1:" (itoa (fix esc))))
(defun ihs:escala-existe (nm / d e r)
  (if (setq d (dictsearch (namedobjdict) "ACAD_SCALELIST"))
    (foreach g d
      (if (and (= (car g) 350) (setq e (entget (cdr g))) (cdr (assoc 300 e))
               (= (strcase (cdr (assoc 300 e))) (strcase nm)))
        (setq r T))))
  r)
;; crea la escala de anotación «IHS 1:esc»: 1 mm de papel = esc × unidades por mm
(defun ihs:escala-crear (esc / nm)
  (setq nm (ihs:esc-nombre esc))
  (if (not (ihs:escala-existe nm))
    (progn
      (vl-catch-all-apply 'vl-cmdf
        (list "_.-SCALELISTEDIT" "_A" nm (strcat "1:" (rtos (* esc (ihs:u) 0.001) 2 6)) "_E"))
      (ihs:cmd-fin)))
  nm)

;;; ------------------------------------------------------- anotatividad --
(defun ihs:anot-xd ()
  '((-3 ("AcadAnnotative" (1000 . "AnnotativeData") (1002 . "{") (1070 . 1) (1070 . 1) (1002 . "}")))))
(defun ihs:es-anot (e) (and e (assoc -3 (entget e '("AcadAnnotative")))))

;; estilo IHS_TXT anotativo (altura en papel 0: la da cada texto)
(defun ihs:estilo-anot (/ e ts)
  (ihs:estilos)
  (setq e (tblobjname "STYLE" "IHS_TXT") ts (getvar "TEXTSTYLE"))
  (if (not (ihs:es-anot e))
    (progn
      (vl-catch-all-apply 'vl-cmdf
        (list "_.-STYLE" "IHS_TXT" (cond ((cdr (assoc 3 (entget e)))) ("arial.ttf"))
              "_Y" "_N" "0" "0.85" "0" "_N" "_N"))
      (ihs:cmd-fin)
      (if (not (ihs:es-anot e))
        (progn
          (if (not (tblsearch "APPID" "AcadAnnotative")) (regapp "AcadAnnotative"))
          (vl-catch-all-apply 'entmod (list (append (entget e) (ihs:anot-xd))))))))
  (vl-catch-all-apply 'setvar (list "TEXTSTYLE" ts))
  (ihs:es-anot e))

;; definición de bloque anotativa
(defun ihs:blk-anot (name / b br ed)
  (if (and (setq b (tblobjname "BLOCK" name)) (setq br (cdr (assoc 330 (entget b)))))
    (progn
      (setq ed (entget br '("AcadAnnotative")))
      (if (not (assoc -3 ed))
        (progn
          (if (not (tblsearch "APPID" "AcadAnnotative")) (regapp "AcadAnnotative"))
          (vl-catch-all-apply 'entmod (list (append (entget br) (ihs:anot-xd)))))))))

;; deja listo el dibujo para crear anotativos (una vez por comando)
(defun ihs:anot-preparar (/ nm)
  (if (not *ihs-anot-listo*)
    (progn
      (setq *ihs-anot-ok* (ihs:estilo-anot))
      (setq nm (ihs:escala-crear (ihs:esc)))
      (if (and (ihs:escala-existe nm) (/= (strcase (getvar "CANNOSCALE")) (strcase nm)))
        (vl-catch-all-apply 'setvar (list "CANNOSCALE" nm)))
      (setq *ihs-anot-listo* T)))
  *ihs-anot-ok*)

;; texto anotativo con el comando TEXT. h = altura en el modelo (se convierte a papel)
(defun ihs:txt-anot (pt h ang str lay j / e0 ts r e)
  (if (ihs:anot-preparar)
    (progn
      (setq e0 (entlast) ts (getvar "TEXTSTYLE"))
      (setvar "TEXTSTYLE" "IHS_TXT")
      (setq r (vl-catch-all-apply
                '(lambda ()
                   (command "_.TEXT")
                   (if (not (member j '("L" ""))) (command "_J" (strcat "_" j)))
                   (command "_non" (trans pt 0 1) (rtos (/ h (ihs:fe)) 2 4)
                            "_non" (trans (polar pt ang (ihs:fe)) 0 1) str))))
      (ihs:cmd-fin)
      (setvar "TEXTSTYLE" ts)
      (setq e (entlast))
      (cond
        ((and (not (vl-catch-all-error-p r)) e (not (eq e e0)) (= (cdr (assoc 0 (entget e))) "TEXT"))
         (entmod (subst (cons 8 lay) (assoc 8 (entget e)) (entget e)))
         e)
        (T (if (and e (not (eq e e0))) (entdel e)) nil)))))

;; símbolo anotativo con -INSERT (escala 1: la geometría del bloque está en mm de papel)
(defun ihs:insertar-anot (blk p ang / e0 av r e o)
  (if (ihs:anot-preparar)
    (progn
      (ihs:capa-desbloquear (getvar "CLAYER"))
      (ihs:blk-anot blk)
      (setq e0 (entlast) av (getvar "ATTREQ"))
      (setvar "ATTREQ" 0)
      (setq r (vl-catch-all-apply 'vl-cmdf
                (list "_.-INSERT" blk "_S" "1" "_R" "0" "_non" (trans p 0 1))))
      (ihs:cmd-fin)
      (setvar "ATTREQ" av)
      (setq e (entlast))
      (if (and e (not (eq e e0)) (= (cdr (assoc 0 (entget e))) "INSERT"))
        (progn
          (setq o (vlax-ename->vla-object e))
          (vla-rotate o (vlax-3d-point p) (- ang (vla-get-rotation o)))
          o)))))

;;; --------------------------------------------- convertir lo ya dibujado --
(defun ihs:just-de (ed / h v)
  (setq h (cond ((cdr (assoc 72 ed))) (0)) v (cond ((cdr (assoc 73 ed))) (0)))
  (cond ((= v 0) (cond ((= h 1) "C") ((= h 2) "R") ((= h 4) "M") (T "L")))
        (T (strcat (nth v '("" "B" "M" "T")) (nth (min h 2) '("L" "C" "R"))))))

(defun ihs:anot-texto (e / ed j p n xd)
  (setq ed (entget e '("*")) j (ihs:just-de ed))
  (setq p (if (= j "L") (cdr (assoc 10 ed)) (cdr (assoc 11 ed))))
  (if (setq n (ihs:txt-anot p (cdr (assoc 40 ed)) (cdr (assoc 50 ed)) (cdr (assoc 1 ed)) (cdr (assoc 8 ed)) j))
    (progn
      (if (assoc 62 ed) (entmod (append (entget n) (list (assoc 62 ed)))))
      (if (setq xd (assoc -3 ed)) (entmod (append (entget n) (list xd))))
      (entdel e)
      T)))

;; ¿se va a agrupar en un bloque anotativo lo que se dibuje en lay? (se pregunta ANTES de dibujar)
(defun ihs:anot-grupo-p (lay) (and (ihs:cfg "ANOT" nil) (= (getvar "TILEMODE") 1) (ihs:capa-escala-p lay)))
;; anotaciones de varias piezas (líneas, polilíneas con ancho, círculos, textos) que tienen tamaño de papel:
;; se juntan en un bloque anotativo «IHSANO_<handle>» con base en p, para que en cada ventana tomen el tamaño
;; de su escala igual que los textos. Las piezas deben dibujarse con *ihs-anot-no* = T (textos normales).
;; Devuelve el inserto, o nil (y deja las piezas como están) si no se pudo.
(defun ihs:anot-agrupar (ents p lay / doc nm blk arr objs r xd ins)
  (setq ents (vl-remove-if-not '(lambda (e) (and e (entget e))) ents))
  (if (and ents (ihs:anot-grupo-p lay) (ihs:anot-preparar))
    (progn
      (setq doc (ihs:doc) nm (strcat "IHSANO_" (cdr (assoc 5 (entget (car ents))))))
      (setq r (vl-catch-all-apply
                '(lambda ()
                   (setq blk (vla-add (vla-get-blocks doc) (vlax-3d-point '(0.0 0.0 0.0)) nm)
                         objs (mapcar 'vlax-ename->vla-object ents)
                         arr (vlax-make-safearray vlax-vbObject (cons 0 (1- (length objs)))))
                   (vlax-safearray-fill arr objs)
                   (vla-copyobjects doc arr blk)
                   (vlax-for o blk
                     (vla-move o (vlax-3d-point (ihs:3d p)) (vlax-3d-point '(0.0 0.0 0.0)))
                     (vla-scaleentity o (vlax-3d-point '(0.0 0.0 0.0)) (/ 1.0 (ihs:fe)))))))
      (if (not (vl-catch-all-error-p r))
        (progn
          (setq xd (assoc -3 (entget (car ents) '("*"))))
          (setq ins (vl-catch-all-apply 'ihs:insertar-anot (list nm (ihs:3d p) 0.0)))
          (if (= (type ins) 'VLA-OBJECT)
            (progn
              (vl-catch-all-apply 'vla-put-layer (list ins lay))
              (setq ins (vlax-vla-object->ename ins))
              (if xd (entmod (append (entget ins) (list xd))))
              (foreach e ents (entdel e))
              ins)))))))

;; texto de varios renglones (MText: etiqueta de registro, rótulos de bomba...) a anotativo, conservando su tamaño
(defun ihs:anot-mtexto (e / h)
  (if (and e (not (ihs:es-anot e)) (ihs:anot-preparar))
    (progn
      (setq h (cdr (assoc 40 (entget e))))
      (vl-catch-all-apply 'setpropertyvalue (list e "Annotative" 1))
      (if (and (ihs:es-anot e) h)
        (vl-catch-all-apply 'vla-put-height (list (vlax-ename->vla-object e) h)))))
  (ihs:es-anot e))

(defun ihs:anot-bloque (e / ed o blk n xd atts)
  (setq ed (entget e '("*")) o (vlax-ename->vla-object e))
  (if (and (= (vla-get-isdynamicblock o) :vlax-false)
           (equal (abs (vla-get-xscalefactor o)) (ihs:fe) (* 1e-6 (ihs:fe)))
           (not (wcmatch (ihs:blk-ihs e) "IHS_REG*")))
    (progn
      (setq blk (cdr (assoc 2 ed)) atts (ihs:getatts e))
      (if (setq n (ihs:insertar-anot blk (cdr (assoc 10 ed)) (cdr (assoc 50 ed))))
        (progn
          (vla-put-layer n (cdr (assoc 8 ed)))
          (if atts (ihs:setatts n atts))
          (if (< (vla-get-xscalefactor o) 0) (vla-put-xscalefactor n (- (vla-get-xscalefactor n))))
          (if (setq xd (assoc -3 ed)) (entmod (append (entget (vlax-vla-object->ename n)) (list xd))))
          (entdel e)
          T)))))

;; convierte a anotativos los textos IHS_TXT y los símbolos de las capas IHS del modelo
(defun ihs:anot-convertir (/ ss i e ed nt nb)
  (setq nt 0 nb 0)
  (if (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) ed (entget e))
        (if (not (ihs:es-anot e))
          (cond
            ((= (cdr (assoc 0 ed)) "MTEXT")
             (if (ihs:anot-mtexto e) (setq nt (1+ nt))))
            ((and (= (cdr (assoc 0 ed)) "TEXT") (= (strcase (cdr (assoc 7 ed))) "IHS_TXT"))
             (if (ihs:anot-texto e) (setq nt (1+ nt))))
            ((= (cdr (assoc 0 ed)) "INSERT")
             (if (vl-catch-all-apply 'ihs:anot-bloque (list e)) (setq nb (1+ nb)))))))))
  (list nt nb))

;;; IHSANOTATIVO - activa los objetos anotativos y convierte lo ya dibujado
(defun c:IHSANOTATIVO (/ k r nm s ss)
  (ihs:start '())
  (initget "Convertir Escala Quitar Ajustar Desactivar")
  (setq k (getkword "\nTextos y símbolos anotativos [Convertir el dibujo/agregar Escala/Quitar escala/Ajustar a la escala actual/Desactivar] <Convertir>: "))
  (cond
    ((= k "Ajustar")
     (setq s (ihs:escala-vieja))
     (setq s (getint (strcat "\nEscala a la que quedaron los textos y símbolos que no cambian  1:<"
                             (itoa (fix (+ 0.5 (/ (cond (s) ((ihs:fe))) (ihs:u) 0.001)))) ">: "))
           s (if s (* s (ihs:u) 0.001) (ihs:escala-vieja)))
     (if (and s (not (equal s (ihs:fe) 1e-9)))
       (progn
         (princ (strcat "\n" (itoa (ihs:ajustar-escala s)) " texto(s) y símbolo(s) llevados a 1:" (itoa (fix (ihs:esc))) "."))
         (ihs:actualizar-etq T)
         (ihs:marcar-nudos))
       (princ "\nTodo está a la escala actual; no hay nada que ajustar.")))
    ((= k "Quitar")
     (setq s (getint (strcat "\nEscala que se quita a los objetos  1:<" (itoa (fix (ihs:esc))) ">: ")))
     (if (not s) (setq s (fix (ihs:esc))))
     (setq nm (ihs:esc-nombre s))
     (princ (strcat "\nSeleccione los textos y símbolos que ya NO deben verse a " nm ": "))
     (if (setq ss (ssget))
       (progn
         (vl-catch-all-apply 'vl-cmdf (list "_.-OBJECTSCALE" ss "" "_D" nm ""))
         (ihs:cmd-fin)
         (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
         (princ (strcat "\nEscala " nm " quitada. Con ANNOALLVISIBLE = 0 esos objetos ya no se ven en las ventanas a " nm "."
                        " (Un objeto que solo tenía esa escala la conserva: AutoCAD no deja un anotativo sin escala.)")))))
    ((= k "Desactivar")
     (ihs:setcfg "ANOT" nil)
     (ihs:escala-vars)
     (princ "\nLos textos y símbolos nuevos ya no serán anotativos. Los que ya lo son se quedan así."))
    ((= k "Escala")
     (if (and (setq s (getint "\nEscala adicional  1:"))
              (> s 0))
       (progn
         (setq nm (ihs:escala-crear s))
         (princ "\nSeleccione los textos y símbolos que también se verán a esa escala <todos>: ")
         (if (not (setq ss (ssget (list (cons 8 *ihs-capas-escala*)))))
           (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*)))))
         (if ss
           (progn
             (vl-catch-all-apply 'vl-cmdf (list "_.-OBJECTSCALE" ss "" "_A" nm ""))
             (ihs:cmd-fin)
             (princ (strcat "\nEscala " nm " agregada. Úsela en la ventana del detalle.")))))))
    (T
     (ihs:setcfg "ANOT" T)
     (setq *ihs-anot-listo* nil)
     (if (ihs:anot-preparar)
       (progn
         (foreach x *ihs-escalas* (ihs:escala-crear (atof x)))
         (ihs:escala-vars)
         ;; cada ventana muestra solo lo que tiene su escala
         (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
         (setq r (ihs:anot-convertir))
         (ihs:marcar-nudos)
         (princ (strcat "\n" (itoa (car r)) " texto(s) y " (itoa (cadr r)) " símbolo(s) convertidos a anotativos."
                        "\nEn cada ventana del layout elija la escala «" (ihs:esc-nombre (ihs:esc))
                        "» (o la del detalle, por ejemplo «IHS 1:15») y use IHSANOTATIVO > Escala para"
                        " agregar esa escala a los objetos que se ven en el detalle.")))
       (progn
         (ihs:setcfg "ANOT" nil)
         (princ "\nNo se pudo hacer anotativo el estilo IHS_TXT en esta versión de AutoCAD; se deja como estaba.")))))
  (ihs:end))

;;; ------------------------------------------------------------ reescalar --
;; cambia el tamaño de los textos y símbolos IHS del modelo (no los registros, que van a tamaño real)
(defun ihs:reescalar (k / ss i e ed o p n typ)
  (setq n 0)
  (if (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) ed (entget e) typ (cdr (assoc 0 ed)) o (vlax-ename->vla-object e))
        (if (not (or (ihs:es-anot e) (and (= typ "INSERT") (wcmatch (ihs:blk-ihs e) "IHS_REG*"))))
          (progn
            (setq p (if (and (= typ "TEXT") (/= (vla-get-alignment o) 0))
                      (vlax-get o 'TextAlignmentPoint)
                      (vlax-get o 'InsertionPoint)))
            (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-scaleentity (list o (vlax-3d-point p) k))))
              (setq n (1+ n))))))))
  n)

;; escala (unidades por mm de papel) a la que quedaron los símbolos IHS no anotativos que no están a la actual:
;; la más repetida. nil si todos están a la escala actual.
(defun ihs:escala-vieja (/ ss i e o s n l x)
  (if (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "INSERT") (cons 8 *ihs-capas-escala*))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) n (ihs:blk-ihs e))
        (if (and (ihs:simb n) (not (wcmatch n "IHS_REG*")) (not (ihs:es-anot e)))
          (progn
            (setq s (abs (cdr (assoc 41 (entget e)))))
            (if (not (equal s (ihs:fe) (* 1e-3 (ihs:fe))))
              (if (setq x (assoc (rtos s 2 6) l))
                (setq l (subst (cons (car x) (1+ (cdr x))) x l))
                (setq l (cons (cons (rtos s 2 6) 1) l)))))))))
  (if l (atof (car (car (vl-sort l '(lambda (a b) (> (cdr a) (cdr b)))))))))

;; lleva a la escala actual los textos y símbolos no anotativos que quedaron a la escala fe0
;; (unidades por mm de papel). Símbolos: los que están a fe0. Textos: los que a fe0 miden 1.2-6 mm de papel
;; y a la escala actual no. Los registros no se tocan (van a tamaño real).
(defun ihs:ajustar-escala (fe0 / k ss i e ed typ o p n h fe)
  (setq fe (ihs:fe) k (/ fe fe0) n 0)
  (if (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) ed (entget e) typ (cdr (assoc 0 ed)) o (vlax-ename->vla-object e))
        (if (and (not (ihs:es-anot e))
                 (if (= typ "INSERT")
                   (and (not (wcmatch (ihs:blk-ihs e) "IHS_REG*"))
                        (equal (abs (cdr (assoc 41 ed))) fe0 (* 1e-3 fe0)))
                   (progn
                     (setq h (cdr (assoc 40 ed)))
                     (and h (<= 1.2 (/ h fe0) 6.0) (not (<= 1.2 (/ h fe) 6.0))))))
          (progn
            (setq p (if (and (= typ "TEXT") (/= (vla-get-alignment o) 0))
                      (vlax-get o 'TextAlignmentPoint)
                      (vlax-get o 'InsertionPoint)))
            (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-scaleentity (list o (vlax-3d-point p) k))))
              (setq n (1+ n))))))))
  n)

;; se llama desde IHSCONFIG cuando cambia la escala
(defun ihs:cambio-escala (fe0 / k)
  (cond
    ((ihs:anot-p)
     (setq *ihs-anot-listo* nil)
     (ihs:anot-preparar)
     (princ (strcat "\nEscala de anotación actual: " (ihs:esc-nombre (ihs:esc))
                    ". Los objetos anotativos conservan sus escalas; agregue la nueva con IHSANOTATIVO > Escala."))
     ;; los que no son anotativos (montantes, bombas, salidas y lo dibujado antes de activar anotativos)
     ;; no cambian con la escala de anotación: se ajustan aquí
     (princ (strcat "\n" (itoa (ihs:reescalar (/ (ihs:fe) fe0))) " texto(s) y símbolo(s) no anotativos ajustados."))
     (ihs:marcar-nudos))
    (T
     (initget "Si No")
     (if (/= "No" (getkword "\n¿Ajustar al nuevo tamaño los textos y símbolos ya dibujados? [Si/No] <Si>: "))
       (progn
         (princ (strcat "\n" (itoa (ihs:reescalar (/ (ihs:fe) fe0))) " texto(s) y símbolo(s) ajustados."))
         (ihs:marcar-nudos))))))

;;; --------------------------------------------------------- colores RGB --
(defun ihs:rgb-capa (nm / k u)
  (setq u (strcase nm))
  (foreach s *ihs-sis*
    (if (and (not k) (member u (list (nth 2 s) (strcat (nth 2 s) "-ETQ") (strcat (nth 2 s) "-ISO") (strcat (nth 2 s) "-REAL") (strcat (nth 2 s) "-REAL-CNX")))
             (not (and (member (car s) *ihs-etq-negro*) (= u (strcat (nth 2 s) "-ETQ")))))
      (setq k (car s))))
  (if (not k) (setq k (cdr (assoc u *ihs-rgb-capas*))))
  (if k (cdr (assoc k *ihs-rgb*))))

(defun ihs:aci-capa (nm / u r)
  (setq u (strcase nm))
  (foreach s *ihs-sis*
    (if (and (not r) (member u (list (nth 2 s) (strcat (nth 2 s) "-ETQ") (strcat (nth 2 s) "-ISO") (strcat (nth 2 s) "-REAL") (strcat (nth 2 s) "-REAL-CNX"))))
      (setq r (if (and (member (car s) *ihs-etq-negro*) (= u (strcat (nth 2 s) "-ETQ"))) 7 (nth 3 s)))))
  (cond (r) ((nth 1 (assoc u *ihs-capas-extra*)))))

(defun ihs:capa-rgb (nm / c lay tc)
  (if (and (setq c (ihs:rgb-capa nm)) (tblsearch "LAYER" nm))
    (progn
      (setq lay (vla-item (vla-get-layers (ihs:doc)) nm) tc (vla-get-truecolor lay))
      (vla-setrgb tc (car c) (cadr c) (caddr c))
      (vla-put-truecolor lay tc)
      T)))

;; aplica RGB (rgb = T) o color índice (nil) a las capas IHS que ya existen. Devuelve cuántas.
(defun ihs:colores-capas (rgb / nm n c r)
  (setq n 0)
  (vlax-for lay (vla-get-layers (ihs:doc))
    (setq nm (vla-get-name lay))
    (if (ihs:rgb-capa nm)
      (progn
        (setq r (if rgb
                  (vl-catch-all-apply 'ihs:capa-rgb (list nm))
                  (if (setq c (ihs:aci-capa nm)) (vl-catch-all-apply 'vla-put-color (list lay c)))))
        (if (not (vl-catch-all-error-p r)) (setq n (1+ n)))))
    ;; etiquetas que van en blanco (pluvial)
    (if (vl-some '(lambda (k) (= (strcase nm) (strcat (ihs:sis-capa k) "-ETQ"))) *ihs-etq-negro*)
      (progn (vl-catch-all-apply 'vla-put-color (list lay 7)) (setq n (1+ n)))))
  n)

;;; IHSCOLORES - capas IHS en True Color o en color índice
(defun c:IHSCOLORES (/ k rgb)
  (ihs:start '())
  (princ "\nTrue Color (RGB): las tuberías y símbolos salen en color aun al plotear con monochrome.ctb.")
  (initget "Rgb Indice")
  (setq k (getkword "\nColores de las capas IHS [Rgb/Indice] <Rgb>: "))
  (setq rgb (/= k "Indice"))
  (ihs:setcfg "RGB" rgb)
  (princ (strcat "\n" (itoa (ihs:colores-capas rgb)) " capa(s) IHS en " (if rgb "True Color (RGB)." "color índice.")))
  (ihs:end))

;;; ---- 10_datos.lsp ----
;;; ===========================================================================
;;;  DATOS: SISTEMAS, MATERIALES, DIÁMETROS, MUEBLES Y TABLAS NORMATIVAS
;;; ===========================================================================

;;; (clave nombre capa color tipolinea grosor abreviatura familia diam-default descripción-simbología)
(setq *ihs-sis*
  '(("AF"  "Agua fría"                       "IH-AF"  5  "Continuous" 35 "A.F."   "PRES" "19"  "TUBERÍA DE AGUA FRÍA")
    ("AC"  "Agua caliente"                   "IH-AC"  1  "IHS_AC"     35 "A.C."   "PRES" "13"  "TUBERÍA DE AGUA CALIENTE")
    ("RAC" "Retorno de agua caliente"        "IH-RAC" 6  "IHS_RAC"    25 "R.A.C." "PRES" "13"  "TUBERÍA DE RETORNO DE AGUA CALIENTE")
    ("AT"  "Agua tratada / riego"            "IH-AT"  92 "IHS_AT"     25 "A.T."   "PRES" "19"  "TUBERÍA DE AGUA TRATADA / RIEGO")
    ("SAN" "Drenaje sanitario (aguas negras)" "IS-SAN" 34 "Continuous" 50 "A.N."   "GRAV" "100" "TUBERÍA DE AGUAS NEGRAS")
    ("JAB" "Aguas jabonosas / grises"        "IS-JAB" 42 "IHS_JAB"    35 "A.J."   "GRAV" "50"  "TUBERÍA DE AGUAS JABONOSAS")
    ("VEN" "Ventilación sanitaria"           "IS-VEN" 8  "IHS_VEN"    25 "T.V."   "GRAV" "50"  "TUBERÍA DE VENTILACIÓN")
    ("PLU" "Drenaje pluvial"                 "IP-PLU" 4  "IHS_PLU"    50 "A.P."   "GRAV" "100" "TUBERÍA DE AGUAS PLUVIALES")
    ("GLP" "Gas L.P."                        "IG-GLP" 52 "IHS_GAS"    35 "G.L.P." "GAS"  "13"  "TUBERÍA DE GAS L.P.")
    ("GN"  "Gas natural"                     "IG-GN"  50 "IHS_GN"     35 "G.N."   "GAS"  "13"  "TUBERÍA DE GAS NATURAL")
    ("PCI" "Red contra incendio"             "IH-PCI" 10 "IHS_PCI"    50 "R.C.I." "PCI"  "50"  "TUBERÍA DE RED CONTRA INCENDIO")))

;;; Colores True Color (RGB) por sistema: salen en color aun con monochrome.ctb
;;; (los 256 colores índice se imprimen negros con ese estilo). Se pueden cambiar aquí.
(setq *ihs-rgb*
  '(("AF" 0 90 200) ("AC" 210 30 30) ("RAC" 190 0 150) ("AT" 0 150 130) ("SAN" 130 80 30)
    ("JAB" 180 120 40) ("VEN" 120 120 120) ("PLU" 0 255 255) ("GLP" 190 160 0) ("GN" 230 100 0)
    ("PCI" 230 0 0)))
;;; capas de símbolos y anotaciones -> sistema cuyo color toman
(setq *ihs-rgb-capas*
  '(("I-REVISION" . "PCI") ("IH-SIMB" . "AF") ("IH-SIMB-AC" . "AC") ("IS-SIMB" . "SAN") ("IP-SIMB" . "PLU") ("IG-SIMB" . "GLP")
    ("IH-PCI-SIMB" . "PCI") ("IS-REG" . "SAN") ("IS-PERFIL" . "SAN")))

(defun ihs:sis (k) (assoc k *ihs-sis*))
(defun ihs:sis-capa (k) (nth 2 (ihs:sis k)))
(defun ihs:sis-fam (k) (nth 7 (ihs:sis k)))
(defun ihs:sis-abr (k) (nth 6 (ihs:sis k)))
(defun ihs:grav-p (k) (= (ihs:sis-fam k) "GRAV"))

;; crea (si falta) la capa de tubería del sistema y devuelve su nombre
(defun ihs:capa-sis (k / s)
  (setq s (ihs:sis k))
  (ihs:capa (nth 2 s) (nth 3 s) (nth 4 s) (nth 5 s) (strcat "Tuberia " (nth 1 s))))
;; capa de etiquetas del sistema
;; sistemas cuyas etiquetas van en blanco (color 7, imprime negro) y no en el color del sistema
(setq *ihs-etq-negro* '("PLU"))
(defun ihs:capa-etq (k / s)
  (setq s (ihs:sis k))
  (ihs:capa (strcat (nth 2 s) "-ETQ") (if (member k *ihs-etq-negro*) 7 (nth 3 s)) "Continuous" 18 (strcat "Etiquetas " (nth 1 s))))
;; capa de isométrico del sistema
(defun ihs:capa-iso (k / s)
  (setq s (ihs:sis k))
  (ihs:capa (strcat (nth 2 s) "-ISO") (nth 3 s) "Continuous" (nth 5 s) (strcat "Isometrico " (nth 1 s))))

;;; Materiales por familia: (nombre abreviatura)
(setq *ihs-mat*
  '(("PRES" ("CPVC" "CPVC") ("PP-R (Tuboplus)" "PP-R") ("PEX-a Tuboplus Ultraflex (Rotoplas)" "PEX-a") ("PEX Coflex PRO Agua" "PEX")
            ("Cobre tipo M" "Cu M") ("Cobre tipo L" "Cu L") ("PVC hidráulico RD-26" "PVC-H")
            ("Fierro galvanizado C-40" "FoGo") ("Polietileno alta densidad" "PEAD"))
    ("GRAV" ("PVC sanitario" "PVC") ("PVC sanitario norma NMX" "PVC") ("Fierro fundido" "FoFo")
            ("Concreto simple" "C.S.") ("PEAD corrugado" "PEAD") ("Polipropileno sanitario" "PP"))
    ("GAS"  ("Cobre tipo L" "Cu L") ("Cobre tipo K" "Cu K") ("PE-AL-PE multicapa (Coflex PRO Gas)" "PE-AL-PE")
            ("Acero cédula 40" "Ac C-40") ("Polietileno PE (enterrado)" "PE"))
    ("PCI"  ("Acero cédula 40 ranurado" "Ac C-40") ("CPVC contra incendio" "CPVC-CI")
            ("PP-R contra incendio (Tuboplus)" "PP-R CI"))))
(defun ihs:mats (fam) (cdr (assoc fam *ihs-mat*)))
(defun ihs:mat-abr (mat / r)
  (foreach f *ihs-mat* (foreach m (cdr f) (if (= (car m) mat) (setq r (cadr m)))))
  (cond (r) ((cdr (assoc mat '(("PEX-a (Coflex PRO / Rotoplas)" . "PEX-a"))))) (T mat)))

;;; Radio mínimo de doblez (mm) de tuberías flexibles, según fichas técnicas:
;;;  Tuboplus Ultraflex PEX-a (Rotoplas): 16 mm 35/35, 20 mm 90 frío / 45 caliente, 25 mm 125 / 55
;;;  Coflex PRO Agua PEX: 1/2" 5", 3/4" 7", 1" 9"
;;;  Coflex PRO Gas PE-AL-PE: 5 x diámetro exterior (16, 20, 25, 32 mm)
;;; (patrón-material ((Ø-IHS frío caliente) ...))
(setq *ihs-radios*
  '(("PEX-a*" (("9" 35 35) ("13" 90 45) ("19" 125 55)))
    ("PEX Coflex*" (("13" 127 127) ("19" 178 178) ("25" 229 229)))
    ("PE-AL-PE*" (("9" 80 80) ("13" 100 100) ("19" 125 125) ("25" 160 160)))))
(defun ihs:flex-p (mat / r)
  (foreach x *ihs-radios* (if (and mat (wcmatch mat (car x))) (setq r x)))
  r)
;; radio en mm, o nil si el material o el Ø no admiten doblez
(defun ihs:radio (mat dia cal / x d)
  (if (and (setq x (ihs:flex-p mat)) (setq d (assoc dia (cadr x))))
    (if cal (caddr d) (cadr d))))

;;; Diámetros nominales (mm) por familia
(setq *ihs-diam*
  '(("PRES" "13" "19" "25" "32" "38" "50" "64" "75" "100" "150")
    ("GRAV" "38" "50" "75" "100" "150" "200" "250" "300" "380" "450")
    ("GAS"  "9" "13" "19" "25" "32" "38" "50")
    ("PCI"  "25" "32" "38" "50" "64" "75" "100" "150")))
(defun ihs:diams (fam) (cdr (assoc fam *ihs-diam*)))

;;; Equivalencias mm -> pulgadas y PP-R (diámetro exterior)
(setq *ihs-pulg*
  '(("9" "3/8") ("13" "1/2") ("19" "3/4") ("25" "1") ("32" "1 1/4") ("38" "1 1/2")
    ("50" "2") ("64" "2 1/2") ("75" "3") ("89" "3 1/2") ("100" "4") ("150" "6") ("200" "8")
    ("250" "10") ("300" "12") ("380" "15") ("450" "18")))
(setq *ihs-ppr*
  '(("13" "20") ("19" "25") ("25" "32") ("32" "40") ("38" "50") ("50" "63")
    ("64" "75") ("75" "90") ("100" "110") ("150" "160")))
(defun ihs:pulg (d) (cadr (assoc d *ihs-pulg*)))

;; Texto de diámetro según formato configurado
(defun ihs:dtxt (d mat / f p s)
  (setq f (ihs:cfg "DFMT" "PULG") p (ihs:pulg d))
  (setq s
    (cond ((or (= f "MM") (not p)) (strcat "%%c " d " mm"))
          ((= f "PULG") (strcat "%%c " p "\""))
          (T (strcat "%%c " d " mm (" p "\")"))))
  (if (and mat (wcmatch (strcase mat) "PP-R*") (assoc d *ihs-ppr*))
    (setq s (strcat s " [PP-R " (cadr (assoc d *ihs-ppr*)) "]")))
  s)

;;; ---------------------------------------------------------------------------
;;;  MUEBLES SANITARIOS
;;;  (nombre abreviatura UM-privado UM-público lleva-AC fluxómetro UD Ø-desagüe-mm)
;;;  UM: método de Hunter (unidades mueble). UD y Ø desagüe: INIFED Tomo II tabla 3.1
;;; ---------------------------------------------------------------------------
(setq *ihs-muebles*
  '(("Inodoro (WC) con tanque"        "WC"   3 5  nil nil 6 100)
    ("Inodoro (WC) con fluxómetro"    "WCF"  6 10 nil T   6 100)
    ("Lavabo"                         "LAV"  1 2  T   nil 1 38)
    ("Regadera"                       "REG"  2 4  T   nil 3 50)
    ("Tina"                           "TINA" 2 4  T   nil 3 50)
    ("Fregadero"                      "FR"   2 4  T   nil 2 50)
    ("Lavadero"                       "LDO"  3 3  nil nil 2 38)
    ("Lavadora"                       "LVA"  2 4  T   nil 3 50)
    ("Lavavajillas"                   "LVV"  1 2  T   nil 2 38)
    ("Mingitorio con fluxómetro"      "MGF"  5 5  nil T   3 50)
    ("Mingitorio con llave"           "MG"   2 3  nil nil 3 50)
    ("Bebedero"                       "BEB"  1 1  nil nil 1 32)
    ("Vertedero / tarja de aseo"      "VER"  3 3  T   nil 3 50)
    ("Llave de nariz (jardín)"        "LLN"  1 2  nil nil 0 0)
    ("Coladera de piso"               "COL"  0 0  nil nil 3 50)
    ("Calentador (entrada A.F. / salida A.C.)" "CAL" 0 0 nil nil 0 0)
    ("Toma para equipo (alberca, riego, lavandería...)" "TEQ" 0 0 T nil 0 0)))

;;; ---------------------------------------------------------------------------
;;;  TABLAS NORMATIVAS (INIFED Vol.5 Tomo II, rev. 2014)
;;; ---------------------------------------------------------------------------
;; Tabla 2.3: red interior sin fluxómetro (UM  Q l/s  Ø mm)
(setq *ihs-hunter-tq*
  '((1 0.10 13) (2 0.20 19) (3 0.26 19) (4 0.32 19) (5 0.38 25) (6 0.42 25) (7 0.46 25)
    (8 0.49 25) (9 0.53 32) (10 0.57 32) (12 0.63 32) (14 0.70 32) (15 0.73 38) (16 0.76 38)
    (18 0.83 38) (20 0.89 38) (22 0.96 38) (24 1.04 38) (26 1.11 38) (28 1.19 38) (29 1.23 50)
    (30 1.26 50) (35 1.39 50) (40 1.52 50) (45 1.66 50) (50 1.80 50) (53 1.88 50) (54 1.91 64)
    (60 2.08 64) (70 2.27 64) (80 2.40 64) (90 2.57 64) (95 2.68 64) (96 2.70 75) (110 2.97 75)
    (120 3.15 75) (150 3.54 75) (200 4.15 75) (250 4.64 75) (255 4.71 100) (800 11.20 100)))
;; Tabla 2.4: red interior con fluxómetro
(setq *ihs-hunter-fx*
  '((1 1.00 25) (2 1.13 25) (3 1.26 25) (4 1.38 32) (5 1.51 32) (8 1.67 32) (10 1.77 32)
    (12 1.86 32) (14 1.95 32) (16 2.03 32) (17 2.08 38) (20 2.21 38) (24 2.36 38) (30 2.59 38)
    (35 2.75 38) (38 2.84 38) (40 2.90 50) (50 3.22 50) (60 3.47 50) (70 3.66 50) (80 3.91 50)
    (90 4.10 50) (100 4.29 50) (120 4.61 50) (138 4.90 50) (140 4.92 64) (160 5.24 64)
    (200 5.63 64) (240 6.20 64) (300 6.94 64) (365 7.57 64) (380 7.71 75) (400 7.90 75)
    (500 8.85 75) (600 9.72 75) (700 10.55 75) (730 10.80 75) (740 10.93 100) (1000 13.10 100)
    (1500 17.00 100) (1740 18.82 100)))

;; Tabla 3.3: ramales y bajadas, edificios de 1 a 3 plantas (Ø mm, UD ramal, UD bajada)
(setq *ihs-ud-tabla*
  '((32 1 2) (38 3 4) (51 6 10) (76 32 48) (102 160 240) (152 640 960)
    (204 1200 1620) (254 1800 2820)))
;; Tabla 3.2: colectores pluviales a 100 mm/h, área drenada m2 a pendiente 1% 2% 4%
(setq *ihs-plu-tabla*
  '((76 0 95 140) (102 150 200 290) (152 390 560 780) (204 810 1100 1620) (254 1410 1820 2820)))
;; nominal comercial de un diámetro de tabla
(defun ihs:nom (d)
  (cond ((= d 51) "50") ((= d 76) "75") ((= d 102) "100") ((= d 152) "150")
        ((= d 204) "200") ((= d 254) "250") (T (itoa d))))

;; Factores Fb para la fórmula de Pole, Gas L.P. baja presión regulada
;; (Coflex PRO Gas, Tabla 9 / NOM-004-SEDG-2004). (Ø mm  sin-medidor  con-medidor)
(setq *ihs-pole*
  '(("ACERO"    ("9" 1.67776 1.60336) ("13" 0.51999 0.49685) ("19" 0.0321 0.03067) ("25" 0.00984 0.00941))
    ("COBRE"    ("9" 3.2943 3.13185)  ("13" 1.00724 0.95757) ("19" 0.0416 0.03955) ("25" 0.01096 0.01042))
    ("MULTICAPA" ("9" 1.7118 1.6369)  ("13" 0.49291 0.47105) ("19" 0.04046 0.03866) ("25" 0.01178 0.01126))))

;; Aparatos de gas L.P. típicos (nombre abreviatura consumo m3/h) - Coflex PRO Gas
(setq *ihs-aparatos*
  '(("Estufa 4 quemadores"                  "EST"  0.2876)
    ("Estufa 4 quemadores y horno"          "EST"  0.5578)
    ("Estufa 4 Q, comal, horno y asador"    "EST"  0.7561)
    ("Parrilla 1 quemador"                  "PAR"  0.0719)
    ("Horno"                                "HOR"  0.1983)
    ("Calentador de almacenamiento 100 L"   "CAL"  0.7212)
    ("Calentador de almacenamiento 200 L"   "CAL"  0.8887)
    ("Calentador de paso 4 L/min"           "CAP"  2.8855)
    ("Calentador de paso 7 L/min"           "CAP"  4.4158)
    ("Calentador de paso 16 L/min"          "CAP"  6.181)
    ("Secadora de ropa doméstica"           "SEC"  1.0241)
    ("Calefactor"                           "CLF"  0.3091)
    ("Otro (capturar consumo)"              "AP"   0.0)))

;;; Trayectoria de tubería a presión (nomenclatura de planos: TAF/LO, TAF/PS, SAF/MR)
(setq *ihs-via* '(("" "Sin indicar") ("LO" "Por losa") ("PS" "Por piso") ("MR" "Por muro") ("PL" "Por plafón") ("EN" "Enterrada")))

;;; ---- 20_tuberias.lsp ----
;;; ===========================================================================
;;;  TUBERÍAS: DATOS (XDATA), DIBUJO, ETIQUETAS, FLUJO, NIVELES
;;; ===========================================================================

;;; Datos de tubería guardados como XDATA "IHS":
;;;   sistema, material, diámetro(mm nominal), pendiente(%), trayectoria
;;;   + tipo de tramo ("" SUM GEN DIS RAM) y clave de departamento (D-101)
;;; setdata conserva el tipo y la clave que ya tenga la entidad
(defun ihs:setdata (e sys mat dia pend via / old)
  (setq old (ihs:getdata e))
  (ihs:setdata7 e sys mat dia pend via (if old (nth 5 old) "") (if old (nth 6 old) "")))
(defun ihs:setdata7 (e sys mat dia pend via tp cl / ed lay)
  (setq lay (ihs:capa-sis sys))
  (setq ed (entget e))
  (setq ed (subst (cons 8 lay) (assoc 8 ed) ed))
  (setq ed (append ed
                   (list (list -3 (list "IHS" (cons 1000 sys) (cons 1000 mat) (cons 1000 dia)
                                        (cons 1040 (float pend)) (cons 1000 via)
                                        (cons 1000 (if tp tp "")) (cons 1000 (if cl cl "")))))))
  (entmod ed)
  (entupd e)
  (ihs:clave-sync e cl)          ; texto de clave ligado (nicho de medidores)
  e)
;; diámetro fijo: el cálculo no lo cambia (XDATA IHS_FIJO)
(defun ihs:fijo-p (e / x)
  (setq x (cdr (assoc "IHS_FIJO" (cdr (assoc -3 (entget e '("IHS_FIJO")))))))
  (and x (= (cdr (car x)) 1)))
(defun ihs:fijo-put (e f / ed)
  (if (not (tblsearch "APPID" "IHS_FIJO")) (regapp "IHS_FIJO"))
  (setq ed (entget e))
  (entmod (append ed (list (list -3 (list "IHS_FIJO" (cons 1070 (if f 1 0)))))))
  f)
;; cambia solo el tipo de tramo y la clave
(defun ihs:settramo (e tp cl / d)
  (if (setq d (ihs:getdata e))
    (ihs:setdata7 e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) tp cl)))

;; (sistema material diámetro pendiente trayectoria tipo-tramo clave)
(defun ihs:getdata (e / x)
  (setq x (cdr (assoc "IHS" (cdr (assoc -3 (entget e '("IHS")))))))
  (if (and x (>= (length x) 4))
    (list (cdr (nth 0 x)) (cdr (nth 1 x)) (cdr (nth 2 x)) (cdr (nth 3 x))
          (if (nth 4 x) (cdr (nth 4 x)) "")
          (if (nth 5 x) (cdr (nth 5 x)) "")
          (if (nth 6 x) (cdr (nth 6 x)) ""))
    nil))

;;; tipos de tramo (clasificación por función). El orden es el de los resúmenes de metros.
(setq *ihs-tramos*
  '(("" "Sin clasificar") ("SUM" "Suministro (red municipal, no se calcula)") ("GEN" "Alimentación general")
    ("DIS" "Distribución (medidor a entrada de depto.)") ("RAM" "Ramaleo interior")
    ("BAJ" "Bajada (B.A.N. / B.A.J. / B.A.P.)") ("COL" "Colector general / albañal")
    ("MUN" "Descarga a red municipal") ("VEN" "Ventilación")))
;; claves que se ofrecen según el sistema: a presión (agua, gas, contra incendio) o por gravedad (sanitario, pluvial)
(defun ihs:tramos-de (sis)
  (if (ihs:grav-p sis) '("" "RAM" "BAJ" "COL" "MUN" "VEN") '("" "SUM" "GEN" "DIS" "RAM")))
(defun ihs:tramo-nombre (tp) (cond ((cadr (assoc tp *ihs-tramos*))) ("Sin clasificar")))
(defun ihs:tramo-orden (tp) (itoa (cond ((ihs:pos tp (mapcar 'car *ihs-tramos*))) (9))))

(defun ihs:largo (e)
  (vlax-curve-getdistatparam e (vlax-curve-getendparam e)))

(defun ihs:pendstr (p)
  (if (equal p (fix p) 1e-6) (itoa (fix p)) (rtos p 2 1)))

(defun ihs:sinpuntos (s) (vl-list->string (vl-remove 46 (vl-string->list s))))

;; Texto de etiqueta de una tubería
(defun ihs:etqstr (d / sys mat dia pend via abr)
  (setq sys (nth 0 d) mat (nth 1 d) dia (nth 2 d) pend (nth 3 d) via (nth 4 d))
  (setq abr (ihs:sinpuntos (ihs:sis-abr sys)))
  (cond
    ((ihs:grav-p sys)
     (strcat (ihs:mat-abr mat) " " (ihs:dtxt dia mat)
             (if (and pend (> pend 0)) (strcat "  Pend. " (ihs:pendstr pend) "%") "")))
    (T
     (strcat (if (and via (/= via "")) (strcat "T" abr "/" via) abr)
             " " (ihs:dtxt dia mat) " " (ihs:mat-abr mat)))))

;; ángulo de la tubería en un punto
;; longitud del tramo donde está la etiqueta (m): segmento recto, o toda la tubería si tiene dobleces
(defun ihs:long-tramo (e pt / prm i a b)
  (if (and (= (cdr (assoc 0 (entget e))) "LWPOLYLINE") (not (ihs:pl-arcos-p e)))
    (progn
      (setq prm (vlax-curve-getparamatpoint e (vlax-curve-getclosestpointto e pt))
            i (fix prm))
      (if (>= i (fix (+ (vlax-curve-getendparam e) 1e-9))) (setq i (1- i)))
      (/ (- (vlax-curve-getdistatparam e (min (1+ i) (vlax-curve-getendparam e)))
            (vlax-curve-getdistatparam e i))
         (ihs:u)))
    (/ (ihs:largo e) (ihs:u))))
;; texto de etiqueta en el punto pt. La longitud (L=) va en otro texto, del otro lado del tubo
(defun ihs:etqstr-en (d e pt) (ihs:etqstr d))
(defun ihs:lonstr (e pt) (strcat "L=" (rtos (ihs:long-tramo e pt) 2 2) " m"))
;; ¿el texto IHS_ETQ (datos x) es el de longitud?
(defun ihs:etq-lon-p (x) (equal (cdr (assoc 1000 x)) "L"))
;; texto de longitud abajo del tubo (lado contrario a la etiqueta), ligado a la tubería
(defun ihs:etq-lon (e p0 ang / t1)
  (setq t1 (ihs:txt (polar p0 (- ang (/ pi 2)) (* 0.8 (ihs:fe))) (ihs:txh) ang (ihs:lonstr e p0)
                    (ihs:capa-etq (car (ihs:getdata e))) "TC"))
  (entmod (append (entget t1) (list (list -3 (list "IHS_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))) (cons 1000 "L"))))))
  t1)

(defun ihs:angat (e pt / p par)
  (setq p (vlax-curve-getclosestpointto e pt))
  (setq par (vlax-curve-getparamatpoint e p))
  (angle '(0 0 0) (vlax-curve-getfirstderiv e par)))

;; Coloca etiqueta paralela a la tubería en el punto pt (WCS)
(defun ihs:etiquetar (e pt / d p0 ang p t1 ed)
  (if (setq d (ihs:getdata e))
    (progn
      (setq p0 (vlax-curve-getclosestpointto e pt))
      (setq ang (ihs:legible (ihs:angat e p0)))
      (setq p (polar p0 (+ ang (/ pi 2)) (* 0.8 (ihs:fe))))
      (setq t1 (ihs:txt p (ihs:txh) ang (ihs:etqstr-en d e p0) (ihs:capa-etq (car d)) "BC"))
      (setq ed (entget t1))
      (entmod (append ed (list (list -3 (list "IHS_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
      (if (ihs:cfg "ETQLON" nil) (ihs:etq-lon e p0 ang))
      t1)
    (progn (princ "\nLa entidad no tiene datos IHS (use IHSASIGNAR).") nil)))

;; Lista de segmentos: ((p-ini p-medio p-fin largo param-ini param-fin) ...)
(defun ihs:segmentos (e / typ n i r d1 d2)
  (setq typ (cdr (assoc 0 (entget e))))
  (if (member typ '("LWPOLYLINE" "POLYLINE"))
    (progn
      (setq n (fix (+ (vlax-curve-getendparam e) 0.5)) i 0)
      (while (< i n)
        (setq d1 (vlax-curve-getdistatparam e i)
              d2 (vlax-curve-getdistatparam e (1+ i)))
        (setq r (cons (list (vlax-curve-getpointatparam e i)
                            (vlax-curve-getpointatparam e (+ i 0.5))
                            (vlax-curve-getpointatparam e (1+ i))
                            (- d2 d1) i (1+ i))
                      r))
        (setq i (1+ i)))
      (reverse r))
    (list (list (vlax-curve-getstartpoint e)
                (vlax-curve-getpointatdist e (/ (ihs:largo e) 2.0))
                (vlax-curve-getendpoint e)
                (ihs:largo e)
                (vlax-curve-getstartparam e) (vlax-curve-getendparam e)))))

;; Etiqueta y flechas automáticas por tramo
(defun ihs:auto-etq (e etq flu / lmin d)
  (setq lmin (* 14.0 (ihs:fe)) d (ihs:getdata e))
  (foreach s (ihs:segmentos e)
    (if (>= (nth 3 s) lmin)
      (progn
        (if etq (ihs:etiquetar e (nth 1 s)))
        (if flu
          (ihs:flecha (vlax-curve-getpointatdist e
                        (+ (vlax-curve-getdistatparam e (nth 4 s)) (* 0.22 (nth 3 s))))
                      (ihs:angat e (nth 1 s))
                      (ihs:capa-etq (car d))))))))

;; Inserta flecha de flujo
(defun ihs:flecha (p ang lay)
  (ihs:insertar "IHS_FLECHA" p ang (ihs:fe) lay nil))

;;; ---------------------------------------------------------------------------
;;;  Comando IHSTUB - dibujar tubería
;;; ---------------------------------------------------------------------------
(defun ihs:pedir-ruta (/ pts p q)
  (setq pts '())
  (if (setq p (getpoint "\nPunto inicial de la tubería <salir>: "))
    (progn
      (setq pts (list p))
      (while p
        (initget "Deshacer")
        (setq q (getpoint p (if (> (length pts) 1)
                              "\nSiguiente punto [Deshacer] <terminar>: "
                              "\nSiguiente punto: ")))
        (cond
          ((= q "Deshacer")
           (if (> (length pts) 1)
             (progn (setq pts (cdr pts) p (car pts))
                    (redraw)
                    (ihs:grdraw-lista (reverse pts)))))
          ((listp q)
           (if q
             (progn (grdraw p q 1 1) (setq pts (cons q pts) p q))
             (setq p nil)))))
      (redraw)))
  (reverse pts))

(defun ihs:grdraw-lista (l)
  (while (cadr l) (grdraw (car l) (cadr l) 1 1) (setq l (cdr l))))

;; aplica la opción "cambios de dirección" del cuadro de tubería (nth 8: "C" codo, "R" radio, "P" preguntar)
(defun ihs:giros (e dat / r)
  (if (and (member (nth 8 dat) '("R" "P")) (ihs:flex-p (nth 1 dat)))
    (progn
      (setq r (ihs:curvar e (nth 1 dat) (nth 2 dat) (nth 9 dat) (nth 8 dat)))
      (if (> (+ (car r) (cadr r)) 0)
        (princ (strcat "\n" (itoa (car r)) " doblez(es) con radio, " (itoa (cadr r)) " codo(s)."))))))

(defun c:IHSTUB (/ dat pts e lay n)
  (ihs:start '())
  (ihs:paso "cuadro de tubería")
  (if (setq dat (ihs:dlg-tub nil "Dibujar tubería"))
    (progn
      (setq lay (ihs:capa-sis (car dat)) n 0)
      (princ (strcat "\nSistema: " (cadr (ihs:sis (car dat)))
                     (if (ihs:grav-p (car dat)) "  (dibuje en el SENTIDO DEL FLUJO)" "")))
      (while (> (length (setq pts (ihs:pedir-ruta))) 1)
        (ihs:paso "crear tubería")
        (setq e (ihs:pl (mapcar 'ihs:w pts) nil lay))
        (ihs:setdata7 e (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) (nth 10 dat) (nth 11 dat))
        (if *ihs-tub-fijo* (ihs:fijo-put e T))
        (ihs:paso "dobleces")
        (ihs:giros e dat)
        (ihs:paso "nudos")
        (if (> (ihs:nudos e) 0) (princ "\nTee creada sobre la tubería existente."))
        (ihs:paso "etiquetas")
        (ihs:auto-etq e (nth 5 dat) (nth 6 dat))
        (ihs:paso "puntos de revisión")
        (ihs:marcar-nudos)
        (ihs:paso "dibujo")
        (setq n (1+ n))
        (princ (strcat "\nTubería " (itoa n) " creada. L = "
                       (rtos (/ (ihs:largo e) (ihs:u)) 2 2) " m")))))
  (ihs:end))

;;; IHSASIGNAR - convierte líneas/polilíneas existentes en tuberías IHS o cambia datos
(defun c:IHSASIGNAR (/ ss dat i e d0 had cam)
  (ihs:start '())
  (princ "\nSeleccione líneas/polilíneas/arcos a convertir en tubería: ")
  (if (setq ss (ssget '((0 . "LINE,LWPOLYLINE,ARC,POLYLINE"))))
    (progn
      (setq d0 (ihs:getdata (ssname ss 0)))
      (setq *ihs-tub-tramo* (if d0 (list (nth 5 d0) (nth 6 d0))))
      (if d0 (setq d0 (list (nth 0 d0) (nth 1 d0) (nth 2 d0) (nth 3 d0) (nth 4 d0))))
      ;; si alguna ya es tubería IHS, la ventana deja escoger qué datos cambiar
      (setq i 0 *ihs-tub-modif* nil *ihs-tub-fijo0* nil)
      (repeat (sslength ss)
        (if (ihs:getdata (ssname ss i)) (setq *ihs-tub-modif* T))
        (if (ihs:fijo-p (ssname ss i)) (setq *ihs-tub-fijo0* T))
        (setq i (1+ i)))
      (setq dat (vl-catch-all-apply 'ihs:dlg-tub (list d0 "Asignar / modificar datos de tubería")))
      (setq *ihs-tub-modif* nil)
      (if (vl-catch-all-error-p dat) (setq dat nil))
      (if dat
        (progn
          (setq cam (nth 12 dat) i 0)
          (repeat (sslength ss)
            (setq e (ssname ss i) had (ihs:getdata e))
            (if (and had cam)
              ;; tubería con datos: solo lo marcado; lo demás se queda como estaba
              (ihs:setdata7 e (if (nth 0 cam) (nth 0 dat) (nth 0 had)) (if (nth 1 cam) (nth 1 dat) (nth 1 had))
                            (if (nth 2 cam) (nth 2 dat) (nth 2 had)) (if (nth 4 cam) (nth 3 dat) (nth 3 had))
                            (if (nth 3 cam) (nth 4 dat) (nth 4 had)) (if (nth 5 cam) (nth 10 dat) (nth 5 had))
                            (if (nth 6 cam) (nth 11 dat) (nth 6 had)))
              (ihs:setdata7 e (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) (nth 10 dat) (nth 11 dat)))
            ;; diámetro fijo: se toma de la ventana si es tubería nueva o si se marcó cambiar el diámetro
            (if (or (not (and had cam)) (nth 2 cam)) (ihs:fijo-put e *ihs-tub-fijo*))
            (ihs:giros e dat)
            (if (and (not had) (or (nth 5 dat) (nth 6 dat))) (ihs:auto-etq e (nth 5 dat) (nth 6 dat)))
            (setq i (1+ i)))
          (setq i 0)
          (repeat (sslength ss)
            (if (entget (ssname ss i)) (ihs:nudos (ssname ss i)))
            (setq i (1+ i)))
          (ihs:actualizar-etq T)
          (ihs:marcar-nudos)
          (princ (strcat "\n" (itoa i) " tubería(s) actualizada(s)."
                         (if *ihs-tub-fijo* " Diámetro FIJO: el cálculo no lo cambia." "")))))))
  (ihs:end))

;;; IHSETQ - etiqueta manual
(defun c:IHSETQ (/ s)
  (ihs:start '())
  (while (setq s (entsel "\nSeleccione la tubería en el punto donde va la etiqueta <salir>: "))
    (ihs:etiquetar (car s) (ihs:w (cadr s))))
  (ihs:end))

;;; IHSFLUJO - flecha de sentido de flujo
(defun c:IHSFLUJO (/ s e p0 q ang d)
  (ihs:start '())
  (while (setq s (entsel "\nSeleccione la tubería donde va la flecha <salir>: "))
    (setq e (car s) p0 (vlax-curve-getclosestpointto e (ihs:w (cadr s))))
    (setq ang (ihs:angat e p0))
    (if (setq q (getpoint (trans p0 0 1) "\nIndique hacia dónde va el flujo: "))
      (progn
        (if (< (cos (- (angle p0 (ihs:w q)) ang)) 0) (setq ang (+ ang pi)))
        (setq d (ihs:getdata e))
        (ihs:flecha p0 ang (if d (ihs:capa-etq (car d)) (cdr (assoc 8 (entget e))))))))
  (ihs:end))

;;; IHSACTETQ - actualiza el texto de todas las etiquetas
(defun ihs:actualizar-etq (silencioso / ss i t1 x h e d n huer pt p0 vj conlon)
  (setq n 0 huer 0)
  (if (setq ss (ssget "_X" '((0 . "TEXT") (-3 ("IHS_ETQ")))))
    (progn
      ;; tuberías que ya tienen su texto de longitud
      (setq i 0)
      (repeat (sslength ss)
        (setq x (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget (ssname ss i) '("IHS_ETQ")))))) i (1+ i))
        (if (ihs:etq-lon-p x) (setq conlon (cons (cdr (assoc 1005 x)) conlon))))
      (setq i 0)
      (repeat (sslength ss)
        (setq t1 (ssname ss i))
        (setq x (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ")))))))
        (setq h (cdr (assoc 1005 x)))
        (setq e (if h (handent h)))
        (if (and e (entget e) (setq d (ihs:getdata e)))
          (progn
            (setq pt (cdr (assoc 11 (entget t1))) vj (cdr (assoc 1 (entget t1))))
            (if (or (not pt) (equal (ihs:2d pt) '(0.0 0.0) 1e-9)) (setq pt (cdr (assoc 10 (entget t1)))))
            (setq p0 (vlax-curve-getclosestpointto e pt))
            (entmod (subst (cons 1 (if (ihs:etq-lon-p x) (ihs:lonstr e p0) (ihs:etqstr-en d e p0)))
                           (assoc 1 (entget t1)) (entget t1)))
            ;; longitud activada y la etiqueta no tiene su texto L= (o es de antes, con «  L=» en el mismo
            ;; renglón): se pone abajo del tubo. Desactivada: se borran los textos L=
            (cond
              ((ihs:etq-lon-p x) (if (not (ihs:cfg "ETQLON" nil)) (entdel t1)))
              ((and (or (ihs:cfg "ETQLON" nil) (vl-string-search "  L=" vj)) (not (member h conlon)))
               (ihs:etq-lon e p0 (cdr (assoc 50 (entget t1))))
               (setq conlon (cons h conlon))))
            (setq n (1+ n)))
          (setq huer (1+ huer)))
        (setq i (1+ i)))))
  (setq i (ihs:rot-actualizar))
  (if (and (not silencioso) (> i 0)) (princ (strcat "\n" (itoa i) " rótulo(s) con elipse actualizado(s).")))
  (if (not silencioso)
    (princ (strcat "\n" (itoa n) " etiqueta(s) actualizada(s)."
                   (if (> huer 0) (strcat " " (itoa huer) " etiqueta(s) sin tubería (huérfanas).") ""))))
  n)
(defun c:IHSACTETQ () (ihs:start '()) (ihs:actualizar-etq nil) (ihs:end))

;;; IHSINFO - información de tubería
(defun c:IHSINFO (/ s d e)
  (ihs:start '())
  (if (setq s (entsel "\nSeleccione tubería: "))
    (progn
      (setq e (car s))
      (if (setq d (ihs:getdata e))
        (alert (strcat "TUBERÍA IHS"
                       "\n\nSistema:      " (cadr (ihs:sis (nth 0 d)))
                       "\nMaterial:      " (nth 1 d)
                       "\nDiámetro:     " (nth 2 d) " mm  (" (cond ((ihs:pulg (nth 2 d))) ("-")) "\")"
                       "\nPendiente:    " (ihs:pendstr (nth 3 d)) " %"
                       "\nTrayectoria: " (cadr (assoc (nth 4 d) *ihs-via*))
                       "\nTipo de tramo: " (ihs:tramo-nombre (nth 5 d))
                       (if (/= (nth 6 d) "") (strcat "   Depto. " (nth 6 d)) "")
                       "\nLongitud:     " (rtos (/ (ihs:largo e) (ihs:u)) 2 2) " m"
                       "\n\nEtiqueta: " (ihs:etqstr d)))
        (alert "La entidad no tiene datos IHS.\nUse IHSASIGNAR para convertirla en tubería."))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSNIVTUB - niveles de arrastre (plantilla) en cada vértice de un drenaje
;;; ---------------------------------------------------------------------------
(defun ihs:niveles-tub (e na0 pend inv / segs dist tot pts r lv)
  ;; devuelve lista ((punto nivel dist) ...) en sentido del flujo
  (setq tot (ihs:largo e) r '())
  (setq pts (cons (list (vlax-curve-getstartpoint e) 0.0)
                  (mapcar '(lambda (s) (list (nth 2 s) (vlax-curve-getdistatparam e (nth 5 s))))
                          (ihs:segmentos e))))
  (if inv (setq pts (reverse (mapcar '(lambda (x) (list (car x) (- tot (cadr x)))) pts))))
  (foreach x pts
    (setq lv (- na0 (* (/ pend 100.0) (/ (cadr x) (ihs:u)))))
    (setq r (cons (list (car x) lv (cadr x)) r)))
  (reverse r))

;; marca lo que anota IHSNIVTUB (para reemplazarlo al volver a correrlo)
;; p = nudo al que pertenece la anotación (para reemplazarla al repetir el comando)
(defun ihs:nivt-marca (e / p)
  (setq p *ihs-nivt-p*)
  (if (not (tblsearch "APPID" "IHS_NIVT")) (regapp "IHS_NIVT"))
  (if e (entmod (append (entget e) (list (list -3 (append (list "IHS_NIVT" (cons 1000 "NA"))
                                                            (if p (list (cons 1010 (ihs:3d p))))
                                                            ;; el punto del nudo guarda su N.A. (lo usa el isométrico)
                                                            (if *ihs-nivt-v* (list (cons 1040 *ihs-nivt-v*))))))))))
;; borra anotaciones IHSNIVTUB previas cerca de los puntos pts
(defun ihs:nivt-borrar (pts tol / ss i e p n x)
  (setq n 0)
  (if (setq ss (ssget "_X" '((-3 ("IHS_NIVT")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) p (ihs:2d (cdr (assoc 10 (entget e)))))
        (setq x (cdr (assoc 1010 (cdr (assoc "IHS_NIVT" (cdr (assoc -3 (entget e '("IHS_NIVT")))))))))
        (if x (setq p (ihs:2d x)))
        (if (vl-some '(lambda (q) (< (distance p (ihs:2d q)) tol)) pts)
          (progn (entdel e) (setq n (1+ n)))))))
  n)

;; anotación «NPT= +110.15 M / NA= +109.85 M  -0.30 M» con línea de llamada desde el nudo p
(defun ihs:nivt-npt (p npt na / lay h fe q w t1 t2 t3 l1 l2 g)
  (setq lay (ihs:capa-extra "I-NIVELES") h (* 0.9 (ihs:txh)) fe (ihs:fe)
        q (polar p (/ pi 4) (* 4.0 fe)))
  ;; anotativo: las piezas se dibujan normales y luego se juntan en un bloque anotativo
  (setq g (ihs:anot-grupo-p lay) *ihs-anot-no* g)
  (setq t1 (ihs:txt (list (+ (car q) (* 0.6 fe)) (+ (cadr q) (* 0.6 fe))) h 0.0
                    (strcat "NPT= " (ihs:nivstr npt) " M") lay "BL"))
  (ihs:nivt-marca t1)
  (setq t2 (ihs:txt (list (+ (car q) (* 0.6 fe)) (- (cadr q) (* 0.6 fe))) h 0.0
                    (strcat "NA= " (ihs:nivstr na) " M") lay "TL"))
  (ihs:nivt-marca t2)
  (setq w (* 0.75 h (max (strlen (strcat "NPT= " (ihs:nivstr npt) " M")) (strlen (strcat "NA= " (ihs:nivstr na) " M")))))
  (ihs:nivt-marca (setq l1 (ihs:ln p q lay)))
  (ihs:nivt-marca (setq l2 (ihs:ln q (list (+ (car q) w (* 1.2 fe)) (cadr q)) lay)))
  (setq t3 (ihs:txt (list (+ (car q) w (* 2.0 fe)) (cadr q)) h 0.0 (strcat (ihs:nivstr (- na npt)) " M") lay "ML"))
  (ihs:nivt-marca t3)
  (setq *ihs-anot-no* nil)
  (if g (ihs:anot-agrupar (list t1 t2 l1 l2 t3) p lay)))

;; recorre la red desde p0 (valor v0) sumando (fn tramo) en cada tramo; devuelve (nodos tramos-no-alcanzados)
;; nodos = ((punto valor) ...)
(defun ihs:nivt-recorrer (segs p0 v0 tol fn / nodos cola otros u lv k v)
  (setq nodos (list (list p0 v0)) cola (list p0) otros segs)
  (while cola
    (setq u (car cola) cola (cdr cola) lv (cadr (assoc u nodos)) k nil)
    (foreach sg otros
      (setq v (cond ((< (distance (car sg) u) tol) (caddr sg))
                    ((< (distance (caddr sg) u) tol) (car sg))))
      (if v
        (progn
          (setq k (cons sg k))
          (if (not (vl-some '(lambda (nd) (< (distance (car nd) v) tol)) nodos))
            (setq nodos (cons (list v (+ lv (apply fn (list sg)))) nodos)
                  cola (append cola (list v)))))))
    (foreach sg k (setq otros (vl-remove sg otros))))
  (list nodos otros))

;; extremo de tramo más cercano a p
(defun ihs:nivt-extremo (segs p / q)
  (foreach sg segs
    (foreach pt (list (car sg) (caddr sg))
      (if (or (not q) (< (distance p pt) (distance p q))) (setq q pt))))
  q)

;; IHSNIVTUB › Red: varias tuberías unidas. Dos formas:
;;  Descarga: se da el N.A. en la descarga (punto más bajo) y sube por cada rama.
;;  Inicio:   se da el N.A. de un punto de partida (el más alto, p. ej. un mueble) y baja en sentido del flujo
;;            hasta la descarga; las otras ramas que llegan se calculan subiendo desde su unión.
;; Usa la pendiente de cada tubería. Anota N.A. en cada nodo y vértice y la longitud de cada tramo.
(defun ihs:nivtub-red (/ ss i e d segs tol p0 na0 ps nas modo r nodos x pfx lon dflt otros pts mids off fpend npt)
  (setq tol (* 0.5 (ihs:tol-nudo)) pfx (ihs:cfg "NAPFX" "NA"))
  (princ "\nSeleccione las tuberías de drenaje (puede ser una ventana): ")
  (if (setq ss (ssget '((0 . "LINE,LWPOLYLINE,ARC"))))
    (progn
      ;; tramos rectos de todas las tuberías: (p-ini p-medio p-fin largo pendiente entidad)
      (setq i 0 dflt (ihs:cfg "ULTPEND" 2.0))
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) d (ihs:getdata e))
        (if (and d (ihs:grav-p (car d)))
          (foreach sg (ihs:segmentos e)
            (setq segs (cons (list (ihs:2d (nth 0 sg)) (nth 1 sg) (ihs:2d (nth 2 sg)) (nth 3 sg)
                                   (if (> (nth 3 d) 0) (nth 3 d) dflt) e)
                             segs)))))
      (if (not segs)
        (princ "\nNo hay tuberías de drenaje (sanitario o pluvial) en la selección.")
        (progn
          (setq fpend '(lambda (sg) (* (/ (nth 4 sg) 100.0) (/ (nth 3 sg) (ihs:u)))))
          (initget "Inicio Descarga")
          (setq modo (getkword (strcat "\n¿Qué nivel conoce? [Inicio (punto alto, en sentido del flujo)/Descarga (punto bajo)] <"
                                       (ihs:cfg "NIVMODO" "Inicio") ">: ")))
          (if (not modo) (setq modo (ihs:cfg "NIVMODO" "Inicio")))
          (ihs:setcfg "NIVMODO" modo)
          (if (= modo "Inicio")
            (if (setq ps (getpoint "\nPunto de INICIO (el más alto: salida del mueble, inicio del ramal): "))
              (progn
                (setq ps (ihs:nivt-extremo segs (ihs:2d (ihs:w ps))))
                (setq nas (getreal (strcat "\nNivel de arrastre en el inicio, en m <" (rtos (ihs:cfg "ULTNA" 0.0) 2 2) ">: ")))
                (if (not nas) (setq nas (ihs:cfg "ULTNA" 0.0)))
                (ihs:setcfg "ULTNA" nas)
                (setq p0 (getpoint "\nPunto de la DESCARGA <el extremo más lejano del inicio>: "))
                (if p0
                  (setq p0 (ihs:nivt-extremo segs (ihs:2d (ihs:w p0))))
                  ;; el nodo más lejano del inicio, medido por la tubería
                  (progn
                    (setq r (ihs:nivt-recorrer segs ps 0.0 tol '(lambda (sg) (nth 3 sg))) p0 ps x 0.0)
                    (foreach nd (car r) (if (> (cadr nd) x) (setq x (cadr nd) p0 (car nd))))))
                (setq na0 0.0)))
            (if (setq p0 (getpoint "\nPunto de la DESCARGA de la red (el más bajo: registro, bajada o salida): "))
              (progn
                (setq p0 (ihs:nivt-extremo segs (ihs:2d (ihs:w p0))))
                (setq na0 (getreal (strcat "\nNivel de arrastre en la descarga, en m <" (rtos (ihs:cfg "ULTNA" 0.0) 2 2) ">: ")))
                (if (not na0) (setq na0 (ihs:cfg "ULTNA" 0.0)))
                (ihs:setcfg "ULTNA" na0))))
          (if (and p0 (or (/= modo "Inicio") (equal (distance p0 ps) 0.0 1e-9)
                          (vl-some '(lambda (nd) (< (distance (car nd) ps) tol))
                                   (car (ihs:nivt-recorrer segs p0 0.0 tol fpend)))
                          (progn (princ "\nEl inicio no está unido con la descarga por la tubería seleccionada.") nil)))
            (progn
              (initget "Si No")
              (setq lon (/= "No" (getkword (strcat "\n¿Anotar longitud de cada tramo? [Si/No] <"
                                                   (if (ihs:cfg "NIVLON" T) "Si" "No") ">: "))))
              (ihs:setcfg "NIVLON" lon)
              ;; NPT: con él se anota «NPT= / NA=» y la profundidad, como en los planos de proyecto
              (initget "No")
              (setq npt (getreal (strcat "\nNivel de piso terminado (NPT) para anotar también la profundidad, en m, o [No] <"
                                         (if (ihs:cfg "NIVNPT" nil) (rtos (ihs:cfg "NIVNPT" 0.0) 2 2) "No") ">: ")))
              (cond ((= npt "No") (setq npt nil)) ((not npt) (setq npt (ihs:cfg "NIVNPT" nil))))
              (ihs:setcfg "NIVNPT" npt)
              ;; niveles desde la descarga hacia arriba: nivel = nivel de abajo + pendiente × largo
              (setq r (ihs:nivt-recorrer segs p0 na0 tol fpend) nodos (car r) otros (cadr r))
              ;; modo Inicio: se recorre todo para que el punto de inicio quede con el nivel dado
              (if (= modo "Inicio")
                (progn
                  (setq off (- nas (cadr (car (vl-remove-if-not '(lambda (nd) (< (distance (car nd) ps) tol)) nodos)))))
                  (setq nodos (mapcar '(lambda (nd) (list (car nd) (+ (cadr nd) off))) nodos))))
              ;; anotaciones (se reemplazan las de una corrida anterior en los mismos puntos)
              (setq pts (mapcar 'car nodos)
                    mids (vl-remove-if '(lambda (sg) (member sg otros)) segs))
              (ihs:nivt-borrar (append pts (mapcar 'cadr mids)) (max tol (* 3.0 (ihs:fe))))
              (foreach nd nodos
                (setq *ihs-nivt-p* (car nd) *ihs-nivt-v* (cadr nd))
                (ihs:nivt-marca (ihs:insertar "IHS_PUNTO" (car nd) 0.0 (ihs:fe) (ihs:capa-extra "I-NIVELES") nil))
                (setq *ihs-nivt-v* nil)
                (if npt
                  (ihs:nivt-npt (car nd) npt (cadr nd))
                  (progn
                    (ihs:txt (polar (car nd) (/ pi 4) (* 1.5 (ihs:fe))) (* 0.9 (ihs:txh)) 0.0
                             (strcat pfx " " (ihs:nivstr (cadr nd))) (ihs:capa-extra "I-NIVELES") "BL")
                    (ihs:nivt-marca (entlast))))
                (setq *ihs-nivt-p* nil))
              (if lon
                (foreach sg mids
                  (if (> (nth 3 sg) (* 6.0 (ihs:fe)))
                    (progn
                      (setq e (nth 5 sg) x (ihs:legible (ihs:angat e (nth 1 sg))))
                      (ihs:txt (polar (nth 1 sg) (- x (/ pi 2)) (* 1.2 (ihs:fe))) (* 0.9 (ihs:txh)) x
                               (strcat "L=" (rtos (/ (nth 3 sg) (ihs:u)) 2 2) " m") (ihs:capa-extra "I-NIVELES") "TC")
                      (setq *ihs-nivt-p* (nth 1 sg))
                      (ihs:nivt-marca (entlast))
                      (setq *ihs-nivt-p* nil)))))
              (princ (strcat "\n" (itoa (length nodos)) " nivel(es) anotado(s). Descarga: " pfx " "
                             (ihs:nivstr (cadr (assoc p0 nodos))) "   El más alto: " pfx " "
                             (ihs:nivstr (apply 'max (mapcar 'cadr nodos))) "."
                             (if otros (strcat " " (itoa (length otros)) " tramo(s) no se unen con la red"
                                               " (revise que lleguen a un nudo).") ""))))))))))

(defun c:IHSNIVTUB (/ s e d na0 pend inv lst pfx p lon k)
  (ihs:start '())
  (initget "Red Una")
  (setq k (getkword "\nNiveles de arrastre [Red (varias tuberías)/Una tubería] <Red>: "))
  (if (/= k "Una")
    (ihs:nivtub-red)
  (if (setq s (entsel "\nSeleccione la tubería de drenaje: "))
    (progn
      (setq e (car s) d (ihs:getdata e))
      (setq pfx (ihs:cfg "NAPFX" "NA"))
      (initget "Si No")
      (setq inv (= "Si" (getkword "\n¿El flujo va en sentido contrario al dibujo? [Si/No] <No>: ")))
      (setq na0 (getreal (strcat "\nNivel de arrastre (plantilla) al inicio del flujo, en m <"
                                 (rtos (ihs:cfg "ULTNA" 0.0) 2 2) ">: ")))
      (if (not na0) (setq na0 (ihs:cfg "ULTNA" 0.0)))
      (ihs:setcfg "ULTNA" na0)
      (setq pend (getreal (strcat "\nPendiente en % <" (ihs:pendstr (if d (nth 3 d) 2.0)) ">: ")))
      (if (not pend) (setq pend (if d (nth 3 d) 2.0)))
      (if d (ihs:setdata e (nth 0 d) (nth 1 d) (nth 2 d) pend (nth 4 d)))
      (initget "Si No")
      (setq lon (/= "No" (getkword (strcat "\n¿Anotar longitud de cada tramo? [Si/No] <"
                                           (if (ihs:cfg "NIVLON" T) "Si" "No") ">: "))))
      (ihs:setcfg "NIVLON" lon)
      (setq lst (ihs:niveles-tub e na0 pend inv))
      (foreach x lst
        (setq p (car x) *ihs-nivt-p* (ihs:2d p) *ihs-nivt-v* (cadr x))
        (ihs:nivt-marca (ihs:insertar "IHS_PUNTO" p 0.0 (ihs:fe) (ihs:capa-extra "I-NIVELES") nil))
        (setq *ihs-nivt-p* nil *ihs-nivt-v* nil)
        (ihs:txt (polar p (/ pi 4) (* 1.5 (ihs:fe))) (* 0.9 (ihs:txh)) 0.0
                 (strcat pfx " " (ihs:nivstr (cadr x))) (ihs:capa-extra "I-NIVELES") "BL"))
      (if lon
        (foreach sg (ihs:segmentos e)
          (if (> (nth 3 sg) (* 6.0 (ihs:fe)))
            (ihs:txt (polar (nth 1 sg) (- (ihs:legible (ihs:angat e (nth 1 sg))) (/ pi 2)) (* 1.2 (ihs:fe)))
                     (* 0.9 (ihs:txh)) (ihs:legible (ihs:angat e (nth 1 sg)))
                     (strcat "L=" (rtos (/ (nth 3 sg) (ihs:u)) 2 2) " m") (ihs:capa-extra "I-NIVELES") "TC"))))
      (ihs:actualizar-etq T)
      (princ (strcat "\nNivel final: " (ihs:nivstr (cadr (last lst)))
                     "   Longitud: " (rtos (/ (ihs:largo e) (ihs:u)) 2 2) " m")))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSISO - isométrico: Automático (desde la planta, 21_isoauto.lsp) o Manual (por direcciones)
;;; ---------------------------------------------------------------------------
(defun c:IHSISO (/ k)
  (ihs:start '())
  (initget "Automatico Manual")
  (setq k (getkword "\nIsométrico [Automatico (desde la planta)/Manual (por direcciones)] <Automatico>: "))
  (if (= k "Manual") (ihs:iso-manual) (ihs:iso-auto))
  (ihs:end))
(defun ihs:iso-manual (/ dat p0 p dir lng ang lay pts fac seg e lbl ents grupo)
  (if (setq dat (ihs:dlg-tub nil "Isométrico - datos del tramo"))
    (progn
      (setq lay (ihs:capa-iso (car dat)))
      (setq fac (getreal (strcat "\nFactor de longitud del isométrico <" (rtos (ihs:cfg "ISOF" 1.0) 2 2) ">: ")))
      (if fac (ihs:setcfg "ISOF" fac) (setq fac (ihs:cfg "ISOF" 1.0)))
      (if (setq p0 (getpoint "\nPunto inicial del isométrico: "))
        (progn
          (setq p (ihs:w p0) pts (list p))
          (princ "\nEje Este=30°, Norte=150°, Arriba=90°.")
          (while (progn
                   (initget "Este Oeste Norte Sur Arriba aBajo DAtos DEshacer")
                   (setq dir (ihs:kw (getkword "\nDirección [Este/Oeste/Norte/Sur/Arriba/aBajo/DAtos/DEshacer] <terminar>: ")
                                     '("Datos" "Deshacer"))))
            (cond
              ((= dir "Datos")
               (if (setq seg (ihs:dlg-tub dat "Isométrico - datos del tramo"))
                 (setq dat seg lay (ihs:capa-iso (car dat)))))
              ((= dir "Deshacer")
               (if (cdr pts)
                 (progn (foreach x (car ents) (entdel x))
                        (setq ents (cdr ents) pts (cdr pts) p (car pts)))))
              (T
               (setq ang (cdr (assoc dir '(("Este" . 30.0) ("Oeste" . 210.0) ("Norte" . 150.0)
                                           ("Sur" . 330.0) ("Arriba" . 90.0) ("aBajo" . 270.0)))))
               (setq ang (* pi (/ ang 180.0)))
               (if (setq lng (getdist "\nLongitud real del tramo (m): "))
                 (progn
                   (setq e (ihs:ln p (polar p ang (* lng fac (ihs:u))) lay) grupo (list e))
                   (if (nth 5 dat)
                     (setq grupo (cons (ihs:txt (polar (ihs:mid p (polar p ang (* lng fac (ihs:u)))) (+ (ihs:legible ang) (/ pi 2)) (* 0.8 (ihs:fe)))
                              (* 0.9 (ihs:txh)) (ihs:legible ang)
                              (if (ihs:grav-p (car dat))
                                (strcat (ihs:dtxt (nth 2 dat) (nth 1 dat)) " " (ihs:pendstr (nth 3 dat)) "%")
                                (ihs:dtxt (nth 2 dat) (nth 1 dat)))
                              (ihs:capa-etq (car dat)) "BC") grupo)))
                   (setq ents (cons grupo ents))
                   (setq p (polar p ang (* lng fac (ihs:u))) pts (cons p pts))))))))))))

;;; ---- 21_isoauto.lsp ----
;;; ===========================================================================
;;;  ISOMÉTRICO AUTOMÁTICO DESDE LA PLANTA (IHSISO › Automático)
;;;  Proyecta las tuberías de la planta a isométrico (Este 30°, Norte 150°, Arriba 90°) con su altura:
;;;   - drenaje: el N.A. que anotó IHSNIVTUB en cada nudo (entre nudos se interpola; sin N.A., piso - 0.30
;;;     con la pendiente de la tubería);
;;;   - presión (AF, AC, retorno, gas): por la trayectoria del tubo: losa = altura del entrepiso,
;;;     plafón = altura - 0.30, muro = 0.60, piso o sin indicar = 0, enterrada = -0.40 (sobre el NPT del nivel).
;;;  Verticales: donde se juntan extremos del mismo sistema a distinta altura (cambio de trayectoria o
;;;  columna entre niveles con el mismo punto base), salidas a mueble (hasta su altura h), coladeras,
;;;  T.V. (sube al entrepiso) y columnas sin pareja (suben o bajan un entrepiso).
;;;  Todo lleva XDATA IHS_ISOA para borrarlo y volver a generarlo.
;;; ===========================================================================

(defun ihs:isoa-marca (e)
  (if (not (tblsearch "APPID" "IHS_ISOA")) (regapp "IHS_ISOA"))
  (if (and e (entget e))
    (entmod (append (entget e) (list (list -3 (list "IHS_ISOA" (cons 1000 "ISO")))))))
  e)

(defun ihs:isoa-borrar (/ ss i n)
  (setq n 0)
  (if (not (tblsearch "APPID" "IHS_ISOA")) (regapp "IHS_ISOA"))
  (if (setq ss (ssget "_X" '((-3 ("IHS_ISOA")))))
    (progn
      (setq i 0)
      (repeat (sslength ss) (entdel (ssname ss i)) (setq i (1+ i) n (1+ n)))))
  n)

;; N.A. anotados por IHSNIVTUB: ((punto2d na) ...)
(defun ihs:isoa-nas (/ ss i e x p v r)
  (if (not (tblsearch "APPID" "IHS_NIVT")) (regapp "IHS_NIVT"))
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IHS_NIVT")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i)
              x (cdr (assoc "IHS_NIVT" (cdr (assoc -3 (entget e '("IHS_NIVT"))))))
              v (cdr (assoc 1040 x)) p (cdr (assoc 1010 x)))
        (if v (setq r (cons (list (ihs:2d (if p p (cdr (assoc 10 (entget e))))) v) r))))))
  r)

;; vértices de la tubería con su distancia desde el inicio: ((punto2d dist) ...); los arcos llevan su punto medio
(defun ihs:isoa-verts (e / sgs r d)
  (setq sgs (ihs:segmentos e) d 0.0
        r (list (list (ihs:2d (nth 0 (car sgs))) 0.0)))
  (foreach s sgs
    (if (> (distance (ihs:2d (nth 1 s)) (ihs:2d (ihs:mid (nth 0 s) (nth 2 s)))) (* 0.01 (nth 3 s)))
      (setq r (cons (list (ihs:2d (nth 1 s)) (+ d (* 0.5 (nth 3 s)))) r)))
    (setq d (+ d (nth 3 s))
          r (cons (list (ihs:2d (nth 2 s)) d) r)))
  (reverse r))

;; altura sobre el NPT del nivel para tubería a presión, por trayectoria
(defun ihs:isoa-zvia (via alt)
  (cond ((= via "LO") alt)
        ((= via "PL") (- alt 0.30))
        ((= via "MR") (ihs:cfg "ISOMR" 0.60))
        ((= via "EN") -0.40)
        (T 0.0)))

;; alturas de los vértices de una tubería de drenaje (en m, absolutas): N.A. anotado o pendiente
(defun ihs:isoa-zgrav (vs nas tol elev pend / known r k a b x)
  (setq pend (/ (if (> pend 0) pend 2.0) 100.0))
  (foreach v vs
    (setq x (vl-some '(lambda (q) (if (< (distance (car q) (car v)) tol) (cadr q))) nas))
    (setq known (cons (if x (list (cadr v) x)) known)))
  (setq known (reverse known))
  (if (vl-every 'null known)
    (mapcar '(lambda (v) (- elev (ihs:cfg "ISONA" 0.30) (* pend (/ (cadr v) (ihs:u))))) vs)
    (mapcar
      '(lambda (v k / a b)
         (cond
           (k (cadr k))
           (T
            ;; conocido anterior (a) y siguiente (b)
            (foreach q known (if (and q (< (car q) (cadr v))) (setq a q)))
            (foreach q (reverse known) (if (and q (> (car q) (cadr v))) (setq b q)))
            (cond
              ((and a b) (+ (cadr a) (* (- (cadr b) (cadr a)) (/ (- (cadr v) (car a)) (- (car b) (car a))))))
              (a (- (cadr a) (* pend (/ (- (cadr v) (car a)) (ihs:u)))))
              (T (+ (cadr b) (* pend (/ (- (car b) (cadr v)) (ihs:u)))))))))
      vs known)))

;; punto del isométrico: q = (x y z) en m relativos al punto base del nivel
(defun ihs:isoa-p (p0 q fac / k c s)
  (setq k (* fac (ihs:u)) c (cos (/ pi 6)) s 0.5)
  (list (+ (car p0) (* k c (- (car q) (cadr q))))
        (+ (cadr p0) (* k (+ (* s (+ (car q) (cadr q))) (caddr q))))
        0.0))

;; tramo del isométrico con su etiqueta (si cabe)
(defun ihs:isoa-tramo (p0 a b fac sis d etq / pa pb ang e lmin)
  (setq pa (ihs:isoa-p p0 a fac) pb (ihs:isoa-p p0 b fac) lmin (* 12.0 (ihs:fe)))
  (if (> (distance pa pb) 1e-6)
    (progn
      (ihs:isoa-marca (ihs:ln pa pb (ihs:capa-iso sis)))
      (if (and etq d (> (distance pa pb) lmin))
        (progn
          (setq ang (ihs:legible (angle pa pb)))
          (ihs:isoa-marca
            (ihs:txt (polar (ihs:mid pa pb) (+ ang (/ pi 2)) (* 0.8 (ihs:fe))) (* 0.9 (ihs:txh)) ang
                     (if (and (ihs:grav-p sis) (equal (caddr a) (caddr b) 0.5) (not (equal (ihs:2d a) (ihs:2d b) 1e-6)))
                       (strcat (ihs:dtxt (nth 2 d) (nth 1 d)) " " (ihs:pendstr (nth 3 d)) "%")
                       (ihs:dtxt (nth 2 d) (nth 1 d)))
                     (ihs:capa-etq sis) "BC")))))))

;; texto chico arriba de una vertical (mueble, T.V., columna)
(defun ihs:isoa-rotulo (p0 q fac sis txt)
  (if (and txt (/= txt ""))
    (ihs:isoa-marca
      (ihs:txt (polar (ihs:isoa-p p0 q fac) (/ pi 2) (* 0.8 (ihs:fe))) (* 0.8 (ihs:txh)) 0.0 txt
               (ihs:capa-etq sis) "BC"))))

(defun ihs:isoa-generar (ss p0 fac etq / nivs nas tol tolm i e d n vs zs elev alt rel ends blks
                                         a b g zl x z top nt nm at nseg)
  (setq nivs (ihs:niveles) nas (ihs:isoa-nas) tol (max (ihs:tol-nudo) (* 0.02 (ihs:u))) tolm (/ tol (ihs:u))
        i 0 nseg 0)
  ;; bloques donde la tubería sube o baja: (punto2d nombre atributos nivel)
  (setq blks (ssget "_X" '((0 . "INSERT") (410 . "Model"))) x nil)
  (if blks
    (repeat (sslength blks)
      (setq e (ssname blks i) i (1+ i) nm (ihs:blk-ihs e))
      (if (member nm '("IHS_SAM" "IHS_COL" "IHS_COLPL" "IHS_TV" "IHS_SUBE" "IHS_BAJA" "IHS_PASA" "IHS_BAN" "IHS_BAJ" "IHS_BAP"))
        (setq x (cons (list (ihs:2d (cdr (assoc 10 (entget e)))) nm (ihs:getatts e)) x)))))
  (setq blks x i 0)
  ;; tuberías: tramos y extremos
  (repeat (sslength ss)
    (setq e (ssname ss i) i (1+ i) d (ihs:getdata e))
    (if (and d (ihs:sis (car d)) (setq vs (ihs:isoa-verts e)) (setq n (ihs:nivel-de (car (car vs)) nivs)))
      (progn
        (setq elev (nth 3 n) alt (nth 4 n))
        (setq zs (if (ihs:grav-p (car d))
                   (ihs:isoa-zgrav vs nas tol elev (nth 3 d))
                   (mapcar '(lambda (v) (+ elev (ihs:isoa-zvia (nth 4 d) alt))) vs)))
        (setq rel (mapcar '(lambda (v z) (append (ihs:pz-xy (car v) n) (list z))) vs zs))
        (setq a (car rel))
        (foreach b (cdr rel)
          (ihs:isoa-tramo p0 a b fac (car d) d etq)
          (setq a b nseg (1+ nseg)))
        (foreach k (list (list (car vs) (car rel)) (list (last vs) (last rel)))
          (setq ends (cons (list (car d) (car (car k)) (cadr k) d elev alt) ends))))))
  ;; verticales donde se juntan extremos del mismo sistema a distinta altura (en planta o entre niveles)
  (setq x ends)
  (while x
    (setq a (car x)
          g (vl-remove-if-not '(lambda (q) (and (= (car q) (car a))
                                                (< (distance (ihs:2d (caddr q)) (ihs:2d (caddr a))) tolm)))
                              x)
          x (vl-remove-if '(lambda (q) (member q g)) x))
    (setq zl (vl-sort (mapcar '(lambda (q) (caddr (caddr q))) g) '<) z nil)
    (foreach zz zl
      (if (and z (> (- zz z) 0.01))
        (ihs:isoa-tramo p0 (list (car (caddr a)) (cadr (caddr a)) z) (list (car (caddr a)) (cadr (caddr a)) zz)
                        fac (car a) (nth 3 a) etq))
      (setq z zz))
    ;; salidas, coladeras, T.V. y columnas en ese punto de la planta
    (setq nt (vl-some '(lambda (q) (if (vl-some '(lambda (bk) (< (distance (car bk) (cadr q)) tol)) blks)
                                       (list q (vl-some '(lambda (bk) (if (< (distance (car bk) (cadr q)) tol) bk)) blks))))
                      g))
    (if nt
      (progn
        (setq b (cadr nt) a (car nt) nm (cadr b) at (caddr b) top nil)
        (cond
          ((= nm "IHS_SAM")
           (setq top (if (ihs:grav-p (car a))
                       (nth 4 a)
                       (+ (nth 4 a) (if (> (ihs:att# at "H") 0) (ihs:att# at "H") (ihs:cfg "ISOH" 0.60))))))
          ((member nm '("IHS_COL" "IHS_COLPL")) (setq top (nth 4 a)))
          ((= nm "IHS_TV") (setq top (+ (nth 4 a) (nth 5 a))))
          ((= (length zl) 1)
           (setq top (if (member nm '("IHS_SUBE" "IHS_PASA"))
                       (+ (car zl) (nth 5 a))
                       (- (car zl) (nth 5 a))))))
        (if (and top (> (abs (- top (if (> top (car zl)) (last zl) (car zl)))) 0.01))
          (progn
            (setq z (if (> top (car zl)) (last zl) (car zl)))
            (ihs:isoa-tramo p0 (list (car (caddr a)) (cadr (caddr a)) z) (list (car (caddr a)) (cadr (caddr a)) top)
                            fac (car a) (nth 3 a) nil)
            (ihs:isoa-rotulo p0 (list (car (caddr a)) (cadr (caddr a)) (max z top)) fac (car a)
                             (cond ((= nm "IHS_SAM") (cond ((cdr (assoc "ABR" at))) ((cdr (assoc "ID" at))) ("")))
                                   ((= nm "IHS_TV") "T.V.")
                                   ((member nm '("IHS_COL" "IHS_COLPL")) "COL.")
                                   (T ""))))))))
  (list nseg (length nas)))

(defun ihs:iso-auto (/ ss p0 fac etq r k)
  (princ "\nSeleccione las tuberías de la planta para el isométrico <todas>: ")
  (if (not (setq ss (ssget '((0 . "LINE,LWPOLYLINE,ARC") (-3 ("IHS"))))))
    (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC") (410 . "Model") (-3 ("IHS"))))))
  (if (not ss)
    (princ "\nNo hay tuberías IHS en el dibujo.")
    (progn
      (if (ssget "_X" '((-3 ("IHS_ISOA"))))
        (progn
          (initget "Si No")
          (if (/= "No" (getkword "\nYa hay un isométrico automático. ¿Borrarlo y hacer uno nuevo? [Si/No] <Si>: "))
            (princ (strcat "\n" (itoa (ihs:isoa-borrar)) " objeto(s) del isométrico anterior borrados.")))))
      (setq fac (getreal (strcat "\nFactor de longitud del isométrico <" (rtos (ihs:cfg "ISOF" 1.0) 2 2) ">: ")))
      (if fac (ihs:setcfg "ISOF" fac) (setq fac (ihs:cfg "ISOF" 1.0)))
      (initget "Si No")
      (setq etq (/= "No" (getkword (strcat "\n¿Etiquetar diámetros? [Si/No] <" (if (ihs:cfg "ISOETQ" T) "Si" "No") ">: "))))
      (ihs:setcfg "ISOETQ" etq)
      (if (setq p0 (getpoint "\nPunto base del isométrico (ahí cae el punto base de la planta): "))
        (progn
          (setq r (ihs:isoa-generar ss (ihs:w p0) fac etq))
          (princ (strcat "\nIsométrico: " (itoa (car r)) " tramo(s) de planta."
                         (if (= (cadr r) 0)
                           " Sin N.A. de IHSNIVTUB: el drenaje va a piso - 0.30 m con su pendiente (corra IHSNIVTUB > Red para usar sus niveles)."
                           (strcat " Drenaje con " (itoa (cadr r)) " N.A. de IHSNIVTUB."))
                         "\nAlturas de presión por trayectoria: losa = entrepiso, plafón = entrepiso - 0.30, muro = 0.60, piso o sin indicar = 0."
                         " Para rehacerlo, corra IHSISO > Automático otra vez.")))))))

;;; ---- 22_curvas.lsp ----
;;; ===========================================================================
;;;  DOBLECES DE TUBERÍA FLEXIBLE (PEX-a, PEX Coflex, multicapa PE-AL-PE)
;;;  Cambia esquinas de una polilínea por arcos con el radio mínimo de la ficha
;;;  técnica. modo: "R" doblar todas, "P" preguntar en cada esquina.
;;; ===========================================================================

(defun ihs:vunit (a b / d)
  (setq d (distance (ihs:2d a) (ihs:2d b)))
  (if (> d 1e-12) (list (/ (- (car b) (car a)) d) (/ (- (cadr b) (cadr a)) d))))

;; vértices 2D de una LWPOLYLINE y si tiene arcos
(defun ihs:pl-verts (e) (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget e))))
(defun ihs:pl-arcos-p (e)
  (vl-some '(lambda (g) (and (= (car g) 42) (/= (cdr g) 0.0))) (entget e)))

;; devuelve (dobleces codos avisos-gas)
(defun ihs:curvar (e mat dia cal modo / ed r v n i pa pv pn u1 u2 cs th d l1 l2 res nd nc ng gas sel cerr o fl)
  (setq ed (entget e) nd 0 nc 0 ng 0)
  (setq r (ihs:radio mat dia cal) gas (wcmatch mat "PE-AL-PE*"))
  (cond
    ((/= (cdr (assoc 0 ed)) "LWPOLYLINE") nil)
    ((not r) (princ (strcat "\nSin radio de doblez en ficha para " mat " Ø" dia " mm: se dejan codos.")))
    ((ihs:pl-arcos-p e) nil)
    (T
     (setq r (* (/ r 1000.0) (ihs:u)) v (ihs:pl-verts e) n (length v) cerr (= 1 (logand 1 (cdr (assoc 70 ed)))))
     (setq res (list (list (car v) 0.0)) i 1)
     (while (< i (1- n))
       (setq pa (nth (1- i) v) pv (nth i v) pn (nth (1+ i) v)
             u1 (ihs:vunit pa pv) u2 (ihs:vunit pv pn))
       (if (and u1 u2)
         (progn
           (setq cs (max -1.0 (min 1.0 (+ (* (car u1) (car u2)) (* (cadr u1) (cadr u2))))))
           (setq th (atan (sqrt (max 0.0 (- 1.0 (* cs cs)))) cs))     ; ángulo de deflexión
           (setq d (* r (/ (sin (/ th 2.0)) (cos (/ th 2.0)))))
           (setq l1 (distance pa pv) l2 (distance pv pn))
           (if (> i 1) (setq l1 (/ l1 2.0)))
           (if (< i (- n 2)) (setq l2 (/ l2 2.0)))
           (setq sel (cond ((< th 0.01) "Nada")
                           ((or (> d l1) (> d l2)) "NoCabe")
                           ((= modo "P")
                            (grdraw (polar (ihs:3d pv) (/ pi 4) (* 3 (ihs:fe))) (polar (ihs:3d pv) (* 1.25 pi) (* 3 (ihs:fe))) 1)
                            (grdraw (polar (ihs:3d pv) (* 0.75 pi) (* 3 (ihs:fe))) (polar (ihs:3d pv) (* 1.75 pi) (* 3 (ihs:fe))) 1)
                            (initget "Radio Codo")
                            (cond ((getkword (strcat "\nEsquina marcada (" (rtos (/ (* th 180.0) pi) 2 0)
                                                     "°): [Radio/Codo] <Radio>: ")))
                                  ("Radio")))
                           (T "Radio")))
           (cond
             ((= sel "Radio")
              (setq res (cons (list (list (+ (car pv) (* (car u2) d)) (+ (cadr pv) (* (cadr u2) d))) 0.0)
                              (cons (list (list (- (car pv) (* (car u1) d)) (- (cadr pv) (* (cadr u1) d)))
                                          (* (if (> (- (* (car u1) (cadr u2)) (* (cadr u1) (car u2))) 0) 1.0 -1.0)
                                             (/ (sin (/ th 4.0)) (cos (/ th 4.0)))))
                                    res))
                    nd (1+ nd))
              (if (and gas (> th (/ pi 4.0))) (setq ng (1+ ng))))
             ((= sel "Nada") (setq res (cons (list pv 0.0) res)))
             (T (setq res (cons (list pv 0.0) res) nc (1+ nc))
                (if (= sel "NoCabe") (princ "\nUna esquina no tiene espacio para el radio mínimo: queda con codo.")))))
         (setq res (cons (list pv 0.0) res)))
       (setq i (1+ i)))
     (redraw)
     (setq res (reverse (cons (list (last v) 0.0) res)))
     (if (> nd 0)
       (progn
         ;; ActiveX: nuevas coordenadas y abombamiento (bulge) de cada vértice
         (setq o (vlax-ename->vla-object e)
               fl (apply 'append (mapcar '(lambda (x) (list (car (car x)) (cadr (car x)))) res)))
         (vla-put-coordinates o (vlax-make-variant
                                  (vlax-safearray-fill (vlax-make-safearray vlax-vbDouble (cons 0 (1- (length fl)))) fl)))
         (setq i 0)
         (foreach x res (vla-setbulge o i (cadr x)) (setq i (1+ i)))
         (entupd e)))
     (if (> ng 0)
       (princ (strcat "\nAVISO GAS: " (itoa ng) " doblez(es) de más de 45° en multicapa. La norma solo los permite"
                      " con la tubería soportada en todo el doblez, sin calor y con doblador.")))))
  (list nd nc ng))

;;; IHSCURVAR - aplica dobleces a tuberías flexibles ya dibujadas
(defun c:IHSCURVAR (/ s e d modo cal r)
  (ihs:start '())
  (initget "Todas Preguntar")
  (setq modo (if (= (getkword "\nDoblar [Todas las esquinas/Preguntar en cada una] <Todas>: ") "Preguntar") "P" "R"))
  (initget "Si No")
  (setq cal (= "Si" (getkword "\n¿Doblado en caliente (solo PEX-a)? [Si/No] <No>: ")))
  (while (setq s (entsel "\nSeleccione tubería PEX o multicapa <salir>: "))
    (setq e (car s))
    (if (and (setq d (ihs:getdata e)) (ihs:flex-p (nth 1 d)))
      (progn
        (setq r (ihs:curvar e (nth 1 d) (nth 2 d) cal modo))
        (princ (strcat "\n" (itoa (car r)) " doblez(es), " (itoa (cadr r)) " codo(s)."))
        (ihs:actualizar-etq T)
        (ihs:marcar-nudos))
      (princ "\nNo es tubería IHS de material flexible (PEX-a, PEX Coflex o multicapa).")))
  (ihs:end))

;;; ---- 25_nudos.lsp ----
;;; ===========================================================================
;;;  NUDOS (TEES): cuando una tubería empieza o termina sobre otra del mismo
;;;  sistema, se ajusta el extremo exactamente sobre ella y la existente se parte
;;;  en ese punto, para que el dibujo y el cálculo tengan un nudo real.
;;; ===========================================================================

;; tolerancia de detección: 1 mm en papel
(defun ihs:tol-nudo () (* 1.0 (ihs:fe)))

;; mueve el extremo (ini = T: inicial) de una LINE o LWPOLYLINE al punto p
(defun ihs:mover-extremo (e ini p / ed typ v r n i)
  (setq ed (entget e) typ (cdr (assoc 0 ed)))
  (cond
    ((= typ "LINE")
     (entmod (subst (cons (if ini 10 11) (ihs:3d p)) (assoc (if ini 10 11) ed) ed)))
    ((= typ "LWPOLYLINE")
     (setq n (cdr (assoc 90 ed)) i 0)
     (foreach g ed
       (if (= (car g) 10)
         (progn
           (setq r (cons (if (or (and ini (= i 0)) (and (not ini) (= i (1- n)))) (cons 10 (ihs:2d p)) g) r))
           (setq i (1+ i)))
         (setq r (cons g r))))
     (entmod (reverse r))))
  (entupd e))

;; parte la tubería o en el punto p (sobre ella). Devuelve T si la partió.
(defun ihs:partir-en (o p / d prm a b typ etqs n1 n2)
  (setq typ (cdr (assoc 0 (entget o))) d (ihs:getdata o))
  (if (and d (member typ '("LWPOLYLINE" "LINE"))
           (equal (cond ((cdr (assoc 210 (entget o)))) ('(0.0 0.0 1.0))) '(0.0 0.0 1.0) 1e-6)
           (setq prm (vlax-curve-getparamatpoint o (vlax-curve-getclosestpointto o p)))
           (> prm (+ (vlax-curve-getstartparam o) 1e-6))
           (< prm (- (vlax-curve-getendparam o) 1e-6)))
    (progn
      (setq etqs (ihs:pz-etqs o)
            a (vlax-curve-getstartparam o) b (vlax-curve-getendparam o))
      (setq n1 (ihs:pz-trozo o a prm) n2 (ihs:pz-trozo o prm b))
      (foreach n (list n1 n2)
        (ihs:setdata7 n (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) (nth 5 d) (nth 6 d))
        (if (ihs:fijo-p o) (ihs:fijo-put n T))
        (if etqs (ihs:auto-etq n T nil)))
      (foreach x etqs (entdel x))
      (entdel o)
      T)))

;; revisa los dos extremos de e contra las demás tuberías del mismo sistema.
;; Devuelve el número de nudos creados.
(defun ihs:nudos (e / d tol ss i o od n ext p cp hecho)
  (setq d (ihs:getdata e) tol (ihs:tol-nudo) n 0)
  (if (and d (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE") (410 . "Model") (-3 ("IHS"))))))
    (foreach ini '(T nil)
      (setq p (if ini (vlax-curve-getstartpoint e) (vlax-curve-getendpoint e)) hecho nil i 0)
      (repeat (sslength ss)
        (setq o (ssname ss i) i (1+ i))
        (if (and (not hecho) (not (eq o e)) (entget o)
                 (setq od (ihs:getdata o))
                 (or (= (car od) (car d))
                     (and (= (car d) "RAC") (= (car od) "AC"))))   ; el retorno puede llegar a media A.C.
          (progn
            (setq cp (vlax-curve-getclosestpointto o p))
            (if (and (< (distance (ihs:2d cp) (ihs:2d p)) tol)
                     (> (distance (ihs:2d cp) (ihs:2d (vlax-curve-getstartpoint o))) tol)
                     (> (distance (ihs:2d cp) (ihs:2d (vlax-curve-getendpoint o))) tol))
              (progn
                (if (> (distance (ihs:2d cp) (ihs:2d p)) 1e-8) (ihs:mover-extremo e ini cp))
                (if (ihs:partir-en o cp) (setq n (1+ n) hecho T)))))))))
  n)

;;; ---------------------------------------------------------------------------
;;;  PUNTOS DE REVISIÓN en la capa IHS-NUDOS (no se imprime; se apaga para entregar)
;;;   punto relleno  = nudo: ahí se unen 2 o más tuberías del mismo sistema
;;;   círculo hueco  = extremo libre: debe llegar a un mueble, fuente o tapón
;;; ---------------------------------------------------------------------------
(defun ihs:capa-nudos (/ lay)
  (setq lay (ihs:capa "IHS-NUDOS" 3 "Continuous" 0 "Nudos y extremos libres para revisar (no se imprime)"))
  (vl-catch-all-apply 'vla-put-plottable (list (vla-item (vla-get-layers (ihs:doc)) lay) :vlax-false))
  lay)

(defun ihs:punto (p r relleno col lay / a b)
  (setq a (polar p pi r) b (polar p 0.0 r))
  (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) (cons 62 col)
                 '(100 . "AcDbPolyline") '(90 . 2) '(70 . 1)
                 (cons 43 (if relleno r (* 0.15 r)))
                 (cons 10 (ihs:2d (if relleno (polar p pi (/ r 2.0)) a))) '(42 . 1.0)
                 (cons 10 (ihs:2d (if relleno (polar p 0.0 (/ r 2.0)) b))) '(42 . 1.0))))

;; símbolos que justifican un extremo libre: mueble, aparato, fuente, montante, tapón, registro, medidor...
(setq *ihs-blk-extremo*
  '("IHS_SAM" "IHS_APGAS" "IHS_TAPON" "IHS_PASA" "IHS_TV" "IHS_VAA" "IHS_VJARD" "IHS_JA" "IHS_SIAMESA" "IHS_ROC"
    "IHS_LLENADO" "IHS_CLEANOUT" "IHS_TRAMPA" "IHS_BIODIG" "IHS_GARGOLA" "IHS_REJILLA" "IHS_MEDGASN" "IHS_MED"
    "IHS_CESPOL" "IHS_MANOM"))
(defun ihs:blk-justifica (n / b)
  (or (member n *ihs-blk-extremo*) (wcmatch n "IHS_REG*")
      (and (setq b (ihs:pz-simb n)) (member (cadr b) '(M F C R)))))

;; ((punto-inserción min max) ...) de los símbolos que justifican extremos libres
(defun ihs:justificantes (/ ss i e o mn mx r n)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (ihs:blk-justifica (setq n (ihs:blk-ihs e)))
          (progn
            (setq o (vlax-ename->vla-object e))
            ;; la caja solo para símbolos sin rótulos (los atributos agrandan la caja) o equipos grandes
            (if (or (and (assoc 66 (entget e))
                         (not (member n '("IHS_CIST" "IHS_TINACO" "IHS_HIDRO" "IHS_TANQUE" "IHS_CARCAMO"))))
                    (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list o 'mn 'mx))))
              (setq mn nil mx nil)
              (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx)))
            (setq r (cons (list (cdr (assoc 10 (entget e))) mn mx) r)))))))
  r)

(defun ihs:en-caja (p mn mx m)
  (and mn (<= (- (car mn) m) (car p) (+ (car mx) m)) (<= (- (cadr mn) m) (cadr p) (+ (cadr mx) m))))
(defun ihs:extremo-justificado (p js rad / ok)
  (foreach j js
    (if (and (not ok)
             (or (< (distance (ihs:2d p) (ihs:2d (car j))) rad)
                 ;; símbolos chicos: su caja más el radio; grandes (cisterna, tinaco): dentro de su caja
                 (ihs:en-caja p (cadr j) (caddr j)
                              (if (and (cadr j) (< (distance (ihs:2d (cadr j)) (ihs:2d (caddr j))) (* 12.0 rad)))
                                rad (ihs:tol-nudo)))))
      (setq ok T)))
  ok)

;; extremo de retorno que llega junto a una tubería de A.C. (ahí se une en el cálculo)
(defun ihs:extremo-en-ac (p acs rad / ok)
  (foreach e acs
    (if (and (not ok) (< (distance (ihs:2d p) (ihs:2d (vlax-curve-getclosestpointto e p))) rad))
      (setq ok T)))
  ok)

;; borra y vuelve a dibujar todos los puntos. Devuelve (nudos sueltos justificados lista-de-sueltos)
;;   punto relleno = nudo · círculo chico gris = extremo en mueble / símbolo · círculo naranja con cruz = SUELTO
(defun ihs:marcar-nudos (/ lay ss i e d grupos g tol r c nn nl nj col js rad acs sueltos)
  (setq lay (ihs:capa-nudos) tol (ihs:tol-nudo) r (* 0.9 (ihs:fe)) nn 0 nl 0 nj 0
        rad (* (ihs:cfg "PZRADIO" 0.5) (ihs:u)))
  (if (setq ss (ssget "_X" (list (cons 8 lay))))
    (progn (setq i 0) (repeat (sslength ss) (entdel (ssname ss i)) (setq i (1+ i)))))
  ;; extremos por sistema: ((sis (punto cuenta) ...) ...)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,POLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (setq d (ihs:getdata e))
          (progn
            (if (= (car d) "AC") (setq acs (cons e acs)))
            (foreach p (list (vlax-curve-getstartpoint e) (vlax-curve-getendpoint e))
              (setq g (cdr (assoc (car d) grupos)) c nil)
              (foreach x g (if (and (not c) (< (distance (ihs:2d (car x)) (ihs:2d p)) tol)) (setq c x)))
              (setq g (if c (subst (list (car c) (1+ (cadr c))) c g) (cons (list p 1) g)))
              (setq grupos (if (assoc (car d) grupos)
                             (subst (cons (car d) g) (assoc (car d) grupos) grupos)
                             (cons (cons (car d) g) grupos)))))))))
  (setq js (ihs:justificantes))
  (foreach gs grupos
    (setq col (cond ((nth 3 (ihs:sis (car gs)))) (3)))
    (foreach x (cdr gs)
      (cond
        ((>= (cadr x) 2)
         (ihs:punto (car x) r T col lay) (setq nn (1+ nn)))
        ((or (ihs:extremo-justificado (car x) js rad)
             (and (= (car gs) "RAC") (ihs:extremo-en-ac (car x) acs rad)))
         (ihs:punto (car x) (* 0.8 r) nil 8 lay) (setq nj (1+ nj)))
        (T
         (ihs:punto (car x) (* 2.2 r) nil 30 lay)
         (ihs:ln (polar (car x) (* 0.25 pi) (* 2.2 r)) (polar (car x) (* 1.25 pi) (* 2.2 r)) lay)
         (entmod (append (entget (entlast)) '((62 . 30))))
         (ihs:ln (polar (car x) (* 0.75 pi) (* 2.2 r)) (polar (car x) (* 1.75 pi) (* 2.2 r)) lay)
         (entmod (append (entget (entlast)) '((62 . 30))))
         (setq nl (1+ nl) sueltos (cons (car x) sueltos))))))
  (list nn nl nj (reverse sueltos)))

;; ---------------------------------------------------------------------------
;;  TUBERÍAS SOBREPUESTAS: tramos rectos del mismo sistema encimados (uno sobre otro en una parte de su largo)
;; ---------------------------------------------------------------------------
;; segmentos rectos de una tubería: lista de (p1 p2); los arcos (bulge) no cuentan
(defun ihs:sob-segs (e / ed typ pts bs r i n)
  (setq ed (entget e) typ (cdr (assoc 0 ed)))
  (cond
    ((= typ "LINE") (list (list (ihs:2d (cdr (assoc 10 ed))) (ihs:2d (cdr (assoc 11 ed))))))
    ((= typ "LWPOLYLINE")
     (foreach x ed
       (cond ((= (car x) 10) (setq pts (cons (ihs:2d (cdr x)) pts) bs (cons 0.0 bs)))
             ((and (= (car x) 42) bs) (setq bs (cons (cdr x) (cdr bs))))))
     (setq pts (reverse pts) bs (reverse bs) n (length pts) i 0)
     (if (= 1 (logand 1 (cdr (assoc 70 ed)))) (setq pts (append pts (list (car pts))) bs (append bs (list 0.0))))
     (while (< i (1- (length pts)))
       (if (< (abs (nth i bs)) 1e-9) (setq r (cons (list (nth i pts) (nth (1+ i) pts)) r)))
       (setq i (1+ i)))
     (reverse r))))

;; parte encimada de dos segmentos (a y b: (p1 p2)), o nil. Devuelve (q1 q2) sobre a.
(defun ihs:sob-par (a b tol / p q l ux uy d1 d2 t1 t2 lo hi)
  (setq p (car a) q (cadr a) l (distance p q))
  (if (> l tol)
    (progn
      (setq ux (/ (- (car q) (car p)) l) uy (/ (- (cadr q) (cadr p)) l))
      ;; distancia de los extremos de b a la recta de a
      (setq d1 (abs (- (* ux (- (cadr (car b)) (cadr p))) (* uy (- (car (car b)) (car p)))))
            d2 (abs (- (* ux (- (cadr (cadr b)) (cadr p))) (* uy (- (car (cadr b)) (car p))))))
      (if (and (< d1 tol) (< d2 tol))
        (progn
          (setq t1 (+ (* ux (- (car (car b)) (car p))) (* uy (- (cadr (car b)) (cadr p))))
                t2 (+ (* ux (- (car (cadr b)) (car p))) (* uy (- (cadr (cadr b)) (cadr p)))))
          (setq lo (max 0.0 (min t1 t2)) hi (min l (max t1 t2)))
          (if (> (- hi lo) (* 3.0 tol))
            (list (list (+ (car p) (* ux lo)) (+ (cadr p) (* uy lo)))
                  (list (+ (car p) (* ux hi)) (+ (cadr p) (* uy hi))))))))))

;; busca pares encimados en todo el dibujo. Devuelve lista de (e1 e2 q1 q2).
(defun ihs:sobrepuestas (/ ss i e d l tol r a b k ov mx)
  (setq tol (ihs:tol-nudo))
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (setq d (ihs:getdata e))
          (foreach s (ihs:sob-segs e)
            ;; (xmin xmax sis ent seg)
            (setq l (cons (list (- (min (car (car s)) (car (cadr s))) tol) (+ (max (car (car s)) (car (cadr s))) tol)
                                (car d) e s) l)))))))
  (setq l (vl-sort l '(lambda (x y) (< (car x) (car y)))))
  (while l
    (setq a (car l) l (cdr l) k l)
    ;; la lista va ordenada por x mínima: al pasar la x máxima de a ya no hay más candidatos
    (while (and k (<= (car (setq b (car k))) (cadr a)))
      (setq k (cdr k))
      (if (and (= (nth 2 a) (nth 2 b))                            ; mismo sistema
               (not (eq (nth 3 a) (nth 3 b)))                     ; tuberías distintas
               (setq ov (ihs:sob-par (nth 4 a) (nth 4 b) tol)))
        ;; un par por pareja de tuberías (se queda el encimado más largo)
        (progn
          (setq mx (car (vl-remove-if-not
                          '(lambda (x) (or (and (eq (car x) (nth 3 a)) (eq (cadr x) (nth 3 b)))
                                           (and (eq (car x) (nth 3 b)) (eq (cadr x) (nth 3 a)))))
                          r)))
          (cond
            ((not mx) (setq r (cons (list (nth 3 a) (nth 3 b) (car ov) (cadr ov)) r)))
            ((> (distance (car ov) (cadr ov)) (distance (caddr mx) (cadddr mx)))
             (setq r (subst (list (nth 3 a) (nth 3 b) (car ov) (cadr ov)) mx r))))))))
  (reverse r))

;; marca cada encimado en IHS-NUDOS: franja roja sobre la parte encimada y el texto SOBREPUESTA
(defun ihs:marcar-sobrepuestas (pares / lay w)
  (setq lay (ihs:capa-nudos) w (* 1.2 (ihs:fe)))
  (foreach x pares
    (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(62 . 1)
                   '(100 . "AcDbPolyline") '(90 . 2) '(70 . 0) (cons 43 w)
                   (cons 10 (caddr x)) (cons 10 (cadddr x))))
    (ihs:txt (polar (ihs:mid (caddr x) (cadddr x)) (/ pi 2) (* 2.0 (ihs:fe))) (* 0.8 (ihs:txh)) 0.0
             "SOBREPUESTA" lay "BC")
    (entmod (append (entget (entlast)) '((62 . 1)))))
  pares)

(defun ihs:sob-desc (e / d)
  (setq d (ihs:getdata e))
  (strcat (cond ((ihs:sis-abr (car d))) ((car d))) " " (cond ((nth 1 d)) ("")) " " (cond ((nth 2 d)) (""))
          " L=" (rtos (/ (vlax-curve-getdistatparam e (vlax-curve-getendparam e)) (ihs:u)) 2 2) " m"
          " (capa " (cdr (assoc 8 (entget e))) ")"))

;; recorre los pares: muestra los dos tubos y deja borrar uno
(defun ihs:recorrer-sobrepuestas (pares / i k n)
  (setq i 0 n (length pares))
  (foreach x pares
    (if (and (/= k "Salir") (entget (car x)) (entget (cadr x)))
      (progn
        (setq i (1+ i))
        (vl-cmdf "_.ZOOM" "_C" (trans (ihs:mid (caddr x) (cadddr x)) 0 1) (* 60.0 (ihs:fe)))
        (redraw (car x) 3) (redraw (cadr x) 3)
        (princ (strcat "\nSobrepuesta " (itoa i) " de " (itoa n) ":"
                       "\n  1) " (ihs:sob-desc (car x))
                       "\n  2) " (ihs:sob-desc (cadr x))))
        (initget "Borrar1 bOrrar2 Siguiente sAlir")
        (setq k (ihs:kw (getkword "\n[Borrar1/bOrrar2/Siguiente/sAlir] <Siguiente>: ")
                        '("Borrar1" "Borrar2" "Siguiente" "Salir")))
        (if (entget (car x)) (redraw (car x) 4))
        (if (entget (cadr x)) (redraw (cadr x) 4))
        (cond ((= k "Borrar1") (entdel (car x)) (princ "\nTubería 1 borrada."))
              ((= k "Borrar2") (entdel (cadr x)) (princ "\nTubería 2 borrada."))))))
  (princ))

;;; IHSNUDOS - crea las tees que falten en todo el dibujo y pone los puntos de revisión
(defun c:IHSNUDOS (/ ss i e n l m k p sob)
  (ihs:start '())
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq i 0)
      (repeat (sslength ss) (setq l (cons (ssname ss i) l) i (1+ i)))
      (foreach e l
        (if (entget e) (setq n (+ n (ihs:nudos e)))))))
  (if (> n 0) (ihs:actualizar-etq T))
  (setq m (ihs:marcar-nudos) sob (ihs:marcar-sobrepuestas (ihs:sobrepuestas)))
  (princ (strcat "\n" (itoa n) " tee(s) nueva(s). Capa IHS-NUDOS: " (itoa (car m)) " nudo(s) (punto relleno), "
                 (itoa (caddr m)) " extremo(s) en mueble o símbolo (círculo gris) y "
                 (itoa (cadr m)) " extremo(s) SUELTO(S) sin mueble ni símbolo (círculo naranja con cruz)."
                 "\nLa capa no se imprime; apáguela o congélela para entregar el plano."))
  (if sob
    (progn
      (princ (strcat "\n*** " (itoa (length sob)) " TUBERÍA(S) SOBREPUESTA(S): marcadas en rojo con «SOBREPUESTA» "
                     "en la capa IHS-NUDOS. Una de cada par sobra (el cálculo las contaría dos veces). ***"))
      (initget "Si No")
      (if (/= "No" (getkword "\n¿Revisar las sobrepuestas una por una y borrar la que sobre? [Si/No] <Si>: "))
        (ihs:recorrer-sobrepuestas sob)))
    (princ "\nSin tuberías sobrepuestas."))
  (if (> (cadr m) 0)
    (progn
      (initget "Si No")
      (if (= "Si" (getkword "\n¿Recorrer los extremos sueltos uno por uno? [Si/No] <No>: "))
        (progn
          (setq i 0 k nil)
          (foreach p (nth 3 m)
            (if (/= k "Salir")
              (progn
                (setq i (1+ i))
                (vl-cmdf "_.ZOOM" "_C" (trans p 0 1) (* 60.0 (ihs:fe)))
                (initget "SIguiente SAlir")
                (setq k (ihs:kw (getkword (strcat "\nExtremo suelto " (itoa i) " de " (itoa (cadr m))
                                                  " [SIguiente/SAlir] <SIguiente>: "))
                                '("Siguiente" "Salir"))))))))))
  (ihs:end))

;;; ---- 26_rotulos.lsp ----
;;; ===========================================================================
;;;  RÓTULOS DE GRUPO: elipse sobre varias tuberías + flecha + un renglón por tubo
;;;  «TAF-Ø 3/4" - 0.46 LPS», «TAN-Ø 4" PEND. 2%». Se actualizan al recalcular.
;;;  MTEXT con XDATA IHS_ROT: (1010 p1) (1010 p2) = extremos de la elipse (WCS),
;;;  (1005 elipse) (1005 flecha)
;;; ===========================================================================

;; prefijo del rótulo por sistema
(setq *ihs-rot-pfx*
  '(("AF" . "TAF") ("AC" . "TAC") ("RAC" . "TAR") ("AT" . "TAT") ("SAN" . "TAN") ("JAB" . "TAJ")
    ("VEN" . "TV") ("PLU" . "TAP") ("GLP" . "TG") ("GN" . "TGN") ("PCI" . "TCI")))

(defun ihs:rot-diam (d / p)
  (if (setq p (ihs:pulg d)) (strcat "%%c " p "\"") (strcat "%%c " d " mm")))

;; renglón de una tubería
(defun ihs:rot-linea (e / d q s)
  (setq d (ihs:getdata e))
  (setq s (strcat (cond ((cdr (assoc (car d) *ihs-rot-pfx*))) ((car d))) "-" (ihs:rot-diam (nth 2 d))))
  (cond
    ((ihs:grav-p (car d))
     (if (and (/= (car d) "VEN") (> (nth 3 d) 0)) (setq s (strcat s " PEND. " (ihs:pendstr (nth 3 d)) "%"))))
    ((and (setq q (ihs:q-get e)) (> q 0.0005))
     ;; gas: el cálculo da el consumo en m3/h
     (setq s (strcat s " - " (rtos q 2 2) (if (= (ihs:sis-fam (car d)) "GAS") " M3/H" " LPS")))))
  s)

;; tuberías IHS que cruza la línea p1-p2 (WCS), ordenadas por sistema y luego por posición.
;; Se usa IntersectWith con una línea temporal (sirve aunque la zona no esté en pantalla).
(defun ihs:rot-tubos (p1 p2 / ss i e l ln x0 x1 y0 y1 bb mn mx)
  (setq x0 (min (car p1) (car p2)) x1 (max (car p1) (car p2))
        y0 (min (cadr p1) (cadr p2)) y1 (max (cadr p1) (cadr p2)))
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq ln (vlax-ename->vla-object (ihs:ln p1 p2 "0")) i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (setq bb (vl-catch-all-apply 'vla-getboundingbox (list (vlax-ename->vla-object e) 'mn 'mx)))
        (if (and (not (vl-catch-all-error-p bb))
                 (<= (car (vlax-safearray->list mn)) x1) (>= (car (vlax-safearray->list mx)) x0)
                 (<= (cadr (vlax-safearray->list mn)) y1) (>= (cadr (vlax-safearray->list mx)) y0)
                 (ihs:getdata e)
                 (vlax-invoke ln 'IntersectWith (vlax-ename->vla-object e) acExtendNone))
          (setq l (cons (list (cond ((ihs:pos (car (ihs:getdata e)) (mapcar 'car *ihs-sis*))) (99))
                              (distance (ihs:2d p1) (ihs:2d (vlax-curve-getclosestpointto e p1)))
                              e)
                        l))))
      (vla-delete ln)
      (setq l (vl-sort l '(lambda (a b) (if (= (car a) (car b)) (< (cadr a) (cadr b)) (< (car a) (car b))))))
      (mapcar 'caddr l))))

;; texto del rótulo (renglones sin repetir, separados con \P)
(defun ihs:rot-texto (tubos / ls s)
  (foreach e tubos
    (setq s (ihs:rot-linea e))
    (if (not (member s ls)) (setq ls (cons s ls))))
  (if ls (ihs:join (reverse ls) "\\P")))

(defun ihs:rot-crear (p1 p2 p3 / tubos str lay c hv ratio el fl tx tip izq h)
  (setq tubos (ihs:rot-tubos p1 p2))
  (if (not tubos)
    (progn (princ "\nLa elipse no cruza tuberías IHS.") nil)
    (progn
      (setq str (ihs:rot-texto tubos)
            lay (ihs:capa-extra "I-ROTULOS")
            c (ihs:mid p1 p2)
            hv (mapcar '(lambda (a b) (* 0.5 (- b a))) (ihs:3d p1) (ihs:3d p2))
            ratio (min 1.0 (/ (* 1.0 (ihs:fe)) (max 1e-9 (distance p1 c)))))
      (entmake (list '(0 . "ELLIPSE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbEllipse")
                     (cons 10 (ihs:3d c)) (cons 11 hv) '(210 0.0 0.0 1.0) (cons 40 ratio)
                     '(41 . 0.0) (cons 42 (* 2 pi))))
      (setq el (entlast))
      ;; flecha: del texto al extremo de la elipse más cercano
      (setq tip (if (< (distance p3 p1) (distance p3 p2)) p1 p2)
            izq (< (car p3) (car tip)) h (ihs:txh))
      (setq fl (ihs:rot-flecha p3 tip lay))
      ;; texto a un lado del arranque de la flecha
      (entmake (list '(0 . "MTEXT") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbMText")
                     (cons 10 (ihs:3d (polar p3 (if izq pi 0.0) (* 1.0 (ihs:fe))))) (cons 40 h) '(41 . 0.0)
                     (cons 71 (if izq 6 4)) '(7 . "IHS_TXT") (cons 1 str)))
      (setq tx (entlast))
      (if (ihs:anot-en lay) (vl-catch-all-apply 'ihs:anot-mtexto (list tx)))
      (if (not (tblsearch "APPID" "IHS_ROT")) (regapp "IHS_ROT"))
      (entmod (append (entget tx)
                      (list (list -3 (list "IHS_ROT" (cons 1010 (ihs:3d p1)) (cons 1010 (ihs:3d p2))
                                           (cons 1005 (cdr (assoc 5 (entget el))))
                                           (cons 1005 (cdr (assoc 5 (entget fl)))))))))
      (length tubos))))

;; flecha: línea del texto a la elipse + punta de ancho variable. Con anotativos, la punta va en un bloque
;; anotativo con base en la punta (toma el tamaño de cada escala); la línea llega a la elipse.
;; Devuelve la línea (su handle se guarda en el rótulo).
(defun ihs:rot-flecha (p q lay / L a pb ln)
  (setq L (* 2.5 (ihs:fe)) a (angle p q))
  (if (< (distance p q) (* 1.5 L)) (setq L (* 0.5 (distance p q))))
  (setq pb (polar q (+ a pi) L))
  (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
                 '(90 . 2) '(70 . 0) (cons 10 (ihs:2d p)) (cons 10 (ihs:2d pb))))
  (setq ln (entlast))
  (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
                 '(90 . 2) '(70 . 0)
                 (cons 10 (ihs:2d pb)) (cons 40 (* 0.9 (ihs:fe))) '(41 . 0.0)
                 (cons 10 (ihs:2d q))))
  (ihs:anot-agrupar (list (entlast)) q lay)
  ln)

;; vuelve a escribir los rótulos con los datos actuales de las tuberías. Devuelve cuántos.
(defun ihs:rot-actualizar (/ ss i t1 x pts tubos str n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "MTEXT") (-3 ("IHS_ROT")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq t1 (ssname ss i) i (1+ i))
        (setq x (cdr (assoc "IHS_ROT" (cdr (assoc -3 (entget t1 '("IHS_ROT"))))))
              pts (mapcar 'cdr (vl-remove-if-not '(lambda (y) (= (car y) 1010)) x)))
        (if (and (= (length pts) 2) (setq tubos (ihs:rot-tubos (car pts) (cadr pts)))
                 (setq str (ihs:rot-texto tubos)))
          (progn
            (entmod (subst (cons 1 str) (assoc 1 (entget t1)) (entget t1)))
            (setq n (1+ n)))))))
  n)

;;; IHSROTULO - rótulo de grupo con elipse
(defun c:IHSROTULO (/ p1 p2 p3 n)
  (ihs:start '())
  (princ "\nRótulo con elipse: trace la elipse ATRAVESADA a las tuberías (de un lado al otro del grupo).")
  (while (and (setq p1 (getpoint "\nPrimer extremo de la elipse <salir>: "))
              (setq p2 (getpoint p1 "\nSegundo extremo de la elipse: "))
              (setq p3 (getpoint (ihs:mid p1 p2) "\nPunto donde va el texto: ")))
    (if (setq n (ihs:rot-crear (ihs:w p1) (ihs:w p2) (ihs:w p3)))
      (princ (strcat "\nRótulo de " (itoa n) " tubería(s). El gasto (LPS) sale después de IHSCALCULAR."))))
  (ihs:end))

;;; ---- 27_copiar.lsp ----
;;; ===========================================================================
;;;  COPIAR Y REFLEJAR INSTALACIONES (departamentos iguales)
;;;   IHSCOPIAR : copia la instalación seleccionada a uno o varios puntos
;;;   IHSESPEJO : refleja (mirror) la instalación respecto a un eje
;;;   IHSCLAVE  : agrega o cambia la clave de departamento en los IDs de muebles
;;;  En la copia cada mueble recibe un ID nuevo (las salidas A.F., A.C. y desagüe
;;;  de un mismo mueble siguen compartiendo ID), los registros se renumeran, las
;;;  etiquetas se ligan a la tubería copiada y se forman las tees con lo existente.
;;; ===========================================================================

;; reflejo de un punto respecto a la recta a-b (plano XY)
(defun ihs:refl (p a b)
  (polar (ihs:3d a) (- (* 2.0 (angle (ihs:2d a) (ihs:2d b))) (angle (ihs:2d a) (ihs:2d p)))
         (distance (ihs:2d a) (ihs:2d p))))

;; clave siguiente: D-102 -> D-103, A3 -> A4
(defun ihs:pad (s n) (while (< (strlen s) n) (setq s (strcat "0" s))) s)
(defun ihs:clave-sig (s / i)
  (setq i (strlen s))
  (while (and (> i 0) (wcmatch (substr s i 1) "#")) (setq i (1- i)))
  (if (< i (strlen s))
    (strcat (substr s 1 i) (ihs:pad (itoa (1+ (atoi (substr s (1+ i))))) (- (strlen s) i)))
    s))

;; ID sin clave de departamento: "LAV-01 D-102" -> "LAV-01"
(defun ihs:id-base (id / p) (if (setq p (vl-string-search " " id)) (substr id 1 p) id))
;; abreviatura a partir del ID: "LAV-01" -> "LAV"
(defun ihs:id-abr (id / p) (if (setq p (vl-string-search "-" id)) (substr id 1 p) id))

;; ¿hay alguna salida con ese ID (sin contar las de la lista excl)?
(defun ihs:id-existe (id excl / ss i e r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (not r) (not (member e excl))
                 (= (strcase (cond ((cdr (assoc "ID" (ihs:getatts e)))) (""))) (strcase id)))
          (setq r T)))))
  r)

;; ID nuevo para un mueble copiado
(defun ihs:id-nuevo (id abr clave excl / n)
  (if (or (not abr) (= abr "")) (setq abr (ihs:id-abr id)))
  (cond
    ((and clave (/= clave ""))
     (setq n (strcat (ihs:id-base id) " " clave))
     (if (ihs:id-existe n excl) (strcat (ihs:id-base (ihs:id-siguiente abr)) " " clave) n))
    (T (ihs:id-siguiente abr))))

(defun ihs:pedir-clave (/ d s)
  (setq d (ihs:cfg "ULTCLAVE" ""))
  (if (/= d "") (setq d (ihs:clave-sig d)))
  (setq s (getstring (strcat "\nClave del departamento para los IDs de esta copia (ej. D-102)"
                             (if (/= d "") (strcat " <" d ">") "") ", escriba - para no usar clave: ")))
  (cond ((= s "-") (setq s "")) ((= s "") (setq s d)))
  (setq s (strcase s))
  (if (/= s "") (ihs:setcfg "ULTCLAVE" s))
  s)

;; selección: todo menos puntos de revisión, marcas del cálculo y marcos de planta
(defun ihs:sel-instalacion ()
  (princ "\nSeleccione la instalación (tuberías, salidas, símbolos, registros, etiquetas y textos): ")
  (ssget '((-4 . "<NOT") (8 . "IHS-NUDOS,IHS-REVISAR,I-MARCOS") (-4 . "NOT>"))))

;; punto de referencia de un objeto (para moverlo a su reflejo)
(defun ihs:pto-ref (o typ)
  (if (and (= typ "AcDbText") (/= (vla-get-alignment o) 0))
    (vlax-get o 'TextAlignmentPoint)
    (vlax-get o 'InsertionPoint)))

;; copia un objeto. modo "C": desplazado v; "M": reflejado en el eje a-b. Devuelve el objeto nuevo.
(defun ihs:copiar-obj (o modo v a b / typ n p q r r2)
  (setq typ (vla-get-objectname o))
  (cond
    ((= modo "C")
     (setq n (vla-copy o))
     (vla-move n (vlax-3d-point '(0.0 0.0 0.0)) (vlax-3d-point v))
     n)
    ((member typ '("AcDbBlockReference" "AcDbText" "AcDbMText"))
     ;; textos y bloques no se espejean: se llevan al punto reflejado y se giran, para que se lean derecho
     (setq n (vla-copy o) p (ihs:pto-ref n typ) q (ihs:refl p a b))
     (vla-move n (vlax-3d-point p) (vlax-3d-point q))
     (setq r (vla-get-rotation n) r2 (- (* 2.0 (angle (ihs:2d a) (ihs:2d b))) r))
     (if (or (/= typ "AcDbBlockReference") (= (vla-get-hasattributes n) :vlax-true))
       (setq r2 (ihs:legible r2)))
     (vla-rotate n (vlax-3d-point q) (- r2 r))
     n)
    (T (vla-mirror o (vlax-3d-point (ihs:3d a)) (vlax-3d-point (ihs:3d b))))))

;; IDs nuevos para las salidas copiadas (agrupadas por su ID original)
(defun ihs:copia-ids (map clave / grupos e a id nid n todos)
  (setq n 0)
  (foreach x map
    (setq e (cdr x))
    (if (and (entget e) (= (cdr (assoc 0 (entget e))) "INSERT") (= (ihs:blk-ihs e) "IHS_SAM")
             (setq a (ihs:getatts e)) (setq id (cdr (assoc "ID" a))) (/= id ""))
      (setq grupos (if (assoc id grupos)
                     (subst (cons id (cons e (cdr (assoc id grupos)))) (assoc id grupos) grupos)
                     (cons (list id e) grupos)))))
  (foreach g grupos (setq todos (append (cdr g) todos)))
  (foreach g (reverse grupos)
    (setq nid (ihs:id-nuevo (car g) (cdr (assoc "ABR" (ihs:getatts (cadr g)))) clave todos))
    (foreach e (cdr g)
      (ihs:setatts (vlax-ename->vla-object e) (list (cons "MUEBLE" nid) (cons "ID" nid))))
    (setq todos (vl-remove-if '(lambda (x) (member x (cdr g))) todos) n (1+ n)))
  n)

;; registros copiados: número nuevo en sus datos y en su etiqueta
(defun ihs:copia-regs (map / e x old new num t1 s n)
  (setq n 0)
  (foreach p map
    (setq e (cdr p))
    (if (and (entget e) (setq x (cdr (assoc "IHS_REG" (cdr (assoc -3 (entget e '("IHS_REG"))))))))
      (progn
        (setq old (cdr (car x)) num (1+ (ihs:cfg "REGNUM" 0)) new (strcat "R-" (itoa num)) n (1+ n))
        (ihs:setcfg "REGNUM" num)
        (entmod (append (entget e) (list (list -3 (cons "IHS_REG" (cons (cons 1000 new) (cdr x)))))))
        (foreach q map
          (setq t1 (cdr q))
          (if (and (entget t1) (= (cdr (assoc 0 (entget t1))) "MTEXT")
                   (setq s (cdr (assoc 1 (entget t1))))
                   (= (substr s 1 (+ 2 (strlen old))) (strcat old "\\P")))
            (entmod (subst (cons 1 (strcat new (substr s (1+ (strlen old))))) (assoc 1 (entget t1)) (entget t1))))))))
  n)

;; etiquetas copiadas: se ligan a la tubería copiada (en el reflejo se vuelven a colocar)
(defun ihs:copia-etqs (map modo / t1 x h e0 np pt)
  (foreach p map
    (setq t1 (cdr p))
    (if (and (entget t1) (setq x (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ"))))))))
      (progn
        (setq h (cdr (assoc 1005 x)) e0 (if h (handent h)) np (if e0 (cdr (assoc e0 map))))
        (cond
          ((not (and np (entget np))) (entdel t1))
          ((and (= modo "M") (ihs:etq-lon-p x)) (entdel t1))   ; la vuelve a poner la etiqueta principal
          ((= modo "M")
           (setq pt (cdr (assoc 11 (entget t1))))
           (if (or (not pt) (equal (ihs:2d pt) '(0.0 0.0) 1e-9)) (setq pt (cdr (assoc 10 (entget t1)))))
           (entdel t1)
           (ihs:etiquetar np pt))
          (T (entmod (append (entget t1) (list (list -3 (append (list "IHS_ETQ" (cons 1005 (cdr (assoc 5 (entget np)))))
                                                  (if (ihs:etq-lon-p x) (list (cons 1000 "L")))))))))))))
  T)

;; texto de clave ligado (nicho): la tubería copiada se liga al texto copiado, o se desliga
(defun ihs:copia-cltxt (map / x h e0 nt)
  (foreach p map
    (if (and (entget (cdr p))
             (setq x (cdr (assoc "IHS_CLTXT" (cdr (assoc -3 (entget (cdr p) '("IHS_CLTXT"))))))))
      (progn
        (setq h (cdr (assoc 1005 x)) e0 (if h (handent h)) nt (if e0 (cdr (assoc e0 map))))
        (entmod (append (entget (cdr p))
                        (list (list -3 (if (and nt (entget nt))
                                         (list "IHS_CLTXT" (cons 1005 (cdr (assoc 5 (entget nt)))))
                                         (list "IHS_CLTXT"))))))))))

;; copia la selección ss. Devuelve el número de objetos copiados.
(defun ihs:copiar-inst (ss modo v a b / clave i e n map nm nr nt d)
  (setq clave (ihs:pedir-clave) i 0 nt 0)
  (ihs:paso "copiar objetos")
  (repeat (sslength ss)
    (setq e (ssname ss i) i (1+ i))
    (setq n (vl-catch-all-apply 'ihs:copiar-obj (list (vlax-ename->vla-object e) modo v a b)))
    (if (and n (not (vl-catch-all-error-p n)))
      (setq map (cons (cons e (vlax-vla-object->ename n)) map))))
  (ihs:paso "IDs de muebles")
  (setq nm (ihs:copia-ids map clave))
  (ihs:paso "registros")
  (setq nr (ihs:copia-regs map))
  (ihs:paso "etiquetas")
  (ihs:copia-etqs map modo)
  (ihs:copia-cltxt map)
  ;; tuberías de distribución y ramaleo: la clave del departamento nuevo
  (if (/= clave "")
    (foreach x map
      (if (and (entget (cdr x)) (setq d (ihs:getdata (cdr x))) (/= (nth 6 d) ""))
        (ihs:settramo (cdr x) (nth 5 d) clave))))
  (ihs:paso "tees")
  (foreach x map
    (if (and (entget (cdr x)) (member (cdr (assoc 0 (entget (cdr x)))) '("LINE" "LWPOLYLINE"))
             (ihs:getdata (cdr x)))
      (setq nt (+ nt (ihs:nudos (cdr x))))))
  (ihs:actualizar-etq T)
  (ihs:marcar-nudos)
  (ihs:paso nil)
  (princ (strcat "\n" (itoa (length map)) " objeto(s) copiado(s): " (itoa nm) " mueble(s) con ID nuevo"
                 (if (/= clave "") (strcat " (clave " clave ")") "")
                 ", " (itoa nr) " registro(s) renumerado(s), " (itoa nt) " tee(s) con la red existente."))
  (length map))

(defun c:IHSCOPIAR (/ ss base dest)
  (ihs:start '())
  (if (and (setq ss (ihs:sel-instalacion))
           (setq base (getpoint "\nPunto base (por ejemplo una esquina o un eje del departamento): ")))
    (while (setq dest (getpoint base "\nPunto de destino de la copia <terminar>: "))
      (ihs:copiar-inst ss "C" (mapcar '- (ihs:3d (ihs:w dest)) (ihs:3d (ihs:w base))) nil nil)))
  (ihs:end))

(defun c:IHSESPEJO (/ ss a b)
  (ihs:start '("MIRRTEXT"))
  (setvar "MIRRTEXT" 0)
  (if (and (setq ss (ihs:sel-instalacion))
           (setq a (getpoint "\nPrimer punto del eje de simetría: "))
           (setq b (getpoint a "\nSegundo punto del eje de simetría: ")))
    (ihs:copiar-inst ss "M" nil (ihs:w a) (ihs:w b)))
  (ihs:end))

;;; IHSCLAVE - pone la clave de departamento a los muebles seleccionados (y a sus otras salidas)
(defun c:IHSCLAVE (/ ss i e id ids clave n ss2 j nid)
  (ihs:start '())
  (princ "\nSeleccione las salidas a mueble del departamento: ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (= (ihs:blk-ihs e) "IHS_SAM") (setq id (cdr (assoc "ID" (ihs:getatts e)))) (/= id "")
                 (not (member id ids)))
          (setq ids (cons id ids))))
      (if (not ids)
        (progn
          (princ "\nNo seleccionó salidas a mueble IHS (las que pone IHSMUEBLE, con ID como LAV-01 o CAL-01).")
          (princ "\nUn símbolo insertado con IHSSIMB no lleva ID ni clave: para el calentador use IHSMUEBLE, opción Calentador.")
          (exit)))
      (setq clave (strcase (getstring (strcat "\nClave del departamento (ej. D-101) <" (ihs:cfg "ULTCLAVE" "D-101") ">: "))))
      (if (= clave "") (setq clave (ihs:cfg "ULTCLAVE" "D-101")))
      (ihs:setcfg "ULTCLAVE" clave)
      (setq n 0 ss2 (ssget "_X" '((0 . "INSERT") (66 . 1))))
      (foreach id ids
        (setq nid (strcat (ihs:id-base id) " " clave) j 0)
        (repeat (sslength ss2)
          (setq e (ssname ss2 j) j (1+ j))
          (if (= (cdr (assoc "ID" (ihs:getatts e))) id)
            (ihs:setatts (vlax-ename->vla-object e) (list (cons "MUEBLE" nid) (cons "ID" nid)))))
        (setq n (1+ n)))
      (princ (strcat "\n" (itoa n) " mueble(s) con la clave " clave "."))))
  (ihs:end))

;;; ---- 28_real.lsp ----
;;; ===========================================================================
;;;  DIBUJO FINAL: TUBERÍA A GROSOR REAL CON CONEXIONES (IHSREAL)
;;;  Copia cada tubería IHS como polilínea con ancho = diámetro exterior, en la capa
;;;  <capa del sistema>-REAL, y en cada nudo dibuja las bocas de la conexión (codo, tee, yee,
;;;  reducción) en línea delgada; el tubo sólido se corta en cada conexión. En drenaje (sanitario, jabonosas, pluvial) los ramales que llegan a 90° al
;;;  tronco entran con codo de 45° + yee. Todo lleva XDATA IHS_REAL (1005 tubería de origen)
;;;  y se vuelve a generar cada vez (se borra lo anterior).
;;; ===========================================================================

;; diámetros exteriores aproximados (mm) por diámetro nominal IHS (mm)
(setq *ihs-od-ips*
  '(("9" 17.1) ("13" 21.3) ("19" 26.7) ("25" 33.4) ("32" 42.2) ("38" 48.3) ("50" 60.3) ("64" 73.0)
    ("75" 88.9) ("89" 101.6) ("100" 114.3) ("150" 168.3) ("200" 219.1) ("250" 273.0) ("300" 323.9)))
(setq *ihs-od-cts*            ; cobre, CPVC y PEX (tamaño cobre: nominal + 1/8")
  '(("9" 12.7) ("13" 15.9) ("19" 22.2) ("25" 28.6) ("32" 34.9) ("38" 41.3) ("50" 54.0) ("64" 66.7)
    ("75" 79.4) ("100" 104.8)))
(setq *ihs-od-san*            ; PVC / PP sanitario serie métrica
  '(("38" 40.0) ("50" 50.0) ("64" 63.0) ("75" 75.0) ("100" 110.0) ("150" 160.0) ("200" 200.0)
    ("250" 250.0) ("300" 315.0)))

(defun ihs:od-mm (mat d / m r)
  (setq m (strcase (if mat mat "")))
  (setq r
    (cond
      ((wcmatch m "PP-R*") (if (assoc d *ihs-ppr*) (atof (cadr (assoc d *ihs-ppr*)))))
      ;; multicapa Coflex PRO Gas (catálogo Edificación 2026): 3/8" 16, 1/2" 20, 3/4" 25, 1" 32 mm
      ((wcmatch m "PE-AL-PE*") (cadr (assoc d '(("9" 16.0) ("13" 20.0) ("19" 25.0) ("25" 32.0)))))
      ((wcmatch m "CPVC*,COBRE*,PEX*") (cadr (assoc d *ihs-od-cts*)))
      ((wcmatch m "PVC SANITARIO*,POLIPROPILENO*,PEAD CORRUGADO*") (cadr (assoc d *ihs-od-san*)))
      ((wcmatch m "CONCRETO*") (* 1.25 (atof d)))))
  (cond (r) ((cadr (assoc d *ihs-od-ips*))) ((> (atof d) 0) (* 1.1 (atof d))) (T 20.0)))

;; ancho en unidades de dibujo
(defun ihs:real-ancho (d) (/ (* (ihs:od-mm (nth 1 d) (nth 2 d)) (ihs:u)) 1000.0))

(defun ihs:real-capa (sis / s)
  (setq s (ihs:sis sis))
  (ihs:capa (strcat (nth 2 s) "-REAL") (nth 3 s) "Continuous" 0 (strcat "Tuberia a grosor real " (nth 1 s))))

;; vector unitario de a hacia b
(defun ihs:uv (a b / d)
  (setq d (distance (ihs:2d a) (ihs:2d b)))
  (if (> d 1e-12) (list (/ (- (car b) (car a)) d) (/ (- (cadr b) (cadr a)) d)) '(1.0 0.0)))
(defun ihs:dot (u v) (+ (* (car u) (car v)) (* (cadr u) (cadr v))))
(defun ihs:pmas (p u k) (list (+ (car p) (* k (car u))) (+ (cadr p) (* k (cadr u)))))

;; vértices y curvaturas de una tubería: (pts bulges) en 2D WCS, o nil
(defun ihs:real-geom (e / ed typ pts bs a0 a1 c r inc)
  (setq ed (entget e) typ (cdr (assoc 0 ed)))
  (cond
    ((= typ "LINE")
     (list (list (ihs:2d (cdr (assoc 10 ed))) (ihs:2d (cdr (assoc 11 ed)))) '(0.0 0.0)))
    ((and (= typ "LWPOLYLINE")
          (equal (cond ((cdr (assoc 210 ed))) ('(0.0 0.0 1.0))) '(0.0 0.0 1.0) 1e-6))
     (foreach x ed
       (cond ((= (car x) 10) (setq pts (cons (ihs:2d (cdr x)) pts) bs (cons 0.0 bs)))
             ((and (= (car x) 42) bs) (setq bs (cons (cdr x) (cdr bs))))))
     (if (= 1 (logand 1 (cdr (assoc 70 ed))))
       (setq pts (cons (last pts) pts) bs (cons 0.0 bs)))   ; cerrada: se repite el primero
     (list (reverse pts) (reverse bs)))
    ((= typ "ARC")
     (setq c (cdr (assoc 10 ed)) r (cdr (assoc 40 ed)) a0 (cdr (assoc 50 ed)) a1 (cdr (assoc 51 ed)))
     (setq inc (- a1 a0))
     (if (< inc 0) (setq inc (+ inc (* 2 pi))))
     (list (list (ihs:2d (polar c a0 r)) (ihs:2d (polar c a1 r)))
           (list (/ (sin (/ inc 4.0)) (cos (/ inc 4.0))) 0.0)))))

;; marca la entidad creada como parte del dibujo real de la tubería h
(defun ihs:real-marca (e h)
  (if (not (tblsearch "APPID" "IHS_REAL")) (regapp "IHS_REAL"))
  (entmod (append (entget e) (list (list -3 (list "IHS_REAL" (cons 1005 h))))))
  e)

;; polilínea con ancho constante
(defun ihs:real-pl (pts bs w lay h)
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
            (cons 90 (length pts)) '(70 . 128) (cons 43 w))
      (apply 'append (mapcar '(lambda (p b) (list (cons 10 p) (cons 42 b))) pts bs))))
  (ihs:real-marca (entlast) h))

;; capa de las conexiones: línea delgada del color del sistema (el tubo sólido se corta en cada conexión)
(setq *ihs-real-cnx-ok* nil)
(defun ihs:real-capa-cnx (lay / nm o)
  (setq nm (strcat lay "-CNX"))
  (if (not (member nm *ihs-real-cnx-ok*))
    (progn
      (ihs:capa nm (cond ((ihs:aci-capa lay)) (7)) "Continuous" 13 "Conexiones de la tuberia a grosor real")
      ;; dibujos de la v2.0.1: la capa ya existía en color 7 y 0.18
      (setq o (vla-item (vla-get-layers (ihs:doc)) nm))
      (vl-catch-all-apply 'vla-put-color (list o (cond ((ihs:aci-capa lay)) (7))))
      (vl-catch-all-apply 'vla-put-lineweight (list o 13))
      (if (ihs:cfg "RGB" T) (vl-catch-all-apply 'ihs:capa-rgb (list nm)))
      (setq *ihs-real-cnx-ok* (cons nm *ihs-real-cnx-ok*))))
  nm)
;; polilínea delgada (abierta o cerrada)
(defun ihs:real-linea (pts cerr lay h)
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbPolyline")
            (cons 90 (length pts)) (cons 70 (if cerr 1 0)) '(43 . 0.0))
      (mapcar '(lambda (p) (cons 10 p)) pts)))
  (ihs:real-marca (entlast) h))
;; boca de conexión: rectángulo en línea, más ancho que el tubo, centrado a la distancia s del nudo, en la dirección u
(defun ihs:real-boca (p u s w lay h / c n a b)
  (setq c (ihs:pmas p u s) n (list (- (cadr u)) (car u))
        a (ihs:pmas c u (* -0.25 w)) b (ihs:pmas c u (* 0.25 w)))
  (ihs:real-linea (list (ihs:pmas a n (* 0.7 w)) (ihs:pmas b n (* 0.7 w))
                        (ihs:pmas b n (* -0.7 w)) (ihs:pmas a n (* -0.7 w)))
                  T lay h))

;; cuerpo de la conexión en línea delgada: los costados de cada salida, desde la boca hasta donde
;; se juntan con la salida vecina. brs = lista de (u w s); s = distancia del nudo al centro de la boca.
(defun ihs:real-cuerpo (p brs lay h / l a b na nb ha hb pa pb c ta tb m)
  (setq l (vl-sort brs '(lambda (x y) (< (angle '(0.0 0.0) (car x)) (angle '(0.0 0.0) (car y))))))
  (if (> (length l) 1)
    (foreach a l
      (setq b (cond ((cadr (member a l))) ((car l))))      ; siguiente en sentido antihorario
      (setq na (list (- (cadr (car a))) (car (car a))) nb (list (- (cadr (car b))) (car (car b)))
            ha (- (caddr a) (* 0.25 (cadr a))) hb (- (caddr b) (* 0.25 (cadr b)))
            pa (ihs:pmas (ihs:pmas p (car a) ha) na (* 0.5 (cadr a)))
            pb (ihs:pmas (ihs:pmas p (car b) hb) nb (* -0.5 (cadr b)))
            m (max (cadr a) (cadr b))
            c (inters pa (ihs:pmas pa (car a) -1.0) pb (ihs:pmas pb (car b) -1.0) nil))
      (if c (setq ta (ihs:dot (mapcar '- c p) (car a)) tb (ihs:dot (mapcar '- c p) (car b))))
      (if (and c (< ta ha) (< tb hb) (> ta (* -1.5 m)) (> tb (* -1.5 m)))
        (ihs:real-esquina pa (ihs:2d c) pb lay h)
        (ihs:real-linea (list pa pb) nil lay h)))))

;; costado de conexión que da vuelta en la esquina c: se redondea con un arco tangente a los dos
;; lados (como un codo real); si un lado es más largo, primero sigue recto.
(defun ihs:real-esquina (pa c pb lay h / da db r a b d1 d2 th pts bs)
  (setq da (distance pa c) db (distance c pb) r (min da db))
  (if (< r 1e-9)
    (ihs:real-linea (list pa pb) nil lay h)
    (progn
      (setq a (ihs:pmas c (ihs:uv c pa) r) b (ihs:pmas c (ihs:uv c pb) r)
            d1 (ihs:uv pa c) d2 (ihs:uv c pb)
            th (atan (- (* (car d1) (cadr d2)) (* (cadr d1) (car d2))) (ihs:dot d1 d2)))
      (if (> (distance pa a) 1e-9) (setq pts (list pa) bs (list 0.0)))
      (setq pts (append pts (list a b)) bs (append bs (list (/ (sin (/ th 4.0)) (cos (/ th 4.0))) 0.0)))
      (if (> (distance b pb) 1e-9) (setq pts (append pts (list pb)) bs (append bs (list 0.0))))
      (entmake
        (append
          (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbPolyline")
                (cons 90 (length pts)) '(70 . 0) '(43 . 0.0))
          (apply 'append (mapcar '(lambda (p k) (list (cons 10 p) (cons 42 k))) pts bs))))
      (ihs:real-marca (entlast) h))))

;; reducción en línea: cono del diámetro mayor al menor saliendo del nudo p hacia u, y boca del menor.
;; Devuelve el recorte del tubo menor.
(defun ihs:real-reduccion (p u wg wc lay h / L n q)
  (setq L (* 1.2 wg) n (list (- (cadr u)) (car u)) q (ihs:pmas p u L))
  (ihs:real-linea (list (ihs:pmas p n (* 0.5 wg)) (ihs:pmas q n (* 0.5 wc))
                        (ihs:pmas q n (* -0.5 wc)) (ihs:pmas p n (* -0.5 wg)))
                  T lay h)
  (ihs:real-boca p u (+ L (* 0.25 wc)) wc lay h)
  (+ L (* 0.5 wc)))

;; recortes del tubo sólido: lista de (indice-tubo tramo tipo valor); tipo "S" inicio, "E" final,
;; "G" hueco (valor = (d0 d1) medido desde el inicio del tramo)
(defun ihs:real-recorte (cuts k seg tipo / v)
  (setq v 0.0)
  (foreach c cuts
    (if (and (= (car c) k) (= (cadr c) seg) (= (caddr c) tipo)) (setq v (max v (cadddr c)))))
  v)

;; cierra la polilínea sólida en curso (cur/cbs son variables de ihs:real-solido, en orden inverso)
(defun ihs:real-flush (r)
  (if (and cur (> (length cur) 1))
    (ihs:real-pl (reverse cur) (reverse cbs) (nth 4 r) (nth 5 r) (nth 1 r)))
  (setq cur nil cbs nil))

;; dibuja el tubo sólido del registro r (índice k) quitando los tramos que ocupan las conexiones
(defun ihs:real-solido (r k cuts / pts bs n i p q bb u L s0 s1 gs ivs x0 x1 a b cur cbs)
  (setq pts (nth 6 r) bs (nth 7 r) n (1- (length pts)) i 0)
  (while (< i n)
    (setq p (nth i pts) q (nth (1+ i) pts) bb (nth i bs))
    (if (equal bb 0.0 1e-9)
      (progn
        (setq u (ihs:uv p q) L (distance p q)
              s0 (ihs:real-recorte cuts k i "S") s1 (ihs:real-recorte cuts k i "E")
              ivs (list (list s0 (- L s1))))
        ;; huecos (yee en medio del tramo)
        (foreach c cuts
          (if (and (= (car c) k) (= (cadr c) i) (= (caddr c) "G"))
            (setq ivs (apply 'append
                        (mapcar '(lambda (iv) (list (list (car iv) (min (cadr iv) (car (cadddr c))))
                                                    (list (max (car iv) (cadr (cadddr c))) (cadr iv))))
                                ivs)))))
        (foreach iv ivs
          (setq x0 (car iv) x1 (cadr iv))
          (if (> (- x1 x0) 1e-6)
            (progn
              (setq a (ihs:pmas p u x0) b (ihs:pmas p u x1))
              (if (not (and cur (< (distance (car cur) a) 1e-8))) (progn (ihs:real-flush r) (setq cur (list a) cbs (list 0.0))))
              (setq cbs (cons 0.0 (cons 0.0 (cdr cbs))) cur (cons b cur))
              (if (< x1 (- L 1e-8)) (ihs:real-flush r))))))
      (progn                                              ; arco: completo
        (if (not (and cur (< (distance (car cur) p) 1e-8))) (progn (ihs:real-flush r) (setq cur (list p) cbs (list 0.0))))
        (setq cbs (cons 0.0 (cons bb (cdr cbs))) cur (cons q cur))))
    (setq i (1+ i)))
  (ihs:real-flush r))

;; borra el dibujo real anterior (todo, o el de las tuberías de la lista de handles hs)
(defun ihs:real-borrar (hs / ss i e x n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((-3 ("IHS_REAL")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (setq x (cdr (assoc "IHS_REAL" (cdr (assoc -3 (entget e '("IHS_REAL")))))))
        (if (or (not hs) (member (cdr (assoc 1005 x)) hs)) (progn (entdel e) (setq n (1+ n)))))))
  n)

;; registros sanitarios IHS (bloques IHS_REG40X60_C...): lista de (centro rotación escala medio-ancho medio-largo)
(defun ihs:real-registros (/ ss i ed m l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (2 . "IHS_REG#*") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq ed (entget (ssname ss (setq i (1- i)))) m (ihs:reg-med (cdr (assoc 2 ed))))
      (if (and (> (car m) 0) (> (cadr m) 0))
        (setq l (cons (list (ihs:2d (cdr (assoc 10 ed))) (cdr (assoc 50 ed)) (abs (cdr (assoc 41 ed)))
                            (/ (car m) 200.0) (/ (cadr m) 200.0))
                      l)))))
  l)
;; punto p en coordenadas del registro rg (unidades de dibujo)
(defun ihs:real-reg-loc (p rg / dx dy a)
  (setq dx (- (car p) (car (car rg))) dy (- (cadr p) (cadr (car rg))) a (cadr rg))
  (list (+ (* dx (cos a)) (* dy (sin a))) (- (* dy (cos a)) (* dx (sin a)))))
;; registro que contiene al punto p (dentro del muro exterior), o nil
(defun ihs:real-en-reg (p regs)
  (vl-some '(lambda (rg / q k)
              (setq q (ihs:real-reg-loc p rg) k (caddr rg))
              (if (and (<= (abs (car q)) (* k (+ (nth 3 rg) 0.12))) (<= (abs (cadr q)) (* k (+ (nth 4 rg) 0.12)))) rg))
           regs))
;; distancia del nudo p, en la dirección u, hasta la cara interior del muro del registro
(defun ihs:real-reg-t (p u rg / q a ul k t1 hs)
  (setq q (ihs:real-reg-loc p rg) a (cadr rg) k (caddr rg)
        ul (list (+ (* (car u) (cos a)) (* (cadr u) (sin a))) (- (* (cadr u) (cos a)) (* (car u) (sin a))))
        hs (list (* k (nth 3 rg)) (* k (nth 4 rg))) t1 1e99)
  (mapcar '(lambda (uc qc h)
             (if (> (abs uc) 1e-9) (setq t1 (min t1 (/ (- (if (> uc 0) h (- h)) qc) uc)))))
          ul q hs)
  (if (or (> t1 1e98) (< t1 0.0)) 0.0 t1))

;; puntos de las salidas a mueble, coladeras, bajadas/subidas y T.V. (ahí el tubo sube o baja con un codo)
(defun ihs:real-salidas (/ ss i e l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (member (ihs:blk-ihs e) '("IHS_SAM" "IHS_COL" "IHS_COLPL" "IHS_BAN" "IHS_BAJ" "IHS_BAP" "IHS_SUBE" "IHS_BAJA" "IHS_TV"))
        (setq l (cons (ihs:2d (cdr (assoc 10 (entget e)))) l)))))
  l)
;; registros de limpieza (clean out) en el extremo de un tubo: lista de (punto medio-lado); el tubo se corta
;; antes del símbolo para que se vea completo
(defun ihs:real-cleanouts (/ ss i e ed l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) ed (entget e))
      (if (= (ihs:blk-ihs e) "IHS_CLEANOUT")
        (setq l (cons (list (ihs:2d (cdr (assoc 10 ed))) (* 1.3 (abs (cond ((cdr (assoc 41 ed))) (1.0))))) l)))))
  l)
;; codo vertical en planta, en el extremo p del tubo (u = hacia el tubo): boca sobre el tubo,
;; costados del codo y la pierna vertical como círculo con su boca
(defun ihs:real-codo-vert (p u w lay h / n r)
  (setq n (list (- (cadr u)) (car u)) r (* w (sqrt 0.24)))
  (ihs:real-boca p u (* 1.1 w) w lay h)
  (ihs:real-linea (list (ihs:pmas (ihs:pmas p u (* 0.85 w)) n (* 0.5 w)) (ihs:pmas (ihs:pmas p u r) n (* 0.5 w))) nil lay h)
  (ihs:real-linea (list (ihs:pmas (ihs:pmas p u (* 0.85 w)) n (* -0.5 w)) (ihs:pmas (ihs:pmas p u r) n (* -0.5 w))) nil lay h)
  (foreach k '(0.5 0.7)
    (entmake (list '(0 . "CIRCLE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbCircle")
                   (cons 10 p) (cons 40 (* k w))))
    (ihs:real-marca (entlast) h)))

;; flecha de dirección de flujo a un lado del tubo de drenaje (el tubo a grosor real tapa la del cálculo):
;; en el tramo recto más largo, paralela, del lado izquierdo según el flujo (del inicio al final del tubo)
(defun ihs:real-flecha (r / pts bs i k L best a b u n fe la c p0 p1 pb)
  (setq pts (nth 6 r) bs (nth 7 r) i 0 best 0.0 fe (ihs:fe) la (* 10.0 fe))
  (while (< i (1- (length pts)))
    (if (and (equal (nth i bs) 0.0 1e-9) (> (setq L (distance (nth i pts) (nth (1+ i) pts))) best))
      (setq best L k i))
    (setq i (1+ i)))
  (if (and k (> best (* 3.0 la)))
    (progn
      (setq a (nth k pts) b (nth (1+ k) pts) u (ihs:uv a b) n (list (- (cadr u)) (car u))
            c (ihs:pmas (ihs:pmas (ihs:mid a b) n (+ (* 0.5 (nth 4 r)) (* 0.8 fe) (ihs:txh) (* 2.0 fe))) u (* -0.5 la))
            p0 c p1 (ihs:pmas c u la) pb (ihs:pmas c u (- la (* 2.5 fe))))
      (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx (nth 5 r))) '(100 . "AcDbPolyline")
                     '(90 . 3) '(70 . 0)
                     (cons 10 (ihs:2d p0)) '(40 . 0.0) '(41 . 0.0)
                     (cons 10 (ihs:2d pb)) (cons 40 (* 1.0 fe)) '(41 . 0.0)
                     (cons 10 (ihs:2d p1))))
      (ihs:real-marca (entlast) (nth 1 r))
      ;; es anotación: con anotativos activos toma el tamaño de cada escala (bloque anotativo)
      (ihs:anot-agrupar (list (entlast)) (ihs:mid p0 p1) (ihs:real-capa-cnx (nth 5 r))))))

;; válvulas IHS sobre las tuberías: lista de (punto dirección-del-bloque nombre)
(setq *ihs-real-valv* '("IHS_VESF" "IHS_VCOMP" "IHS_VGLOB" "IHS_VRP" "IHS_VCHK" "IHS_VGAS" "IHS_VTERM"
                        "IHS_REGUL1" "IHS_REGUL2" "IHS_REGUL12"))
;; reguladores de gas en planta: radio real del domo (m) por tipo (proporciones de reguladores comerciales)
(setq *ihs-real-regul* '(("IHS_REGUL1" 0.045) ("IHS_REGUL2" 0.055) ("IHS_REGUL12" 0.065)))
;; mitad del largo que ocupa la pieza sobre el tubo (hueco en el sólido), en unidades del dibujo
(defun ihs:real-valv-medio (nm w / r)
  (if (setq r (cadr (assoc nm *ihs-real-regul*)))
    (+ (max (* 1.6 w) (+ (* r (ihs:u)) (* 0.3 w))) (* 0.7 w))
    (* 1.1 w)))
;; regulador en planta: cuerpo sobre el tubo, tuerca de compresión en cada lado, domo redondo (diafragma)
;; con su anillo y el venteo. En vertical solo se ve el domo.
(defun ihs:real-regulador (c u w nm lay h vert / r b n k)
  (setq r (* (cadr (assoc nm *ihs-real-regul*)) (ihs:u)) b (max (* 1.6 w) (+ r (* 0.3 w))) n (list (- (cadr u)) (car u)))
  (if (not vert)
    (progn
      (ihs:real-linea (list (ihs:pmas (ihs:pmas c u (- b)) n (* 0.75 w)) (ihs:pmas (ihs:pmas c u b) n (* 0.75 w))
                            (ihs:pmas (ihs:pmas c u b) n (* -0.75 w)) (ihs:pmas (ihs:pmas c u (- b)) n (* -0.75 w))) T lay h)
      (foreach k '(-1.0 1.0)
        (ihs:cnx-tuerca c (mapcar '(lambda (x) (* k x)) u) b (+ b (* 0.7 w)) w lay h))))
  (ihs:real-circ c r lay h)
  (ihs:real-circ c (* 0.82 r) lay h)
  (ihs:real-circ c (* 0.25 r) lay h)
  ;; venteo del domo
  (ihs:real-linea (list (ihs:pmas (ihs:pmas c n r) u (* -0.15 r)) (ihs:pmas (ihs:pmas c n (* 1.3 r)) u (* -0.15 r))
                        (ihs:pmas (ihs:pmas c n (* 1.3 r)) u (* 0.15 r)) (ihs:pmas (ihs:pmas c n r) u (* 0.15 r))) nil lay h))
(defun ihs:real-valvulas (/ ss i e ed nm l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) ed (entget e))
      (if (member (setq nm (ihs:blk-ihs e)) *ihs-real-valv*)
        (setq l (cons (list (ihs:2d (cdr (assoc 10 ed))) (polar '(0.0 0.0) (cdr (assoc 50 ed)) 1.0) nm e (ihs:vvert-p e)) l)))))
  l)
;; el símbolo de la válvula ya dibujada se pasa a una capa propia «<capa>-VALV», apagada, para que no se
;; encime con el dibujo real sin apagar las etiquetas; el cálculo lo sigue leyendo. Se guarda la capa original.
(defun ihs:real-ocultar-simb (e / ed lay nv o)
  (setq ed (entget e '("IHS_REAL_LAY")) lay (cdr (assoc 8 ed)))
  (if (not (wcmatch (strcase lay) "*-VALV"))
    (progn
      (setq nv (strcat lay "-VALV") o (vla-item (vla-get-layers (ihs:doc)) lay))
      (if (not (tblsearch "LAYER" nv))
        (ihs:capa nv (vla-get-color o) "Continuous" 0 "Simbolos de valvula ocultos por IHSREAL (el calculo los usa)"))
      (if (not (tblsearch "APPID" "IHS_REAL_LAY")) (regapp "IHS_REAL_LAY"))
      (entmod (append (subst (cons 8 nv) (assoc 8 ed) (vl-remove (assoc -3 ed) ed))
                      (list (list -3 (list "IHS_REAL_LAY" (cons 1000 lay))))))
      (vl-catch-all-apply 'vla-put-layeron (list (vla-item (vla-get-layers (ihs:doc)) nv) :vlax-false)))))
;; etiquetas del tubo (IHS_ETQ) que quedan tapadas por el tubo a grosor real: se recorren hacia afuera lo que
;; mide medio tubo, conservando su separación. Se guarda el punto original para regresarlas con Borrar.
(defun ihs:real-etq-de (h / ss i e r)
  (if (setq ss (ssget "_X" (list '(0 . "TEXT") (list -3 (list "IHS_ETQ")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (= h (cdr (assoc 1005 (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget e '("IHS_ETQ")))))))))
        (setq r (cons e r)))))
  r)
(defun ihs:real-txt-pt (ed / p)
  (setq p (cdr (assoc 11 ed)))
  (if (or (not p) (equal (ihs:2d p) '(0.0 0.0) 1e-9)) (cdr (assoc 10 ed)) p))
(defun ihs:real-txt-mover (e v / ed)
  (setq ed (entget e))
  (foreach c '(10 11)
    (if (assoc c ed)
      (setq ed (subst (cons c (list (+ (car (cdr (assoc c ed))) (car v)) (+ (cadr (cdr (assoc c ed))) (cadr v))
                                    (cond ((caddr (cdr (assoc c ed)))) (0.0))))
                      (assoc c ed) ed))))
  (entmod ed))
(defun ihs:real-etq-afuera (r / e w sep ed pt p0 d u v)
  (setq e (nth 0 r) w (nth 4 r) sep (* 0.8 (ihs:fe)))
  (if (not (tblsearch "APPID" "IHS_REAL_ETQ")) (regapp "IHS_REAL_ETQ"))
  (foreach t1 (ihs:real-etq-de (cdr (assoc 5 (entget e))))
    (setq ed (entget t1 '("IHS_REAL_ETQ")) pt (ihs:2d (ihs:real-txt-pt ed))
          p0 (ihs:2d (vlax-curve-getclosestpointto e (ihs:3d pt))) d (distance p0 pt))
    (if (and (> d 1e-6) (< d (+ (* 0.5 w) sep (- (* 0.05 (ihs:fe))))) (not (assoc -3 ed)))
      (progn
        (setq u (list (/ (- (car pt) (car p0)) d) (/ (- (cadr pt) (cadr p0)) d))
              v (mapcar '(lambda (c) (* c (- (+ (* 0.5 w) sep) d))) u))
        (ihs:real-txt-mover t1 v)
        (entmod (append (entget t1) (list (list -3 (list "IHS_REAL_ETQ" (cons 1010 (append v '(0.0))))))))))))
;; regresa las etiquetas recorridas (hs: handles de tuberías, o nil para todas)
(defun ihs:real-etq-regresar (hs / ss i e x v n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "TEXT") (-3 ("IHS_REAL_ETQ")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i)))
            x (cdr (assoc "IHS_REAL_ETQ" (cdr (assoc -3 (entget e '("IHS_REAL_ETQ"))))))
            v (cdr (assoc 1010 x)))
      (if (and v (or (not hs) (member (cdr (assoc 1005 (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget e '("IHS_ETQ")))))))) hs)))
        (progn
          (ihs:real-txt-mover e (list (- (car v)) (- (cadr v))))
          (entmod (append (entget e) '((-3 ("IHS_REAL_ETQ")))))
          (setq n (1+ n))))))
  n)

;; IHSREAL › Borrar: los símbolos de válvula vuelven a su capa
(defun ihs:real-mostrar-simb (/ ss i e x n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IHS_REAL_LAY")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) x (cdr (assoc 1000 (cdr (assoc "IHS_REAL_LAY" (cdr (assoc -3 (entget e '("IHS_REAL_LAY")))))))))
      (if (and x (tblsearch "LAYER" x))
        (progn (entmod (subst (cons 8 x) (assoc 8 (entget e)) (entget e))) (setq n (1+ n))))))
  n)
;; polilínea en coordenadas locales de la válvula: lp = ((x y bulge) ...) en múltiplos de w
(defun ihs:real-pl-loc (c u w lp cerr lay h / n)
  (setq n (list (- (cadr u)) (car u)))
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbPolyline")
            (cons 90 (length lp)) (cons 70 (if cerr 1 0)) '(43 . 0.0))
      (apply 'append
        (mapcar '(lambda (q) (list (cons 10 (ihs:pmas (ihs:pmas c u (* w (car q))) n (* w (cadr q)))) (cons 42 (caddr q)))) lp))))
  (ihs:real-marca (entlast) h))
;; válvula en planta (como se ve la pieza): tuercas a los lados, cuerpo redondo, vástago y palanca.
;; Ocupa 1.1 w a cada lado del centro c, a lo largo de u. La check no lleva palanca.
;; vert: válvula en un tubo que sube o baja (en un nudo): se ve desde arriba, cuerpo y tuerca como círculos.
(defun ihs:real-circ (c r lay h)
  (entmake (list '(0 . "CIRCLE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbCircle")
                 (cons 10 c) (cons 40 r)))
  (ihs:real-marca (entlast) h))
(defun ihs:real-valvula (c u w nm lay h vert / k)
  (if (assoc nm *ihs-real-regul*)
    (ihs:real-regulador c u w nm lay h vert)
    (ihs:real-valvula-pieza c u w nm lay h vert)))
(defun ihs:real-valvula-pieza (c u w nm lay h vert / k)
  (if vert
    (progn (ihs:real-circ c (* 0.95 w) lay h) (ihs:real-circ c (* 0.65 w) lay h))
    (progn
      (foreach k '(-1.0 1.0)
        (ihs:real-pl-loc c u w (list (list (* k 0.6) -0.95 0.0) (list (* k 1.1) -0.95 0.0)
                                     (list (* k 1.1) 0.95 0.0) (list (* k 0.6) 0.95 0.0)) T lay h)
        ;; gas: tuercas de compresión con sus caras de hexágono
        (if (= nm "IHS_VGAS")
          (foreach y '(-0.47 0.47)
            (ihs:real-pl-loc c u w (list (list (* k 0.6) y 0.0) (list (* k 1.1) y 0.0)) nil lay h))))
      (ihs:real-pl-loc c u w '((-0.6 0.737 -0.355) (0.6 0.737 0.0)) nil lay h)
      (ihs:real-pl-loc c u w '((0.6 -0.737 -0.355) (-0.6 -0.737 0.0)) nil lay h)))
  (if (/= nm "IHS_VCHK")
    (progn
      (foreach k '(0.46 0.12)
        (entmake (list '(0 . "CIRCLE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbCircle")
                       (cons 10 c) (cons 40 (* k w))))
        (ihs:real-marca (entlast) h))
      ;; gas: la palanca va girada 30° hacia un lado para que se vea fuera del tubo (el tubo es delgado)
      (if (= nm "IHS_VGAS")
        (setq u (list (- (* (car u) (cos (/ pi 6))) (* (cadr u) (sin (/ pi 6))))
                      (+ (* (car u) (sin (/ pi 6))) (* (cadr u) (cos (/ pi 6)))))))
      ;; palanca encima del tubo sólido: máscara (wipeout) con su forma y el contorno encima
      (ihs:real-pl-loc c u w '((0.46 0.14 0.0) (3.6 0.14 0.0) (3.67 0.121 0.0) (3.721 0.07 0.0) (3.74 0.0 0.0)
                               (3.721 -0.07 0.0) (3.67 -0.121 0.0) (3.6 -0.14 0.0) (0.46 -0.14 0.0)) T lay h)
      (setq k (entlast))
      ;; (command no se puede llamar con vl-catch-all-apply)
      (command "_.WIPEOUT" "_P" k "_Y")
      (while (> (getvar "CMDACTIVE") 0) (command ""))
      (if (and (not (eq (entlast) k)) (= (cdr (assoc 0 (entget (entlast)))) "WIPEOUT"))
        (progn
          (entmod (subst (cons 8 (ihs:real-capa-cnx lay)) (assoc 8 (entget (entlast))) (entget (entlast))))
          (ihs:real-marca (entlast) h)))
      (if (entget k) (entdel k))
      (ihs:real-pl-loc c u w '((0.44 0.14 0.0) (3.6 0.14 -1.0) (3.6 -0.14 0.0) (0.44 -0.14 0.0)) nil lay h))
    ;; check: flecha del sentido en el cuerpo (en vertical no se ve)
    (if (not vert)
      (ihs:real-pl-loc c u w '((-0.45 0.0 0.0) (0.2 0.0 0.0) (0.2 0.3 0.0) (0.5 0.0 0.0) (0.2 -0.3 0.0) (0.2 0.0 0.0)) nil lay h))))

;; marca de válvula en vertical (en una subida o bajada): XDATA IHS_VVERT (1070 1)
(defun ihs:vvert-p (e / x)
  (setq x (cdr (assoc "IHS_VVERT" (cdr (assoc -3 (entget e '("IHS_VVERT")))))))
  (and x (= (cdr (assoc 1070 x)) 1)))
(defun ihs:vvert-put (e on)
  (if (not (tblsearch "APPID" "IHS_VVERT")) (regapp "IHS_VVERT"))
  (entmod (append (entget e) (list (list -3 (list "IHS_VVERT" (cons 1070 (if on 1 0))))))))
(defun ihs:pedir-vvert (/ k)
  (initget "Si No")
  (setq k (getkword (strcat "\n¿La válvula va en vertical (en una subida o bajada; póngala en el nudo)? [Si/No] <"
                            (ihs:cfg "VVERT" "No") ">: ")))
  (if (not k) (setq k (ihs:cfg "VVERT" "No")))
  (ihs:setcfg "VVERT" k)
  (= k "Si"))

;;; IHSVERTICAL - marca o desmarca válvulas ya puestas como verticales
(defun c:IHSVERTICAL (/ ss i e on n)
  (ihs:start '())
  (princ "\nSeleccione las válvulas: ")
  (if (setq ss (ssget '((0 . "INSERT"))))
    (progn
      (setq on (ihs:pedir-vvert) i 0 n 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (member (ihs:blk-ihs e) *ihs-real-valv*) (progn (ihs:vvert-put e on) (setq n (1+ n)))))
      (princ (strcat "\n" (itoa n) " válvula(s) marcada(s) " (if on "en vertical" "en horizontal")
                     ". Vuelva a correr IHSREAL para ver el cambio."))))
  (ihs:end))

;; ---------------------------------------------------------------------------
;; rec = (e h sis grav w lay pts bs [yee])  ; extremo = (punto i fin? dir-hacia-afuera w)
;; yee = (a b dir-ramal dir-tronco w-tronco i-tubo-tronco)
;; Sólo los tramos rectos entre conexiones van sólidos; las conexiones van en línea delgada.
(defun ihs:real-generar (ss / i e d g recs ends tol nodos nd rec k u w ws mx a b mn br dn s
                              xs pts bs L Ld ncod nyee nred cuts sg bra rr run wr wx th regs rg sals x nval v vdib clos co tp ds dn2 la lb eqg)
  (setq tol (ihs:tol-nudo) i 0 ncod 0 nyee 0 nred 0 nval 0 *ihs-real-cnx-ok* nil regs (ihs:real-registros) sals (ihs:real-salidas)
        clos (ihs:real-cleanouts) eqg (ihs:real-equipos-gas))
  (repeat (sslength ss)
    (setq e (ssname ss i) i (1+ i))
    (if (and (setq d (ihs:getdata e)) (setq g (ihs:real-geom e)) (> (length (car g)) 1))
      (setq recs (cons (list e (cdr (assoc 5 (entget e))) (car d)
                             (and (ihs:grav-p (car d)) (/= (car d) "VEN"))
                             (ihs:real-ancho d) (ihs:real-capa (car d)) (car g) (cadr g))
                       recs))))
  (setq recs (reverse recs))
  ;; extremos agrupados en nudos
  (setq k 0)
  (foreach r recs
    (setq pts (nth 6 r))
    (setq ends (cons (list (car pts) k nil (ihs:uv (car pts) (cadr pts)) (nth 4 r)) ends)
          ends (cons (list (last pts) k T (ihs:uv (last pts) (nth (- (length pts) 2) pts)) (nth 4 r)) ends)
          k (1+ k)))
  (foreach x ends
    (setq nd (vl-some '(lambda (n) (if (< (distance (car n) (car x)) tol) n)) nodos))
    (if nd
      (setq nodos (subst (append nd (list x)) nd nodos))
      (setq nodos (cons (list (car x) x) nodos))))
  ;; ramales de drenaje a 90°: se cambia su último tramo por codo de 45° + yee
  (foreach n nodos
    (setq xs (cdr n))
    (if (and (= (length xs) 3) (not (ihs:real-en-reg (car n) regs)))
      (progn
        (setq mn nil br nil dn nil)
        ;; tronco: dos extremos opuestos; aguas abajo el que ARRANCA en el nudo
        (foreach a xs
          (foreach b xs
            (if (and (not (eq a b)) (< (ihs:dot (nth 3 a) (nth 3 b)) -0.97) (not (nth 2 b)) (nth 2 a))
              (setq mn a dn b))))
        (if mn (setq br (car (vl-remove dn (vl-remove mn xs)))))
        (if (and br (nth 2 br) (< (abs (ihs:dot (nth 3 br) (nth 3 dn))) 0.35)
                 (nth 3 (setq rec (nth (cadr br) recs))) (nth 3 (nth (cadr dn) recs)))
          (progn
            (setq pts (nth 6 rec) bs (nth 7 rec)
                  w (max (nth 4 br) (nth 4 dn)) L (* 3.5 (max w (nth 4 br))))
            ;; último tramo recto del ramal y tubo de aguas abajo con largo suficiente
            (setq Ld (distance (car (nth 6 (nth (cadr dn) recs))) (cadr (nth 6 (nth (cadr dn) recs)))))
            (if (and (equal (nth (- (length bs) 2) bs) 0.0 1e-9)
                     (> (distance (last pts) (nth (- (length pts) 2) pts)) (* 1.4 L))
                     (> Ld (* 1.4 L)))
              (progn
                (setq a (ihs:pmas (car n) (nth 3 br) L)          ; codo de 45°
                      b (ihs:pmas (car n) (nth 3 dn) L))         ; yee sobre el tronco
                (setq pts (append (reverse (cdr (reverse pts))) (list a b))
                      bs (append (reverse (cdr (reverse bs))) (list 0.0 0.0)))
                (setq recs (subst (list (nth 0 rec) (nth 1 rec) (nth 2 rec) (nth 3 rec) (nth 4 rec) (nth 5 rec) pts bs
                                        (list a b (ihs:uv b a) (nth 3 dn) (nth 4 dn) (cadr dn)))
                                  rec recs))
                (setq nodos (subst (cons (car n) (list mn dn)) n nodos))))))))
    (setq xs nil))
  ;; nudos: conexión en línea delgada y recorte de cada tubo que llega
  (foreach n nodos
    (setq xs (cdr n))
    (cond
      ;; nudo dentro de un registro: sin conexiones, cada tubo llega tal cual hasta la cara interior del muro
      ((setq rg (ihs:real-en-reg (car n) regs))
       (foreach x xs (setq cuts (cons (ihs:real-cut-ext x recs (ihs:real-reg-t (car n) (nth 3 x) rg)) cuts))))
      ;; registro de limpieza (clean out) en la punta: el tubo llega hasta el borde del símbolo, sin conexión
      ((and (= (length xs) 1)
            (setq co (car (vl-remove-if-not '(lambda (q) (< (distance (car q) (car n)) (max (cadr q) tol))) clos))))
       (setq x (car xs) cuts (cons (ihs:real-cut-ext x recs (* 1.15 (cadr co))) cuts)))
      ;; gas multicapa que llega a un aparato, regulador, tanque o medidor: adaptador de compresión
      ((and (= (length xs) 1)
            (ihs:real-multi-p (nth (cadr (car xs)) recs))
            (vl-some '(lambda (q) (< (distance q (car n)) (max tol (* 0.1 (ihs:u))))) eqg))
       (setq x (car xs) rec (nth (cadr x) recs))
       (setq cuts (cons (ihs:real-cut-ext x recs (car (ihs:cnx-comp (car n) (list (list (nth 3 x) (nth 4 x))) (nth 5 rec) (nth 1 rec))))
                        cuts)))
      ;; salida a mueble o coladera: codo que sube/baja visto en planta
      ((and (= (length xs) 1)
            (vl-some '(lambda (q) (< (distance q (car n)) (max tol (* 0.1 (ihs:u))))) sals))
       (setq x (car xs) rec (nth (cadr x) recs))
       (if (ihs:grav-p (nth 2 rec))
         ;; drenaje: codo vertical de la biblioteca de conexiones sanitarias
         (setq cuts (cons (ihs:real-cut-ext x recs (car (ihs:cnx-dibujar "CODOV" (car n) (list (nth 3 x)) (nth 4 x) (nth 5 rec) (nth 1 rec)))) cuts))
         (progn
           (ihs:real-codo-vert (car n) (nth 3 x) (nth 4 x) (nth 5 rec) (nth 1 rec))
           (setq cuts (cons (ihs:real-cut-ext x recs (* 1.35 (nth 4 x))) cuts))))
       (setq ncod (1+ ncod)))
      ((> (length xs) 1)
        (setq mx (apply 'max (mapcar '(lambda (x) (nth 4 x)) xs)))
        (cond
          ;; gas multicapa: conexión de compresión (tee, codo en quiebre sin curva, reducción); dos tubos en
          ;; línea del mismo Ø no llevan nada (el tubo sigue)
          ((and (ihs:real-multi-p (nth (cadr (car xs)) recs))
                (not (and (= (length xs) 2) (< (ihs:dot (nth 3 (car xs)) (nth 3 (cadr xs))) -0.97)
                          (equal (nth 4 (car xs)) (nth 4 (cadr xs)) 1e-9))))
           (setq rec (nth (cadr (car xs)) recs)
                 ds (ihs:cnx-comp (car n) (mapcar '(lambda (x) (list (nth 3 x) (nth 4 x))) xs) (nth 5 rec) (nth 1 rec)))
           (mapcar '(lambda (x L) (setq cuts (cons (ihs:real-cut-ext x recs L) cuts))) xs ds)
           (cond ((> (length xs) 2) (setq nyee (1+ nyee)))
                 ((< (ihs:dot (nth 3 (car xs)) (nth 3 (cadr xs))) -0.97) (setq nred (1+ nred)))
                 (T (setq ncod (1+ ncod)))))
          ;; drenaje donde además sube o baja un tubo (salida, bajada, T.V.): tee vertical, codo vertical con
          ;; ventilación o codo de 90° con salida vertical, de la biblioteca de conexiones sanitarias
          ((and (= (length xs) 2)
                (setq rec (nth (cadr (if (>= (nth 4 (car xs)) (nth 4 (cadr xs))) (car xs) (cadr xs))) recs))
                (ihs:grav-p (nth 2 rec))
                (vl-some '(lambda (q) (< (distance q (car n)) (max tol (* 0.1 (ihs:u))))) sals)
                (setq tp (ihs:cnx-vert (car n) xs (nth 5 rec) (nth 1 rec))))
           (foreach y (reverse (cdr (reverse tp)))
             (setq cuts (cons (ihs:real-cut-ext (car y) recs (cadr y)) cuts)))
           (if (= (last tp) "CODO") (setq ncod (1+ ncod)) (setq nyee (1+ nyee))))
          ;; dos tubos en línea de distinto diámetro: reducción
          ((and (= (length xs) 2) (< (ihs:dot (nth 3 (car xs)) (nth 3 (cadr xs))) -0.97)
                (not (equal (nth 4 (car xs)) (nth 4 (cadr xs)) 1e-9)))
           (setq a (if (> (nth 4 (car xs)) (nth 4 (cadr xs))) (car xs) (cadr xs))
                 b (if (eq a (car xs)) (cadr xs) (car xs)))
           (if (ihs:grav-p (nth 2 (nth (cadr b) recs)))
             ;; drenaje: reducción de la biblioteca; el tubo mayor entra hasta su campana (en el nudo)
             (setq L (ihs:cnx-reduccion (car n) (nth 3 b) (nth 4 a) (nth 4 b) (nth 5 (nth (cadr b) recs)) (nth 1 (nth (cadr b) recs)))
                   cuts (cons (ihs:real-cut-ext b recs L) cuts))
             (progn
               (setq L (ihs:real-reduccion (car n) (nth 3 b) (nth 4 a) (nth 4 b) (nth 5 (nth (cadr b) recs)) (nth 1 (nth (cadr b) recs))))
               (ihs:real-boca (car n) (nth 3 a) (* 0.25 (nth 4 a)) (nth 4 a) (nth 5 (nth (cadr a) recs)) (nth 1 (nth (cadr a) recs)))
               (setq cuts (cons (ihs:real-cut-ext b recs L) (cons (ihs:real-cut-ext a recs (* 0.5 (nth 4 a))) cuts)))))
           (setq nred (1+ nred)))
          ;; dos tubos en línea del mismo diámetro: cople (no se dibuja, el tubo sigue sólido)
          ((and (= (length xs) 2) (< (ihs:dot (nth 3 (car xs)) (nth 3 (cadr xs))) -0.97)) nil)
          ;; drenaje con codo de 90° o 45°, tee sanitaria o yee: pieza de la biblioteca de conexiones sanitarias
          ((and (ihs:grav-p (nth 2 (nth (cadr (car xs)) recs)))
                (setq tp (ihs:cnx-nudo (car n) xs mx (nth 5 (nth (cadr (car xs)) recs)) (nth 1 (nth (cadr (car xs)) recs)))))
           (foreach y (reverse (cdr (reverse tp)))
             (setq x (car y) L (cadr y) rec (nth (cadr x) recs))
             ;; salida de diámetro menor que la pieza: reducción después de la boca
             (if (> mx (+ (nth 4 x) 1e-9))
               (setq L (+ L (ihs:cnx-reduccion (ihs:pmas (car n) (nth 3 x) L) (nth 3 x) mx (nth 4 x) (nth 5 rec) (nth 1 rec)))
                     nred (1+ nred)))
             (setq cuts (cons (ihs:real-cut-ext x recs L) cuts)))
           (if (= (last tp) "CODO") (setq ncod (1+ ncod)) (setq nyee (1+ nyee))))
          (T
           ;; codo, tee y yee: el codo y el tronco (dos extremos en línea) van del diámetro mayor; si un lado
           ;; del tronco es más chico se le pone reducción después de la boca (no hay yee de tronco reducido)
           (setq bra nil run nil wr nil)
           (if (= (length xs) 2)
             (setq run xs)                                   ; codo: del diámetro mayor + reducción aparte
             (foreach a xs
               (foreach b xs
                 (if (and (not (eq a b)) (< (ihs:dot (nth 3 a) (nth 3 b)) -0.97)) (setq run (list a b))))))
           (if run (setq wr (max (nth 4 (car run)) (nth 4 (cadr run)))))
           (foreach x xs
             (setq rec (nth (cadr x) recs) s (* 1.1 mx) wx (nth 4 x))
             (if (member x run)
               (setq wx wr)
               (progn
                 ;; ramal que entra en ángulo agudo (yee de 45°): su boca más lejos para no encimarse
                 (setq th pi)
                 (foreach y xs
                   (if (not (eq x y))
                     (setq th (min th (abs (atan (- (* (car (nth 3 x)) (cadr (nth 3 y))) (* (cadr (nth 3 x)) (car (nth 3 y))))
                                                 (ihs:dot (nth 3 x) (nth 3 y))))))))
                 (if (and (> (length xs) 2) (> th 0.1))
                   (setq s (max s (* mx (+ 0.35 (/ (* 0.7 (cos (/ th 2.0))) (sin (/ th 2.0))))))))))
             (ihs:real-boca (car n) (nth 3 x) s wx (nth 5 rec) (nth 1 rec))
             (setq L (+ s (* 0.25 wx)))
             (if (> wx (+ (nth 4 x) 1e-9))
               (setq L (+ L (apply (if (ihs:grav-p (nth 2 rec)) 'ihs:cnx-reduccion 'ihs:real-reduccion)
                             (list (ihs:pmas (car n) (nth 3 x) L) (nth 3 x) wx (nth 4 x) (nth 5 rec) (nth 1 rec))))
                     nred (1+ nred)))
             (setq bra (cons (list (nth 3 x) wx s) bra)
                   cuts (cons (ihs:real-cut-ext x recs L) cuts)))
           (setq rec (nth (cadr (car xs)) recs))
           (ihs:real-cuerpo (car n) bra (nth 5 rec) (nth 1 rec))
           (if (= (length xs) 2) (setq ncod (1+ ncod)))))))
    (setq xs nil))
  ;; vértices interiores con quiebre (codos) y yees de 45°
  (setq k 0)
  (foreach r recs
    (setq pts (nth 6 r) bs (nth 7 r) i 1 w (nth 4 r))
    (while (< i (1- (length pts)))
      (if (and (equal (nth (1- i) bs) 0.0 1e-9) (equal (nth i bs) 0.0 1e-9)
               (> (ihs:dot (ihs:uv (nth i pts) (nth (1- i) pts)) (ihs:uv (nth i pts) (nth (1+ i) pts))) -0.996))
        (progn
          (setq a (ihs:uv (nth i pts) (nth (1- i) pts)) b (ihs:uv (nth i pts) (nth (1+ i) pts)))
          (if (ihs:real-multi-p r)
            ;; gas multicapa: quiebre sin curva = codo de compresión
            (setq tp (ihs:cnx-comp (nth i pts) (list (list a w) (list b w)) (nth 5 r) (nth 1 r))
                  la (car tp) lb (cadr tp))
          (if (and (ihs:grav-p (nth 2 r))
                   (setq tp (ihs:cnx-nudo (nth i pts) (list (list (nth i pts) k T a w) (list (nth i pts) k nil b w))
                                          w (nth 5 r) (nth 1 r))))
            (setq la (cadr (car tp)) lb (cadr (cadr tp)))
            (progn
              (ihs:real-boca (nth i pts) a (* 1.1 w) w (nth 5 r) (nth 1 r))
              (ihs:real-boca (nth i pts) b (* 1.1 w) w (nth 5 r) (nth 1 r))
              (ihs:real-cuerpo (nth i pts) (list (list a w (* 1.1 w)) (list b w (* 1.1 w))) (nth 5 r) (nth 1 r))
              (setq la (* 1.35 w) lb (* 1.35 w)))))
          (setq cuts (cons (list k (1- i) "E" la) (cons (list k i "S" lb) cuts))
                ncod (1+ ncod))))
      (setq i (1+ i)))
    ;; yee: bocas sobre el tronco y en la llegada del ramal; el tronco queda con un hueco
    (if (setq g (nth 8 r))
      (if (and (ihs:grav-p (nth 2 r)) (>= (nth 4 g) w))
        ;; drenaje: yee de la biblioteca de conexiones sanitarias (tronco aguas arriba = contrario a dir-tronco)
        (progn
          (setq b (cadr g) ws (nth 4 g)
                ds (ihs:cnx-dibujar "YEE" b (list (mapcar '- (cadddr g)) (cadddr g) (caddr g)) ws (nth 5 r) (nth 1 r))
                s (caddr ds))
          (if (> ws (+ w 1e-9))
            (setq s (+ s (ihs:cnx-reduccion (ihs:pmas b (caddr g) s) (caddr g) ws w (nth 5 r) (nth 1 r)))
                  nred (1+ nred)))
          (setq L (distance (car (nth 6 (nth (nth 5 g) recs))) b))
          (setq cuts (cons (list k (- (length pts) 2) "E" s)
                           (cons (list (nth 5 g) 0 "G" (list (- L (car ds)) (+ L (cadr ds)))) cuts))
                nyee (1+ nyee)))
      (progn
        ;; boca del ramal más lejos (entra a 45°) para que no se encime con las del tronco
        (setq b (cadr g) ws (nth 4 g) mx (* 1.1 (max w ws)) s (* 2.0 (max w ws)))
        (ihs:real-boca b (caddr g) s w (nth 5 r) (nth 1 r))
        (ihs:real-boca b (cadddr g) mx ws (nth 5 r) (nth 1 r))
        (ihs:real-boca b (mapcar '- (cadddr g)) mx ws (nth 5 r) (nth 1 r))
        (ihs:real-cuerpo b (list (list (caddr g) w s) (list (cadddr g) ws mx) (list (mapcar '- (cadddr g)) ws mx))
                         (nth 5 r) (nth 1 r))
        (setq L (distance (car (nth 6 (nth (nth 5 g) recs))) b))
        (setq cuts (cons (list k (- (length pts) 2) "E" (+ s (* 0.25 w)))
                         (cons (list (nth 5 g) 0 "G" (list (- L mx (* 0.25 ws)) (+ L mx (* 0.25 ws)))) cuts))
              nyee (1+ nyee)))))
    (setq k (1+ k)))
  ;; válvulas: dibujo de la pieza y hueco en el tubo sólido (en todos los tubos que tocan la válvula,
  ;; por si la tubería está partida en la válvula)
  (foreach v (ihs:real-valvulas)
    (setq k 0 g nil)
    (foreach r recs
      (setq pts (nth 6 r) bs (nth 7 r) i 0)
      (while (< i (1- (length pts)))
        (setq u (ihs:uv (nth i pts) (nth (1+ i) pts))
              L (max 0.0 (min (distance (nth i pts) (nth (1+ i) pts)) (ihs:dot (mapcar '- (car v) (nth i pts)) u))))
        (if (and (equal (nth i bs) 0.0 1e-9) (< (distance (car v) (ihs:pmas (nth i pts) u L)) tol))
          (setq g (cons (list k i r L u) g)))
        (setq i (1+ i)))
      (setq k (1+ k)))
    (if g
      (progn
        (setq w (apply 'max (mapcar '(lambda (x) (nth 4 (caddr x))) g)) rec (caddr (car g)) u (nth 4 (car g)))
        (if (< (ihs:dot u (cadr v)) -0.1) (setq u (mapcar '- u)))
        ;; se dibuja después del tubo sólido, para que la palanca quede encima
        (setq vdib (cons (list (car v) (if (nth 4 v) (cadr v) u) w (caddr v) (nth 5 rec) (nth 1 rec) (nth 4 v)) vdib))
        (ihs:real-ocultar-simb (cadddr v))
        (if (not (nth 4 v))                                   ; en vertical no corta el tubo
          (foreach x g
            (setq cuts (cons (list (car x) (cadr x) "G" (list (- (cadddr x) (ihs:real-valv-medio (caddr v) w))
                                                              (+ (cadddr x) (ihs:real-valv-medio (caddr v) w)))) cuts))))
        (setq nval (1+ nval)))))
  ;; tubos sólidos, recortados en cada conexión
  (setq k 0)
  (foreach r recs (ihs:real-solido r k cuts) (ihs:real-etq-afuera r) (if (nth 3 r) (ihs:real-flecha r)) (setq k (1+ k)))
  (foreach v vdib (apply 'ihs:real-valvula v))
  (list (length recs) ncod nyee nred nval))

;; recorte de un extremo x = (punto i fin? dir w) en la longitud v
(defun ihs:real-cut-ext (x recs v / n)
  (setq n (- (length (nth 6 (nth (cadr x) recs))) 2))
  (if (nth 2 x) (list (cadr x) n "E" v) (list (cadr x) 0 "S" v)))

;;; IHSREAL - dibujo final con tubería a grosor real
(defun c:IHSREAL (/ k ss hs i n r s)
  (ihs:start '())
  (ihs:simb-actualizar)
  (initget "Todo Seleccionar Borrar")
  (setq k (getkword "\nTubería a grosor real [Todo el dibujo/Seleccionar/Borrar el dibujo real] <Todo>: "))
  (cond
    ((= k "Borrar")
     (ihs:real-etq-regresar nil)
     (princ (strcat "\n" (itoa (ihs:real-borrar nil)) " objeto(s) del dibujo real borrado(s); "
                    (itoa (ihs:real-mostrar-simb)) " símbolo(s) de válvula de vuelta a su capa.")))
    ((setq ss (if (= k "Seleccionar")
                (progn (princ "\nSeleccione las tuberías: ") (ssget '((0 . "LINE,LWPOLYLINE,ARC"))))
                (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC") (410 . "Model") (-3 ("IHS"))))))
     (if (= k "Seleccionar")
       (progn (setq i 0) (repeat (sslength ss) (setq hs (cons (cdr (assoc 5 (entget (ssname ss i)))) hs) i (1+ i)))))
     (setq n (ihs:real-borrar (if (= k "Seleccionar") hs nil)))
     (ihs:real-etq-regresar (if (= k "Seleccionar") hs nil))
     (setq r (ihs:real-generar ss))
     (princ (strcat "\n" (itoa (car r)) " tubería(s) a grosor real (capas *-REAL), " (itoa (cadr r)) " codo(s), "
                    (itoa (caddr r)) " yee(s) de 45° en drenaje, " (itoa (cadddr r)) " reducción(es), " (itoa (nth 4 r)) " válvula(s)."
                    (if (> n 0) " Se reemplazó el dibujo real anterior." "")))
     (initget "Si No")
     (if (= "Si" (getkword "\n¿Apagar las capas de las líneas de cálculo (se quedan etiquetas y símbolos)? [Si/No] <No>: "))
       (foreach s *ihs-sis*
         (if (tblsearch "LAYER" (nth 2 s))
           (vl-catch-all-apply 'vla-put-layeron (list (vla-item (vla-get-layers (ihs:doc)) (nth 2 s)) :vlax-false))))))
    (T (princ "\nNo hay tuberías IHS.")))
  (ihs:end))

;;; ---- 29_conexiones.lsp ----
;;; ===========================================================================
;;;  CONEXIONES SANITARIAS EN PLANTA (IHSREAL): piezas tomadas de la biblioteca de Xavier
;;;  (conexiones sanitarias.dxf, dic 2026). Cada pieza está en coordenadas locales con el nudo en el
;;;  origen y la unidad = diámetro del cuerpo (aprox. diámetro exterior del tubo). Se dibujan en la capa
;;;  <capa>-CNX (color del sistema, línea delgada).
;;;   (nombre (direcciones de las salidas) (distancia del nudo a la cara de cada boca) (primitivas))
;;;   L x1 y1 x2 y2 | A x1 y1 x2 y2 bulge | C x y r
;;; ===========================================================================
(setq *ihs-cnx-tpl*
  (list
   '("CODOV" ((-1 0)) (1.594)
     ((C -0.0004 -0.0003 0.5499)
      (C -0.0004 -0.0003 0.4998)
      (L -0.7697 -0.5001 -0.2296 -0.5001)
      (L -0.7697 0.4996 -0.2296 0.4996)
      (L -1.5944 0.4996 -1.5784 0.5496)
      (L -1.5944 0.4996 -1.5944 -0.5001)
      (L -0.7697 0.4996 -0.7697 -0.5001)
      (L -0.8322 0.5496 -0.7697 0.4996)
      (L -0.8322 0.5496 -1.5784 0.5496)
      (L -0.8322 0.5496 -0.8322 -0.5501)
      (L -1.5944 -0.5001 -1.5784 -0.5501)
      (L -0.8322 -0.5501 -0.7697 -0.5001)
      (L -0.8322 -0.5501 -1.5784 -0.5501)))
   '("CODO90" ((-1 0) (0 1)) (1.594 1.437)
     ((A -0.5003 0.7771 0.0376 0.1738 0.0148)
      (A 0.0803 0.1401 -0.5725 0.6107 0.0595)
      (A 0.0376 0.1738 -0.5269 0.6829 0.0349)
      (L -1.5944 0.5003 -1.5784 0.5502)
      (L -1.5944 0.5003 -1.5944 -0.4994)
      (L -0.7697 0.5003 -0.7697 -0.4994)
      (L -0.8322 0.5502 -0.7697 0.5003)
      (L -0.8322 0.5502 -1.5784 0.5502)
      (L -0.8322 0.5502 -0.8322 -0.5494)
      (A -0.7697 0.5003 -0.5003 0.7771 0.3374)
      (A 0.0803 0.1401 -0.7697 0.5003 0.1463)
      (A 0.0376 0.1738 -0.6584 0.5389 0.1743)
      (L -1.5944 -0.4994 -1.5784 -0.5494)
      (L -0.8322 -0.5494 -0.7697 -0.4994)
      (L -0.8322 -0.5494 -1.5784 -0.5494)
      (L 0.5494 0.8271 -0.5503 0.8271)
      (L -0.5003 1.4369 -0.5503 1.4241)
      (L 0.4994 1.4369 0.5494 1.4241)
      (L 0.4994 1.4369 -0.5003 1.4369)
      (L -0.5003 0.7771 0.4994 0.7771)
      (L -0.5503 0.8271 -0.5003 0.7771)
      (L -0.5503 0.8271 -0.5503 1.4241)
      (L 0.5494 0.8271 0.5494 1.4241)
      (L 0.5494 0.8271 0.4994 0.7771)
      (A -0.7697 -0.4994 0.4994 0.7771 0.4255)))
   '("CODO45" ((0 1) (-0.7071 -0.7071)) (1.034 0.868)
     ((L 0.5501 0.5146 0.5001 0.4646)
      (L -0.5495 0.5146 -0.4996 0.4646)
      (L -0.5495 1.0148 -0.5495 0.5146)
      (L -0.5495 1.0148 -0.5495 0.5146)
      (L -0.4996 1.0344 -0.5495 1.0148)
      (L 0.1427 -0.564 0.1629 -0.6146)
      (L -0.6147 0.163 -0.5641 0.1428)
      (L -0.5641 0.1428 0.1427 -0.564)
      (A -0.5641 0.1428 -0.4996 0.4646 0.5742)
      (A -0.5641 0.1428 -0.4996 0.4646 0.456)
      (A -0.5641 0.1428 -0.4996 0.4646 0.3024)
      (L 0.5501 0.5146 -0.5495 0.5146)
      (A 0.1427 -0.564 0.5001 0.4646 0.2463)
      (L 0.5001 0.4646 -0.4996 0.4646)
      (L -0.9671 -0.2601 -0.2602 -0.967)
      (L -0.9671 -0.1894 -0.1895 -0.967)
      (L -0.2602 -0.967 -0.1895 -0.967)
      (L -0.9671 -0.2601 -0.9671 -0.1894)
      (L -0.9671 -0.2601 -0.2602 -0.967)
      (L -0.6147 0.163 -0.9671 -0.1894)
      (L 0.1629 -0.6146 -0.1895 -0.967)
      (L 0.5001 1.0344 -0.4996 1.0344)
      (L 0.5501 1.0148 0.5501 0.5146)
      (L 0.5001 1.0344 0.5501 1.0148)))
   '("YEE" ((0 1) (0 -1) (-0.7071 0.7071)) (1.936 0.937 1.841)
     ((L -0.4998 -0.2074 -1.2525 0.5453)
      (L -0.4998 1.2064 -0.5456 1.2522)
      (L -0.4998 1.3662 -0.4998 -0.3672)
      (L -1.3232 0.5453 -0.5456 1.3229)
      (L -1.2525 0.5453 -1.3232 0.5453)
      (L -0.5498 1.4591 -0.5498 1.5297)
      (L -1.2525 0.5453 -0.5456 1.2522)
      (L -0.898 1.6753 -0.5456 1.3229)
      (L -1.6756 0.8977 -1.3232 0.5453)
      (L -0.9485 1.6551 -0.898 1.6753)
      (L -1.6554 0.9482 -0.9485 1.6551)
      (L -1.6554 0.9482 -1.6756 0.8977)
      (L -0.4998 -0.937 0.4999 -0.937)
      (L -0.5456 1.2522 -0.899 0.8987)
      (L -0.9485 1.6551 -1.6554 0.9482)
      (L -0.4998 1.936 -0.5498 1.9145)
      (L -0.4998 1.936 0.4999 1.936)
      (L -0.5498 1.9145 -0.5498 1.4161)
      (L 0.5499 1.9145 0.5499 1.4161)
      (L 0.4999 1.936 0.5499 1.9145)
      (L -0.4998 1.3662 0.4999 1.3662)
      (L 0.4999 1.3662 0.5499 1.4161)
      (L -0.4998 1.3662 -0.5498 1.4161)
      (L -0.5498 1.4161 0.5499 1.4161)
      (L -0.5498 -0.3886 -0.5498 -0.887)
      (L -0.4998 -0.3672 0.4999 -0.3672)
      (L -0.4998 -0.3672 -0.5498 -0.3886)
      (L 0.4999 -0.3672 0.5499 -0.3886)
      (L 0.5499 -0.3886 0.5499 -0.887)
      (L -0.5498 -0.887 0.5499 -0.887)
      (L 0.4999 -0.937 0.5499 -0.887)
      (L -0.4998 -0.937 -0.5498 -0.887)
      (L -0.4998 -0.937 0.4999 -0.937)
      (L 0.4999 1.3662 0.4999 -0.3672)
      (L -0.5456 1.2522 -0.5456 1.3229)))
   '("TEE" ((0 1) (0 -1) (-1 0)) (1.436 1.437 1.593)
     ((L 0.5503 -0.827 -0.5493 -0.827)
      (L 0.5003 -1.4368 -0.4993 -1.4368)
      (L -0.4993 -0.777 0.5003 -0.777)
      (L -0.5493 -0.827 -0.4993 -0.777)
      (L -0.5493 -0.827 -0.5493 -1.4153)
      (L 0.5503 -0.827 0.5503 -1.4153)
      (A -0.4993 0.7764 0.0385 0.1731 0.0148)
      (A 0.0813 0.1394 -0.5716 0.6099 0.0595)
      (A 0.0385 0.1731 -0.5259 0.6822 0.0349)
      (L -1.5935 0.4995 -1.5935 -0.5001)
      (A -0.4993 -0.777 -0.7687 -0.5001 0.3741)
      (A -0.7205 -0.5082 -0.359 -0.4063 0.2069)
      (A -0.359 -0.4063 -0.4993 -0.777 0.1524)
      (A -0.5836 -0.5869 -0.359 -0.4063 0.1452)
      (A -0.359 -0.4063 -0.5178 -0.6933 0.171)
      (A -0.6381 -0.5433 -0.359 -0.4063 0.2114)
      (L -0.7687 0.4995 -0.7687 -0.5001)
      (L -0.8312 0.5495 -0.7687 0.4995)
      (L -0.8312 0.5495 -1.572 0.5495)
      (L -0.8312 0.5495 -0.8312 -0.5501)
      (A -0.7687 0.4995 -0.4993 0.7764 0.3374)
      (A 0.0813 0.1394 -0.7687 0.4995 0.1463)
      (A 0.0385 0.1731 -0.6574 0.5382 0.1743)
      (L 0.5503 -0.827 0.5003 -0.777)
      (L 0.5003 -0.777 0.5003 0.7764)
      (L 0.5503 0.8264 -0.5493 0.8264)
      (L -0.4993 0.7764 0.5003 0.7764)
      (L -0.5493 0.8264 -0.4993 0.7764)
      (L -0.5493 0.8264 -0.5493 1.4147)
      (L 0.5503 0.8264 0.5503 1.4147)
      (L 0.5503 0.8264 0.5003 0.7764)
      (L -0.8312 -0.5501 -0.7687 -0.5001)
      (L -0.8312 -0.5501 -1.572 -0.5501)
      (L 0.5503 -1.4153 0.5003 -1.4368)
      (L -0.5493 -1.4153 -0.4993 -1.4368)
      (L 0.5003 1.4362 -0.4993 1.4362)
      (L 0.5503 1.4147 0.5003 1.4362)
      (L -0.5493 1.4147 -0.4993 1.4362)
      (L -1.572 -0.5501 -1.5935 -0.5001)
      (L -1.572 0.5495 -1.5935 0.4995)))
   '("CODO90V" ((-1 0) (0 1)) (1.595 1.437)
     ((L -1.5945 0.5003 -1.5785 0.5502)
      (L -1.5945 0.5003 -1.5945 -0.4994)
      (L -0.7698 0.5003 -0.7698 -0.4994)
      (L -0.8323 0.5502 -0.7698 0.5003)
      (L -0.8323 0.5502 -1.5785 0.5502)
      (L -0.8323 0.5502 -0.8323 -0.5494)
      (A -0.7698 0.5003 -0.5004 0.7771 0.3374)
      (L -1.5945 -0.4994 -1.5785 -0.5494)
      (L -0.8323 -0.5494 -0.7698 -0.4994)
      (L -0.8323 -0.5494 -1.5785 -0.5494)
      (L 0.5493 0.8271 -0.5504 0.8271)
      (L -0.5004 1.4369 -0.5504 1.4241)
      (L 0.4993 1.4369 0.5493 1.4241)
      (L 0.4993 1.4369 -0.5004 1.4369)
      (L -0.5004 0.7771 0.4993 0.7771)
      (L -0.5504 0.8271 -0.5004 0.7771)
      (L -0.5504 0.8271 -0.5504 1.4241)
      (L 0.5493 0.8271 0.5493 1.4241)
      (L 0.5493 0.8271 0.4993 0.7771)
      (A -0.54 0.6575 -0.3243 0.4163 0.014)
      (A -0.3063 0.4021 -0.5828 0.5992 0.0646)
      (A -0.3243 0.4163 -0.5589 0.6282 0.0344)
      (A -0.3063 0.4021 -0.6394 0.5507 0.1367)
      (A -0.3243 0.4163 -0.6139 0.5697 0.1722)
      (A -0.7698 -0.4994 0.4993 0.7771 0.4255)
      (C -0.0006 0.3888 0.2749)
      (C -0.0006 0.3888 0.2499)))
   '("CODOVV" ((-1 0) (1 0)) (1.593 1.047)
     ((C 0.0006 -0.0003 0.5499)
      (C 0.0006 -0.0003 0.4998)
      (L -0.7687 -0.5001 -0.2286 -0.5001)
      (L -0.7687 0.4996 -0.2286 0.4996)
      (L -1.5935 0.4996 -1.5775 0.5496)
      (L -1.5935 0.4996 -1.5935 -0.5001)
      (L -0.7687 0.4996 -0.7687 -0.5001)
      (L -0.8312 0.5496 -0.7687 0.4996)
      (L -0.8312 0.5496 -1.5775 0.5496)
      (L -0.8312 0.5496 -0.8312 -0.5501)
      (L -1.5935 -0.5001 -1.5775 -0.5501)
      (L -0.8312 -0.5501 -0.7687 -0.5001)
      (L -0.8312 -0.5501 -1.5775 -0.5501)
      (L 1.0474 0.2497 1.0474 -0.2502)
      (L 0.6351 0.2497 0.6351 -0.2502)
      (L 0.6663 0.2747 0.6351 0.2497)
      (L 0.6663 0.2747 1.0367 0.2747)
      (L 0.6663 0.2747 0.6663 -0.2752)
      (L 0.6663 -0.2752 0.6351 -0.2502)
      (L 0.6663 -0.2752 1.0367 -0.2752)
      (L 1.0367 -0.2752 1.0474 -0.2502)
      (L 1.0367 0.2747 1.0474 0.2497)
      (L 0.6351 0.2497 0.4904 0.2497)
      (L 0.6351 -0.2502 0.4904 -0.2502)))
   '("CODOVV90" ((-1 0) (0 -1)) (1.594 1.047)
     ((C -0.0004 -0.0003 0.5499)
      (C -0.0004 -0.0003 0.4998)
      (L -0.7697 -0.5001 -0.2296 -0.5001)
      (L -0.7697 0.4996 -0.2296 0.4996)
      (L -1.5944 0.4996 -1.5784 0.5496)
      (L -1.5944 0.4996 -1.5944 -0.5001)
      (L -0.7697 0.4996 -0.7697 -0.5001)
      (L -0.8322 0.5496 -0.7697 0.4996)
      (L -0.8322 0.5496 -1.5784 0.5496)
      (L -0.8322 0.5496 -0.8322 -0.5501)
      (L -1.5944 -0.5001 -1.5784 -0.5501)
      (L -0.8322 -0.5501 -0.7697 -0.5001)
      (L -0.8322 -0.5501 -1.5784 -0.5501)
      (L 0.2495 -1.0472 -0.2504 -1.0472)
      (L 0.2495 -0.6348 -0.2504 -0.6348)
      (L 0.2745 -0.666 0.2495 -0.6348)
      (L 0.2745 -0.666 0.2745 -1.0364)
      (L 0.2745 -0.666 -0.2754 -0.666)
      (L -0.2754 -0.666 -0.2504 -0.6348)
      (L -0.2754 -0.666 -0.2754 -1.0364)
      (L -0.2754 -1.0364 -0.2504 -1.0472)
      (L 0.2745 -1.0364 0.2495 -1.0472)
      (L 0.2495 -0.6348 0.2495 -0.4901)
      (L -0.2504 -0.6348 -0.2504 -0.4901)))
   '("TEEV" ((-1 0) (1 0)) (1.436 1.437)
     ((C 0.0005 -0.0002 0.5499)
      (C 0.0005 -0.0002 0.4998)
      (L -0.8262 -0.5501 -0.8262 0.5496)
      (L -1.436 -0.5001 -1.436 0.4996)
      (L -0.7762 0.4996 -0.7762 -0.5001)
      (L -0.8262 0.5496 -0.7762 0.4996)
      (L -0.8262 0.5496 -1.4145 0.5496)
      (L -0.8262 -0.5501 -1.4145 -0.5501)
      (L -0.8262 -0.5501 -0.7762 -0.5001)
      (L 0.8272 -0.5501 0.8272 0.5496)
      (L 0.7772 0.4996 0.7772 -0.5001)
      (L 0.8272 0.5496 0.7772 0.4996)
      (L 0.8272 0.5496 1.4155 0.5496)
      (L 0.8272 -0.5501 1.4155 -0.5501)
      (L 0.8272 -0.5501 0.7772 -0.5001)
      (L -1.4145 -0.5501 -1.436 -0.5001)
      (L -1.4145 0.5496 -1.436 0.4996)
      (L 1.437 -0.5001 1.437 0.4996)
      (L 1.4155 -0.5501 1.437 -0.5001)
      (L 1.4155 0.5496 1.437 0.4996)
      (L 0.7772 0.4996 0.2297 0.4996)
      (L 0.7772 -0.5001 0.2296 -0.5001)
      (L -0.2286 -0.5001 -0.7762 -0.5001)
      (L -0.2287 0.4996 -0.7762 0.4996)))))

(defun ihs:cnx-tpl (nm) (cdr (assoc nm *ihs-cnx-tpl*)))
(defun ihs:cnx-cruz (u v) (- (* (car u) (cadr v)) (* (cadr u) (car v))))

;; base local -> mundo: (ex ey) tal que las salidas de la pieza caen sobre las direcciones reales act
(defun ihs:cnx-base (dirs act / d1 d2 a b det i11 i12 i21 i22 th)
  (if (or (= (length dirs) 1)
          ;; dos salidas en línea (tee vertical, codo vertical con ventilación): basta girar
          (and (= (length dirs) 2) (< (abs (ihs:cnx-cruz (car dirs) (cadr dirs))) 1e-6)))
    (progn
      (setq th (- (atan (cadr (car act)) (car (car act))) (atan (cadr (car dirs)) (car (car dirs)))))
      (list (list (cos th) (sin th)) (list (- (sin th)) (cos th))))
    (progn
      (setq d1 (car dirs) d2 (cadr dirs) a (car act) b (cadr act))
      ;; si las dos primeras salidas van en línea (tee, yee), se usa la tercera
      (if (< (abs (ihs:cnx-cruz d1 d2)) 1e-6) (setq d1 (caddr dirs) a (caddr act)))
      (setq det (ihs:cnx-cruz d1 d2)
            i11 (/ (cadr d2) det) i12 (/ (- (car d2)) det) i21 (/ (- (cadr d1)) det) i22 (/ (car d1) det))
      (list (list (+ (* (car a) i11) (* (car b) i21)) (+ (* (cadr a) i11) (* (cadr b) i21)))
            (list (+ (* (car a) i12) (* (car b) i22)) (+ (* (cadr a) i12) (* (cadr b) i22)))))))

;; dibuja la pieza nm en el nudo o, con sus salidas sobre act (mismo orden que en la plantilla), a escala w.
;; Devuelve la lista de distancias del nudo a la cara de cada boca (donde termina el tubo sólido).
(defun ihs:cnx-dibujar (nm o act w lay h / t0 bs ex ey sg pm)
  (setq t0 (ihs:cnx-tpl nm) bs (ihs:cnx-base (car t0) act) ex (car bs) ey (cadr bs)
        sg (if (> (ihs:cnx-cruz ex ey) 0) 1.0 -1.0))
  (setq pm (lambda (x y) (list (+ (car o) (* w (+ (* x (car ex)) (* y (car ey)))))
                               (+ (cadr o) (* w (+ (* x (cadr ex)) (* y (cadr ey))))))))
  (foreach q (caddr t0)
    (cond
      ((= (car q) 'L) (ihs:real-linea (list (pm (nth 1 q) (nth 2 q)) (pm (nth 3 q) (nth 4 q))) nil lay h))
      ((= (car q) 'A)
       (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 (ihs:real-capa-cnx lay)) '(100 . "AcDbPolyline")
                      '(90 . 2) '(70 . 0) '(43 . 0.0)
                      (cons 10 (pm (nth 1 q) (nth 2 q))) (cons 42 (* sg (nth 5 q)))
                      (cons 10 (pm (nth 3 q) (nth 4 q)))))
       (ihs:real-marca (entlast) h))
      ((= (car q) 'C) (ihs:real-circ (pm (nth 1 q) (nth 2 q)) (* w (nth 3 q)) lay h))))
  (mapcar '(lambda (k) (* w k)) (cadr t0)))

;; ¿las direcciones u y v forman el ángulo ang (grados) entre sí? (tolerancia 6°)
(defun ihs:cnx-ang-p (u v ang)
  (< (abs (- (* 180.0 (/ (ihs:cnx-acos (max -1.0 (min 1.0 (ihs:dot u v)))) pi)) ang)) 6.0))
(defun ihs:cnx-acos (x) (if (>= x 1.0) 0.0 (if (<= x -1.0) pi (atan (sqrt (- 1.0 (* x x))) x))))

;; conexión de plantilla para un nudo de drenaje. xs = salidas (punto k fin? dirección ancho); w = ancho mayor.
;; Dibuja la pieza y devuelve ((x distancia-a-la-boca) ...) y su tipo al final, o nil si ninguna plantilla aplica
;; (ángulos que no son 90° ni 45°: se queda la conexión genérica).
(defun ihs:cnx-nudo (o xs w lay h / a b c run br up dn ds)
  (cond
    ((= (length xs) 2)
     (setq a (car xs) b (cadr xs))
     (cond
       ((ihs:cnx-ang-p (nth 3 a) (nth 3 b) 90.0)
        (setq ds (ihs:cnx-dibujar "CODO90" o (list (nth 3 a) (nth 3 b)) w lay h))
        (list (list a (car ds)) (list b (cadr ds)) "CODO"))
       ((ihs:cnx-ang-p (nth 3 a) (nth 3 b) 135.0)
        (setq ds (ihs:cnx-dibujar "CODO45" o (list (nth 3 a) (nth 3 b)) w lay h))
        (list (list a (car ds)) (list b (cadr ds)) "CODO"))))
    ((= (length xs) 3)
     (foreach p xs
       (foreach q xs
         (if (and (not (eq p q)) (< (ihs:dot (nth 3 p) (nth 3 q)) -0.97)) (setq run (list p q)))))
     (if run
       (progn
         (setq br (car (vl-remove-if '(lambda (x) (member x run)) xs)) a (car run) b (cadr run))
         (cond
           ;; tee sanitaria: el barrido va hacia donde sale el agua (el tubo que arranca en el nudo)
           ((ihs:cnx-ang-p (nth 3 br) (nth 3 a) 90.0)
            (if (and (nth 2 b) (not (nth 2 a))) (setq dn a up b) (setq dn b up a))
            (setq ds (ihs:cnx-dibujar "TEE" o (list (nth 3 up) (nth 3 dn) (nth 3 br)) w lay h))
            (list (list up (car ds)) (list dn (cadr ds)) (list br (caddr ds)) "TEE"))
           ;; yee de 45°: el ramal entra hacia aguas abajo
           ((or (ihs:cnx-ang-p (nth 3 br) (nth 3 a) 45.0) (ihs:cnx-ang-p (nth 3 br) (nth 3 b) 45.0))
            (if (> (ihs:dot (nth 3 br) (nth 3 a)) 0.0) (setq up a dn b) (setq up b dn a))
            (setq ds (ihs:cnx-dibujar "YEE" o (list (nth 3 up) (nth 3 dn) (nth 3 br)) w lay h))
            (list (list up (car ds)) (list dn (cadr ds)) (list br (caddr ds)) "YEE"))))))))

;; nudo de dos tubos donde también sube o baja un tubo (salida, bajada, T.V.): tee vertical, codo vertical
;; con ventilación o codo de 90° con salida vertical. g = el tubo mayor. Devuelve como ihs:cnx-nudo, o nil.
(defun ihs:cnx-vert (o xs lay h / a b g c rr nm ds)
  (if (= (length xs) 2)
    (progn
      (setq a (car xs) b (cadr xs))
      (if (>= (nth 4 a) (nth 4 b)) (setq g a c b) (setq g b c a))
      (setq rr (/ (nth 4 c) (max (nth 4 g) 1e-9)))
      (cond
        ((< (ihs:dot (nth 3 a) (nth 3 b)) -0.97)
         (setq nm (cond ((> rr 0.9) "TEEV") ((> rr 0.3) "CODOVV"))))
        ((ihs:cnx-ang-p (nth 3 a) (nth 3 b) 90.0)
         (setq nm (cond ((> rr 0.9) "CODO90V") ((> rr 0.3) "CODOVV90")))))
      (if nm
        (progn
          (setq ds (ihs:cnx-dibujar nm o (list (nth 3 g) (nth 3 c)) (nth 4 g) lay h))
          (list (list g (car ds)) (list c (cadr ds)) (if (= nm "TEEV") "TEE" "CODO")))))))

;; reducción de drenaje (como la de la biblioteca): campana del mayor, cono y campana del menor, saliendo
;; de p hacia u. Devuelve el largo total (recorte del tubo menor).
(defun ihs:cnx-reduccion (p u wg wc lay h / n hg tc hc g c q1 q2 q3)
  (setq n (list (- (cadr u)) (car u))
        hg (* 0.5 wg) tc (max (* 0.25 wg) (* 1.3 (- wg wc))) hc (* 0.5 wg)
        g (* 0.55 wg) c (* 0.55 wc)
        q1 (ihs:pmas p u hg) q2 (ihs:pmas q1 u tc) q3 (ihs:pmas q2 u hc))
  (ihs:real-linea (list (ihs:pmas p n g) (ihs:pmas q1 n g) (ihs:pmas q1 n (- g)) (ihs:pmas p n (- g))) T lay h)
  (ihs:real-linea (list (ihs:pmas q1 n g) (ihs:pmas q2 n c)) nil lay h)
  (ihs:real-linea (list (ihs:pmas q1 n (- g)) (ihs:pmas q2 n (- c))) nil lay h)
  (ihs:real-linea (list (ihs:pmas q2 n c) (ihs:pmas q3 n c) (ihs:pmas q3 n (- c)) (ihs:pmas q2 n (- c))) T lay h)
  (+ hg tc hc))

;;; ---------------------------------------------------------------------------
;;;  GAS MULTICAPA (Coflex PRO Gas PE-AL-PE): conexiones de compresión de latón
;;;  El tubo se dobla (IHSCURVAR), así que solo hay conexión donde de verdad va: tee en las derivaciones,
;;;  reducción donde cambia el Ø, codo solo en quiebres sin curva y adaptador en aparatos, tanque y
;;;  medidor (válvula y reguladores: 28_real.lsp). El catálogo no da medidas: proporciones tomadas de las fotos (cuerpo 1.3 Ø ext.,
;;;  tuerca 1.7 Ø ext. con sus caras de hexágono).
;;; ---------------------------------------------------------------------------
(defun ihs:real-multi-p (rec / d)
  (and rec (setq d (ihs:getdata (car rec))) (nth 1 d) (wcmatch (strcase (nth 1 d)) "PE-AL-PE*")))

;; tuerca de compresión sobre la salida u, de a0 a a1 desde o, para tubo de ancho w
(defun ihs:cnx-tuerca (o u a0 a1 w lay h / n p q)
  (setq n (list (- (cadr u)) (car u)) p (ihs:pmas o u a0) q (ihs:pmas o u a1))
  (ihs:real-linea (list (ihs:pmas p n (* 0.85 w)) (ihs:pmas q n (* 0.85 w)) (ihs:pmas q n (* -0.85 w)) (ihs:pmas p n (* -0.85 w))) T lay h)
  (ihs:real-linea (list (ihs:pmas p n (* 0.42 w)) (ihs:pmas q n (* 0.42 w))) nil lay h)
  (ihs:real-linea (list (ihs:pmas p n (* -0.42 w)) (ihs:pmas q n (* -0.42 w))) nil lay h))

;; conexión de compresión en el nudo o. arms = ((dirección ancho-del-tubo) ...). Devuelve el recorte de cada salida.
(defun ihs:cnx-comp (o arms lay h / brs r u w A B n p)
  (foreach a arms
    (setq u (car a) w (cadr a) A (* 0.9 w) B (* 1.3 w))
    (ihs:cnx-tuerca o u A (+ A (* 0.9 w)) w lay h)
    (setq brs (cons (list u B (+ A (* 0.25 B))) brs)
          r (cons (+ A (* 0.9 w)) r)))
  (if (> (length arms) 1)
    (ihs:real-cuerpo o brs lay h)
    ;; adaptador (una salida): cuerpo hasta el equipo con su hexágono
    (progn
      (setq u (car (car arms)) w (cadr (car arms)) n (list (- (cadr u)) (car u)) p (ihs:pmas o u (* -0.5 w)))
      (ihs:real-linea (list (ihs:pmas p n (* 0.65 w)) (ihs:pmas (ihs:pmas o u (* 0.9 w)) n (* 0.65 w))
                            (ihs:pmas (ihs:pmas o u (* 0.9 w)) n (* -0.65 w)) (ihs:pmas p n (* -0.65 w))) T lay h)
      (ihs:real-linea (list (ihs:pmas p n (* 0.32 w)) (ihs:pmas o n (* 0.32 w))) nil lay h)
      (ihs:real-linea (list (ihs:pmas p n (* -0.32 w)) (ihs:pmas o n (* -0.32 w))) nil lay h)))
  (reverse r))

;; equipos de gas donde llega el tubo con adaptador (aparato, tanque, cilindro, medidor; el regulador se dibuja aparte)
(defun ihs:real-equipos-gas (/ ss i e l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (member (ihs:blk-ihs e) '("IHS_APGAS" "IHS_TANQUE" "IHS_CILINDRO" "IHS_MEDGAS" "IHS_MEDGASN"))
        (setq l (cons (ihs:2d (cdr (assoc 10 (entget e)))) l)))))
  l)

;;; ---- 30_simbolos.lsp ----
;;; ===========================================================================
;;;  SÍMBOLOS Y BLOQUES (se generan por código, sin archivos externos)
;;;  Geometría en mm de papel; se insertan a escala = factor de escala del dibujo
;;;  Primitivas: (L x1 y1 x2 y2) (C x y r) (CF x y r) (A x y r a1 a2) (P cerrado pts)
;;;              (R x1 y1 x2 y2) (S x1 y1 x2 y2 x3 y3) (T x y h txt) (TL x y h txt)
;;;  Atributos:  (TAG prompt default x y h invisible just)
;;;  Categorías: H hidráulica, S sanitaria, P pluvial, G gas, I contra incendio, X general
;;; ===========================================================================
(setq *ihs-mono* '((-2 -1.2) (2 1.2) (2 -1.2) (-2 1.2)))   ; moño de válvula

(setq *ihs-simbolos*
  (list
   ;; ---------------- HIDRÁULICA
   (list "IHS_VCOMP" "Válvula de compuerta" "H" "V.C." (list (list 'P T *ihs-mono*) '(L 0 0 0 2.2) '(L -1 2.2 1 2.2)) nil)
   (list "IHS_VESF" "Válvula de esfera" "H" "V.E." (list (list 'P T *ihs-mono*) '(CF 0 0 0.8)) nil)
   (list "IHS_VCHK" "Válvula check (retención)" "H" "V.CH." (list (list 'P T *ihs-mono*) '(S -2 -1.2 -2 1.2 0 0)) nil)
   (list "IHS_VGLOB" "Válvula de globo" "H" "V.G." (list (list 'P T *ihs-mono*) '(C 0 0 0.9)) nil)
   (list "IHS_VRP" "Válvula reductora de presión" "H" "V.R.P." (list (list 'P T *ihs-mono*) '(L 0 0 0 2) '(R -1.2 2 1.2 3.6)) nil)
   (list "IHS_VTERM" "Válvula de balanceo del retorno (equilibrado termostático)" "H" "V.T." '((C 0 0 1.6) (T 0 0 1.3 "VT")) nil)
   (list "IHS_VMEZ" "Válvula mezcladora termostática (salida del calentador)" "H" "V.M." '((C 0 0 1.6) (L -1.6 0 1.6 0) (T 0 0.75 1.0 "VM")) nil)
   (list "IHS_VJARD" "Válvula tipo jardín / llave de nariz" "H" "LL.N." '((L -2 0 0 0) (C 0.8 0 0.8) (L 1.6 0 1.6 -1.6)) nil)
   (list "IHS_MED" "Medidor de agua" "H" "M" '((C 0 0 2.2) (T 0 0 2.0 "M")) nil)
   (list "IHS_TOMA" "Toma domiciliaria / presión de suministro" "H" "T.D." '((R -2.5 -2.5 2.5 2.5) (T 0 0 1.8 "TD"))
         '(("PRES" "Presión disponible (m.c.a. o kg/cm2)" "10 m.c.a." 3.2 -0.8 1.4 nil "L")))
   (list "IHS_JA" "Jarro de aire" "H" "J.A." '((L 0 0 0 3) (A 0.8 3 0.8 0 180) (L 1.6 3 1.6 2.4)) nil)
   (list "IHS_SUBE" "Sube tubería (columna)" "H" "S.T." '((C 0 0 1.3) (CF 0 0 0.6))
         '(("NUM" "Clave del montante" "SAF-1" 2.0 -0.8 1.6 nil "L")))
   (list "IHS_BAJA" "Baja tubería (columna)" "H" "B.T." '((C 0 0 1.3) (L -0.92 -0.92 0.92 0.92) (L -0.92 0.92 0.92 -0.92))
         '(("NUM" "Clave del montante" "SAF-1" 2.0 -0.8 1.6 nil "L")))
   (list "IHS_PASA" "Pasa tubería (montante que cruza el nivel, solo dibujo)" "H" "P.T." '((C 0 0 1.3) (L -1.3 0 1.3 0) (L 0 -1.3 0 1.3))
         '(("NUM" "Clave del montante" "SAF-1" 2.0 -0.8 1.6 nil "L")))
   (list "IHS_TAPON" "Tapón capa" "H" "T.C." '((L 0 -1.3 0 1.3) (L 0.5 -1.3 0.5 1.3)) nil)
   (list "IHS_CONEX" "Conexión / derivación (tee)" "H" "" '((CF 0 0 0.5)) nil)
   (list "IHS_TINACO" "Tinaco" "H" "TIN." '((C 0 0 5) (C 0 0 4.4) (T 0 0.9 1.8 "TINACO"))
         '(("CAP" "Capacidad" "1100 L" 0 -1.4 1.6 nil "C")))
   (list "IHS_CIST" "Cisterna" "H" "CIST." '((R -8 -5 8 5) (L -8 -5 8 5) (L -8 5 8 -5) (T 0 6.5 2.0 "CISTERNA"))
         '(("CAP" "Capacidad" "10 m3" 0 -6.8 1.8 nil "C") ("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 0 -9.2 1.6 nil "C")
           ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_BOMBA" "Bomba" "H" "B" '((C 0 0 2.5) (S -1.2 -1.6 -1.2 1.6 2.2 0))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 3.2 -0.8 1.6 nil "L") ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_HIDRO" "Equipo hidroneumático / presurizador" "H" "H.N." '((R -2 -4 2 4) (T 0 0 1.6 "HN"))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 2.8 -0.8 1.6 nil "L") ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_CALENT" "Calentador de agua" "H" "CAL." '((C 0 0 3) (T 0 0 1.8 "CAL"))
         '(("TIPO" "Tipo / modelo" "PASO 16 L/MIN" 3.8 -0.8 1.6 nil "L")
           ("CON" "Conexiones" "E.A.F. / S.A.C." 3.8 1.0 1.3 nil "L")))
   (list "IHS_BOMBAREC" "Bomba de recirculación (retorno de agua caliente)" "H" "B.R." '((C 0 0 1.8) (S -0.9 -1.1 -0.9 1.1 1.5 0))
         '(("TXT" "Texto" "B.R." 2.4 -0.7 1.4 nil "L")))
   (list "IHS_FILTRO" "Filtro" "H" "F" '((R -2 -1.2 2 1.2) (L -2 -1.2 2 1.2)) nil)
   ;; ---------------- SANITARIA
   (list "IHS_COL" "Coladera" "S" "COL." '((C 0 0 1.8) (L -1.8 0 1.8 0) (L 0 -1.8 0 1.8)) nil)
   (list "IHS_BAN" "Bajada de aguas negras" "S" "B.A.N." '((C 0 0 1.5) (CF 0 0 0.5) (TL 2.2 0 1.8 "B.A.N."))
         '(("NUM" "Clave del montante" "BAN-1" 2.2 -3.3 1.6 nil "L")))
   (list "IHS_BAJ" "Bajada de aguas jabonosas" "S" "B.A.J." '((C 0 0 1.5) (L -1.06 -1.06 1.06 1.06) (TL 2.2 0 1.8 "B.A.J."))
         '(("NUM" "Clave del montante" "BAJ-1" 2.2 -3.3 1.6 nil "L")))
   (list "IHS_TV" "Sube tubo de ventilación" "S" "T.V." '((C 0 0 1.2) (T 0 0 1.2 "V") (TL 2 0 1.8 "T.V."))
         '(("DIAM" "Diámetro del tubo de ventilación" "Ø 2\"" 7.0 -0.9 1.8 nil "L")))
   (list "IHS_VAA" "Válvula de admisión de aire (ventilación)" "S" "V.A.A." '((C 0 0 1.5) (S -1 -0.6 1 -0.6 0 0.9) (TL 2.2 0 1.8 "V.A.A.")) nil)
   (list "IHS_CESPOL" "Céspol" "S" "CESP." '((A 0 0 1.2 180 360) (L -1.2 0 -1.2 1.5) (L 1.2 0 1.2 1.5)) nil)
   (list "IHS_CLEANOUT" "Registro de limpieza (clean out)" "S" "R.L." '((R -1.3 -1.3 1.3 1.3) (C 0 0 0.9) (TL 2.0 0 1.8 "R.L.")) nil)
   (list "IHS_TRAMPA" "Trampa de grasas" "S" "T.G." '((R -4 -2.5 4 2.5) (L -1.3 -2.5 -1.3 1.5) (L 1.3 -1.5 1.3 2.5) (T 0 -3.6 1.6 "T.G.")) nil)
   (list "IHS_BIODIG" "Biodigestor / fosa séptica" "S" "B.D." '((C 0 0 4) (C 0 0 3.4) (T 0 0 1.8 "BD")) nil)
   (list "IHS_POZO" "Pozo de visita" "S" "P.V." '((C 0 0 3) (C 0 0 2.2) (T 0 0 1.4 "PV")) nil)
   (list "IHS_CARCAMO" "Cárcamo de bombeo" "S" "C.B." '((R -4 -4 4 4) (C 0 0 2.2) (T 0 0 1.4 "CB"))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 0 -5.8 1.6 nil "C") ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_VARED" "Descarga a red municipal" "S" "" '((L -4 0 2 0) (S 2 -1 2 1 4 0)) nil)
   ;; ---------------- PLUVIAL
   (list "IHS_BAP" "Bajada de aguas pluviales" "P" "B.A.P." '((C 0 0 1.5) (C 0 0 0.8) (TL 2.2 0 1.8 "B.A.P."))
         '(("NUM" "Clave del montante" "BAP-1" 2.2 -3.3 1.6 nil "L")))
   (list "IHS_COLPL" "Coladera pluvial de azotea" "P" "C.P." '((C 0 0 2) (C 0 0 1.2) (L -1.2 0 1.2 0) (L 0 -1.2 0 1.2)) nil)
   (list "IHS_REJILLA" "Rejilla pluvial (canal)" "P" "REJ." '((R -6 -1.2 6 1.2) (L -4 -1.2 -4 1.2) (L -2 -1.2 -2 1.2) (L 0 -1.2 0 1.2) (L 2 -1.2 2 1.2) (L 4 -1.2 4 1.2)) nil)
   (list "IHS_DESPLU" "Descarga pluvial (a la calle / red pluvial)" "P" "D.P." '((L -4 0 2 0) (S 2 -1 2 1 4 0) (TL 5 0 1.8 "D.P.")) nil)
   (list "IHS_POZOABS" "Pozo de absorción" "P" "P.A." '((C 0 0 3) (L -2.1 -2.1 2.1 2.1) (L -2.1 2.1 2.1 -2.1)) nil)
   (list "IHS_GARGOLA" "Gárgola" "P" "GARG." '((R -1 -0.6 2.5 0.6) (L 2.5 0 3.5 -1)) nil)
   ;; ---------------- GAS
   (list "IHS_TANQUE" "Tanque estacionario Gas L.P." "G" "T.E."
         '((L -6 2.5 6 2.5) (L -6 -2.5 6 -2.5) (A -6 0 2.5 90 270) (A 6 0 2.5 270 90) (T 0 0 1.6 "TANQUE"))
         '(("CAP" "Capacidad" "300 L" 0 -4.2 1.6 nil "C")))
   (list "IHS_CILINDRO" "Cilindro portátil Gas L.P." "G" "CIL." '((C 0 0 2.5) (T 0 0 1.6 "C"))
         '(("CAP" "Capacidad" "30 kg" 3.2 -0.8 1.6 nil "L")))
   (list "IHS_REGUL1" "Regulador 1a etapa (alta presión)" "G" "R1" '((C 0 0 1.8) (T 0 0 1.4 "R1") (TL 2.5 0 1.6 "REG. 1a ETAPA")) nil)
   (list "IHS_REGUL2" "Regulador 2a etapa (baja presión)" "G" "R2" '((C 0 0 1.8) (T 0 0 1.4 "R2") (TL 2.5 0 1.6 "REG. 2a ETAPA")) nil)
   (list "IHS_REGUL12" "Regulador de dos etapas integrado (1a + 2a)" "G" "R1+2" '((R -2.6 -1.8 2.6 1.8) (T 0 0 1.3 "R1+2") (TL 3.2 0 1.6 "REG. DOS ETAPAS")) nil)
   (list "IHS_VGAS" "Válvula de paso de gas" "G" "V.P." (list (list 'P T *ihs-mono*) '(L 0 0 0 2) '(L 0 2 1.6 2)) nil)
   (list "IHS_MEDGAS" "Medidor de gas" "G" "M.G." '((R -2.5 -2.5 2.5 2.5) (T 0 0 1.6 "MG")) nil)
   (list "IHS_MEDGASN" "Medidor de gas por departamento (nicho)" "G" "M." '((R -2.2 -2.2 2.2 2.2) (T 0 0 1.8 "M")) nil)
   (list "IHS_LLENADO" "Toma de llenado" "G" "T.LL." '((C 0 0 2) (T 0 0 1.4 "TL")) nil)
   (list "IHS_MANOM" "Manómetro" "G" "MAN." '((C 0 0 1.6) (L 0 0 1.1 1.1) (L 0 -1.6 0 -3)) nil)
   (list "IHS_APGAS" "Aparato de consumo de gas" "G" "AP."
         '((R -2 -2 2 2) (L -2 -2 2 2))
         '(("APA" "Aparato" "EST" 2.8 0.4 1.8 nil "L") ("CONS" "Consumo m3/h" "0.5578" 2.8 -1.8 1.4 nil "L")
           ("DESC" "Descripción" "Estufa" 0 0 1.0 T "L")))
   ;; ---------------- CONTRA INCENDIO
   (list "IHS_GABCI" "Gabinete contra incendio" "I" "G.C.I." '((R -4 -2 4 2) (T 0 0 1.6 "GCI")) nil)
   (list "IHS_ROC" "Rociador automático" "I" "ROC." '((C 0 0 1) (L -1.8 0 -1 0) (L 1 0 1.8 0) (L 0 1 0 1.8) (L 0 -1 0 -1.8)) nil)
   (list "IHS_SIAMESA" "Toma siamesa" "I" "T.S." '((C -1.2 0 1.2) (C 1.2 0 1.2) (L 0 -1.2 0 -3)) nil)
   (list "IHS_EXT" "Extintor" "I" "EXT." '((C 0 0 2) (T 0 0 1.6 "E")) nil)
   (list "IHS_BOMBACI" "Bomba contra incendio" "I" "B.C.I." '((C 0 0 2.5) (S -1.2 -1.6 -1.2 1.6 2.2 0) (T 0 -3.6 1.4 "BCI"))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 10 HP" 3.2 -0.8 1.6 nil "L") ("HP" "Potencia por bomba" "10 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   ;; ---------------- GENERALES
   (list "IHS_SAM" "Salida a mueble (alimentación/desagüe)" "H" "S.A.F."
         '((C 0 0 1.0) (CF 0 0 0.45))
         '(("MUEBLE" "Mueble / ID" "LAV-01" 1.6 0.5 1.6 nil "L") ("SAL" "Salida" "S.A.F. h=0.60m" 1.6 -1.4 1.2 nil "L")
           ("ABR" "Tipo de mueble" "LAV" 0 0 1 T "L") ("ID" "Identificador del mueble" "LAV-01" 0 0 1 T "L")
           ("TIPO" "Salida AF / AC / AFAC / DES" "AF" 0 0 1 T "L")
           ("NOMBRE" "Nombre" "Lavabo" 0 0 1 T "L") ("UMAF" "UM agua fría" "0.75" 0 0 1 T "L")
           ("UMAC" "UM agua caliente" "0.75" 0 0 1 T "L") ("UMT" "UM total" "1" 0 0 1 T "L")
           ("FLUX" "Fluxómetro" "NO" 0 0 1 T "L") ("UD" "Unidades de descarga" "1" 0 0 1 T "L")
           ("DDES" "Diámetro desagüe mm" "38" 0 0 1 T "L") ("H" "Altura salida m" "0.60" 0 0 1 T "L")))
   (list "IHS_FLECHA" "Sentido del flujo" "X" "" '((S 1.25 0 -1.25 0.75 -1.25 -0.75)) nil)
   (list "IHS_PUNTO" "Punto de nivel" "X" "" '((CF 0 0 0.35)) nil)
   (list "IHS_NIV" "Nivel en planta" "X" "N"
         '((C 0 0 1.2) (L -1.8 0 1.8 0) (L 0 -1.8 0 1.8) (S 0 0 1.2 0 0 1.2) (S 0 0 -1.2 0 0 -1.2))
         '(("NIV" "Nivel" "N.P.T. +0.00" 2.2 0.4 1.8 nil "L")))
   (list "IHS_NIVC" "Nivel en corte / alzado" "X" "N"
         '((P T ((0 0) (-1 1.6) (1 1.6))) (L -1.5 0 7 0))
         '(("NIV" "Nivel" "N.P.T. +0.00" 1.6 0.6 1.8 nil "L")))
   (list "IHS_NORTE" "Norte" "X" "N" '((C 0 0 5) (S 0 5 -1.8 -3 1.8 -3) (T 0 7.2 2.5 "N")) nil)))

(setq *ihs-cat*
  '(("H" "Hidráulica" "IH-SIMB") ("S" "Sanitaria" "IS-SIMB") ("P" "Pluvial" "IP-SIMB")
    ("G" "Gas" "IG-SIMB") ("I" "Contra incendio" "IH-PCI-SIMB") ("X" "Generales" "I-ANOTA")))

(defun ihs:simb (n) (assoc n *ihs-simbolos*))
(defun ihs:simb-capa (n / s)
  (setq s (ihs:simb n))
  (ihs:capa-extra (cond ((member n '("IHS_BOMBAREC" "IHS_VTERM" "IHS_VMEZ")) "IH-SIMB-AC")
                        (s (caddr (assoc (caddr s) *ihs-cat*)))
                        (T "I-ANOTA"))))

;;; ---------------------------------------------------------------------------
;;;  Construcción de bloques
;;; ---------------------------------------------------------------------------
(defun ihs:p (x y) (list (float x) (float y) 0.0))
(defun ihs:d2r (a) (* pi (/ a 180.0)))

(defun ihs:blk-ent (g / k)
  (setq k (car g))
  (cond
    ((= k 'L) (entmake (list '(0 . "LINE") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 11 (ihs:p (nth 3 g) (nth 4 g))))))
    ((= k 'C) (entmake (list '(0 . "CIRCLE") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g))))))
    ((= k 'CF)
     (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                    '(90 . 2) '(70 . 1) (cons 43 (float (nth 3 g)))
                    (list 10 (- (nth 1 g) (/ (nth 3 g) 2.0)) (float (nth 2 g))) '(42 . 1.0)
                    (list 10 (+ (nth 1 g) (/ (nth 3 g) 2.0)) (float (nth 2 g))) '(42 . 1.0))))
    ((= k 'A) (entmake (list '(0 . "ARC") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g)))
                             (cons 50 (ihs:d2r (nth 4 g))) (cons 51 (ihs:d2r (nth 5 g))))))
    ((= k 'P)
     (entmake (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                            (cons 90 (length (nth 2 g))) (cons 70 (if (nth 1 g) 1 0)) '(43 . 0.0))
                      (mapcar '(lambda (p) (list 10 (float (car p)) (float (cadr p)))) (nth 2 g)))))
    ((= k 'R) (ihs:blk-ent (list 'P T (list (list (nth 1 g) (nth 2 g)) (list (nth 3 g) (nth 2 g))
                                            (list (nth 3 g) (nth 4 g)) (list (nth 1 g) (nth 4 g))))))
    ((= k 'S) (entmake (list '(0 . "SOLID") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g)))
                             (cons 11 (ihs:p (nth 3 g) (nth 4 g))) (cons 12 (ihs:p (nth 5 g) (nth 6 g)))
                             (cons 13 (ihs:p (nth 5 g) (nth 6 g))))))
    ((member k '(T TL))
     (entmake (list '(0 . "TEXT") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g)))
                    (cons 1 (nth 4 g)) '(7 . "IHS_TXT") (cons 72 (if (= k 'T) 1 0)) '(73 . 2)
                    (cons 11 (ihs:p (nth 1 g) (nth 2 g))))))))

(defun ihs:blk-att (a / p)
  (setq p (ihs:p (nth 3 a) (nth 4 a)))
  (entmake (append
             (list '(0 . "ATTDEF") '(8 . "0") (cons 10 p) (cons 40 (float (nth 5 a)))
                   (cons 1 (nth 2 a)) (cons 3 (nth 1 a)) (cons 2 (nth 0 a))
                   (cons 70 (if (nth 6 a) 1 0)) '(7 . "IHS_TXT"))
             (if (= (nth 7 a) "C") (list '(72 . 1) '(74 . 2) (cons 11 p)) '()))))

(defun ihs:mkblock (name geom atts)
  (ihs:estilos)
  (entmake (list '(0 . "BLOCK") (cons 2 name) (cons 70 (if atts 2 0)) '(10 0.0 0.0 0.0)))
  (foreach g geom (ihs:blk-ent g))
  (foreach a atts (ihs:blk-att a))
  (entmake '((0 . "ENDBLK")))
  name)

;; etiquetas (tags) de atributos de una definición de bloque
(defun ihs:blk-tags (name / e r)
  (setq e (tblobjname "BLOCK" name))
  (while (setq e (entnext e))
    (if (= (cdr (assoc 0 (entget e))) "ATTDEF") (setq r (cons (strcase (cdr (assoc 2 (entget e)))) r))))
  r)
;; ¿algún atributo de la definición está en otro lugar que el de la versión actual?
(defun ihs:blk-att-movido (name atts / e d a r)
  (setq e (tblobjname "BLOCK" name))
  (while (setq e (entnext e))
    (setq d (entget e))
    (if (and (= (cdr (assoc 0 d)) "ATTDEF")
             (setq a (assoc (strcase (cdr (assoc 2 d))) (mapcar '(lambda (x) (cons (strcase (car x)) (cdr x))) atts)))
             (/= (nth 7 a) "C")
             (> (distance (ihs:2d (cdr (assoc 10 d))) (list (float (nth 3 a)) (float (nth 4 a)))) 0.05))
      (setq r T)))
  r)
;; como ihs:defblk, pero redefine un bloque IHS viejo al que le faltan atributos de la versión actual
;; símbolos ya puestos de versiones anteriores: se ponen al día (letras V.A.A., R.L., reguladores; Ø del T.V.)
(defun ihs:simb-actualizar ()
  (foreach n '("IHS_VAA" "IHS_CLEANOUT" "IHS_REGUL1" "IHS_REGUL2" "IHS_REGUL12" "IHS_TV")
    (if (tblsearch "BLOCK" n) (vl-catch-all-apply 'ihs:defblk-act (list n)))))
;; T.V.: el diámetro del tubo de ventilación que llega al símbolo pasa a su atributo DIAM
(defun ihs:tv-diam (/ ss i e p tubos d n q k)
  (setq n 0 tubos nil)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (ihs:getdata e))
      (if (and d (= (car d) "VEN"))
        (setq tubos (cons (list (ihs:2d (vlax-curve-getstartpoint e)) (ihs:2d (vlax-curve-getendpoint e)) (nth 2 d)) tubos)))))
  (if (and tubos (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (66 . 1)))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (and (= (ihs:blk-ihs e) "IHS_TV") (assoc "DIAM" (ihs:getatts e)))
        (progn
          (setq p (ihs:2d (cdr (assoc 10 (entget e)))) k nil)
          (foreach t1 tubos
            (if (or (< (distance p (car t1)) (* 1.5 (ihs:tol-nudo))) (< (distance p (cadr t1)) (* 1.5 (ihs:tol-nudo))))
              (setq k (caddr t1))))
          (if (and k (setq q (ihs:pulg k)))
            (progn (ihs:setatts e (list (cons "DIAM" (strcat "Ø " q "\"")))) (setq n (1+ n))))))))
  n)
;; textos fijos (no atributos) de la definición del bloque
(defun ihs:blk-textos (name / b r)
  (if (setq b (vl-catch-all-apply 'vla-item (list (vla-get-blocks (ihs:doc)) name)))
    (if (not (vl-catch-all-error-p b))
      (vlax-for o b
        (if (= (vla-get-objectname o) "AcDbText") (setq r (cons (vla-get-textstring o) r))))))
  r)
(defun ihs:defblk-act (name / s tags txts)
  ;; símbolo al que esta versión le agregó letras (V.A.A., R.L., reguladores): se redefine y los ya puestos cambian
  (if (and (tblsearch "BLOCK" name) (setq s (ihs:simb name)) (not (ihs:bib-equivalente name)))
    (progn
      (setq txts (ihs:blk-textos name))
      (if (vl-some '(lambda (q) (and (= (car q) 'TL) (not (member (last q) txts)))) (nth 4 s))
        (progn
          (ihs:mkblock name (nth 4 s) (nth 5 s))
          (if (nth 5 s) (progn (vl-catch-all-apply 'vl-cmdf (list "_.ATTSYNC" "_N" name)) (ihs:cmd-fin)))))))
  (if (and (tblsearch "BLOCK" name) (setq s (ihs:simb name)) (nth 5 s))
    (progn
      (setq tags (ihs:blk-tags name))
      ;; también si un atributo cambió de lugar en esta versión (p. ej. la clave de B.A.N. encimada)
      (if (or (vl-some '(lambda (a) (not (member (strcase (car a)) tags))) (nth 5 s))
              (ihs:blk-att-movido name (nth 5 s)))
        (progn
          (ihs:mkblock name (nth 4 s) (nth 5 s))
          ;; los bloques ya insertados reciben los atributos nuevos (conservan sus valores)
          (vl-catch-all-apply 'vl-cmdf (list "_.ATTSYNC" "_N" name))
          (ihs:cmd-fin)))))
  (ihs:defblk name))

(defun ihs:defblk (name / s)
  (cond
    ((tblsearch "BLOCK" name) name)
    ((setq s (ihs:simb name)) (ihs:mkblock name (nth 4 s) (nth 5 s)))
    ((wcmatch name "IHS_REG*") (ihs:blk-registro name))
    (T nil)))

;;; capa bloqueada: no deja escribir atributos ni datos (los símbolos salían con LAV-01 por omisión)
(defun ihs:capa-lock-p (lay / o)
  (setq o (vl-catch-all-apply 'vla-item (list (vla-get-layers (ihs:doc)) lay)))
  (and (not (vl-catch-all-error-p o)) (= (vla-get-lock o) :vlax-true) o))
(defun ihs:capa-desbloquear (lay / o)
  (if (setq o (ihs:capa-lock-p lay))
    (progn
      (vla-put-lock o :vlax-false)
      (princ (strcat "
La capa " lay " estaba bloqueada y no dejaba poner los datos del símbolo: se desbloqueó."))
      T)))

;;; Atributos
(defun ihs:setatts (obj alist / v e a ed)
  (if (= (type obj) 'ENAME) (setq obj (vlax-ename->vla-object obj)))
  (ihs:capa-desbloquear (vla-get-layer obj))
  (if (setq v (cdr (assoc "_BOM" alist))) (ihs:bom-put (vlax-vla-object->ename obj) v))
  (if (= (vla-get-hasattributes obj) :vlax-true)
    (foreach a (vlax-invoke obj 'GetAttributes)
      (if (setq v (assoc (strcase (vla-get-tagstring a)) alist))
        (vl-catch-all-apply 'vla-put-textstring (list a (cdr v))))))
  ;; respaldo: si algún atributo no tomó su valor (p. ej. insertado con -INSERT anotativo), se escribe con entmod
  (setq e (entnext (vlax-vla-object->ename obj)))
  (while (and e (= (cdr (assoc 0 (setq ed (entget e)))) "ATTRIB"))
    (if (and (setq v (assoc (strcase (cdr (assoc 2 ed))) alist)) (/= (cdr (assoc 1 ed)) (cdr v)))
      (progn (entmod (subst (cons 1 (cdr v)) (assoc 1 ed) ed)) (entupd e)))
    (setq e (entnext e))))
(defun ihs:getatts (obj)
  (if (= (type obj) 'ENAME) (setq obj (vlax-ename->vla-object obj)))
  (if (= (vla-get-hasattributes obj) :vlax-true)
    (mapcar '(lambda (a) (cons (strcase (vla-get-tagstring a)) (vla-get-textstring a)))
            (vlax-invoke obj 'GetAttributes))))

;; ¿la definición del bloque es anotativa?
(defun ihs:blk-def-anot (name / b br)
  (and (setq b (tblobjname "BLOCK" name)) (setq br (cdr (assoc 330 (entget b))))
       (assoc -3 (entget br '("AcadAnnotative")))))

;;; Inserta un bloque (usa la equivalencia a la biblioteca del usuario si existe)
(defun ihs:insertar (name p ang sc lay atts / real obj e0 r)
  (setq real (ihs:bib-equivalente name))
  (if (not (and real (tblsearch "BLOCK" real))) (setq real nil))
  (if (not real) (ihs:defblk-act name))
  ;; anotativo: solo símbolos a escala de papel, en capas IHS del espacio modelo (no registros)
  ;; los bloques con datos (salidas a mueble, bombas, montantes) van siempre con inserto normal: en AutoCAD 2027
  ;; el -INSERT anotativo dejaba una copia en capa 0 con los valores por omisión (LAV-01)
  ;; si la definición del bloque ya es anotativa, AutoCAD multiplica la escala por la de anotación:
  ;; se inserta a escala 1 (su geometría está en mm de papel), como lo hace el -INSERT anotativo
  (if (and atts (equal sc (ihs:fe) 1e-9) (ihs:blk-def-anot (if real real name)))
    (setq sc 1.0))
  (if (and (ihs:anot-en lay) (equal sc (ihs:fe) 1e-9) (not (wcmatch name "IHS_REG*")) (not atts))
    (progn
      (setq e0 (entlast))
      (setq r (vl-catch-all-apply 'ihs:insertar-anot (list (if real real name) (ihs:3d p) ang)))
      (cond
        ((vl-catch-all-error-p r)
         ;; si el inserto anotativo falla, se borra lo que haya quedado y se inserta normal
         (princ (strcat "\nAviso: el inserto anotativo falló (" (vl-catch-all-error-message r)
                        "); se inserta como bloque normal."))
         (if (and (entlast) (not (eq (entlast) e0)) (= (cdr (assoc 0 (entget (entlast)))) "INSERT"))
           (entdel (entlast))))
        ((= (type r) 'VLA-OBJECT) (setq obj r)))))
  (if (not obj)
    (setq obj (vla-insertblock (ihs:space) (vlax-3d-point (ihs:3d p)) (if real real name)
                               sc sc sc ang)))
  (ihs:capa-desbloquear lay)
  (setq r (vl-catch-all-apply 'vla-put-layer (list obj lay)))
  (if (vl-catch-all-error-p r)
    (princ (strcat "\nAviso: no se pudo poner la capa " lay ": " (vl-catch-all-error-message r))))
  (if atts
    (progn
      (setq r (vl-catch-all-apply 'ihs:setatts (list obj atts)))
      (if (vl-catch-all-error-p r)
        (princ (strcat "\nAviso: no se pudieron escribir los datos de la salida: " (vl-catch-all-error-message r))))))
  (if real
    (progn
      (if (not (tblsearch "APPID" "IHS_SIMB")) (regapp "IHS_SIMB"))
      (entmod (append (entget (vlax-vla-object->ename obj))
                      (list (list -3 (list "IHS_SIMB" (cons 1000 name))))))))
  (vlax-vla-object->ename obj))

;; nombre IHS de un bloque insertado (aunque sea un bloque equivalente del usuario)
(defun ihs:blk-ihs (e / x)
  (setq x (cdr (assoc "IHS_SIMB" (cdr (assoc -3 (entget e '("IHS_SIMB")))))))
  (if x (cdr (assoc 1000 x)) (strcase (cdr (assoc 2 (entget e))))))

;;; ---------------------------------------------------------------------------
;;;  Comando IHSSIMB - insertar símbolos
;;; ---------------------------------------------------------------------------
(defun ihs:pedir-rot (p / a s)
  (initget "Alinear")
  (setq a (getangle p "\nRotación <0> o [Alinear a tubería]: "))
  (cond
    ((= a "Alinear")
     (if (setq s (entsel "\nSeleccione la tubería: "))
       (ihs:angat (car s) (ihs:w p))
       0.0))
    ((numberp a) (+ a (angle '(0 0 0) (getvar "UCSXDIR"))))
    (T (angle '(0 0 0) (getvar "UCSXDIR")))))

;;; montantes (subidas y bajadas): la clave une los niveles en el cálculo (SAF-1 en PB con SAF-1 en N1)
(setq *ihs-bloques-col* '("IHS_SUBE" "IHS_BAJA" "IHS_PASA" "IHS_BAN" "IHS_BAJ" "IHS_BAP"))
(defun ihs:pedir-montante (n / k d v)
  (setq k (strcat "MONT_" n)
        d (ihs:cfg k (cdr (assoc n '(("IHS_BAN" . "BAN-1") ("IHS_BAJ" . "BAJ-1") ("IHS_BAP" . "BAP-1"))))))
  (if (not d) (setq d (ihs:cfg "MONT_IHS_SUBE" "SAF-1")))
  (setq v (strcase (vl-string-trim " " (getstring (strcat "\nClave del montante (SAF-1, SAC-1, SG-1, BAN-1...); + = siguiente ("
                                                         (ihs:clave-sig d) ") <" d ">: ")))))
  (cond ((= v "") (setq v d)) ((= v "+") (setq v (ihs:clave-sig d))))
  (foreach b (if (member n '("IHS_SUBE" "IHS_BAJA" "IHS_PASA")) '("IHS_SUBE" "IHS_BAJA" "IHS_PASA") (list n))
    (ihs:setcfg (strcat "MONT_" b) v))
  v)

(defun c:IHSSIMB (/ n s p ang atts v k e)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq n (ihs:dlg-simb))
  ;; el calentador para el cálculo es la salida a mueble (lleva ID, clave del departamento, altura y capacidad)
  (if (= n "IHS_CALENT")
    (progn
      (initget "Mueble Simbolo")
      (setq k (getkword "\nCalentador [Mueble con ID, clave, altura y capacidad (para el cálculo)/Simbolo solo de dibujo] <Mueble>: "))
      (if (/= k "Simbolo")
        (progn (ihs:mueble-ins (ihs:mueble-abr "CAL")) (setq n nil)))))
  (if n
    (progn
      (setq s (ihs:simb n))
      (princ (strcat "\nInsertando: " (cadr s)))
      (while (setq p (getpoint "\nPunto de inserción <salir>: "))
        (setq ang (ihs:pedir-rot p))
        (setq atts (if (member n *ihs-bloques-bomba*) (ihs:pedir-bombeo n nil) '()))
        (if (member n *ihs-bloques-col*) (setq atts (list (cons "NUM" (ihs:pedir-montante n)))))
        (foreach a (nth 5 s)
          (if (and (not (nth 6 a)) (not (member (car a) *ihs-tags-bomba*)) (/= (car a) "NUM"))
            (progn
              (setq v (getstring T (strcat "\n" (nth 1 a) " <" (ihs:cfg (strcat "ATT_" n "_" (car a)) (nth 2 a)) ">: ")))
              (if (= v "") (setq v (ihs:cfg (strcat "ATT_" n "_" (car a)) (nth 2 a))))
              ;; presión de la toma: un número solo se toma en m.c.a.
              (if (and (= (car a) "PRES") (not (wcmatch (strcase v) "*[A-Z]*")))
                (setq v (strcat v " m.c.a.")))
              (ihs:setcfg (strcat "ATT_" n "_" (car a)) v)
              (setq atts (cons (cons (car a) v) atts)))))
        (ihs:attr-legible (setq e (ihs:insertar n (ihs:w p) ang (ihs:fe) (ihs:simb-capa n) atts)))
        ;; coladera pluvial: área que capta, para el cálculo
        (if (member n *ihs-captan*) (ihs:area-put e (ihs:pedir-area)))
        ;; válvula: ¿va en vertical? (IHSREAL la dibuja vista desde arriba)
        (if (member n *ihs-real-valv*) (ihs:vvert-put e (ihs:pedir-vvert))))))
  (ihs:end))

;; atributos visibles que quedaron de cabeza (símbolo girado entre 90° y 270°): se giran 180° en su lugar,
;; sin cambiar la flecha ni la geometría del símbolo
(defun ihs:attr-legible (e / o a r c1 c2 mn mx)
  (if (and e (setq o (vlax-ename->vla-object e)) (= (vla-get-hasattributes o) :vlax-true))
    (foreach a (vlax-invoke o 'GetAttributes)
      (setq r (rem (+ (vla-get-rotation a) (* 4 pi)) (* 2 pi)))
      (if (and (= (vla-get-invisible a) :vlax-false) (/= (vla-get-textstring a) "")
               (> r (+ (/ pi 2) 1e-6)) (<= r (+ (* 1.5 pi) 1e-6)))
        (progn
          (vla-getboundingbox a 'mn 'mx)
          (setq c1 (ihs:mid (vlax-safearray->list mn) (vlax-safearray->list mx)))
          (vla-put-rotation a (+ r pi))
          (vla-getboundingbox a 'mn 'mx)
          (setq c2 (ihs:mid (vlax-safearray->list mn) (vlax-safearray->list mx)))
          (vla-move a (vlax-3d-point c2) (vlax-3d-point c1))))))
  e)

;;; ---------------------------------------------------------------------------
;;;  EQUIPOS DE BOMBEO: potencia, número de bombas, arreglo y reserva
;;;  El atributo visible EQUIPO dice, por ejemplo: 2 BOMBAS 3/4 HP EN PARALELO + 1 DE RESERVA
;;; ---------------------------------------------------------------------------
(setq *ihs-bloques-bomba* '("IHS_BOMBA" "IHS_HIDRO" "IHS_CIST" "IHS_CARCAMO" "IHS_BOMBACI"))
(setq *ihs-tags-bomba* '("EQUIPO" "HP" "HSUCC" "NBOMBAS" "ARREGLO" "RESERVA"))

;; "3/4" -> "3/4 HP"
(defun ihs:hp-txt (s)
  (setq s (strcase (vl-string-trim " " s)))
  (if (or (= s "") (wcmatch s "*HP*,*KW*")) s (strcat s " HP")))

(defun ihs:equipo-txt (hp nb arr res)
  (strcat (if (> nb 1)
            (strcat (itoa nb) " BOMBAS " hp (if (= arr 2) " EN SERIE" " EN PARALELO"))
            (strcat "BOMBA " hp))
          (if (> res 0) (strcat " + " (itoa res) " DE RESERVA") "")))

;; valor actual: del bloque (def), si no lo último capturado, si no el de fábrica
(defun ihs:bdef (n def tag d / v)
  (setq v (cdr (assoc tag def)))
  (if (and v (/= v "")) v (ihs:cfg (strcat "ATT_" n "_" tag) d)))

;; datos de control y tipo de la bomba (XDATA IHS_BOM): «CTRL=VV;PAJ=30;TIPO=SUM;FASES=1;AGUA=NEGRAS;SAR=250»
(defun ihs:bom-put (e s)
  (if (not (tblsearch "APPID" "IHS_BOM")) (regapp "IHS_BOM"))
  (if (and e s)
    (entmod (append (entget e) (list (list -3 (list "IHS_BOM" (cons 1000 s))))))))
(defun ihs:bom-get (e / x)
  (setq x (cdr (assoc "IHS_BOM" (cdr (assoc -3 (entget e '("IHS_BOM")))))))
  (if x (cdr (assoc 1000 x))))
;; valor de una clave del texto IHS_BOM, o d
(defun ihs:bom-val (s k d / r)
  (foreach x (ihs:str2lst (cond (s) ("")) ";")
    (if (= (strcase (car (ihs:str2lst x "="))) k)
      (setq r (cadr (ihs:str2lst x "=")))))
  (if (and r (/= r "")) r d))
;; cambia (o agrega) una clave del texto IHS_BOM
(defun ihs:bom-cambiar (s k v / l r hay)
  (foreach x (ihs:str2lst (cond (s) ("")) ";")
    (if (/= x "")
      (if (= (strcase (car (ihs:str2lst x "="))) k)
        (setq r (cons (strcat k "=" v) r) hay T)
        (setq r (cons x r)))))
  (if (not hay) (setq r (cons (strcat k "=" v) r)))
  (ihs:join (reverse r) ";"))
;; «NEGRAS» -> «Negras»
(defun ihs:cap1 (s) (if (> (strlen s) 0) (strcat (substr s 1 1) (strcase (substr s 2) T)) s))
;; texto que se agrega al rótulo del equipo según el control
(defun ihs:bom-txt (s / c)
  (setq c (ihs:bom-val s "CTRL" "AP"))
  (strcat (cond ((= c "VV") " · PRESION CONSTANTE (VARIADOR)")
                ((= c "EASY") " · CONTROL ELECTRONICO")
                (T ""))
          (if (= (ihs:bom-val s "TIPO" "SUP") "SUM") " · SUMERGIBLE" "")
          (if (/= (ihs:bom-val s "SAR" "0") "0") (strcat " · ESTACION SAR " (ihs:bom-val s "SAR" "")) "")))

;; control, tipo y fases (bombas de agua potable) o agua y estación prefabricada (cárcamo)
(defun ihs:pedir-bom (n def / d k c paj ti fa ag sr sel)
  (setq d (cond ((cdr (assoc "_BOM" def))) ((ihs:cfg (strcat "BOM_" n) nil)) ("")))
  (cond
    ((= n "IHS_CARCAMO")
     (setq ag (ihs:bom-val d "AGUA" "NEGRAS"))
     (initget "Negras Grises Claras Trituradora")
     (setq k (getkword (strcat "\nAgua que recibe [Negras (con WC)/Grises/Claras (pluvial, achique)/Trituradora (WC, impulsión delgada)] <"
                               (ihs:cap1 ag) ">: ")))
     (if k (setq ag (strcase k)))
     (setq sr (ihs:bom-val d "SAR" "0"))
     (initget "Obra SAR40 SAR250 SAR550")
     (setq k (getkword (strcat "\nCárcamo [Obra (concreto o block)/SAR40/SAR250/SAR550 (estación prefabricada Pedrollo)] <"
                               (if (= sr "0") "Obra" (strcat "SAR" sr)) ">: ")))
     (if k (setq sr (if (= k "Obra") "0" (substr k 4))))
     ;; se conservan las demás claves (ROT del rótulo MText, SEL de la bomba escogida)
     (setq d (ihs:bom-cambiar (ihs:bom-cambiar d "AGUA" ag) "SAR" sr)))
    ((member n '("IHS_BOMBA" "IHS_HIDRO" "IHS_CIST"))
     (setq c (ihs:bom-val d "CTRL" "AP"))
     (initget "Hidroneumatico Easy Variador")
     (setq k (getkword (strcat "\nControl [Hidroneumatico (presóstato y tanque)/Easy (control electrónico de presión)/Variador (presión constante)] <"
                               (cond ((= c "VV") "Variador") ((= c "EASY") "Easy") (T "Hidroneumatico")) ">: ")))
     (if k (setq c (cond ((= k "Variador") "VV") ((= k "Easy") "EASY") (T "AP"))))
     (setq paj (ihs:bom-val d "PAJ" "0"))
     (if (= c "VV")
       (progn
         (setq k (getreal (strcat "\nPresión de ajuste en la descarga, m.c.a. (0 = la que pide el cálculo) <" paj ">: ")))
         (if k (setq paj (rtos k 2 1)))))
     (setq ti (ihs:bom-val d "TIPO" "SUP"))
     (initget "SUPerficie SUMergible")
     (setq k (getkword (strcat "\nBomba [SUPerficie/SUMergible (pozo o cisterna)] <" (if (= ti "SUM") "SUMergible" "SUPerficie") ">: ")))
     (if k (setq ti (if (= (strcase k) "SUMERGIBLE") "SUM" "SUP")))
     (setq fa (ihs:bom-val d "FASES" "0"))
     (initget "Cualquiera Monofasica")
     (setq k (getkword (strcat "\nAlimentación [Cualquiera/Monofasica (solo bombas de 1 fase)] <" (if (= fa "1") "Monofasica" "Cualquiera") ">: ")))
     (if k (setq fa (if (= k "Monofasica") "1" "0")))
     (setq d (ihs:bom-cambiar (ihs:bom-cambiar (ihs:bom-cambiar (ihs:bom-cambiar d "CTRL" c) "PAJ" paj) "TIPO" ti) "FASES" fa))
     ;; bomba del proyecto: la que se escoja de la lista al calcular, o un modelo específico (el cliente la pide)
     (setq sel (ihs:bom-val d "SEL" nil))
     (setq k (getstring T (strcat "\nBomba del proyecto: escriba el modelo (p. ej. ESYBOX, CP 620) o L = escoger de la lista al calcular <"
                                  (if sel sel "L") ">: ")))
     (setq k (vl-string-trim " " k))
     (cond ((= k "") nil)
           ((member (strcase k) '("L" "LISTA")) (setq d (ihs:bom-cambiar d "SEL" "")))
           (T (setq d (ihs:bom-cambiar d "SEL" (strcase k)))
              (princ (strcat "\nAl calcular se usará la " (strcase k) " aunque no sea de las más ajustadas (si no cumple, se avisa)."))))))
  ;; para la siguiente bomba se recuerdan los datos, no el rótulo ni el modelo
  (if (/= d "") (ihs:setcfg (strcat "BOM_" n) (ihs:bom-cambiar (ihs:bom-cambiar d "ROT" "") "SEL" "")))
  d)

;; pregunta los datos de bombeo y devuelve los atributos (TAG . valor); ("_BOM" . texto) va a XDATA IHS_BOM
(defun ihs:pedir-bombeo (n def / hp nb arr res hs v k bom)
  (setq hp (ihs:bdef n def "HP" (if (= n "IHS_BOMBACI") "10 HP" "1/2 HP")))
  (setq v (getstring T (strcat "\nPotencia de cada bomba <" hp ">: ")))
  (setq hp (ihs:hp-txt (if (= v "") hp v)))
  (initget 6)
  (setq nb (getint (strcat "\nNúmero de bombas en operación <" (ihs:bdef n def "NBOMBAS" "1") ">: ")))
  (if (not nb) (setq nb (max 1 (atoi (ihs:bdef n def "NBOMBAS" "1")))))
  (setq arr 0)
  (if (> nb 1)
    (progn
      (initget "Paralelo Serie")
      (setq k (getkword (strcat "\nArreglo de las bombas [Paralelo/Serie] <"
                                (if (= (ihs:bdef n def "ARREGLO" "1") "2") "Serie" "Paralelo") ">: ")))
      (if (not k) (setq k (if (= (ihs:bdef n def "ARREGLO" "1") "2") "Serie" "Paralelo")))
      (setq arr (if (= k "Serie") 2 1))))
  (initget 4)
  (setq res (getint (strcat "\nBombas de reserva <" (ihs:bdef n def "RESERVA" "0") ">: ")))
  (if (not res) (setq res (atoi (ihs:bdef n def "RESERVA" "0"))))
  (setq hs (getreal (strcat "\nSucción: desnivel + pérdidas en m (en pozo, incluya el nivel dinámico) <"
                            (ihs:bdef n def "HSUCC" "2.0") ">: ")))
  (if (not hs) (setq hs (atof (ihs:bdef n def "HSUCC" "2.0"))))
  (setq bom (ihs:pedir-bom n def))
  (setq v (list (cons "HP" hp) (cons "NBOMBAS" (itoa nb)) (cons "ARREGLO" (itoa arr))
                (cons "RESERVA" (itoa res)) (cons "HSUCC" (rtos hs 2 2))))
  (foreach x v (ihs:setcfg (strcat "ATT_" n "_" (car x)) (cdr x)))
  (append (list (cons "EQUIPO" (ihs:equipo-txt hp nb arr res))) v
          (if (/= bom "") (list (cons "_BOM" bom)))))

;;; IHSBOMBA - cambia los datos de bombeo de un símbolo ya insertado
(defun c:IHSBOMBA (/ s e n o)
  (ihs:start '())
  (while (setq s (entsel "\nSeleccione bomba, hidroneumático, cisterna, cárcamo o bomba contra incendio <salir>: "))
    (setq e (car s) n (ihs:blk-ihs e))
    (if (member n *ihs-bloques-bomba*)
      (progn
        (if (and (not (assoc "EQUIPO" (ihs:getatts e))) (= (strcase (cdr (assoc 2 (entget e)))) n))
          (ihs:defblk-act n))
        (setq o (vlax-ename->vla-object e))
        (ihs:setatts o (ihs:pedir-bombeo n (append (ihs:getatts e) (list (cons "_BOM" (ihs:bom-get e))))))
        (princ (strcat "\n" (cond ((cdr (assoc "EQUIPO" (ihs:getatts e))))
                                   ("Su bloque no tiene el atributo EQUIPO: los datos quedaron para el cálculo.")))))
      (princ "\nEse símbolo no es un equipo de bombeo IHS.")))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSMUEBLE - salida a mueble con unidades mueble / descarga
;;; ---------------------------------------------------------------------------
(setq *ihs-mueble-h*
  '(("WC" . "0.20") ("WCF" . "0.60") ("LAV" . "0.60") ("REG" . "1.15") ("TINA" . "0.70")
    ("FR" . "0.60") ("LDO" . "0.95") ("LVA" . "1.15") ("LVV" . "0.60") ("MGF" . "1.20")
    ("MG" . "1.20") ("BEB" . "0.80") ("VER" . "0.60") ("LLN" . "0.60") ("COL" . "0.00") ("CAL" . "1.10")
    ("TEQ" . "0.30")))

;; atributos de una salida. tipo: "AF" "AC" "AFAC" "DES"; id: "LAV-01"
(defun ihs:mueble-atts (m h tipo id / pub um af ac)
  (setq pub (= (ihs:cfg "UMC" "PRIV") "PUB"))
  (setq um (if pub (nth 3 m) (nth 2 m)))
  (if (nth 4 m)
    (setq af (* 0.75 um) ac (* 0.75 um))
    (setq af um ac 0.0))
  (list (cons "MUEBLE" id)
        (cons "SAL" (cond ((= (nth 1 m) "CAL") (strcat "E.A.F./S.A.C. h=" h "m"))
                          ((= tipo "DES") (if (> (nth 7 m) 0) (strcat "DESC. " (ihs:dtxt (itoa (nth 7 m)) "PVC")) "DESC."))
                          ((= tipo "AC") (strcat "S.A.C. h=" h "m"))
                          ((= tipo "AFAC") (strcat "S.A.F./S.A.C. h=" h "m"))
                          (T (strcat "S.A.F. h=" h "m"))))
        (cons "ABR" (nth 1 m)) (cons "ID" id) (cons "TIPO" tipo)
        (cons "NOMBRE" (nth 0 m)) (cons "UMAF" (rtos af 2 2)) (cons "UMAC" (rtos ac 2 2))
        (cons "UMT" (rtos um 2 2)) (cons "FLUX" (if (nth 5 m) "SI" "NO"))
        (cons "UD" (itoa (nth 6 m))) (cons "DDES" (itoa (nth 7 m))) (cons "H" (if (= tipo "DES") "0" h))))

;; siguiente identificador libre para el tipo de mueble: LAV-01, LAV-02...
(defun ihs:id-siguiente (abr / ss i a id n mx)
  (setq mx 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq a (ihs:getatts (ssname ss i)) i (1+ i))
        (setq id (cond ((cdr (assoc "ID" a))) ((cdr (assoc "MUEBLE" a))) ("")))
        (if (wcmatch id (strcat abr "-#*"))
          (setq n (atoi (substr id (+ 2 (strlen abr)))) mx (max mx n))))))
  (strcat abr "-" (if (< (1+ mx) 10) "0" "") (itoa (1+ mx))))

(defun ihs:capa-salida (tipo)
  (ihs:capa-extra (cond ((= tipo "AC") "IH-SIMB-AC") ((= tipo "DES") "IS-SIMB") (T "IH-SIMB"))))

;;; datos de equipo de la salida (XDATA IHS_EQ): calentador «DEP 114» / «PASO 16»,
;;; toma para equipo «Q=60;PMIN=10;D=1";DESC=ALBERCA» (Q en l/min). El puente los manda al motor.
;; área de azotea que capta una coladera pluvial (m2), XDATA IHS_AREA
(defun ihs:area-put (e a)
  (if (not (tblsearch "APPID" "IHS_AREA")) (regapp "IHS_AREA"))
  (if (and e a (> a 0))
    (entmod (append (entget e) (list (list -3 (list "IHS_AREA" (cons 1040 a))))))))
(defun ihs:area-get (e / x)
  (setq x (cdr (assoc "IHS_AREA" (cdr (assoc -3 (entget e '("IHS_AREA")))))))
  (if x (cdr (assoc 1040 x))))
;; pide el área: número en m2 o polilíneas cerradas (se suman). Recuerda la última.
(defun ihs:pedir-area (/ a ss i d)
  (setq d (ihs:cfg "AREACP" 50.0))
  (initget 6 "Seleccionar")
  (setq a (getreal (strcat "\nÁrea de azotea que capta esta coladera en m2 o [Seleccionar polilíneas cerradas] <"
                           (rtos d 2 2) ">: ")))
  (cond
    ((= a "Seleccionar")
     (setq a 0.0)
     (princ "\nSeleccione las polilíneas cerradas del área que drena a esta coladera: ")
     (if (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE,CIRCLE,HATCH"))))
       (progn
         (setq i 0)
         (repeat (sslength ss)
           (setq a (+ a (vla-get-area (vlax-ename->vla-object (ssname ss i)))) i (1+ i)))
         (setq a (/ a (* (ihs:u) (ihs:u))))
         (princ (strcat "\nÁrea: " (rtos a 2 2) " m2.")))
       (setq a d)))
    ((not a) (setq a d)))
  (if (> a 0) (ihs:setcfg "AREACP" a))
  a)

;;; Símbolos pluviales que captan lluvia: llevan área tributaria (xdata IHS_AREA) y entran al cálculo
(setq *ihs-captan* '("IHS_COLPL" "IHS_REJILLA"))

;;; IHSAREA - área que capta cada coladera pluvial o rejilla (para el cálculo pluvial)
(defun c:IHSAREA (/ ss i e l a)
  (ihs:start '())
  (princ "\nSeleccione coladeras pluviales (C.P.) o rejillas: ")
  (if (setq ss (ssget '((0 . "INSERT"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (member (ihs:blk-ihs e) *ihs-captan*) (setq l (cons e l))))
      (if l
        (progn
          (if (= (length l) 1)
            (princ (strcat "\nÁrea actual: " (if (ihs:area-get (car l)) (strcat (rtos (ihs:area-get (car l)) 2 2) " m2")
                                                  "sin capturar (el cálculo toma 50 m2)"))))
          (setq a (ihs:pedir-area))
          (foreach e l (ihs:area-put e a))
          (princ (strcat "\n" (itoa (length l)) " coladera(s) con " (rtos a 2 2) " m2 cada una.")))
        (princ "\nNo seleccionó coladeras pluviales (C.P.) ni rejillas."))))
  (ihs:end))

(defun ihs:eq-put (e s)
  (if (not (tblsearch "APPID" "IHS_EQ")) (regapp "IHS_EQ"))
  (if (and e s (/= s ""))
    (entmod (append (entget e) (list (list -3 (list "IHS_EQ" (cons 1000 s))))))))
(defun ihs:eq-get (e / x)
  (setq x (cdr (assoc "IHS_EQ" (cdr (assoc -3 (entget e '("IHS_EQ")))))))
  (if x (cdr (assoc 1000 x))))

(defun ihs:mueble-abr (abr)
  (car (vl-remove-if-not '(lambda (m) (= (nth 1 m) abr)) *ihs-muebles*)))

;; número con el valor por omisión guardado en la configuración del dibujo
(defun ihs:pedir-num (msg k def / v)
  (initget 6)
  (setq v (getreal (strcat msg " <" (rtos (ihs:cfg k def) 2 2) ">: ")))
  (if (not v) (setq v (ihs:cfg k def)))
  (ihs:setcfg k v)
  v)
(defun ihs:pedir-txt (msg k def / v)
  (setq v (getstring T (strcat msg " <" (ihs:cfg k def) ">: ")))
  (if (= v "") (setq v (ihs:cfg k def)))
  (ihs:setcfg k v)
  v)
(defun ihs:num-txt (x) (rtos x 2 (if (equal x (fix x) 1e-6) 0 1)))

;; pregunta tipo y capacidad del calentador. Devuelve (eq texto-del-rótulo)
(defun ihs:pedir-calentador (/ k v)
  (initget "Paso Deposito")
  (setq k (getkword (strcat "\nTipo de calentador [Paso/Deposito] <" (ihs:cfg "CALTIPO" "Deposito") ">: ")))
  (if (not k) (setq k (ihs:cfg "CALTIPO" "Deposito")))
  (ihs:setcfg "CALTIPO" k)
  (if (= k "Paso")
    (progn
      (setq v (ihs:pedir-num "\nCapacidad del calentador de paso en l/min (6 sencillo, 13 doble, 16 triple)" "CALLMIN" 16.0))
      (list (strcat "PASO " (ihs:num-txt v)) (strcat "PASO " (ihs:num-txt v) " L/MIN")))
    (progn
      (setq v (ihs:pedir-num "\nCapacidad del calentador de depósito en litros (38, 57, 76, 114, 151...)" "CALLT" 114.0))
      (list (strcat "DEP " (ihs:num-txt v)) (strcat "DEP. " (ihs:num-txt v) " L")))))

;; pregunta los datos de la toma para equipo. Devuelve (eq texto-del-rótulo)
(defun ihs:pedir-equipo (/ ds q pm dd)
  (setq ds (strcase (ihs:pedir-txt "\nEquipo (ALBERCA, RIEGO, LAVANDERÍA, CALDERA...)" "TEQDESC" "ALBERCA")))
  (setq q (ihs:pedir-num "\nGasto que pide el equipo en l/min" "TEQQ" 60.0))
  (setq pm (ihs:pedir-num "\nPresión mínima que pide el equipo en m.c.a." "TEQPMIN" 10.0))
  (setq dd (ihs:pedir-txt "\nDiámetro de la toma (como se rotula: 1\", 3/4\", 25 mm)" "TEQD" "1\""))
  (setq ds (vl-string-translate ";=" ",-" ds))
  (list (strcat "Q=" (rtos q 2 2) ";PMIN=" (rtos pm 2 2) ";D=" (vl-string-translate ";=" ",-" dd) ";DESC=" ds)
        (strcat "TOMA P/EQUIPO " ds " %%C" dd " " (ihs:num-txt q) " l/min")))

;; inserta salidas del mueble m (de *ihs-muebles*) hasta que el usuario sale
(defun ihs:mueble-ins (m / tipo k h p ang id nuevo s a eq e sinac)
  (setq sinac (not (nth 4 m)))
  (cond
    ((= (nth 1 m) "COL") (setq tipo "DES"))
    ((= (nth 1 m) "CAL")
     (setq tipo "AF" eq (ihs:pedir-calentador))
     (princ "\nCalentador: es un solo símbolo. Llegue a él con la tubería de A.F. y salga del mismo punto con la de A.C."))
    ((= (nth 1 m) "TEQ")
     (setq eq (ihs:pedir-equipo))
     (initget "Fria Caliente Ambas")
     (setq k (getkword (strcat "\nAgua de la toma [Fria/Caliente/Ambas] <" (ihs:cfg "TEQSAL" "Fria") ">: ")))
     (if (not k) (setq k (ihs:cfg "TEQSAL" "Fria")))
     (ihs:setcfg "TEQSAL" k)
     (setq tipo (cdr (assoc k '(("Fria" . "AF") ("Caliente" . "AC") ("Ambas" . "AFAC"))))))
    ((and sinac (= (nth 6 m) 0))          ; sin caliente ni desagüe (llave de nariz): agua fría directo
     (setq tipo "AF"))
    (sinac                                 ; sin agua caliente: solo fría o desagüe
     (initget "Fria Desague")
     (setq k (getkword (strcat "\nSalida [Fria/Desague] <" (ihs:cfg "ULTSAL2" "Fria") ">: ")))
     (if (not k) (setq k (ihs:cfg "ULTSAL2" "Fria")))
     (ihs:setcfg "ULTSAL2" k)
     (setq tipo (if (= k "Desague") "DES" "AF")))
    (T
     (initget "Fria Caliente Ambas Desague")
     (setq k (getkword (strcat "\nSalida [Fria/Caliente/Ambas (fría y caliente en un símbolo)/Desague] <"
                               (ihs:cfg "ULTSAL" "Fria") ">: ")))
     (if (not k) (setq k (ihs:cfg "ULTSAL" "Fria")))
     (ihs:setcfg "ULTSAL" k)
     (setq tipo (cdr (assoc k '(("Fria" . "AF") ("Caliente" . "AC") ("Ambas" . "AFAC") ("Desague" . "DES")))))))
  (setq h "0")
  (if (/= tipo "DES")
    (progn
      (setq h (getstring (strcat "\nAltura de la salida sobre N.P.T. en m <"
                                 (cond ((cdr (assoc (nth 1 m) *ihs-mueble-h*))) ("0.60")) ">: ")))
      (if (= h "") (setq h (cond ((cdr (assoc (nth 1 m) *ihs-mueble-h*))) ("0.60"))))))
  (if (not (member (nth 1 m) '("CAL" "TEQ")))
    (princ (strcat "\n" (nth 0 m) ": UM privado=" (itoa (nth 2 m)) " público=" (itoa (nth 3 m))
                   "  UD=" (itoa (nth 6 m)) "  desagüe Ø" (itoa (nth 7 m)) " mm")))
  (princ "\nPara la otra salida de un mueble ya colocado (agua caliente o desagüe) use la opción Igual.")
  (setq nuevo T)
  (while (progn
           (if nuevo (setq id (ihs:id-siguiente (nth 1 m))))
           (initget "Igual")
           (setq p (getpoint (strcat "\nPunto de la salida " id " o [Igual a otra salida] <salir>: "))))
    (if (= p "Igual")
      (if (and (setq s (entsel "\nSeleccione la salida del mismo mueble: "))
               (= (ihs:blk-ihs (car s)) "IHS_SAM")
               (setq a (cdr (assoc "ID" (ihs:getatts (car s)))))
               (/= a ""))
        (progn (setq id a nuevo nil) (princ (strcat "\nLa siguiente salida será del mueble " id ".")))
        (princ "\nEsa no es una salida IHS con identificador."))
      (progn
        (setq ang (angle '(0 0 0) (getvar "UCSXDIR")))
        (setq a (ihs:mueble-atts m h tipo id))
        (if (and eq (/= tipo "DES"))
          (setq a (subst (cons "SAL" (if (= (nth 1 m) "CAL")
                                       (strcat (cadr eq) " - " (cdr (assoc "SAL" a)))
                                       (strcat (cadr eq) " h=" h "m")))
                         (assoc "SAL" a) a)))
        (setq e (ihs:insertar "IHS_SAM" (ihs:w p) ang (ihs:fe) (ihs:capa-salida tipo) a))
        (if eq (ihs:eq-put e (car eq)))
        (setq nuevo T)))))

(defun c:IHSMUEBLE (/ m)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (if (setq m (ihs:dlg-mueble)) (ihs:mueble-ins m))
  (ihs:end))

;;; IHSEQUIPO - datos de calentador (paso / depósito) o de toma para equipo en salidas ya colocadas
;;; (p. ej. calentadores dibujados antes de la v1.5, que el cálculo toma como depósito de 100 L)
(defun c:IHSEQUIPO (/ ss i e a ab cal teq eq h n)
  (ihs:start '())
  (princ "\nSeleccione las salidas de calentador o de toma para equipo (puede ser una ventana con todo el plano): ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (= (ihs:blk-ihs e) "IHS_SAM")
          (progn
            (setq ab (strcase (cond ((cdr (assoc "ABR" (ihs:getatts e)))) (""))))
            (cond ((= ab "CAL") (setq cal (cons e cal)))
                  ((= ab "TEQ") (setq teq (cons e teq)))))))))
  (setq n 0)
  (if cal
    (progn
      (princ (strcat "\n" (itoa (length cal)) " calentador(es) seleccionado(s); se les pondrán los mismos datos."))
      (setq eq (ihs:pedir-calentador))
      (foreach e cal
        (setq h (cond ((cdr (assoc "H" (ihs:getatts e)))) ("1.10")))
        (ihs:setatts (vlax-ename->vla-object e) (list (cons "SAL" (strcat (cadr eq) " - E.A.F./S.A.C. h=" h "m"))))
        (ihs:eq-put e (car eq))
        (setq n (1+ n)))))
  (if teq
    (progn
      (princ (strcat "\n" (itoa (length teq)) " toma(s) para equipo seleccionada(s); se les pondrán los mismos datos."))
      (setq eq (ihs:pedir-equipo))
      (foreach e teq
        (setq h (cond ((cdr (assoc "H" (ihs:getatts e)))) ("0.30")))
        (ihs:setatts (vlax-ename->vla-object e) (list (cons "SAL" (strcat (cadr eq) " h=" h "m"))))
        (ihs:eq-put e (car eq))
        (setq n (1+ n)))))
  (princ (if (> n 0)
           (strcat "\n" (itoa n) " salida(s) actualizada(s). Vuelva a calcular para que la memoria las tome.")
           "\nNo se seleccionó ninguna salida de calentador (CAL) ni de toma para equipo (TEQ)."))
  (ihs:end))

;;; IHSMONTANTE - cambia la clave de uno o varios montantes (S.T., B.T., P.T., B.A.N., B.A.J., B.A.P.)
(defun c:IHSMONTANTE (/ ss i e l v d n)
  (ihs:start '())
  (princ "\nSeleccione los montantes (subidas, bajadas, pasa tubería) a los que les cambia la clave: ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (member (ihs:blk-ihs e) *ihs-bloques-col*) (assoc "NUM" (ihs:getatts e)))
          (setq l (cons e l))))
      ;; bloques IHS de versiones anteriores: se acomoda la clave (p. ej. B.A.N. con la clave encimada)
      (setq v nil)
      (foreach x l
        (setq n (strcase (cdr (assoc 2 (entget x)))))
        (if (and (member n *ihs-bloques-col*) (not (member n v)))
          (progn (setq v (cons n v)) (ihs:defblk-act n))))
      (setq v nil)
      (if (not l)
        (princ "\nNo seleccionó montantes IHS con clave (atributo NUM).")
        (progn
          (setq d (cdr (assoc "NUM" (ihs:getatts (car l)))))
          (princ (strcat "\n" (itoa (length l)) " montante(s). Clave actual del primero: " d))
          (setq v (strcase (vl-string-trim " " (getstring (strcat "\nClave nueva (SAF-2, BAN-3...); + = siguiente ("
                                                                 (ihs:clave-sig d) ") <" d ">: ")))))
          (cond ((= v "") (setq v d)) ((= v "+") (setq v (ihs:clave-sig d))))
          (setq n 0)
          (foreach e l
            (ihs:setatts (vlax-ename->vla-object e) (list (cons "NUM" v)))
            (setq n (1+ n)))
          (foreach b (list (ihs:blk-ihs (car l))) (ihs:setcfg (strcat "MONT_" b) v))
          (princ (strcat "\n" (itoa n) " montante(s) con la clave " v ". En el cálculo se unen los niveles con la misma clave."))))))
  (ihs:end))

(defun c:IHSAPARATO (/ a cn p)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (if (setq a (ihs:dlg-aparato))
    (progn
      (setq cn (nth 2 a))
      (if (<= cn 0.0)
        (setq cn (getreal "\nConsumo del aparato en m3/h de Gas L.P.: ")))
      (if (and cn (> cn 0))
        (while (setq p (getpoint "\nPunto del aparato <salir>: "))
          (ihs:insertar "IHS_APGAS" (ihs:w p) (ihs:pedir-rot p) (ihs:fe) (ihs:capa-extra "IG-SIMB")
                        (list (cons "APA" (nth 1 a)) (cons "CONS" (rtos cn 2 4)) (cons "DESC" (nth 0 a))))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSNIV - niveles
;;; ---------------------------------------------------------------------------
(defun c:IHSNIV (/ tp pf v p blk)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Planta Corte")
  (setq blk (if (= "Corte" (getkword "\nSímbolo de nivel [Planta/Corte] <Planta>: ")) "IHS_NIVC" "IHS_NIV"))
  (initget "NPT NA NLA NT NSL NIL Otro")
  (setq tp (getkword (strcat "\nTipo [NPT/NA arrastre/NLA lecho alto/NT terreno/NSL/NIL/Otro] <"
                             (ihs:cfg "NIVTIPO" "NPT") ">: ")))
  (if (not tp) (setq tp (ihs:cfg "NIVTIPO" "NPT")))
  (ihs:setcfg "NIVTIPO" tp)
  (setq pf (cond ((= tp "NPT") "N.P.T.") ((= tp "NA") "N.A.") ((= tp "NLA") "N.L.A.")
                 ((= tp "NT") "N.T.") ((= tp "NSL") "N.S.L.") ((= tp "NIL") "N.I.L.")
                 (T (getstring "\nPrefijo del nivel: "))))
  (while (setq p (getpoint "\nUbicación del nivel <salir>: "))
    (if (setq v (getreal (strcat "\nValor del nivel (m) <" (rtos (ihs:cfg "ULTNIV" 0.0) 2 2) ">: ")))
      (ihs:setcfg "ULTNIV" v)
      (setq v (ihs:cfg "ULTNIV" 0.0)))
    (ihs:insertar blk (ihs:w p) (angle '(0 0 0) (getvar "UCSXDIR")) (ihs:fe) (ihs:capa-extra "I-NIVELES")
                  (list (cons "NIV" (strcat pf " " (ihs:nivstr v))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSREG - registros sanitarios (tamaño automático según profundidad)
;;;  0.40x0.60 hasta 1.00 m; 0.50x0.70 de 1.01 a 1.50; 0.60x0.80 de 1.51 a 1.80;
;;;  más de 1.80 m: pozo de visita.
;;; ---------------------------------------------------------------------------
;; medida interior (ancho largo) en cm del nombre de bloque IHS_REG40X60_C
(defun ihs:reg-med (name / m)
  (setq m (car (ihs:str2lst (substr name 8) "_")))
  (mapcar 'atoi (ihs:str2lst m "X")))
(defun ihs:reg-tipo (name) (substr name (strlen name)))
;; «40x60», «40 X 60», «0.40x0.60» -> "40X60" (cm, enteros); nil si no se entiende
(defun ihs:reg-medtxt (s / l)
  (setq l (vl-remove "" (ihs:str2lst (strcase (ihs:subst-all "" " " (ihs:subst-all "X" "*" s))) "X")))
  (if (and (= (length l) 2) (> (atof (car l)) 0) (> (atof (cadr l)) 0))
    (progn
      (setq l (mapcar '(lambda (x) (if (< (atof x) 5.0) (* 100.0 (atof x)) (atof x))) l))
      (strcat (itoa (fix (+ (car l) 0.5))) "X" (itoa (fix (+ (cadr l) 0.5)))))))
;; «40X60» -> «0.40 x 0.60 m»
(defun ihs:reg-medm (med / l)
  (setq l (mapcar 'atoi (ihs:str2lst med "X")))
  (strcat (rtos (/ (car l) 100.0) 2 2) " x " (rtos (/ (cadr l) 100.0) 2 2) " m"))

(defun ihs:blk-registro (name / w l tipo e)
  ;; nombre IHS_REG40X60_C  (medida interior en cm, cualquier tamaño; C = ciego, K = con coladera)
  (setq w (ihs:reg-med name)
        l (/ (cadr w) 100.0) w (/ (car w) 100.0)
        tipo (ihs:reg-tipo name)
        e 0.12)
  (entmake (list '(0 . "BLOCK") (cons 2 name) '(70 . 0) '(10 0.0 0.0 0.0)))
  (ihs:blk-ent (list 'R (- (/ w 2)) (- (/ l 2)) (/ w 2) (/ l 2)))
  (ihs:blk-ent (list 'R (- (+ (/ w 2) e)) (- (+ (/ l 2) e)) (+ (/ w 2) e) (+ (/ l 2) e)))
  (ihs:blk-ent (list 'L 0 (- (/ l 2)) 0 (/ l 2)))
  (if (= tipo "K")
    (progn (ihs:blk-ent (list 'C 0 0 0.08)) (ihs:blk-ent (list 'L -0.08 0 0.08 0)))
    (progn (ihs:blk-ent (list 'L (- (/ w 2)) (- (/ l 2)) (/ w 2) (/ l 2)))))
  (entmake '((0 . "ENDBLK")))
  name)

(defun c:IHSREG (/ tp p ang nt na prof med nm num q ed e lbl lay s x)
  (ihs:start '())
  (setq lay (ihs:capa-extra "IS-REG"))
  (initget "CIego COladera")
  (setq tp (if (= "COLADERA" (strcase (cond ((getkword "\nTipo de registro [CIego/COladera] <CIego>: ")) ("")))) "K" "C"))
  (while (setq p (getpoint "\nCentro del registro <salir>: "))
    (setq ang (ihs:pedir-rot p))
    (if (setq nt (getreal (strcat "\nNivel de tapa N.T. (m) <" (rtos (ihs:cfg "REGNT" 0.0) 2 2) ">: ")))
      (ihs:setcfg "REGNT" nt) (setq nt (ihs:cfg "REGNT" 0.0)))
    (if (setq na (getreal (strcat "\nNivel de arrastre/plantilla N.A. (m) <" (rtos (- nt 0.45) 2 2) ">: ")))
      nil (setq na (- nt 0.45)))
    (setq prof (- nt na))
    (setq med (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80")))
    (if (> prof 1.8) (alert (strcat "Profundidad " (rtos prof 2 2) " m > 1.80 m:\nse recomienda POZO DE VISITA.")))
    ;; medida interior: la sugerida por profundidad, o la que escriba el usuario (cm o m)
    (setq s (getstring (strcat "\nMedida interior ancho x largo en cm (p. ej. 60x80) <"
                               (vl-string-subst "x" "X" med) ">: ")))
    (cond ((= s "") nil)
          ((setq x (ihs:reg-medtxt s)) (setq med x))
          (T (princ (strcat "\nNo entendí la medida; se usa " (vl-string-subst "x" "X" med) "."))))
    (setq num (1+ (ihs:cfg "REGNUM" 0)))
    (ihs:setcfg "REGNUM" num)
    (setq nm (strcat "IHS_REG" med "_" tp))
    (setq e (ihs:insertar nm (ihs:w p) ang (ihs:u) lay nil))
    (setq ed (entget e))
    (entmod (append ed (list (list -3 (list "IHS_REG" (cons 1000 (strcat "R-" (itoa num)))
                                          (cons 1040 nt) (cons 1040 na) (cons 1000 med))))))
    (setq lbl (strcat "R-" (itoa num) "\\P"
                      (ihs:reg-medm med) " (interior)"
                      (if (= tp "K") " c/coladera" "")
                      "\\PN.T. " (ihs:nivstr nt) "\\PN.A. " (ihs:nivstr na)))
    (if (setq q (getpoint p "\nPosición de la etiqueta <junto al registro>: "))
      (progn (ihs:ln (ihs:w p) (ihs:w q) lay)
             (ihs:mtxt (ihs:w q) (* 0.9 (ihs:txh)) 0.0 lbl lay))
      (ihs:mtxt (polar (ihs:w p) 0.0 (* 0.6 (ihs:u))) (* 0.9 (ihs:txh)) 0.0 lbl lay)))
  (ihs:end))

;;; ---- 40_calculos.lsp ----
;;; ===========================================================================
;;;  CÁLCULOS: HIDRÁULICO (HUNTER), SANITARIO (UD), PLUVIAL, GAS L.P. (POLE)
;;;  y utilería para dibujar tablas
;;; ===========================================================================

;;; Dibuja una tabla. cols = ((encabezado ancho-mm just) ...), rows = ((celda ...) ...)
;;; p0 = esquina superior izquierda. Devuelve la esquina inferior izquierda.
(defun ihs:tabla (p0 tit cols rows / fe rh th tw x0 y lay x txh fila)
  (setq fe (ihs:fe) rh (* 6.0 fe) th (* 8.0 fe) txh (* 0.9 (ihs:txh))
        lay (ihs:capa-extra "I-TABLAS")
        tw (* fe (apply '+ (mapcar 'cadr cols)))
        x0 (car p0) y (cadr p0))
  (if tit
    (progn
      (ihs:rect (list x0 y) (list (+ x0 tw) (- y th)) lay)
      (ihs:txt (list (+ x0 (/ tw 2.0)) (- y (/ th 2.0))) (* 1.15 (ihs:txh)) 0.0 tit lay "MC")
      (setq y (- y th))))
  (setq fila
    (lambda (cells hdr / x c j)
      (ihs:rect (list x0 y) (list (+ x0 tw) (- y rh)) lay)
      (setq x x0)
      (foreach c cols
        (if (> x x0) (ihs:ln (list x y) (list x (- y rh)) lay))
        (setq j (if hdr "MC" (caddr c)))
        (if (and (car cells) (/= (car cells) ""))
          (ihs:txt (list (cond ((= j "ML") (+ x fe)) ((= j "MR") (- (+ x (* fe (cadr c))) fe))
                               (T (+ x (/ (* fe (cadr c)) 2.0))))
                         (- y (/ rh 2.0)))
                   txh 0.0 (car cells) lay j))
        (setq x (+ x (* fe (cadr c))) cells (cdr cells)))
      (setq y (- y rh))))
  (fila (mapcar 'car cols) T)
  (foreach r rows (fila r nil))
  (list x0 y))

(defun ihs:pedir-tabla (/ p)
  (initget "No")
  (setq p (getpoint "\nEsquina superior izquierda para insertar la tabla [No] <No>: "))
  (if (listp p) (if p (ihs:w p)) nil))

;;; Asigna diámetro a tuberías seleccionadas
(defun ihs:asignar-diam (dia / ss i e d n)
  (initget "Si No")
  (if (= "Si" (getkword (strcat "\n¿Asignar Ø" dia " mm a tuberías? [Si/No] <No>: ")))
    (progn
      (princ "\nSeleccione las tuberías IHS: ")
      (if (setq ss (ssget '((-3 ("IHS")))))
        (progn
          (setq i 0 n 0)
          (repeat (sslength ss)
            (setq e (ssname ss i) i (1+ i))
            (if (setq d (ihs:getdata e))
              (progn (ihs:setdata e (nth 0 d) (nth 1 d) dia (nth 3 d) (nth 4 d)) (setq n (1+ n)))))
          (ihs:actualizar-etq T)
          (princ (strcat "\n" (itoa n) " tubería(s) actualizada(s)")))))))

;;; Selecciona salidas a mueble (bloques con atributo UMT)
(defun ihs:sel-salidas (/ ss i o r a)
  (princ "\nSeleccione las salidas a mueble (y coladeras) que sirve el tramo: ")
  (if (setq ss (ssget '((0 . "INSERT"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq o (vlax-ename->vla-object (ssname ss i)) i (1+ i))
        (cond
          ((setq a (ihs:getatts o))
           ;; un mueble con varias salidas (AF, AC, desagüe) comparte ID: se cuenta una vez
           (if (and (assoc "UMT" a)
                    (not (and (cdr (assoc "ID" a)) (/= (cdr (assoc "ID" a)) "")
                              (vl-some '(lambda (b) (= (cdr (assoc "ID" b)) (cdr (assoc "ID" a)))) r))))
             (setq r (cons a r))))
          ((wcmatch (strcase (vla-get-effectivename o)) "IHS_COL")
           (setq r (cons '(("NOMBRE" . "Coladera de piso") ("UMT" . "0") ("UMAF" . "0") ("UMAC" . "0")
                           ("FLUX" . "NO") ("UD" . "3") ("DDES" . "50"))
                         r)))))))
  r)

(defun ihs:att# (a k) (atof (cond ((cdr (assoc k a))) ("0"))))

;; agrupa por nombre de mueble: ((nombre cant suma-valor) ...)
(defun ihs:agrupar (sal k / r x n)
  (foreach a sal
    (setq n (cond ((cdr (assoc "NOMBRE" a))) ("?")))
    (if (setq x (assoc n r))
      (setq r (subst (list n (1+ (cadr x)) (+ (caddr x) (ihs:att# a k))) x r))
      (setq r (cons (list n 1 (ihs:att# a k)) r))))
  (reverse r))

;;; ---------------------------------------------------------------------------
;;;  HIDRÁULICO - método de Hunter (INIFED Tomo II tablas 2.3 y 2.4)
;;; ---------------------------------------------------------------------------
(defun ihs:hunter (um flux / tb prev r)
  (setq tb (if flux *ihs-hunter-fx* *ihs-hunter-tq*))
  (cond
    ((<= um (car (car tb))) (list (cadr (car tb)) (caddr (car tb))))
    ((> um (car (last tb))) (list (* (cadr (last tb)) (/ um (car (last tb)))) (caddr (last tb)) T))
    (T
     (foreach row tb
       (if (and (not r) (>= (car row) um))
         (setq r (list (+ (cadr prev) (* (- (cadr row) (cadr prev)) (/ (- um (car prev)) (float (- (car row) (car prev))))))
                       (caddr row))))
       (setq prev row))
     r)))

(defun ihs:vel (q d) ; q l/s, d mm -> m/s
  (/ (/ q 1000.0) (/ (* pi d d) 4.0e6)))

(defun c:IHSCALCAF (/ sal tipo k um flux res q d v grp msg p rows)
  (ihs:start '())
  (if (setq sal (ihs:sel-salidas))
    (progn
      (initget "Fria Caliente Total")
      (setq tipo (getkword "\nCalcular para [Fria/Caliente/Total] <Total>: "))
      (if (not tipo) (setq tipo "Total"))
      (setq k (cdr (assoc tipo '(("Fria" . "UMAF") ("Caliente" . "UMAC") ("Total" . "UMT")))))
      (setq um 0.0 flux nil)
      (foreach a sal
        (setq um (+ um (ihs:att# a k)))
        (if (= (cdr (assoc "FLUX" a)) "SI") (setq flux T)))
      (if (<= um 0.0)
        (alert "Las salidas seleccionadas no suman unidades mueble.")
        (progn
          (setq res (ihs:hunter um flux) q (car res) d (cadr res) v (ihs:vel q d))
          (setq msg (strcat "CÁLCULO HIDRÁULICO (Hunter / INIFED Tomo II)"
                            "\n\nSalidas: " (itoa (length sal)) "    Agua: " tipo
                            "\nUnidades mueble: " (rtos um 2 2)
                            "\nTipo de muebles: " (if flux "CON fluxómetro (tabla 2.4)" "SIN fluxómetro (tabla 2.3)")
                            "\nGasto probable Q = " (rtos q 2 2) " l/s"
                            "\nDiámetro recomendado: Ø" (itoa d) " mm (" (cond ((ihs:pulg (itoa d))) ("")) "\")"
                            "\nVelocidad aprox.: " (rtos v 2 2) " m/s"
                            (if (caddr res) "\n\n¡UM fuera de tabla! Gasto extrapolado; revisar." "")
                            (if (> v (if flux 3.0 1.5)) "\n\nVelocidad alta: considere el diámetro siguiente." "")))
          (alert msg)
          (ihs:asignar-diam (itoa d))
          (if (setq p (ihs:pedir-tabla))
            (progn
              (setq grp (ihs:agrupar sal k) rows '())
              (foreach g grp
                (setq rows (cons (list (car g) (itoa (cadr g)) (rtos (/ (caddr g) (cadr g)) 2 2) (rtos (caddr g) 2 2)) rows)))
              (setq rows (append (reverse rows)
                                 (list (list "TOTAL UNIDADES MUEBLE" "" "" (rtos um 2 2))
                                       (list "GASTO PROBABLE (l/s)" "" "" (rtos q 2 2))
                                       (list "DIÁMETRO (mm / pulg)" "" "" (strcat (itoa d) " / " (cond ((ihs:pulg (itoa d))) ("")) "\""))
                                       (list "VELOCIDAD (m/s)" "" "" (rtos v 2 2)))))
              (ihs:tabla p (strcat "CÁLCULO HIDRÁULICO - " (strcase tipo) " (MÉTODO DE HUNTER)")
                         '(("MUEBLE" 48 "ML") ("CANT." 14 "MC") ("U.M." 14 "MC") ("U.M. TOTAL" 22 "MC"))
                         rows)))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  SANITARIO - unidades de descarga (INIFED Tomo II tablas 3.1 y 3.3)
;;; ---------------------------------------------------------------------------
(defun c:IHSCALCSAN (/ sal tipo ud wc row d p grp rows)
  (ihs:start '())
  (if (setq sal (ihs:sel-salidas))
    (progn
      (initget "Ramal Bajada")
      (setq tipo (getkword "\nTipo de tubería [Ramal (horizontal)/Bajada] <Ramal>: "))
      (if (not tipo) (setq tipo "Ramal"))
      (setq ud 0.0 wc nil)
      (foreach a sal
        (setq ud (+ ud (ihs:att# a "UD")))
        (if (>= (ihs:att# a "DDES") 100) (setq wc T)))
      (foreach r *ihs-ud-tabla*
        (if (and (not d) (>= (if (= tipo "Ramal") (cadr r) (caddr r)) ud)) (setq d (car r))))
      (if (not d) (setq d 254))
      (if (and wc (< d 102)) (setq d 102))
      (alert (strcat "CÁLCULO SANITARIO (INIFED Tomo II, tabla 3.3)"
                     "\n\nSalidas: " (itoa (length sal)) "   Tipo: " tipo
                     "\nUnidades de descarga: " (rtos ud 2 1)
                     (if wc "\nIncluye inodoro: diámetro mínimo 100 mm" "")
                     "\n\nDiámetro: Ø" (ihs:nom d) " mm (" (cond ((ihs:pulg (ihs:nom d))) ("")) "\")"
                     "\nPendiente recomendada: 2% (mín. 1% en Ø100 y mayores)"
                     "\n\nVálido para edificios de 1 a 3 niveles; para más usar tabla 3.4."))
      (ihs:asignar-diam (ihs:nom d))
      (if (setq p (ihs:pedir-tabla))
        (progn
          (setq grp (ihs:agrupar sal "UD") rows '())
          (foreach g grp
            (setq rows (cons (list (car g) (itoa (cadr g)) (rtos (/ (caddr g) (cadr g)) 2 1) (rtos (caddr g) 2 1)) rows)))
          (ihs:tabla p (strcat "CÁLCULO SANITARIO - " (strcase tipo) " (UNIDADES DE DESCARGA)")
                     '(("MUEBLE" 48 "ML") ("CANT." 14 "MC") ("U.D." 14 "MC") ("U.D. TOTAL" 22 "MC"))
                     (append (reverse rows)
                             (list (list "TOTAL UNIDADES DE DESCARGA" "" "" (rtos ud 2 1))
                                   (list "DIÁMETRO (mm / pulg)" "" "" (strcat (ihs:nom d) " / " (cond ((ihs:pulg (ihs:nom d))) ("")) "\"")))))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  PLUVIAL - INIFED Tomo II tabla 3.2 (colectores a 100 mm/h)
;;; ---------------------------------------------------------------------------
(defun c:IHSCALCPLU (/ a ss i inten pend ae col d q nb p)
  (ihs:start '())
  (initget 4 "Seleccionar")
  (setq a (getreal "\nÁrea tributaria en m2 o [Seleccionar polilíneas cerradas] <Seleccionar>: "))
  (if (or (not a) (= a "Seleccionar"))
    (progn
      (setq a 0.0)
      (princ "\nSeleccione polilíneas cerradas de azotea / área tributaria: ")
      (if (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE,CIRCLE,HATCH"))))
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (setq a (+ a (vla-get-area (vlax-ename->vla-object (ssname ss i)))) i (1+ i)))
          (setq a (/ a (* (ihs:u) (ihs:u))))))))
  (if (and a (> a 0))
    (progn
      (if (setq inten (getreal (strcat "\nIntensidad de lluvia de diseño mm/h <" (rtos (ihs:cfg "LLUVIA" 100.0) 2 0) ">: ")))
        (ihs:setcfg "LLUVIA" inten) (setq inten (ihs:cfg "LLUVIA" 100.0)))
      (if (not (setq pend (getreal "\nPendiente del colector % <2>: "))) (setq pend 2.0))
      (setq ae (* a (/ inten 100.0)))
      (setq col (cond ((< pend 2.0) 1) ((< pend 4.0) 2) (T 3)))
      (foreach r *ihs-plu-tabla*
        (if (and (not d) (>= (nth col r) ae)) (setq d (car r))))
      (setq q (/ (* 0.95 inten a) 3600.0))
      (setq nb (ihs:ceil (/ ae (ihs:cfg "APB" 100.0))))
      (alert (strcat "CÁLCULO PLUVIAL (INIFED Tomo II, tabla 3.2)"
                     "\n\nÁrea tributaria: " (rtos a 2 2) " m2"
                     "\nIntensidad: " (rtos inten 2 0) " mm/h   (área equivalente a 100 mm/h: " (rtos ae 2 1) " m2)"
                     "\nGasto Q = C·i·A/3600 = " (rtos q 2 2) " l/s  (C = 0.95)"
                     "\nPendiente del colector: " (ihs:pendstr pend) "% (columna " (nth (1- col) '("1%" "2%" "4%")) ")"
                     "\n\nColector: " (if d (strcat "Ø" (ihs:nom d) " mm (" (cond ((ihs:pulg (ihs:nom d))) ("")) "\")")
                                          "EXCEDE LA TABLA - dividir el área en más colectores")
                     "\nBajadas pluviales Ø100 sugeridas: " (itoa nb)
                     " (criterio " (rtos (ihs:cfg "APB" 100.0) 2 0) " m2 por bajada a 100 mm/h; ajustable en IHSCONFIG)"))
      (if d (ihs:asignar-diam (ihs:nom d)))
      (if (setq p (ihs:pedir-tabla))
        (ihs:tabla p "CÁLCULO PLUVIAL"
                   '(("CONCEPTO" 60 "ML") ("VALOR" 30 "MC"))
                   (list (list "ÁREA TRIBUTARIA (m2)" (rtos a 2 2))
                         (list "INTENSIDAD DE LLUVIA (mm/h)" (rtos inten 2 0))
                         (list "COEFICIENTE DE ESCURRIMIENTO" "0.95")
                         (list "GASTO PLUVIAL (l/s)" (rtos q 2 2))
                         (list "PENDIENTE DEL COLECTOR (%)" (ihs:pendstr pend))
                         (list "DIÁMETRO DEL COLECTOR" (if d (strcat (ihs:nom d) " mm / " (cond ((ihs:pulg (ihs:nom d))) ("")) "\"") "EXCEDE"))
                         (list "BAJADAS PLUVIALES SUGERIDAS" (itoa nb)))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  GAS L.P. - fórmula del Dr. Pole, baja presión regulada (NOM-004-SEDG-2004)
;;;  %H = Q² x F x L    (máx. 5% sin medidor / 9% con medidor - Coflex PRO Gas)
;;; ---------------------------------------------------------------------------
(defun ihs:clase-gas (mat / m)
  (setq m (strcase mat))
  (cond ((wcmatch m "*COBRE*") "COBRE")
        ((wcmatch m "*ACERO*") "ACERO")
        ((wcmatch m "*PE-AL-PE*,*MULTICAPA*,*COFLEX*") "MULTICAPA")
        (T nil)))

(defun ihs:factor-pole (mat dia med / c r)
  (if (and (setq c (ihs:clase-gas mat)) (setq r (assoc dia (cdr (assoc c *ihs-pole*)))))
    (if med (caddr r) (cadr r))
    nil))

(defun ihs:sum-aparatos (/ ss i a q)
  (setq q 0.0)
  (princ "\nSeleccione los aparatos de gas que alimenta el tramo: ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq a (ihs:getatts (ssname ss i)) i (1+ i))
        (if (assoc "CONS" a) (setq q (+ q (ihs:att# a "CONS")))))))
  q)

(defun c:IHSCALCGAS (/ med conx i s e d l le q f h acum rows lim p ok)
  (ihs:start '())
  (initget "Si No")
  (setq med (getkword (strcat "\n¿La instalación tiene medidor? [Si/No] <" (if (ihs:cfg "GASMED" nil) "Si" "No") ">: ")))
  (setq med (if med (= med "Si") (ihs:cfg "GASMED" nil)))
  (ihs:setcfg "GASMED" med)
  (if (setq conx (getreal (strcat "\n% de longitud adicional por conexiones <" (rtos (ihs:cfg "GASCONX" 20.0) 2 0) ">: ")))
    (ihs:setcfg "GASCONX" conx) (setq conx (ihs:cfg "GASCONX" 20.0)))
  (setq lim (if med 9.0 5.0) i 1 acum 0.0 rows '())
  (princ "\nSeleccione los tramos en orden, desde el regulador hasta el aparato más alejado.")
  (while (setq s (entsel (strcat "\nTramo T" (itoa i) ": seleccione la tubería <terminar>: ")))
    (setq e (car s) d (ihs:getdata e))
    (if (not (and d (= (ihs:sis-fam (car d)) "GAS")))
      (princ "\nNo es una tubería de gas IHS (use IHSTUB o IHSASIGNAR).")
      (progn
        (setq l (/ (ihs:largo e) (ihs:u)) le (* l (+ 1.0 (/ conx 100.0))))
        (initget 4 "Aparatos")
        (setq q (getreal "\nGasto que conduce el tramo en m3/h o [Aparatos] <Aparatos>: "))
        (if (or (not q) (= q "Aparatos")) (setq q (ihs:sum-aparatos)))
        (if (not (setq f (ihs:factor-pole (nth 1 d) (nth 2 d) med)))
          (setq f (getreal (strcat "\nNo hay factor F en tabla para " (nth 1 d) " Ø" (nth 2 d)
                                   " mm. Capture el factor F: "))))
        (if (not f) (setq f 0.0))
        (setq h (* q q f le) acum (+ acum h))
        (ihs:txt (polar (vlax-curve-getclosestpointto e (ihs:w (cadr s))) (* 1.5 pi) (* 2.5 (ihs:fe)))
                 (ihs:txh) 0.0 (strcat "T" (itoa i)) (ihs:capa-etq (car d)) "MC")
        (setq rows (cons (list (strcat "T" (itoa i)) (strcat (nth 2 d) " (" (cond ((ihs:pulg (nth 2 d))) ("")) "\")")
                               (ihs:mat-abr (nth 1 d)) (rtos l 2 2) (rtos le 2 2) (rtos q 2 4)
                               (rtos f 2 5) (rtos h 2 4) (rtos acum 2 4))
                         rows))
        (princ (strcat "\n  L=" (rtos l 2 2) " m  Le=" (rtos le 2 2) " m  Q=" (rtos q 2 4)
                       " m3/h  F=" (rtos f 2 5) "  %H=" (rtos h 2 4) "  acumulado=" (rtos acum 2 4) "%"))
        (setq i (1+ i)))))
  (if rows
    (progn
      (setq ok (<= acum lim))
      (alert (strcat "CÁLCULO DE GAS L.P. - FÓRMULA DE POLE"
                     "\n\nTramos: " (itoa (length rows))
                     "\nCaída de presión total: " (rtos acum 2 4) " %"
                     "\nMáximo permitido: " (rtos lim 2 0) " % (" (if med "con" "sin") " medidor)"
                     "\n\n" (if ok "CUMPLE" "NO CUMPLE - aumente diámetros en los tramos con mayor %H")))
      (if (setq p (ihs:pedir-tabla))
        (ihs:tabla p (strcat "MEMORIA DE CÁLCULO GAS L.P. (POLE)  %H = Q² x F x L   -   "
                             (if ok "CUMPLE" "NO CUMPLE") " (" (rtos acum 2 4) "% <= " (rtos lim 2 0) "%)")
                   '(("TRAMO" 14 "MC") ("Ø mm" 18 "MC") ("MATERIAL" 20 "MC") ("L (m)" 14 "MC")
                     ("Le (m)" 14 "MC") ("Q (m3/h)" 18 "MC") ("F" 18 "MC") ("%H" 16 "MC") ("%H ACUM." 18 "MC"))
                   (reverse rows)))))
  (ihs:end))

;;; ---- 45_puente.lsp ----
;;; ===========================================================================
;;;  PUENTE CON EL MOTOR DE CÁLCULO «INSTALACIONES NTC» (ida y vuelta)
;;;   IHSNIVELES  : marcos de planta (nivel, elevación, altura, punto base común)
;;;   IHSMOTOR    : ubicación de ihs_puente.exe (o ihs_puente.py + Python)
;;;   IHSCALCULAR : exporta la red, calcula con el motor y regresa diámetros,
;;;                 registros, presiones y mensajes al plano; memoria Word y .hidro
;;; ===========================================================================

;;; Sistemas IHS -> motor: (clave-IHS sis-motor retorno)
(setq *ihs-pz-sis*
  '(("AF" "af" nil) ("AC" "ac" nil) ("RAC" "ac" T) ("SAN" "san" nil) ("JAB" "san" nil)
    ("PLU" "pluv" nil) ("GLP" "gas" nil) ("GN" "gas" nil) ("PCI" "pci" nil)))

;;; Símbolos IHS -> elemento del motor: (bloque clase clave sistema)
;;; clase F fuente, M mueble, A accesorio, R regulador, C columna (sube/baja)
(setq *ihs-pz-simb*
  '(("IHS_TINACO" F "tinaco" "af") ("IHS_CIST" F "cisterna" "af") ("IHS_HIDRO" F "hidro" "af")
    ("IHS_BOMBA" F "hidro" "af") ("IHS_TOMA" F "toma" "af") ("IHS_VARED" F "descarga" "")
    ("IHS_CARCAMO" F "carcamo" "san") ("IHS_POZOABS" F "descarga" "pluv") ("IHS_DESPLU" F "descarga" "pluv") ("IHS_TANQUE" F "tanque" "gas")
    ("IHS_CILINDRO" F "tanque" "gas") ("IHS_MEDGAS" F "medidor" "gas") ("IHS_BOMBACI" F "bomba" "pci")
    ("IHS_CALENT" M "cal_d" "") ("IHS_COL" M "col" "") ("IHS_COLPL" M "col_pl" "") ("IHS_REJILLA" M "col_pl" "") ("IHS_GABCI" M "hidr" "")
    ("IHS_VCOMP" A "v_comp" "") ("IHS_VESF" A "v_esf" "") ("IHS_VCHK" A "v_check" "")
    ("IHS_VGLOB" A "v_globo" "") ("IHS_VRP" A "v_red" "") ("IHS_MED" A "medidor" "af")
    ("IHS_FILTRO" A "filtro" "") ("IHS_MEDGASN" A "llave_g" "gas") ("IHS_VGAS" A "llave_g" "gas") ("IHS_POZO" A "registro" "san")
    ("IHS_REGUL2" R "regulador" "gas") ("IHS_REGUL1" R "regulador" "gas") ("IHS_REGUL12" R "regulador" "gas") ("IHS_BOMBAREC" A "bomba_rec" "ac")
    ("IHS_SUBE" C "" "") ("IHS_BAJA" C "" "") ("IHS_BAN" C "" "san") ("IHS_BAJ" C "" "san")
    ("IHS_BAP" C "" "pluv")))

(defun ihs:pz-simb (n)
  (cond ((assoc n *ihs-pz-simb*))
        ;; registro sin sistema: el motor lo pone en el albañal (sanitario o pluvial) que pase por él
        ((wcmatch n "IHS_REG#*") (list n 'A "registro" ""))))

;;; ---------------------------------------------------------------------------
;;;  Utilerías JSON / texto
;;; ---------------------------------------------------------------------------
(defun ihs:jnum (x / s)
  (setq s (rtos (float x) 2 4))
  (cond ((= (substr s 1 1) ".") (strcat "0" s))
        ((wcmatch s "-.*") (strcat "-0" (substr s 2)))
        (T s)))
;; cadena JSON: escapa \ y " carácter a carácter
(defun ihs:jesc (s / r c)
  (setq r "")
  (foreach c (vl-string->list (if s s ""))
    (setq r (strcat r (cond ((= c 92) "\\\\") ((= c 34) "\\\"") ((< c 32) " ") (T (chr c))))))
  (strcat "\"" r "\""))
;; objeto JSON a partir de ((clave . valor) ...): valor cadena, número, T/nil o "@texto-crudo"
(defun ihs:jobj (al / l v)
  (foreach p al
    (setq v (cdr p))
    (setq l (cons (strcat (ihs:jesc (car p)) ":"
                          (cond ((numberp v) (ihs:jnum v))
                                ((= v T) "true")
                                ((not v) "false")
                                ((and (= (type v) 'STR) (= (substr v 1 1) "@")) (substr v 2))
                                (T (ihs:jesc v))))
                  l)))
  (strcat "{" (ihs:join (reverse l) ",") "}"))

;;; ---------------------------------------------------------------------------
;;;  NIVELES: marcos de planta
;;;  xdata IHS_NIV: (1000 id)(1000 nombre)(1040 elev)(1040 altura)(1010 base)
;;; ---------------------------------------------------------------------------
(defun ihs:niv-datos (e / x mn mx o)
  (setq x (cdr (assoc "IHS_NIV" (cdr (assoc -3 (entget e '("IHS_NIV")))))))
  (if x
    (progn
      (setq o (vlax-ename->vla-object e))
      (vla-getboundingbox o 'mn 'mx)
      (list e (cdr (nth 0 x)) (cdr (nth 1 x)) (cdr (nth 2 x)) (cdr (nth 3 x)) (cdr (nth 4 x))
            (vlax-safearray->list mn) (vlax-safearray->list mx)))))

;; lista de niveles (ename id nombre elev altura base min max), ordenada por elevación
(defun ihs:niveles (/ ss i r d)
  (if (not (tblsearch "APPID" "IHS_NIV")) (regapp "IHS_NIV"))
  (if (setq ss (ssget "_X" '((410 . "Model") (-3 ("IHS_NIV")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (if (setq d (ihs:niv-datos (ssname ss i))) (setq r (cons d r)))
        (setq i (1+ i)))))
  (vl-sort r '(lambda (a b) (< (nth 3 a) (nth 3 b)))))

;; nivel que contiene el punto p (WCS). Sin marcos: nivel único con base 0,0
(defun ihs:nivel-de (p nivs / r)
  (if (not nivs)
    (list nil "N1" "Planta" 0.0 2.8 '(0.0 0.0 0.0) nil nil)
    (progn
      (foreach n nivs
        (if (and (not r)
                 (<= (car (nth 6 n)) (car p) (car (nth 7 n)))
                 (<= (cadr (nth 6 n)) (cadr p) (cadr (nth 7 n))))
          (setq r n)))
      r)))

;; coordenada relativa al punto base del nivel, en metros
(defun ihs:pz-xy (p n / b u)
  (setq b (nth 5 n) u (ihs:u))
  (list (/ (- (car p) (car b)) u) (/ (- (cadr p) (cadr b)) u)))
;; de metros relativos a coordenada del dibujo
(defun ihs:pz-dib (x y n / b u)
  (setq b (nth 5 n) u (ihs:u))
  (list (+ (car b) (* x u)) (+ (cadr b) (* y u)) 0.0))

(defun c:IHSNIVELES (/ op e nivs n nom elev alt base p1 p2 lay)
  (ihs:start '())
  (if (not (tblsearch "APPID" "IHS_NIV")) (regapp "IHS_NIV"))
  (setq nivs (ihs:niveles))
  (princ (strcat "\nNiveles definidos: " (itoa (length nivs))))
  (foreach n nivs
    (princ (strcat "\n  " (nth 1 n) "  " (nth 2 n) "  NPT " (ihs:nivstr (nth 3 n))
                   "  entrepiso " (rtos (nth 4 n) 2 2) " m")))
  (initget "Nuevo Borrar Salir")
  (setq op (getkword "\nMarcos de planta para el cálculo [Nuevo/Borrar/Salir] <Nuevo>: "))
  (if (not op) (setq op "Nuevo"))
  (cond
    ((= op "Nuevo")
     (princ "\nCada planta (baja, alta, azotea...) va dentro de un marco. Todas deben tener el MISMO punto base")
     (princ "\n(por ejemplo la intersección de ejes A-1) para que las subidas y bajadas coincidan entre niveles.")
     (initget "Dibujar")
     (setq e (entsel "\nSeleccione el marco de la planta (polilínea cerrada) o [Dibujar] <Dibujar>: "))
     (if (or (not e) (= e "Dibujar"))
       (if (and (setq p1 (getpoint "\nPrimera esquina del marco: "))
                (setq p2 (getcorner p1 "\nEsquina opuesta: ")))
         (progn
           (setq lay (ihs:capa-extra "I-MARCOS"))
           (vl-catch-all-apply 'vla-put-plottable
             (list (vla-item (vla-get-layers (ihs:doc)) lay) :vlax-false))
           (setq e (ihs:rect (ihs:w p1) (ihs:w p2) lay)))
         (setq e nil))
       (setq e (car e)))
     (if (and e (= (cdr (assoc 0 (entget e))) "LWPOLYLINE"))
       (progn
         (setq n (1+ (length nivs)))
         (setq nom (getstring T (strcat "\nNombre del nivel <Nivel " (itoa n) ">: ")))
         (if (= nom "") (setq nom (strcat "Nivel " (itoa n))))
         (setq elev (getreal (strcat "\nElevación del piso terminado (m) <"
                                     (rtos (if nivs (+ (nth 3 (last nivs)) (nth 4 (last nivs))) 0.0) 2 2) ">: ")))
         (if (not elev) (setq elev (if nivs (+ (nth 3 (last nivs)) (nth 4 (last nivs))) 0.0)))
         (setq alt (getreal "\nAltura de entrepiso (m) <2.80>: "))
         (if (not alt) (setq alt 2.8))
         (setq base (getpoint "\nPunto base común de esta planta (mismo eje en todas): "))
         (if base
           (progn
             (setq base (ihs:w base))
             (entmod (append (entget e)
                             (list (list -3 (list "IHS_NIV" (cons 1000 (strcat "N" (itoa n))) (cons 1000 nom)
                                                  (cons 1040 elev) (cons 1040 alt) (cons 1010 base))))))
             (ihs:txt (list (car base) (+ (cadr base) (* 3.0 (ihs:fe)))) (ihs:txh) 0.0
                      (strcat "BASE " nom " NPT " (ihs:nivstr elev)) (ihs:capa-extra "I-MARCOS") "BL")
             ;; marca en el punto base: círculo con cruz
             (ihs:circ base (* 1.5 (ihs:fe)) (ihs:capa-extra "I-MARCOS"))
             (ihs:ln (polar base pi (* 2.5 (ihs:fe))) (polar base 0.0 (* 2.5 (ihs:fe))) (ihs:capa-extra "I-MARCOS"))
             (ihs:ln (polar base (* 1.5 pi) (* 2.5 (ihs:fe))) (polar base (/ pi 2) (* 2.5 (ihs:fe))) (ihs:capa-extra "I-MARCOS"))
             (princ (strcat "\nNivel «" nom "» guardado.")))))
       (if e (princ "\nEl marco debe ser una polilínea (LWPOLYLINE)."))))
    ((= op "Borrar")
     (if (setq e (car (entsel "\nSeleccione el marco a quitar de los niveles: ")))
       (progn
         (entmod (append (entget e) (list (list -3 (list "IHS_NIV")))))
         (princ "\nMarco quitado de los niveles.")))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  MOTOR: ubicación del puente
;;; ---------------------------------------------------------------------------
;; carpeta donde está IHS.lsp (o la versión ANSI), p. ej. ...\IHS.bundle\Contents
(defun ihs:dir-ihs (/ f)
  (if (setq f (cond ((findfile "IHS.lsp")) ((findfile "IHS_AutoCAD2017-2020.lsp"))))
    (vl-filename-directory f)
    ""))

;; primer archivo que exista de la lista de nombres, dentro de la carpeta de IHS y su subcarpeta motor
(defun ihs:buscar-junto (nombres / d r)
  (setq d (ihs:dir-ihs))
  (if (/= d "")
    (foreach sub '("\\motor\\dist\\" "\\motor\\" "\\dist\\" "\\")
      (foreach n nombres
        (if (not r) (setq r (findfile (strcat d sub n)))))))
  r)

(defun ihs:motor (/ m)
  (setq m (ihs:reg-get "MOTOR" ""))
  (if (or (= m "") (not (findfile m)))
    (setq m (cond ((ihs:buscar-junto '("ihs_puente.exe")))
                  ((findfile "ihs_puente.exe"))
                  ((ihs:buscar-junto '("ihs_puente.py")))
                  ((findfile "ihs_puente.py")) (T ""))))
  m)

(defun ihs:motor-elegir (/ f py)
  (princ (strcat "\nMotor actual: " (if (= (ihs:motor) "") "(no encontrado)" (ihs:motor))))
  (if (setq f (getfiled "Ubique ihs_puente.exe (o ihs_puente.py)" (ihs:motor) "exe;py" 8))
    (progn
      (ihs:reg-put "MOTOR" f)
      (if (wcmatch (strcase f) "*.PY")
        (progn
          (setq py (getstring T (strcat "\nComando de Python <" (ihs:reg-get "PYTHON" "python") ">: ")))
          (if (/= py "") (ihs:reg-put "PYTHON" py))))
      (princ (strcat "\nMotor: " f))))
  (ihs:motor))
(defun c:IHSMOTOR () (ihs:start '()) (ihs:motor-elegir) (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  EXPORTAR LA RED
;;; ---------------------------------------------------------------------------
(defun ihs:pz-exportar (ruta nivs / fh ss i e d sm segs k n p q l ent fuera rep blk nm a at sis cl
                                    hay-gn first x)
  (setq fh (ihs:open ruta "w") rep (list 0 0 0) fuera 0)
  (write-line (strcat "{\"nombre\":" (ihs:jesc (ihs:cfg "PROY" "Proyecto AutoCAD")) ",") fh)
  ;; niveles
  (write-line (strcat "\"niveles\":["
                      (ihs:join (mapcar '(lambda (n)
                                           (ihs:jobj (list (cons "id" (nth 1 n)) (cons "nombre" (nth 2 n))
                                                           (cons "elev" (nth 3 n)) (cons "altura" (nth 4 n)))))
                                        (if nivs nivs (list (ihs:nivel-de '(0 0) nil))))
                                ",")
                      "],")
              fh)
  ;; tuberías
  (write-line "\"tramos\":[" fh)
  (setq first T)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,POLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (or (not *ihs-pz-sel*) (ssmemb e *ihs-pz-sel*))
                 (setq d (ihs:getdata e)) (setq sm (assoc (car d) *ihs-pz-sis*))
                 (/= (nth 5 d) "SUM"))                       ; el suministro municipal no se calcula
          (progn
            (if (= (car d) "GN") (setq hay-gn T))
            (setq segs (ihs:segmentos e) k 0)
            (if (setq n (ihs:nivel-de (nth 1 (car segs)) nivs))
              (progn
                (foreach s segs
                  (setq p (ihs:pz-xy (nth 0 s) n) q (ihs:pz-xy (nth 2 s) n))
                  (write-line
                    (strcat (if first "" ",")
                            (ihs:jobj (list (cons "ref" (cdr (assoc 5 (entget e)))) (cons "seg" k)
                                            (cons "sis" (cadr sm)) (cons "ret" (caddr sm))
                                            (cons "mat" (nth 1 d)) (cons "diam" (nth 2 d)) (cons "fijo" (ihs:fijo-p e))
                                            (cons "pend" (if (ihs:grav-p (car d)) (nth 3 d) 0.0))
                                            (cons "nivel" (nth 1 n))
                                            (cons "x1" (car p)) (cons "y1" (cadr p))
                                            (cons "x2" (car q)) (cons "y2" (cadr q)))))
                    fh)
                  (setq first nil k (1+ k)))
                (setq rep (list (1+ (car rep)) (cadr rep) (caddr rep))))
              (setq fuera (1+ fuera))))))))
  (write-line "]," fh)
  ;; bloques: muebles, fuentes, accesorios, reguladores, columnas
  (setq ent (list nil nil nil nil nil))   ; M F A R C (cadenas JSON)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (setq nm (strcase (ihs:blk-ihs e)) p (cdr (assoc 10 (entget e))))
        (if (and (or (not *ihs-pz-sel*) (ssmemb e *ihs-pz-sel*))
                 (or (member nm '("IHS_SAM" "IHS_APGAS")) (setq blk (ihs:pz-simb nm)))
                 (setq n (ihs:nivel-de p nivs)))
          (progn
            (setq q (ihs:pz-xy p n)
                  at (list (cons "ref" (cdr (assoc 5 (entget e)))) (cons "nivel" (nth 1 n))
                           (cons "x" (car q)) (cons "y" (cadr q))))
            (cond
              ((= nm "IHS_SAM")
               (setq a (ihs:getatts e))
               (setq k (cond ((cdr (assoc "ABR" a))) ((cdr (assoc "MUEBLE" a))) ("")))
               (if (/= k "")
                 (setq ent (ihs:subst-nth 0 ent
                             (ihs:jobj (append at (list (cons "tipo" (strcat "IHS:" k))
                                                        (cons "id" (cond ((cdr (assoc "ID" a))) ("")))
                                                        (cons "sal" (cond ((cdr (assoc "TIPO" a))) ("")))
                                                        (cons "eq" (cond ((ihs:eq-get e)) ("")))
                                                        (cons "h" (if (> (ihs:att# a "H") 0) (ihs:att# a "H") "")))
                                                  ;; calentador escogido antes (ventana de calentadores)
                                                  (if (setq x (ihs:bom-val (ihs:bom-get e) "SEL" nil)) (list (cons "sel" x)))))))))
              ((= nm "IHS_APGAS")
               (setq a (ihs:getatts e))
               (setq ent (ihs:subst-nth 0 ent
                           (ihs:jobj (append at
                                       (list (cons "tipo" (strcat "GAS:" (cond ((cdr (assoc "APA" a))) ("AP"))))
                                             (cons "props"
                                                   (strcat "@" (ihs:jobj
                                                     (append (if (> (ihs:att# a "CONS") 0)
                                                               (list (cons "q_m3h" (ihs:att# a "CONS"))))
                                                             (list (cons "desc" (cond ((cdr (assoc "DESC" a))) (""))))))))))))))
              ((= (cadr blk) 'M)
               ;; el símbolo de calentador manda su tipo / capacidad («PASO 16 L/MIN», «DEPOSITO 114 L»)
               (setq ent (ihs:subst-nth 0 ent (ihs:jobj (append at (list (cons "tipo" (caddr blk))
                                                                     (cons "eq" (cond ((cdr (assoc "TIPO" (ihs:getatts e)))) (""))))
                                                                 (if (setq x (ihs:bom-val (ihs:bom-get e) "SEL" nil)) (list (cons "sel" x)))
                                                                 ;; coladera pluvial o rejilla: área que capta (m2)
                                                                 (if (setq x (ihs:area-get e))
                                                                   (list (cons "props" (strcat "@" (ihs:jobj (list (cons "area" x))))))))))))
              ((= (cadr blk) 'F)
               (setq a (ihs:getatts e))
               (setq ent (ihs:subst-nth 1 ent
                           (ihs:jobj (append at (list (cons "clave" (caddr blk)) (cons "sis" (cadddr blk))
                                                      (cons "props" (strcat "@" (ihs:pz-bombas a e))))
                                             ;; toma con presión disponible capturada (m.c.a.)
                                             (if (and (= nm "IHS_TOMA") (> (ihs:pres-mca (cdr (assoc "PRES" a))) 0))
                                               (list (cons "p0" (ihs:pres-mca (cdr (assoc "PRES" a)))))))))))
              ((= (cadr blk) 'A)
               (setq ent (ihs:subst-nth 2 ent (ihs:jobj (append at (list (cons "acc" (caddr blk))
                                                                     (cons "sis" (cadddr blk)))
                                                                 ;; registro: medida interior escogida (cm)
                                                                 (if (wcmatch nm "IHS_REG#*")
                                                                   (append (list (cons "medida" (car (ihs:str2lst (substr nm 8) "_"))))
                                                                           (if (setq x (ihs:reg-num e)) (list (cons "nombre" x))))))))))
              ((= (cadr blk) 'R)
               (setq ent (ihs:subst-nth 3 ent (ihs:jobj (append at (list (cons "etapa" (cond ((= nm "IHS_REGUL1") 0) ((= nm "IHS_REGUL12") 2) (T 1)))))))))
              ((= (cadr blk) 'C)
               (setq a (ihs:getatts e))
               (setq ent (ihs:subst-nth 4 ent
                           (ihs:jobj (append at (list (cons "nombre" (ihs:col-nombre nm
                                                                       (cond ((cdr (assoc "NUM" a)))
                                                                             ((cdr (assoc "COL" a)))
                                                                             (T ""))))
                                                      (cons "sis" (cadddr blk)))))))))
            (setq rep (list (car rep) (1+ (cadr rep)) (caddr rep))))))))
  (write-line (strcat "\"muebles\":[" (ihs:join (reverse (nth 0 ent)) ",") "],") fh)
  (write-line (strcat "\"fuentes\":[" (ihs:join (reverse (nth 1 ent)) ",") "],") fh)
  (write-line (strcat "\"accesorios\":[" (ihs:join (reverse (nth 2 ent)) ",") "],") fh)
  (write-line (strcat "\"reguladores\":[" (ihs:join (reverse (nth 3 ent)) ",") "],") fh)
  (write-line (strcat "\"columnas\":[" (ihs:join (reverse (nth 4 ent)) ",") "],") fh)
  ;; parámetros y opciones
  (write-line (strcat "\"parametros\":"
                      (ihs:jobj (append (ihs:crit-pares)
                                        (list (cons "gas_tipo" (if hay-gn 1 0))
                                              (cons "gas_medidor" (if (ihs:cfg "GASMED" nil) 1 0))
                                              ;; baja presión: 0 = Dr. Pole (NOM-004), 1 = Renouard lineal
                                              (cons "gas_metodo_baja" (if (ihs:cfg "GASREN" nil) 1 0))
                                              (cons "pmin_proy" (ihs:cfg "PMINPROY" 0.0)))
                                        (ihs:pz-alm)))
                      ",")
              fh)
  (write-line (strcat "\"opciones\":"
                      (ihs:jobj (list (cons "tol" (ihs:cfg "PZTOL" 0.02)) (cons "radio" (ihs:cfg "PZRADIO" 0.5))))
                      "}")
              fh)
  (close fh)
  (list (car rep) (cadr rep) fuera))

;; almacenamiento: habitantes = habitantes por departamento × departamentos (0 = contar las claves D-xx
;; de los IDs de los muebles), dotación y días de reserva. Sin dato se deja el del motor.
(defun ihs:deptos-contar (/ ss i e id p l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (or (not *ihs-pz-sel*) (ssmemb e *ihs-pz-sel*))
                 (= (ihs:blk-ihs e) "IHS_SAM")
                 (setq id (cdr (assoc "ID" (ihs:getatts e))))
                 (setq p (vl-string-search " " id)))
          (progn
            (setq id (strcase (vl-string-trim " " (substr id (+ p 2)))))
            (if (and (/= id "") (not (member id l))) (setq l (cons id l))))))))
  (length l))
;; uso de cada zona para el almacenamiento: 0 vivienda, 1 comercio (m²), 2 oficinas (personas), 3 otro
(setq *ihs-usos* '(("Vivienda" 0 nil nil) ("Comercio" 1 "Área comercial (m²)" 6.0)
                   ("Oficinas" 2 "Número de personas (empleados)" 50.0) ("Otro" 3 "Número de usuarios" 100.0)))
(defun ihs:zona-k (pre zona) (strcat pre "_" (strcase zona)))
(defun ihs:zona-datos (zona / k uso u zl)
  (setq k (ihs:cfg (ihs:zona-k "ZUSO" zona) "Vivienda"))
  (initget "Vivienda Comercio OFicinas OTro")
  (setq uso (ihs:kw (getkword (strcat "
Uso de " zona " para la dotación [Vivienda/Comercio/OFicinas/OTro] <" k ">: "))
                    '("Oficinas" "Otro")))
  (if (not uso) (setq uso k))
  (ihs:setcfg (ihs:zona-k "ZUSO" zona) uso)
  (setq u (assoc uso *ihs-usos*))
  (if (caddr u)
    (progn
      (ihs:pedir-num (strcat "
" (caddr u)) (ihs:zona-k "ZCANT" zona) 1.0)
      (ihs:pedir-num (strcat "
Dotación (" (cdr (assoc (cadr u) '((1 . "l/m²/día") (2 . "l/persona/día") (3 . "l/usuario/día"))))
                             ")") (ihs:zona-k "ZDOT" zona) (cadddr u))))
  (ihs:pedir-txt "
Cisterna que abastece esta zona (las zonas con la misma cisterna suman su consumo)"
                 (ihs:zona-k "ZCIS" zona) "Cisterna 1")
  (setq zl (ihs:cfg "ZONAS" nil))
  (if (not (listp zl)) (setq zl nil))
  (if (not (member (strcase zona) zl)) (ihs:setcfg "ZONAS" (cons (strcase zona) zl))))
;; consumo de las otras zonas que comparten la cisterna de esta zona (L/día)
(defun ihs:zona-extra (zona / cis tot zl)
  (setq cis (strcase (ihs:cfg (ihs:zona-k "ZCIS" zona) "Cisterna 1")) tot 0.0 zl (ihs:cfg "ZONAS" nil))
  (if (listp zl)
    (foreach z zl
      (if (and (/= z (strcase zona)) (= (strcase (ihs:cfg (ihs:zona-k "ZCIS" z) "Cisterna 1")) cis))
        (setq tot (+ tot (ihs:cfg (ihs:zona-k "ZCONS" z) 0.0))))))
  tot)
(defun ihs:pz-alm (/ hab nd r u zona ex)
  (setq zona *ihs-pz-zona*
        u (if zona (assoc (ihs:cfg (ihs:zona-k "ZUSO" zona) "Vivienda") *ihs-usos*)))
  (if (and u (caddr u))
    (progn
      (setq r (list (cons "alm_uso" (cadr u))
                    (cons "alm_usuarios" (ihs:cfg (ihs:zona-k "ZCANT" zona) 1.0))
                    (cons "alm_dotacion" (ihs:cfg (ihs:zona-k "ZDOT" zona) (cadddr u)))))
      (princ (strcat "
Almacenamiento de " zona " (" (car u) "): " (ihs:num-txt (cdr (nth 1 r))) " × "
                     (ihs:num-txt (cdr (nth 2 r))) " = " (ihs:num-txt (* (cdr (nth 1 r)) (cdr (nth 2 r)))) " L/día.")))
    (progn
      (setq hab (ihs:cfg "HABDEP" 0.0) nd (if zona 0 (ihs:cfg "NDEP" 0)))
      (if (and hab (> hab 0))
        (progn
          (if (or (not nd) (<= nd 0)) (setq nd (max 1 (ihs:deptos-contar))))
          (setq r (list (cons "alm_usuarios" (* hab nd))))
          (princ (strcat "
Almacenamiento: " (ihs:num-txt hab) " habitantes × " (itoa nd) " departamento(s) = "
                         (ihs:num-txt (* hab nd)) " habitantes."))))
      (if (and (ihs:cfg "DOTACION" nil) (> (ihs:cfg "DOTACION" 0) 0)) (setq r (cons (cons "alm_dotacion" (ihs:cfg "DOTACION" 150.0)) r)))))
  (if (and zona (> (setq ex (ihs:zona-extra zona)) 0))
    (progn
      (setq r (cons (cons "alm_extra" ex) r))
      (princ (strcat "
La misma cisterna abastece otras zonas: +" (ihs:num-txt ex) " L/día."))))
  (if (and (ihs:cfg "DIASRES" nil) (> (ihs:cfg "DIASRES" 0) 0)) (setq r (cons (cons "alm_dias" (ihs:cfg "DIASRES" 2.0)) r)))
  r)
;; guarda el consumo de la zona calculada y muestra el total de su cisterna
(defun ihs:zona-guardar (l / zona d cis tot zl txt)
  (setq zona *ihs-pz-zona* d (atof (nth 1 l)))
  (if zona
    (progn
      (ihs:setcfg (ihs:zona-k "ZCONS" zona) d)
      (setq cis (ihs:cfg (ihs:zona-k "ZCIS" zona) "Cisterna 1") tot 0.0 zl (ihs:cfg "ZONAS" nil) txt "")
      (if (listp zl)
        (foreach z zl
          (if (= (strcase (ihs:cfg (ihs:zona-k "ZCIS" z) "Cisterna 1")) (strcase cis))
            (setq tot (+ tot (ihs:cfg (ihs:zona-k "ZCONS" z) 0.0))
                  txt (strcat txt "
    " z ": " (ihs:num-txt (ihs:cfg (ihs:zona-k "ZCONS" z) 0.0)) " L/día")))))
      (princ (strcat "
Consumo diario de " cis ":" txt "
    Total: " (ihs:num-txt tot) " L/día ("
                     (ihs:num-txt (* tot (ihs:cfg "DIASRES" 2.0))) " L con " (ihs:num-txt (ihs:cfg "DIASRES" 2.0))
                     " días de reserva)."
                     "
    Las zonas que aún no se calculan no aparecen; calcúlelas y vuelva a calcular esta para sumar todo.")))
    (princ (strcat "
Consumo diario del dibujo: " (nth 1 l) " L/día."))))

;; datos de bombeo capturados en el símbolo (succión, número de bombas, arreglo, reserva)
(defun ihs:pz-bombas (a e / r v b c)
  (foreach x '(("HSUCC" . "h_succ") ("NBOMBAS" . "n_bombas") ("ARREGLO" . "arreglo") ("RESERVA" . "reserva"))
    (if (and (cdr (assoc (car x) a)) (/= (cdr (assoc (car x) a)) ""))
      (setq r (cons (cons (cdr x) (atof (cdr (assoc (car x) a)))) r))))
  (if (and (setq v (cdr (assoc "HP" a))) (> (setq v (ihs:hp-num v)) 0))
    (setq r (cons (cons "hp_col" v) r)))
  ;; control, tipo y fases de la bomba; agua y estación SAR del cárcamo (XDATA IHS_BOM)
  (if (and e (setq b (ihs:bom-get e)))
    (progn
      (setq c (ihs:bom-val b "CTRL" nil))
      (if c (setq r (cons (cons "control" (strcase c T)) r)))
      (if (setq c (ihs:bom-val b "TIPO" nil)) (setq r (cons (cons "tipo" c) r)))
      (if (setq c (ihs:bom-val b "AGUA" nil)) (setq r (cons (cons "agua" (strcase c T)) r)))
      (if (setq c (ihs:bom-val b "SEL" nil)) (setq r (cons (cons "modelo" c) r)))
      (foreach x '(("PAJ" . "p_ajuste") ("FASES" . "fases") ("SAR" . "sar"))
        (if (setq c (ihs:bom-val b (car x) nil)) (setq r (cons (cons (cdr x) (atof c)) r))))))
  (ihs:jobj (reverse r)))

;; «1/2 HP» -> 0.5, «1 1/2 HP» -> 1.5, «3 HP» -> 3.0, «0.75 kW» -> 1.0 (en HP)
(defun ihs:hp-num (s / l n kw)
  (setq s (strcase (vl-string-trim " " s)) kw (wcmatch s "*KW*"))
  (setq s (vl-string-trim " " (ihs:subst-all "" "HP" (ihs:subst-all "" "KW" s))))
  (setq n 0.0)
  (foreach x (ihs:str2lst s " ")
    (setq n (+ n (if (setq l (vl-string-search "/" x))
                   (if (> (atof (substr x (+ l 2))) 0) (/ (atof (substr x 1 l)) (atof (substr x (+ l 2)))) 0.0)
                   (atof x)))))
  (if kw (/ n 0.7457) n))

;; texto de potencia comercial: 0.5 -> «1/2 HP»
(defun ihs:hp-de-num (x / f)
  (setq f '((0.25 . "1/4") (0.33 . "1/3") (0.5 . "1/2") (0.75 . "3/4") (1.5 . "1 1/2")))
  (strcat (cond ((cdr (car (vl-remove-if-not '(lambda (p) (equal (car p) x 0.02)) f)))) ((ihs:num-txt x))) " HP"))

;;; ventana de aviso con lista, instrucción y botones [acción / Seguir / Cancelar].
;;; Devuelve "accion", "seguir" o nil (Cancelar).
(defun ihs:dlg-aviso (tit lineas ins1 ins2 accion / id r)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_aviso" id)) (exit))
  (set_tile "tit" tit)
  (ihs:fill "lst" lineas)
  (set_tile "ins1" (if ins1 ins1 ""))
  (set_tile "ins2" (if ins2 ins2 ""))
  (if accion (set_tile "accion" accion) (mode_tile "accion" 1))
  (action_tile "accion" "(setq r \"accion\") (done_dialog 1)")
  (action_tile "seguir" "(setq r \"seguir\") (done_dialog 1)")
  (action_tile "cancel" "(setq r nil) (done_dialog 0)")
  (start_dialog)
  (unload_dialog id)
  r)

;;; Antes de calcular: salidas a mueble con el texto del plano (MUEBLE) distinto del ID oculto que va al cálculo
(defun ihs:pz-revisar-ids (/ ss i e a mu id l malos r)
  (setq ss (if *ihs-pz-sel* *ihs-pz-sel* (ssget "_X" '((0 . "INSERT") (66 . 1)))) r T)
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (= (cdr (assoc 0 (entget e))) "INSERT") (= (ihs:blk-ihs e) "IHS_SAM"))
          (progn
            (setq a (ihs:getatts e) mu (cdr (assoc "MUEBLE" a)) id (cdr (assoc "ID" a)))
            (if (and mu id (/= (strcase (vl-string-trim " " mu)) (strcase (vl-string-trim " " id))))
              (setq malos (cons (list e mu id) malos))))))))
  (if malos
    (progn
      (setq l (mapcar '(lambda (x) (strcat "En el plano: " (cadr x) "      Para el cálculo: " (caddr x))) malos))
      (setq r (if *ihs-api*
                (ihs:api-ids malos l)
                (ihs:dlg-aviso
                (strcat (itoa (length malos)) " salida(s) a mueble con el texto del plano distinto de su ID")
                l
                "El cálculo y la memoria usan el ID. Corrija con IHSCLAVE: seleccione la salida y vuelva a escribir la clave."
                "«Corregir ahora» pone en el ID lo que se ve en el plano."
                "Corregir ahora")))
      (cond
        ((= r "accion")
         (foreach x malos
           (ihs:setatts (car x) (list (cons "ID" (strcase (vl-string-trim " " (cadr x)))))))
         (princ (strcat "\n" (itoa (length malos)) " ID(s) corregido(s) con el texto del plano."))
         (setq r T))
        ((= r "seguir") (setq r T))
        (T (princ "\nCálculo cancelado para revisar las claves.") (setq r nil)))))
  r)

;;; rótulo MText con el equipo que eligió el cálculo: se crea una vez abajo del símbolo, en su capa; después
;;; cada cálculo solo cambia el texto (se respeta dónde lo movió el usuario, el ancho y los renglones)
(defun ihs:pz-rotulo-bomba (e txt / b m p lay a v o)
  (if (and e (entget e) txt (/= txt ""))
    (progn
      ;; con el MText ya no hace falta el texto previo del símbolo (EQUIPO): se vacía
      (if (and (setq v (cdr (assoc "EQUIPO" (ihs:getatts e)))) (/= v ""))
        (ihs:setatts e (list (cons "EQUIPO" ""))))
      (setq b (ihs:bom-get e) m (ihs:de-handle (ihs:bom-val b "ROT" nil)))
      (if (and m (= (cdr (assoc 0 (entget m))) "MTEXT"))
        (progn
          (setq o (vlax-ename->vla-object m))
          (ihs:capa-desbloquear (vla-get-layer o))
          (vla-put-textstring o txt))
        (progn
          (setq p (cdr (assoc 10 (entget e))) lay (cdr (assoc 8 (entget e))))
          (setq m (ihs:mtxt (list (car p) (- (cadr p) (* 4.0 (ihs:txh))) 0.0) (ihs:txh) 0.0 txt lay))
          (ihs:bom-put e (ihs:bom-cambiar b "ROT" (ihs:handle m)))
          (princ "\nRótulo del equipo puesto abajo del símbolo (MText): muévalo y acomódelo como quiera; al recalcular solo se actualiza su texto."))))))

;;; ventana para escoger la bomba del proyecto entre las que cumplen. ops: renglones OPC ordenados.
;;; Devuelve el renglón escogido (la primera si se cierra con «Dejar la primera»).
(defun ihs:dlg-bombas (b ops / id r)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_bombas" id)) (exit))
  (if (= (nth 2 b) "CAL")
    ;; calentador: BOMBA|ref|CAL|||requerido|unidad|...
    (progn
      (set_tile "tit" "Calentadores que cumplen (primero los de gas, del más chico al más grande; luego los eléctricos)")
      (set_tile "req" (strcat "Requerido por el sistema:  " (nth 5 b) " " (nth 6 b)))
      (ihs:fill "hdr" (list "Modelo\tEnergía\tCapacidad\t% de lo requerido\tPotencia\t\t\tSerie"))
      (set_tile "info1" "% de lo requerido: capacidad del calentador contra lo que pide el sistema (100 % es exacto).")
      (set_tile "info2" "El que escoja queda en el rótulo del plano y en la memoria. Para volver a escoger: IHSCALENTADOR y recalcular."))
    (progn
  (set_tile "tit" (strcat "Bombas que cumplen para " (if (/= (nth 7 b) "") "este equipo" "el equipo")
                          "  (ordenadas de la más ajustada a la más sobrada)"))
  (set_tile "req" (strcat "Requerido por el sistema:  Q = " (nth 5 b) " l/s (" (rtos (* 60.0 (atof (nth 5 b))) 2 0)
                          " l/min)   CDT = " (nth 6 b) " m"))
  (ihs:fill "hdr" (list "Modelo\tPotencia\tGasto\t% gasto\tCarga\t% carga\tEfic.\tNotas"))
  (set_tile "info1" "% gasto: gasto que da la bomba contra el que pide el sistema (por bomba). % carga: carga que da al gasto pedido contra la CDT.")
  (set_tile "info2" "100 % es exacto; arriba de 100 % sobra. La que escoja queda en el plano, el rótulo y la memoria; para volver a escoger use IHSBOMBA.")))
  (ihs:fill "lst" (mapcar '(lambda (o) (nth 3 o)) ops))
  (set_tile "lst" "0")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (atoi $value)) (done_dialog 1)))")
  (action_tile "accept" "(setq r (atoi (get_tile \"lst\"))) (done_dialog 1)")
  (action_tile "cancel" "(setq r 0) (done_dialog 0)")
  (start_dialog)
  (unload_dialog id)
  (nth (if r r 0) ops))

;; opciones OPC de una bomba (ref), en orden, máximo 6
(defun ihs:pz-opciones (ref / l)
  (setq l (vl-sort (vl-remove-if-not '(lambda (o) (= (nth 1 o) ref)) *ihs-pz-opcs*)
                   '(lambda (x y) (< (atoi (nth 2 x)) (atoi (nth 2 y))))))
  (if (> (length l) 6) (reverse (member (nth 5 l) (reverse l))) l))

;; la potencia del símbolo es la del modelo escogido (la que va en el plano y con la que se pide la bomba)
(defun ihs:pz-hp-modelo (e o / hp)
  (if (and e (entget e) o (assoc "HP" (ihs:getatts e))
           (setq hp (ihs:hp-num (cond ((cadr (ihs:str2lst (nth 3 o) "\t"))) ("")))) (> hp 0))
    (ihs:setatts e (list (cons "HP" (ihs:hp-de-num hp))))))

;; pregunta la bomba si no hay una escogida o la escogida ya no es la que el cálculo puso primero.
;; Devuelve el texto del rótulo que corresponde.
;; calentadores: con CALENER = ELE (proyecto con calentadores eléctricos) los eléctricos van primero,
;; así el cálculo sin diálogos escoge el eléctrico más chico que cumple y la ventana los muestra arriba
(defun ihs:pz-ops-pref (b ops / all ele)
  (if (and (= (nth 2 b) "CAL") (= (strcase (ihs:cfg "CALENER" "GAS")) "ELE"))
    (progn
      (setq all (vl-sort (vl-remove-if-not '(lambda (o) (= (nth 1 o) (nth 1 b))) *ihs-pz-opcs*)
                         '(lambda (x y) (< (atoi (nth 2 x)) (atoi (nth 2 y)))))
            ele (vl-remove-if-not '(lambda (o) (wcmatch (strcase (nth 3 o)) "*\tEL*CTRICO*")) all))
      (if ele
        (progn
          (setq all (append ele (vl-remove-if '(lambda (o) (member o ele)) all)))
          (if (> (length all) 6) (reverse (member (nth 5 all) (reverse all))) all))
        ops))
    ops))

(defun ihs:pz-escoger-bomba (e b / ops sel o bs hp)
  (setq ops (ihs:pz-ops-pref b (ihs:pz-opciones (nth 1 b))) bs (if e (ihs:bom-get e)) sel (ihs:bom-val bs "SEL" nil))
  (cond
    ((not ops) (nth 10 b))
    ;; la escogida (o la que se escribió en IHSBOMBA, aunque sea solo el inicio del nombre) quedó primero
    ((and sel (or (= (strcase sel) (strcase (nth 4 (car ops))))
                  (= (vl-string-search (strcase sel) (strcase (nth 4 (car ops)))) 0)))
     (ihs:pz-hp-modelo e (car ops))
     (nth 5 (car ops)))
    (T
     (setq o (if *ihs-api* (car ops) (ihs:dlg-bombas b ops)))
     (if (and e (entget e))
       (progn
         (ihs:bom-put e (ihs:bom-cambiar (ihs:bom-get e) "SEL" (nth 4 o)))
         (ihs:pz-hp-modelo e o)
         (princ (strcat "\nBomba del proyecto: " (car (ihs:str2lst (nth 3 o) "\t"))
                        (if (/= o (car ops)) "  (recalcule para que la memoria use esta bomba)" "")))))
     (nth 5 o))))

;;; Después de calcular: bomba del plano contra la requerida
(defun ihs:pz-revisar-bombas (bombas / e a hp hc l r nb arr res)
  (foreach b bombas
    ;; BOMBA|ref|hp|hp_com|hp_col|Q|CDT|sugerida|tanque|equipo sugerido (control / armado)
    (setq e (if (/= (nth 1 b) "") (handent (nth 1 b))) hc (atof (nth 3 b)) hp (atof (nth 4 b)))
    (if (and (nth 9 b) (/= (nth 9 b) "")) (princ (strcat "\nEquipo sugerido: " (nth 9 b))))
    (vl-catch-all-apply 'ihs:pz-rotulo-bomba (list e (ihs:pz-escoger-bomba e b)))
    (if (and e (entget e) (cdr (assoc "HP" (ihs:getatts e))))     ; potencia tal como quedó tras escoger
      (setq hp (ihs:hp-num (cdr (assoc "HP" (ihs:getatts e))))))
    ;; con un modelo del catálogo escogido, el símbolo lleva su potencia (cumple con su curva): no se compara
    ;; contra la potencia estimada con eficiencia supuesta
    (if (and e (entget e) (> hc 0) (< hp (- hc 1e-6)) (not (ihs:pz-opciones (nth 1 b))))
      (progn
        (setq l (list (strcat "Colocada en el plano: " (if (> hp 0) (ihs:hp-de-num hp) "sin potencia"))
                      (strcat "Requerida: " (ihs:hp-de-num hc) " comercial (" (nth 2 b) " HP teóricos)")
                      (strcat "Gasto " (nth 5 b) " l/s,  CDT " (nth 6 b) " m")))
        (if (/= (nth 7 b) "") (setq l (append l (list (strcat "Bomba del catálogo que cumple: " (nth 7 b))))))
        (if (/= (nth 8 b) "") (setq l (append l (list (strcat "Tanque: " (nth 8 b))))))
        (if (and (nth 9 b) (/= (nth 9 b) "")) (setq l (append l (list (strcat "Equipo: " (nth 9 b))))))
        (setq r (if *ihs-api*
                  (progn (ihs:api-aviso (strcat "La bomba del plano es menor que la requerida: " (ihs:join l "; ")))
                         (if (ihs:api-sino (ihs:api-opc "actualizar_bombas" nil)) "accion" "seguir"))
                  (ihs:dlg-aviso "La bomba del plano es menor que la requerida" l
                               "«Actualizar rótulo» pone la potencia requerida en el símbolo (HP y texto del equipo)."
                               "Si va a usar otra bomba, cámbiela después con IHSBOMBA."
                               "Actualizar rótulo")))
        (if (= r "accion")
          (progn
            (setq a (ihs:getatts e)
                  nb (max 1 (atoi (cond ((cdr (assoc "NBOMBAS" a))) ("1"))))
                  arr (atoi (cond ((cdr (assoc "ARREGLO" a))) ("0")))
                  res (atoi (cond ((cdr (assoc "RESERVA" a))) ("0"))))
            (ihs:setatts e (append (list (cons "HP" (ihs:hp-de-num hc)))
                                   (if (not (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))
                                     (list (cons "EQUIPO" (strcat (ihs:equipo-txt (ihs:hp-de-num hc) nb arr res)
                                                                  (if (/= (nth 8 b) "") (strcat " + " (nth 8 b)) "")))))))
            (princ (strcat "\nRótulo del equipo actualizado: " (ihs:hp-de-num hc) ".")))))))
  (princ))

;; número del registro (R-1) guardado en su XDATA IHS_REG
(defun ihs:reg-num (e / x)
  (setq x (cdr (assoc "IHS_REG" (cdr (assoc -3 (entget e '("IHS_REG")))))))
  (if x (cdr (assoc 1000 x))))

;; clave de montante para el cálculo: si en el plano solo dice «01», se le antepone el tipo de bajada
;; (B.A.N. 01 y B.A.J. 01 son bajadas distintas aunque las dos sean del drenaje sanitario)
(defun ihs:col-nombre (nm txt / pf)
  (setq pf (cdr (assoc nm '(("IHS_BAN" . "BAN") ("IHS_BAJ" . "BAJ") ("IHS_BAP" . "BAP")))))
  (if (and pf (/= txt "") (not (wcmatch (strcase txt) "*@*")))
    (strcat pf "-" txt)
    txt))

;; agrega x al inicio de la lista n-ésima de l
(defun ihs:subst-nth (k l x / i r)
  (setq i 0)
  (foreach y l (setq r (cons (if (= i k) (cons x y) y) r) i (1+ i)))
  (reverse r))

;;; ---------------------------------------------------------------------------
;;;  APLICAR RESULTADOS
;;; ---------------------------------------------------------------------------
;; lee el archivo de salida: lista de listas de campos
(defun ihs:pz-leer (ruta / fh l r)
  (if (setq fh (ihs:open ruta "r"))
    (progn
      (while (setq l (read-line fh))
        (if (/= l "") (setq r (cons (ihs:str2lst l "|") r))))
      (close fh)))
  (reverse r))

;; parámetro de curva de la fracción t del segmento k
(defun ihs:pz-param (segs k t1 / s)
  (setq s (nth k segs))
  (if s (+ (nth 4 s) (* t1 (- (nth 5 s) (nth 4 s))))))

;; tramos con diámetro distinto dentro de una entidad: lista ordenada de (p0 p1 dmm)
;; huecos sin resultado conservan el diámetro original
(defun ihs:pz-corridas (e piezas dia0 / segs l p0 fin r a)
  (setq segs (ihs:segmentos e))
  (foreach pz piezas
    (setq a (ihs:pz-param segs (car pz) (cadr pz))
          p0 (ihs:pz-param segs (car pz) (caddr pz)))
    (if (and a p0) (setq l (cons (list (min a p0) (max a p0) (cadddr pz)) l))))
  (setq l (vl-sort l '(lambda (x y) (< (car x) (car y)))))
  (setq p0 (vlax-curve-getstartparam e) fin (vlax-curve-getendparam e))
  (foreach x l
    (if (> (car x) (+ p0 1e-6)) (setq r (cons (list p0 (car x) dia0) r)))
    (setq r (cons x r) p0 (max p0 (cadr x))))
  (if (< p0 (- fin 1e-6)) (setq r (cons (list p0 fin dia0) r)))
  ;; une corridas contiguas con el mismo diámetro
  (setq l nil)
  (foreach x (reverse r)
    (if (and l (= (caddr (car l)) (caddr x)))
      (setq l (cons (list (car (car l)) (cadr x) (caddr x)) (cdr l)))
      (setq l (cons x l))))
  (reverse l))

;; nueva polilínea entre parámetros a y b de e, con las propiedades de e
(defun ihs:pz-trozo (e a b / ed pts k z nw)
  (setq ed (entget e) z (caddr (vlax-curve-getpointatparam e a)))
  (setq pts (list (vlax-curve-getpointatparam e a)) k (1+ (fix (+ a 1e-6))))
  (while (and (= (cdr (assoc 0 ed)) "LWPOLYLINE") (< k (- b 1e-6)))
    (setq pts (cons (vlax-curve-getpointatparam e k) pts) k (1+ k)))
  (setq pts (reverse (cons (vlax-curve-getpointatparam e b) pts)))
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (assoc 8 ed) '(100 . "AcDbPolyline")
            (cons 90 (length pts)) '(70 . 0) (cons 38 (if z z 0.0)))
      (vl-remove nil (list (assoc 6 ed) (assoc 62 ed) (assoc 370 ed) (assoc 48 ed) (assoc 43 ed)))
      (mapcar '(lambda (p) (cons 10 (ihs:2d p))) pts)))
  (entlast))

;; etiquetas IHS_ETQ que apuntan a la entidad
(defun ihs:pz-etqs (e / h ss i r t1 x)
  (setq h (cdr (assoc 5 (entget e))))
  (if (setq ss (ssget "_X" '((0 . "TEXT") (-3 ("IHS_ETQ")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq t1 (ssname ss i) i (1+ i))
        (setq x (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ")))))))
        (if (= (cdr (assoc 1005 x)) h) (setq r (cons t1 r))))))
  r)

;; gasto de cálculo (l/s) guardado en la tubería, para los rótulos (XDATA IHS_Q)
(defun ihs:q-put (e q)
  (if (not (tblsearch "APPID" "IHS_Q")) (regapp "IHS_Q"))
  (entmod (append (entget e) (list (list -3 (list "IHS_Q" (cons 1040 (float q))))))))
(defun ihs:q-get (e / x)
  (setq x (cdr (assoc "IHS_Q" (cdr (assoc -3 (entget e '("IHS_Q")))))))
  (if x (cdr (car x))))
;; mayor gasto de las piezas cuyo tramo de parámetros cruza [a b]; rng = ((p0 p1 q) ...)
(defun ihs:pz-qmax (rng a b / q)
  (setq q 0.0)
  (foreach x rng
    (if (and (< (car x) (- b 1e-6)) (> (cadr x) (+ a 1e-6)) (> (caddr x) q)) (setq q (caddr x))))
  q)

;; aplica las piezas T de una entidad. Devuelve (cambiadas divididas)
(defun ihs:pz-aplicar-ent (e piezas / d runs typ etqs nuevo ch dv mx segs rng fj a b)
  (setq d (ihs:getdata e) ch 0 dv 0 segs (ihs:segmentos e) fj (ihs:fijo-p e))
  (foreach pz piezas
    (setq a (ihs:pz-param segs (car pz) (cadr pz)) b (ihs:pz-param segs (car pz) (caddr pz)))
    (if (and a b) (setq rng (cons (list (min a b) (max a b) (cond ((nth 4 pz)) (0.0))) rng))))
  (setq runs (ihs:pz-corridas e piezas (nth 2 d)))
  (setq typ (cdr (assoc 0 (entget e))))
  (cond
    ((<= (length runs) 1)
     (if (and runs (/= (caddr (car runs)) (nth 2 d)))
       (progn (ihs:setdata e (nth 0 d) (nth 1 d) (caddr (car runs)) (nth 3 d) (nth 4 d)) (setq ch 1)))
     (ihs:q-put e (ihs:pz-qmax rng -1e99 1e99)))
    ((and (member typ '("LWPOLYLINE" "LINE"))
          (equal (cond ((cdr (assoc 210 (entget e)))) ('(0.0 0.0 1.0))) '(0.0 0.0 1.0) 1e-6))
     ;; se divide la tubería en corridas de un mismo diámetro
     (setq etqs (ihs:pz-etqs e))
     (foreach r runs
       (setq nuevo (ihs:pz-trozo e (car r) (cadr r)))
       (ihs:setdata7 nuevo (nth 0 d) (nth 1 d) (caddr r) (nth 3 d) (nth 4 d) (nth 5 d) (nth 6 d))
       (ihs:q-put nuevo (ihs:pz-qmax rng (car r) (cadr r)))
       (if fj (ihs:fijo-put nuevo T))
       (if etqs (ihs:auto-etq nuevo T nil)))
     (foreach x etqs (entdel x))
     (entdel e)
     (setq ch 1 dv 1))
    (T  ;; arcos / polilíneas 3D: el mayor diámetro
     (setq mx (caddr (car runs)))
     (foreach r runs (if (> (atof (caddr r)) (atof mx)) (setq mx (caddr r))))
     (if (/= mx (nth 2 d))
       (progn (ihs:setdata e (nth 0 d) (nth 1 d) mx (nth 3 d) (nth 4 d)) (setq ch 1)))
     (ihs:q-put e (ihs:pz-qmax rng -1e99 1e99))))
  (list ch dv))

;; marca de revisión
(defun ihs:pz-marca (p txt / lay)
  (setq lay (ihs:capa "IHS-REVISAR" 1 "Continuous" 35 "Marcas de revision del calculo (no se imprime)"))
  (vl-catch-all-apply 'vla-put-plottable (list (vla-item (vla-get-layers (ihs:doc)) lay) :vlax-false))
  (ihs:circ p (* 4.0 (ihs:fe)) lay)
  (if txt (ihs:txt (polar p (/ pi 4) (* 4.5 (ihs:fe))) (* 0.8 (ihs:txh)) 0.0 txt lay "BL")))

(defun ihs:pz-borrar-marcas (/ ss i)
  (if (setq ss (ssget "_X" '((8 . "IHS-REVISAR"))))
    (progn (setq i 0) (repeat (sslength ss) (entdel (ssname ss i)) (setq i (1+ i))))))

(defun ihs:pz-nivel-id (id nivs)
  (cond ((not nivs) (ihs:nivel-de '(0 0) nil))
        (T (car (vl-remove-if-not '(lambda (n) (= (nth 1 n) id)) nivs)))))

;;; ---------------------------------------------------------------------------
;;;  Comando IHSCALCULAR
;;; ---------------------------------------------------------------------------
(defun c:IHSCALCULAR () (ihs:start '()) (ihs:simb-actualizar) (ihs:pz-calcular) (vl-catch-all-apply 'ihs:tv-diam nil) (ihs:end))

(defun ihs:pz-calcular (/ ok nivs tmp fin fout docx hidro base motor cmd sh rc res st l porent e
                        piezas ch dv malos regs msgs sisres n p rows tab nmal txt op
                        abrir nod)
  (setq motor (ihs:motor) ok T)
  (if (= motor "")
    (progn (princ "\nNo se encontró ihs_puente.exe. Ubíquelo ahora (queda guardado).")
           (setq motor (ihs:motor-elegir))))
  (if (= motor "") (progn (princ "\nCálculo cancelado: falta el motor.") (setq ok nil)))
  (if ok (ihs:pz-calcular2 motor)))

;; ¿la selección tiene tuberías de agua fría o caliente?
(defun ihs:pz-sel-agua (ss / i r d)
  (setq i 0)
  (repeat (sslength ss)
    (if (and (not r) (setq d (ihs:getdata (ssname ss i))) (member (car d) '("AF" "AC" "RAC" "AT")))
      (setq r T))
    (setq i (1+ i)))
  r)

(defun ihs:pz-calcular2 (motor / ok nivs tmp fin fout base op docx hidro st zona)
  (setq nivs (ihs:niveles) *ihs-pz-sel* nil *ihs-pz-zona* nil)
  (if (and (not *ihs-api*)
           (progn (initget "Todo Seleccionar")
                  (= "Seleccionar" (getkword "\nCalcular [Todo el dibujo/Seleccionar un edificio o zona] <Todo>: "))))
    (progn
      (princ "\nSeleccione la red a calcular (tuberías, salidas, fuente y accesorios de ese edificio): ")
      (setq *ihs-pz-sel* (ssget))
      (if (not *ihs-pz-sel*) (princ "\nNo seleccionó nada: se calcula todo el dibujo."))
      (if *ihs-pz-sel*
        (progn
          (setq zona (getstring T (strcat "\nNombre del edificio o zona para la memoria <" (ihs:cfg "PZZONA" "Edificio A") ">: ")))
          (if (= zona "") (setq zona (ihs:cfg "PZZONA" "Edificio A")))
          (ihs:setcfg "PZZONA" zona)
          (setq *ihs-pz-zona* zona)
          ;; dotación y cisterna solo sirven para el agua: si la selección no tiene A.F./A.C. no se preguntan
          (if (ihs:pz-sel-agua *ihs-pz-sel*)
            (ihs:zona-datos zona)
            (princ "\nLa selección no tiene agua fría ni caliente: no se piden dotación ni cisterna."))))))
  ;; API: zona por handles (opción "seleccion"), con sus datos de dotación sin preguntar
  (if (and *ihs-api* (ihs:api-opc "seleccion" nil)) (progn (ihs:api-zona) (setq zona *ihs-pz-zona*)))
  (if (not (ihs:pz-revisar-ids)) (exit))
  (if (not nivs)
    (princ "\nSin marcos de planta (IHSNIVELES): todo se calcula como un solo nivel con base en 0,0."))
  (if (ihs:cfg "GASREN" nil)
    (princ "\nGas en baja presión: Renouard lineal (no es el método de la NOM-004; se cambia en IHSCONFIG)."))
  (if (> (ihs:cfg "PMINPROY" 0.0) 0)
    (princ (strcat "\nPresión mínima de proyecto en muebles: " (ihs:num-txt (ihs:cfg "PMINPROY" 0.0))
                   " m.c.a. (se cambia en IHSCONFIG).")))
  (setq tmp (strcat (getenv "TEMP") "\\")
        fin (strcat tmp "ihs_red.json")
        fout (strcat tmp "ihs_resultado.txt"))
  (setq base (if (= (getvar "DWGTITLED") 1)
               (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")))
               (strcat tmp "IHS_proyecto")))
  (setq op (if *ihs-api*
             (if (ihs:api-sino (ihs:api-opc "memoria" T)) "Si" "No")
             (progn (initget "Si No")
                    (getkword "\n¿Generar memoria de cálculo Word y archivo .hidro? [Si/No] <Si>: "))))
  (if zona (setq base (strcat base "_" (ihs:nombre-archivo zona))))
  (if (/= op "No")
    (setq docx (strcat base "_memoria.docx") hidro (strcat base ".hidro"))
    (setq docx "-" hidro "-"))
  ;; 1) exportar
  (setq st (ihs:pz-exportar fin nivs))
  (setq *ihs-api-export* st)
  (princ (strcat "\nRed exportada: " (itoa (car st)) " tubería(s), " (itoa (cadr st)) " símbolo(s)."
                 (if (> (caddr st) 0) (strcat " " (itoa (caddr st)) " tubería(s) fuera de los marcos de planta.") "")))
  (setq ok (> (car st) 0))
  (if (not ok) (princ "\nNo hay tuberías IHS que calcular."))
  (if ok (ihs:pz-correr motor fin fout docx hidro nivs))
  (setq *ihs-pz-sel* nil *ihs-pz-zona* nil))

;; presión de una toma: "20 m.c.a." -> 20 ; "2 kg/cm2" -> 20
(defun ihs:pres-mca (s / v)
  (if (and s (/= s ""))
    (progn
      (setq v (atof (vl-string-translate "," "." (vl-string-left-trim "P= " (strcase s)))))
      (if (wcmatch (strcase s) "*KG*") (* v 10.0) v))
    0.0))
;; texto apto para nombre de archivo
(defun ihs:nombre-archivo (s)
  (vl-list->string (mapcar '(lambda (c) (if (member c (vl-string->list "\\/:*?\"<>| ")) 95 c)) (vl-string->list s))))

(defun ihs:pz-correr (motor fin fout docx hidro nivs / ok cmd sh rc res l porent e piezas ch dv malos regs msgs
                      sisres n p rows txt abrir nod nmal)
  ;; 2) ejecutar el motor
  (if (findfile fout) (vl-file-delete fout))
  (setq cmd (if (wcmatch (strcase motor) "*.PY")
              (strcat (ihs:reg-get "PYTHON" "python") " \"" motor "\"")
              (strcat "\"" motor "\"")))
  (setq cmd (strcat cmd " \"" fin "\" \"" fout "\" \"" docx "\" \"" hidro "\""
                    (if (ihs:unicode-p) " utf8" " ansi")))
  (princ "\nCalculando con Instalaciones NTC...")
  (setq sh (vlax-create-object "WScript.Shell"))
  (setq rc (vl-catch-all-apply 'vlax-invoke-method (list sh 'Run cmd 0 :vlax-true)))
  (setq ok (findfile fout))
  (if (not ok) (princ (strcat "\nEl motor no respondió. Revise IHSMOTOR. Comando: " cmd)))
  (if (and (not ok) *ihs-api*) (ihs:api-aviso (strcat "El motor no respondió. Comando: " cmd)))
  ;; 3) leer resultados
  (if ok (setq res (ihs:pz-leer fout)))
  (if (and ok (/= (car (car res)) "OK"))
    (progn
      (setq ok nil)
      (princ (strcat "\nError del motor: " (cadr (car res))))
      (if *ihs-api* (ihs:api-aviso (strcat "Error del motor: " (cadr (car res)))))
      (foreach l (cdr res) (if (= (car l) "MSG") (princ (strcat "\n  " (last l)))))))
  (if ok (ihs:pz-aplicar res nivs sh))
  (vlax-release-object sh))

(defun ihs:pz-aplicar (res nivs sh / l porent e piezas ch dv malos regs msgs sisres n p rows txt abrir nod nmal
                       hidro marks bombas)
  (setq *ihs-pz-opcs* nil)
  (ihs:pz-borrar-marcas)
  (foreach l res
    (cond
      ((= (car l) "T")
       ;; T|ref|seg|t0|t1|diam|mat|Q|v|ok|pend|xa|ya|xb|yb|nivel|L|vertical|dmm|matnombre
       (if (/= (nth 18 l) "")
         (setq porent (ihs:pz-agregar porent (nth 1 l)
                        (list (atoi (nth 2 l)) (atof (nth 3 l)) (atof (nth 4 l)) (nth 18 l) (atof (nth 7 l))))))
       (if (= (nth 9 l) "0")
         (setq malos (cons l malos))))
      ((= (car l) "REG") (setq regs (cons l regs)))
      ((= (car l) "MSG") (setq msgs (cons l msgs)))
      ((= (car l) "SIS") (setq sisres (cons l sisres)))
      ((= (car l) "NOD") (setq nod (cons l nod)))
      ((= (car l) "MARK") (setq marks (cons l marks)))
      ((= (car l) "DOCX") (setq abrir (cons (cadr l) abrir)))
      ((= (car l) "BOMBA") (setq bombas (cons l bombas)))
      ((= (car l) "OPC") (setq *ihs-pz-opcs* (cons l *ihs-pz-opcs*)))
      ((= (car l) "ALM") (ihs:zona-guardar l))
      ((= (car l) "HIDRO") (setq hidro (cadr l)))))
  ;; 4) aplicar diámetros
  (setq ch 0 dv 0)
  (foreach x porent
    (setq e (handent (car x)))
    (if (and e (entget e) (ihs:getdata e))
      (progn
        (setq piezas (ihs:pz-aplicar-ent e (cdr x)))
        (setq ch (+ ch (car piezas)) dv (+ dv (cadr piezas))))))
  (ihs:actualizar-etq T)
  ;; marcas en tramos que no cumplen y en muebles sin presión suficiente
  (setq nmal 0)
  (foreach l malos
    (if (setq n (ihs:pz-nivel-id (nth 15 l) nivs))
      (progn
        (ihs:pz-marca (ihs:mid (ihs:pz-dib (atof (nth 11 l)) (atof (nth 12 l)) n)
                               (ihs:pz-dib (atof (nth 13 l)) (atof (nth 14 l)) n))
                      (strcat "REVISAR v=" (nth 8 l) " m/s"))
        (setq nmal (1+ nmal)))))
  (foreach l nod
    (if (and (= (nth 6 l) "0") (setq n (ihs:pz-nivel-id (nth 2 l) nivs)))
      (progn
        (ihs:pz-marca (ihs:pz-dib (atof (nth 3 l)) (atof (nth 4 l)) n)
                      (strcat "P=" (nth 5 l) " m.c.a."))
        (setq nmal (1+ nmal)))))
  ;; tramos que el informe nombra (sin fuente, sin calentador, retorno sin calentador)
  (foreach l marks
    (if (setq n (ihs:pz-nivel-id (nth 1 l) nivs))
      (progn
        (ihs:pz-marca (ihs:pz-dib (atof (nth 2 l)) (atof (nth 3 l)) n) (nth 4 l))
        (setq nmal (1+ nmal)))))
  (princ (strcat "\nDiámetros aplicados: " (itoa ch) " tubería(s) modificada(s), " (itoa dv)
                 " dividida(s) por cambio de diámetro."
                 (if (> nmal 0) (strcat " " (itoa nmal) " punto(s) a revisar en la capa IHS-REVISAR.") "")))
  ;; 5) tabla de registros
  (if regs
    (progn
      (setq regs (reverse regs) rows nil n 0)
      (foreach r regs
        (setq n (1+ n))
        (setq rows (cons (list (strcat "R-" (itoa n)) (cond ((nth 2 (ihs:pz-nivel-id (nth 2 r) nivs))) ((nth 2 r)))
                               (nth 6 r) (rtos (atof (nth 5 r)) 2 2) (nth 7 r) (nth 8 r))
                         rows)))
      (princ (strcat "\nRegistros calculados: " (itoa n) "."))
      (if (setq p (if *ihs-api* (ihs:api-tabla-pt) (ihs:pedir-tabla)))
        (ihs:tabla p (cond ((vl-every '(lambda (r) (= (nth 1 r) "pluv")) regs) "REGISTROS PLUVIALES (CÁLCULO)")
                           ((vl-some '(lambda (r) (= (nth 1 r) "pluv")) regs) "REGISTROS SANITARIOS Y PLUVIALES (CÁLCULO)")
                           ("REGISTROS SANITARIOS (CÁLCULO)"))
                   '(("REG." 14 "MC") ("NIVEL" 30 "ML") ("MEDIDA (cm)" 24 "MC") ("PROF. (m)" 18 "MC")
                     ("LLEGA A" 26 "MC") ("DIST. (m)" 16 "MC"))
                   (reverse rows)))))
  ;; 6) informe
  (setq txt nil)
  (foreach s (reverse sisres)
    (setq txt (cons (strcat (strcase (nth 1 s)) (if (= (nth 2 s) "1") "  OK  " "  REVISAR  ") (nth 4 s)) txt)))
  (foreach m (reverse msgs)
    (setq txt (cons (strcat "[" (nth 1 m) "] " (nth 2 m) ": " (nth 3 m)) txt)))
  (foreach l (reverse nod)
    (setq txt (cons (strcat "[" (nth 1 l) "] mueble " (nth 7 l) "  P = " (nth 5 l) " m.c.a."
                            (if (= (nth 6 l) "0") "  (insuficiente)" ""))
                    txt)))
  (if (and txt *ihs-api*) (setq *ihs-api-informe* (reverse txt) txt nil))
  (if txt
    (ihs:dlg-lista "Resultados del motor Instalaciones NTC" (reverse txt)
                   (strcat (itoa ch) " tubería(s) con diámetro nuevo"
                           (if (and abrir (findfile (car abrir))) "  |  memoria Word generada" ""))))
  ;; bomba colocada contra la requerida
  (if bombas (ihs:pz-revisar-bombas (reverse bombas)))
  ;; resultado para la API
  (if *ihs-api*
    (setq *ihs-api-calc-res*
           (list (cons "tuberias_cambiadas" ch) (cons "tuberias_divididas" dv) (cons "puntos_revisar" nmal)
                 (cons "registros" (length regs))
                 (cons "memoria" (if (and abrir (findfile (car abrir))) (car abrir)))
                 (cons "hidro" (if (and hidro (findfile hidro)) hidro))
                 (cons "sistemas" (mapcar '(lambda (s) (ihs:api-obj (list (cons "sistema" (nth 1 s))
                                                                          (cons "ok" (if (= (nth 2 s) "1") T 'FALSE))
                                                                          (cons "texto" (nth 4 s)))))
                                          (reverse sisres))))))
  ;; 7) abrir memoria
  (if (and (not *ihs-api*) abrir (findfile (car abrir)))
    (progn
      (initget "Si No")
      (if (= "Si" (getkword (strcat "\n¿Abrir la memoria de cálculo " (car abrir) "? [Si/No] <No>: ")))
        (vlax-invoke-method sh 'Run (strcat "\"" (car abrir) "\"") 1 :vlax-false))))
  (if (and hidro (findfile hidro))
    (progn
      (princ (strcat "\nProyecto para Instalaciones NTC: " hidro))
      (if (not *ihs-api*) (ihs:ntc-abrir sh hidro)))))

;; Instalaciones NTC (interfaz gráfica) junto al puente, en motor\dist o la que se eligió antes
(defun ihs:ntc-exe (/ f m d)
  (setq f (ihs:reg-get "NTCEXE" ""))
  (if (and (/= f "") (findfile f))
    f
    (progn
      (setq m (ihs:motor) d (if (/= m "") (vl-filename-directory m) ""))
      ;; ojo: cada cláusula debe devolver la RUTA (findfile), no T
      (cond ((and (/= d "") (setq f (findfile (strcat d "\\InstalacionesNTC.exe")))) f)
            ((and (/= d "") (setq f (findfile (strcat d "\\dist\\InstalacionesNTC.exe")))) f)
            ((and (/= d "") (wcmatch (strcase m) "*.PY") (setq f (findfile (strcat d "\\app.py")))) f)
            ((ihs:buscar-junto '("InstalacionesNTC.exe")))
            ((findfile "InstalacionesNTC.exe"))))))

;; pregunta si se abre la red recién calculada en Instalaciones NTC para revisarla en forma gráfica
(defun ihs:ntc-abrir (sh hidro / k x)
  (ihs:paso "abrir Instalaciones NTC")
  (initget "Si No Ubicar")
  (setq k (getkword "\n¿Abrir la red en Instalaciones NTC (velocidades, presiones y tablas)? [Si/No/Ubicar el programa] <No>: "))
  (if (= k "Ubicar")
    (if (setq x (getfiled "Ubique InstalacionesNTC.exe" (ihs:motor) "exe" 8))
      (progn (ihs:reg-put "NTCEXE" x) (setq k "Si"))))
  (if (= k "Si")
    (if (setq x (ihs:ntc-exe))
      (progn
        (vl-catch-all-apply 'vlax-invoke-method
          (list sh 'Run
                (if (wcmatch (strcase x) "*.PY")
                  (strcat "\"" (ihs:reg-get "PYTHON" "python") "\" \"" x "\" \"" hidro "\"")
                  (strcat "\"" x "\" \"" hidro "\""))
                1 :vlax-false))
        (princ "\nAbriendo Instalaciones NTC. Los cambios que haga ahí no regresan al dibujo: para eso cambie el dibujo y vuelva a calcular."))
      (princ "\nNo se encontró InstalacionesNTC.exe junto a ihs_puente.exe. Use la opción Ubicar la próxima vez."))))

;; agrega una pieza a la lista por entidad ((handle pieza ...) ...)
(defun ihs:pz-agregar (al h pz / x)
  (if (setq x (assoc h al))
    (subst (cons h (cons pz (cdr x))) x al)
    (cons (list h pz) al)))

;;; IHSCALENTADOR - olvida el calentador escogido para que IHSCALCULAR vuelva a mostrar la ventana
(defun c:IHSCALENTADOR (/ s e n)
  (ihs:start '())
  (setq n 0)
  (while (setq s (entsel "\nSeleccione el calentador (símbolo o salida) <salir>: "))
    (setq e (car s))
    (if (ihs:bom-val (ihs:bom-get e) "SEL" nil)
      (progn (ihs:bom-put e (ihs:bom-cambiar (ihs:bom-get e) "SEL" "")) (setq n (1+ n))
             (princ "\nListo: al recalcular se vuelve a preguntar el modelo."))
      (princ "\nEse objeto no tiene calentador escogido.")))
  (ihs:end))

;;; ---- 46_criterios.lsp ----
;;; ===========================================================================
;;;  CRITERIOS DE CÁLCULO (IHSCRITERIOS, también desde IHSCONFIG)
;;;   Archivo GENERADO por tools/gen_criterios.py desde motor/catalogos.py: no editar a mano.
;;;   Cada criterio cambiado se guarda en el dibujo como «P:clave» y se manda al motor en «parametros».
;;; ===========================================================================
(setq *ihs-criterios*
  (list
    (list "Agua"
     (list "norma" "Norma (0 práctica general, 1 INIFED, 2 NTC CDMX)" 0.0)
     (list "friccion_agua" "Fricción en agua (0 Darcy-Weisbach, 1 Manning)" 0.0)
     (list "vmax_af" "Velocidad máxima agua fría (m/s)" 2.0)
     (list "vmax_ac" "Velocidad máxima agua caliente (m/s)" 2.0)
     (list "vmax_pci" "Velocidad máxima contra incendio (m/s)" 3.0)
     (list "ploc_af" "Pérdidas locales agua fría (% de fricción)" 25.0)
     (list "ploc_ac" "Pérdidas locales agua caliente (%)" 25.0)
     (list "ploc_pci" "Pérdidas locales contra incendio (%)" 20.0)
     (list "di_min" "Diámetro interior mínimo (mm)" 12.0)
     (list "nu_af" "Viscosidad agua fría (m²/s)" 1.01e-6)
     (list "nu_ac" "Viscosidad agua caliente (m²/s)" 4.75e-7)
     (list "dp_calentador" "Pérdida en el calentador (m.c.a.)" 2.0))
    (list "Normativa (INIFED, NTC CDMX) y avisos"
     (list "vmax_flux" "Velocidad máxima con fluxómetro, INIFED (m/s)" 3.0)
     (list "n_agua" "n de Manning para agua a presión" 0.009)
     (list "p_reductora" "Presión para válvula reductora (m.c.a.)" 40.0)
     (list "l_retorno" "Longitud para retorno de agua caliente (m)" 25.0)
     (list "vent_extra" "Ventilación: longitud adicional sobre la bajada (m)" 1.0)
     (list "area_construida" "Área construida para hidrantes simultáneos, NTC (m²)" 0.0))
    (list "Almacenamiento y bombeo"
     (list "alm_dias_tinaco" "Reserva en tinaco por gravedad (días)" 1.0)
     (list "bomba_eta" "Eficiencia de la bomba (%)" 60.0)
     (list "bomba_dif" "Hidroneumático: diferencial arranque-paro (m.c.a.)" 14.0)
     (list "bomba_arranques" "Hidroneumático: arranques por hora para el tanque precargado" 20.0)
     (list "vv_q_min" "Presión constante (variador): gasto mínimo, un mueble (l/min)" 6.0))
    (list "Calentador"
     (list "cal_servicios" "Calentador de paso: servicios simultáneos (0 = automático)" 0.0)
     (list "cal_dT_paso" "Calentador de paso: incremento de temperatura (°C)" 25.0)
     (list "cal_dT_dep" "Calentador de depósito: incremento de temperatura (°C)" 45.0)
     (list "cal_eficiencia" "Eficiencia del calentador (%)" 80.0))
    (list "Retorno de agua caliente"
     (list "ret_aislado" "Retorno: red de ida aislada (1 sí, 0 no)" 1.0)
     (list "ret_T_agua" "Retorno: temperatura del agua (°C)" 55.0)
     (list "ret_T_amb" "Retorno: temperatura ambiente (°C)" 20.0)
     (list "ret_dT" "Retorno: caída de temperatura permitida (°C)" 5.0)
     (list "ret_q_min" "Retorno: gasto mínimo de recirculación (l/min)" 2.0)
     (list "ret_vmax" "Retorno: velocidad máxima (m/s)" 1.0)
     (list "ret_di_min" "Retorno: diámetro interior mínimo (mm)" 12.0)
     (list "ret_h_extra" "Retorno: carga adicional por válvulas (m)" 1.0))
    (list "Alturas de tubería"
     (list "h_af" "Altura de tubería AF sobre piso (m)" 0.3)
     (list "h_ac" "Altura de tubería AC sobre piso (m)" 0.3)
     (list "h_san" "Altura de tubería sanitaria (m)" -0.3)
     (list "h_pluv" "Altura de tubería pluvial (m)" -0.2)
     (list "h_gas" "Altura de tubería de gas (m)" 0.3)
     (list "h_pci" "Altura de tubería contra incendio (m)" 2.6))
    (list "Sanitario y pluvial"
     (list "pend_san" "Pendiente sanitaria por omisión (%)" 2.0)
     (list "pend_pluv" "Pendiente pluvial por omisión (%)" 1.0)
     (list "reg_dist_max" "Distancia máxima entre registros (m)" 10.0)
     (list "car_ciclo" "Cárcamo: ciclo mínimo de la bomba (min)" 15.0)
     (list "car_eta" "Cárcamo: eficiencia de la bomba (%)" 50.0)
     (list "car_dmin" "Cárcamo: diámetro mínimo de impulsión (mm)" 50.0)
     (list "car_h_extra" "Cárcamo: carga adicional (m)" 1.5)
     (list "lluvia_C" "Coeficiente de escurrimiento C" 0.95)
     (list "pluv_llenado" "Tirante de diseño pluvial y/D" 0.75))
    (list "Gas"
     (list "gas_metodo_alta" "Método alta presión (0 = NOM factor Fa, 1 = Renouard)" 0.0)
     (list "gas_P_baja_LP" "Presión baja regulada LP sin medidor (g/cm²)" 27.91)
     (list "gas_P_baja_LP_med" "Presión baja regulada LP con medidor (g/cm²)" 29.16)
     (list "gas_P_baja_GN" "Presión baja regulada natural (g/cm²)" 18.0)
     (list "gas_dp_baja" "Caída máxima baja presión sin medidor (%)" 5.0)
     (list "gas_dp_baja_med" "Caída máxima baja presión con medidor (%)" 9.0)
     (list "gas_dp_alta" "Caída máxima alta presión (%)" 10.0)
     (list "gas_PCS_LP" "Poder calorífico LP (kWh/m³)" 26.04)
     (list "gas_PCS_GN" "Poder calorífico natural (kWh/m³)" 10.5)
     (list "gas_S_LP" "Densidad relativa LP" 1.52)
     (list "gas_S_GN" "Densidad relativa natural" 0.6)
     (list "gas_vmax_alta" "Velocidad máxima alta presión (m/s)" 20.0)
     (list "pole_C" "Constante para Fb fuera de tabla (Fb = C/D^5, D en cm)" 2.314))
    (list "Colores en el plano"
     (list "ver_va1" "Agua: velocidad baja hasta (m/s)" 0.5)
     (list "ver_va2" "Agua: velocidad recomendable hasta (m/s)" 1.5)
     (list "ver_va3" "Agua: velocidad alta hasta (m/s)" 2.0)
     (list "ver_vd1" "Desagüe: velocidad de autolimpieza (m/s)" 0.6)
     (list "ver_vd2" "Desagüe: velocidad máxima (m/s, MAPAS tabla 3.2)" 5.0)
     (list "ver_vg1" "Gas: velocidad baja hasta (m/s)" 5.0)
     (list "ver_vg2" "Gas: velocidad media hasta (m/s)" 10.0)
     (list "ver_vg3" "Gas: velocidad máxima (m/s)" 20.0)
     (list "ver_p1" "Agua: presión insuficiente bajo (m.c.a.)" 3.0)
     (list "ver_p2" "Agua: presión baja hasta (m.c.a.)" 7.0)
     (list "ver_p3" "Agua: presión adecuada hasta (m.c.a.)" 25.0)
     (list "ver_p4" "Agua: presión alta hasta (m.c.a.)" 40.0))))

;;; ---- 47_nicho.lsp ----
;;; ===========================================================================
;;;  IHSNICHO - centro / nicho de medidores para edificios (agua fría o gas)
;;;  Dibuja el cabezal común, una salida por departamento con su medidor y su
;;;  clave (D-101, D-102...) y el marco del nicho. Para el cálculo, cada medidor
;;;  es un accesorio con su pérdida al inicio de la línea del departamento; la
;;;  alimentación del cabezal debe venir de la toma, el tinaco o el tanque.
;;;  Opción Ampliar: agrega medidores a un nicho ya dibujado.
;;;  El texto de la clave queda ligado a su salida: al cambiar la clave del
;;;  tramo (IHSASIGNAR, IHSCLAVE...) el texto se actualiza solo.
;;; ===========================================================================

;; "D-101, D-104 ,L-3" -> ("D-101" "D-104" "L-3")
(defun ihs:nicho-split (s / r p)
  (setq r '())
  (while (setq p (vl-string-search "," s))
    (setq r (cons (substr s 1 p) r) s (substr s (+ p 2))))
  (setq r (reverse (cons s r)))
  (vl-remove "" (mapcar '(lambda (x) (strcase (vl-string-trim " " x))) r)))

;; lista de n claves: las escritas (separadas por coma) y, si faltan, las siguientes en orden
(defun ihs:nicho-claves (s n / l r)
  (setq l (ihs:nicho-split s) r '())
  (if (not l) (setq l (list "D-101")))
  (while (< (length r) n)
    (setq r (cons (if l (car l) (ihs:clave-sig (car r))) r)
          l (cdr l)))
  (reverse r))

(defun ihs:pedir-claves (n / d s)
  (setq d (ihs:cfg "NICHOCL" "D-101"))
  (setq s (getstring T (strcat "\nClave del primer departamento, o la lista separada por comas (D-101,D-104,L-3) <" d ">: ")))
  (ihs:nicho-claves (if (= (vl-string-trim " " s) "") d s) n))

;; liga el texto de la clave con su tubería (XDATA IHS_CLTXT en la tubería)
(defun ihs:clave-ligar (st tx)
  (if (not (tblsearch "APPID" "IHS_CLTXT")) (regapp "IHS_CLTXT"))
  (entmod (append (entget st) (list (list -3 (list "IHS_CLTXT" (cons 1005 (cdr (assoc 5 (entget tx))))))))))

;; si la tubería tiene un texto de clave ligado, lo pone igual a la clave cl
(defun ihs:clave-sync (e cl / x h tx ed)
  (if (and cl (/= cl "")
           (setq x (cdr (assoc "IHS_CLTXT" (cdr (assoc -3 (entget e '("IHS_CLTXT")))))))
           (setq h (cdr (assoc 1005 x)))
           (setq tx (handent h))
           (setq ed (entget tx))
           (= (cdr (assoc 0 ed)) "TEXT")
           (/= (cdr (assoc 1 ed)) cl))
    (vl-catch-all-apply 'vla-put-textstring (list (vlax-ename->vla-object tx) cl))))

;; una salida: tubería DIS, medidor y texto de clave ligado
(defun ihs:nicho-salida (hi v lon dat clave lay slay blk / ei st tx)
  (setq ei (polar hi v lon))
  (setq st (ihs:pl (list hi ei) nil lay))
  (ihs:setdata7 st (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) "DIS" clave)
  (ihs:insertar blk (polar hi v (* 0.3 lon)) v (ihs:fe) slay nil)
  (setq tx (ihs:txt (polar (polar hi v (* 0.75 lon)) (+ (ihs:legible v) (/ pi 2.0)) (* 0.8 (ihs:fe)))
                    (ihs:txh) (ihs:legible v) clave slay "BC"))
  (ihs:clave-ligar st tx)
  (ihs:nudos st)
  st)

;; marco y título; el marco guarda los datos del nicho para poder ampliarlo
(defun ihs:nicho-marco (p0 ang v lado sep n lon sis sig hdr slay / w0 w1 fr tt)
  (setq w0 (polar p0 v (* -3.0 (ihs:fe)))
        w1 (polar (polar p0 ang (* sep n)) v (+ (* 0.3 lon) (* 3.5 (ihs:fe)))))
  (setq fr (ihs:pl (list w0 (polar w0 ang (* sep n)) w1 (polar w1 (+ ang pi) (* sep n))) T slay))
  (setq tt (ihs:txt (polar (polar w0 ang (/ (* sep n) 2.0)) v (* -1.5 (ihs:fe)))
                    (ihs:txh) (ihs:legible ang)
                    (strcat "NICHO DE MEDIDORES (" (itoa n) ")") slay (if (> lado 0) "TC" "BC")))
  (if (not (tblsearch "APPID" "IHS_NICHO")) (regapp "IHS_NICHO"))
  (entmod (append (entget fr)
                  (list (list -3 (list "IHS_NICHO" (cons 1000 sis) (cons 1070 n) (cons 1040 lon)
                                       (cons 1000 sig) (cons 1000 (cdr (assoc 5 (entget tt))))
                                       (cons 1000 (if hdr (cdr (assoc 5 (entget hdr))) "")))))))
  fr)

(defun ihs:nicho-crear (/ dat sis n claves sep0 sep lon0 lon p0 a ang lado v lay slay blk hdr hs i lado-txt sig)
  (if (setq dat (ihs:dlg-tub nil "Nicho de medidores - cabezal común"))
    (progn
      (setq sis (car dat))
      (if (not (member sis '("AF" "GLP" "GN")))
        (princ "\nEl nicho es para agua fría o para gas: elija A.F., Gas L.P. o Gas natural.")
        (progn
          (initget 6)
          (setq n (getint (strcat "\nNúmero de medidores <" (itoa (ihs:cfg "NICHON" 4)) ">: ")))
          (if (not n) (setq n (ihs:cfg "NICHON" 4)))
          (ihs:setcfg "NICHON" n)
          (setq claves (ihs:pedir-claves n))
          (setq sep0 (ihs:cfg "NICHOSEP" (max (* 0.30 (ihs:u)) (* 8.0 (ihs:fe))))
                lon0 (ihs:cfg "NICHOLON" (max (* 0.60 (ihs:u)) (* 16.0 (ihs:fe)))))
          (initget 6)
          (setq sep (getdist (strcat "\nSeparación entre medidores <" (rtos sep0 2 2) ">: ")))
          (if (not sep) (setq sep sep0))
          (initget 6)
          (setq lon (getdist (strcat "\nLongitud de cada salida (del cabezal al final de la línea) <" (rtos lon0 2 2) ">: ")))
          (if (not lon) (setq lon lon0))
          (ihs:setcfg "NICHOSEP" sep) (ihs:setcfg "NICHOLON" lon)
          (if (setq p0 (getpoint "\nPunto donde llega la alimentación al cabezal: "))
            (progn
              (setq a (getangle p0 "\nDirección del cabezal <0>: "))
              (setq ang (+ (if a a 0.0) (angle '(0 0 0) (getvar "UCSXDIR"))))
              (initget "Izquierda Derecha")
              (setq lado-txt (getkword "\nLas salidas van a la [Izquierda/Derecha] del cabezal <Izquierda>: "))
              (setq lado (if (= lado-txt "Derecha") -1.0 1.0)
                    v (+ ang (* lado (/ pi 2.0)))
                    p0 (ihs:3d (ihs:w p0))
                    lay (ihs:capa-sis sis)
                    slay (ihs:capa-extra (if (= sis "AF") "IH-SIMB" "IG-SIMB"))
                    blk (if (= sis "AF") "IHS_MED" "IHS_MEDGASN"))
              ;; cabezal
              (ihs:paso "nicho: cabezal")
              (setq hs nil i 0)
              (repeat n (setq hs (cons (polar p0 ang (* sep (+ i 0.5))) hs) i (1+ i)))
              (setq hs (reverse hs))
              (setq hdr (ihs:pl (list p0 (last hs)) nil lay))
              (ihs:setdata7 hdr (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) "GEN" "")
              (if (nth 5 dat) (ihs:etiquetar hdr (polar p0 ang (* 0.25 sep))))
              ;; salidas por departamento
              (ihs:paso "nicho: salidas")
              (setq i 0)
              (foreach hi hs
                (ihs:nicho-salida hi v lon dat (nth i claves) lay slay blk)
                (setq i (1+ i)))
              (setq sig (ihs:clave-sig (last claves)))
              (ihs:setcfg "NICHOCL" sig)
              (ihs:paso "nicho: marco")
              (ihs:nicho-marco p0 ang v lado sep n lon sis sig hdr slay)
              (ihs:marcar-nudos)
              (princ (strcat "\nNicho con " (itoa n) " medidores (" (car claves) " a " (last claves) ")."
                             " Continúe cada línea con IHSTUB desde el extremo de su salida."
                             (if (= sis "AF")
                               " La alimentación del cabezal debe venir de la toma, el tinaco o el equipo de bombeo."
                               " La alimentación del cabezal debe venir del tanque (L.P.) o de la acometida / medidor de la compañía (G.N.)."))))))))))

;; agrega medidores a un nicho existente (seleccionando su marco)
(defun ihs:nicho-ampliar (/ s fr ed x pts p0 ang v lado sep n lon sis sig tt hdr dat m claves lay slay blk hs i ext)
  (setq s (entsel "\nSeleccione el marco del nicho de medidores: "))
  (cond
    ((not s) nil)
    ((not (setq x (cdr (assoc "IHS_NICHO" (cdr (assoc -3 (entget (car s) '("IHS_NICHO"))))))))
     (princ "\nEso no es el marco de un nicho dibujado con IHSNICHO (versión 1.4 o posterior). Para un nicho anterior bórrelo y vuelva a dibujarlo con el número total de medidores."))
    (T
     (setq fr (car s) ed (entget fr)
           pts (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= (car g) 10)) ed))
           pts (mapcar '(lambda (p) (list (car p) (cadr p) 0.0)) pts))
     (setq sis (cdr (nth 0 x)) n (cdr (nth 1 x)) lon (cdr (nth 2 x)) sig (cdr (nth 3 x))
           tt (handent (cdr (nth 4 x))) hdr (if (/= (cdr (nth 5 x)) "") (handent (cdr (nth 5 x)))))
     ;; geometría a partir del marco (sigue al nicho si lo movieron, giraron o reflejaron)
     (setq ang (angle (nth 0 pts) (nth 1 pts))
           sep (/ (distance (nth 0 pts) (nth 1 pts)) n)
           v (angle (nth 1 pts) (nth 2 pts))
           lado (if (equal (rem (+ (- v ang) (* 4 pi)) (* 2 pi)) (/ pi 2.0) 0.1) 1.0 -1.0)
           p0 (polar (nth 0 pts) v (* 3.0 (ihs:fe))))
     ;; datos del cabezal
     (setq dat (if (and hdr (entget hdr)) (ihs:getdata hdr)))
     (if (not dat)
       (setq dat (ihs:dlg-tub nil "Nicho de medidores - datos del cabezal")))
     (if dat
       (progn
         (initget 6)
         (setq m (getint "\nMedidores a agregar <2>: "))
         (if (not m) (setq m 2))
         (ihs:setcfg "NICHOCL" sig)
         (setq claves (ihs:pedir-claves m))
         (setq lay (ihs:capa-sis sis)
               slay (ihs:capa-extra (if (= sis "AF") "IH-SIMB" "IG-SIMB"))
               blk (if (= sis "AF") "IHS_MED" "IHS_MEDGASN"))
         (setq hs nil i n)
         (repeat m (setq hs (cons (polar p0 ang (* sep (+ i 0.5))) hs) i (1+ i)))
         (setq hs (reverse hs))
         ;; prolonga el cabezal desde la última salida
         (ihs:paso "nicho: ampliar cabezal")
         (setq ext (ihs:pl (list (polar p0 ang (* sep (- n 0.5))) (last hs)) nil lay))
         (ihs:setdata7 ext (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) "GEN" "")
         (ihs:paso "nicho: salidas nuevas")
         (setq i 0)
         (foreach hi hs
           (ihs:nicho-salida hi v lon dat (nth i claves) lay slay blk)
           (setq i (1+ i)))
         (setq sig (ihs:clave-sig (last claves)))
         (ihs:setcfg "NICHOCL" sig)
         ;; marco y título nuevos
         (entdel fr)
         (if (and tt (entget tt)) (entdel tt))
         (ihs:nicho-marco p0 ang v lado sep (+ n m) lon sis sig (if (and hdr (entget hdr)) hdr ext) slay)
         (ihs:marcar-nudos)
         (princ (strcat "\nNicho ampliado a " (itoa (+ n m)) " medidores (nuevos: " (car claves) " a " (last claves) ")."
                        " Revise que nada estorbe donde se alargó el cabezal.")))))))

(defun c:IHSNICHO (/ k)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Nuevo Ampliar")
  (setq k (getkword "\nNicho de medidores [Nuevo/Ampliar uno existente] <Nuevo>: "))
  (if (= k "Ampliar")
    (ihs:nicho-ampliar)
    (progn
      (princ "\nElija en el cuadro el sistema (A.F., Gas L.P. o Gas natural), el material y el Ø del cabezal.")
      (ihs:nicho-crear)))
  (ihs:end))

;;; ---- 48_quitar_revision.lsp ----
;;; ===========================================================================
;;;  IHSQUITAR   : quita la etiqueta o las flechas de una tubería, o un nicho completo
;;;  IHSREVISION : recuadro (esquinas redondeadas), nube o polilínea de revisión en
;;;                rojo True Color, triángulo con número, nota y renglón en la tabla
;;;                REVISIONES del cajetín
;;; ===========================================================================

;; ¿el punto p está dentro del polígono pts? (rayo horizontal)
(defun ihs:dentro (p pts / n i j a b r)
  (setq n (length pts) j (1- n) i 0 r nil)
  (while (< i n)
    (setq a (nth i pts) b (nth j pts))
    (if (and (/= (> (cadr a) (cadr p)) (> (cadr b) (cadr p)))
             (< (car p) (+ (car a) (/ (* (- (car b) (car a)) (- (cadr p) (cadr a))) (- (cadr b) (cadr a))))))
      (setq r (not r)))
    (setq j i i (1+ i)))
  r)

(defun ihs:vertices (e)
  (mapcar '(lambda (g) (list (cadr g) (caddr g) 0.0))
          (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget e))))

;; flechas de flujo (IHS_FLECHA) que están sobre la tubería e
(defun ihs:flechas-de (e / ss i f r p)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq f (ssname ss i) i (1+ i))
        (if (= (ihs:blk-ihs f) "IHS_FLECHA")
          (progn
            (setq p (cdr (assoc 10 (entget f))))
            (if (< (distance (ihs:2d p) (ihs:2d (vlax-curve-getclosestpointto e p))) (* 0.5 (ihs:fe)))
              (setq r (cons f r))))))))
  r)

;; texto de clave ligado a una tubería (IHS_CLTXT)
(defun ihs:cltxt-de (e / x tx)
  (if (and (setq x (cdr (assoc "IHS_CLTXT" (cdr (assoc -3 (entget e '("IHS_CLTXT")))))))
           (setq tx (handent (cdr (assoc 1005 x))))
           (entget tx))
    tx))

(defun ihs:quitar-nicho (/ s fr x pts ss i e d a b ina inb borrar nt nm nx tt k tx)
  (setq s (entsel "\nSeleccione el marco del nicho de medidores: "))
  (cond
    ((not s) nil)
    ((not (setq x (cdr (assoc "IHS_NICHO" (cdr (assoc -3 (entget (car s) '("IHS_NICHO"))))))))
     (princ "\nEso no es el marco de un nicho dibujado con IHSNICHO (v1.4 o posterior)."))
    (T
     (setq fr (car s) pts (ihs:vertices fr) nt 0 nm 0 nx 0)
     ;; tuberías: el cabezal (completo dentro del marco) y las salidas DIS (un extremo dentro)
     (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE") (410 . "Model") (-3 ("IHS")))))
       (progn
         (setq i 0)
         (repeat (sslength ss)
           (setq e (ssname ss i) i (1+ i) d (ihs:getdata e))
           (setq a (vlax-curve-getstartpoint e) b (vlax-curve-getendpoint e)
                 ina (ihs:dentro a pts) inb (ihs:dentro b pts))
           (if (or (and ina inb) (and (or ina inb) (= (nth 5 d) "DIS")))
             (progn
               (setq borrar (cons e borrar) nt (1+ nt))
               (foreach t1 (ihs:pz-etqs e) (setq borrar (cons t1 borrar) nx (1+ nx)))
               (if (setq tx (ihs:cltxt-de e)) (setq borrar (cons tx borrar) nx (1+ nx))))))))
     ;; medidores dentro del marco
     (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
       (progn
         (setq i 0)
         (repeat (sslength ss)
           (setq e (ssname ss i) i (1+ i))
           (if (and (member (ihs:blk-ihs e) '("IHS_MED" "IHS_MEDGASN"))
                    (ihs:dentro (cdr (assoc 10 (entget e))) pts))
             (setq borrar (cons e borrar) nm (1+ nm))))))
     (if (and (setq tt (handent (cdr (nth 4 x)))) (entget tt)) (setq borrar (cons tt borrar) nx (1+ nx)))
     (setq borrar (cons fr borrar))
     (initget "Si No")
     (setq k (getkword (strcat "\nSe borrarán " (itoa nt) " tubería(s), " (itoa nm) " medidor(es), " (itoa nx)
                               " texto(s) y el marco. La línea que alimenta el cabezal se respeta. ¿Borrar? [Si/No] <Si>: ")))
     (if (/= k "No")
       (progn
         (foreach e borrar (if (entget e) (entdel e)))
         (ihs:marcar-nudos)
         (princ "\nNicho borrado."))))))

(defun c:IHSQUITAR (/ k s e l n)
  (ihs:start '())
  (initget "Etiqueta Flecha Nicho")
  (setq k (getkword "\nQuitar [Etiqueta de tubería/Flecha de flujo/Nicho de medidores completo] <Etiqueta>: "))
  (if (not k) (setq k "Etiqueta"))
  (if (= k "Nicho")
    (ihs:quitar-nicho)
    (while (setq s (entsel (strcat "\nSeleccione la tubería " (if (= k "Etiqueta") "(se borran sus etiquetas)" "(se borran sus flechas)")
                                   " <salir>: ")))
      (setq e (car s))
      (if (not (ihs:getdata e))
        (princ "\nEsa no es una tubería IHS.")
        (progn
          (setq l (if (= k "Etiqueta") (ihs:pz-etqs e) (ihs:flechas-de e)) n 0)
          (foreach x l (entdel x) (setq n (1+ n)))
          (princ (strcat "\n" (itoa n) (if (= k "Etiqueta") " etiqueta(s) borrada(s)." " flecha(s) borrada(s).")))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSREVISION
;;; ---------------------------------------------------------------------------
;; capa de revisión: siempre roja True Color 230,0,0 (sale roja aun con monochrome.ctb) e imprimible
(defun ihs:capa-revision (/ lay o tc)
  (setq lay (ihs:capa-extra "I-REVISION"))
  (setq o (vla-item (vla-get-layers (ihs:doc)) lay))
  (setq tc (vla-get-truecolor o))
  (vla-setrgb tc 230 0 0)
  (vla-put-truecolor o tc)
  (if (tblsearch "LTYPE" "IHS_REV") (vl-catch-all-apply 'vla-put-linetype (list o "IHS_REV")))
  (vl-catch-all-apply 'vla-put-plottable (list o :vlax-true))
  lay)

;; polilínea con vértices y abultamientos ((x y bulge) ...)
(defun ihs:pl-bulge (vs cerr lay)
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
            (cons 90 (length vs)) (cons 70 (if cerr 1 0)) '(43 . 0.0))
      (apply 'append (mapcar '(lambda (v) (list (list 10 (car v) (cadr v)) (cons 42 (caddr v)))) vs))))
  (entlast))

;; rectángulo con esquinas redondeadas de radio r
(defun ihs:rect-redondo (p1 p2 r lay / x0 x1 y0 y1 b)
  (setq x0 (min (car p1) (car p2)) x1 (max (car p1) (car p2))
        y0 (min (cadr p1) (cadr p2)) y1 (max (cadr p1) (cadr p2))
        r (min r (/ (- x1 x0) 2.0) (/ (- y1 y0) 2.0)) b 0.41421356)
  (ihs:pl-bulge (list (list (+ x0 r) y0 0.0) (list (- x1 r) y0 b) (list x1 (+ y0 r) 0.0) (list x1 (- y1 r) b)
                      (list (- x1 r) y1 0.0) (list (+ x0 r) y1 b) (list x0 (- y1 r) 0.0) (list x0 (+ y0 r) b))
                T lay))

;; nube de revisión sobre el rectángulo: arcos hacia afuera de cuerda ~c
(defun ihs:nube (p1 p2 c lay / x0 x1 y0 y1 vs lado)
  (setq x0 (min (car p1) (car p2)) x1 (max (car p1) (car p2))
        y0 (min (cadr p1) (cadr p2)) y1 (max (cadr p1) (cadr p2)))
  (setq lado
    (lambda (a b / n k)
      (setq n (max 1 (fix (+ 0.5 (/ (distance a b) c)))) k 0)
      (repeat n
        (setq vs (cons (list (+ (car a) (* (/ k (float n)) (- (car b) (car a))))
                             (+ (cadr a) (* (/ k (float n)) (- (cadr b) (cadr a)))) -0.5)
                       vs)
              k (1+ k)))))
  (lado (list x0 y0) (list x1 y0)) (lado (list x1 y0) (list x1 y1))
  (lado (list x1 y1) (list x0 y1)) (lado (list x0 y1) (list x0 y0))
  (ihs:pl-bulge (reverse vs) T lay))

;; cajetín IHS en el espacio actual: (ename hoja-de-*ihs-hojas*) o nil
(defun ihs:caj-actual (/ ss i e n h r)
  (if (setq ss (ssget "_X" (list '(0 . "INSERT") (cons 410 (if (= (getvar "TILEMODE") 1) "Model" (getvar "CTAB"))))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) n (strcase (cdr (assoc 2 (entget e)))))
        (if (and (not r) (wcmatch n "IHS_CAJ_*")
                 (setq h (car (vl-remove-if-not '(lambda (x) (= (strcase (car x)) (substr n 9))) *ihs-hojas*))))
          (setq r (list e h))))))
  r)

;; renglón en la tabla REVISIONES del cajetín (3 renglones). Devuelve T si lo anotó.
(defun ihs:caj-revision (num txt / c e h ed p sc x1 x2 ss i k y blk o fecha hcaj tx)
  (if (setq c (ihs:caj-actual))
    (progn
      (setq e (car c) h (cadr c) ed (entget e) p (cdr (assoc 10 ed)) sc (cdr (assoc 41 ed))
            x2 (- (nth 1 h) 10.0) x1 (- x2 (nth 3 h)) hcaj (cdr (assoc 5 ed)) k 0)
      (if (not (tblsearch "APPID" "IHS_REVROW")) (regapp "IHS_REVROW"))
      (if (setq ss (ssget "_X" '((0 . "TEXT") (-3 ("IHS_REVROW")))))
        (progn
          (setq i 0)
          (repeat (sslength ss)
            (if (= (cdr (assoc 1005 (cdr (assoc "IHS_REVROW" (cdr (assoc -3 (entget (ssname ss i) '("IHS_REVROW")))))))) hcaj)
              (setq k (1+ k)))
            (setq i (1+ i)))))
      (if (>= k 3)
        (progn (princ "\nLa tabla REVISIONES del cajetín ya tiene sus 3 renglones llenos: anote esta a mano.") nil)
        (progn
          (setq y (- 121.2 (* 5.0 k))
                blk (vla-objectidtoobject (ihs:doc) (vla-get-ownerid (vlax-ename->vla-object e)))
                fecha (menucmd "M=$(edtime,$(getvar,date),DD/MO/YYYY)"))
          (setq tx (vla-addtext blk num (vlax-3d-point (mapcar '+ p (list (* sc (+ x1 4)) (* sc y) 0.0))) (* sc 1.8)))
          (vla-put-layer tx (ihs:capa-revision))
          (entmod (append (entget (vlax-vla-object->ename tx)) (list (list -3 (list "IHS_REVROW" (cons 1005 hcaj))))))
          (setq o (vla-addtext blk (if (> (strlen txt) 48) (strcat (substr txt 1 46) "...") txt)
                               (vlax-3d-point (mapcar '+ p (list (* sc (+ x1 14)) (* sc y) 0.0))) (* sc 1.6)))
          (vla-put-layer o (ihs:capa-revision))
          (setq o (vla-addtext blk fecha (vlax-3d-point (mapcar '+ p (list (* sc (- x2 23)) (* sc y) 0.0))) (* sc 1.6)))
          (vla-put-layer o (ihs:capa-revision))
          T)))))

(defun c:IHSREVISION (/ lay sc k p1 p2 p e pts num s q tri c nota)
  (ihs:start '("OSMODE"))
  (setq lay (ihs:capa-revision)
        sc (if (ihs:en-papel) 1.0 (ihs:fe)))
  (initget "Rectangulo Nube Polilinea")
  (setq k (getkword (strcat "\nRevisión [Rectangulo con esquinas redondeadas/Nube/Polilinea] <"
                            (ihs:cfg "REVFORMA" "Rectangulo") ">: ")))
  (if (not k) (setq k (ihs:cfg "REVFORMA" "Rectangulo")))
  (ihs:setcfg "REVFORMA" k)
  (cond
    ((= k "Polilinea")
     (if (setq p (getpoint "\nPrimer punto: "))
       (progn
         (setq pts (list (ihs:w p)))
         (while (setq q (getpoint p "\nSiguiente punto <cerrar>: "))
           (grdraw p q 1 1)
           (setq pts (cons (ihs:w q) pts) p q))
         (if (> (length pts) 2) (setq e (ihs:pl (reverse pts) T lay))))))
    ((and (setq p1 (getpoint "\nPrimera esquina: ")) (setq p2 (getcorner p1 "\nEsquina opuesta: ")))
     (setq p1 (ihs:w p1) p2 (ihs:w p2))
     (setq e (if (= k "Nube")
               (ihs:nube p1 p2 (* 8.0 sc) lay)
               (ihs:rect-redondo p1 p2 (* 5.0 sc) lay)))
     (setq pts (list p1 p2))))
  (if e
    (progn
      ;; triángulo con número
      (setq num (getstring (strcat "\nNúmero de revisión <" (itoa (1+ (ihs:cfg "REVNUM" 0))) ">: ")))
      (if (= num "") (setq num (itoa (1+ (ihs:cfg "REVNUM" 0)))))
      (if (> (atoi num) 0) (ihs:setcfg "REVNUM" (atoi num)))
      (setq c (list (apply 'max (mapcar 'car pts)) (apply 'max (mapcar 'cadr pts)) 0.0))
      (if (setq q (getpoint (trans c 0 1) "\nUbicación del triángulo de revisión <esquina superior derecha>: "))
        (setq c (ihs:w q)))
      (setq *ihs-anot-no* (ihs:anot-grupo-p lay))
      (setq tri (ihs:pl (list (polar c (* 1.5 pi) (* 2.0 sc)) (polar (polar c (* 1.5 pi) (* 2.0 sc)) 0.0 (* 3.6 sc))
                              (polar c (/ pi 2) (* 4.2 sc)) (polar (polar c (* 1.5 pi) (* 2.0 sc)) pi (* 3.6 sc)))
                        T lay))
      (setq s (ihs:txt c (* 2.2 sc) 0.0 num lay "MC"))
      (if *ihs-anot-no* (progn (setq *ihs-anot-no* nil) (ihs:anot-agrupar (list tri s) c lay)))
      ;; nota
      (setq nota (getstring T "\nNota de la revisión (Enter = sin nota): "))
      (if (/= nota "")
        (progn
          (if (not (setq q (getpoint (trans c 0 1) "\nPosición de la nota <junto al triángulo>: ")))
            (setq q (trans (polar c 0.0 (* 6.0 sc)) 0 1)))
          (ihs:mtxt (ihs:w q) (* 2.0 sc) (* 60.0 sc) (strcat "REV. " num ": " nota) lay)
          (initget "Si No")
          (if (and (ihs:caj-actual)
                   (/= "No" (getkword "\n¿Anotar la revisión en la tabla REVISIONES del cajetín? [Si/No] <Si>: ")))
            (if (ihs:caj-revision num nota) (princ "\nRevisión anotada en el cajetín.")))))
      (princ (strcat "\nRevisión " num " en la capa I-REVISION (roja True Color 230,0,0, imprimible)."))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSLLAMADA - llamada a detalle: recuadro (o círculo / nube) en negro con el grueso puesto
;;;  en la polilínea (no en el grosor de ploteo), línea a una burbuja con la clave del detalle y,
;;;  si se da, el plano donde está; título opcional al lado. Capa I-DETALLE (color 7, imprime negro).
;;; ---------------------------------------------------------------------------
(defun ihs:pl-ancho (e w) (vl-catch-all-apply 'vla-put-constantwidth (list (vlax-ename->vla-object e) w)) e)

(defun c:IHSLLAMADA (/ lay sc w k p1 p2 c r e clave plano tit q pe rb b g l)
  (ihs:start '("OSMODE"))
  (setq lay (ihs:capa-extra "I-DETALLE")
        sc (if (ihs:en-papel) 1.0 (ihs:fe))
        w (getdist (strcat "\nGrueso de la línea en mm de papel <" (rtos (ihs:cfg "LLAMANCHO" 0.5) 2 2) ">: ")))
  (if (and w (> w 0)) (ihs:setcfg "LLAMANCHO" w))
  (setq w (* (ihs:cfg "LLAMANCHO" 0.5) sc))
  (initget "Rectangulo Circulo Nube")
  (setq k (getkword (strcat "\nLlamada a detalle [Rectangulo con esquinas redondeadas/Circulo/Nube] <"
                            (ihs:cfg "LLAMFORMA" "Rectangulo") ">: ")))
  (if (not k) (setq k (ihs:cfg "LLAMFORMA" "Rectangulo")))
  (ihs:setcfg "LLAMFORMA" k)
  (cond
    ((= k "Circulo")
     (if (and (setq p1 (getpoint "\nCentro: ")) (setq r (getdist p1 "\nRadio: ")))
       (progn
         (setq c (ihs:w p1))
         (setq e (ihs:pl-bulge (list (list (- (car c) r) (cadr c) 1.0) (list (+ (car c) r) (cadr c) 1.0)) T lay)))))
    ((and (setq p1 (getpoint "\nPrimera esquina: ")) (setq p2 (getcorner p1 "\nEsquina opuesta: ")))
     (setq p1 (ihs:w p1) p2 (ihs:w p2))
     (setq e (if (= k "Nube") (ihs:nube p1 p2 (* 8.0 sc) lay) (ihs:rect-redondo p1 p2 (* 5.0 sc) lay)))))
  (if e
    (progn
      (ihs:pl-ancho e w)
      (setq clave (getstring (strcat "\nClave del detalle <" (ihs:cfg "LLAMCLAVE" "D-1") ">: ")))
      (if (= clave "") (setq clave (ihs:cfg "LLAMCLAVE" "D-1")))
      (ihs:setcfg "LLAMCLAVE" (ihs:llam-siguiente clave))
      (setq plano (getstring "\nPlano donde está el detalle (Enter = este mismo plano): "))
      (setq tit (getstring T "\nTítulo del detalle (Enter = sin título): "))
      (initget "Burbuja Flecha Texto")
      (setq b (getkword (strcat "\nRótulo de la llamada [Burbuja con línea/Flecha con texto/Texto solo] <"
                                (ihs:cfg "LLAMROT" "Burbuja") ">: ")))
      (if (not b) (setq b (ihs:cfg "LLAMROT" "Burbuja")))
      (ihs:setcfg "LLAMROT" b)
      (cond
        ((and (= b "Burbuja") (setq q (getpoint "\nUbicación de la burbuja: ")))
         (setq q (ihs:w q) rb (* 6.0 sc)
               pe (vlax-curve-getclosestpointto e q))
         ;; línea del recuadro a la burbuja
         (ihs:pl-ancho (ihs:pl (list pe (polar q (angle q pe) rb)) nil lay) w)
         ;; burbuja: clave arriba y plano abajo (anotativo: todo junto en un bloque anotativo)
         (setq g (ihs:anot-grupo-p lay) *ihs-anot-no* g)
         (setq l (list (ihs:pl-ancho (ihs:pl-bulge (list (list (- (car q) rb) (cadr q) 1.0) (list (+ (car q) rb) (cadr q) 1.0)) T lay) w)))
         (if (/= plano "")
           (setq l (append l (list (ihs:pl (list (polar q pi rb) (polar q 0.0 rb)) nil lay)
                                   (ihs:txt (polar q (/ pi 2) (* 2.8 sc)) (* 2.5 sc) 0.0 clave lay "MC")
                                   (ihs:txt (polar q (* 1.5 pi) (* 2.8 sc)) (* 2.0 sc) 0.0 plano lay "MC"))))
           (setq l (append l (list (ihs:txt q (* 2.5 sc) 0.0 clave lay "MC")))))
         (if (/= tit "")
           (setq l (append l (list (ihs:txt (polar q (if (< (car q) (car pe)) pi 0.0) (+ rb (* 2.0 sc))) (* 2.5 sc) 0.0 (strcase tit) lay
                                            (if (< (car q) (car pe)) "MR" "ML"))))))
         (setq *ihs-anot-no* nil)
         (if g (ihs:anot-agrupar l q lay)))
        ((setq q (getpoint (if (= b "Flecha") "\nPunto donde va el texto (arranque de la flecha): " "\nPunto donde va el texto: ")))
         (setq q (ihs:w q) pe (vlax-curve-getclosestpointto e q))
         (if (= b "Flecha")
           (progn
             (ihs:pl (list q (polar pe (angle pe q) (* 3.0 sc))) nil lay)
             (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
                            '(90 . 2) '(70 . 0)
                            (cons 10 (ihs:2d (polar pe (angle pe q) (* 3.0 sc)))) (cons 40 (* 1.2 sc)) '(41 . 0.0)
                            (cons 10 (ihs:2d pe))))
             ;; la punta de la flecha toma el tamaño de cada escala
             (ihs:anot-agrupar (list (entlast)) pe lay)))
         (ihs:llam-texto (if (= b "Flecha") (polar q (if (< (car q) (car pe)) pi 0.0) (* 1.0 sc)) q)
                         (and (= b "Flecha") (< (car q) (car pe))) clave plano tit sc lay)))
      (princ (strcat "\nLlamada a detalle " clave " en la capa I-DETALLE (color 7, imprime negro; grueso de "
                     (rtos (/ w sc) 2 2) " mm en la polilínea)."))))
  (ihs:end))

;; texto de la llamada: «DETALLE D-1», título, «VER PLANO IH-05» (MTEXT, alineado a la derecha si izq)
(defun ihs:llam-texto (p izq clave plano tit sc lay / l)
  (setq l (list (strcat "DETALLE " clave)))
  (if (/= tit "") (setq l (append l (list (strcase tit)))))
  (setq l (append l (list (if (/= plano "") (strcat "VER PLANO " (strcase plano)) "EN ESTE PLANO"))))
  (entmake (list '(0 . "MTEXT") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbMText")
                 (cons 10 (ihs:3d p)) (cons 40 (* 2.5 sc)) '(41 . 0.0)
                 (cons 71 (if izq 6 4)) '(7 . "IHS_TXT") (cons 1 (ihs:join l "\\P"))))
  (if (ihs:anot-en lay) (vl-catch-all-apply 'ihs:anot-mtexto (list (entlast))))
  (entlast))

;; D-1 -> D-2, 3 -> 4 (siguiente clave sugerida)
(defun ihs:llam-siguiente (s / i n)
  (setq i (strlen s))
  (while (and (> i 0) (wcmatch (substr s i 1) "#")) (setq i (1- i)))
  (if (< i (strlen s))
    (strcat (substr s 1 i) (itoa (1+ (atoi (substr s (1+ i))))))
    s))

;;; ---- 49_cisterna.lsp ----
;;; ===========================================================================
;;;  IHSCISTERNA : cisterna a contorno real
;;;    - contorno por 2 esquinas o polilínea cerrada existente
;;;    - muro opcional (espesor hacia afuera), diagonales o achurado ligero
;;;    - rótulo CISTERNA + capacidad = área interior × tirante útil
;;;    - equipo: sumergible (dentro), equipo aparte (fuera, succión SUM) o ninguno
;;;    - Modificar: relee el área (si se estiró con pinzamientos) y rehace rótulo y muro
;;;  Los datos van en XDATA "IHS_CIS" del contorno:
;;;    1040 tirante  1040 bordo libre  1040 espesor  1000 relleno  1000 equipo
;;;    1000 rótulo   1000 muro         1000 relleno (handles como texto, "" si no hay)
;;; ===========================================================================

(defun ihs:cis-xd (e / x)
  (if (setq x (cdr (assoc "IHS_CIS" (cdr (assoc -3 (entget e '("IHS_CIS")))))))
    (list (cdr (nth 0 x)) (cdr (nth 1 x)) (cdr (nth 2 x)) (cdr (nth 3 x)) (cdr (nth 4 x))
          (cdr (nth 5 x)) (cdr (nth 6 x)) (cdr (nth 7 x)))))

(defun ihs:cis-put (e tir bl esp rel eq hr hm hh)
  (if (not (tblsearch "APPID" "IHS_CIS")) (regapp "IHS_CIS"))
  (entmod (append (vl-remove-if '(lambda (g) (= (car g) -3)) (entget e))
                  (list (list -3 (list "IHS_CIS" (cons 1040 tir) (cons 1040 bl) (cons 1040 esp)
                                       (cons 1000 rel) (cons 1000 eq)
                                       (cons 1000 hr) (cons 1000 hm) (cons 1000 hh)))))))

(defun ihs:handle (e) (if e (cdr (assoc 5 (entget e))) ""))
(defun ihs:de-handle (h / e) (if (and h (/= h "") (setq e (handent h)) (entget e)) e))

;; borra la entidad del handle h (si existe)
(defun ihs:borra-handle (h / e) (if (setq e (ihs:de-handle h)) (entdel e)))

;; caja (xmin ymin xmax ymax) de una polilínea
(defun ihs:caja-pl (e / v)
  (setq v (ihs:vertices e))
  (list (apply 'min (mapcar 'car v)) (apply 'min (mapcar 'cadr v))
        (apply 'max (mapcar 'car v)) (apply 'max (mapcar 'cadr v))))

;; número con separador de miles: 12000 -> "12,000"
(defun ihs:miles (n / s r)
  (setq s (itoa (fix (+ 0.5 n))) r "")
  (while (> (strlen s) 3)
    (setq r (strcat "," (substr s (- (strlen s) 2)) r) s (substr s 1 (- (strlen s) 3))))
  (strcat s r))

;; litros requeridos por dotación × usuarios × días (nil si no hay datos)
(defun ihs:cis-requerido (/ hab nd dot dias)
  (setq hab (ihs:cfg "HABDEP" 0.0) nd (ihs:cfg "NDEP" 0)
        dot (ihs:cfg "DOTACION" 0.0) dias (ihs:cfg "DIASRES" 0.0))
  (if (and hab (> hab 0) dot (> dot 0) dias (> dias 0))
    (progn
      (if (or (not nd) (<= nd 0)) (setq nd (max 1 (ihs:deptos-contar))))
      (* hab nd dot dias))))

;; muro (offset hacia afuera) del contorno e, espesor esp en m. Devuelve la entidad o nil
(defun ihs:cis-muro (e esp lay / o r a1 a2 x)
  (if (> esp 0)
    (progn
      (setq o (vlax-ename->vla-object e) a1 (vla-get-area o))
      (foreach d (list (* esp (ihs:u)) (- (* esp (ihs:u))))
        (if (not r)
          (progn
            (setq x (vl-catch-all-apply 'vla-offset (list o d)))
            (if (not (vl-catch-all-error-p x))
              (progn
                (setq x (car (vlax-safearray->list (vlax-variant-value x))) a2 (vla-get-area x))
                (if (> a2 a1)
                  (progn (vla-put-layer x lay) (setq r (vlax-vla-object->ename x)))
                  (vla-delete x)))))))
      r)))

;; relleno: "Diagonales" (rectángulo envolvente) o "Achurado"
(defun ihs:cis-relleno (e rel lay / c h o)
  (cond
    ((= rel "Diagonales")
     (setq c (ihs:caja-pl e))
     (ihs:ln (list (nth 0 c) (nth 1 c)) (list (nth 2 c) (nth 3 c)) lay)
     (setq h (entlast))
     (ihs:ln (list (nth 0 c) (nth 3 c)) (list (nth 2 c) (nth 1 c)) lay)
     ;; las dos líneas se agrupan con un handle doble "h1;h2"
     (strcat (ihs:handle h) ";" (ihs:handle (entlast))))
    ((= rel "Achurado")
     (setq o (vl-catch-all-apply 'vla-addhatch (list (ihs:space) 1 "ANSI31" :vlax-true)))
     (if (vl-catch-all-error-p o)
       ""
       (progn
         (vla-appendouterloop o (vlax-make-variant
                                  (vlax-safearray-fill (vlax-make-safearray vlax-vbObject '(0 . 0))
                                                       (list (vlax-ename->vla-object e)))))
         (vla-put-patternscale o (ihs:fe))
         (vla-put-layer o lay)
         (vla-put-color o 8)
         (vl-catch-all-apply 'vla-evaluate (list o))
         (ihs:handle (vlax-vla-object->ename o)))))
    (T "")))

(defun ihs:cis-borra-relleno (hh)
  (foreach h (ihs:str2lst hh ";") (ihs:borra-handle h)))

;; texto del rótulo
(defun ihs:cis-texto (e tir bl / a c lit req s)
  (setq a (/ (vla-get-area (vlax-ename->vla-object e)) (* (ihs:u) (ihs:u)))
        c (ihs:caja-pl e)
        lit (* a tir 1000.0))
  (setq s (strcat "CISTERNA\\PCAP. ÚTIL " (ihs:miles lit) " L"
                  "\\P" (rtos (/ (- (nth 2 c) (nth 0 c)) (ihs:u)) 2 2) " x "
                  (rtos (/ (- (nth 3 c) (nth 1 c)) (ihs:u)) 2 2) " m (interior)"
                  "\\PTIRANTE ÚTIL " (rtos tir 2 2) " m + B.L. " (rtos bl 2 2) " m"))
  (if (and (setq req (ihs:cis-requerido)) (< lit req))
    (princ (strcat "\nAVISO: la cisterna da " (ihs:miles lit) " L y la dotación × días de reserva pide "
                   (ihs:miles req) " L. Aumente área o tirante.")))
  (if req (princ (strcat "\nRequerido por dotación: " (ihs:miles req) " L; colocado: " (ihs:miles lit) " L.")))
  (list s lit))

;; dibuja (o redibuja) muro, relleno y rótulo de la cisterna e
(defun ihs:cis-dibujar (e tir bl esp rel eq hr hm hh pr / lay t1 r m h ro c)
  (setq lay (ihs:capa-extra "IH-CISTERNA"))
  (ihs:borra-handle hm)
  (ihs:cis-borra-relleno hh)
  (setq m (ihs:cis-muro e esp lay)
        h (ihs:cis-relleno e rel lay)
        t1 (ihs:cis-texto e tir bl))
  (if (setq ro (ihs:de-handle hr))
    (vla-put-textstring (vlax-ename->vla-object ro) (car t1))
    (progn
      (setq c (ihs:caja-pl e))
      (if (not pr) (setq pr (list (/ (+ (nth 0 c) (nth 2 c)) 2.0) (/ (+ (nth 1 c) (nth 3 c)) 2.0) 0.0)))
      (ihs:mtxt pr (ihs:txh) (* 45.0 (ihs:fe)) (car t1) lay)
      (setq ro (entlast))
      (vl-catch-all-apply 'vla-put-attachmentpoint (list (vlax-ename->vla-object ro) 5))
      (vl-catch-all-apply 'vla-put-insertionpoint (list (vlax-ename->vla-object ro) (vlax-3d-point pr)))))
  (ihs:cis-put e tir bl esp rel eq (ihs:handle ro) (ihs:handle m) h)
  (cadr t1))

;; equipo de bombeo de la cisterna
(defun ihs:cis-equipo (e eq / c p n)
  (setq c (ihs:caja-pl e))
  (cond
    ((= eq "Sumergible")
     (setq p (getpoint "\nUbicación de la bomba sumergible dentro de la cisterna <centro>: "))
     (setq p (if p (ihs:w p) (list (/ (+ (nth 0 c) (nth 2 c)) 2.0) (+ (nth 1 c) (* 0.25 (- (nth 3 c) (nth 1 c)))) 0.0)))
     (ihs:insertar "IHS_BOMBA" p 0.0 (ihs:fe) (ihs:simb-capa "IHS_BOMBA")
                   (ihs:pedir-bombeo "IHS_BOMBA"
                                     (list (cons "_BOM" (ihs:bom-cambiar (ihs:cfg "BOM_IHS_BOMBA" "") "TIPO" "SUM")))))
     (princ "\nBomba sumergible insertada: es la fuente del cálculo. Arranque la tubería de A.F. desde ella."))
    ((= eq "Aparte")
     (initget "Hidroneumatico Bomba")
     (setq n (if (= (getkword "\nEquipo fuera de la cisterna [Hidroneumatico/Bomba] <Hidroneumatico>: ") "Bomba")
               "IHS_BOMBA" "IHS_HIDRO"))
     (if (setq p (getpoint "\nUbicación del equipo (fuera de la cisterna) <después>: "))
       (progn
         (ihs:insertar n (ihs:w p) 0.0 (ihs:fe) (ihs:simb-capa n) (ihs:pedir-bombeo n nil))
         (princ "\nEquipo insertado: es la fuente del cálculo. Dibuje la succión de la cisterna al equipo como tramo SUM (no se calcula); el desnivel + pérdidas de succión ya quedó en HSUCC."))
       (princ "\nInserte después la bomba o el hidroneumático con IHSSIMB, fuera de la cisterna; la succión va como tramo SUM.")))
    (T (princ "\nSin equipo: la cisterna queda como dibujo y capacidad (abastecimiento por gravedad o tinaco)."))))

;; número con valor actual v (bits de initget: 6 = positivo, 4 = admite cero)
(defun ihs:cis-num (msg k v bits / r)
  (initget bits)
  (setq r (getreal (strcat msg " <" (rtos v 2 2) ">: ")))
  (if (not r) (setq r v))
  (ihs:setcfg k r)
  r)

(defun ihs:cis-pedir (tir bl esp rel / v k)
  (setq tir (ihs:cis-num "\nTirante útil de agua en m" "CISTIR" tir 6)
        bl (ihs:cis-num "\nBordo libre en m" "CISBL" bl 4)
        esp (ihs:cis-num "\nEspesor del muro en m (0 = sin muro)" "CISESP" esp 4))
  (initget "Diagonales Achurado Nada")
  (setq k (getkword (strcat "\nRelleno [Diagonales/Achurado/Nada] <" rel ">: ")))
  (if k (setq rel k))
  (ihs:setcfg "CISREL" rel)
  (list tir bl esp rel))

(defun ihs:cis-nueva (/ k p1 p2 e s d eq lit)
  (initget "Rectangulo Seleccionar")
  (setq k (getkword "\nContorno interior de la cisterna [Rectangulo/Seleccionar polilinea cerrada] <Rectangulo>: "))
  (cond
    ((= k "Seleccionar")
     (if (and (setq s (entsel "\nSeleccione la polilínea cerrada (contorno interior): "))
              (= (cdr (assoc 0 (entget (car s)))) "LWPOLYLINE")
              (= 1 (logand 1 (cdr (assoc 70 (entget (car s)))))))
       (progn (setq e (car s)) (vla-put-layer (vlax-ename->vla-object e) (ihs:capa-extra "IH-CISTERNA")))
       (princ "\nNo es una polilínea cerrada.")))
    ((and (setq p1 (getpoint "\nPrimera esquina interior: ")) (setq p2 (getcorner p1 "\nEsquina opuesta: ")))
     (setq e (ihs:rect (ihs:w p1) (ihs:w p2) (ihs:capa-extra "IH-CISTERNA")))))
  (if e
    (progn
      (if (ihs:cis-xd e)
        (princ "\nEsa polilínea ya es una cisterna IHS: use la opción Modificar.")
        (progn
          (setq d (ihs:cis-pedir (ihs:cfg "CISTIR" 1.5) (ihs:cfg "CISBL" 0.3) (ihs:cfg "CISESP" 0.15)
                                 (ihs:cfg "CISREL" "Diagonales")))
          (initget "Sumergible Aparte Ninguno")
          (setq eq (getkword (strcat "\nEquipo de bombeo [Sumergible/Aparte (fuera de la cisterna)/Ninguno] <"
                                     (ihs:cfg "CISEQ" "Aparte") ">: ")))
          (if (not eq) (setq eq (ihs:cfg "CISEQ" "Aparte")))
          (ihs:setcfg "CISEQ" eq)
          (setq p1 (getpoint "\nUbicación del rótulo <centro>: "))
          (setq lit (ihs:cis-dibujar e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) eq "" "" "" (if p1 (ihs:w p1))))
          (princ (strcat "\nCisterna de " (ihs:miles lit) " L útiles en la capa IH-CISTERNA."))
          (ihs:cis-equipo e eq))))))

;; todas las cisternas IHS del dibujo
(defun ihs:cis-todas (/ ss i r)
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE") (-3 ("IHS_CIS")))))
    (progn (setq i 0) (repeat (sslength ss) (setq r (cons (ssname ss i) r) i (1+ i)))))
  r)

;; cisterna a la que pertenece la entidad e (contorno, rótulo, muro o relleno)
(defun ihs:cis-de (e / h r)
  (if (ihs:cis-xd e)
    e
    (progn
      (setq h (ihs:handle e))
      (foreach c (ihs:cis-todas)
        (if (and (not r) (member h (append (list (nth 5 (ihs:cis-xd c)) (nth 6 (ihs:cis-xd c)))
                                          (ihs:str2lst (nth 7 (ihs:cis-xd c)) ";"))))
          (setq r c)))
      r)))

(defun ihs:cis-modificar (/ s e x d lit k l)
  (setq s (entsel "\nSeleccione la cisterna (contorno, muro o rótulo) <Enter = recalcular todas>: "))
  (cond
    ((not s)
     (setq l (ihs:cis-todas))
     (foreach c l
       (setq x (ihs:cis-xd c))
       (ihs:cis-dibujar c (nth 0 x) (nth 1 x) (nth 2 x) (nth 3 x) (nth 4 x) (nth 5 x) (nth 6 x) (nth 7 x) nil))
     (princ (strcat "\n" (itoa (length l)) " cisterna(s) recalculada(s) con su área actual.")))
    ((not (setq e (ihs:cis-de (car s)))) (princ "\nEso no es una cisterna IHS."))
    (T
     (setq x (ihs:cis-xd e))
     (setq d (ihs:cis-pedir (nth 0 x) (nth 1 x) (nth 2 x) (nth 3 x)))
     (setq lit (ihs:cis-dibujar e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 x) (nth 5 x) (nth 6 x) (nth 7 x) nil))
     (princ (strcat "\nCisterna actualizada: " (ihs:miles lit) " L útiles."))
     (initget "Si No")
     (if (= "Si" (getkword "\n¿Cambiar el equipo de bombeo? [Si/No] <No>: "))
       (progn
         (initget "Sumergible Aparte Ninguno")
         (if (setq k (getkword "\nEquipo [Sumergible/Aparte/Ninguno]: "))
           (progn
             (ihs:cis-put e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) k (nth 5 (ihs:cis-xd e))
                          (nth 6 (ihs:cis-xd e)) (nth 7 (ihs:cis-xd e)))
             (princ "\nBorre a mano el equipo anterior si ya no va.")
             (ihs:cis-equipo e k))))))))

(defun c:IHSCISTERNA (/ k)
  (ihs:start '("OSMODE"))
  (initget "Nueva Modificar")
  (setq k (getkword "\nCisterna [Nueva/Modificar (o recalcular tras estirar)] <Nueva>: "))
  (if (= k "Modificar") (ihs:cis-modificar) (ihs:cis-nueva))
  (ihs:end))

;;; ---- 50_documentacion.lsp ----
;;; ===========================================================================
;;;  DOCUMENTACIÓN DEL PLANO: SIMBOLOGÍA, NOTAS, TABLAS, CÉDULA, CORTE, CAJETÍN
;;; ===========================================================================

;;; Ajusta un objeto VLA dentro de una celda (centro c, ancho w, alto h)
(defun ihs:ajustar-en (obj c w h / mn mx bw bh f cc)
  (vla-getboundingbox obj 'mn 'mx)
  (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
  (setq bw (- (car mx) (car mn)) bh (- (cadr mx) (cadr mn)))
  (setq f (min 1.0 (if (> bw 0) (/ w bw) 1.0) (if (> bh 0) (/ h bh) 1.0)))
  (setq cc (ihs:mid mn mx))
  (if (< f 1.0) (vla-scaleentity obj (vlax-3d-point cc) f))
  (vla-move obj (vlax-3d-point cc) (vlax-3d-point (ihs:3d c))))

(setq *ihs-no-material*
  '("IHS_FLECHA" "IHS_PUNTO" "IHS_NIV" "IHS_NIVC" "IHS_NORTE" "IHS_SUBE" "IHS_BAJA" "IHS_PASA"
    "IHS_VARED" "IHS_DESPLU" "IHS_BAN" "IHS_BAJ" "IHS_BAP" "IHS_TV" "IHS_CONEX"))

(defun ihs:desc-blk (n / s)
  (cond
    ((setq s (ihs:simb n)) (cadr s))
    ((wcmatch n "IHS_REG*")
     (strcat "Registro sanitario " (ihs:reg-medm (car (ihs:str2lst (substr n 8) "_"))) " interior"
             (if (= (ihs:reg-tipo n) "K") " con coladera" " ciego")))
    (T n)))

;;; ---------------------------------------------------------------------------
;;;  IHSSIMBOLOGIA - cuadro de simbología y nomenclatura del dibujo
;;; ---------------------------------------------------------------------------
(defun c:IHSSIMBOLOGIA (/ ss i e d sis blks n p fe x0 y rh lay o c rows nom)
  (ihs:start '())
  (setq sis '() blks '())
  (if (setq ss (ssget "_X" '((-3 ("IHS")))))
    (progn (setq i 0)
      (repeat (sslength ss)
        (if (setq d (ihs:getdata (ssname ss i)))
          (if (not (member (car d) sis)) (setq sis (cons (car d) sis))))
        (setq i (1+ i)))))
  (if (setq ss (ssget "_X" '((0 . "INSERT"))))
    (progn (setq i 0)
      (repeat (sslength ss)
        (setq n (ihs:blk-ihs (ssname ss i)))
        (if (and (wcmatch n "IHS_*") (not (member n blks)) (not (member n '("IHS_PUNTO" "IHS_FLECHA"))) (not (wcmatch n "IHS_CAJ*")))
          (setq blks (cons n blks)))
        (setq i (1+ i)))))
  ;; ordenar sistemas según tabla y bloques por categoría
  (setq sis (vl-remove-if-not '(lambda (k) (member k sis)) (mapcar 'car *ihs-sis*)))
  (setq blks (append (vl-remove-if-not '(lambda (k) (member k blks)) (mapcar 'car *ihs-simbolos*))
                     (vl-remove-if-not '(lambda (k) (wcmatch k "IHS_REG*")) blks)))
  (if (and (null sis) (null blks))
    (alert "No hay tuberías ni símbolos IHS en el dibujo.")
    (if (setq p (getpoint "\nEsquina superior izquierda del cuadro de simbología: "))
      (progn
        (setq p (ihs:w p) fe (ihs:fe) rh (* 7.0 fe) lay (ihs:capa-extra "I-TABLAS")
              x0 (car p) y (cadr p))
        (ihs:rect (list x0 y) (list (+ x0 (* 95 fe)) (- y (* 8 fe))) lay)
        (ihs:txt (list (+ x0 (* 47.5 fe)) (- y (* 4 fe))) (* 1.2 (ihs:txh)) 0.0 "SIMBOLOGÍA" lay "MC")
        (setq y (- y (* 8 fe)))
        (foreach k sis
          (ihs:rect (list x0 y) (list (+ x0 (* 95 fe)) (- y rh)) lay)
          (ihs:ln (list (+ x0 (* 24 fe)) y) (list (+ x0 (* 24 fe)) (- y rh)) lay)
          (ihs:ln (list (+ x0 (* 2 fe)) (- y (/ rh 2))) (list (+ x0 (* 22 fe)) (- y (/ rh 2))) (ihs:capa-sis k))
          (ihs:txt (list (+ x0 (* 26 fe)) (- y (/ rh 2))) (* 0.85 (ihs:txh)) 0.0
                   (strcat (nth 9 (ihs:sis k)) " (" (ihs:sis-abr k) ")") lay "ML")
          (setq y (- y rh)))
        (foreach n blks
          (ihs:rect (list x0 y) (list (+ x0 (* 95 fe)) (- y rh)) lay)
          (ihs:ln (list (+ x0 (* 24 fe)) y) (list (+ x0 (* 24 fe)) (- y rh)) lay)
          (setq e (ihs:insertar n (list (+ x0 (* 12 fe)) (- y (/ rh 2)) 0.0) 0.0
                                (if (wcmatch n "IHS_REG*") (ihs:u) fe)
                                (if (wcmatch n "IHS_REG*") (ihs:capa-extra "IS-REG") (ihs:simb-capa n))
                                (if (member n *ihs-bloques-col*) '(("NUM" . "")) nil)))
          (ihs:ajustar-en (vlax-ename->vla-object e) (list (+ x0 (* 12 fe)) (- y (/ rh 2))) (* 20 fe) (* 5.5 fe))
          (ihs:txt (list (+ x0 (* 26 fe)) (- y (/ rh 2))) (* 0.85 (ihs:txh)) 0.0 (strcase (ihs:desc-blk n)) lay "ML")
          (setq y (- y rh)))
        ;; nomenclatura
        (setq nom (mapcar '(lambda (k) (list (ihs:sis-abr k) (strcase (cadr (ihs:sis k))))) sis))
        (setq nom (append nom
                          '(("Ø" "DIÁMETRO") ("N.P.T." "NIVEL DE PISO TERMINADO") ("N.A." "NIVEL DE ARRASTRE (PLANTILLA)")
                            ("N.T." "NIVEL DE TAPA") ("S.A.F." "SALIDA DE AGUA FRÍA") ("S.A.C." "SALIDA DE AGUA CALIENTE")
                            ("h=" "ALTURA DE SALIDA SOBRE N.P.T.") ("/LO" "TUBERÍA POR LOSA") ("/PS" "TUBERÍA POR PISO")
                            ("/MR" "TUBERÍA POR MURO") ("Pend." "PENDIENTE")
                            ("SAF-1" "MONTANTE (CLAVE QUE UNE LOS NIVELES)"))))
        (setq y (- y (* 3 fe)))
        (ihs:tabla (list x0 y) "NOMENCLATURA" '(("ABREV." 24 "MC") ("SIGNIFICADO" 71 "ML")) nom))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSNOTAS - notas generales (editables con archivos IHS_NOTAS_xxx.txt)
;;; ---------------------------------------------------------------------------
(setq *ihs-notas*
  (list
   (list "HID" "INSTALACIÓN HIDRÁULICA"
    '("COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm). LAS COTAS RIGEN AL DIBUJO; VERIFICAR MEDIDAS EN OBRA. LOS PLANOS ARQUITECTÓNICOS RIGEN SOBRE ÉSTE."
      "LA TUBERÍA Y CONEXIONES SERÁN DEL MATERIAL INDICADO EN PLANO, DEL MISMO FABRICANTE, INSTALADAS CONFORME A SU MANUAL TÉCNICO."
      "TODA LA RED SE PROBARÁ A 1.5 VECES LA PRESIÓN DE DISEÑO, SIN SER MENOR DE 7.0 kg/cm2 (700 kPa), DURANTE 3 HORAS COMO MÍNIMO SIN ABATIMIENTO (NMX-AA-176-SCFI-2015), ANTES DE CUBRIR LAS TUBERÍAS Y ANTES DE LA ENTREGA. LAS TUBERÍAS SE DEJARÁN CARGADAS HASTA LA COLOCACIÓN DE LOS MUEBLES."
      "ALTURAS DE SALIDAS SOBRE N.P.T.: W.C. 0.20 m; LAVABO Y FREGADERO 0.60 m; MEZCLADORA DE REGADERA Y LAVADORA 1.15 m, SALVO INDICACIÓN EN DETALLES."
      "SEPARACIÓN ENTRE SALIDAS DE AGUA FRÍA Y CALIENTE 0.20 m; AGUA CALIENTE A LA IZQUIERDA."
      "LA PRESIÓN DE SERVICIO EN MUEBLES NO SERÁ MENOR DE 0.20 kg/cm2 (0.70 kg/cm2 EN FLUXÓMETROS). CON PRESIONES MAYORES DE 4.0 kg/cm2 SE INSTALARÁ VÁLVULA REDUCTORA DE PRESIÓN (INIFED TOMO II)."
      "CUANDO EL DESARROLLO DE LA TUBERÍA DEL CALENTADOR AL MUEBLE MÁS ALEJADO EXCEDA 25 m SE PROYECTARÁ RETORNO DE AGUA CALIENTE."
      "LAS TUBERÍAS VISIBLES SE IDENTIFICARÁN CON COLOR Y SENTIDO DE FLUJO CONFORME A NOM-026-STPS-2008."
      "LA SOPORTERÍA Y SEPARACIÓN ENTRE SOPORTES SERÁ LA RECOMENDADA POR EL FABRICANTE DE LA TUBERÍA."))
   (list "SAN" "INSTALACIÓN SANITARIA"
    '("COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm). LAS COTAS RIGEN AL DIBUJO; VERIFICAR MEDIDAS EN OBRA."
      "TUBERÍA Y CONEXIONES SANITARIAS DEL MATERIAL INDICADO EN PLANO, CEMENTADAS E INSTALADAS SEGÚN EL FABRICANTE."
      "SALVO INDICACIÓN, LA PENDIENTE MÍNIMA EN RAMALES Y ALBAÑALES SERÁ DE 2%."
      "LA INSTALACIÓN SE PROBARÁ A UNA PRESIÓN MÍNIMA DE 50 kPa (0.5 kg/cm2) DURANTE 3 HORAS COMO MÍNIMO (NMX-AA-176-SCFI-2015), ANTES DEL RELLENO DE CEPAS Y DE CUBRIR TUBERÍAS EN MUROS."
      "TODOS LOS MUEBLES Y COLADERAS LLEVARÁN CÉSPOL O TRAMPA HIDRÁULICA."
      "EL DIÁMETRO DE LAS TUBERÍAS DE VENTILACIÓN NO SERÁ MENOR A LA MITAD DEL DIÁMETRO DE LA BAJADA QUE SIRVE (INIFED TOMO II)."
      "REGISTROS: 0.40x0.60 m HASTA 1.00 m DE PROFUNDIDAD; 0.50x0.70 m DE 1.01 A 1.50 m; 0.60x0.80 m DE 1.51 A 1.80 m; MAYOR DE 1.80 m POZO DE VISITA. SE COLOCARÁN EN CAMBIOS DE DIRECCIÓN Y A CADA 10.00 m COMO MÁXIMO."
      "N.A. = NIVEL DE ARRASTRE (PLANTILLA DEL TUBO). N.T. = NIVEL DE TAPA DEL REGISTRO."))
   (list "PLU" "INSTALACIÓN PLUVIAL"
    '("COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm)."
      "LA RED PLUVIAL SERÁ INDEPENDIENTE DE LA RED SANITARIA (SISTEMA SEPARADO)."
      "DISEÑO PARA UNA INTENSIDAD DE LLUVIA DE @LLUVIA mm/h (INIFED TOMO II, TABLA 3.2)."
      "LAS COLADERAS DE AZOTEA LLEVARÁN CÚPULA O REJILLA DE PROTECCIÓN; LAS PENDIENTES DE AZOTEA SERÁN LAS INDICADAS EN EL PROYECTO ARQUITECTÓNICO."
      "LA RED SE PROBARÁ POR ESTANQUEIDAD ANTES DE CUBRIR LAS TUBERÍAS."))
   (list "GAS" "INSTALACIÓN DE GAS"
    '("INSTALACIÓN DE APROVECHAMIENTO DE GAS L.P. CONFORME A NOM-004-SEDG-2004 (GAS NATURAL: NOM-002-SECRE-2010)."
      "COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm)."
      "CAÍDA DE PRESIÓN CALCULADA CON LA FÓRMULA DEL DR. POLE (%H = Q2 x F x L): MÁXIMO 5% SIN MEDIDOR (PRESIÓN NOMINAL 2.737 kPa) Ó 9% CON MEDIDOR (2.86 kPa)."
      "PRUEBA DE HERMETICIDAD EN BAJA PRESIÓN REGULADA: 3.43 A 3.92 kPa (0.035 A 0.040 kg/cm2); EN ALTA PRESIÓN REGULADA: 1.5 A 2 VECES LA PRESIÓN DE SERVICIO. MÍNIMO 30 min POR CADA 14 m3 DE VOLUMEN DE TUBERÍA. USAR AIRE, CO2 O GAS INERTE; PROHIBIDO OXÍGENO O GAS L.P."
      "LA HERMETICIDAD DE TUBERÍAS OCULTAS O ENTERRADAS SE REVISARÁ ANTES DE CUBRIRLAS, EN PRESENCIA DE UNA UNIDAD DE VERIFICACIÓN."
      "CADA APARATO DE CONSUMO TENDRÁ LLAVE DE PASO INDIVIDUAL; SE INSTALARÁ VÁLVULA DE CORTE GENERAL A LA SALIDA DEL REGULADOR."
      "LAS TUBERÍAS VISIBLES SE PINTARÁN EN COLOR AMARILLO E INDICARÁN SENTIDO DE FLUJO (NOM-026-STPS-2008)."
      "LOS CALENTADORES Y APARATOS CON PRODUCTOS DE COMBUSTIÓN DESCARGARÁN AL EXTERIOR CON SU DUCTO DE EVACUACIÓN."))
   (list "GEN" "GENERALES"
    '("LOS PLANOS ARQUITECTÓNICOS RIGEN SOBRE TODOS LOS DEMÁS."
      "NIVELES Y COTAS EN METROS. LAS COTAS RIGEN AL DIBUJO. NO SE TOMARÁN MEDIDAS A ESCALA."
      "VERIFICAR MEDIDAS EN OBRA."))))

(defun ihs:leer-notas (k / f fh l r)
  (setq f (strcat "IHS_NOTAS_" k ".txt"))
  (setq f (cond ((findfile (strcat (getvar "DWGPREFIX") f)))
                ((and *ihs-dir* (findfile (strcat *ihs-dir* "\\" f))) (findfile (strcat *ihs-dir* "\\" f)))
                ((findfile f))))
  (if f
    (progn
      (setq fh (ihs:open f "r"))
      (while (setq l (read-line fh)) (if (/= (vl-string-trim " \t" l) "") (setq r (cons l r))))
      (close fh)
      (reverse r))
    (caddr (assoc k *ihs-notas*))))

(defun c:IHSNOTAS (/ k n lst p fe w s i mt h lay tit)
  (ihs:start '())
  (initget "Hidraulica Sanitaria Pluvial GAs GEnerales")
  (setq k (ihs:kw (getkword "\nNotas de [Hidraulica/Sanitaria/Pluvial/GAs/GEnerales] <Hidraulica>: ") '("Gas" "Generales")))
  (setq k (cdr (assoc (if k k "Hidraulica") '(("Hidraulica" . "HID") ("Sanitaria" . "SAN") ("Pluvial" . "PLU") ("Gas" . "GAS") ("Generales" . "GEN")))))
  (setq lst (ihs:leer-notas k) tit (cadr (assoc k *ihs-notas*)))
  (if (setq p (getpoint "\nEsquina superior izquierda de las notas: "))
    (progn
      (setq p (ihs:w p) fe (ihs:fe) w (* 95 fe) lay (ihs:capa-extra "I-NOTAS") i 1 s "")
      (foreach n lst
        (setq n (vl-string-subst (rtos (ihs:cfg "LLUVIA" 100.0) 2 0) "@LLUVIA" n))
        (setq s (strcat s (if (= s "") "" "\\P") (itoa i) ".- " n) i (1+ i)))
      (ihs:rect p (list (+ (car p) w) (- (cadr p) (* 8 fe))) lay)
      (ihs:txt (list (+ (car p) (/ w 2)) (- (cadr p) (* 4 fe))) (* 1.2 (ihs:txh)) 0.0
               (strcat "NOTAS GENERALES - " tit) lay "MC")
      (setq mt (ihs:mtxt (list (+ (car p) (* 2 fe)) (- (cadr p) (* 10 fe))) (* 0.85 (ihs:txh)) (- w (* 4 fe)) s lay))
      (setq h (cond ((cdr (assoc 43 (entget mt)))) ((* (length lst) 8 fe))))
      (ihs:rect (list (car p) (- (cadr p) (* 8 fe))) (list (+ (car p) w) (- (cadr p) (* 12 fe) h)) lay)
      (princ (strcat "\nPara personalizar, cree el archivo IHS_NOTAS_" k ".txt (una nota por línea) en la carpeta del dibujo o de IHS."))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSTABLAS - tablas de referencia para el plano
;;; ---------------------------------------------------------------------------
(defun c:IHSTABLAS (/ k p rows pub)
  (ihs:start '())
  (initget "Equivalencias Muebles Pole")
  (setq k (getkword "\nTabla [Equivalencias de diámetros/Muebles UM-UD/Pole factores gas] <Equivalencias>: "))
  (if (not k) (setq k "Equivalencias"))
  (if (setq p (getpoint "\nEsquina superior izquierda de la tabla: "))
    (progn
      (setq p (ihs:w p))
      (cond
        ((= k "Equivalencias")
         (setq rows (mapcar '(lambda (x) (list (strcat (cadr x) "\"") (car x)
                                               (cond ((cadr (assoc (car x) *ihs-ppr*))) ("-"))))
                            (vl-remove-if '(lambda (x) (> (atoi (car x)) 150)) *ihs-pulg*)))
         (ihs:tabla p "TABLA DE EQUIVALENCIAS" '(("Ø NOMINAL (pulg)" 30 "MC") ("Ø NOMINAL (mm)" 30 "MC") ("Ø EXT. PP-R (mm)" 30 "MC")) rows))
        ((= k "Muebles")
         (setq pub (= (ihs:cfg "UMC" "PRIV") "PUB"))
         (setq rows (mapcar '(lambda (m) (list (nth 0 m) (itoa (if pub (nth 3 m) (nth 2 m)))
                                               (if (nth 4 m) "SI" "NO") (itoa (nth 6 m))
                                               (if (> (nth 7 m) 0) (itoa (nth 7 m)) "-")))
                            (vl-remove-if '(lambda (m) (= (nth 1 m) "CAL")) *ihs-muebles*)))
         (ihs:tabla p (strcat "UNIDADES MUEBLE (HUNTER, USO " (if pub "PÚBLICO" "PRIVADO") ") Y DE DESCARGA")
                    '(("MUEBLE" 50 "ML") ("U.M." 14 "MC") ("A.C." 12 "MC") ("U.D." 14 "MC") ("Ø DESAGÜE mm" 24 "MC")) rows))
        (T
         (setq rows '())
         (foreach c *ihs-pole*
           (foreach r (cdr c)
             (setq rows (cons (list (car c) (strcat (car r) " mm (" (ihs:pulg (car r)) "\")")
                                    (rtos (cadr r) 2 5) (rtos (caddr r) 2 5)) rows))))
         (ihs:tabla p "FACTORES F - FÓRMULA DE POLE (GAS L.P. BAJA PRESIÓN)"
                    '(("TUBERÍA" 26 "MC") ("Ø" 26 "MC") ("SIN MEDIDOR" 24 "MC") ("CON MEDIDOR" 24 "MC"))
                    (reverse rows))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSCEDULA - cédula / cuantificación de materiales (+ CSV para Excel)
;;; ---------------------------------------------------------------------------
(defun c:IHSCEDULA (/ modo ss i e d k tub blk n x desp rows p csv fh num a nm trm k2 rows2)
  (ihs:start '())
  (initget "Todo Seleccionar")
  (setq modo (getkword "\nCuantificar [Todo el dibujo/Seleccionar] <Todo>: "))
  (setq ss (if (= modo "Seleccionar") (ssget '((0 . "LINE,LWPOLYLINE,ARC,POLYLINE,INSERT"))) (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC,POLYLINE,INSERT")))))
  (setq desp (/ (ihs:cfg "DESP" 0.0) 100.0) tub '() blk '())
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (cond
          ((setq d (ihs:getdata e))
           (setq k (list (car d) (cadr d) (caddr d)))
           (if (setq x (assoc k tub))
             (setq tub (subst (cons k (+ (cdr x) (ihs:largo e))) x tub))
             (setq tub (cons (cons k (ihs:largo e)) tub)))
           ;; metros por tipo de tramo y departamento
           (if (/= (nth 5 d) "")
             (progn
               (setq k2 (list (nth 5 d) (nth 6 d) (car d)))
               (if (setq x (assoc k2 trm))
                 (setq trm (subst (cons k2 (+ (cdr x) (ihs:largo e))) x trm))
                 (setq trm (cons (cons k2 (ihs:largo e)) trm))))))
          ((= (cdr (assoc 0 (entget e))) "INSERT")
           (setq nm (ihs:blk-ihs e))
           (if (and (wcmatch nm "IHS_*") (not (member nm *ihs-no-material*)) (not (wcmatch nm "IHS_CAJ*")))
             (progn
               (setq n (cond ((= nm "IHS_SAM")
                              (setq a (ihs:getatts e))
                              (strcat (cond ((cdr (assoc (cdr (assoc "TIPO" a))
                                                         '(("AF" . "SALIDA DE AGUA FRÍA PARA ")
                                                           ("AC" . "SALIDA DE AGUA CALIENTE PARA ")
                                                           ("AFAC" . "SALIDA DE AGUA FRÍA Y CALIENTE PARA ")
                                                           ("DES" . "SALIDA SANITARIA PARA ")))))
                                            ("SALIDA HIDROSANITARIA PARA "))
                                      (strcase (cond ((cdr (assoc "NOMBRE" a))) ("MUEBLE")))))
                             ((= nm "IHS_APGAS")
                              (strcat "SALIDA DE GAS PARA " (strcase (cond ((cdr (assoc "DESC" (ihs:getatts e)))) ("APARATO")))))
                             (T (strcase (ihs:desc-blk nm)))))
               (if (setq x (assoc n blk))
                 (setq blk (subst (cons n (1+ (cdr x))) x blk))
                 (setq blk (cons (cons n 1) blk))))))))))
  (if (and (null tub) (null blk))
    (alert "No se encontraron tuberías ni elementos IHS.")
    (progn
      (setq num 0 rows '())
      (foreach k (mapcar 'car *ihs-sis*)
        (foreach x (vl-sort (vl-remove-if-not '(lambda (y) (= (car (car y)) k)) tub)
                            '(lambda (a b) (< (atoi (caddr (car a))) (atoi (caddr (car b))))))
          (setq num (1+ num))
          (setq rows (cons (list (itoa num) (nth 9 (ihs:sis k)) (cadr (car x))
                                 (strcat (caddr (car x)) " mm (" (cond ((ihs:pulg (caddr (car x)))) ("-")) "\")")
                                 "m" (rtos (* (/ (cdr x) (ihs:u)) (+ 1.0 desp)) 2 2))
                           rows))))
      (foreach x (vl-sort blk '(lambda (a b) (< (car a) (car b))))
        (setq num (1+ num))
        (setq rows (cons (list (itoa num) (car x) "" "" "pza" (itoa (cdr x))) rows)))
      (setq rows (reverse rows))
      (if (setq p (ihs:pedir-tabla))
        (ihs:tabla p (strcat "CÉDULA DE MATERIALES" (if (> desp 0) (strcat " (INCLUYE " (rtos (* desp 100) 2 0) "% DE DESPERDICIO EN TUBERÍA)") ""))
                   '(("No." 10 "MC") ("CONCEPTO" 70 "ML") ("MATERIAL" 40 "ML") ("Ø" 26 "MC") ("UNIDAD" 14 "MC") ("CANTIDAD" 18 "MR"))
                   rows))
      ;; resumen por tipo de tramo (suministro, general, distribución, ramaleo) y departamento
      (if trm
        (progn
          (setq rows2 '())
          (foreach x (vl-sort trm '(lambda (a b) (< (strcat (ihs:tramo-orden (car (car a))) (cadr (car a)) (caddr (car a)))
                                                    (strcat (ihs:tramo-orden (car (car b))) (cadr (car b)) (caddr (car b))))))
            (setq rows2 (cons (list (strcase (ihs:tramo-nombre (car (car x))))
                                    (if (= (cadr (car x)) "") "-" (cadr (car x)))
                                    (nth 6 (ihs:sis (caddr (car x))))
                                    (rtos (/ (cdr x) (ihs:u)) 2 2))
                              rows2)))
          (initget "Si No")
          (if (and (/= "No" (getkword "\n¿Insertar resumen de metros por tipo de tramo y departamento? [Si/No] <Si>: "))
                   (setq p (ihs:pedir-tabla)))
            (ihs:tabla p "TUBERÍA POR TIPO DE TRAMO Y DEPARTAMENTO (m, sin desperdicio)"
                       '(("TIPO DE TRAMO" 60 "ML") ("DEPTO." 20 "MC") ("SISTEMA" 18 "MC") ("METROS" 20 "MR"))
                       (reverse rows2)))))
      (initget "Si No")
      (if (= "Si" (getkword "\n¿Exportar cédula a CSV (Excel)? [Si/No] <No>: "))
        (progn
          (setq csv (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")) "_CEDULA.csv"))
          (if (setq fh (open csv "w"))
            (progn
              (write-line "No.,Concepto,Material,Diametro,Unidad,Cantidad" fh)
              (foreach r rows
                (write-line (ihs:join (mapcar '(lambda (c) (strcat "\"" (ihs:subst-all "in" "\"" (ihs:subst-all "" "%%c" c)) "\"")) r) ",") fh))
              (close fh)
              (alert (strcat "Cédula exportada a:\n" csv)))
            (alert "No se pudo escribir el archivo CSV (guarde primero el dibujo)."))))))
  (ihs:end))

;; nivel -> Y del corte (usa p0 datum u ex del comando)
(defun ihs:yv (lv) (+ (cadr p0) (* (- lv datum) u ex)))

;;; ---------------------------------------------------------------------------
;;;  IHSPERFIL - corte longitudinal de línea sanitaria / pluvial
;;; ---------------------------------------------------------------------------
(defun ihs:cad (d / km m s)
  (setq km (fix (/ d 1000.0)) m (- d (* km 1000.0)) s (rtos m 2 2))
  (while (< (strlen s) 6) (setq s (strcat "0" s)))
  (strcat (itoa km) "+" s))

(defun c:IHSPERFIL (/ s e d inv na0 pend nt ex p0 lst fe u datum lay x y yb pts diam prev tot hrow k xprev xv)
  (ihs:start '())
  (if (and (setq s (entsel "\nSeleccione la tubería de drenaje (sanitario o pluvial): "))
           (setq d (ihs:getdata (car s))))
    (progn
      (setq e (car s) fe (ihs:fe) u (ihs:u) lay (ihs:capa-extra "IS-PERFIL"))
      (initget "Si No")
      (setq inv (= "Si" (getkword "\n¿El flujo va en sentido contrario al dibujo? [Si/No] <No>: ")))
      (if (not (setq na0 (getreal (strcat "\nN.A. al inicio (m) <" (rtos (ihs:cfg "ULTNA" 0.0) 2 2) ">: "))))
        (setq na0 (ihs:cfg "ULTNA" 0.0)))
      (if (not (setq pend (getreal (strcat "\nPendiente % <" (ihs:pendstr (nth 3 d)) ">: ")))) (setq pend (nth 3 d)))
      (if (<= pend 0) (setq pend 2.0))
      (if (not (setq nt (getreal "\nNivel de terreno / piso terminado (m) <0.00>: "))) (setq nt 0.0))
      (if (not (setq ex (getreal "\nExageración vertical <5>: "))) (setq ex 5.0))
      (if (setq p0 (getpoint "\nPunto de inserción del corte (extremo inferior izquierdo de la rasante): "))
        (progn
          (setq p0 (ihs:w p0))
          (setq lst (ihs:niveles-tub e na0 pend inv) tot (ihs:largo e))
          (setq datum (- (fix (apply 'min (mapcar 'cadr lst))) 1.0))
          (setq diam (/ (atof (nth 2 d)) 1000.0))
          ;; rasante, terreno, tubería
          (ihs:ln p0 (list (+ (car p0) tot) (cadr p0)) lay)
          (ihs:ln (list (car p0) (ihs:yv nt)) (list (+ (car p0) tot) (ihs:yv nt)) lay)
          (ihs:txt (list (car p0) (+ (ihs:yv nt) fe)) (* 0.8 (ihs:txh)) 0.0 (strcat "TERRENO / N.P.T. " (ihs:nivstr nt)) lay "BL")
          (setq pts (mapcar '(lambda (x) (list (+ (car p0) (caddr x)) (ihs:yv (cadr x)))) lst))
          (ihs:pl pts nil (ihs:capa-sis (car d)))
          (ihs:pl (mapcar '(lambda (x) (list (+ (car p0) (caddr x)) (ihs:yv (+ (cadr x) diam)))) lst) nil (ihs:capa-sis (car d)))
          ;; verticales y bandas
          (setq hrow (* 7.0 fe) yb (cadr p0))
          (setq k 0)
          (foreach r '("CADENAMIENTO" "NIVEL DE TERRENO" "NIVEL DE ARRASTRE" "PROFUNDIDAD")
            (ihs:rect (list (- (car p0) (* 38 fe)) (- yb (* k hrow))) (list (+ (car p0) tot) (- yb (* (1+ k) hrow))) lay)
            (ihs:txt (list (- (car p0) (* 37 fe)) (- yb (* (+ k 0.5) hrow))) (* 0.75 (ihs:txh)) 0.0 r lay "ML")
            (setq k (1+ k)))
          (setq xprev nil)
          (foreach x lst
            (setq xv (+ (car p0) (caddr x)))
            (ihs:ln (list xv (- yb (* 4 hrow))) (list xv (ihs:yv nt)) lay)
            (if (or (not xprev) (> (- xv xprev) (* 3.5 fe)))
              (progn
                (ihs:txt (list xv (- yb (* 0.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (ihs:cad (/ (caddr x) u)) lay "MC")
                (ihs:txt (list xv (- yb (* 1.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (ihs:nivstr nt) lay "MC")
                (ihs:txt (list xv (- yb (* 2.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (ihs:nivstr (cadr x)) lay "MC")
                (ihs:txt (list xv (- yb (* 3.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (rtos (- nt (cadr x)) 2 2) lay "MC")
                (setq xprev xv))))
          ;; datos por tramo
          (setq prev nil)
          (foreach x lst
            (if prev
              (if (> (- (caddr x) (caddr prev)) (* 15 fe))
                (ihs:txt (list (+ (car p0) (/ (+ (caddr x) (caddr prev)) 2.0)) (+ (ihs:yv (/ (+ (cadr x) (cadr prev)) 2.0)) (* 2.5 fe)))
                         (* 0.75 (ihs:txh)) 0.0
                         (strcat "L=" (rtos (/ (- (caddr x) (caddr prev)) u) 2 2) " m  "
                                 (ihs:dtxt (nth 2 d) (nth 1 d)) "  P=" (ihs:pendstr pend) "%")
                         lay "BC")))
            (setq prev x))
          (ihs:txt (list (+ (car p0) (/ tot 2.0)) (+ (ihs:yv nt) (* 8 fe))) (* 1.3 (ihs:txh)) 0.0
                   (strcat "CORTE LONGITUDINAL - " (strcase (cadr (ihs:sis (car d))))) lay "BC")
          (ihs:txt (list (+ (car p0) (/ tot 2.0)) (+ (ihs:yv nt) (* 4.5 fe))) (* 0.8 (ihs:txh)) 0.0
                   (strcat "ESC. HORIZONTAL 1:" (itoa (fix (ihs:esc))) "   ESC. VERTICAL 1:" (rtos (/ (ihs:esc) ex) 2 1)) lay "BC"))))
    (princ "\nSeleccione una tubería IHS de drenaje."))
  (ihs:end))

;;; ---- 52_acomodar.lsp ----
;;; ---------------------------------------------------------------------------
;;;  IHSACOMODAR: separa textos IHS encimados (textos, rótulos y atributos visibles)
;;; ---------------------------------------------------------------------------

;; caja (xmin ymin xmax ymax) de un objeto, o nil
(defun ihs:ac-caja (o / a b r)
  (setq r (vl-catch-all-apply 'vla-getboundingbox (list o 'a 'b)))
  (if (not (vl-catch-all-error-p r))
    (progn
      (setq a (vlax-safearray->list a) b (vlax-safearray->list b))
      (list (car a) (cadr a) (car b) (cadr b)))))

(defun ihs:ac-cruza (p q g)
  (and (< (+ (car p) g) (caddr q)) (< (+ (car q) g) (caddr p))
       (< (+ (cadr p) g) (cadddr q)) (< (+ (cadr q) g) (cadddr p))))

(defun ihs:ac-mover-caja (c dx dy)
  (list (+ (car c) dx) (+ (cadr c) dy) (+ (caddr c) dx) (+ (cadddr c) dy)))

;; ¿la caja c choca con alguna de la lista (menos la del índice propio)?
(defun ihs:ac-choca (c items yo g / r)
  (foreach it items
    (if (and (not r) (not (eq (car it) yo)) (ihs:ac-cruza c (cadr it) g)) (setq r T)))
  r)

;; textos y atributos IHS del conjunto
(defun ihs:ac-items (ss / i e o c r ty)
  (setq i 0)
  (repeat (sslength ss)
    (setq e (ssname ss i) i (1+ i) ty (cdr (assoc 0 (entget e))))
    (cond
      ((wcmatch ty "TEXT,MTEXT")
       (if (and (wcmatch (strcase (cdr (assoc 8 (entget e)))) "IH-*,IS-*,IP-*,IG-*")
                (setq o (vlax-ename->vla-object e)) (setq c (ihs:ac-caja o)))
         (setq r (cons (list o c) r))))
      ((and (= ty "INSERT") (ihs:blk-ihs e))
       (foreach a (vlax-invoke (vlax-ename->vla-object e) 'GetAttributes)
         (if (and (= (vla-get-invisible a) :vlax-false)
                  (/= (vl-string-trim " " (vla-get-textstring a)) "")
                  (setq c (ihs:ac-caja a)))
           (setq r (cons (list a c) r)))))))
  (reverse r))

(defun c:IHSACOMODAR (/ op ss items g h dirs mov sin it c w hh ok k d dx dy nc r)
  (ihs:start '())
  (initget "Seleccionar Todo")
  (setq op (getkword "\nAcomodar textos encimados [Seleccionar/Todo el dibujo] <Seleccionar>: "))
  (setq ss (if (= op "Todo")
             (ssget "_X" '((0 . "TEXT,MTEXT,INSERT")))
             (progn (princ "\nSeleccione la zona (ventana) con los textos a acomodar: ")
                    (ssget '((0 . "TEXT,MTEXT,INSERT"))))))
  (if (not ss) (princ "\nNo hay nada que acomodar.")
    (progn
      (setq items (ihs:ac-items ss) g (* 0.3 (ihs:fe)) h (ihs:txh) mov 0 sin 0
            dirs '((0 1) (0 -1) (1 0) (-1 0) (1 1) (-1 1) (1 -1) (-1 -1)))
      (princ (strcat "\nRevisando " (itoa (length items)) " texto(s)..."))
      (foreach it items
        (setq c (cadr it))
        (if (ihs:ac-choca c items (car it) g)
          (progn
            (setq w (- (caddr c) (car c)) hh (- (cadddr c) (cadr c)) ok nil k 1)
            ;; prueba posiciones alrededor, cada vez más lejos
            (while (and (not ok) (<= k 3))
              (foreach d dirs
                (if (not ok)
                  (progn
                    (setq dx (* (car d) k (+ w g g)) dy (* (cadr d) k (+ hh g g))
                          nc (ihs:ac-mover-caja c dx dy))
                    (if (not (ihs:ac-choca nc items (car it) g)) (setq ok (list dx dy nc))))))
              (setq k (1+ k)))
            (if ok
              (progn
                (setq r (vl-catch-all-apply 'vla-move
                          (list (car it) (vlax-3d-point '(0 0 0)) (vlax-3d-point (list (car ok) (cadr ok) 0.0)))))
                (if (vl-catch-all-error-p r)
                  (setq ok nil)
                  (setq items (subst (list (car it) (caddr ok)) it items) mov (1+ mov)))))
            (if (not ok)
              (progn
                (ihs:pz-marca (list (/ (+ (car c) (caddr c)) 2.0) (/ (+ (cadr c) (cadddr c)) 2.0)) "TEXTO ENCIMADO")
                (setq sin (1+ sin)))))))
      (princ (strcat "\nTextos movidos: " (itoa mov) "."
                     (if (> sin 0)
                       (strcat " " (itoa sin) " sin lugar libre: quedaron marcados en la capa IHS-REVISAR"
                               " para moverlos a mano (la marca se borra con el siguiente IHSCALCULAR).")
                       "")
                     " Si algo no le gusta, U lo regresa todo."))))
  (ihs:end))

;;; ---- 60_cajetin_biblio.lsp ----
;;; ===========================================================================
;;;  MARCO Y CAJETÍN (contenido mínimo FOVISSSTE IT-08 + formato 90x60)
;;; ===========================================================================
(setq *ihs-hojas*
  '(("90x60" 900 600 130) ("A1" 841 594 125) ("A2" 594 420 110) ("A3" 420 297 95) ("DobleCarta" 432 279 95)))

;; auxiliares de construcción del cajetín (usan g y a de ihs:caj-def)
(defun ihs:cl (ax ay bx by) (setq g (cons (list 'L ax ay bx by) g)))
(defun ihs:ct (x y h s) (setq g (cons (list 'TL x y h s) g)))
(defun ihs:ca (tag pr def x y h) (setq a (cons (list tag pr def x y h nil "L") a)))

(defun ihs:caj-def (name W H sw / x1 x2 xm yt g a)
  (setq x2 (- W 10.0) x1 (- x2 sw) xm (/ (+ x1 x2) 2.0) yt (- H 10.0) g '() a '())
  ;; marco exterior e interior
  (setq g (list (list 'R 0 0 W H) (list 'R 25 10 x2 yt) (list 'R x1 10 x2 yt)))
  ;; renglones del cajetín (de abajo hacia arriba)
  (ihs:cl x1 32 x2 32) (ihs:ct (+ x1 2) 29 1.8 "PLANO:")
  (ihs:ca "PLANO1" "Título del plano 1" "INSTALACIÓN HIDRÁULICA" (+ x1 3) 21 3.5)
  (ihs:ca "PLANO2" "Título del plano 2" "PLANTA BAJA" (+ x1 3) 14 3.5)
  (ihs:cl x1 50 x2 50) (ihs:cl xm 32 xm 50) (ihs:cl x1 41 xm 41)
  (ihs:ct (+ x1 2) 39 1.6 "ESCALA:") (ihs:ca "ESCALA" "Escala" "1:75" (+ x1 4) 34 2.5)
  (ihs:ct (+ x1 2) 48 1.6 "ACOTACIÓN:") (ihs:ca "ACOT" "Acotación" "METROS" (+ x1 4) 43 2.5)
  (ihs:ct (+ xm 2) 48 1.6 "CLAVE DE PLANO:") (ihs:ca "CLAVE" "Clave" "IH-01" (+ xm 4) 36 7.0)
  (ihs:cl x1 59 x2 59) (ihs:cl xm 50 xm 59)
  (ihs:ct (+ x1 2) 57.5 1.4 "FECHA:") (ihs:ca "FECHA" "Fecha" "" (+ x1 3) 51.5 2.2)
  (ihs:ct (+ xm 2) 57.5 1.4 "ETAPA / FASE:") (ihs:ca "FASE" "Etapa o fase" "" (+ xm 3) 51.5 2.2)
  (ihs:cl x1 68 x2 68) (ihs:cl xm 59 xm 68)
  (ihs:ct (+ x1 2) 66.5 1.4 "DIBUJÓ:") (ihs:ca "DIBUJO" "Dibujó" "" (+ x1 3) 60.5 2.2)
  (ihs:ct (+ xm 2) 66.5 1.4 "APROBÓ:") (ihs:ca "APROBO" "Aprobó" "" (+ xm 3) 60.5 2.2)
  (ihs:cl x1 77 x2 77) (ihs:cl xm 68 xm 77)
  (ihs:ct (+ x1 2) 75.5 1.4 "REVISÓ:") (ihs:ca "REVISO" "Revisó" "" (+ x1 3) 69.5 2.2)
  (ihs:ct (+ xm 2) 75.5 1.4 "PROPIETARIO / CLIENTE:") (ihs:ca "PROPIETARIO" "Propietario" "" (+ xm 3) 69.5 2.2)
  (ihs:cl x1 86 x2 86)
  (ihs:ct (+ x1 2) 84.5 1.4 "UBICACIÓN:") (ihs:ca "UBICACION" "Ubicación" "" (+ x1 3) 78.5 2.2)
  (ihs:cl x1 110 x2 110)
  (ihs:ct (+ x1 2) 108 1.6 "PROYECTÓ:")
  (ihs:ca "PROYECTISTA" "Proyectista" "" (+ x1 3) 102 2.8)
  (ihs:ca "CEDULA" "Cédula profesional" "CÉD. PROF. " (+ x1 3) 97 2.0)
  (ihs:ca "DRO" "D.R.O. / corresponsable" "D.R.O. " (+ x1 3) 93 2.0)
  (ihs:ca "CONTACTO" "Teléfono / correo" "" (+ x1 3) 89 1.8)
  ;; revisiones
  (ihs:cl x1 135 x2 135) (ihs:cl x1 130 x2 130) (ihs:cl x1 125 x2 125) (ihs:cl x1 120 x2 120) (ihs:cl x1 115 x2 115)
  (ihs:cl (+ x1 12) 110 (+ x1 12) 130) (ihs:cl (- x2 25) 110 (- x2 25) 130)
  (ihs:ct (+ x1 2) 132.5 1.8 "REVISIONES")
  (ihs:ct (+ x1 2) 127.5 1.4 "No.") (ihs:ct (+ x1 14) 127.5 1.4 "DESCRIPCIÓN") (ihs:ct (- x2 23) 127.5 1.4 "FECHA")
  ;; notas y localización
  (ihs:ct (+ x1 2) (- yt 113) 1.8 "NOTAS:")
  (ihs:cl x1 (- yt 110) x2 (- yt 110))
  (ihs:ct (+ x1 2) (- yt 43) 1.6 "LOCALIZACIÓN:")
  (ihs:cl x1 (- yt 40) x2 (- yt 40))
  (ihs:ca "OBRA" "Nombre del proyecto" "PROYECTO" (+ x1 4) (- yt 18) 6.0)
  (ihs:ca "EMPRESA" "Empresa / despacho" "" (+ x1 4) (- yt 30) 2.5)
  (ihs:mkblock name (reverse g) (reverse a)))

(defun ihs:caj-atts ()
  (list (cons "OBRA" (ihs:cfg "PROY" "PROYECTO")) (cons "PROYECTO" (ihs:cfg "PROY" "PROYECTO"))
        (cons "UBICACION" (ihs:cfg "UBIC" "")) (cons "PROPIETARIO" (ihs:cfg "PROP" ""))
        (cons "PROYECTISTA" (ihs:cfg "PROYECTISTA" ""))
        (cons "CEDULA" (strcat "CÉD. PROF. " (ihs:cfg "CED" "")))
        (cons "DRO" (strcat "D.R.O. " (ihs:cfg "DRO" ""))) (cons "CONTACTO" (ihs:cfg "CONTACTO" ""))
        (cons "EMPRESA" (ihs:cfg "EMPRESA" "")) (cons "DIBUJO" (ihs:cfg "DIB" "")) (cons "DIBUJO_POR" (ihs:cfg "DIB" ""))
        (cons "REVISO" (ihs:cfg "REV" "")) (cons "APROBO" (ihs:cfg "APR" ""))
        (cons "FECHA" (ihs:cfg "FECHA" "")) (cons "FASE" (ihs:cfg "FASE" ""))
        (cons "ESCALA" (strcat "1:" (itoa (fix (ihs:esc)))))
        (cons "ACOT" (if (= (ihs:cfg "UNI" "m") "mm") "MILÍMETROS" "METROS"))
        (cons "ACOTACION" (if (= (ihs:cfg "UNI" "m") "mm") "MILÍMETROS" "METROS"))
        (cons "CLAVE" (ihs:cfg "CLAVE" "IH-01"))))

(defun ihs:en-papel () (and (= (getvar "TILEMODE") 0) (= (getvar "CVPORT") 1)))

;; datos propios de cada plano: clave (en papel, campo con el nombre del layout) y título
(defun ihs:caj-plano (/ t1 t2 v)
  (setq t1 (ihs:cfg "PLANO1" "INSTALACIÓN HIDRÁULICA") t2 (ihs:cfg "PLANO2" "PLANTA BAJA"))
  (setq v (getstring T (strcat "\nTítulo del plano, renglón 1 <" t1 ">: ")))
  (if (/= v "") (setq t1 (strcase v)))
  (setq v (getstring T (strcat "\nTítulo del plano, renglón 2 <" t2 ">: ")))
  (if (/= v "") (setq t2 (strcase v)))
  (ihs:setcfg "PLANO1" t1) (ihs:setcfg "PLANO2" t2)
  (list (cons "PLANO1" t1) (cons "PLANO2" t2)
        (cons "CLAVE" (if (ihs:en-papel) "%<\\AcVar ctab>%" (ihs:cfg "CLAVE" "IH-01")))))

;; marca un cajetín insertado para poder actualizarlo después
(defun ihs:caj-marcar (e)
  (if (not (tblsearch "APPID" "IHS_CAJ")) (regapp "IHS_CAJ"))
  (entmod (append (entget e) (list (list -3 (list "IHS_CAJ" (cons 1000 "CAJETIN"))))))
  (vl-catch-all-apply 'vla-update (list (vlax-ename->vla-object e))))

;; atributos generales (sin clave ni título, que son de cada plano)
(defun ihs:caj-generales ()
  (vl-remove-if '(lambda (x) (member (car x) '("CLAVE" "PLANO1" "PLANO2"))) (ihs:caj-atts)))

(defun ihs:caj-actualizar (/ ss i e n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (or (wcmatch (strcase (cdr (assoc 2 (entget e)))) "IHS_CAJ_*")
              (assoc -3 (entget e '("IHS_CAJ"))))
        (progn (ihs:setatts (vlax-ename->vla-object e) (ihs:caj-generales)) (setq n (1+ n))))))
  (princ (strcat "\n" (itoa n) " cajetín(es) actualizados en todos los layouts (clave y título de cada plano se respetan).")))

(defun c:IHSCAJETIN (/ h hj name p sc f e)
  (ihs:start '("ATTREQ" "CLAYER"))
  (setvar "ATTREQ" 0)
  (initget "90x60 A1 A2 A3 DobleCarta ARchivo ACtualizar")
  (setq h (ihs:kw (getkword (strcat "\nTamaño de hoja [90x60/A1/A2/A3/DobleCarta/ARchivo (mi solapa DWG)/ACtualizar datos generales] <"
                                    (ihs:cfg "HOJA" "90x60") ">: "))
                  '("Archivo" "Actualizar")))
  (if (not h) (setq h (ihs:cfg "HOJA" "90x60")))
  (if (/= h "Actualizar") (ihs:setcfg "HOJA" h))
  (setq sc (if (= (getvar "CVPORT") 1) 1.0 (ihs:fe)))
  (cond
    ((= h "Actualizar") (ihs:caj-actualizar))
    ((= h "Archivo")
     (setq f (ihs:reg-get "SOLAPA" ""))
     (if (or (= f "") (not (findfile f)))
       (setq f (getfiled "Seleccione su solapa / cajetín (DWG)" "" "dwg" 0)))
     (if f
       (progn
         (ihs:reg-put "SOLAPA" f)
         (if (setq p (getpoint (strcat "\nPunto de inserción de la solapa (escala " (rtos sc 2 4) "): ")))
           (progn
             (ihs:capa-extra "I-CAJETIN")
             (setvar "CLAYER" "I-CAJETIN")
             (command "_.-INSERT" f p sc sc 0)
             (while (> (getvar "CMDACTIVE") 0) (command ""))
             (setq e (entlast))
             (ihs:setatts (vlax-ename->vla-object e) (append (ihs:caj-generales) (ihs:caj-plano)))
             (ihs:caj-marcar e)
             (princ "\nSolapa insertada; los atributos con nombres iguales a los de IHS se llenaron solos."))))))
    (T
     (setq hj (assoc h *ihs-hojas*) name (strcat "IHS_CAJ_" (strcase h)))
     (if (not (tblsearch "BLOCK" name)) (ihs:caj-def name (float (nth 1 hj)) (float (nth 2 hj)) (float (nth 3 hj))))
     (if (setq p (getpoint (strcat "\nEsquina inferior izquierda de la hoja (escala " (rtos sc 2 4) "): ")))
       (progn
         (setq e (ihs:insertar name (ihs:w p) 0.0 sc (ihs:capa-extra "I-CAJETIN") (append (ihs:caj-generales) (ihs:caj-plano))))
         (ihs:caj-marcar e)
         (princ (strcat "\nCajetín insertado."
                        (if (ihs:en-papel) " La clave de plano es el nombre de este layout (se actualiza sola al renombrarlo)." "")
                        " Edite los datos con doble clic (EATTEDIT)."))))))
  (ihs:end))

;;; ===========================================================================
;;;  BIBLIOTECA DE BLOQUES DEL USUARIO (DWG externo, vía ObjectDBX)
;;;  Permite usar sus propios bloques (dinámicos) en lugar de los de IHS.
;;; ===========================================================================
(setq *ihs-regkey* "HKEY_CURRENT_USER\\Software\\IHS_Instalaciones")
(defun ihs:reg-get (k def / v) (setq v (vl-registry-read *ihs-regkey* k)) (if v v def))
(defun ihs:reg-put (k v) (vl-registry-write *ihs-regkey* k v))

(defun ihs:mapa ()
  (if (not *ihs-mapa*)
    (setq *ihs-mapa*
      (vl-remove nil
        (mapcar '(lambda (s / p) (if (setq p (vl-string-search "=" s)) (cons (substr s 1 p) (substr s (+ p 2)))))
                (ihs:str2lst (ihs:reg-get "MAPA" "") "|")))))
  *ihs-mapa*)
(defun ihs:mapa-guardar ()
  (ihs:reg-put "MAPA" (ihs:join (mapcar '(lambda (x) (strcat (car x) "=" (cdr x))) *ihs-mapa*) "|")))

(defun ihs:dbx-abrir (f / v dbx)
  (setq v (atoi (substr (getvar "ACADVER") 1 2)))
  (setq dbx (vl-catch-all-apply 'vla-getinterfaceobject
              (list *ihs-acad* (if (< v 16) "ObjectDBX.AxDbDocument" (strcat "ObjectDBX.AxDbDocument." (itoa v))))))
  (if (vl-catch-all-error-p dbx)
    (progn (princ "\nNo se pudo iniciar ObjectDBX.") nil)
    (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-open (list dbx f)))
      (progn
        (vlax-release-object dbx)
        (alert (strcat "No se pudo abrir la biblioteca:\n" f
                       "\n\nSi fue guardada en una versión más nueva de AutoCAD,"
                       "\nábrala y use GUARDAR COMO > AutoCAD 2013 (*.dwg)."))
        nil)
      dbx)))

(defun ihs:bib-bloques (f / dbx r)
  (if (setq dbx (ihs:dbx-abrir f))
    (progn
      (vlax-for b (vla-get-blocks dbx)
        (if (and (= (vla-get-islayout b) :vlax-false) (= (vla-get-isxref b) :vlax-false)
                 (not (wcmatch (vla-get-name b) "`**,_*")))
          (setq r (cons (vla-get-name b) r))))
      (vlax-release-object dbx)))
  (acad_strlsort r))

(defun ihs:bib-importar (nombres)
  (ihs:bib-importar-de (ihs:reg-get "BIBDWG" "") nombres))
(defun ihs:bib-importar-de (f nombres / dbx objs arr n)
  (setq nombres (vl-remove-if '(lambda (x) (tblsearch "BLOCK" x)) nombres))
  (if (and nombres (/= f "") (findfile f) (setq dbx (ihs:dbx-abrir f)))
    (progn
      (foreach x nombres
        (if (not (vl-catch-all-error-p (setq n (vl-catch-all-apply 'vla-item (list (vla-get-blocks dbx) x)))))
          (setq objs (cons n objs))))
      (if objs
        (progn
          (setq arr (vlax-make-safearray vlax-vbObject (cons 0 (1- (length objs)))))
          (vlax-safearray-fill arr objs)
          (vl-catch-all-apply 'vla-copyobjects (list dbx arr (vla-get-blocks (ihs:doc))))))
      (vlax-release-object dbx)))
  (vl-every '(lambda (x) (tblsearch "BLOCK" x)) nombres))

(defun ihs:bib-equivalente (name / r)
  (if (setq r (cdr (assoc name (ihs:mapa))))
    (progn (if (not (tblsearch "BLOCK" r)) (ihs:bib-importar (list r)))
           (if (tblsearch "BLOCK" r) r nil))
    nil))

(defun c:IHSBIBLIO (/ f blks res sel)
  (ihs:start '("ATTREQ" "ATTDIA"))
  (setq f (ihs:reg-get "BIBDWG" ""))
  (if (or (= f "") (not (findfile f)))
    (setq f (getfiled "Seleccione su biblioteca de bloques (DWG)" "" "dwg" 0)))
  (if f
    (progn
      (ihs:reg-put "BIBDWG" f)
      (if (setq blks (ihs:bib-bloques f))
        (progn
          (setq res (ihs:dlg-biblio f blks))
          (cond
            ((= (car res) "INS")
             (setq sel (cadr res))
             (if (ihs:bib-importar (list sel))
               (progn
                 (setvar "ATTREQ" 1) (setvar "ATTDIA" 0)
                 (princ (strcat "\nInsertando " sel " (escala sugerida " (rtos (ihs:fe) 2 4) ")"))
                 (command "_.-INSERT" sel "_S" (ihs:fe))
                 (while (> (getvar "CMDACTIVE") 0) (command pause)))))
            ((= (car res) "CAMBIAR")
             (ihs:reg-put "BIBDWG" "")
             (princ "\nVuelva a ejecutar IHSBIBLIO para elegir otra biblioteca."))))
        (princ "\nLa biblioteca no contiene bloques o no se pudo leer."))))
  (ihs:end))

;;; ===========================================================================
;;;  IHSDETALLE - detalles tipo (biblioteca IHS-Detalles.dwg, bloques «DET-...»)
;;;  Los detalles están a tamaño real en mm, sin sólidos ni regiones (nada del modelador),
;;;  con textos y cotas de 2 mm y título de 3.5 mm a la escala de cada detalle.
;;; ===========================================================================
(defun ihs:det-archivo (/ f)
  (setq f (ihs:reg-get "DETDWG" ""))
  (if (or (= f "") (not (findfile f)))
    (setq f (cond ((findfile "IHS-Detalles.dwg"))
                  ((findfile (strcat (ihs:dir-ihs) "\\IHS-Detalles.dwg")))
                  ((findfile (strcat (ihs:dir-ihs) "\\detalles\\IHS-Detalles.dwg")))
                  ((getfiled "Biblioteca de detalles IHS (IHS-Detalles.dwg)" "IHS-Detalles" "dwg" 0)))))
  (if f (ihs:reg-put "DETDWG" f))
  f)

(defun c:IHSDETALLE (/ f blks i sel p)
  (ihs:start '("ATTREQ"))
  (if (setq f (ihs:det-archivo))
    (if (setq blks (vl-remove-if-not '(lambda (b) (wcmatch (strcase b) "DET-*")) (ihs:bib-bloques f)))
      (if (setq i (ihs:dlg-lista "Detalles tipo IHS" (mapcar '(lambda (b) (substr b 5)) blks)
                                 "A tamaño real; textos de 2 mm a la escala que dice cada título."))
        (progn
          (setq sel (nth i blks))
          (if (ihs:bib-importar-de f (list sel))
            (if (setq p (getpoint "\nPunto de inserción del detalle (esquina inferior izquierda): "))
              (progn
                (setvar "ATTREQ" 0)
                (command "_.-INSERT" sel "_non" p (/ (ihs:u) 1000.0) "" 0)
                (princ (strcat "\n" (substr sel 5) " insertado a tamaño real.")))))))
      (princ "\nLa biblioteca no tiene bloques DET-... (¿abrió el DXF y lo guardó como DWG?)")))
  (ihs:end))

;;; ---- cuadros de diálogo DCL (embebidos) ----
(setq *ihs-dcl* (list
  "// IHS - cuadros de diálogo (se escriben a un archivo temporal al cargar IHS.lsp)"
  "ihsbtn : button { fixed_width = true; width = 34; }"
  ""
  "ihs_main : dialog {"
  "  label = \"IHS - Instalaciones Hidrosanitarias, Pluviales y Gas\";"
  "  : row {"
  "    : column {"
  "      : boxed_column { label = \"Proyecto\";"
  "        : ihsbtn { key = \"IHSCONFIG\";  label = \"Configurar proyecto...\"; }"
  "        : ihsbtn { key = \"IHSCAPAS\";   label = \"Crear capas, estilos y acotación\"; }"
  "        : ihsbtn { key = \"IHSCAJETIN\"; label = \"Marco y cajetín\"; }"
  "        : ihsbtn { key = \"IHSBIBLIO\";  label = \"Mi biblioteca de bloques...\"; }"
  "        : ihsbtn { key = \"IHSNIVELES\"; label = \"Marcos de planta (niveles)...\"; }"
  "        : ihsbtn { key = \"IHSBARRA\";   label = \"Agregar menú IHS a la barra\"; }"
  "      }"
  "      : boxed_column { label = \"Tuberías\";"
  "        : ihsbtn { key = \"IHSTUB\";     label = \"Dibujar tubería...\"; }"
  "        : ihsbtn { key = \"IHSASIGNAR\"; label = \"Asignar / modificar datos...\"; }"
  "        : ihsbtn { key = \"IHSETQ\";     label = \"Etiquetar tubería\"; }"
  "        : ihsbtn { key = \"IHSFLUJO\";   label = \"Flecha de sentido de flujo\"; }"
  "        : ihsbtn { key = \"IHSACTETQ\";  label = \"Actualizar etiquetas\"; }"
  "        : ihsbtn { key = \"IHSCURVAR\";  label = \"Doblar PEX / multicapa\"; }"
  "        : ihsbtn { key = \"IHSINFO\";    label = \"Información de tubería\"; }"
  "        : ihsbtn { key = \"IHSISO\";     label = \"Isométrico...\"; }"
  "        : ihsbtn { key = \"IHSQUITAR\";  label = \"Quitar etiqueta, flecha o nicho\"; }"
  "        : ihsbtn { key = \"IHSACOMODAR\"; label = \"Acomodar textos encimados\"; }"
  "        : ihsbtn { key = \"IHSCOPIAR\";  label = \"Copiar instalación (departamentos)\"; }"
  "        : ihsbtn { key = \"IHSESPEJO\";  label = \"Reflejar instalación (espejo)\"; }"
  "        : ihsbtn { key = \"IHSCLAVE\";   label = \"Clave de departamento en muebles\"; }"
  "        : ihsbtn { key = \"IHSMONTANTE\"; label = \"Clave de montantes (varios)\"; }"
  "      }"
  "    }"
  "    : column {"
  "      : boxed_column { label = \"Elementos\";"
  "        : ihsbtn { key = \"IHSSIMB\";    label = \"Insertar símbolo...\"; }"
  "        : ihsbtn { key = \"IHSMUEBLE\";  label = \"Salida a mueble (UM / UD)...\"; }"
  "        : ihsbtn { key = \"IHSAPARATO\"; label = \"Aparato de gas...\"; }"
  "        : ihsbtn { key = \"IHSBOMBA\";   label = \"Datos de bombeo\"; }"
  "        : ihsbtn { key = \"IHSEQUIPO\";  label = \"Datos de calentador / toma\"; }"
  "        : ihsbtn { key = \"IHSCISTERNA\"; label = \"Cisterna a contorno real\"; }"
  "        : ihsbtn { key = \"IHSNICHO\";   label = \"Nicho de medidores\"; }"
  "        : ihsbtn { key = \"IHSREG\";     label = \"Registro sanitario\"; }"
  "        : ihsbtn { key = \"IHSNIV\";     label = \"Nivel (NPT, NA, NT...)\"; }"
  "        : ihsbtn { key = \"IHSNIVTUB\";  label = \"Niveles de arrastre en drenaje\"; }"
  "        : ihsbtn { key = \"IHSPERFIL\";  label = \"Corte longitudinal sanitario\"; }"
  "      }"
  "      : boxed_column { label = \"Cálculo\";"
  "        : ihsbtn { key = \"IHSCALCAF\";  label = \"Hidráulico (Hunter)\"; }"
  "        : ihsbtn { key = \"IHSCALCSAN\"; label = \"Sanitario (unidades de descarga)\"; }"
  "        : ihsbtn { key = \"IHSCALCPLU\"; label = \"Pluvial\"; }"
  "        : ihsbtn { key = \"IHSCALCGAS\"; label = \"Gas L.P. (fórmula de Pole)\"; }"
  "      }"
  "      : boxed_column { label = \"Motor Instalaciones NTC\";"
  "        : ihsbtn { key = \"IHSNUDOS\";    label = \"Nudos (tees) y puntos de revisión\"; }"
  "        : ihsbtn { key = \"IHSCALCULAR\"; label = \"CALCULAR TODO y regresar diámetros\"; }"
  "        : ihsbtn { key = \"IHSMOTOR\";    label = \"Ubicar motor de cálculo...\"; }"
  "      }"
  "    }"
  "    : column {"
  "      : boxed_column { label = \"Documentación del plano\";"
  "        : ihsbtn { key = \"IHSSIMBOLOGIA\"; label = \"Cuadro de simbología\"; }"
  "        : ihsbtn { key = \"IHSNOTAS\";      label = \"Notas generales\"; }"
  "        : ihsbtn { key = \"IHSTABLAS\";     label = \"Tablas de referencia\"; }"
  "        : ihsbtn { key = \"IHSCEDULA\";     label = \"Cédula de materiales\"; }"
  "        : ihsbtn { key = \"IHSREVISION\";   label = \"Recuadro de revisión\"; }"
  "        : ihsbtn { key = \"IHSANOTATIVO\";  label = \"Textos y símbolos anotativos\"; }"
  "        : ihsbtn { key = \"IHSCOLORES\";    label = \"Colores RGB de capas\"; }"
  "        : ihsbtn { key = \"IHSAYUDA\";      label = \"Ayuda / lista de comandos\"; }"
  "      }"
  "      : boxed_column { label = \"Proyecto actual\";"
  "        : text { key = \"info1\"; width = 34; }"
  "        : text { key = \"info2\"; width = 34; }"
  "        : text { key = \"info3\"; width = 34; }"
  "      }"
  "      spacer_1;"
  "      : button { key = \"cancel\"; label = \"Cerrar\"; is_cancel = true; fixed_width = true; width = 14; alignment = centered; }"
  "    }"
  "  }"
  "}"
  ""
  "ihs_cfg : dialog {"
  "  label = \"IHS - Configuración del proyecto\";"
  "  : row {"
  "    : boxed_column { label = \"Dibujo y criterios\";"
  "      : popup_list { key = \"esc\";  label = \"Escala del plano  1:\"; edit_width = 10; }"
  "      : popup_list { key = \"uni\";  label = \"Unidades del dibujo\"; edit_width = 14; }"
  "      : popup_list { key = \"dfmt\"; label = \"Formato de diámetros\"; edit_width = 14; }"
  "      : edit_box   { key = \"txh\";  label = \"Altura de texto (mm en papel)\"; edit_width = 6; }"
  "      : edit_box   { key = \"napfx\"; label = \"Prefijo nivel de arrastre\"; edit_width = 6; }"
  "      : popup_list { key = \"umc\";  label = \"Criterio de unidades mueble\"; edit_width = 18; }"
  "      : edit_box   { key = \"lluvia\"; label = \"Intensidad de lluvia (mm/h)\"; edit_width = 6; }"
  "      : edit_box   { key = \"apb\";  label = \"m2 de azotea por bajada Ø100\"; edit_width = 6; }"
  "      : edit_box   { key = \"gasconx\"; label = \"% long. extra por conexiones (gas)\"; edit_width = 6; }"
  "      : toggle     { key = \"gasmed\"; label = \"Instalación de gas con medidor\"; }"
  "      : toggle     { key = \"gasren\"; label = \"Gas baja presión con Renouard (no NOM; normal: Dr. Pole)\"; }"
  "      : edit_box   { key = \"desp\"; label = \"% desperdicio en cédula\"; edit_width = 6; }"
  "      : toggle     { key = \"rgb\";  label = \"Colores True Color (RGB) en capas\"; }"
  "      : toggle     { key = \"anot\"; label = \"Textos y símbolos anotativos\"; }"
  "    }"
  "    : boxed_column { label = \"Cálculo con Instalaciones NTC\";"
  "      : edit_box { key = \"pminproy\"; label = \"Presión mínima en muebles (m.c.a.)\"; edit_width = 6; }"
  "      : edit_box { key = \"habdep\";   label = \"Habitantes por departamento\"; edit_width = 6; }"
  "      : edit_box { key = \"ndep\";     label = \"Departamentos (0 = contar claves)\"; edit_width = 6; }"
  "      : edit_box { key = \"dotacion\"; label = \"Dotación (l/hab/día)\"; edit_width = 6; }"
  "      : edit_box { key = \"diasres\";  label = \"Días de reserva (cisterna)\"; edit_width = 6; }"
  "      : text { key = \"ndepinfo\"; width = 40; }"
  "      : text { label = \"Presión 0 = la mínima de cada mueble.\"; }"
  "      : text { label = \"Habitantes 0 = el valor del programa.\"; }"
  "      : button { key = \"crit\"; label = \"Criterios de cálculo...\"; }"
  "    }"
  "    : boxed_column { label = \"Datos para el cajetín\";"
  "      : edit_box { key = \"PROY\";  label = \"Proyecto / obra\"; edit_width = 36; }"
  "      : edit_box { key = \"UBIC\";  label = \"Ubicación\"; edit_width = 36; }"
  "      : edit_box { key = \"PROP\";  label = \"Propietario / cliente\"; edit_width = 36; }"
  "      : edit_box { key = \"EMPRESA\"; label = \"Empresa / despacho\"; edit_width = 36; }"
  "      : edit_box { key = \"PROYECTISTA\"; label = \"Proyectó\"; edit_width = 36; }"
  "      : edit_box { key = \"CED\";   label = \"Cédula profesional\"; edit_width = 36; }"
  "      : edit_box { key = \"DRO\";   label = \"D.R.O. / corresponsable\"; edit_width = 36; }"
  "      : edit_box { key = \"CONTACTO\"; label = \"Teléfono / correo\"; edit_width = 36; }"
  "      : edit_box { key = \"DIB\";   label = \"Dibujó\"; edit_width = 36; }"
  "      : edit_box { key = \"REV\";   label = \"Revisó\"; edit_width = 36; }"
  "      : edit_box { key = \"APR\";   label = \"Aprobó\"; edit_width = 36; }"
  "      : edit_box { key = \"FECHA\"; label = \"Fecha\"; edit_width = 36; }"
  "      : edit_box { key = \"FASE\";  label = \"Etapa / fase\"; edit_width = 36; }"
  "      : edit_box { key = \"CLAVE\"; label = \"Clave de plano\"; edit_width = 36; }"
  "    }"
  "  }"
  "  ok_cancel;"
  "}"
  ""
  "ihs_tub : dialog {"
  "  label = \"IHS - Datos de tubería\";"
  "  : text { key = \"tit\"; width = 50; }"
  "  : boxed_column {"
  "    : text { key = \"cinfo\"; label = \"Marque lo que quiere cambiar (al modificar se deja lo demás como está)\"; }"
  "    : row { : popup_list { key = \"sis\"; label = \"Sistema\"; edit_width = 34; } : toggle { key = \"c_sis\"; label = \"\"; width = 3; fixed_width = true; } }"
  "    : row { : popup_list { key = \"mat\"; label = \"Material\"; edit_width = 34; } : toggle { key = \"c_mat\"; label = \"\"; width = 3; fixed_width = true; } }"
  "    : row { : popup_list { key = \"dia\"; label = \"Diámetro nominal\"; edit_width = 34; } : toggle { key = \"c_dia\"; label = \"\"; width = 3; fixed_width = true; } }"
  "    : toggle { key = \"fijo\"; label = \"Diámetro fijo (el cálculo no lo cambia; p. ej. albañal de 6 pulg.)\"; }"
  "    : row { : popup_list { key = \"via\"; label = \"Trayectoria\"; edit_width = 34; } : toggle { key = \"c_via\"; label = \"\"; width = 3; fixed_width = true; } }"
  "    : row { : edit_box   { key = \"pend\"; label = \"Pendiente (%)\"; edit_width = 8; } : toggle { key = \"c_pend\"; label = \"\"; width = 3; fixed_width = true; } }"
  "  }"
  "  : boxed_row { label = \"Clasificación del tramo\";"
  "    : popup_list { key = \"tramo\"; label = \"Tipo\"; edit_width = 30; }"
  "    : toggle { key = \"c_tramo\"; label = \"\"; width = 3; fixed_width = true; }"
  "    : edit_box   { key = \"clave\"; label = \"Depto.\"; edit_width = 8; }"
  "    : toggle { key = \"c_clave\"; label = \"\"; width = 3; fixed_width = true; }"
  "  }"
  "  : toggle { key = \"etq\"; label = \"Etiquetar tramos automáticamente\"; }"
  "  : toggle { key = \"flu\"; label = \"Flechas de sentido de flujo (dibuje en el sentido del flujo)\"; }"
  "  : toggle { key = \"lon\"; label = \"Poner la longitud del tramo (L= m) abajo del tubo, en todo el plano\"; }"
  "  : boxed_column { label = \"PEX y multicapa\";"
  "    : popup_list { key = \"giro\"; label = \"Cambios de dirección\"; edit_width = 30; }"
  "    : toggle { key = \"cal\"; label = \"Doblado en caliente (radio menor, solo PEX-a)\"; }"
  "  }"
  "  : text { key = \"info\"; width = 50; }"
  "  ok_cancel;"
  "}"
  ""
  "ihs_simb : dialog {"
  "  label = \"IHS - Insertar símbolo\";"
  "  : popup_list { key = \"cat\"; label = \"Categoría\"; edit_width = 30; }"
  "  : list_box { key = \"lst\"; height = 16; width = 52; }"
  "  ok_cancel;"
  "}"
  ""
  "ihs_aviso : dialog {"
  "  label = \"IHS - Revisar\";"
  "  : text { key = \"tit\"; width = 80; }"
  "  : list_box { key = \"lst\"; height = 10; width = 90; }"
  "  : text { key = \"ins1\"; width = 90; }"
  "  : text { key = \"ins2\"; width = 90; }"
  "  : row {"
  "    : button { key = \"accion\"; label = \"Corregir\"; is_default = true; width = 24; }"
  "    : button { key = \"seguir\"; label = \"Seguir sin cambiar\"; width = 24; }"
  "    : button { key = \"cancel\"; label = \"Cancelar\"; is_cancel = true; width = 14; }"
  "  }"
  "}"
  ""
  "ihs_bombas : dialog {"
  "  label = \"IHS - Bombas que cumplen\";"
  "  : text { key = \"tit\"; width = 110; }"
  "  : text { key = \"req\"; width = 110; }"
  "  : list_box { key = \"hdr\"; height = 2; width = 120; tabs = \"38 48 60 68 78 86 94\"; is_enabled = false; }"
  "  : list_box { key = \"lst\"; height = 9; width = 120; tabs = \"38 48 60 68 78 86 94\"; }"
  "  : text { key = \"info1\"; width = 110; }"
  "  : text { key = \"info2\"; width = 110; }"
  "  : row {"
  "    : button { key = \"accept\"; label = \"Usar la marcada\"; is_default = true; width = 18; }"
  "    : button { key = \"cancel\"; label = \"Dejar la primera\"; is_cancel = true; width = 18; }"
  "  }"
  "}"
  ""
  "ihs_lista : dialog {"
  "  label = \"IHS\";"
  "  : text { key = \"tit\"; width = 60; }"
  "  : list_box { key = \"lst\"; height = 18; width = 70; tabs = \"38 46 54 62\"; }"
  "  : text { key = \"info\"; width = 60; }"
  "  ok_cancel;"
  "}"
  ""
  "ihs_bib : dialog {"
  "  label = \"IHS - Mi biblioteca de bloques\";"
  "  : text { key = \"file\"; width = 70; }"
  "  : row {"
  "    : list_box { key = \"lst\"; label = \"Bloques de la biblioteca\"; height = 20; width = 40; }"
  "    : column {"
  "      : popup_list { key = \"simb\"; label = \"Equivale al símbolo IHS:\"; edit_width = 36; }"
  "      : text { key = \"info\"; width = 40; }"
  "      : button { key = \"asg\"; label = \"Asignar equivalencia\"; }"
  "      : button { key = \"ins\"; label = \"Insertar bloque seleccionado\"; }"
  "      : button { key = \"cambiar\"; label = \"Cambiar archivo de biblioteca\"; }"
  "      spacer_1;"
  "      : text { value = \"Con una equivalencia, IHS usará su bloque\"; }"
  "      : text { value = \"en lugar del suyo (simbología, cédula, etc.).\"; }"
  "      spacer_1;"
  "      : button { key = \"cancel\"; label = \"Cerrar\"; is_cancel = true; }"
  "    }"
  "  }"
  "}"
  ""
  "ihs_crit : dialog {"
  "  label = \"IHS - Criterios de cálculo\";"
  "  : popup_list { key = \"grp\"; label = \"Grupo\"; edit_width = 44; }"
  "  : list_box { key = \"lst\"; width = 100; height = 20; tabs = \"64 80\"; tab_truncate = true; }"
  "  : row {"
  "    : edit_box { key = \"val\"; label = \"Valor\"; edit_width = 14; }"
  "    : button { key = \"cambiar\"; label = \"Cambiar\"; fixed_width = true; }"
  "    : button { key = \"omision\"; label = \"Valor por omisión\"; fixed_width = true; }"
  "    : button { key = \"todos\"; label = \"Todos por omisión\"; fixed_width = true; }"
  "  }"
  "  : text { key = \"info\"; width = 100; }"
  "  : text { label = \"* = cambiado en este dibujo. Se guardan en el DWG y se usan en IHSCALCULAR.\"; }"
  "  ok_cancel;"
  "}"))

;;; ---- 70_interfaz.lsp ----
;;; ===========================================================================
;;;  INTERFAZ: CUADROS DE DIÁLOGO, CONFIGURACIÓN, CAPAS, MENÚ, AYUDA
;;; ===========================================================================
(defun ihs:dcl-id (/ fh)
  (if (or (not *ihs-dcl-file*) (not (findfile *ihs-dcl-file*)))
    (progn
      (setq *ihs-dcl-file* (vl-filename-mktemp "ihs" nil ".dcl"))
      (setq fh (open *ihs-dcl-file* "w"))
      (foreach l *ihs-dcl* (write-line l fh))
      (close fh)))
  (load_dialog *ihs-dcl-file*))

(defun ihs:fill (k l) (start_list k) (mapcar 'add_list l) (end_list))

;;; ---------------------------------------------------------------------------
;;;  Diálogo de tubería -> (sis mat dia pend via etq flu)
;;; ---------------------------------------------------------------------------
(defun ihs:tub-refresh (/ fam mats dias i)
  (ihs:paso "cuadro: actualizar lista")
  (setq fam (ihs:sis-fam sis))
  (setq mats (mapcar 'car (ihs:mats fam)) dias (ihs:diams fam))
  (if (not (member mat mats)) (setq mat (car mats)))
  (if (not (member dia dias)) (setq dia (nth 8 (ihs:sis sis))))
  (ihs:fill "mat" mats) (set_tile "mat" (itoa (cond ((ihs:pos mat mats)) (0))))
  (ihs:fill "dia" (mapcar '(lambda (d) (strcat d " mm  (" (cond ((ihs:pulg d)) ("-")) "\")")) dias))
  (set_tile "dia" (itoa (cond ((ihs:pos dia dias)) (0))))
  (mode_tile "pend" (if (ihs:grav-p sis) 0 1))
  (mode_tile "via" (if (ihs:grav-p sis) 1 0))
  (ihs:paso "cuadro: opciones PEX")
  (mode_tile "giro" (if (ihs:flex-p mat) 0 1))
  (mode_tile "cal" (if (and (ihs:flex-p mat) (wcmatch mat "PEX-a*")) 0 1))
  ;; clasificación del tramo: la lista cambia con el sistema (sanitario/pluvial: colector, bajada…)
  (if (and tkeys (setq i (get_tile "tramo")) (/= i "")) (setq tp (nth (atoi i) tkeys)))
  (setq tkeys (ihs:tramos-de sis))
  (if (not (member tp tkeys)) (setq tp ""))
  (if (and (= sis "VEN") (= tp "")) (setq tp "VEN"))       ; tubo del sistema de ventilación
  (ihs:fill "tramo" (mapcar 'ihs:tramo-nombre tkeys))
  (set_tile "tramo" (itoa (ihs:pos tp tkeys)))
  (ihs:paso "cuadro: pendiente e info")
  (if (and (ihs:grav-p sis) (<= (atof (get_tile "pend")) 0.0)) (set_tile "pend" "2"))
  (set_tile "info" (strcat "Capa: " (ihs:sis-capa sis) "    Familia: "
                           (cdr (assoc fam '(("PRES" . "a presión") ("GRAV" . "por gravedad")
                                             ("GAS" . "gas") ("PCI" . "contra incendio")))))))

;; marca la casilla «cambiar» k (solo al modificar)
(defun ihs:tub-marca (k) (if *ihs-tub-modif* (set_tile k "1")))

(defun ihs:dlg-tub (d0 tit / id sis mat dia pend via etq flu res keys giro cal giros tp cl tkeys ck cam m0 d1)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_tub" id)) (progn (alert "No se pudo cargar el cuadro de diálogo.") (exit)))
  (ihs:paso "cuadro: datos anteriores")
  (if (not d0) (setq d0 (ihs:cfg "ULTTUB" '("AF" "CPVC" "19" 0.0 "" T nil))))
  (if (not (and (listp d0) (>= (length d0) 5))) (setq d0 '("AF" "CPVC" "19" 0.0 "" T nil)))
  (setq keys (mapcar 'car *ihs-sis*))
  (setq sis (nth 0 d0) mat (nth 1 d0) dia (nth 2 d0) pend (nth 3 d0) via (nth 4 d0)
        etq (if (> (length d0) 5) (nth 5 d0) T) flu (if (> (length d0) 6) (nth 6 d0) (ihs:grav-p sis)))
  (if (not (member sis keys)) (setq sis "AF"))
  (ihs:paso "cuadro: llenar")
  (set_tile "tit" tit)
  (ihs:fill "sis" (mapcar 'cadr *ihs-sis*))
  (set_tile "sis" (itoa (ihs:pos sis keys)))
  (ihs:fill "via" (mapcar 'cadr *ihs-via*))
  (set_tile "via" (itoa (cond ((ihs:pos via (mapcar 'car *ihs-via*))) (0))))
  (set_tile "pend" (ihs:pendstr (if pend pend 0.0)))
  (set_tile "etq" (if etq "1" "0"))
  (set_tile "flu" (if flu "1" "0"))
  (ihs:paso "cuadro: opciones nuevas")
  (set_tile "lon" (if (ihs:cfg "ETQLON" nil) "1" "0"))
  (setq giros '("C" "R" "P")
        giro (if (and (> (length d0) 8) (member (nth 8 d0) giros)) (nth 8 d0) "R")
        cal (if (> (length d0) 9) (nth 9 d0) nil))
  (ihs:fill "giro" '("Codo de 90° (esquina)" "Doblar con radio de ficha" "Preguntar en cada esquina"))
  (set_tile "giro" (itoa (cond ((ihs:pos giro giros)) (1))))
  (set_tile "cal" (if cal "1" "0"))
  (set_tile "fijo" (if *ihs-tub-fijo0* "1" "0"))
  (setq *ihs-tub-fijo0* nil *ihs-tub-fijo* nil)
  (action_tile "fijo" "(ihs:tub-marca \"c_dia\")")
  ;; clasificación: la de la tubería que se modifica, o la última usada
  (setq tkeys nil)
  (cond
    (*ihs-tub-tramo* (setq tp (car *ihs-tub-tramo*) cl (cadr *ihs-tub-tramo*)))
    ((> (length d0) 11) (setq tp (nth 10 d0) cl (nth 11 d0))))
  (setq *ihs-tub-tramo* nil)
  (if (not (assoc tp *ihs-tramos*)) (setq tp ""))
  (if (/= (type cl) 'STR) (setq cl ""))
  (set_tile "clave" cl)
  (ihs:paso "cuadro: actualizar")
  (ihs:tub-refresh)
  ;; casillas «cambiar»: solo al modificar tuberías que ya tienen datos. Se marcan solas al tocar un dato.
  (setq ck '("c_sis" "c_mat" "c_dia" "c_via" "c_pend" "c_tramo" "c_clave"))
  (foreach k ck (set_tile k "0") (mode_tile k (if *ihs-tub-modif* 0 1)))
  (mode_tile "cinfo" (if *ihs-tub-modif* 0 1))
  (if (not *ihs-tub-modif*) (set_tile "cinfo" ""))
  (action_tile "sis" (strcat "(setq sis (nth (atoi $value) keys) m0 mat d1 dia) (set_tile \"flu\" (if (ihs:grav-p sis) \"1\" \"0\")) (ihs:tub-refresh) "
                             "(ihs:tub-marca \"c_sis\") (if (/= m0 mat) (ihs:tub-marca \"c_mat\")) (if (/= d1 dia) (ihs:tub-marca \"c_dia\"))"))
  (action_tile "mat" "(setq mat (nth (atoi $value) (mapcar 'car (ihs:mats (ihs:sis-fam sis)))) d1 dia) (ihs:tub-refresh) (ihs:tub-marca \"c_mat\") (if (/= d1 dia) (ihs:tub-marca \"c_dia\"))")
  (action_tile "dia" "(setq dia (nth (atoi $value) (ihs:diams (ihs:sis-fam sis)))) (ihs:tub-marca \"c_dia\")")
  (action_tile "via" "(ihs:tub-marca \"c_via\")")
  (action_tile "pend" "(ihs:tub-marca \"c_pend\")")
  (action_tile "tramo" "(ihs:tub-marca \"c_tramo\")")
  (action_tile "clave" "(ihs:tub-marca \"c_clave\")")
  (action_tile "accept"
    (strcat "(setq res (list sis mat dia "
            "(if (ihs:grav-p sis) (atof (get_tile \"pend\")) 0.0) "
            "(if (ihs:grav-p sis) \"\" (car (nth (atoi (get_tile \"via\")) *ihs-via*))) "
            "(= (get_tile \"etq\") \"1\") (= (get_tile \"flu\") \"1\") "
            "(= (get_tile \"lon\") \"1\") (nth (atoi (get_tile \"giro\")) giros) (= (get_tile \"cal\") \"1\") "
            "(nth (atoi (get_tile \"tramo\")) tkeys) "
            "(if (member (nth (atoi (get_tile \"tramo\")) tkeys) '(\"DIS\" \"RAM\")) (strcase (get_tile \"clave\")) \"\"))) "
            "(setq cam (mapcar '(lambda (k) (= (get_tile k) \"1\")) ck) *ihs-tub-fijo* (= (get_tile \"fijo\") \"1\")) "
            "(done_dialog 1)"))
  (ihs:paso "cuadro: abierto")
  (start_dialog)
  (unload_dialog id)
  (ihs:paso "cuadro: guardar opciones")
  (if res (progn (ihs:setcfg "ULTTUB" res) (ihs:setcfg "ETQLON" (nth 7 res))))
  ;; al modificar, qué datos se cambian: (sis mat dia via pend tramo clave) como T/nil en el 13.º elemento
  (if (and res *ihs-tub-modif*) (setq res (append res (list cam))))
  (ihs:paso "pedir puntos")
  res)

;;; ---------------------------------------------------------------------------
;;;  Lista genérica -> índice elegido
;;; ---------------------------------------------------------------------------
(defun ihs:dlg-lista (tit items info / id r)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_lista" id)) (exit))
  (ihs:paso "cuadro: llenar")
  (set_tile "tit" tit)
  (set_tile "info" (if info info ""))
  (ihs:fill "lst" items)
  (set_tile "lst" "0")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (atoi $value)) (done_dialog 1)))")
  (action_tile "accept" "(setq r (atoi (get_tile \"lst\"))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  r)

(defun ihs:dlg-mueble (/ pub i)
  (setq pub (= (ihs:cfg "UMC" "PRIV") "PUB"))
  (if (setq i (ihs:dlg-lista "Seleccione el mueble   (UM = unidades mueble Hunter, UD = unidades de descarga)"
                             (mapcar '(lambda (m) (strcat (car m) "\tUM " (itoa (if pub (nth 3 m) (nth 2 m)))
                                                          "\t" (if (nth 4 m) "AF+AC" "AF") "\tUD " (itoa (nth 6 m))
                                                          "\tØ" (itoa (nth 7 m))))
                                     *ihs-muebles*)
                             (strcat "Criterio: Hunter uso " (if pub "público" "privado") " (cambiar en IHSCONFIG)")))
    (nth i *ihs-muebles*)))

(defun ihs:dlg-aparato (/ i)
  (if (setq i (ihs:dlg-lista "Aparato de consumo de Gas L.P. (consumo según Coflex PRO Gas)"
                             (mapcar '(lambda (a) (strcat (car a) "\t" (if (> (caddr a) 0) (strcat (rtos (caddr a) 2 4) " m3/h") ""))) *ihs-aparatos*)
                             nil))
    (nth i *ihs-aparatos*)))

;;; ---------------------------------------------------------------------------
;;;  Diálogo de símbolos -> nombre de bloque
;;; ---------------------------------------------------------------------------
(defun ihs:dlg-simb (/ id cat lst r ver)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_simb" id)) (exit))
  (setq cat (ihs:cfg "ULTCAT" "H"))
  (setq ver
    (lambda ()
      (setq lst (vl-remove-if-not '(lambda (s) (and (= (caddr s) cat)
                                                    (not (member (car s) '("IHS_SAM" "IHS_APGAS" "IHS_PUNTO" "IHS_FLECHA"
                                                                           "IHS_NIV" "IHS_NIVC")))))
                                  *ihs-simbolos*))
      (ihs:fill "lst" (mapcar '(lambda (s) (strcat (cadr s) (if (/= (cadddr s) "") (strcat "   (" (cadddr s) ")") ""))) lst))
      (set_tile "lst" "0")))
  (ihs:fill "cat" (mapcar 'cadr *ihs-cat*))
  (set_tile "cat" (itoa (ihs:pos cat (mapcar 'car *ihs-cat*))))
  (ver)
  (action_tile "cat" "(setq cat (car (nth (atoi $value) *ihs-cat*))) (ver)")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (car (nth (atoi $value) lst))) (done_dialog 1)))")
  (action_tile "accept" "(setq r (car (nth (atoi (get_tile \"lst\")) lst))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  (ihs:setcfg "ULTCAT" cat)
  r)

;;; ---------------------------------------------------------------------------
;;;  Diálogo de biblioteca
;;; ---------------------------------------------------------------------------
(defun ihs:dlg-biblio (f blks / id res simbs ver)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_bib" id)) (exit))
  (setq simbs (vl-remove-if '(lambda (s) (member (car s) '("IHS_SAM" "IHS_APGAS" "IHS_PUNTO" "IHS_FLECHA")))
                            *ihs-simbolos*))
  (set_tile "file" f)
  (ihs:fill "lst" blks)
  (ihs:fill "simb" (cons "(ninguno)" (mapcar 'cadr simbs)))
  (set_tile "lst" "0")
  (setq ver
    (lambda (/ b m)
      (setq b (nth (atoi (get_tile "lst")) blks))
      (setq m (vl-remove-if-not '(lambda (x) (= (cdr x) b)) (ihs:mapa)))
      (set_tile "info" (if m (strcat "Equivale a: " (ihs:desc-blk (caar m))) "Sin equivalencia"))))
  (ver)
  (action_tile "lst" "(ver) (if (= $reason 4) (progn (setq res (list \"INS\" (nth (atoi $value) blks))) (done_dialog 1)))")
  (action_tile "ins" "(setq res (list \"INS\" (nth (atoi (get_tile \"lst\")) blks))) (done_dialog 1)")
  (action_tile "cambiar" "(setq res (list \"CAMBIAR\")) (done_dialog 1)")
  (action_tile "asg"
    "(ihs:asignar-equiv (nth (atoi (get_tile \"lst\")) blks) (atoi (get_tile \"simb\")) simbs) (ver)")
  (start_dialog)
  (unload_dialog id)
  res)

(defun ihs:asignar-equiv (blk idx simbs / n)
  (ihs:mapa)
  (setq *ihs-mapa* (vl-remove-if '(lambda (x) (= (cdr x) blk)) *ihs-mapa*))
  (if (> idx 0)
    (progn
      (setq n (car (nth (1- idx) simbs)))
      (setq *ihs-mapa* (cons (cons n blk) (vl-remove-if '(lambda (x) (= (car x) n)) *ihs-mapa*)))))
  (ihs:mapa-guardar))

;;; ---------------------------------------------------------------------------
;;;  IHSCONFIG
;;; ---------------------------------------------------------------------------
(setq *ihs-escalas* '("20" "25" "50" "75" "100" "125" "150" "200" "250" "500" "1000"))
(setq *ihs-cfg-txt* '("PROY" "UBIC" "PROP" "EMPRESA" "PROYECTISTA" "CED" "DRO" "CONTACTO" "DIB" "REV" "APR" "FECHA" "FASE" "CLAVE"))

(defun ihs:dlg-cfg (/ id ok)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_cfg" id)) (exit))
  (ihs:fill "esc" *ihs-escalas*)
  (set_tile "esc" (itoa (cond ((ihs:pos (itoa (fix (ihs:esc))) *ihs-escalas*)) (3))))
  (ihs:fill "uni" '("Metros" "Milímetros"))
  (set_tile "uni" (if (= (ihs:cfg "UNI" "m") "mm") "1" "0"))
  (ihs:fill "dfmt" '("Pulgadas  (Ø 3/4\")" "Milímetros  (Ø 19 mm)" "mm y pulgadas"))
  (set_tile "dfmt" (itoa (cond ((ihs:pos (ihs:cfg "DFMT" "PULG") '("PULG" "MM" "AMBOS"))) (0))))
  (set_tile "txh" (rtos (ihs:cfg "TXH" 2.0) 2 2))
  (set_tile "napfx" (ihs:cfg "NAPFX" "NA"))
  (ihs:fill "umc" '("Hunter uso privado" "Hunter uso público"))
  (set_tile "umc" (if (= (ihs:cfg "UMC" "PRIV") "PUB") "1" "0"))
  (set_tile "lluvia" (rtos (ihs:cfg "LLUVIA" 100.0) 2 0))
  (set_tile "apb" (rtos (ihs:cfg "APB" 100.0) 2 0))
  (set_tile "gasconx" (rtos (ihs:cfg "GASCONX" 20.0) 2 0))
  (set_tile "gasmed" (if (ihs:cfg "GASMED" nil) "1" "0"))
  (set_tile "gasren" (if (ihs:cfg "GASREN" nil) "1" "0"))
  (set_tile "desp" (rtos (ihs:cfg "DESP" 0.0) 2 0))
  (set_tile "rgb" (if (ihs:cfg "RGB" T) "1" "0"))
  (set_tile "anot" (if (ihs:cfg "ANOT" nil) "1" "0"))
  (foreach k *ihs-cfg-txt* (set_tile k (ihs:cfg k "")))
  (set_tile "pminproy" (rtos (ihs:cfg "PMINPROY" 0.0) 2 1))
  (set_tile "habdep" (rtos (ihs:cfg "HABDEP" 0.0) 2 1))
  (set_tile "ndep" (itoa (ihs:cfg "NDEP" 0)))
  (set_tile "dotacion" (rtos (ihs:cfg "DOTACION" 150.0) 2 0))
  (set_tile "diasres" (rtos (ihs:cfg "DIASRES" 2.0) 2 1))
  (set_tile "ndepinfo" (strcat "Claves de departamento en los muebles: " (itoa (ihs:deptos-contar))))
  (action_tile "crit" "(ihs:dlg-criterios)")
  (action_tile "accept"
    (strcat "(progn"
            " (ihs:setcfg \"PMINPROY\" (max 0.0 (atof (get_tile \"pminproy\"))))"
            " (ihs:setcfg \"HABDEP\" (max 0.0 (atof (get_tile \"habdep\"))))"
            " (ihs:setcfg \"NDEP\" (max 0 (atoi (get_tile \"ndep\"))))"
            " (ihs:setcfg \"DOTACION\" (max 0.0 (atof (get_tile \"dotacion\"))))"
            " (ihs:setcfg \"DIASRES\" (max 0.0 (atof (get_tile \"diasres\"))))"
            " (ihs:setcfg \"ESC\" (atof (nth (atoi (get_tile \"esc\")) *ihs-escalas*)))"
            " (ihs:setcfg \"UNI\" (if (= (get_tile \"uni\") \"1\") \"mm\" \"m\"))"
            " (ihs:setcfg \"DFMT\" (nth (atoi (get_tile \"dfmt\")) '(\"PULG\" \"MM\" \"AMBOS\")))"
            " (ihs:setcfg \"TXH\" (max 1.0 (atof (get_tile \"txh\"))))"
            " (ihs:setcfg \"NAPFX\" (get_tile \"napfx\"))"
            " (ihs:setcfg \"UMC\" (if (= (get_tile \"umc\") \"1\") \"PUB\" \"PRIV\"))"
            " (ihs:setcfg \"LLUVIA\" (atof (get_tile \"lluvia\")))"
            " (ihs:setcfg \"APB\" (max 1.0 (atof (get_tile \"apb\"))))"
            " (ihs:setcfg \"GASCONX\" (atof (get_tile \"gasconx\")))"
            " (ihs:setcfg \"GASMED\" (= (get_tile \"gasmed\") \"1\"))"
            " (ihs:setcfg \"GASREN\" (= (get_tile \"gasren\") \"1\"))"
            " (ihs:setcfg \"DESP\" (atof (get_tile \"desp\")))"
            " (ihs:setcfg \"RGB\" (= (get_tile \"rgb\") \"1\"))"
            " (setq *ihs-cfg-anot* (= (get_tile \"anot\") \"1\"))"
            " (foreach k *ihs-cfg-txt* (ihs:setcfg k (get_tile k)))"
            " (setq ok T) (done_dialog 1))"))
  (start_dialog)
  (unload_dialog id)
  ok)

(defun c:IHSCONFIG (/ fe0 uni0 rgb0 an0 k)
  (ihs:start '())
  (setq fe0 (ihs:fe) uni0 (ihs:cfg "UNI" "m") rgb0 (ihs:cfg "RGB" T) an0 (ihs:anot-p) *ihs-cfg-anot* an0)
  (if (ihs:dlg-cfg)
    (progn
      (if (and (not (equal fe0 (ihs:fe) 1e-9)) (= uni0 (ihs:cfg "UNI" "m")))
        (ihs:cambio-escala fe0))
      (if (not (equal rgb0 (ihs:cfg "RGB" T)))
        (princ (strcat "\n" (itoa (ihs:colores-capas (ihs:cfg "RGB" T))) " capa(s) IHS cambiadas a "
                       (if (ihs:cfg "RGB" T) "True Color (RGB)." "color índice."))))
      (cond
        ((and *ihs-cfg-anot* (not an0))
         (ihs:setcfg "ANOT" T)
         (setq *ihs-anot-listo* nil)
         (initget "Si No")
         (if (/= "No" (getkword "\n¿Convertir a anotativos los textos y símbolos ya dibujados? [Si/No] <Si>: "))
           (progn (setq k (ihs:anot-convertir))
                  (princ (strcat "\n" (itoa (car k)) " texto(s) y " (itoa (cadr k)) " símbolo(s) anotativos.")))))
        ((and an0 (not *ihs-cfg-anot*)) (ihs:setcfg "ANOT" nil)))
      (ihs:escala-vars)
      (ihs:dimestilo)
      (ihs:actualizar-etq T)
      (princ (strcat "\nConfiguración guardada en el dibujo. Escala 1:" (itoa (fix (ihs:esc)))
                     ", LTSCALE=" (rtos (getvar "LTSCALE") 2 4)))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSCRITERIOS: criterios de cálculo del motor (velocidades, pérdidas, retorno, calentador, bombas,
;;;  cárcamo, gas, alturas, colores). Tabla en 46_criterios.lsp; cada cambio queda en el dibujo como «P:clave».
;;; ---------------------------------------------------------------------------
(defun ihs:crit-lista (/ r) (foreach g *ihs-criterios* (setq r (append r (cdr g)))) r)
(defun ihs:crit-def (k / r) (foreach c (ihs:crit-lista) (if (= (car c) k) (setq r (caddr c)))) r)
;; valor guardado en el dibujo o nil (= el del programa)
(defun ihs:crit-get (k / v) (setq v (ihs:cfg (strcat "P:" k) nil)) (if (numberp v) (float v)))
(defun ihs:crit-set (k v / d)
  (setq d (ihs:crit-def k))
  (ihs:setcfg (strcat "P:" k) (if (and (numberp v) d (not (equal (float v) d (* 1e-9 (max 1.0 (abs d)))))) (float v))))
;; número sin perder decimales (viscosidades 1e-6): texto para el cuadro y para el JSON
(defun ihs:crit-txt (x / s)
  (setq x (float x))
  (if (and (/= x 0.0) (< (abs x) 0.001))
    (setq s (rtos x 1 6))
    (progn
      (setq s (rtos x 2 6))
      (if (vl-string-search "." s) (setq s (vl-string-right-trim "." (vl-string-right-trim "0" s))))))
  (cond ((= (substr s 1 1) ".") (strcat "0" s))
        ((wcmatch s "-.*") (strcat "-0" (substr s 2)))
        (T s)))
;; pares para «parametros» del motor: criterios cambiados + lluvia y % de conexiones de gas de IHSCONFIG
(defun ihs:crit-pares (/ r v)
  (setq r (list (cons "lluvia_i" (strcat "@" (ihs:crit-txt (ihs:cfg "LLUVIA" 100.0))))
                (cons "gas_leq" (strcat "@" (ihs:crit-txt (ihs:cfg "GASCONX" 20.0))))))
  (foreach c (ihs:crit-lista)
    (if (setq v (ihs:crit-get (car c))) (setq r (cons (cons (car c) (strcat "@" (ihs:crit-txt v))) r))))
  (reverse r))

;; número escrito por el usuario: decimal o científico (1.01e-6); nil si no es número
(defun ihs:crit-num (s) (setq s (vl-string-trim " " s)) (cond ((distof s 2)) ((distof s 1))))
(defun ihs:dlg-criterios (/ id tmp g ver sel ok)
  ;; tmp: valores de trabajo (clave . valor o nil); se guardan al Aceptar
  (setq tmp (mapcar '(lambda (c) (cons (car c) (ihs:crit-get (car c)))) (ihs:crit-lista)) g 0 sel 0)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_crit" id)) (progn (unload_dialog id) (exit)))
  (ihs:fill "grp" (mapcar 'car *ihs-criterios*))
  (defun ver (/ cs)
    (setq cs (cdr (nth g *ihs-criterios*)))
    (ihs:fill "lst" (mapcar '(lambda (c / v)
                               (setq v (cdr (assoc (car c) tmp)))
                               (strcat (if v "* " "   ") (cadr c) "\t" (ihs:crit-txt (if v v (caddr c)))
                                       "\t(omisión " (ihs:crit-txt (caddr c)) ")"))
                            cs))
    (setq sel (min sel (1- (length cs))))
    (set_tile "lst" (itoa sel))
    (set_tile "val" (ihs:crit-txt (cond ((cdr (assoc (car (nth sel cs)) tmp))) ((caddr (nth sel cs))))))
    (set_tile "info" (cadr (nth sel cs))))
  (defun ihs:crit-actual () (nth sel (cdr (nth g *ihs-criterios*))))
  (set_tile "grp" "0")
  (ver)
  (action_tile "grp" "(setq g (atoi $value) sel 0) (ver)")
  (action_tile "lst" "(setq sel (atoi $value)) (ver)")
  (action_tile "cambiar"
    (strcat "(if (ihs:crit-num (get_tile \"val\"))"
            " (progn (setq tmp (subst (cons (car (ihs:crit-actual)) (ihs:crit-num (get_tile \"val\")))"
            "                         (assoc (car (ihs:crit-actual)) tmp) tmp))"
            "        (if (equal (cdr (assoc (car (ihs:crit-actual)) tmp)) (caddr (ihs:crit-actual)) 1e-12)"
            "          (setq tmp (subst (cons (car (ihs:crit-actual)) nil) (assoc (car (ihs:crit-actual)) tmp) tmp)))"
            "        (ver))"
            " (set_tile \"info\" \"Escriba un número (por ejemplo 2.5 o 1.01e-6).\"))"))
  (action_tile "omision"
    "(setq tmp (subst (cons (car (ihs:crit-actual)) nil) (assoc (car (ihs:crit-actual)) tmp) tmp)) (ver)")
  (action_tile "todos" "(setq tmp (mapcar '(lambda (x) (cons (car x) nil)) tmp)) (ver)")
  (action_tile "accept" "(setq ok T) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  (if ok
    (progn
      (foreach x tmp (ihs:crit-set (car x) (cdr x)))
      (princ (strcat "\nCriterios de cálculo guardados en el dibujo: "
                     (itoa (length (vl-remove-if-not 'cdr tmp))) " distinto(s) del valor del programa."))))
  ok)

(defun c:IHSCRITERIOS ()
  (ihs:start '())
  (ihs:dlg-criterios)
  (ihs:end))

;;; Estilo de acotación IHS
(defun ihs:dimestilo (/ fe)
  (setq fe (ihs:fe))
  (ihs:estilos)
  (foreach v (list (cons "DIMSCALE" fe) '("DIMTXT" . 2.0) '("DIMASZ" . 1.5) '("DIMTSZ" . 1.2)
                   '("DIMEXO" . 1.0) '("DIMEXE" . 1.5) '("DIMDLI" . 6.0) '("DIMGAP" . 0.8)
                   '("DIMTAD" . 1) '("DIMTIH" . 0) '("DIMTOH" . 0) '("DIMLUNIT" . 2)
                   (cons "DIMDEC" (if (= (ihs:cfg "UNI" "m") "mm") 0 2)) '("DIMZIN" . 0))
    (vl-catch-all-apply 'setvar (list (car v) (cdr v))))
  (vl-catch-all-apply 'setvar (list "DIMTXSTY" "IHS_TXT"))
  (if (tblsearch "DIMSTYLE" "IHS")
    (command "_.-DIMSTYLE" "_S" "IHS" "_Y")
    (command "_.-DIMSTYLE" "_S" "IHS"))
  (while (> (getvar "CMDACTIVE") 0) (command ""))
  T)

;;; IHSCAPAS - crea todas las capas, estilos y tipos de línea
(defun c:IHSCAPAS ()
  (ihs:start '())
  (foreach s *ihs-sis* (ihs:capa-sis (car s)) (ihs:capa-etq (car s)))
  (foreach c *ihs-capas-extra* (apply 'ihs:capa c))
  (ihs:escala-vars)
  (ihs:dimestilo)
  (princ (strcat "\nCapas, estilos de texto (IHS_TXT/IHS_TIT), tipos de línea y estilo de cota IHS listos. "
                 "LTSCALE=" (rtos (getvar "LTSCALE") 2 4)))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  Menú desplegable en la barra de menús
;;; ---------------------------------------------------------------------------
(setq *ihs-menu*
  '(("&Menú principal IHS..." "IHS") ("--")
    ("&Proyecto" (("&Configurar proyecto..." "IHSCONFIG") ("Crear &capas y estilos" "IHSCAPAS") ("Marco y ca&jetín" "IHSCAJETIN")
                  ("Mi &biblioteca de bloques..." "IHSBIBLIO") ("Marcos de &planta (niveles)..." "IHSNIVELES")))
    ("--")
    ("&Dibujar tubería..." "IHSTUB") ("Asignar / modificar datos..." "IHSASIGNAR") ("&Etiquetar tubería" "IHSETQ")
    ("Flecha de &flujo" "IHSFLUJO") ("Actualizar etiquetas" "IHSACTETQ") ("Doblar PEX / multicapa" "IHSCURVAR")
    ("Información de tubería" "IHSINFO") ("&Isométrico..." "IHSISO")
    ("&Quitar etiqueta, flecha o nicho" "IHSQUITAR") ("Acomodar textos encimados" "IHSACOMODAR") ("--")
    ("C&opiar instalación (departamentos)" "IHSCOPIAR") ("Reflejar instalación (espejo)" "IHSESPEJO")
    ("Clave de departamento en muebles" "IHSCLAVE") ("Clave de montantes (varios)" "IHSMONTANTE") ("--")
    ("Insertar &símbolo..." "IHSSIMB") ("Válvula en vertical (sí/no)" "IHSVERTICAL") ("Salida a &mueble..." "IHSMUEBLE") ("Aparato de &gas..." "IHSAPARATO")
    ("Datos de &bombeo" "IHSBOMBA") ("Datos de calentador o toma para equipo" "IHSEQUIPO") ("Cis&terna a contorno real" "IHSCISTERNA") ("Nicho de medi&dores" "IHSNICHO")
    ("&Registro sanitario" "IHSREG") ("&Nivel" "IHSNIV") ("Niveles de arrastre en drenaje" "IHSNIVTUB")
    ("Corte longitudinal sanitario" "IHSPERFIL") ("--")
    ("Rótulo con &elipse (Ø y gasto)" "IHSROTULO") ("Tubería a grosor &real (plano final)" "IHSREAL") ("De&talles tipo..." "IHSDETALLE") ("--")
    ("Cálculos por &sistema" (("Cálculo hidráulico (Hunter)" "IHSCALCAF") ("Cálculo sanitario (UD)" "IHSCALCSAN")
                              ("Cálculo pluvial" "IHSCALCPLU") ("Cálculo gas L.P. (Pole)" "IHSCALCGAS")))
    ("&Nudos (tees) y puntos de revisión" "IHSNUDOS") ("C&riterios de cálculo..." "IHSCRITERIOS") ("&CALCULAR TODO con Instalaciones NTC" "IHSCALCULAR")
    ("Ubicar motor de cálculo..." "IHSMOTOR") ("--")
    ("Doc&umentación" (("Cuadro de simbología" "IHSSIMBOLOGIA") ("Notas generales" "IHSNOTAS") ("Tablas de referencia" "IHSTABLAS")
                       ("Cédula de materiales" "IHSCEDULA") ("Recuadro de re&visión" "IHSREVISION")
                       ("&Llamada a detalle" "IHSLLAMADA")))
    ("--")
    ("Textos y símbolos anotativos" "IHSANOTATIVO") ("Colores RGB de capas" "IHSCOLORES") ("--") ("Ayuda" "IHSAYUDA")))

;; llena un menú; un renglón (etiqueta (renglones...)) es un submenú con flechita
(defun ihs:menu-llenar (pm l / r sm)
  (setq r 0)
  (foreach it l
    (cond
      ((= (car it) "--") (vla-addseparator pm r))
      ((listp (cadr it))
       (setq sm (vla-addsubmenu pm r (car it)))
       (ihs:menu-llenar sm (cadr it)))
      (T (vla-addmenuitem pm r (car it) (strcat "\003\003" (cadr it) " "))))
    (setq r (1+ r))))

;; crea el menú «IHS Instalaciones» o, si ya existe, lo vuelve a llenar en el orden de esta versión
(defun ihs:menu-construir (barra / mg menus pm r)
  (setq mg (vla-item (vla-get-menugroups *ihs-acad*) 0))
  (setq menus (vla-get-menus mg))
  (setq r (vl-catch-all-apply 'vla-item (list menus "IHS Instalaciones")))
  (if (vl-catch-all-error-p r)
    (setq pm (vla-add menus "IHS Instalaciones"))
    (progn
      (setq pm r)
      (while (and (> (vla-get-count pm) 0)
                  (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-delete (list (vla-item pm 0)))))))))
  (ihs:menu-llenar pm *ihs-menu*)
  (if (and barra (= (vla-get-onmenubar pm) :vlax-false))
    (vla-insertinmenubar pm (vla-get-count (vla-get-menubar *ihs-acad*))))
  (ihs:reg-put "MENUVER" *ihs-ver*)
  pm)

(defun c:IHSBARRA ()
  (ihs:menu-construir T)
  (setvar "MENUBAR" 1)
  (princ "\nMenú \"IHS Instalaciones\" en la barra de menús (con el orden de esta versión).")
  (princ))

;; al cargar: la primera vez (o con versión nueva) arma el menú solo
(defun ihs:menu-al-cargar ()
  (if (/= (ihs:reg-get "MENUVER" "") *ihs-ver*)
    (progn
      (ihs:menu-construir T)
      (if (= (getvar "MENUBAR") 0) (setvar "MENUBAR" 1))
      (princ "\nMenú «IHS Instalaciones» actualizado en la barra de menús."))))

;;; ---------------------------------------------------------------------------
;;;  Comando principal IHS y ayuda
;;; ---------------------------------------------------------------------------
(defun c:IHS (/ id cmd)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_main" id)) (exit))
  (foreach b '("IHSCONFIG" "IHSCAPAS" "IHSCAJETIN" "IHSBIBLIO" "IHSBARRA" "IHSTUB" "IHSASIGNAR" "IHSETQ"
               "IHSFLUJO" "IHSCALENTADOR" "IHSACTETQ" "IHSNUDOS" "IHSCURVAR" "IHSINFO" "IHSISO" "IHSSIMB" "IHSMUEBLE" "IHSAPARATO" "IHSREG" "IHSNIV"
               "IHSNIVTUB" "IHSPERFIL" "IHSCOPIAR" "IHSESPEJO" "IHSCLAVE" "IHSBOMBA" "IHSNICHO" "IHSANOTATIVO" "IHSCOLORES" "IHSCALCAF" "IHSCALCSAN" "IHSCALCPLU" "IHSCALCGAS" "IHSNIVELES" "IHSCALCULAR" "IHSMOTOR" "IHSSIMBOLOGIA"
               "IHSNOTAS" "IHSTABLAS" "IHSCEDULA" "IHSAYUDA" "IHSQUITAR" "IHSMONTANTE" "IHSCISTERNA" "IHSREVISION" "IHSEQUIPO" "IHSACOMODAR")
    (action_tile b (strcat "(setq cmd \"" b "\") (done_dialog 2)")))
  (set_tile "info1" (strcat "Escala 1:" (itoa (fix (ihs:esc))) "   Unidades: " (if (= (ihs:cfg "UNI" "m") "mm") "mm" "metros")))
  (set_tile "info2" (strcat "Proyecto: " (ihs:cfg "PROY" "(sin configurar)")))
  (set_tile "info3" (strcat "IHS v" *ihs-ver* "  -  AutoCAD " (substr (getvar "ACADVER") 1 4)))
  (start_dialog)
  (unload_dialog id)
  (if cmd (eval (list (read (strcat "C:" cmd)))))
  (princ))

(defun c:IHSAYUDA ()
  (textscr)
  (foreach l
    '("=================== IHS - Instalaciones Hidrosanitarias, Pluviales y Gas ==================="
      "IHS            Menú principal (cuadro con todos los botones)"
      "IHSCONFIG      Escala, unidades, formato de diámetros, criterios, datos del cajetín y del cálculo"
      "               (presión mínima de proyecto, habitantes por departamento, dotación, días de reserva)"
      "IHSCAPAS       Crea capas por sistema (colores NOM-026), textos, tipos de línea y cotas"
      "IHSCAJETIN     Marco y cajetín (clave = nombre del layout; Actualizar = datos generales en todos)"
      "IHSBIBLIO      Usa su biblioteca DWG de bloques y define equivalencias con IHS"
      "IHSBARRA       Agrega el menú 'IHS Instalaciones' a la barra de menús"
      "IHSTUB         Dibuja tubería con sistema, material, Ø, trayectoria y pendiente"
      "IHSASIGNAR     Convierte líneas existentes en tubería IHS o cambia sus datos"
      "IHSETQ         Etiqueta una tubería en el punto indicado (paralela al tramo)"
      "IHSFLUJO       Flecha de sentido de flujo"
      "IHSACTETQ      Actualiza todas las etiquetas si cambió diámetro/material/formato"
      "IHSROTULO      Rótulo con elipse sobre un grupo de tubos: TAF-Ø 3/4\" - 0.46 LPS (se actualiza al calcular)"
      "IHSDETALLE     Inserta un detalle tipo (coladera, registro, WC, lavabo...) de IHS-Detalles.dwg"
      "IHSREAL        Plano final: tubería a grosor real (capas *-REAL) con codos, tees, yees de 45° y reducciones"
      "IHSNUDOS       Crea las tees donde una tubería llega a otra del mismo sistema y pone puntos"
      "               de revisión en la capa IHS-NUDOS (no se imprime): punto = nudo, círculo gris = extremo"
      "               en mueble o símbolo, círculo naranja con cruz = extremo SUELTO (opción de recorrerlos)"
      "IHSQUITAR      Quita la etiqueta o las flechas de una tubería, o borra un nicho de medidores completo"
      "IHSCURVAR      Dobla con el radio de ficha las esquinas de tuberías PEX / multicapa ya dibujadas"
      "IHSINFO        Muestra datos y longitud de una tubería"
      "IHSISO         Isométrico: Automático desde la planta o Manual por direcciones"
      "IHSSIMB        Inserta válvulas, medidores, coladeras, bajadas, gas, contra incendio..."
      "IHSMUEBLE      Salida a mueble AF / AC / ambas / desagüe con ID (LAV-01); opción Igual para la"
      "               otra salida del mismo mueble. UM (Hunter), UD, Ø de desagüe y altura h"
      "               Calentador: tipo (paso / depósito) y capacidad. Toma para equipo (alberca, riego):"
      "               gasto en l/min, presión mínima y diámetro; su gasto se suma como gasto continuo"
      "IHSAPARATO     Aparato de gas con su consumo en m3/h"
      "IHSCISTERNA    Cisterna a contorno real: capacidad = área × tirante útil; equipo sumergible o aparte;"
      "               opción Modificar (medidas, tirante, equipo) y recalcula al estirar el contorno"
      "IHSBOMBA       Cambia potencia, número de bombas, arreglo y reserva de un equipo de bombeo; control"
      "               (hidroneumático, Easy o variador), superficie o sumergible, fases; en el cárcamo,"
      "               tipo de agua y estación prefabricada SAR 40/250/550"
      "IHSCALENTADOR  Olvida el calentador escogido para volver a escoger modelo al recalcular"
      "IHSNICHO       Nicho de medidores (agua o gas): cabezal, un medidor y clave por departamento"
      "IHSCOPIAR      Copia la instalación de un departamento: IDs nuevos, registros renumerados, tees"
      "IHSESPEJO      Igual que IHSCOPIAR pero reflejada (espejo); los textos quedan derechos"
      "IHSCLAVE       Pone la clave de departamento (D-101) en los IDs de los muebles seleccionados"
      "IHSMONTANTE    Cambia la clave (SAF-1, BAN-2...) de varios montantes a la vez"
      "IHSACOMODAR    Separa textos y rótulos IHS encimados; los que no caben quedan marcados en IHS-REVISAR"
      "IHSEQUIPO      Datos de calentador (paso L/min o depósito L) o de toma para equipo en salidas ya colocadas"
      "IHSREG         Registro sanitario con tamaño automático por profundidad y etiqueta N.T./N.A."
      "IHSNIV         Niveles N.P.T., N.A., N.T., etc."
      "IHSNIVTUB      Niveles de arrastre y longitudes en una red de drenaje (desde el inicio o la descarga)"
      "IHSPERFIL      Corte longitudinal de línea sanitaria con bandas de niveles"
      "IHSCALCAF      Cálculo hidráulico por Hunter (INIFED tablas 2.3/2.4) y asigna Ø"
      "IHSCALCSAN     Cálculo sanitario por unidades de descarga (INIFED tabla 3.3)"
      "IHSCALCPLU     Cálculo pluvial por área tributaria (INIFED tabla 3.2)"
      "IHSAREA        Área de azotea (m2) que capta cada coladera pluvial, para el cálculo con IHSCALCULAR"
      "IHSCALCGAS     Caída de presión gas L.P. por tramos, fórmula de Pole (NOM-004-SEDG)"
      "IHSNIVELES     Marcos de planta: nombre, N.P.T., entrepiso y punto base común por nivel"
      "IHSCRITERIOS   Criterios de cálculo (velocidades, pérdidas, retorno, calentador, bombas, gas...) guardados en el dibujo"
      "IHSCALCULAR    Calcula TODA la red con Instalaciones NTC y regresa Ø, registros, presiones,"
      "               marcas de revisión, memoria Word y proyecto .hidro"
      "IHSMOTOR       Ubica ihs_puente.exe (o ihs_puente.py y el comando de Python)"
      "IHSSIMBOLOGIA  Cuadro de simbología y nomenclatura con lo que hay en el dibujo"
      "IHSNOTAS       Notas generales por especialidad (personalizables con IHS_NOTAS_xxx.txt)"
      "IHSTABLAS      Tablas de equivalencias, UM/UD por mueble y factores de Pole"
      "IHSCEDULA      Cédula de materiales (metros de tubería por Ø y piezas) + CSV"
      "IHSREVISION    Recuadro (esquinas redondeadas), nube o polilínea de revisión en rojo con triángulo, nota"
      "               y renglón en la tabla REVISIONES del cajetín"
      "IHSLLAMADA     Llamada a detalle: recuadro, círculo o nube en negro (grueso en la polilínea) con burbuja, flecha o texto: DETALLE D-1, título, VER PLANO IH-05"
      "IHSVERTICAL    Marca válvulas ya puestas como verticales (en subida o bajada): IHSREAL las dibuja vistas desde arriba"
      "IHSANOTATIVO   Textos y símbolos anotativos (escalas IHS 1:xx por ventana) y convierte lo dibujado"
      "IHSCOLORES     Capas IHS en True Color (RGB, salen en color con monochrome.ctb) o color índice"
      "===========================================================================================")
    (princ (strcat "\n" l)))
  (princ))

;;; Inicialización al cargar
;; al recargar IHS se regenera el archivo de diálogos (por si cambió la versión)
(setq *ihs-dcl-file* nil)
(if (not (vl-catch-all-error-p (vl-catch-all-apply 'ihs:dcl-id '()))) nil)
(if (vl-catch-all-error-p (vl-catch-all-apply 'ihs:menu-al-cargar '())) (princ "\nNo se pudo crear el menú IHS: use IHSBARRA."))
(princ (strcat "\nIHS v" *ihs-ver* " cargado. Escriba IHS para el menú principal o IHSAYUDA para la lista de comandos."))
(princ)

;;; ---- 80_api.lsp ----
;;; ===========================================================================
;;;  API SIN DIÁLOGOS (para el MCP de AutoCAD y para scripts)
;;;
;;;  Todo lo que hacen IHSTUB, salidas a mueble, IHSSIMB, IHSREG e IHSCALCULAR, pero con los datos
;;;  como argumentos: no abre cuadros de diálogo ni pregunta nada en la línea de comandos.
;;;
;;;  Uso desde fuera (MCP):
;;;    1) escribir UNA forma LISP en  %TEMP%\ihs_api\entrada.lsp, por ejemplo
;;;         ("id-123" (ihs:api-tub "AF" "CPVC" "19" ((0 0) (5 0) (5 3)) (("tramo" . "RAM"))))
;;;       (el texto "id-123" es opcional y regresa en la respuesta)
;;;    2) mandar el comando IHSAPI a AutoCAD (SendCommand "IHSAPI\n")
;;;    3) leer %TEMP%\ihs_api\salida.json : {"id":..,"ok":true|false,"result":..,"error":..,"avisos":[..]}
;;;  Desde LISP: (ihs:api-ejecutar '(ihs:api-info nil))  -> cadena JSON
;;;
;;;  Seguridad: solo se ejecutan las funciones de *ihs-api-funcs*, con APPLY (los argumentos
;;;  son datos, nunca se evalúan).
;;;  Coordenadas: SIEMPRE en el SCU universal (WCS), en unidades de dibujo. Ángulos en GRADOS.
;;;  Nada de este archivo usa el modelador 3D (sin sólidos, regiones ni superficies).
;;; ===========================================================================

(setq *ihs-api-ver* "1.11")
(setq *ihs-api* nil)
(setq *ihs-api-opts* nil)
(setq *ihs-api-avisos* nil)
(setq *ihs-api-msg* nil)
(setq *ihs-api-calc* nil)
(setq *ihs-api-calc-res* nil)
(setq *ihs-api-export* nil)
(setq *ihs-api-informe* nil)
(setq *ihs-api-funcs*
  '(ihs:api-version ihs:api-catalogo ihs:api-info ihs:api-config ihs:api-tub ihs:api-mueble
    ihs:api-simb ihs:api-reg ihs:api-borrar ihs:api-mover-tub ihs:api-geom ihs:api-rotulo ihs:api-rotulos
    ihs:api-borrar-rotulo ihs:api-equipos ihs:api-equipo ihs:api-quitar ihs:api-calcular ihs:api-lote
    ihs:api-polis ihs:api-simb-mod ihs:api-areas-trib ihs:api-reg-mod ihs:api-tub-datos))

;;; ---------------------------------------------------------------------------
;;;  Utilerías
;;; ---------------------------------------------------------------------------
;; error controlado: el mensaje llega tal cual en "error"
(defun ihs:api-falla (msg)
  (setq *ihs-api-msg* msg)
  (exit))
(defun ihs:api-aviso (msg)
  (setq *ihs-api-avisos* (cons msg *ihs-api-avisos*))
  msg)
;; objeto JSON: (ihs:api-obj '(("k" . v) ...))
(defun ihs:api-obj (al) (cons 'OBJ al))
;; opción de una lista de asociación (("clave" . valor) ...), clave sin importar mayúsculas
(defun ihs:api-get (al k def / r)
  (foreach p (if (listp al) al nil)
    (if (and (not r) (listp p) (= (type (car p)) 'STR) (= (strcase (car p)) (strcase k)))
      (setq r p)))
  (if r (cdr r) def))
;; opción del cálculo en curso (la usan 45_puente.lsp en modo API)
(defun ihs:api-opc (k def) (ihs:api-get *ihs-api-calc* k def))
;; número o texto -> texto ("19", 19, 19.0 -> "19")
(defun ihs:api-txt (x)
  (cond ((= (type x) 'STR) (vl-string-trim " " x))
        ((= (type x) 'INT) (itoa x))
        ((= (type x) 'REAL) (if (equal x (fix x) 1e-9) (itoa (fix x)) (rtos x 2 2)))
        ((not x) "")
        (T (vl-princ-to-string x))))
(defun ihs:api-num (x def)
  (cond ((numberp x) (float x))
        ((and (= (type x) 'STR) (/= (vl-string-trim " " x) "")) (atof (vl-string-translate "," "." x)))
        (T def)))
;; punto (x y [z]) con números -> (x y z) reales
(defun ihs:api-pt (p)
  (if (and (listp p) (>= (length p) 2) (numberp (car p)) (numberp (cadr p)))
    (list (float (car p)) (float (cadr p)) (if (numberp (caddr p)) (float (caddr p)) 0.0))
    (ihs:api-falla (strcat "Punto no válido: " (vl-prin1-to-string p) ". Use (x y) o (x y z) en el SCU universal."))))
(defun ihs:api-ang (opts / a)
  (setq a (ihs:api-get opts "ang" nil))
  (if (numberp a)
    (* pi (/ (float a) 180.0))
    (angle '(0 0 0) (getvar "UCSXDIR"))))
(defun ihs:api-sino (x)
  (cond ((not x) nil)
        ((= x 'FALSE) nil)
        ((= (type x) 'STR) (not (member (strcase (vl-string-trim " " x)) '("" "NO" "0" "FALSE" "NIL"))))
        ((numberp x) (/= x 0))
        (T T)))
(defun ihs:api-ent (h / e)
  (if (and (= (type h) 'STR) (setq e (handent h)) (entget e)) e
    (ihs:api-falla (strcat "No existe la entidad con handle " (ihs:api-txt h) "."))))
;; dos decimales para que el JSON quede corto
(defun ihs:api-r (x) (/ (fix (+ (* x 1000.0) (if (< x 0) -0.5 0.5))) 1000.0))
(defun ihs:api-ptj (p) (list (ihs:api-r (car p)) (ihs:api-r (cadr p))))

;;; ---------------------------------------------------------------------------
;;;  JSON
;;;  (OBJ ("k" . v) ...) -> objeto ; lista -> arreglo ; cadena, entero, real ; T -> true ; nil -> null
;;;  el símbolo FALSE -> false ; el símbolo VACIO -> [] (lista vacía)
;;; ---------------------------------------------------------------------------
(defun ihs:api-json (x / l)
  (cond
    ((not x) "null")
    ((= x T) "true")
    ((= x 'FALSE) "false")
    ((= x 'VACIO) "[]")
    ((= (type x) 'STR) (ihs:jesc x))
    ((= (type x) 'INT) (itoa x))
    ((= (type x) 'REAL) (ihs:jnum x))
    ((= (type x) 'ENAME) (ihs:jesc (ihs:handle x)))
    ((and (listp x) (= (car x) 'OBJ))
     (foreach p (cdr x)
       (setq l (cons (strcat (ihs:jesc (ihs:api-txt (car p))) ":" (ihs:api-json (cdr p))) l)))
     (strcat "{" (ihs:join (reverse l) ",") "}"))
    ((and (listp x) (cdr x) (atom (cdr x)))          ; par punteado suelto -> [a,b]
     (strcat "[" (ihs:api-json (car x)) "," (ihs:api-json (cdr x)) "]"))
    ((listp x)
     (foreach v x (setq l (cons (ihs:api-json v) l)))
     (strcat "[" (ihs:join (reverse l) ",") "]"))
    (T (ihs:jesc (vl-princ-to-string x)))))

;;; ---------------------------------------------------------------------------
;;;  DESPACHADOR
;;; ---------------------------------------------------------------------------
;; valida y ejecuta una forma (funcion arg1 arg2 ...). Devuelve (ok resultado-o-error)
(defun ihs:api-aplicar (forma / r)
  (cond
    ((not (and (listp forma) forma (member (car forma) *ihs-api-funcs*)))
     (list nil (strcat "Función no permitida: " (vl-prin1-to-string (if (listp forma) (car forma) forma))
                       ". Use una de: " (ihs:join (mapcar 'vl-princ-to-string *ihs-api-funcs*) ", "))))
    (T
     (setq *ihs-api-msg* nil)
     (setq r (vl-catch-all-apply (car forma) (cdr forma)))
     (if (vl-catch-all-error-p r)
       (list nil (cond (*ihs-api-msg*) (T (vl-catch-all-error-message r))))
       (list T r)))))

;; ejecuta la forma dentro de un solo grupo de deshacer y devuelve el texto JSON
(defun ihs:api-ejecutar (forma / id r ok)
  (if (and (listp forma) (= (type (car forma)) 'STR))
    (setq id (car forma) forma (cadr forma)))
  (setq *ihs-api-avisos* nil)
  (ihs:start '("ATTREQ" "OSMODE"))
  (setvar "ATTREQ" 0)
  (setvar "OSMODE" 0)
  (setq *ihs-api* T)
  (setq r (vl-catch-all-apply 'ihs:api-aplicar (list forma)))
  (setq *ihs-api* nil *ihs-api-calc* nil)
  (if (vl-catch-all-error-p r) (setq r (list nil (vl-catch-all-error-message r))))
  (ihs:end)
  (ihs:api-json
    (ihs:api-obj
      (list (cons "id" id)
            (cons "ok" (if (car r) T 'FALSE))
            (cons "result" (if (car r) (cadr r)))
            (cons "error" (if (not (car r)) (cadr r)))
            (cons "avisos" (if *ihs-api-avisos* (reverse *ihs-api-avisos*) 'VACIO))))))

;; carpeta de intercambio %TEMP%\ihs_api\
(defun ihs:api-dir (/ d)
  (setq d (strcat (getenv "TEMP") "\\ihs_api"))
  (if (not (vl-file-directory-p d)) (vl-mkdir d))
  (strcat d "\\"))

;; lee el archivo completo como texto
(defun ihs:api-leer (f / fh l s)
  (setq s "")
  (if (setq fh (ihs:open f "r"))
    (progn
      (while (setq l (read-line fh)) (setq s (strcat s l " ")))
      (close fh)))
  s)

;; escribe el JSON en un temporal y lo renombra, para que quien lee nunca vea un archivo a medias
(defun ihs:api-escribir (f txt / tmp fh)
  (setq tmp (strcat f ".tmp"))
  (if (findfile tmp) (vl-file-delete tmp))
  (if (setq fh (ihs:open tmp "w"))
    (progn
      (write-line txt fh)
      (close fh)
      (if (findfile f) (vl-file-delete f))
      (vl-file-rename tmp f))))

;;; IHSAPI - ejecuta %TEMP%\ihs_api\entrada.lsp y deja la respuesta en salida.json
(defun c:IHSAPI (/ d fin fout s forma r)
  (setq d (ihs:api-dir) fin (strcat d "entrada.lsp") fout (strcat d "salida.json"))
  (setq s (if (findfile fin) (ihs:api-leer fin) ""))
  (setq forma (if (/= (vl-string-trim " " s) "") (vl-catch-all-apply 'read (list s))))
  (setq r
    (cond
      ((= (vl-string-trim " " s) "")
       (ihs:api-json (ihs:api-obj (list (cons "ok" 'FALSE) (cons "error" (strcat "No hay petición en " fin))))))
      ((vl-catch-all-error-p forma)
       (ihs:api-json (ihs:api-obj (list (cons "ok" 'FALSE)
                                        (cons "error" (strcat "La petición no se pudo leer: " (vl-catch-all-error-message forma)))))))
      (T (ihs:api-ejecutar forma))))
  (ihs:api-escribir fout r)
  (vl-file-delete fin)
  (princ (strcat "\nIHSAPI: respuesta en " fout))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  FUNCIONES DE LA API
;;; ---------------------------------------------------------------------------
;; varias formas en un solo grupo de deshacer: (ihs:api-lote ((ihs:api-tub ...) (ihs:api-mueble ...)))
;; cada una se valida contra *ihs-api-funcs*; si una falla, las demás siguen
(defun ihs:api-lote (formas / l)
  (foreach f formas
    (setq l (cons (ihs:api-obj (list (cons "ok" (if (car (setq f (ihs:api-aplicar f))) T 'FALSE))
                                     (cons "result" (if (car f) (cadr f)))
                                     (cons "error" (if (not (car f)) (cadr f)))))
                  l)))
  (reverse l))

(defun ihs:api-version ()
  (ihs:api-obj
    (list (cons "ihs" *ihs-ver*) (cons "api" *ihs-api-ver*)
          (cons "dibujo" (getvar "DWGNAME")) (cons "carpeta" (getvar "DWGPREFIX"))
          (cons "escala" (ihs:esc)) (cons "unidades" (ihs:cfg "UNI" "m"))
          (cons "u_por_metro" (ihs:u)) (cons "u_por_mm_papel" (ihs:fe))
          (cons "motor" (ihs:motor)) (cons "funciones" (mapcar 'vl-princ-to-string *ihs-api-funcs*)))))

;; sistemas, materiales, diámetros, tramos, trayectorias, muebles y símbolos que acepta la API
(defun ihs:api-catalogo ()
  (ihs:api-obj
    (list
      (cons "sistemas"
            (mapcar '(lambda (s)
                       (ihs:api-obj
                         (list (cons "clave" (nth 0 s)) (cons "nombre" (nth 1 s)) (cons "capa" (nth 2 s))
                               (cons "familia" (nth 7 s)) (cons "diametro_def" (nth 8 s))
                               (cons "gravedad" (if (ihs:grav-p (car s)) T 'FALSE))
                               (cons "materiales" (mapcar 'car (ihs:mats (nth 7 s))))
                               (cons "diametros" (ihs:diams (nth 7 s)))
                               (cons "tramos" (ihs:tramos-de (car s))))))
                    *ihs-sis*))
      (cons "trayectorias" (mapcar '(lambda (v) (ihs:api-obj (list (cons "clave" (car v)) (cons "nombre" (cadr v))))) *ihs-via*))
      (cons "muebles"
            (mapcar '(lambda (m)
                       (ihs:api-obj
                         (list (cons "abr" (nth 1 m)) (cons "nombre" (nth 0 m)) (cons "um_priv" (nth 2 m))
                               (cons "um_pub" (nth 3 m)) (cons "agua_caliente" (if (nth 4 m) T 'FALSE))
                               (cons "ud" (nth 6 m)) (cons "desague_mm" (nth 7 m))
                               (cons "altura_def" (cond ((cdr (assoc (nth 1 m) *ihs-mueble-h*))) ("0.60"))))))
                    *ihs-muebles*))
      (cons "simbolos"
            (mapcar '(lambda (s)
                       (ihs:api-obj
                         (list (cons "nombre" (nth 0 s)) (cons "desc" (nth 1 s)) (cons "cat" (nth 2 s))
                               (cons "atributos" (mapcar '(lambda (a) (ihs:api-obj (list (cons "tag" (car a)) (cons "def" (nth 2 a)))))
                                                         (vl-remove-if '(lambda (a) (nth 6 a)) (nth 5 s)))))))
                    *ihs-simbolos*)))))

;; cambia la configuración del dibujo: (("ESC" . 50) ("UNI" . "m") ("UMC" . "PUB") ...). Devuelve los valores anteriores.
(defun ihs:api-config (al / ant esc fe0 uni0 n)
  (setq fe0 (ihs:fe) uni0 (ihs:cfg "UNI" "m"))
  (foreach p al
    (if (and (listp p) (= (type (car p)) 'STR))
      (progn
        (setq ant (cons (cons (strcase (car p)) (ihs:cfg (strcase (car p)) nil)) ant))
        (if (member (strcase (car p)) '("ESC" "UNI")) (setq esc T))
        (ihs:setcfg (strcase (car p)) (cdr p)))))
  (if esc (ihs:escala-vars))
  ;; cambio de escala (mismas unidades): los textos y símbolos no anotativos se ajustan al nuevo tamaño
  (if (and esc (= uni0 (ihs:cfg "UNI" "m")) (not (equal fe0 (ihs:fe) 1e-9)))
    (progn
      (setq n (ihs:reescalar (/ (ihs:fe) fe0)))
      (if (> n 0) (ihs:api-aviso (strcat (itoa n) " texto(s) y símbolo(s) no anotativos ajustados a la escala nueva.")))))
  (ihs:api-obj (reverse ant)))

;;; ---------------------------------------------------------------------------
;;;  TUBERÍA (como IHSTUB)
;;;  (ihs:api-tub sis mat dia pts opts)
;;;   opts: pend (%), via (LO PS MR PL EN), tramo, clave, etq (T), flu (T en gravedad), giro ("C"|"R"),
;;;         cal (agua caliente para el radio de doblez), fijo (el cálculo no cambia el Ø)
;;; ---------------------------------------------------------------------------
(defun ihs:api-mat (fam mat / l r)
  (setq l (ihs:mats fam) mat (ihs:api-txt mat))
  (foreach m l (if (and (not r) (= (strcase (car m)) (strcase mat))) (setq r (car m))))
  (foreach m l (if (and (not r) (= (strcase (cadr m)) (strcase mat))) (setq r (car m))))
  (if r r
    (ihs:api-falla (strcat "Material «" mat "» no existe para la familia " fam ". Opciones: "
                           (ihs:join (mapcar 'car l) " | ")))))

(defun ihs:api-tub (sis mat dia pts opts / fam pend via tp cl etq flu giro cal dat e lay n)
  (setq sis (strcase (ihs:api-txt sis)))
  (if (not (ihs:sis sis))
    (ihs:api-falla (strcat "Sistema «" sis "» no existe. Opciones: " (ihs:join (mapcar 'car *ihs-sis*) " "))))
  (setq fam (ihs:sis-fam sis)
        mat (ihs:api-mat fam mat)
        dia (ihs:api-txt dia))
  (if (not (member dia (ihs:diams fam)))
    (ihs:api-falla (strcat "Ø " dia " mm no es comercial para " fam ". Opciones: " (ihs:join (ihs:diams fam) " "))))
  (if (not (and (listp pts) (> (length pts) 1)))
    (ihs:api-falla "La tubería necesita al menos 2 puntos."))
  (setq pts (mapcar 'ihs:api-pt pts))
  (setq pend (if (ihs:grav-p sis) (ihs:api-num (ihs:api-get opts "pend" nil) (if (= sis "VEN") 0.0 2.0)) 0.0)
        via (if (ihs:grav-p sis) "" (strcase (ihs:api-txt (ihs:api-get opts "via" ""))))
        tp (strcase (ihs:api-txt (ihs:api-get opts "tramo" "")))
        cl (strcase (ihs:api-txt (ihs:api-get opts "clave" "")))
        etq (ihs:api-sino (ihs:api-get opts "etq" T))
        flu (ihs:api-sino (ihs:api-get opts "flu" (ihs:grav-p sis)))
        giro (strcase (ihs:api-txt (ihs:api-get opts "giro" "C")))
        cal (ihs:api-sino (ihs:api-get opts "cal" (member sis '("AC" "RAC")))))
  (if (not (assoc via *ihs-via*))
    (ihs:api-falla (strcat "Trayectoria «" via "» no existe. Opciones: " (ihs:join (mapcar 'car *ihs-via*) " "))))
  (if (not (member tp (ihs:tramos-de sis)))
    (ihs:api-falla (strcat "Tipo de tramo «" tp "» no va en " sis ". Opciones: " (ihs:join (ihs:tramos-de sis) " "))))
  (if (not (member tp '("DIS" "RAM"))) (setq cl ""))
  (if (not (member giro '("C" "R"))) (setq giro "C"))      ; "P" preguntaría en cada esquina
  ;; misma lista que devuelve el cuadro de IHSTUB
  (setq dat (list sis mat dia pend via etq flu (ihs:cfg "ETQLON" nil) giro cal tp cl))
  (setq lay (ihs:capa-sis sis))
  (ihs:paso "API: crear tubería")
  (setq e (ihs:pl pts nil lay))
  (ihs:setdata7 e sis mat dia pend via tp cl)
  (if (ihs:api-sino (ihs:api-get opts "fijo" nil)) (ihs:fijo-put e T))
  (ihs:paso "API: dobleces")
  (ihs:giros e dat)
  (if (not (entget e)) (setq e (entlast)))
  (ihs:paso "API: nudos")
  (setq n (ihs:nudos e))
  (if (> n 0) (ihs:api-aviso "Se creó una tee sobre una tubería existente."))
  (ihs:paso "API: etiquetas")
  (ihs:auto-etq e etq flu)
  (ihs:paso "API: puntos de revisión")
  (ihs:marcar-nudos)
  (ihs:api-obj
    (list (cons "handle" (ihs:handle e)) (cons "capa" lay) (cons "sistema" sis) (cons "material" mat)
          (cons "diametro" dia) (cons "pendiente" pend) (cons "tramo" tp) (cons "clave" cl)
          (cons "largo_m" (ihs:api-r (/ (ihs:largo e) (ihs:u)))) (cons "tees" n))))

;;; ---------------------------------------------------------------------------
;;;  SALIDA A MUEBLE (como el cuadro de muebles)
;;;  (ihs:api-mueble abr punto opts)
;;;   opts: tipo (AF AC AFAC DES), h (m sobre N.P.T.), id (para la 2.ª salida del mismo mueble), ang,
;;;         calentador: cal_tipo (DEP|PASO), cal_cap (litros o l/min)
;;;         toma para equipo: teq_desc, teq_q (l/min), teq_pmin (m.c.a.), teq_d (texto, 1")
;;; ---------------------------------------------------------------------------
(defun ihs:api-mueble (abr p opts / m tipo sinac h id eq ang a e k v ds q pm dd)
  (setq abr (strcase (ihs:api-txt abr)) m (ihs:mueble-abr abr))
  (if (not m)
    (ihs:api-falla (strcat "Mueble «" abr "» no existe. Opciones: " (ihs:join (mapcar 'cadr *ihs-muebles*) " "))))
  (setq p (ihs:api-pt p) sinac (not (nth 4 m))
        tipo (strcase (ihs:api-txt (ihs:api-get opts "tipo" ""))))
  (cond
    ((= abr "COL") (setq tipo "DES"))
    ((= abr "CAL")
     (setq tipo "AF"
           k (strcase (ihs:api-txt (ihs:api-get opts "cal_tipo" "DEP"))))
     (if (wcmatch k "PASO*")
       (setq v (ihs:api-num (ihs:api-get opts "cal_cap" nil) 16.0)
             eq (list (strcat "PASO " (ihs:num-txt v)) (strcat "PASO " (ihs:num-txt v) " L/MIN")))
       (setq v (ihs:api-num (ihs:api-get opts "cal_cap" nil) 114.0)
             eq (list (strcat "DEP " (ihs:num-txt v)) (strcat "DEP. " (ihs:num-txt v) " L")))))
    ((= abr "TEQ")
     (setq ds (vl-string-translate ";=" ",-" (strcase (ihs:api-txt (ihs:api-get opts "teq_desc" "ALBERCA"))))
           q (ihs:api-num (ihs:api-get opts "teq_q" nil) 60.0)
           pm (ihs:api-num (ihs:api-get opts "teq_pmin" nil) 10.0)
           dd (vl-string-translate ";=" ",-" (ihs:api-txt (ihs:api-get opts "teq_d" "1\""))))
     (setq eq (list (strcat "Q=" (rtos q 2 2) ";PMIN=" (rtos pm 2 2) ";D=" dd ";DESC=" ds)
                    (strcat "TOMA P/EQUIPO " ds " %%C" dd " " (ihs:num-txt q) " l/min")))
     (if (not (member tipo '("AF" "AC" "AFAC"))) (setq tipo "AF")))
    ((and sinac (= (nth 6 m) 0)) (setq tipo "AF"))
    (sinac
     (if (not (member tipo '("AF" "DES")))
       (progn (if (/= tipo "") (ihs:api-aviso (strcat (nth 0 m) " no lleva agua caliente: salida de agua fría.")))
              (setq tipo "AF"))))
    ((not (member tipo '("AF" "AC" "AFAC" "DES"))) (setq tipo "AF")))
  (setq h (if (= tipo "DES") "0"
            (ihs:api-txt (ihs:api-get opts "h" (cond ((cdr (assoc abr *ihs-mueble-h*))) ("0.60"))))))
  (setq id (strcase (ihs:api-txt (ihs:api-get opts "id" ""))))
  (if (= id "") (setq id (ihs:id-siguiente abr)))
  (setq ang (ihs:api-ang opts))
  (setq a (ihs:mueble-atts m h tipo id))
  (if (and eq (/= tipo "DES"))
    (setq a (subst (cons "SAL" (if (= abr "CAL")
                                 (strcat (cadr eq) " - " (cdr (assoc "SAL" a)))
                                 (strcat (cadr eq) " h=" h "m")))
                   (assoc "SAL" a) a)))
  (setq e (ihs:insertar "IHS_SAM" p ang (ihs:fe) (ihs:capa-salida tipo) a))
  (if eq (ihs:eq-put e (car eq)))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "id" id) (cons "tipo" tipo) (cons "h" h)
                     (cons "capa" (cdr (assoc 8 (entget e)))))))

;;; ---------------------------------------------------------------------------
;;;  SÍMBOLO (como IHSSIMB)
;;;  (ihs:api-simb nombre punto opts)
;;;   opts: ang, atts (("TAG" . "valor") ...)
;;;         bombas: hp, nbombas, arreglo (1 paralelo, 2 serie), reserva, hsucc, bom (texto IHS_BOM)
;;;         montantes: num (SAF-1, BAN-1...)   coladera pluvial: area (m2)   válvulas: vertical (T)
;;; ---------------------------------------------------------------------------
(defun ihs:api-simb (n p opts / s ang atts v hp nb arr res hs bom e ua)
  (setq n (strcase (ihs:api-txt n)))
  (if (not (wcmatch n "IHS_*")) (setq n (strcat "IHS_" n)))
  (if (not (setq s (ihs:simb n)))
    (ihs:api-falla (strcat "Símbolo «" n "» no existe. Vea ihs:api-catalogo.")))
  (setq p (ihs:api-pt p) ang (ihs:api-ang opts) ua (ihs:api-get opts "atts" nil))
  (if (= n "IHS_CALENT")
    (ihs:api-aviso "IHS_CALENT es solo dibujo: para el cálculo use ihs:api-mueble con CAL."))
  (if (member n *ihs-bloques-bomba*)
    (progn
      (setq hp (ihs:hp-txt (ihs:api-txt (ihs:api-get opts "hp" (ihs:bdef n nil "HP" (if (= n "IHS_BOMBACI") "10 HP" "1/2 HP")))))
            nb (max 1 (fix (ihs:api-num (ihs:api-get opts "nbombas" nil) (atof (ihs:bdef n nil "NBOMBAS" "1")))))
            arr (if (> nb 1) (if (= 2 (fix (ihs:api-num (ihs:api-get opts "arreglo" nil) 1.0))) 2 1) 0)
            res (max 0 (fix (ihs:api-num (ihs:api-get opts "reserva" nil) (atof (ihs:bdef n nil "RESERVA" "0")))))
            hs (ihs:api-num (ihs:api-get opts "hsucc" nil) (atof (ihs:bdef n nil "HSUCC" "2.0")))
            bom (ihs:api-txt (ihs:api-get opts "bom" "")))
      (setq atts (append (list (cons "EQUIPO" (ihs:equipo-txt hp nb arr res)) (cons "HP" hp)
                               (cons "NBOMBAS" (itoa nb)) (cons "ARREGLO" (itoa arr))
                               (cons "RESERVA" (itoa res)) (cons "HSUCC" (rtos hs 2 2)))
                         (if (/= bom "") (list (cons "_BOM" bom)))))))
  (if (member n *ihs-bloques-col*)
    (setq atts (list (cons "NUM" (strcase (ihs:api-txt (ihs:api-get opts "num"
                                   (cond ((ihs:cfg (strcat "MONT_" n) nil))
                                         ((cdr (assoc n '(("IHS_BAN" . "BAN-1") ("IHS_BAJ" . "BAJ-1") ("IHS_BAP" . "BAP-1")))))
                                         ("SAF-1")))))))))
  (foreach a (nth 5 s)
    (if (and (not (nth 6 a)) (not (member (car a) *ihs-tags-bomba*)) (/= (car a) "NUM"))
      (progn
        (setq v (ihs:api-txt (ihs:api-get ua (car a) (ihs:cfg (strcat "ATT_" n "_" (car a)) (nth 2 a)))))
        (if (and (= (car a) "PRES") (/= v "") (not (wcmatch (strcase v) "*[A-Z]*")))
          (setq v (strcat v " m.c.a.")))
        (setq atts (cons (cons (car a) v) atts)))))
  (setq e (ihs:insertar n p ang (ihs:fe) (ihs:simb-capa n) atts))
  (ihs:attr-legible e)
  (if (member n *ihs-captan*)
    (ihs:area-put e (ihs:api-num (ihs:api-get opts "area" nil) (ihs:cfg "AREACP" 50.0))))
  (if (member n *ihs-real-valv*)
    (ihs:vvert-put e (ihs:api-sino (ihs:api-get opts "vertical" nil))))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "nombre" n) (cons "capa" (cdr (assoc 8 (entget e))))
                     (cons "atributos" (ihs:api-obj (ihs:getatts e))))))

;;; ---------------------------------------------------------------------------
;;;  REGISTRO SANITARIO (como IHSREG)
;;;  (ihs:api-reg punto opts)
;;;   opts: tipo (C ciego | K coladera), nt, na (m), med ("60x80"), ang, etq (punto de la etiqueta)
;;; ---------------------------------------------------------------------------
(defun ihs:api-reg (p opts / tp nt na prof med x num nm e lay lbl q ang)
  (setq p (ihs:api-pt p) ang (ihs:api-ang opts)
        lay (ihs:capa-extra "IS-REG")
        tp (strcase (ihs:api-txt (ihs:api-get opts "tipo" "C"))))
  (setq tp (if (wcmatch tp "K*,COL*") "K" "C"))
  (setq nt (ihs:api-num (ihs:api-get opts "nt" nil) (ihs:cfg "REGNT" 0.0)))
  (ihs:setcfg "REGNT" nt)
  (setq na (ihs:api-num (ihs:api-get opts "na" nil) (- nt 0.45))
        prof (- nt na))
  (if (<= prof 0) (ihs:api-falla "El nivel de arrastre N.A. debe quedar abajo del nivel de tapa N.T."))
  (setq med (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80")))
  (if (> prof 1.8)
    (ihs:api-aviso (strcat "Profundidad " (rtos prof 2 2) " m > 1.80 m: se recomienda POZO DE VISITA.")))
  (if (setq x (ihs:api-get opts "med" nil))
    (if (setq x (ihs:reg-medtxt (ihs:api-txt x)))
      (setq med x)
      (ihs:api-aviso (strcat "Medida no entendida; se usa " med "."))))
  (setq num (1+ (ihs:cfg "REGNUM" 0)))
  (ihs:setcfg "REGNUM" num)
  (setq nm (strcat "IHS_REG" med "_" tp))
  (setq e (ihs:insertar nm p ang (ihs:u) lay nil))
  (entmod (append (entget e) (list (list -3 (list "IHS_REG" (cons 1000 (strcat "R-" (itoa num)))
                                                  (cons 1040 nt) (cons 1040 na) (cons 1000 med))))))
  (setq lbl (strcat "R-" (itoa num) "\\P" (ihs:reg-medm med) " (interior)" (if (= tp "K") " c/coladera" "")
                    "\\PN.T. " (ihs:nivstr nt) "\\PN.A. " (ihs:nivstr na)))
  (if (setq q (ihs:api-get opts "etq" nil))
    (progn (setq q (ihs:api-pt q))
           (ihs:ln p q lay)
           (ihs:mtxt q (* 0.9 (ihs:txh)) 0.0 lbl lay))
    (ihs:mtxt (polar p 0.0 (* 0.6 (ihs:u))) (* 0.9 (ihs:txh)) 0.0 lbl lay))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "num" (strcat "R-" (itoa num))) (cons "medida" med)
                     (cons "nt" nt) (cons "na" na) (cons "prof" (ihs:api-r prof)))))

;;; ---------------------------------------------------------------------------
;;;  BORRAR objetos IHS por handle (solo tuberías, salidas, símbolos y registros de IHS)
;;; ---------------------------------------------------------------------------
(defun ihs:api-ihs-p (e)
  (or (ihs:getdata e)
      (and (= (cdr (assoc 0 (entget e))) "INSERT") (wcmatch (strcase (cond ((ihs:blk-ihs e)) (""))) "IHS_*"))))
(defun ihs:api-borrar (handles / e n no)
  (setq n 0)
  (foreach h (if (listp handles) handles (list handles))
    (setq e (if (= (type h) 'STR) (handent h)))
    (cond
      ((not (and e (entget e))) (setq no (cons h no)))
      ((not (ihs:api-ihs-p e)) (setq no (cons h no)) (ihs:api-aviso (strcat h " no es un objeto IHS: no se borró.")))
      (T (entdel e) (setq n (1+ n)))))
  (if (> n 0) (ihs:marcar-nudos))
  (ihs:api-obj (list (cons "borrados" n) (cons "no_borrados" (reverse no)))))

;;; ---------------------------------------------------------------------------
;;;  MODIFICAR EL TRAZO de una tubería existente, conservando todo: handle, datos IHS, fijo, gasto
;;;  (ihs:api-mover-tub handle opts)
;;;   opts (una de las tres formas de cambiar el trazo):
;;;     puntos    : ((x y) ...) trazo completo nuevo (2 o más puntos)
;;;     vertices  : ((i (x y)) ...) mueve solo esos vértices (0 = inicio, -1 = final)
;;;     dx dy     : desplaza toda la tubería
;;;   y además:
;;;     conectadas (T)  : arrastra los extremos de otras tuberías IHS que llegaban a los puntos movidos
;;;     etq, flu        : rehacer etiqueta / flechas (por omisión: las que ya tenía)
;;;     giro ("C"|"R")  : "R" vuelve a hacer los dobleces con radio (tubería flexible)
;;;  Las etiquetas y flechas se rehacen en el trazo nuevo. La tubería a grosor real (IHSREAL) de esa
;;;  tubería se borra: hay que volver a generarla.
;;; ---------------------------------------------------------------------------
;; (etiquetas flechas tenia-etq tenia-flechas) de la tubería e
(defun ihs:api-anot (e / etqs fl)
  (setq etqs (ihs:pz-etqs e) fl (ihs:flechas-de e))
  (list etqs fl
        (vl-some '(lambda (t1) (not (ihs:etq-lon-p (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ"))))))))) etqs)
        (if fl T)))
(defun ihs:api-anot-borrar (an)
  (foreach x (append (car an) (cadr an)) (if (entget x) (entdel x))))

;; lista l con el elemento k cambiado por x
(defun ihs:api-nth-put (l k x / i r)
  (setq i 0)
  (foreach y l (setq r (cons (if (= i k) x y) r) i (1+ i)))
  (reverse r))

;; cambia los vértices de la LWPOLYLINE (o LINE de 2 puntos) e por pts, sin dobleces; conserva capa y XDATA
(defun ihs:api-set-vertices (e pts / ed typ cab nrm)
  (setq ed (entget e) typ (cdr (assoc 0 ed)))
  (cond
    ((= typ "LINE")
     (if (/= (length pts) 2)
       (ihs:api-falla "Esta tubería es una LINE: solo acepta 2 puntos (dibújela de nuevo con ihs_tuberia)."))
     (setq ed (subst (cons 10 (ihs:3d (car pts))) (assoc 10 ed) ed))
     (setq ed (subst (cons 11 (ihs:3d (cadr pts))) (assoc 11 ed) ed))
     (entmod ed))
    ((= typ "LWPOLYLINE")
     (setq nrm (assoc 210 ed))
     (foreach g ed
       (if (not (member (car g) '(10 40 41 42 91 210 -1 330 5)))
         (setq cab (cons (if (= (car g) 90) (cons 90 (length pts)) g) cab))))
     (entmod (append (list (assoc -1 ed)) (reverse cab)
                     (mapcar '(lambda (p) (cons 10 (ihs:2d p))) pts)
                     (if nrm (list nrm)))))
    (T (ihs:api-falla (strcat "La tubería es " typ ": solo se modifican LWPOLYLINE y LINE."))))
  (entupd e))

(defun ihs:api-mover-tub (h opts / e d typ old new vs dx dy cnx tol movs an etq flu giro bul
                                 otras ss i o od oan arr n dat nr)
  (setq e (ihs:api-ent h) d (ihs:getdata e) typ (cdr (assoc 0 (entget e))))
  (if (not (and d (member typ '("LWPOLYLINE" "LINE"))))
    (ihs:api-falla (strcat h " no es una tubería IHS.")))
  (setq old (if (= typ "LINE")
              (list (cdr (assoc 10 (entget e))) (cdr (assoc 11 (entget e))))
              (ihs:vertices e))
        bul (vl-some '(lambda (g) (and (= (car g) 42) (> (abs (cdr g)) 1e-9))) (entget e))
        tol (ihs:tol-nudo)
        cnx (ihs:api-sino (ihs:api-get opts "conectadas" T)))
  ;; trazo nuevo
  (cond
    ((setq new (ihs:api-get opts "puntos" nil))
     (if (not (and (listp new) (> (length new) 1))) (ihs:api-falla "«puntos» necesita al menos 2 puntos."))
     (setq new (mapcar 'ihs:api-pt new))
     ;; puntos que se movieron: los extremos siempre; los intermedios si el número de vértices es igual
     (setq movs (if (= (length new) (length old))
                  (mapcar 'list old new)
                  (list (list (car old) (car new)) (list (last old) (last new))))))
    ((setq vs (ihs:api-get opts "vertices" nil))
     (setq new (mapcar 'ihs:3d old))
     (foreach v (if (listp vs) vs nil)
       (if (not (and (listp v) (numberp (car v)) (cadr v)))
         (ihs:api-falla "«vertices» va como ((i (x y)) ...)."))
       (setq i (fix (car v)))
       (if (< i 0) (setq i (+ (length old) i)))
       (if (not (<= 0 i (1- (length old))))
         (ihs:api-falla (strcat "La tubería tiene " (itoa (length old)) " vértices (0 a " (itoa (1- (length old)))
                                "); no existe el vértice " (itoa (fix (car v))) ".")))
       (setq new (ihs:api-nth-put new i (ihs:api-pt (cadr v)))))
     (setq movs (mapcar 'list old new)))
    ((or (ihs:api-get opts "dx" nil) (ihs:api-get opts "dy" nil))
     (setq dx (ihs:api-num (ihs:api-get opts "dx" nil) 0.0) dy (ihs:api-num (ihs:api-get opts "dy" nil) 0.0))
     (setq new (mapcar '(lambda (p) (list (+ (car p) dx) (+ (cadr p) dy) 0.0)) old)
           movs (mapcar 'list old new)))
    (T (ihs:api-falla "Indique el trazo nuevo: «puntos», «vertices» o «dx»/«dy».")))
  (setq movs (vl-remove-if '(lambda (m) (< (distance (ihs:2d (car m)) (ihs:2d (cadr m))) 1e-8)) movs))
  ;; otras tuberías IHS con un extremo en un punto que se mueve: ((o ini punto-nuevo) ...)
  (if (and cnx movs (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE") (410 . "Model") (-3 ("IHS"))))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq o (ssname ss i) i (1+ i))
        (if (and (not (eq o e)) (setq od (ihs:getdata o))
                 (or (= (car od) (car d)) (and (member (car od) '("AC" "RAC")) (member (car d) '("AC" "RAC")))))
          (foreach ini '(T nil)
            (foreach m movs
              (if (< (distance (ihs:2d (car m))
                               (ihs:2d (if ini (vlax-curve-getstartpoint o) (vlax-curve-getendpoint o))))
                     tol)
                (setq otras (cons (list o ini (cadr m)) otras)))))))))
  ;; anotaciones de todas las tuberías que cambian (antes de moverlas: las flechas se buscan sobre el trazo)
  (setq an (ihs:api-anot e))
  (foreach x otras (if (not (assoc (car x) oan)) (setq oan (cons (cons (car x) (ihs:api-anot (car x))) oan))))
  (setq etq (ihs:api-sino (ihs:api-get opts "etq" (if (caddr an) T 'FALSE)))
        flu (ihs:api-sino (ihs:api-get opts "flu" (if (cadddr an) T 'FALSE)))
        giro (strcase (ihs:api-txt (ihs:api-get opts "giro" "C"))))
  (ihs:paso "API: mover tubería")
  (ihs:api-anot-borrar an)
  (foreach x oan (ihs:api-anot-borrar (cdr x)))
  (if (> (setq nr (ihs:real-borrar (cons h (mapcar '(lambda (x) (ihs:handle (car x))) oan)))) 0)
    (ihs:api-aviso "Se borró la tubería a grosor real de lo que se movió: vuelva a correr IHSREAL."))
  (if bul (ihs:api-aviso "La tubería tenía dobleces con radio: quedó con esquinas (use giro \"R\" para rehacerlos)."))
  (ihs:api-set-vertices e new)
  (foreach x otras (ihs:mover-extremo (car x) (cadr x) (caddr x)))
  (if (= giro "R")
    (progn
      (setq dat (list (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) etq flu (ihs:cfg "ETQLON" nil) "R"
                      (member (nth 0 d) '("AC" "RAC")) (nth 5 d) (nth 6 d)))
      (ihs:giros e dat)
      (if (not (entget e))
        (progn (setq e (entlast)) (ihs:api-aviso (strcat "Con los dobleces la tubería quedó con handle " (ihs:handle e) "."))))))
  (ihs:paso "API: nudos")
  (setq n (ihs:nudos e))
  (if (> n 0) (ihs:api-aviso "Se creó una tee sobre una tubería existente."))
  (ihs:paso "API: etiquetas")
  (ihs:auto-etq e etq flu)
  (foreach x oan
    (if (entget (car x)) (ihs:auto-etq (car x) (caddr (cdr x)) (cadddr (cdr x))))
    (setq arr (cons (ihs:handle (car x)) arr)))
  (ihs:paso "API: puntos de revisión")
  (ihs:marcar-nudos)
  (ihs:api-obj
    (list (cons "handle" (ihs:handle e)) (cons "sistema" (nth 0 d)) (cons "diametro" (nth 2 d))
          (cons "largo_m" (ihs:api-r (/ (ihs:largo e) (ihs:u))))
          (cons "puntos" (mapcar 'ihs:api-ptj (if (= (cdr (assoc 0 (entget e))) "LINE")
                                               (list (cdr (assoc 10 (entget e))) (cdr (assoc 11 (entget e))))
                                               (ihs:vertices e))))
          (cons "arrastradas" (if arr (reverse arr) 'VACIO))
          (cons "tees" n))))

;;; ---------------------------------------------------------------------------
;;;  LEER LA ARQUITECTURA (solo lectura): líneas de muros, ejes, etc. en una ventana, para que el MCP
;;;  pueda acomodar las tuberías respecto a los paños. Lee también dentro de bloques y referencias
;;;  externas (capas "XREF|CAPA"), con su inserción, escala y giro.
;;;  (ihs:api-geom opts)
;;;   opts: p1 p2 (esquinas de la ventana, obligatorias), capas (comodín, "*MURO*,*WALL*"; por omisión
;;;         todas menos las de IHS), solo_capas (T: solo cuenta segmentos por capa, sin límite útil), max (3000)
;;;  Devuelve segmentos [x1 y1 x2 y2 "capa"] recortados a los que tocan la ventana. Los arcos van como
;;;  cuerdas. No crea ni cambia nada.
;;; ---------------------------------------------------------------------------
;; transformación afín 2D (a b c d e f): x' = a x + b y + c ; y' = d x + e y + f
(defun ihs:geo-xf (m p)
  (list (+ (* (nth 0 m) (car p)) (* (nth 1 m) (cadr p)) (nth 2 m))
        (+ (* (nth 3 m) (car p)) (* (nth 4 m) (cadr p)) (nth 5 m))))
;; m1 después de m2
(defun ihs:geo-comp (m1 m2 / a b c d e f)
  (setq a (nth 0 m1) b (nth 1 m1) c (nth 2 m1) d (nth 3 m1) e (nth 4 m1) f (nth 5 m1))
  (list (+ (* a (nth 0 m2)) (* b (nth 3 m2))) (+ (* a (nth 1 m2)) (* b (nth 4 m2)))
        (+ (* a (nth 2 m2)) (* b (nth 5 m2)) c)
        (+ (* d (nth 0 m2)) (* e (nth 3 m2))) (+ (* d (nth 1 m2)) (* e (nth 4 m2)))
        (+ (* d (nth 2 m2)) (* e (nth 5 m2)) f)))
;; transformación de una inserción (sin extrusión rara)
(defun ihs:geo-ins (ed / bp ip sx sy r)
  (setq bp (cdr (assoc 10 (tblsearch "BLOCK" (cdr (assoc 2 ed)))))
        ip (cdr (assoc 10 ed)) r (cond ((cdr (assoc 50 ed))) (0.0))
        sx (cond ((cdr (assoc 41 ed))) (1.0)) sy (cond ((cdr (assoc 42 ed))) (1.0)))
  (ihs:geo-comp (list (cos r) (- (sin r)) (car ip) (sin r) (cos r) (cadr ip))
                (list sx 0.0 (- (* sx (car bp))) 0.0 sy (- (* sy (cadr bp))))))
(defun ihs:geo-plano-p (ed)
  (equal (cond ((cdr (assoc 210 ed))) ('(0.0 0.0 1.0))) '(0.0 0.0 1.0) 1e-6))
;; ¿el segmento ab toca la ventana (caja) w = (xmin ymin xmax ymax)?
(defun ihs:geo-en-w (a b w)
  (not (or (< (max (car a) (car b)) (nth 0 w)) (> (min (car a) (car b)) (nth 2 w))
           (< (max (cadr a) (cadr b)) (nth 1 w)) (> (min (cadr a) (cadr b)) (nth 3 w)))))
;; capa visible para el filtro (dentro de un bloque, la capa "0" toma la del bloque)
(defun ihs:geo-capa (ed cpad / c)
  (setq c (cdr (assoc 8 ed)))
  (if (and cpad (= c "0")) cpad c))
(defun ihs:geo-ok-capa (c fil)
  (and (not (wcmatch (strcase c) "IH-*,IS-*,IP-*,IG-*,IHS*,IE-*"))
       (or (not fil) (wcmatch (strcase c) (strcase fil)))))
;; agrega el segmento a la salida global
(defun ihs:geo-seg (a b c / k)
  (if (and (< *ihs-geo-n* *ihs-geo-max*) (ihs:geo-en-w a b *ihs-geo-w*) (ihs:geo-ok-capa c *ihs-geo-fil*)
           (> (distance a b) 1e-6))
    (progn
      (if (setq k (assoc c *ihs-geo-cap*))
        (setq *ihs-geo-cap* (subst (cons c (1+ (cdr k))) k *ihs-geo-cap*))
        (setq *ihs-geo-cap* (cons (cons c 1) *ihs-geo-cap*)))
      (if (not *ihs-geo-solo*)
        (setq *ihs-geo-out* (cons (list (ihs:api-r (car a)) (ihs:api-r (cadr a))
                                        (ihs:api-r (car b)) (ihs:api-r (cadr b)) c)
                                  *ihs-geo-out*)))
      (setq *ihs-geo-n* (1+ *ihs-geo-n*)))
    (if (>= *ihs-geo-n* *ihs-geo-max*) (setq *ihs-geo-trunc* T))))
;; una entidad con la transformación m; cpad = capa del bloque que la contiene; prof = anidamiento
(defun ihs:geo-ent (e m cpad prof / ed typ c pts bn sub a0 a1 r cen n i)
  (setq ed (entget e) typ (cdr (assoc 0 ed)) c (ihs:geo-capa ed cpad))
  (cond
    ((not (ihs:geo-plano-p ed)) nil)
    ((= typ "LINE")
     (ihs:geo-seg (ihs:geo-xf m (cdr (assoc 10 ed))) (ihs:geo-xf m (cdr (assoc 11 ed))) c))
    ((= typ "LWPOLYLINE")
     (setq pts (mapcar '(lambda (g) (ihs:geo-xf m (cdr g))) (vl-remove-if-not '(lambda (g) (= (car g) 10)) ed)))
     (if (= 1 (logand 1 (cdr (assoc 70 ed)))) (setq pts (append pts (list (car pts)))))
     (while (cadr pts) (ihs:geo-seg (car pts) (cadr pts) c) (setq pts (cdr pts))))
    ((= typ "ARC")
     (setq cen (cdr (assoc 10 ed)) r (cdr (assoc 40 ed)) a0 (cdr (assoc 50 ed)) a1 (cdr (assoc 51 ed)))
     (if (< a1 a0) (setq a1 (+ a1 (* 2 pi))))
     (setq n (max 1 (fix (/ (- a1 a0) (/ pi 8)))) i 0)
     (repeat n
       (ihs:geo-seg (ihs:geo-xf m (polar cen (+ a0 (* i (/ (- a1 a0) n))) r))
                    (ihs:geo-xf m (polar cen (+ a0 (* (1+ i) (/ (- a1 a0) n))) r)) c)
       (setq i (1+ i))))
    ((and (= typ "INSERT") (< prof 4)
          (setq bn (cdr (assoc 2 ed))) (not (wcmatch (strcase bn) "IHS*,`*D*"))
          (setq sub (tblobjname "BLOCK" bn)))
     (setq m (ihs:geo-comp m (ihs:geo-ins ed)))
     (while (and (setq sub (entnext sub)) (/= (cdr (assoc 0 (entget sub))) "ENDBLK")
                 (< *ihs-geo-n* *ihs-geo-max*))
       (ihs:geo-ent sub m c (1+ prof))))))

(defun ihs:api-geom (opts / p1 p2 ss i)
  (setq p1 (ihs:api-get opts "p1" nil) p2 (ihs:api-get opts "p2" nil))
  (if (not (and p1 p2)) (ihs:api-falla "Indique la ventana: «p1» y «p2»."))
  (setq p1 (ihs:api-pt p1) p2 (ihs:api-pt p2)
        *ihs-geo-w* (list (min (car p1) (car p2)) (min (cadr p1) (cadr p2))
                          (max (car p1) (car p2)) (max (cadr p1) (cadr p2)))
        *ihs-geo-fil* (if (/= (ihs:api-txt (ihs:api-get opts "capas" "")) "") (ihs:api-txt (ihs:api-get opts "capas" "")))
        *ihs-geo-solo* (ihs:api-sino (ihs:api-get opts "solo_capas" nil))
        *ihs-geo-max* (fix (ihs:api-num (ihs:api-get opts "max" nil) (if *ihs-geo-solo* 200000 3000)))
        *ihs-geo-n* 0 *ihs-geo-out* nil *ihs-geo-cap* nil *ihs-geo-trunc* nil)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC,INSERT") (410 . "Model"))))
    (progn
      (setq i 0)
      (while (and (< i (sslength ss)) (< *ihs-geo-n* *ihs-geo-max*))
        (ihs:geo-ent (ssname ss i) '(1.0 0.0 0.0 0.0 1.0 0.0) nil 0)
        (setq i (1+ i)))))
  (ihs:api-obj
    (list (cons "segmentos" (cond (*ihs-geo-solo* 'VACIO) ((reverse *ihs-geo-out*)) ('VACIO)))
          (cons "capas" (if *ihs-geo-cap*
                          (ihs:api-obj (vl-sort *ihs-geo-cap* '(lambda (a b) (> (cdr a) (cdr b)))))
                          (ihs:api-obj nil)))
          (cons "total" *ihs-geo-n*)
          (cons "truncado" (if *ihs-geo-trunc* T 'FALSE)))))

;;; ---------------------------------------------------------------------------
;;;  RÓTULO DE GRUPO (como IHSROTULO): elipse atravesada a las tuberías + flecha + texto
;;;  (ihs:api-rotulo p1 p2 p3 opts)
;;;   p1 p2: extremos de la elipse (debe cruzar las tuberías); p3: punto donde va el texto
;;;   opts: quitar_etq (T): borra las etiquetas sueltas de las tuberías que cruza (las que se enciman)
;;;  El gasto (LPS) sale si ya se corrió IHSCALCULAR; al recalcular se actualiza solo.
;;; ---------------------------------------------------------------------------
(defun ihs:api-rotulo (p1 p2 p3 opts / tubos n hs ne ss t1 x)
  (setq p1 (ihs:api-pt p1) p2 (ihs:api-pt p2) p3 (ihs:api-pt p3))
  (setq tubos (ihs:rot-tubos p1 p2))
  (if (not tubos) (ihs:api-falla "La elipse no cruza tuberías IHS: trácela atravesada al grupo."))
  (setq ne 0)
  (if (ihs:api-sino (ihs:api-get opts "quitar_etq" T))
    (foreach e tubos (foreach t1 (ihs:pz-etqs e) (entdel t1) (setq ne (1+ ne)))))
  (ihs:paso "API: rótulo")
  (setq n (ihs:rot-crear p1 p2 p3))
  (setq hs (mapcar 'ihs:handle tubos))
  (ihs:api-obj
    (list (cons "tuberias" hs) (cons "texto" (ihs:rot-texto tubos)) (cons "etiquetas_borradas" ne)
          (cons "con_gasto" (if (vl-some 'ihs:q-get tubos) T 'FALSE)))))

;; rótulos existentes (para no duplicar): handle del texto, extremos de la elipse, punto del texto, texto
(defun ihs:api-rotulos (opts / ss i t1 x pts r)
  (if (setq ss (ssget "_X" '((0 . "MTEXT") (-3 ("IHS_ROT")))))
    (repeat (setq i (sslength ss))
      (setq t1 (ssname ss (setq i (1- i)))
            x (cdr (assoc "IHS_ROT" (cdr (assoc -3 (entget t1 '("IHS_ROT"))))))
            pts (mapcar 'cdr (vl-remove-if-not '(lambda (y) (= (car y) 1010)) x)))
      (setq r (cons (ihs:api-obj (list (cons "handle" (ihs:handle t1))
                                       (cons "p1" (ihs:api-ptj (car pts))) (cons "p2" (ihs:api-ptj (cadr pts)))
                                       (cons "texto_en" (ihs:api-ptj (cdr (assoc 10 (entget t1)))))
                                       (cons "texto" (cdr (assoc 1 (entget t1))))))
                    r))))
  (if r r 'VACIO))

;; borra un rótulo completo (texto, elipse, línea y punta de la flecha) por el handle de su texto
(defun ihs:api-borrar-rotulo (handles / n t1 x ln lay pb pts q ss i o)
  (setq n 0)
  (foreach h (if (listp handles) handles (list handles))
    (if (and (= (type h) 'STR) (setq t1 (ihs:de-handle h))
             (setq x (cdr (assoc "IHS_ROT" (cdr (assoc -3 (entget t1 '("IHS_ROT"))))))))
      (progn
        (setq lay (cdr (assoc 8 (entget t1)))
              pts (mapcar 'cdr (vl-remove-if-not '(lambda (y) (= (car y) 1010)) x))
              ln (ihs:de-handle (cdr (last (vl-remove-if-not '(lambda (y) (= (car y) 1005)) x)))))
        ;; la punta no guarda handle: polilínea que arranca donde acaba la línea, o bloque en la punta
        (if ln
          (progn
            (setq pb (vlax-curve-getendpoint ln))
            (setq q (if (< (distance (ihs:2d pb) (ihs:2d (car pts))) (distance (ihs:2d pb) (ihs:2d (cadr pts))))
                      (car pts) (cadr pts)))
            (if (setq ss (ssget "_X" (list '(0 . "LWPOLYLINE,INSERT") (cons 8 lay))))
              (repeat (setq i (sslength ss))
                (setq o (ssname ss (setq i (1- i))))
                (if (and (not (eq o ln))
                         (or (and (= (cdr (assoc 0 (entget o))) "LWPOLYLINE")
                                  (< (distance (ihs:2d (vlax-curve-getstartpoint o)) (ihs:2d pb)) 1e-6))
                             (and (= (cdr (assoc 0 (entget o))) "INSERT")
                                  (< (distance (ihs:2d (cdr (assoc 10 (entget o)))) (ihs:2d q)) 1e-6))))
                  (entdel o))))))
        (foreach g x (if (= (car g) 1005) (ihs:borra-handle (cdr g))))
        (entdel t1) (setq n (1+ n)))
      (ihs:api-aviso (strcat (ihs:api-txt h) " no es un rótulo IHS."))))
  (ihs:api-obj (list (cons "borrados" n))))

;;; ---------------------------------------------------------------------------
;;;  RÓTULOS DE EQUIPO: MText que el cálculo pone junto a bombas y calentadores (ligado con ROT en IHS_BOM)
;;;  (ihs:api-equipos opts)        lista símbolos con rótulo y rótulos de equipo (huérfano = ningún símbolo lo usa)
;;;  (ihs:api-equipo handle opts)  opts: adoptar (handle de un MText huérfano: pasa a ser el rótulo del símbolo
;;;                                y el que tenía se borra), punto ((x y) mueve el rótulo), borrar (handles de
;;;                                rótulos huérfanos que se borran)
;;; ---------------------------------------------------------------------------
;; símbolos con IHS_BOM: ((ename . ename-del-rotulo-o-nil) ...)
(defun ihs:api-eq-simbolos (/ ss i e r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IHS_BOM")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (setq r (cons (cons e (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil))) r))))
  r)
;; ¿MText de equipo? (capa de IHS, sin IHS_ROT, texto de bomba o calentador)
(defun ihs:api-eq-mtext-p (m / d)
  (and m (setq d (entget m '("IHS_ROT")))
       (= (cdr (assoc 0 d)) "MTEXT")
       (not (assoc -3 d))
       (wcmatch (strcase (cdr (assoc 8 d))) "IH-*,IS-*,IP-*,IG-*")
       (wcmatch (strcase (cdr (assoc 1 d))) "BOMBA*,2 BOMBAS*,CALENTADOR*,ESTACION*")))
(defun ihs:api-eq-ligados (sim / r)
  (foreach x sim (if (cdr x) (setq r (cons (cdr x) r))))
  r)
(defun ihs:api-equipos (opts / sim lig ss i m r1 r2)
  (setq sim (ihs:api-eq-simbolos) lig (ihs:api-eq-ligados sim))
  (foreach x sim
    (setq r1 (cons (ihs:api-obj (list (cons "handle" (ihs:handle (car x)))
                                      (cons "nombre" (cdr (assoc 2 (entget (car x)))))
                                      (cons "pt" (ihs:api-ptj (cdr (assoc 10 (entget (car x))))))
                                      (cons "rotulo" (if (cdr x) (ihs:handle (cdr x)) 'FALSE))))
                   r1)))
  (if (setq ss (ssget "_X" '((0 . "MTEXT"))))
    (repeat (setq i (sslength ss))
      (setq m (ssname ss (setq i (1- i))))
      (if (ihs:api-eq-mtext-p m)
        (setq r2 (cons (ihs:api-obj (list (cons "handle" (ihs:handle m))
                                          (cons "pt" (ihs:api-ptj (cdr (assoc 10 (entget m)))))
                                          (cons "texto" (cdr (assoc 1 (entget m))))
                                          (cons "huerfano" (if (member m lig) 'FALSE T))))
                       r2)))))
  (ihs:api-obj (list (cons "simbolos" (if r1 r1 'VACIO)) (cons "rotulos" (if r2 r2 'VACIO)))))
(defun ihs:api-equipo (h opts / e b m nv lig p d n)
  (if (not (and (= (type h) 'STR) (setq e (ihs:de-handle h)) (ihs:bom-get e)))
    (ihs:api-falla (strcat (ihs:api-txt h) " no es un símbolo de equipo IHS (bomba o calentador).")))
  (setq lig (ihs:api-eq-ligados (ihs:api-eq-simbolos)) n 0)
  ;; adoptar un rótulo huérfano
  (if (setq nv (ihs:api-get opts "adoptar" nil))
    (progn
      (setq nv (ihs:de-handle nv))
      (if (not (ihs:api-eq-mtext-p nv)) (ihs:api-falla "«adoptar» no es un rótulo de equipo (MText de bomba o calentador)."))
      (if (and (member nv lig) (not (eq nv (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))))
        (ihs:api-falla "«adoptar»: ese rótulo ya es de otro símbolo."))
      (setq b (ihs:bom-get e) m (ihs:de-handle (ihs:bom-val b "ROT" nil)))
      (if (and m (not (eq m nv)) (entget m)) (progn (ihs:capa-desbloquear (cdr (assoc 8 (entget m)))) (entdel m)))
      (ihs:bom-put e (ihs:bom-cambiar b "ROT" (ihs:handle nv)))
      (setq lig (ihs:api-eq-ligados (ihs:api-eq-simbolos)))))
  ;; mover el rótulo
  (setq m (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))
  (if (setq p (ihs:api-get opts "punto" nil))
    (if (and m (entget m))
      (progn
        (setq p (ihs:api-pt p) d (entget m))
        (ihs:capa-desbloquear (cdr (assoc 8 d)))
        (entmod (subst (cons 10 (list (car p) (cadr p) (caddr (cdr (assoc 10 d))))) (assoc 10 d) d)))
      (ihs:api-aviso "El símbolo todavía no tiene rótulo: corra el cálculo primero.")))
  ;; borrar huérfanos
  (foreach x (ihs:api-get opts "borrar" nil)
    (setq nv (ihs:de-handle x))
    (cond ((not (ihs:api-eq-mtext-p nv)) (ihs:api-aviso (strcat (ihs:api-txt x) " no es un rótulo de equipo: no se borró.")))
          ((member nv lig) (ihs:api-aviso (strcat (ihs:api-txt x) " es el rótulo de un símbolo: no se borró.")))
          (T (ihs:capa-desbloquear (cdr (assoc 8 (entget nv)))) (entdel nv) (setq n (1+ n)))))
  (setq m (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))
  (ihs:api-obj (list (cons "simbolo" h)
                     (cons "rotulo" (if m (ihs:handle m) 'FALSE))
                     (cons "pt" (if m (ihs:api-ptj (cdr (assoc 10 (entget m)))) 'FALSE))
                     (cons "borrados" n))))


;; quita etiquetas y/o flechas de tuberías (como IHSQUITAR). opts: etq (T), flu (nil)
(defun ihs:api-quitar (handles opts / e n m)
  (setq n 0 m 0)
  (foreach h (if (listp handles) handles (list handles))
    (if (and (setq e (ihs:de-handle h)) (ihs:getdata e))
      (progn
        (if (ihs:api-sino (ihs:api-get opts "etq" T)) (foreach x (ihs:pz-etqs e) (entdel x) (setq n (1+ n))))
        (if (ihs:api-sino (ihs:api-get opts "flu" nil)) (foreach x (ihs:flechas-de e) (entdel x) (setq m (1+ m)))))
      (ihs:api-aviso (strcat (ihs:api-txt h) " no es una tubería IHS."))))
  (ihs:api-obj (list (cons "etiquetas" n) (cons "flechas" m))))

;;; ---------------------------------------------------------------------------
;;;  DATOS DE UNA TUBERÍA YA DIBUJADA (sin moverla ni borrarla)
;;;  (ihs:api-tub-datos handle opts)
;;;   opts: pend (%), o ni y nf (niveles de inicio y final en m: pend = (ni - nf) / largo · 100),
;;;         dia (mm), mat, fijo (T/NO), tramo, clave
;;;  Rehace las etiquetas y flechas que tenía. Avisa si la pendiente queda abajo de 1 % en drenaje.
;;; ---------------------------------------------------------------------------
(defun ihs:api-tub-datos (h opts / e d sis fam mat dia pend via tp cl largo ni nf an etq flu f)
  (setq e (ihs:api-ent h) d (ihs:getdata e))
  (if (not d) (ihs:api-falla (strcat h " no es una tubería IHS.")))
  (setq sis (nth 0 d) fam (ihs:sis-fam sis)
        mat (if (ihs:api-get opts "mat" nil) (ihs:api-mat fam (ihs:api-get opts "mat" nil)) (nth 1 d))
        dia (if (ihs:api-get opts "dia" nil) (ihs:api-txt (ihs:api-get opts "dia" nil)) (nth 2 d))
        via (nth 4 d)
        tp (strcase (ihs:api-txt (ihs:api-get opts "tramo" (nth 5 d))))
        cl (strcase (ihs:api-txt (ihs:api-get opts "clave" (nth 6 d))))
        largo (/ (ihs:largo e) (ihs:u))
        ni (ihs:api-num (ihs:api-get opts "ni" nil) nil)
        nf (ihs:api-num (ihs:api-get opts "nf" nil) nil))
  (if (not (member dia (ihs:diams fam)))
    (ihs:api-falla (strcat "Ø " dia " mm no es comercial para " fam ". Opciones: " (ihs:join (ihs:diams fam) " "))))
  (if (not (member tp (ihs:tramos-de sis)))
    (ihs:api-falla (strcat "Tipo de tramo «" tp "» no va en " sis ". Opciones: " (ihs:join (ihs:tramos-de sis) " "))))
  (cond
    ((and ni nf)
     (if (not (ihs:grav-p sis)) (ihs:api-falla "«ni»/«nf» solo aplican en drenaje (gravedad)."))
     (if (<= largo 0) (ihs:api-falla "La tubería no tiene largo."))
     (setq pend (* 100.0 (/ (- ni nf) largo)))
     (if (<= pend 0) (ihs:api-falla "El nivel final debe quedar abajo del inicial (la tubería va en el sentido del flujo).")))
    ((or ni nf) (ihs:api-falla "Dé los dos niveles: «ni» (inicio) y «nf» (final)."))
    ((ihs:api-get opts "pend" nil)
     (if (not (ihs:grav-p sis)) (ihs:api-falla "La pendiente solo aplica en drenaje (gravedad)."))
     (setq pend (ihs:api-num (ihs:api-get opts "pend" nil) (nth 3 d))))
    (T (setq pend (nth 3 d))))
  (setq pend (/ (fix (+ (* pend 100.0) 0.5)) 100.0))       ; 2 decimales
  (if (and (ihs:grav-p sis) (/= sis "VEN") (< pend 1.0))
    (ihs:api-aviso (strcat "Pendiente " (rtos pend 2 2) " % menor que 1 %: revise velocidad de autolimpieza.")))
  (setq an (ihs:api-anot e)
        etq (if (caddr an) T nil) flu (if (cadddr an) T nil))
  (ihs:capa-desbloquear (cdr (assoc 8 (entget e))))
  (ihs:paso "API: datos de tubería")
  (ihs:api-anot-borrar an)
  (ihs:setdata7 e sis mat dia pend via tp (if (member tp '("DIS" "RAM")) cl ""))
  (if (setq f (ihs:api-get opts "fijo" nil)) (ihs:fijo-put e (ihs:api-sino f)))
  (ihs:auto-etq e etq flu)
  (if (> (ihs:real-borrar (list (ihs:handle e))) 0)
    (ihs:api-aviso "Se borró la tubería a grosor real: vuelva a correr IHSREAL."))
  (ihs:api-obj
    (append
      (list (cons "handle" (ihs:handle e)) (cons "sistema" sis) (cons "material" mat) (cons "diametro" dia)
            (cons "pendiente" pend) (cons "pendiente_anterior" (nth 3 d)) (cons "largo_m" (ihs:api-r largo))
            (cons "tramo" tp) (cons "fijo" (if (ihs:fijo-p e) T 'FALSE)))
      (if (and ni nf) (list (cons "ni" ni) (cons "nf" nf) (cons "desnivel_m" (ihs:api-r (- ni nf))))))))

;;; ---------------------------------------------------------------------------
;;;  MODIFICAR UN REGISTRO YA INSERTADO (conserva handle, punto, giro y número)
;;;  (ihs:api-reg-mod handle opts)
;;;   opts: nt, na (m), med ("50x70"), tipo (C ciego | K coladera)
;;;         limpiar (T): borra las otras etiquetas sueltas con el mismo número a menos de 3 m
;;;  Rehace la etiqueta del registro (la más cercana que empieza con su número) en el mismo lugar.
;;; ---------------------------------------------------------------------------
;; etiquetas MTEXT de la capa lay que empiezan con «R-n\P», ordenadas por distancia a p: ((dist ent) ...)
(defun ihs:api-reg-etqs (num lay p / ss i t1 s r)
  (if (setq ss (ssget "_X" (list '(0 . "MTEXT") '(410 . "Model") (cons 8 lay))))
    (repeat (setq i (sslength ss))
      (setq t1 (ssname ss (setq i (1- i))) s (cdr (assoc 1 (entget t1))))
      (if (= (substr s 1 (+ 2 (strlen num))) (strcat num "\\P"))
        (setq r (cons (list (distance (list (car p) (cadr p)) (list (car (cdr (assoc 10 (entget t1)))) (cadr (cdr (assoc 10 (entget t1)))))) t1) r)))))
  (vl-sort r '(lambda (a b) (< (car a) (car b)))))
(defun ihs:api-reg-mod (h opts / e ed x num nt0 na0 med0 tp0 nt na med tp prof nm lay p etqs lbl n2 q)
  (setq e (ihs:api-ent h) ed (entget e '("IHS_REG"))
        x (cdr (assoc "IHS_REG" (cdr (assoc -3 ed)))))
  (if (not (and (= (cdr (assoc 0 ed)) "INSERT") x))
    (ihs:api-falla (strcat "El handle " (ihs:api-txt h) " no es un registro IHS.")))
  (setq num (cdr (nth 0 x)) nt0 (cdr (nth 1 x)) na0 (cdr (nth 2 x)) med0 (cdr (nth 3 x))
        tp0 (ihs:reg-tipo (cdr (assoc 2 ed))) lay (cdr (assoc 8 ed)) p (cdr (assoc 10 ed)))
  (setq nt (ihs:api-num (ihs:api-get opts "nt" nil) nt0)
        na (ihs:api-num (ihs:api-get opts "na" nil) na0)
        tp (strcase (ihs:api-txt (ihs:api-get opts "tipo" tp0)))
        tp (if (wcmatch tp "K*,COL*") "K" "C")
        prof (- nt na))
  (if (<= prof 0) (ihs:api-falla "El nivel de arrastre N.A. debe quedar abajo del nivel de tapa N.T."))
  (setq med (cond ((ihs:api-get opts "med" nil)
                   (cond ((ihs:reg-medtxt (ihs:api-txt (ihs:api-get opts "med" nil))))
                         (T (ihs:api-falla "Medida no entendida: use «50x70» (cm)."))))
                  (T med0)))
  (if (> prof 1.8)
    (ihs:api-aviso (strcat "Profundidad " (rtos prof 2 2) " m > 1.80 m: se recomienda POZO DE VISITA.")))
  (if (and (not (ihs:api-get opts "med" nil))
           (/= med (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80"))))
    (ihs:api-aviso (strcat num ": con " (rtos prof 2 2) " m de profundidad la medida sugerida es "
                           (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80"))
                           "; se conserva " med " (use «med» para cambiarla).")))
  (ihs:capa-desbloquear lay)
  ;; bloque nuevo si cambia la medida o el tipo
  (setq nm (strcat "IHS_REG" med "_" tp))
  (if (/= (strcase nm) (strcase (cdr (assoc 2 ed))))
    (progn (ihs:defblk nm)
           (setq ed (entget e))
           (entmod (subst (cons 2 nm) (assoc 2 ed) ed))))
  (entmod (append (entget e) (list (list -3 (list "IHS_REG" (cons 1000 num) (cons 1040 nt) (cons 1040 na) (cons 1000 med))))))
  (entupd e)
  ;; etiqueta
  (setq lbl (strcat num "\\P" (ihs:reg-medm med) " (interior)" (if (= tp "K") " c/coladera" "")
                    "\\PN.T. " (ihs:nivstr nt) "\\PN.A. " (ihs:nivstr na))
        etqs (ihs:api-reg-etqs num lay p) n2 0)
  (if etqs
    (progn
      (setq q (entget (cadr (car etqs))))
      (entmod (subst (cons 1 lbl) (assoc 1 q) q))
      (if (ihs:api-sino (ihs:api-get opts "limpiar" nil))
        (foreach d (cdr etqs)
          (if (< (car d) (* 3.0 (ihs:u))) (progn (entdel (cadr d)) (setq n2 (1+ n2)))))))
    (progn
      (ihs:mtxt (polar p 0.0 (* 0.6 (ihs:u))) (* 0.9 (ihs:txh)) 0.0 lbl lay)
      (ihs:api-aviso (strcat num ": no se encontró su etiqueta; se puso una nueva junto al registro."))))
  (if (and (cdr etqs) (= n2 0))
    (ihs:api-aviso (strcat num ": hay " (itoa (1- (length etqs))) " etiqueta(s) más con el mismo número; use «limpiar» para borrar las que estén a menos de 3 m.")))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "num" num) (cons "medida" med) (cons "tipo" tp)
                     (cons "nt" nt) (cons "na" na) (cons "prof" (ihs:api-r prof))
                     (cons "nt_anterior" nt0) (cons "na_anterior" na0)
                     (cons "etiqueta" (if etqs (ihs:handle (cadr (car etqs)))))
                     (cons "etiquetas_borradas" n2))))

;;; ---------------------------------------------------------------------------
;;;  POLILÍNEAS DEL DIBUJO (solo lectura): áreas tributarias, zonas, paños
;;;  (ihs:api-polis opts)
;;;   opts: capas (comodín, "*" por omisión), p1 p2 (ventana, opcional), cerradas (T por omisión: solo
;;;         cerradas), vertices (T por omisión), max (500)
;;;  Solo LWPOLYLINE y POLYLINE 2D del espacio modelo del dibujo (no dentro de xrefs ni bloques) y no las
;;;  tuberías IHS. Área con vlax-curve (arcos incluidos), sin el modelador 3D.
;;;  Vértices [x y bulge] en el SCU universal (polilíneas con normal 0,0,1).
;;; ---------------------------------------------------------------------------
;; ((x y bulge) ...) de una LWPOLYLINE o POLYLINE 2D
(defun ihs:api-poli-vs (e / ed r v)
  (setq ed (entget e))
  (if (= (cdr (assoc 0 ed)) "LWPOLYLINE")
    (foreach x ed
      (cond ((= (car x) 10) (setq r (cons (list (cadr x) (caddr x) 0.0) r)))
            ((and (= (car x) 42) r) (setq r (cons (list (car (car r)) (cadr (car r)) (cdr x)) (cdr r))))))
    (progn
      (setq v (entnext e))
      (while (and v (= (cdr (assoc 0 (setq ed (entget v)))) "VERTEX"))
        (if (= 0 (logand 16 (cdr (assoc 70 ed))))      ; sin los vértices de control de spline
          (setq r (cons (list (cadr (assoc 10 ed)) (caddr (assoc 10 ed)) (cond ((cdr (assoc 42 ed))) (0.0))) r)))
        (setq v (entnext v)))))
  (reverse r))
;; ¿cerrada? por la marca o porque el último vértice cae en el primero
(defun ihs:api-poli-cerrada (e vs)
  (or (= 1 (logand 1 (cdr (assoc 70 (entget e)))))
      (and (> (length vs) 2)
           (equal (list (car (car vs)) (cadr (car vs))) (list (car (last vs)) (cadr (last vs))) 1e-6))))
;; contorno como lista de puntos (x y), con cada arco partido en 8 tramos
(defun ihs:api-poli-pts (e vs cer / n i k r p)
  (setq n (length vs) i 0)
  (foreach v vs
    (setq r (cons (list (car v) (cadr v)) r))
    (if (and (/= (caddr v) 0.0) (or (< (1+ i) n) cer))
      (progn
        (setq k 1)
        (repeat 7
          (if (setq p (vlax-curve-getPointAtParam e (+ i (/ k 8.0))))
            (setq r (cons (list (car p) (cadr p)) r)))
          (setq k (1+ k)))))
    (setq i (1+ i)))
  (reverse r))
;; punto dentro de un contorno (rayo horizontal); en la orilla puede quedar de cualquier lado
(defun ihs:api-dentro (p pts / x y c b)
  (setq x (car p) y (cadr p) b (last pts))
  (foreach a pts
    (if (and (/= (if (> (cadr a) y) 1 0) (if (> (cadr b) y) 1 0))
             (< x (+ (car a) (/ (* (- (car b) (car a)) (- y (cadr a))) (- (cadr b) (cadr a))))))
      (setq c (not c)))
    (setq b a))
  c)
;; centroide del contorno (fórmula del área de Gauss); si el área es nula, promedio de los puntos
(defun ihs:api-centro (pts / a cx cy b k)
  (setq a 0.0 cx 0.0 cy 0.0 b (last pts))
  (foreach p pts
    (setq k (- (* (car b) (cadr p)) (* (car p) (cadr b)))
          a (+ a k) cx (+ cx (* (+ (car b) (car p)) k)) cy (+ cy (* (+ (cadr b) (cadr p)) k)) b p))
  (if (> (abs a) 1e-12)
    (list (/ cx (* 3.0 a)) (/ cy (* 3.0 a)))
    (list (/ (apply '+ (mapcar 'car pts)) (length pts)) (/ (apply '+ (mapcar 'cadr pts)) (length pts)))))
;; datos de una polilínea: (e capa cerrada area_m2 perimetro_m contorno vertices caja)
(defun ihs:api-poli-dat (e / vs cer pts u)
  (setq vs (ihs:api-poli-vs e) cer (ihs:api-poli-cerrada e vs) u (ihs:u))
  (setq pts (ihs:api-poli-pts e vs cer))
  (list e (cdr (assoc 8 (entget e))) cer
        (if (and cer (> (length vs) 2)) (/ (abs (vlax-curve-getArea e)) (* u u)))
        (/ (vlax-curve-getDistAtParam e (vlax-curve-getEndParam e)) u)
        pts vs
        (list (apply 'min (mapcar 'car pts)) (apply 'min (mapcar 'cadr pts))
              (apply 'max (mapcar 'car pts)) (apply 'max (mapcar 'cadr pts)))))
;; polilíneas que cumplen el filtro: lista de ihs:api-poli-dat
(defun ihs:api-poli-lista (capas w solo-cer mx / ss i e ed d r n)
  (setq n 0)
  (if (setq ss (ssget "_X" (list '(0 . "LWPOLYLINE,POLYLINE") '(410 . "Model") (cons 8 capas))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) ed (entget e))
      (if (and (< n mx) (not (ihs:getdata e))                       ; las tuberías IHS no cuentan
               (= 0 (logand (+ 8 16 64) (cdr (assoc 70 ed)))))      ; ni 3D, mallas ni caras
        (progn
          (setq d (ihs:api-poli-dat e))
          (if (and (or (not solo-cer) (nth 2 d))
                   (or (not w) (and (<= (car (nth 7 d)) (caddr w)) (>= (caddr (nth 7 d)) (car w))
                                    (<= (cadr (nth 7 d)) (cadddr w)) (>= (cadddr (nth 7 d)) (cadr w)))))
            (setq r (cons d r) n (1+ n)))))))
  r)
(defun ihs:api-polis (opts / p1 p2 w l vs)
  (setq p1 (ihs:api-get opts "p1" nil) p2 (ihs:api-get opts "p2" nil)
        vs (ihs:api-sino (ihs:api-get opts "vertices" T)))
  (if (and p1 p2)
    (setq p1 (ihs:api-pt p1) p2 (ihs:api-pt p2)
          w (list (min (car p1) (car p2)) (min (cadr p1) (cadr p2)) (max (car p1) (car p2)) (max (cadr p1) (cadr p2)))))
  (setq l (ihs:api-poli-lista (ihs:api-txt (ihs:api-get opts "capas" "*")) w
                              (ihs:api-sino (ihs:api-get opts "cerradas" T))
                              (fix (ihs:api-num (ihs:api-get opts "max" nil) 500.0))))
  (if (not l) (ihs:api-aviso "No hay polilíneas que cumplan el filtro (capa, ventana, cerradas)."))
  (if l
    (mapcar '(lambda (d)
               (ihs:api-obj
                 (append
                   (list (cons "handle" (ihs:handle (nth 0 d))) (cons "capa" (nth 1 d))
                         (cons "cerrada" (if (nth 2 d) T 'FALSE))
                         (cons "area_m2" (if (nth 3 d) (ihs:api-r (nth 3 d))))
                         (cons "perimetro_m" (ihs:api-r (nth 4 d)))
                         (cons "centro" (ihs:api-ptj (ihs:api-centro (nth 5 d))))
                         (cons "caja" (list (ihs:api-ptj (nth 7 d)) (ihs:api-ptj (cddr (nth 7 d))))))
                   (if vs (list (cons "vertices" (mapcar '(lambda (v) (list (ihs:api-r (car v)) (ihs:api-r (cadr v))
                                                                            (ihs:api-r (caddr v))))
                                                         (nth 6 d))))))))
            (reverse l))
    'VACIO))

;;; ---------------------------------------------------------------------------
;;;  MODIFICAR UN SÍMBOLO IHS YA INSERTADO (conserva handle, punto y conexiones)
;;;  (ihs:api-simb-mod handle opts)
;;;   opts: area (m2, solo IHS_COLPL o IHS_REJILLA), atts (("TAG" . "valor") ...)
;;; ---------------------------------------------------------------------------
(defun ihs:api-simb-mod (h opts / e nm a ua ant)
  (setq e (ihs:api-ent h) nm (if (= (cdr (assoc 0 (entget e))) "INSERT") (ihs:blk-ihs e)))
  (if (not (and nm (wcmatch (strcase nm) "IHS_*") (ihs:simb nm)))
    (ihs:api-falla (strcat "El handle " (ihs:api-txt h) " no es un símbolo IHS.")))
  (setq a (ihs:api-get opts "area" nil) ua (ihs:api-get opts "atts" nil) ant (ihs:area-get e))
  (if (not (or a ua)) (ihs:api-falla "Indique «area» o «atts»."))
  (ihs:capa-desbloquear (cdr (assoc 8 (entget e))))
  (if ua
    (progn
      (setq ua (mapcar '(lambda (x) (cons (strcase (ihs:api-txt (car x))) (ihs:api-txt (cdr x)))) ua))
      (foreach x ua
        (if (not (assoc (car x) (ihs:getatts e)))
          (ihs:api-aviso (strcat nm " no tiene el atributo " (car x) "."))))
      (ihs:setatts e ua)))
  (if a
    (cond ((not (member nm *ihs-captan*)) (ihs:api-falla "«area» solo aplica a la coladera pluvial IHS_COLPL o a la rejilla IHS_REJILLA."))
          ((<= (setq a (ihs:api-num a 0.0)) 0.0) (ihs:api-falla "«area» debe ser mayor que cero (m2)."))
          (T (ihs:area-put e a))))
  (ihs:api-obj
    (append (list (cons "handle" (ihs:handle e)) (cons "nombre" nm)
                  (cons "atributos" (ihs:api-obj (ihs:getatts e))))
            (if (member nm *ihs-captan*)
              (list (cons "area_anterior_m2" (if ant (ihs:api-r ant)))
                    (cons "area_m2" (if (ihs:area-get e) (ihs:api-r (ihs:area-get e)))))))))

;;; ---------------------------------------------------------------------------
;;;  ÁREAS TRIBUTARIAS DE COLADERAS PLUVIALES
;;;  (ihs:api-areas-trib opts)
;;;   Una polilínea cerrada por coladera en la capa «capa» (IP-AREA-TRIB), con la IHS_COLPL o IHS_REJILLA dentro
;;;   (por su punto de inserción). A cada coladera le toca el área del polígono que la contiene.
;;;   No se asigna si el polígono tiene 0 o varias coladeras, ni si la coladera cae en dos polígonos.
;;;   opts: capa ("IP-AREA-TRIB"), aplicar (T escribe las áreas; por omisión solo informa),
;;;         intensidad (mm/h) y c (0.95): con intensidad se agrega Q = c·I·A/3600 en l/s
;;; ---------------------------------------------------------------------------
(defun ihs:api-areas-trib (opts / capa apl inten cc polis cols ss i e pr pc r1 r2 n x a ant)
  (setq capa (ihs:api-txt (ihs:api-get opts "capa" "IP-AREA-TRIB"))
        apl (ihs:api-sino (ihs:api-get opts "aplicar" nil))
        inten (ihs:api-num (ihs:api-get opts "intensidad" nil) nil)
        cc (ihs:api-num (ihs:api-get opts "c" nil) 0.95)
        n 0)
  (setq polis (reverse (ihs:api-poli-lista capa nil T 100000)))
  (if (not polis)
    (ihs:api-falla (strcat "No hay polilíneas cerradas en la capa «" capa "» del espacio modelo.")))
  ;; coladeras: (e punto)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (member (ihs:blk-ihs e) *ihs-captan*)
        (setq cols (cons (list e (cdr (assoc 10 (entget e)))) cols)))))
  (if (not cols) (ihs:api-falla "No hay coladeras pluviales IHS_COLPL ni rejillas IHS_REJILLA en el dibujo."))
  ;; qué coladeras hay en cada polígono
  (setq pc (mapcar '(lambda (d) (cons d (vl-remove-if-not '(lambda (c) (ihs:api-dentro (cadr c) (nth 5 d))) cols)))
                   polis))
  ;; polígonos
  (foreach x pc
    (setq r1 (cons (ihs:api-obj
                     (list (cons "handle" (ihs:handle (nth 0 (car x)))) (cons "area_m2" (ihs:api-r (nth 3 (car x))))
                           (cons "centro" (ihs:api-ptj (ihs:api-centro (nth 5 (car x)))))
                           (cons "coladeras" (if (cdr x) (mapcar '(lambda (c) (ihs:handle (car c))) (cdr x)) 'VACIO))
                           (cons "estado" (cond ((not (cdr x)) "sin coladera")
                                                ((cddr x) "varias coladeras: divida el polígono")
                                                ("ok")))))
                   r1))
    (cond ((not (cdr x))
           (ihs:api-aviso (strcat "Polígono " (ihs:handle (nth 0 (car x))) " (" (rtos (nth 3 (car x)) 2 2)
                                  " m2) sin coladera dentro.")))
          ((cddr x)
           (ihs:api-aviso (strcat "Polígono " (ihs:handle (nth 0 (car x))) " con " (itoa (length (cdr x)))
                                  " coladeras: no se asigna, divídalo.")))))
  ;; coladeras
  (foreach c cols
    (setq pr (vl-remove-if-not '(lambda (x) (member c (cdr x))) pc)
          a (if (and (= (length pr) 1) (= (length (cdar pr)) 1)) (nth 3 (car (car pr))))
          ant (ihs:area-get (car c)))
    (if (and a apl) (progn (ihs:capa-desbloquear (cdr (assoc 8 (entget (car c))))) (ihs:area-put (car c) a) (setq n (1+ n))))
    (cond ((not pr) (ihs:api-aviso (strcat "Coladera " (ihs:handle (car c)) " fuera de todo polígono.")))
          ((cdr pr) (ihs:api-aviso (strcat "Coladera " (ihs:handle (car c)) " dentro de " (itoa (length pr))
                                           " polígonos encimados: no se asigna."))))
    (setq r2 (cons (ihs:api-obj
                     (append
                       (list (cons "handle" (ihs:handle (car c))) (cons "pt" (ihs:api-ptj (cadr c)))
                             (cons "poligonos" (if pr (mapcar '(lambda (x) (ihs:handle (nth 0 (car x)))) pr) 'VACIO))
                             (cons "area_anterior_m2" (if ant (ihs:api-r ant)))
                             (cons "area_tributaria_m2" (if a (ihs:api-r a)))
                             (cons "asignada" (if (and a apl) T 'FALSE)))
                       (if (and a inten) (list (cons "q_lps" (ihs:api-r (/ (* cc inten a) 3600.0)))))))
                   r2)))
  (ihs:api-obj
    (append
      (list (cons "capa" capa) (cons "poligonos" (reverse r1)) (cons "coladeras" (reverse r2))
            (cons "asignadas" n) (cons "aplicar" (if apl T 'FALSE)))
      (if inten (list (cons "intensidad_mm_h" inten) (cons "c" cc))))))

;;; ---------------------------------------------------------------------------
;;;  INFO: lo que hay de IHS en el espacio modelo
;;;  opts: puntos (T = vértices de cada tubería), sistema ("AF"...) para filtrar
;;; ---------------------------------------------------------------------------
(defun ihs:api-info (opts / ss i e d tubs sals sims regs pts fil x a nm ed)
  (setq pts (ihs:api-sino (ihs:api-get opts "puntos" nil))
        fil (strcase (ihs:api-txt (ihs:api-get opts "sistema" ""))))
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,POLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (ihs:getdata e))
      (if (and d (or (= fil "") (= fil (car d))))
        (setq tubs (cons (ihs:api-obj
                           (append
                             (list (cons "handle" (ihs:handle e)) (cons "sistema" (nth 0 d)) (cons "material" (nth 1 d))
                                   (cons "diametro" (nth 2 d)) (cons "pendiente" (nth 3 d)) (cons "via" (nth 4 d))
                                   (cons "tramo" (nth 5 d)) (cons "clave" (nth 6 d))
                                   (cons "fijo" (if (ihs:fijo-p e) T 'FALSE))
                                   (cons "largo_m" (ihs:api-r (/ (ihs:largo e) (ihs:u))))
                                   (cons "ini" (ihs:api-ptj (vlax-curve-getstartpoint e)))
                                   (cons "fin" (ihs:api-ptj (vlax-curve-getendpoint e))))
                             (if (and pts (= (cdr (assoc 0 (entget e))) "LWPOLYLINE"))
                               (list (cons "puntos" (mapcar '(lambda (p) (ihs:api-ptj (cdr p)))
                                                            (vl-remove-if-not '(lambda (p) (= (car p) 10)) (entget e))))))))
                         tubs)))))
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) ed (entget e) nm (ihs:blk-ihs e))
      (cond
        ((setq x (cdr (assoc "IHS_REG" (cdr (assoc -3 (entget e '("IHS_REG")))))))
         (setq regs (cons (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "num" (cdr (nth 0 x)))
                                             (cons "nt" (cdr (nth 1 x))) (cons "na" (cdr (nth 2 x)))
                                             (cons "medida" (cdr (nth 3 x))) (cons "pt" (ihs:api-ptj (cdr (assoc 10 ed))))))
                          regs)))
        ((= nm "IHS_SAM")
         (setq a (ihs:getatts e))
         (setq sals (cons (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "id" (cdr (assoc "ID" a)))
                                             (cons "mueble" (cdr (assoc "MUEBLE" a))) (cons "abr" (cdr (assoc "ABR" a)))
                                             (cons "tipo" (cdr (assoc "TIPO" a))) (cons "h" (cdr (assoc "H" a)))
                                             (cons "equipo" (ihs:eq-get e)) (cons "pt" (ihs:api-ptj (cdr (assoc 10 ed))))))
                          sals)))
        ((and nm (wcmatch (strcase nm) "IHS_*") (ihs:simb nm))
         (setq sims (cons (ihs:api-obj (append (list (cons "handle" (ihs:handle e)) (cons "nombre" nm)
                                             (cons "pt" (ihs:api-ptj (cdr (assoc 10 ed))))
                                             (cons "atributos" (ihs:api-obj (ihs:getatts e))))
                                       (if (member nm *ihs-captan*)   ; área que capta (nil = sin capturar)
                                         (list (cons "area_m2" (if (setq x (ihs:area-get e)) (ihs:api-r x)))))))
                          sims))))))
  (ihs:api-obj (list (cons "tuberias" tubs) (cons "salidas" sals) (cons "simbolos" sims) (cons "registros" regs)
                     (cons "niveles" (length (ihs:niveles))))))

;;; ---------------------------------------------------------------------------
;;;  CÁLCULO (como IHSCALCULAR, todo el dibujo, sin preguntas)
;;;  opts: memoria (T: Word + .hidro), corregir_ids (T: pone en el ID lo que dice el plano),
;;;        actualizar_bombas (T: sube la potencia del símbolo a la requerida),
;;;        tabla_registros (punto: inserta la tabla de registros ahí)
;;;  La bomba o calentador del proyecto: la primera opción del cálculo (o la que ya se escogió).
;;; ---------------------------------------------------------------------------
;; ganchos que usa 45_puente.lsp en modo API (en lugar de ventanas y preguntas)
(defun ihs:api-ids (malos l)
  (ihs:api-aviso (strcat (itoa (length malos)) " salida(s) con el texto del plano distinto de su ID: " (ihs:join l "; ")
                         (if (ihs:api-sino (ihs:api-opc "corregir_ids" nil)) " (corregidas con el texto del plano)"
                           " (el cálculo usa el ID)")))
  (if (ihs:api-sino (ihs:api-opc "corregir_ids" nil)) "accion" "seguir"))
(defun ihs:api-tabla-pt (/ p)
  (setq p (ihs:api-opc "tabla_registros" nil))
  (if (and (listp p) (numberp (car p))) (ihs:api-pt p)))

;; renglón del informe «[af] mueble A80B  P = …»: el motor nombra la salida por su handle; se cambia por su ID
(defun ihs:api-nod-id (s / i j h e id)
  (if (and (wcmatch s "`[*`] mueble *") (setq i (vl-string-search "] mueble " s)))
    (progn
      (setq i (+ i 10) j (vl-string-search " " s (1- i)))
      (setq h (if j (substr s i (- j i -1)) ""))
      (if (and (/= h "") (setq e (handent h)) (entget e) (= (ihs:blk-ihs e) "IHS_SAM")
               (setq id (cdr (assoc "ID" (ihs:getatts e)))) (/= id ""))
        (strcat (substr s 1 (1- i)) id (if j (substr s (1+ j)) ""))
        s))
    s))

;; zona del cálculo desde la API: seleccion (handles), zona (nombre), uso (Vivienda/Comercio/Oficinas/Otro),
;; cantidad, dotacion, cisterna. Lo que no venga se toma de lo guardado para esa zona.
(defun ihs:api-zona (/ ss e n zona uso u zl)
  (setq ss (ssadd) n 0)
  (foreach h (ihs:api-opc "seleccion" nil)
    (if (and (= (type h) 'STR) (setq e (ihs:de-handle h))) (progn (ssadd e ss) (setq n (1+ n)))))
  (if (= n 0) (ihs:api-falla "«seleccion» no tiene handles válidos."))
  (setq zona (ihs:api-txt (ihs:api-opc "zona" (ihs:cfg "PZZONA" "Edificio A"))))
  (ihs:setcfg "PZZONA" zona)
  (setq *ihs-pz-sel* ss *ihs-pz-zona* zona)
  (if (ihs:pz-sel-agua ss)
    (progn
      (setq uso (ihs:api-txt (ihs:api-opc "uso" (ihs:cfg (ihs:zona-k "ZUSO" zona) "Vivienda"))))
      (setq u (vl-some '(lambda (x) (if (= (strcase (car x)) (strcase uso)) x)) *ihs-usos*))
      (if (not u) (ihs:api-falla (strcat "Uso «" uso "» no existe: Vivienda, Comercio, Oficinas u Otro.")))
      (ihs:setcfg (ihs:zona-k "ZUSO" zona) (car u))
      (if (ihs:api-opc "cantidad" nil)
        (ihs:setcfg (ihs:zona-k "ZCANT" zona) (ihs:api-num (ihs:api-opc "cantidad" nil) 1.0)))
      (if (ihs:api-opc "dotacion" nil)
        (ihs:setcfg (ihs:zona-k "ZDOT" zona) (ihs:api-num (ihs:api-opc "dotacion" nil) 150.0)))
      (ihs:setcfg (ihs:zona-k "ZCIS" zona)
                  (ihs:api-txt (ihs:api-opc "cisterna" (ihs:cfg (ihs:zona-k "ZCIS" zona) "Cisterna 1"))))
      (setq zl (ihs:cfg "ZONAS" nil))
      (if (not (listp zl)) (setq zl nil))
      (if (not (member (strcase zona) zl)) (ihs:setcfg "ZONAS" (cons (strcase zona) zl)))))
  (ihs:api-aviso (strcat "Zona «" zona "»: " (itoa n) " objeto(s) seleccionado(s).")))

(defun ihs:api-calcular (opts / motor r)
  (setq motor (ihs:motor))
  (if (= motor "")
    (ihs:api-falla "No se encontró ihs_puente.exe (o .py). Ubíquelo una vez con el comando IHSMOTOR."))
  (setq *ihs-api-calc* (if (listp opts) opts nil))
  (setq *ihs-api-calc-res* nil *ihs-api-export* nil *ihs-api-informe* nil)
  (ihs:simb-actualizar)
  (ihs:pz-calcular2 motor)
  (vl-catch-all-apply 'ihs:tv-diam nil)
  (setq r *ihs-api-calc-res*)
  (if (not r)
    (ihs:api-falla (cond (*ihs-api-export*
                          (if (= (car *ihs-api-export*) 0) "No hay tuberías IHS que calcular."
                            "El motor no respondió o regresó un error (vea los avisos y la línea de comandos)."))
                         (T "El cálculo se canceló antes de exportar la red."))))
  (ihs:api-obj
    (append (list (cons "tuberias_exportadas" (car *ihs-api-export*))
                  (cons "simbolos_exportados" (cadr *ihs-api-export*))
                  (cons "fuera_de_marcos" (caddr *ihs-api-export*))
                  (cons "informe" (mapcar 'ihs:api-nod-id *ihs-api-informe*)))
            r)))

(princ)
