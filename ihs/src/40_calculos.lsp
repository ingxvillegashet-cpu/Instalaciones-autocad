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
