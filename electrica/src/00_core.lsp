;;; ===========================================================================
;;;  IEL - Instalaciones Eléctricas en Baja Tensión (habitacional) para AutoCAD 2017-2027
;;;  Archivo: IEL.lsp  (generado a partir de /src con tools/build.py)
;;;  Comando principal: IEL
;;;  Hermano de IHS: misma estructura (núcleo, datos, símbolos, interfaz) con prefijo iel:
;;; ===========================================================================
(vl-load-com)
(setq *iel-ver* "0.5.1")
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
