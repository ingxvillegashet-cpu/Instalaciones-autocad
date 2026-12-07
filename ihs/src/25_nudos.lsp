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
