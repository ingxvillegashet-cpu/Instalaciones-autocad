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
