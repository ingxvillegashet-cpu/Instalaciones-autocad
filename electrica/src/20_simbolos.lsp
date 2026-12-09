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
