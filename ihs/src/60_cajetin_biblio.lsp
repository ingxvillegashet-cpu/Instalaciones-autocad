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
