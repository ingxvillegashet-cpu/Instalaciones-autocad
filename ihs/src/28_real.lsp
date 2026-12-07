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
