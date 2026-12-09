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
