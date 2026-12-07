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
