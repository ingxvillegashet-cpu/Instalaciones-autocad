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
