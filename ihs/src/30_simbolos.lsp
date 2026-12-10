;;; ===========================================================================
;;;  SÍMBOLOS Y BLOQUES (se generan por código, sin archivos externos)
;;;  Geometría en mm de papel; se insertan a escala = factor de escala del dibujo
;;;  Primitivas: (L x1 y1 x2 y2) (C x y r) (CF x y r) (A x y r a1 a2) (P cerrado pts)
;;;              (R x1 y1 x2 y2) (S x1 y1 x2 y2 x3 y3) (T x y h txt) (TL x y h txt)
;;;  Atributos:  (TAG prompt default x y h invisible just)
;;;  Categorías: H hidráulica, S sanitaria, P pluvial, G gas, I contra incendio, X general
;;; ===========================================================================
(setq *ihs-mono* '((-2 -1.2) (2 1.2) (2 -1.2) (-2 1.2)))   ; moño de válvula

(setq *ihs-simbolos*
  (list
   ;; ---------------- HIDRÁULICA
   (list "IHS_VCOMP" "Válvula de compuerta" "H" "V.C." (list (list 'P T *ihs-mono*) '(L 0 0 0 2.2) '(L -1 2.2 1 2.2)) nil)
   (list "IHS_VESF" "Válvula de esfera" "H" "V.E." (list (list 'P T *ihs-mono*) '(CF 0 0 0.8)) nil)
   (list "IHS_VCHK" "Válvula check (retención)" "H" "V.CH." (list (list 'P T *ihs-mono*) '(S -2 -1.2 -2 1.2 0 0)) nil)
   (list "IHS_VGLOB" "Válvula de globo" "H" "V.G." (list (list 'P T *ihs-mono*) '(C 0 0 0.9)) nil)
   (list "IHS_VRP" "Válvula reductora de presión" "H" "V.R.P." (list (list 'P T *ihs-mono*) '(L 0 0 0 2) '(R -1.2 2 1.2 3.6)) nil)
   (list "IHS_VTERM" "Válvula de balanceo del retorno (equilibrado termostático)" "H" "V.T." '((C 0 0 1.6) (T 0 0 1.3 "VT")) nil)
   (list "IHS_VMEZ" "Válvula mezcladora termostática (salida del calentador)" "H" "V.M." '((C 0 0 1.6) (L -1.6 0 1.6 0) (T 0 0.75 1.0 "VM")) nil)
   (list "IHS_VJARD" "Válvula tipo jardín / llave de nariz" "H" "LL.N." '((L -2 0 0 0) (C 0.8 0 0.8) (L 1.6 0 1.6 -1.6)) nil)
   (list "IHS_MED" "Medidor de agua" "H" "M" '((C 0 0 2.2) (T 0 0 2.0 "M")) nil)
   (list "IHS_TOMA" "Toma domiciliaria / presión de suministro" "H" "T.D." '((R -2.5 -2.5 2.5 2.5) (T 0 0 1.8 "TD"))
         '(("PRES" "Presión disponible (m.c.a. o kg/cm2)" "10 m.c.a." 3.2 -0.8 1.4 nil "L")))
   (list "IHS_JA" "Jarro de aire" "H" "J.A." '((L 0 0 0 3) (A 0.8 3 0.8 0 180) (L 1.6 3 1.6 2.4)) nil)
   (list "IHS_SUBE" "Sube tubería (columna)" "H" "S.T." '((C 0 0 1.3) (CF 0 0 0.6))
         '(("NUM" "Clave del montante" "SAF-1" 2.0 -0.8 1.6 nil "L")))
   (list "IHS_BAJA" "Baja tubería (columna)" "H" "B.T." '((C 0 0 1.3) (L -0.92 -0.92 0.92 0.92) (L -0.92 0.92 0.92 -0.92))
         '(("NUM" "Clave del montante" "SAF-1" 2.0 -0.8 1.6 nil "L")))
   (list "IHS_PASA" "Pasa tubería (montante que cruza el nivel, solo dibujo)" "H" "P.T." '((C 0 0 1.3) (L -1.3 0 1.3 0) (L 0 -1.3 0 1.3))
         '(("NUM" "Clave del montante" "SAF-1" 2.0 -0.8 1.6 nil "L")))
   (list "IHS_TAPON" "Tapón capa" "H" "T.C." '((L 0 -1.3 0 1.3) (L 0.5 -1.3 0.5 1.3)) nil)
   (list "IHS_CONEX" "Conexión / derivación (tee)" "H" "" '((CF 0 0 0.5)) nil)
   (list "IHS_TINACO" "Tinaco" "H" "TIN." '((C 0 0 5) (C 0 0 4.4) (T 0 0.9 1.8 "TINACO"))
         '(("CAP" "Capacidad" "1100 L" 0 -1.4 1.6 nil "C")))
   (list "IHS_CIST" "Cisterna" "H" "CIST." '((R -8 -5 8 5) (L -8 -5 8 5) (L -8 5 8 -5) (T 0 6.5 2.0 "CISTERNA"))
         '(("CAP" "Capacidad" "10 m3" 0 -6.8 1.8 nil "C") ("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 0 -9.2 1.6 nil "C")
           ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_BOMBA" "Bomba" "H" "B" '((C 0 0 2.5) (S -1.2 -1.6 -1.2 1.6 2.2 0))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 3.2 -0.8 1.6 nil "L") ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_HIDRO" "Equipo hidroneumático / presurizador" "H" "H.N." '((R -2 -4 2 4) (T 0 0 1.6 "HN"))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 2.8 -0.8 1.6 nil "L") ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_CALENT" "Calentador de agua" "H" "CAL." '((C 0 0 3) (T 0 0 1.8 "CAL"))
         '(("TIPO" "Tipo / modelo" "PASO 16 L/MIN" 3.8 -0.8 1.6 nil "L")
           ("CON" "Conexiones" "E.A.F. / S.A.C." 3.8 1.0 1.3 nil "L")))
   (list "IHS_BOMBAREC" "Bomba de recirculación (retorno de agua caliente)" "H" "B.R." '((C 0 0 1.8) (S -0.9 -1.1 -0.9 1.1 1.5 0))
         '(("TXT" "Texto" "B.R." 2.4 -0.7 1.4 nil "L")))
   (list "IHS_FILTRO" "Filtro" "H" "F" '((R -2 -1.2 2 1.2) (L -2 -1.2 2 1.2)) nil)
   ;; ---------------- SANITARIA
   (list "IHS_COL" "Coladera" "S" "COL." '((C 0 0 1.8) (L -1.8 0 1.8 0) (L 0 -1.8 0 1.8)) nil)
   (list "IHS_BAN" "Bajada de aguas negras" "S" "B.A.N." '((C 0 0 1.5) (CF 0 0 0.5) (TL 2.2 0 1.8 "B.A.N."))
         '(("NUM" "Clave del montante" "BAN-1" 2.2 -3.3 1.6 nil "L")))
   (list "IHS_BAJ" "Bajada de aguas jabonosas" "S" "B.A.J." '((C 0 0 1.5) (L -1.06 -1.06 1.06 1.06) (TL 2.2 0 1.8 "B.A.J."))
         '(("NUM" "Clave del montante" "BAJ-1" 2.2 -3.3 1.6 nil "L")))
   (list "IHS_TV" "Sube tubo de ventilación" "S" "T.V." '((C 0 0 1.2) (T 0 0 1.2 "V") (TL 2 0 1.8 "T.V."))
         '(("DIAM" "Diámetro del tubo de ventilación" "Ø 2\"" 7.0 -0.9 1.8 nil "L")))
   (list "IHS_VAA" "Válvula de admisión de aire (ventilación)" "S" "V.A.A." '((C 0 0 1.5) (S -1 -0.6 1 -0.6 0 0.9) (TL 2.2 0 1.8 "V.A.A.")) nil)
   (list "IHS_CESPOL" "Céspol" "S" "CESP." '((A 0 0 1.2 180 360) (L -1.2 0 -1.2 1.5) (L 1.2 0 1.2 1.5)) nil)
   (list "IHS_CLEANOUT" "Registro de limpieza (clean out)" "S" "R.L." '((R -1.3 -1.3 1.3 1.3) (C 0 0 0.9) (TL 2.0 0 1.8 "R.L.")) nil)
   (list "IHS_TRAMPA" "Trampa de grasas" "S" "T.G." '((R -4 -2.5 4 2.5) (L -1.3 -2.5 -1.3 1.5) (L 1.3 -1.5 1.3 2.5) (T 0 -3.6 1.6 "T.G.")) nil)
   (list "IHS_BIODIG" "Biodigestor / fosa séptica" "S" "B.D." '((C 0 0 4) (C 0 0 3.4) (T 0 0 1.8 "BD")) nil)
   (list "IHS_POZO" "Pozo de visita" "S" "P.V." '((C 0 0 3) (C 0 0 2.2) (T 0 0 1.4 "PV")) nil)
   (list "IHS_CARCAMO" "Cárcamo de bombeo" "S" "C.B." '((R -4 -4 4 4) (C 0 0 2.2) (T 0 0 1.4 "CB"))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 1/2 HP" 0 -5.8 1.6 nil "C") ("HP" "Potencia por bomba" "1/2 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   (list "IHS_VARED" "Descarga a red municipal" "S" "" '((L -4 0 2 0) (S 2 -1 2 1 4 0)) nil)
   ;; ---------------- PLUVIAL
   (list "IHS_BAP" "Bajada de aguas pluviales" "P" "B.A.P." '((C 0 0 1.5) (C 0 0 0.8) (TL 2.2 0 1.8 "B.A.P."))
         '(("NUM" "Clave del montante" "BAP-1" 2.2 -3.3 1.6 nil "L")))
   (list "IHS_COLPL" "Coladera pluvial de azotea" "P" "C.P." '((C 0 0 2) (C 0 0 1.2) (L -1.2 0 1.2 0) (L 0 -1.2 0 1.2)) nil)
   (list "IHS_REJILLA" "Rejilla pluvial (canal)" "P" "REJ." '((R -6 -1.2 6 1.2) (L -4 -1.2 -4 1.2) (L -2 -1.2 -2 1.2) (L 0 -1.2 0 1.2) (L 2 -1.2 2 1.2) (L 4 -1.2 4 1.2)) nil)
   (list "IHS_DESPLU" "Descarga pluvial (a la calle / red pluvial)" "P" "D.P." '((L -4 0 2 0) (S 2 -1 2 1 4 0) (TL 5 0 1.8 "D.P.")) nil)
   (list "IHS_POZOABS" "Pozo de absorción" "P" "P.A." '((C 0 0 3) (L -2.1 -2.1 2.1 2.1) (L -2.1 2.1 2.1 -2.1)) nil)
   (list "IHS_GARGOLA" "Gárgola" "P" "GARG." '((R -1 -0.6 2.5 0.6) (L 2.5 0 3.5 -1)) nil)
   ;; ---------------- GAS
   (list "IHS_TANQUE" "Tanque estacionario Gas L.P." "G" "T.E."
         '((L -6 2.5 6 2.5) (L -6 -2.5 6 -2.5) (A -6 0 2.5 90 270) (A 6 0 2.5 270 90) (T 0 0 1.6 "TANQUE"))
         '(("CAP" "Capacidad" "300 L" 0 -4.2 1.6 nil "C")))
   (list "IHS_CILINDRO" "Cilindro portátil Gas L.P." "G" "CIL." '((C 0 0 2.5) (T 0 0 1.6 "C"))
         '(("CAP" "Capacidad" "30 kg" 3.2 -0.8 1.6 nil "L")))
   (list "IHS_REGUL1" "Regulador 1a etapa (alta presión)" "G" "R1" '((C 0 0 1.8) (T 0 0 1.4 "R1") (TL 2.5 0 1.6 "REG. 1a ETAPA")) nil)
   (list "IHS_REGUL2" "Regulador 2a etapa (baja presión)" "G" "R2" '((C 0 0 1.8) (T 0 0 1.4 "R2") (TL 2.5 0 1.6 "REG. 2a ETAPA")) nil)
   (list "IHS_REGUL12" "Regulador de dos etapas integrado (1a + 2a)" "G" "R1+2" '((R -2.6 -1.8 2.6 1.8) (T 0 0 1.3 "R1+2") (TL 3.2 0 1.6 "REG. DOS ETAPAS")) nil)
   (list "IHS_VGAS" "Válvula de paso de gas" "G" "V.P." (list (list 'P T *ihs-mono*) '(L 0 0 0 2) '(L 0 2 1.6 2)) nil)
   (list "IHS_MEDGAS" "Medidor de gas" "G" "M.G." '((R -2.5 -2.5 2.5 2.5) (T 0 0 1.6 "MG")) nil)
   (list "IHS_MEDGASN" "Medidor de gas por departamento (nicho)" "G" "M." '((R -2.2 -2.2 2.2 2.2) (T 0 0 1.8 "M")) nil)
   (list "IHS_LLENADO" "Toma de llenado" "G" "T.LL." '((C 0 0 2) (T 0 0 1.4 "TL")) nil)
   (list "IHS_MANOM" "Manómetro" "G" "MAN." '((C 0 0 1.6) (L 0 0 1.1 1.1) (L 0 -1.6 0 -3)) nil)
   (list "IHS_APGAS" "Aparato de consumo de gas" "G" "AP."
         '((R -2 -2 2 2) (L -2 -2 2 2))
         '(("APA" "Aparato" "EST" 2.8 0.4 1.8 nil "L") ("CONS" "Consumo m3/h" "0.5578" 2.8 -1.8 1.4 nil "L")
           ("DESC" "Descripción" "Estufa" 0 0 1.0 T "L")))
   ;; ---------------- CONTRA INCENDIO
   (list "IHS_GABCI" "Gabinete contra incendio" "I" "G.C.I." '((R -4 -2 4 2) (T 0 0 1.6 "GCI")) nil)
   (list "IHS_ROC" "Rociador automático" "I" "ROC." '((C 0 0 1) (L -1.8 0 -1 0) (L 1 0 1.8 0) (L 0 1 0 1.8) (L 0 -1 0 -1.8)) nil)
   (list "IHS_SIAMESA" "Toma siamesa" "I" "T.S." '((C -1.2 0 1.2) (C 1.2 0 1.2) (L 0 -1.2 0 -3)) nil)
   (list "IHS_EXT" "Extintor" "I" "EXT." '((C 0 0 2) (T 0 0 1.6 "E")) nil)
   (list "IHS_BOMBACI" "Bomba contra incendio" "I" "B.C.I." '((C 0 0 2.5) (S -1.2 -1.6 -1.2 1.6 2.2 0) (T 0 -3.6 1.4 "BCI"))
         '(("EQUIPO" "Equipo de bombeo" "BOMBA 10 HP" 3.2 -0.8 1.6 nil "L") ("HP" "Potencia por bomba" "10 HP" 0 0 1 T "L")
           ("HSUCC" "Succión: desnivel + pérdidas (m)" "2.0" 0 0 1 T "L") ("NBOMBAS" "Número de bombas" "1" 0 0 1 T "L")
           ("ARREGLO" "Arreglo (0 una, 1 paralelo, 2 serie)" "0" 0 0 1 T "L") ("RESERVA" "Bombas de reserva" "0" 0 0 1 T "L")))
   ;; ---------------- GENERALES
   (list "IHS_SAM" "Salida a mueble (alimentación/desagüe)" "H" "S.A.F."
         '((C 0 0 1.0) (CF 0 0 0.45))
         '(("MUEBLE" "Mueble / ID" "LAV-01" 1.6 0.5 1.6 nil "L") ("SAL" "Salida" "S.A.F. h=0.60m" 1.6 -1.4 1.2 nil "L")
           ("ABR" "Tipo de mueble" "LAV" 0 0 1 T "L") ("ID" "Identificador del mueble" "LAV-01" 0 0 1 T "L")
           ("TIPO" "Salida AF / AC / AFAC / DES" "AF" 0 0 1 T "L")
           ("NOMBRE" "Nombre" "Lavabo" 0 0 1 T "L") ("UMAF" "UM agua fría" "0.75" 0 0 1 T "L")
           ("UMAC" "UM agua caliente" "0.75" 0 0 1 T "L") ("UMT" "UM total" "1" 0 0 1 T "L")
           ("FLUX" "Fluxómetro" "NO" 0 0 1 T "L") ("UD" "Unidades de descarga" "1" 0 0 1 T "L")
           ("DDES" "Diámetro desagüe mm" "38" 0 0 1 T "L") ("H" "Altura salida m" "0.60" 0 0 1 T "L")))
   (list "IHS_FLECHA" "Sentido del flujo" "X" "" '((S 1.25 0 -1.25 0.75 -1.25 -0.75)) nil)
   (list "IHS_PUNTO" "Punto de nivel" "X" "" '((CF 0 0 0.35)) nil)
   (list "IHS_NIV" "Nivel en planta" "X" "N"
         '((C 0 0 1.2) (L -1.8 0 1.8 0) (L 0 -1.8 0 1.8) (S 0 0 1.2 0 0 1.2) (S 0 0 -1.2 0 0 -1.2))
         '(("NIV" "Nivel" "N.P.T. +0.00" 2.2 0.4 1.8 nil "L")))
   (list "IHS_NIVC" "Nivel en corte / alzado" "X" "N"
         '((P T ((0 0) (-1 1.6) (1 1.6))) (L -1.5 0 7 0))
         '(("NIV" "Nivel" "N.P.T. +0.00" 1.6 0.6 1.8 nil "L")))
   (list "IHS_NORTE" "Norte" "X" "N" '((C 0 0 5) (S 0 5 -1.8 -3 1.8 -3) (T 0 7.2 2.5 "N")) nil)))

(setq *ihs-cat*
  '(("H" "Hidráulica" "IH-SIMB") ("S" "Sanitaria" "IS-SIMB") ("P" "Pluvial" "IP-SIMB")
    ("G" "Gas" "IG-SIMB") ("I" "Contra incendio" "IH-PCI-SIMB") ("X" "Generales" "I-ANOTA")))

(defun ihs:simb (n) (assoc n *ihs-simbolos*))
(defun ihs:simb-capa (n / s)
  (setq s (ihs:simb n))
  (ihs:capa-extra (cond ((member n '("IHS_BOMBAREC" "IHS_VTERM" "IHS_VMEZ")) "IH-SIMB-AC")
                        (s (caddr (assoc (caddr s) *ihs-cat*)))
                        (T "I-ANOTA"))))

;;; ---------------------------------------------------------------------------
;;;  Construcción de bloques
;;; ---------------------------------------------------------------------------
(defun ihs:p (x y) (list (float x) (float y) 0.0))
(defun ihs:d2r (a) (* pi (/ a 180.0)))

(defun ihs:blk-ent (g / k)
  (setq k (car g))
  (cond
    ((= k 'L) (entmake (list '(0 . "LINE") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 11 (ihs:p (nth 3 g) (nth 4 g))))))
    ((= k 'C) (entmake (list '(0 . "CIRCLE") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g))))))
    ((= k 'CF)
     (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                    '(90 . 2) '(70 . 1) (cons 43 (float (nth 3 g)))
                    (list 10 (- (nth 1 g) (/ (nth 3 g) 2.0)) (float (nth 2 g))) '(42 . 1.0)
                    (list 10 (+ (nth 1 g) (/ (nth 3 g) 2.0)) (float (nth 2 g))) '(42 . 1.0))))
    ((= k 'A) (entmake (list '(0 . "ARC") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g)))
                             (cons 50 (ihs:d2r (nth 4 g))) (cons 51 (ihs:d2r (nth 5 g))))))
    ((= k 'P)
     (entmake (append (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") '(8 . "0") '(100 . "AcDbPolyline")
                            (cons 90 (length (nth 2 g))) (cons 70 (if (nth 1 g) 1 0)) '(43 . 0.0))
                      (mapcar '(lambda (p) (list 10 (float (car p)) (float (cadr p)))) (nth 2 g)))))
    ((= k 'R) (ihs:blk-ent (list 'P T (list (list (nth 1 g) (nth 2 g)) (list (nth 3 g) (nth 2 g))
                                            (list (nth 3 g) (nth 4 g)) (list (nth 1 g) (nth 4 g))))))
    ((= k 'S) (entmake (list '(0 . "SOLID") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g)))
                             (cons 11 (ihs:p (nth 3 g) (nth 4 g))) (cons 12 (ihs:p (nth 5 g) (nth 6 g)))
                             (cons 13 (ihs:p (nth 5 g) (nth 6 g))))))
    ((member k '(T TL))
     (entmake (list '(0 . "TEXT") '(8 . "0") (cons 10 (ihs:p (nth 1 g) (nth 2 g))) (cons 40 (float (nth 3 g)))
                    (cons 1 (nth 4 g)) '(7 . "IHS_TXT") (cons 72 (if (= k 'T) 1 0)) '(73 . 2)
                    (cons 11 (ihs:p (nth 1 g) (nth 2 g))))))))

(defun ihs:blk-att (a / p)
  (setq p (ihs:p (nth 3 a) (nth 4 a)))
  (entmake (append
             (list '(0 . "ATTDEF") '(8 . "0") (cons 10 p) (cons 40 (float (nth 5 a)))
                   (cons 1 (nth 2 a)) (cons 3 (nth 1 a)) (cons 2 (nth 0 a))
                   (cons 70 (if (nth 6 a) 1 0)) '(7 . "IHS_TXT"))
             (if (= (nth 7 a) "C") (list '(72 . 1) '(74 . 2) (cons 11 p)) '()))))

(defun ihs:mkblock (name geom atts)
  (ihs:estilos)
  (entmake (list '(0 . "BLOCK") (cons 2 name) (cons 70 (if atts 2 0)) '(10 0.0 0.0 0.0)))
  (foreach g geom (ihs:blk-ent g))
  (foreach a atts (ihs:blk-att a))
  (entmake '((0 . "ENDBLK")))
  name)

;; etiquetas (tags) de atributos de una definición de bloque
(defun ihs:blk-tags (name / e r)
  (setq e (tblobjname "BLOCK" name))
  (while (setq e (entnext e))
    (if (= (cdr (assoc 0 (entget e))) "ATTDEF") (setq r (cons (strcase (cdr (assoc 2 (entget e)))) r))))
  r)
;; ¿algún atributo de la definición está en otro lugar que el de la versión actual?
(defun ihs:blk-att-movido (name atts / e d a r)
  (setq e (tblobjname "BLOCK" name))
  (while (setq e (entnext e))
    (setq d (entget e))
    (if (and (= (cdr (assoc 0 d)) "ATTDEF")
             (setq a (assoc (strcase (cdr (assoc 2 d))) (mapcar '(lambda (x) (cons (strcase (car x)) (cdr x))) atts)))
             (/= (nth 7 a) "C")
             (> (distance (ihs:2d (cdr (assoc 10 d))) (list (float (nth 3 a)) (float (nth 4 a)))) 0.05))
      (setq r T)))
  r)
;; como ihs:defblk, pero redefine un bloque IHS viejo al que le faltan atributos de la versión actual
;; símbolos ya puestos de versiones anteriores: se ponen al día (letras V.A.A., R.L., reguladores; Ø del T.V.)
(defun ihs:simb-actualizar ()
  (foreach n '("IHS_VAA" "IHS_CLEANOUT" "IHS_REGUL1" "IHS_REGUL2" "IHS_REGUL12" "IHS_TV")
    (if (tblsearch "BLOCK" n) (vl-catch-all-apply 'ihs:defblk-act (list n)))))
;; T.V.: el diámetro del tubo de ventilación que llega al símbolo pasa a su atributo DIAM
(defun ihs:tv-diam (/ ss i e p tubos d n q k)
  (setq n 0 tubos nil)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (ihs:getdata e))
      (if (and d (= (car d) "VEN"))
        (setq tubos (cons (list (ihs:2d (vlax-curve-getstartpoint e)) (ihs:2d (vlax-curve-getendpoint e)) (nth 2 d)) tubos)))))
  (if (and tubos (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (66 . 1)))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (and (= (ihs:blk-ihs e) "IHS_TV") (assoc "DIAM" (ihs:getatts e)))
        (progn
          (setq p (ihs:2d (cdr (assoc 10 (entget e)))) k nil)
          (foreach t1 tubos
            (if (or (< (distance p (car t1)) (* 1.5 (ihs:tol-nudo))) (< (distance p (cadr t1)) (* 1.5 (ihs:tol-nudo))))
              (setq k (caddr t1))))
          (if (and k (setq q (ihs:pulg k)))
            (progn (ihs:setatts e (list (cons "DIAM" (strcat "Ø " q "\"")))) (setq n (1+ n))))))))
  n)
;; textos fijos (no atributos) de la definición del bloque
(defun ihs:blk-textos (name / b r)
  (if (setq b (vl-catch-all-apply 'vla-item (list (vla-get-blocks (ihs:doc)) name)))
    (if (not (vl-catch-all-error-p b))
      (vlax-for o b
        (if (= (vla-get-objectname o) "AcDbText") (setq r (cons (vla-get-textstring o) r))))))
  r)
(defun ihs:defblk-act (name / s tags txts)
  ;; símbolo al que esta versión le agregó letras (V.A.A., R.L., reguladores): se redefine y los ya puestos cambian
  (if (and (tblsearch "BLOCK" name) (setq s (ihs:simb name)) (not (ihs:bib-equivalente name)))
    (progn
      (setq txts (ihs:blk-textos name))
      (if (vl-some '(lambda (q) (and (= (car q) 'TL) (not (member (last q) txts)))) (nth 4 s))
        (progn
          (ihs:mkblock name (nth 4 s) (nth 5 s))
          (if (nth 5 s) (progn (vl-catch-all-apply 'vl-cmdf (list "_.ATTSYNC" "_N" name)) (ihs:cmd-fin)))))))
  (if (and (tblsearch "BLOCK" name) (setq s (ihs:simb name)) (nth 5 s))
    (progn
      (setq tags (ihs:blk-tags name))
      ;; también si un atributo cambió de lugar en esta versión (p. ej. la clave de B.A.N. encimada)
      (if (or (vl-some '(lambda (a) (not (member (strcase (car a)) tags))) (nth 5 s))
              (ihs:blk-att-movido name (nth 5 s)))
        (progn
          (ihs:mkblock name (nth 4 s) (nth 5 s))
          ;; los bloques ya insertados reciben los atributos nuevos (conservan sus valores)
          (vl-catch-all-apply 'vl-cmdf (list "_.ATTSYNC" "_N" name))
          (ihs:cmd-fin)))))
  (ihs:defblk name))

(defun ihs:defblk (name / s)
  (cond
    ((tblsearch "BLOCK" name) name)
    ((setq s (ihs:simb name)) (ihs:mkblock name (nth 4 s) (nth 5 s)))
    ((wcmatch name "IHS_REG*") (ihs:blk-registro name))
    (T nil)))

;;; capa bloqueada: no deja escribir atributos ni datos (los símbolos salían con LAV-01 por omisión)
(defun ihs:capa-lock-p (lay / o)
  (setq o (vl-catch-all-apply 'vla-item (list (vla-get-layers (ihs:doc)) lay)))
  (and (not (vl-catch-all-error-p o)) (= (vla-get-lock o) :vlax-true) o))
(defun ihs:capa-desbloquear (lay / o)
  (if (setq o (ihs:capa-lock-p lay))
    (progn
      (vla-put-lock o :vlax-false)
      (princ (strcat "
La capa " lay " estaba bloqueada y no dejaba poner los datos del símbolo: se desbloqueó."))
      T)))

;;; Atributos
(defun ihs:setatts (obj alist / v e a ed)
  (if (= (type obj) 'ENAME) (setq obj (vlax-ename->vla-object obj)))
  (ihs:capa-desbloquear (vla-get-layer obj))
  (if (setq v (cdr (assoc "_BOM" alist))) (ihs:bom-put (vlax-vla-object->ename obj) v))
  (if (= (vla-get-hasattributes obj) :vlax-true)
    (foreach a (vlax-invoke obj 'GetAttributes)
      (if (setq v (assoc (strcase (vla-get-tagstring a)) alist))
        (vl-catch-all-apply 'vla-put-textstring (list a (cdr v))))))
  ;; respaldo: si algún atributo no tomó su valor (p. ej. insertado con -INSERT anotativo), se escribe con entmod
  (setq e (entnext (vlax-vla-object->ename obj)))
  (while (and e (= (cdr (assoc 0 (setq ed (entget e)))) "ATTRIB"))
    (if (and (setq v (assoc (strcase (cdr (assoc 2 ed))) alist)) (/= (cdr (assoc 1 ed)) (cdr v)))
      (progn (entmod (subst (cons 1 (cdr v)) (assoc 1 ed) ed)) (entupd e)))
    (setq e (entnext e))))
(defun ihs:getatts (obj)
  (if (= (type obj) 'ENAME) (setq obj (vlax-ename->vla-object obj)))
  (if (= (vla-get-hasattributes obj) :vlax-true)
    (mapcar '(lambda (a) (cons (strcase (vla-get-tagstring a)) (vla-get-textstring a)))
            (vlax-invoke obj 'GetAttributes))))

;; ¿la definición del bloque es anotativa?
(defun ihs:blk-def-anot (name / b br)
  (and (setq b (tblobjname "BLOCK" name)) (setq br (cdr (assoc 330 (entget b))))
       (assoc -3 (entget br '("AcadAnnotative")))))

;;; Inserta un bloque (usa la equivalencia a la biblioteca del usuario si existe)
(defun ihs:insertar (name p ang sc lay atts / real obj e0 r)
  (setq real (ihs:bib-equivalente name))
  (if (not (and real (tblsearch "BLOCK" real))) (setq real nil))
  (if (not real) (ihs:defblk-act name))
  ;; anotativo: solo símbolos a escala de papel, en capas IHS del espacio modelo (no registros)
  ;; los bloques con datos (salidas a mueble, bombas, montantes) van siempre con inserto normal: en AutoCAD 2027
  ;; el -INSERT anotativo dejaba una copia en capa 0 con los valores por omisión (LAV-01)
  ;; si la definición del bloque ya es anotativa, AutoCAD multiplica la escala por la de anotación:
  ;; se inserta a escala 1 (su geometría está en mm de papel), como lo hace el -INSERT anotativo
  (if (and atts (equal sc (ihs:fe) 1e-9) (ihs:blk-def-anot (if real real name)))
    (setq sc 1.0))
  (if (and (ihs:anot-en lay) (equal sc (ihs:fe) 1e-9) (not (wcmatch name "IHS_REG*")) (not atts))
    (progn
      (setq e0 (entlast))
      (setq r (vl-catch-all-apply 'ihs:insertar-anot (list (if real real name) (ihs:3d p) ang)))
      (cond
        ((vl-catch-all-error-p r)
         ;; si el inserto anotativo falla, se borra lo que haya quedado y se inserta normal
         (princ (strcat "\nAviso: el inserto anotativo falló (" (vl-catch-all-error-message r)
                        "); se inserta como bloque normal."))
         (if (and (entlast) (not (eq (entlast) e0)) (= (cdr (assoc 0 (entget (entlast)))) "INSERT"))
           (entdel (entlast))))
        ((= (type r) 'VLA-OBJECT) (setq obj r)))))
  (if (not obj)
    (setq obj (vla-insertblock (ihs:space) (vlax-3d-point (ihs:3d p)) (if real real name)
                               sc sc sc ang)))
  (ihs:capa-desbloquear lay)
  (setq r (vl-catch-all-apply 'vla-put-layer (list obj lay)))
  (if (vl-catch-all-error-p r)
    (princ (strcat "\nAviso: no se pudo poner la capa " lay ": " (vl-catch-all-error-message r))))
  (if atts
    (progn
      (setq r (vl-catch-all-apply 'ihs:setatts (list obj atts)))
      (if (vl-catch-all-error-p r)
        (princ (strcat "\nAviso: no se pudieron escribir los datos de la salida: " (vl-catch-all-error-message r))))))
  (if real
    (progn
      (if (not (tblsearch "APPID" "IHS_SIMB")) (regapp "IHS_SIMB"))
      (entmod (append (entget (vlax-vla-object->ename obj))
                      (list (list -3 (list "IHS_SIMB" (cons 1000 name))))))))
  (vlax-vla-object->ename obj))

;; nombre IHS de un bloque insertado (aunque sea un bloque equivalente del usuario)
(defun ihs:blk-ihs (e / x)
  (setq x (cdr (assoc "IHS_SIMB" (cdr (assoc -3 (entget e '("IHS_SIMB")))))))
  (if x (cdr (assoc 1000 x)) (strcase (cdr (assoc 2 (entget e))))))

;;; ---------------------------------------------------------------------------
;;;  Comando IHSSIMB - insertar símbolos
;;; ---------------------------------------------------------------------------
(defun ihs:pedir-rot (p / a s)
  (initget "Alinear")
  (setq a (getangle p "\nRotación <0> o [Alinear a tubería]: "))
  (cond
    ((= a "Alinear")
     (if (setq s (entsel "\nSeleccione la tubería: "))
       (ihs:angat (car s) (ihs:w p))
       0.0))
    ((numberp a) (+ a (angle '(0 0 0) (getvar "UCSXDIR"))))
    (T (angle '(0 0 0) (getvar "UCSXDIR")))))

;;; montantes (subidas y bajadas): la clave une los niveles en el cálculo (SAF-1 en PB con SAF-1 en N1)
(setq *ihs-bloques-col* '("IHS_SUBE" "IHS_BAJA" "IHS_PASA" "IHS_BAN" "IHS_BAJ" "IHS_BAP"))
(defun ihs:pedir-montante (n / k d v)
  (setq k (strcat "MONT_" n)
        d (ihs:cfg k (cdr (assoc n '(("IHS_BAN" . "BAN-1") ("IHS_BAJ" . "BAJ-1") ("IHS_BAP" . "BAP-1"))))))
  (if (not d) (setq d (ihs:cfg "MONT_IHS_SUBE" "SAF-1")))
  (setq v (strcase (vl-string-trim " " (getstring (strcat "\nClave del montante (SAF-1, SAC-1, SG-1, BAN-1...); + = siguiente ("
                                                         (ihs:clave-sig d) ") <" d ">: ")))))
  (cond ((= v "") (setq v d)) ((= v "+") (setq v (ihs:clave-sig d))))
  (foreach b (if (member n '("IHS_SUBE" "IHS_BAJA" "IHS_PASA")) '("IHS_SUBE" "IHS_BAJA" "IHS_PASA") (list n))
    (ihs:setcfg (strcat "MONT_" b) v))
  v)

(defun c:IHSSIMB (/ n s p ang atts v k e)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq n (ihs:dlg-simb))
  ;; el calentador para el cálculo es la salida a mueble (lleva ID, clave del departamento, altura y capacidad)
  (if (= n "IHS_CALENT")
    (progn
      (initget "Mueble Simbolo")
      (setq k (getkword "\nCalentador [Mueble con ID, clave, altura y capacidad (para el cálculo)/Simbolo solo de dibujo] <Mueble>: "))
      (if (/= k "Simbolo")
        (progn (ihs:mueble-ins (ihs:mueble-abr "CAL")) (setq n nil)))))
  (if n
    (progn
      (setq s (ihs:simb n))
      (princ (strcat "\nInsertando: " (cadr s)))
      (while (setq p (getpoint "\nPunto de inserción <salir>: "))
        (setq ang (ihs:pedir-rot p))
        (setq atts (if (member n *ihs-bloques-bomba*) (ihs:pedir-bombeo n nil) '()))
        (if (member n *ihs-bloques-col*) (setq atts (list (cons "NUM" (ihs:pedir-montante n)))))
        (foreach a (nth 5 s)
          (if (and (not (nth 6 a)) (not (member (car a) *ihs-tags-bomba*)) (/= (car a) "NUM"))
            (progn
              (setq v (getstring T (strcat "\n" (nth 1 a) " <" (ihs:cfg (strcat "ATT_" n "_" (car a)) (nth 2 a)) ">: ")))
              (if (= v "") (setq v (ihs:cfg (strcat "ATT_" n "_" (car a)) (nth 2 a))))
              ;; presión de la toma: un número solo se toma en m.c.a.
              (if (and (= (car a) "PRES") (not (wcmatch (strcase v) "*[A-Z]*")))
                (setq v (strcat v " m.c.a.")))
              (ihs:setcfg (strcat "ATT_" n "_" (car a)) v)
              (setq atts (cons (cons (car a) v) atts)))))
        (ihs:attr-legible (setq e (ihs:insertar n (ihs:w p) ang (ihs:fe) (ihs:simb-capa n) atts)))
        ;; coladera pluvial: área que capta, para el cálculo
        (if (member n *ihs-captan*) (ihs:area-put e (ihs:pedir-area)))
        ;; válvula: ¿va en vertical? (IHSREAL la dibuja vista desde arriba)
        (if (member n *ihs-real-valv*) (ihs:vvert-put e (ihs:pedir-vvert))))))
  (ihs:end))

;; atributos visibles que quedaron de cabeza (símbolo girado entre 90° y 270°): se giran 180° en su lugar,
;; sin cambiar la flecha ni la geometría del símbolo
(defun ihs:attr-legible (e / o a r c1 c2 mn mx)
  (if (and e (setq o (vlax-ename->vla-object e)) (= (vla-get-hasattributes o) :vlax-true))
    (foreach a (vlax-invoke o 'GetAttributes)
      (setq r (rem (+ (vla-get-rotation a) (* 4 pi)) (* 2 pi)))
      (if (and (= (vla-get-invisible a) :vlax-false) (/= (vla-get-textstring a) "")
               (> r (+ (/ pi 2) 1e-6)) (<= r (+ (* 1.5 pi) 1e-6)))
        (progn
          (vla-getboundingbox a 'mn 'mx)
          (setq c1 (ihs:mid (vlax-safearray->list mn) (vlax-safearray->list mx)))
          (vla-put-rotation a (+ r pi))
          (vla-getboundingbox a 'mn 'mx)
          (setq c2 (ihs:mid (vlax-safearray->list mn) (vlax-safearray->list mx)))
          (vla-move a (vlax-3d-point c2) (vlax-3d-point c1))))))
  e)

;;; ---------------------------------------------------------------------------
;;;  EQUIPOS DE BOMBEO: potencia, número de bombas, arreglo y reserva
;;;  El atributo visible EQUIPO dice, por ejemplo: 2 BOMBAS 3/4 HP EN PARALELO + 1 DE RESERVA
;;; ---------------------------------------------------------------------------
(setq *ihs-bloques-bomba* '("IHS_BOMBA" "IHS_HIDRO" "IHS_CIST" "IHS_CARCAMO" "IHS_BOMBACI"))
(setq *ihs-tags-bomba* '("EQUIPO" "HP" "HSUCC" "NBOMBAS" "ARREGLO" "RESERVA"))

;; "3/4" -> "3/4 HP"
(defun ihs:hp-txt (s)
  (setq s (strcase (vl-string-trim " " s)))
  (if (or (= s "") (wcmatch s "*HP*,*KW*")) s (strcat s " HP")))

(defun ihs:equipo-txt (hp nb arr res)
  (strcat (if (> nb 1)
            (strcat (itoa nb) " BOMBAS " hp (if (= arr 2) " EN SERIE" " EN PARALELO"))
            (strcat "BOMBA " hp))
          (if (> res 0) (strcat " + " (itoa res) " DE RESERVA") "")))

;; valor actual: del bloque (def), si no lo último capturado, si no el de fábrica
(defun ihs:bdef (n def tag d / v)
  (setq v (cdr (assoc tag def)))
  (if (and v (/= v "")) v (ihs:cfg (strcat "ATT_" n "_" tag) d)))

;; datos de control y tipo de la bomba (XDATA IHS_BOM): «CTRL=VV;PAJ=30;TIPO=SUM;FASES=1;AGUA=NEGRAS;SAR=250»
(defun ihs:bom-put (e s)
  (if (not (tblsearch "APPID" "IHS_BOM")) (regapp "IHS_BOM"))
  (if (and e s)
    (entmod (append (entget e) (list (list -3 (list "IHS_BOM" (cons 1000 s))))))))
(defun ihs:bom-get (e / x)
  (setq x (cdr (assoc "IHS_BOM" (cdr (assoc -3 (entget e '("IHS_BOM")))))))
  (if x (cdr (assoc 1000 x))))
;; valor de una clave del texto IHS_BOM, o d
(defun ihs:bom-val (s k d / r)
  (foreach x (ihs:str2lst (cond (s) ("")) ";")
    (if (= (strcase (car (ihs:str2lst x "="))) k)
      (setq r (cadr (ihs:str2lst x "=")))))
  (if (and r (/= r "")) r d))
;; cambia (o agrega) una clave del texto IHS_BOM
(defun ihs:bom-cambiar (s k v / l r hay)
  (foreach x (ihs:str2lst (cond (s) ("")) ";")
    (if (/= x "")
      (if (= (strcase (car (ihs:str2lst x "="))) k)
        (setq r (cons (strcat k "=" v) r) hay T)
        (setq r (cons x r)))))
  (if (not hay) (setq r (cons (strcat k "=" v) r)))
  (ihs:join (reverse r) ";"))
;; «NEGRAS» -> «Negras»
(defun ihs:cap1 (s) (if (> (strlen s) 0) (strcat (substr s 1 1) (strcase (substr s 2) T)) s))
;; texto que se agrega al rótulo del equipo según el control
(defun ihs:bom-txt (s / c)
  (setq c (ihs:bom-val s "CTRL" "AP"))
  (strcat (cond ((= c "VV") " · PRESION CONSTANTE (VARIADOR)")
                ((= c "EASY") " · CONTROL ELECTRONICO")
                (T ""))
          (if (= (ihs:bom-val s "TIPO" "SUP") "SUM") " · SUMERGIBLE" "")
          (if (/= (ihs:bom-val s "SAR" "0") "0") (strcat " · ESTACION SAR " (ihs:bom-val s "SAR" "")) "")))

;; control, tipo y fases (bombas de agua potable) o agua y estación prefabricada (cárcamo)
(defun ihs:pedir-bom (n def / d k c paj ti fa ag sr sel)
  (setq d (cond ((cdr (assoc "_BOM" def))) ((ihs:cfg (strcat "BOM_" n) nil)) ("")))
  (cond
    ((= n "IHS_CARCAMO")
     (setq ag (ihs:bom-val d "AGUA" "NEGRAS"))
     (initget "Negras Grises Claras Trituradora")
     (setq k (getkword (strcat "\nAgua que recibe [Negras (con WC)/Grises/Claras (pluvial, achique)/Trituradora (WC, impulsión delgada)] <"
                               (ihs:cap1 ag) ">: ")))
     (if k (setq ag (strcase k)))
     (setq sr (ihs:bom-val d "SAR" "0"))
     (initget "Obra SAR40 SAR250 SAR550")
     (setq k (getkword (strcat "\nCárcamo [Obra (concreto o block)/SAR40/SAR250/SAR550 (estación prefabricada Pedrollo)] <"
                               (if (= sr "0") "Obra" (strcat "SAR" sr)) ">: ")))
     (if k (setq sr (if (= k "Obra") "0" (substr k 4))))
     ;; se conservan las demás claves (ROT del rótulo MText, SEL de la bomba escogida)
     (setq d (ihs:bom-cambiar (ihs:bom-cambiar d "AGUA" ag) "SAR" sr)))
    ((member n '("IHS_BOMBA" "IHS_HIDRO" "IHS_CIST"))
     (setq c (ihs:bom-val d "CTRL" "AP"))
     (initget "Hidroneumatico Easy Variador")
     (setq k (getkword (strcat "\nControl [Hidroneumatico (presóstato y tanque)/Easy (control electrónico de presión)/Variador (presión constante)] <"
                               (cond ((= c "VV") "Variador") ((= c "EASY") "Easy") (T "Hidroneumatico")) ">: ")))
     (if k (setq c (cond ((= k "Variador") "VV") ((= k "Easy") "EASY") (T "AP"))))
     (setq paj (ihs:bom-val d "PAJ" "0"))
     (if (= c "VV")
       (progn
         (setq k (getreal (strcat "\nPresión de ajuste en la descarga, m.c.a. (0 = la que pide el cálculo) <" paj ">: ")))
         (if k (setq paj (rtos k 2 1)))))
     (setq ti (ihs:bom-val d "TIPO" "SUP"))
     (initget "SUPerficie SUMergible")
     (setq k (getkword (strcat "\nBomba [SUPerficie/SUMergible (pozo o cisterna)] <" (if (= ti "SUM") "SUMergible" "SUPerficie") ">: ")))
     (if k (setq ti (if (= (strcase k) "SUMERGIBLE") "SUM" "SUP")))
     (setq fa (ihs:bom-val d "FASES" "0"))
     (initget "Cualquiera Monofasica")
     (setq k (getkword (strcat "\nAlimentación [Cualquiera/Monofasica (solo bombas de 1 fase)] <" (if (= fa "1") "Monofasica" "Cualquiera") ">: ")))
     (if k (setq fa (if (= k "Monofasica") "1" "0")))
     (setq d (ihs:bom-cambiar (ihs:bom-cambiar (ihs:bom-cambiar (ihs:bom-cambiar d "CTRL" c) "PAJ" paj) "TIPO" ti) "FASES" fa))
     ;; bomba del proyecto: la que se escoja de la lista al calcular, o un modelo específico (el cliente la pide)
     (setq sel (ihs:bom-val d "SEL" nil))
     (setq k (getstring T (strcat "\nBomba del proyecto: escriba el modelo (p. ej. ESYBOX, CP 620) o L = escoger de la lista al calcular <"
                                  (if sel sel "L") ">: ")))
     (setq k (vl-string-trim " " k))
     (cond ((= k "") nil)
           ((member (strcase k) '("L" "LISTA")) (setq d (ihs:bom-cambiar d "SEL" "")))
           (T (setq d (ihs:bom-cambiar d "SEL" (strcase k)))
              (princ (strcat "\nAl calcular se usará la " (strcase k) " aunque no sea de las más ajustadas (si no cumple, se avisa)."))))))
  ;; para la siguiente bomba se recuerdan los datos, no el rótulo ni el modelo
  (if (/= d "") (ihs:setcfg (strcat "BOM_" n) (ihs:bom-cambiar (ihs:bom-cambiar d "ROT" "") "SEL" "")))
  d)

;; pregunta los datos de bombeo y devuelve los atributos (TAG . valor); ("_BOM" . texto) va a XDATA IHS_BOM
(defun ihs:pedir-bombeo (n def / hp nb arr res hs v k bom)
  (setq hp (ihs:bdef n def "HP" (if (= n "IHS_BOMBACI") "10 HP" "1/2 HP")))
  (setq v (getstring T (strcat "\nPotencia de cada bomba <" hp ">: ")))
  (setq hp (ihs:hp-txt (if (= v "") hp v)))
  (initget 6)
  (setq nb (getint (strcat "\nNúmero de bombas en operación <" (ihs:bdef n def "NBOMBAS" "1") ">: ")))
  (if (not nb) (setq nb (max 1 (atoi (ihs:bdef n def "NBOMBAS" "1")))))
  (setq arr 0)
  (if (> nb 1)
    (progn
      (initget "Paralelo Serie")
      (setq k (getkword (strcat "\nArreglo de las bombas [Paralelo/Serie] <"
                                (if (= (ihs:bdef n def "ARREGLO" "1") "2") "Serie" "Paralelo") ">: ")))
      (if (not k) (setq k (if (= (ihs:bdef n def "ARREGLO" "1") "2") "Serie" "Paralelo")))
      (setq arr (if (= k "Serie") 2 1))))
  (initget 4)
  (setq res (getint (strcat "\nBombas de reserva <" (ihs:bdef n def "RESERVA" "0") ">: ")))
  (if (not res) (setq res (atoi (ihs:bdef n def "RESERVA" "0"))))
  (setq hs (getreal (strcat "\nSucción: desnivel + pérdidas en m (en pozo, incluya el nivel dinámico) <"
                            (ihs:bdef n def "HSUCC" "2.0") ">: ")))
  (if (not hs) (setq hs (atof (ihs:bdef n def "HSUCC" "2.0"))))
  (setq bom (ihs:pedir-bom n def))
  (setq v (list (cons "HP" hp) (cons "NBOMBAS" (itoa nb)) (cons "ARREGLO" (itoa arr))
                (cons "RESERVA" (itoa res)) (cons "HSUCC" (rtos hs 2 2))))
  (foreach x v (ihs:setcfg (strcat "ATT_" n "_" (car x)) (cdr x)))
  (append (list (cons "EQUIPO" (ihs:equipo-txt hp nb arr res))) v
          (if (/= bom "") (list (cons "_BOM" bom)))))

;;; IHSBOMBA - cambia los datos de bombeo de un símbolo ya insertado
(defun c:IHSBOMBA (/ s e n o)
  (ihs:start '())
  (while (setq s (entsel "\nSeleccione bomba, hidroneumático, cisterna, cárcamo o bomba contra incendio <salir>: "))
    (setq e (car s) n (ihs:blk-ihs e))
    (if (member n *ihs-bloques-bomba*)
      (progn
        (if (and (not (assoc "EQUIPO" (ihs:getatts e))) (= (strcase (cdr (assoc 2 (entget e)))) n))
          (ihs:defblk-act n))
        (setq o (vlax-ename->vla-object e))
        (ihs:setatts o (ihs:pedir-bombeo n (append (ihs:getatts e) (list (cons "_BOM" (ihs:bom-get e))))))
        (princ (strcat "\n" (cond ((cdr (assoc "EQUIPO" (ihs:getatts e))))
                                   ("Su bloque no tiene el atributo EQUIPO: los datos quedaron para el cálculo.")))))
      (princ "\nEse símbolo no es un equipo de bombeo IHS.")))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSMUEBLE - salida a mueble con unidades mueble / descarga
;;; ---------------------------------------------------------------------------
(setq *ihs-mueble-h*
  '(("WC" . "0.20") ("WCF" . "0.60") ("LAV" . "0.60") ("REG" . "1.15") ("TINA" . "0.70")
    ("FR" . "0.60") ("LDO" . "0.95") ("LVA" . "1.15") ("LVV" . "0.60") ("MGF" . "1.20")
    ("MG" . "1.20") ("BEB" . "0.80") ("VER" . "0.60") ("LLN" . "0.60") ("COL" . "0.00") ("CAL" . "1.10")
    ("TEQ" . "0.30")))

;; atributos de una salida. tipo: "AF" "AC" "AFAC" "DES"; id: "LAV-01"
(defun ihs:mueble-atts (m h tipo id / pub um af ac)
  (setq pub (= (ihs:cfg "UMC" "PRIV") "PUB"))
  (setq um (if pub (nth 3 m) (nth 2 m)))
  (if (nth 4 m)
    (setq af (* 0.75 um) ac (* 0.75 um))
    (setq af um ac 0.0))
  (list (cons "MUEBLE" id)
        (cons "SAL" (cond ((= (nth 1 m) "CAL") (strcat "E.A.F./S.A.C. h=" h "m"))
                          ((= tipo "DES") (if (> (nth 7 m) 0) (strcat "DESC. " (ihs:dtxt (itoa (nth 7 m)) "PVC")) "DESC."))
                          ((= tipo "AC") (strcat "S.A.C. h=" h "m"))
                          ((= tipo "AFAC") (strcat "S.A.F./S.A.C. h=" h "m"))
                          (T (strcat "S.A.F. h=" h "m"))))
        (cons "ABR" (nth 1 m)) (cons "ID" id) (cons "TIPO" tipo)
        (cons "NOMBRE" (nth 0 m)) (cons "UMAF" (rtos af 2 2)) (cons "UMAC" (rtos ac 2 2))
        (cons "UMT" (rtos um 2 2)) (cons "FLUX" (if (nth 5 m) "SI" "NO"))
        (cons "UD" (itoa (nth 6 m))) (cons "DDES" (itoa (nth 7 m))) (cons "H" (if (= tipo "DES") "0" h))))

;; siguiente identificador libre para el tipo de mueble: LAV-01, LAV-02...
(defun ihs:id-siguiente (abr / ss i a id n mx)
  (setq mx 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq a (ihs:getatts (ssname ss i)) i (1+ i))
        (setq id (cond ((cdr (assoc "ID" a))) ((cdr (assoc "MUEBLE" a))) ("")))
        (if (wcmatch id (strcat abr "-#*"))
          (setq n (atoi (substr id (+ 2 (strlen abr)))) mx (max mx n))))))
  (strcat abr "-" (if (< (1+ mx) 10) "0" "") (itoa (1+ mx))))

(defun ihs:capa-salida (tipo)
  (ihs:capa-extra (cond ((= tipo "AC") "IH-SIMB-AC") ((= tipo "DES") "IS-SIMB") (T "IH-SIMB"))))

;;; datos de equipo de la salida (XDATA IHS_EQ): calentador «DEP 114» / «PASO 16»,
;;; toma para equipo «Q=60;PMIN=10;D=1";DESC=ALBERCA» (Q en l/min). El puente los manda al motor.
;; área de azotea que capta una coladera pluvial (m2), XDATA IHS_AREA
(defun ihs:area-put (e a)
  (if (not (tblsearch "APPID" "IHS_AREA")) (regapp "IHS_AREA"))
  (if (and e a (> a 0))
    (entmod (append (entget e) (list (list -3 (list "IHS_AREA" (cons 1040 a))))))))
(defun ihs:area-get (e / x)
  (setq x (cdr (assoc "IHS_AREA" (cdr (assoc -3 (entget e '("IHS_AREA")))))))
  (if x (cdr (assoc 1040 x))))
;; pide el área: número en m2 o polilíneas cerradas (se suman). Recuerda la última.
(defun ihs:pedir-area (/ a ss i d)
  (setq d (ihs:cfg "AREACP" 50.0))
  (initget 6 "Seleccionar")
  (setq a (getreal (strcat "\nÁrea de azotea que capta esta coladera en m2 o [Seleccionar polilíneas cerradas] <"
                           (rtos d 2 2) ">: ")))
  (cond
    ((= a "Seleccionar")
     (setq a 0.0)
     (princ "\nSeleccione las polilíneas cerradas del área que drena a esta coladera: ")
     (if (setq ss (ssget '((0 . "LWPOLYLINE,POLYLINE,CIRCLE,HATCH"))))
       (progn
         (setq i 0)
         (repeat (sslength ss)
           (setq a (+ a (vla-get-area (vlax-ename->vla-object (ssname ss i)))) i (1+ i)))
         (setq a (/ a (* (ihs:u) (ihs:u))))
         (princ (strcat "\nÁrea: " (rtos a 2 2) " m2.")))
       (setq a d)))
    ((not a) (setq a d)))
  (if (> a 0) (ihs:setcfg "AREACP" a))
  a)

;;; Símbolos pluviales que captan lluvia: llevan área tributaria (xdata IHS_AREA) y entran al cálculo
(setq *ihs-captan* '("IHS_COLPL" "IHS_REJILLA"))

;;; IHSAREA - área que capta cada coladera pluvial o rejilla (para el cálculo pluvial)
(defun c:IHSAREA (/ ss i e l a)
  (ihs:start '())
  (princ "\nSeleccione coladeras pluviales (C.P.) o rejillas: ")
  (if (setq ss (ssget '((0 . "INSERT"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (member (ihs:blk-ihs e) *ihs-captan*) (setq l (cons e l))))
      (if l
        (progn
          (if (= (length l) 1)
            (princ (strcat "\nÁrea actual: " (if (ihs:area-get (car l)) (strcat (rtos (ihs:area-get (car l)) 2 2) " m2")
                                                  "sin capturar (el cálculo toma 50 m2)"))))
          (setq a (ihs:pedir-area))
          (foreach e l (ihs:area-put e a))
          (princ (strcat "\n" (itoa (length l)) " coladera(s) con " (rtos a 2 2) " m2 cada una.")))
        (princ "\nNo seleccionó coladeras pluviales (C.P.) ni rejillas."))))
  (ihs:end))

(defun ihs:eq-put (e s)
  (if (not (tblsearch "APPID" "IHS_EQ")) (regapp "IHS_EQ"))
  (if (and e s (/= s ""))
    (entmod (append (entget e) (list (list -3 (list "IHS_EQ" (cons 1000 s))))))))
(defun ihs:eq-get (e / x)
  (setq x (cdr (assoc "IHS_EQ" (cdr (assoc -3 (entget e '("IHS_EQ")))))))
  (if x (cdr (assoc 1000 x))))

(defun ihs:mueble-abr (abr)
  (car (vl-remove-if-not '(lambda (m) (= (nth 1 m) abr)) *ihs-muebles*)))

;; número con el valor por omisión guardado en la configuración del dibujo
(defun ihs:pedir-num (msg k def / v)
  (initget 6)
  (setq v (getreal (strcat msg " <" (rtos (ihs:cfg k def) 2 2) ">: ")))
  (if (not v) (setq v (ihs:cfg k def)))
  (ihs:setcfg k v)
  v)
(defun ihs:pedir-txt (msg k def / v)
  (setq v (getstring T (strcat msg " <" (ihs:cfg k def) ">: ")))
  (if (= v "") (setq v (ihs:cfg k def)))
  (ihs:setcfg k v)
  v)
(defun ihs:num-txt (x) (rtos x 2 (if (equal x (fix x) 1e-6) 0 1)))

;; pregunta tipo y capacidad del calentador. Devuelve (eq texto-del-rótulo)
(defun ihs:pedir-calentador (/ k v)
  (initget "Paso Deposito")
  (setq k (getkword (strcat "\nTipo de calentador [Paso/Deposito] <" (ihs:cfg "CALTIPO" "Deposito") ">: ")))
  (if (not k) (setq k (ihs:cfg "CALTIPO" "Deposito")))
  (ihs:setcfg "CALTIPO" k)
  (if (= k "Paso")
    (progn
      (setq v (ihs:pedir-num "\nCapacidad del calentador de paso en l/min (6 sencillo, 13 doble, 16 triple)" "CALLMIN" 16.0))
      (list (strcat "PASO " (ihs:num-txt v)) (strcat "PASO " (ihs:num-txt v) " L/MIN")))
    (progn
      (setq v (ihs:pedir-num "\nCapacidad del calentador de depósito en litros (38, 57, 76, 114, 151...)" "CALLT" 114.0))
      (list (strcat "DEP " (ihs:num-txt v)) (strcat "DEP. " (ihs:num-txt v) " L")))))

;; pregunta los datos de la toma para equipo. Devuelve (eq texto-del-rótulo)
(defun ihs:pedir-equipo (/ ds q pm dd)
  (setq ds (strcase (ihs:pedir-txt "\nEquipo (ALBERCA, RIEGO, LAVANDERÍA, CALDERA...)" "TEQDESC" "ALBERCA")))
  (setq q (ihs:pedir-num "\nGasto que pide el equipo en l/min" "TEQQ" 60.0))
  (setq pm (ihs:pedir-num "\nPresión mínima que pide el equipo en m.c.a." "TEQPMIN" 10.0))
  (setq dd (ihs:pedir-txt "\nDiámetro de la toma (como se rotula: 1\", 3/4\", 25 mm)" "TEQD" "1\""))
  (setq ds (vl-string-translate ";=" ",-" ds))
  (list (strcat "Q=" (rtos q 2 2) ";PMIN=" (rtos pm 2 2) ";D=" (vl-string-translate ";=" ",-" dd) ";DESC=" ds)
        (strcat "TOMA P/EQUIPO " ds " %%C" dd " " (ihs:num-txt q) " l/min")))

;; inserta salidas del mueble m (de *ihs-muebles*) hasta que el usuario sale
(defun ihs:mueble-ins (m / tipo k h p ang id nuevo s a eq e sinac)
  (setq sinac (not (nth 4 m)))
  (cond
    ((= (nth 1 m) "COL") (setq tipo "DES"))
    ((= (nth 1 m) "CAL")
     (setq tipo "AF" eq (ihs:pedir-calentador))
     (princ "\nCalentador: es un solo símbolo. Llegue a él con la tubería de A.F. y salga del mismo punto con la de A.C."))
    ((= (nth 1 m) "TEQ")
     (setq eq (ihs:pedir-equipo))
     (initget "Fria Caliente Ambas")
     (setq k (getkword (strcat "\nAgua de la toma [Fria/Caliente/Ambas] <" (ihs:cfg "TEQSAL" "Fria") ">: ")))
     (if (not k) (setq k (ihs:cfg "TEQSAL" "Fria")))
     (ihs:setcfg "TEQSAL" k)
     (setq tipo (cdr (assoc k '(("Fria" . "AF") ("Caliente" . "AC") ("Ambas" . "AFAC"))))))
    ((and sinac (= (nth 6 m) 0))          ; sin caliente ni desagüe (llave de nariz): agua fría directo
     (setq tipo "AF"))
    (sinac                                 ; sin agua caliente: solo fría o desagüe
     (initget "Fria Desague")
     (setq k (getkword (strcat "\nSalida [Fria/Desague] <" (ihs:cfg "ULTSAL2" "Fria") ">: ")))
     (if (not k) (setq k (ihs:cfg "ULTSAL2" "Fria")))
     (ihs:setcfg "ULTSAL2" k)
     (setq tipo (if (= k "Desague") "DES" "AF")))
    (T
     (initget "Fria Caliente Ambas Desague")
     (setq k (getkword (strcat "\nSalida [Fria/Caliente/Ambas (fría y caliente en un símbolo)/Desague] <"
                               (ihs:cfg "ULTSAL" "Fria") ">: ")))
     (if (not k) (setq k (ihs:cfg "ULTSAL" "Fria")))
     (ihs:setcfg "ULTSAL" k)
     (setq tipo (cdr (assoc k '(("Fria" . "AF") ("Caliente" . "AC") ("Ambas" . "AFAC") ("Desague" . "DES")))))))
  (setq h "0")
  (if (/= tipo "DES")
    (progn
      (setq h (getstring (strcat "\nAltura de la salida sobre N.P.T. en m <"
                                 (cond ((cdr (assoc (nth 1 m) *ihs-mueble-h*))) ("0.60")) ">: ")))
      (if (= h "") (setq h (cond ((cdr (assoc (nth 1 m) *ihs-mueble-h*))) ("0.60"))))))
  (if (not (member (nth 1 m) '("CAL" "TEQ")))
    (princ (strcat "\n" (nth 0 m) ": UM privado=" (itoa (nth 2 m)) " público=" (itoa (nth 3 m))
                   "  UD=" (itoa (nth 6 m)) "  desagüe Ø" (itoa (nth 7 m)) " mm")))
  (princ "\nPara la otra salida de un mueble ya colocado (agua caliente o desagüe) use la opción Igual.")
  (setq nuevo T)
  (while (progn
           (if nuevo (setq id (ihs:id-siguiente (nth 1 m))))
           (initget "Igual")
           (setq p (getpoint (strcat "\nPunto de la salida " id " o [Igual a otra salida] <salir>: "))))
    (if (= p "Igual")
      (if (and (setq s (entsel "\nSeleccione la salida del mismo mueble: "))
               (= (ihs:blk-ihs (car s)) "IHS_SAM")
               (setq a (cdr (assoc "ID" (ihs:getatts (car s)))))
               (/= a ""))
        (progn (setq id a nuevo nil) (princ (strcat "\nLa siguiente salida será del mueble " id ".")))
        (princ "\nEsa no es una salida IHS con identificador."))
      (progn
        (setq ang (angle '(0 0 0) (getvar "UCSXDIR")))
        (setq a (ihs:mueble-atts m h tipo id))
        (if (and eq (/= tipo "DES"))
          (setq a (subst (cons "SAL" (if (= (nth 1 m) "CAL")
                                       (strcat (cadr eq) " - " (cdr (assoc "SAL" a)))
                                       (strcat (cadr eq) " h=" h "m")))
                         (assoc "SAL" a) a)))
        (setq e (ihs:insertar "IHS_SAM" (ihs:w p) ang (ihs:fe) (ihs:capa-salida tipo) a))
        (if eq (ihs:eq-put e (car eq)))
        (setq nuevo T)))))

(defun c:IHSMUEBLE (/ m)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (if (setq m (ihs:dlg-mueble)) (ihs:mueble-ins m))
  (ihs:end))

;;; IHSEQUIPO - datos de calentador (paso / depósito) o de toma para equipo en salidas ya colocadas
;;; (p. ej. calentadores dibujados antes de la v1.5, que el cálculo toma como depósito de 100 L)
(defun c:IHSEQUIPO (/ ss i e a ab cal teq eq h n)
  (ihs:start '())
  (princ "\nSeleccione las salidas de calentador o de toma para equipo (puede ser una ventana con todo el plano): ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (= (ihs:blk-ihs e) "IHS_SAM")
          (progn
            (setq ab (strcase (cond ((cdr (assoc "ABR" (ihs:getatts e)))) (""))))
            (cond ((= ab "CAL") (setq cal (cons e cal)))
                  ((= ab "TEQ") (setq teq (cons e teq)))))))))
  (setq n 0)
  (if cal
    (progn
      (princ (strcat "\n" (itoa (length cal)) " calentador(es) seleccionado(s); se les pondrán los mismos datos."))
      (setq eq (ihs:pedir-calentador))
      (foreach e cal
        (setq h (cond ((cdr (assoc "H" (ihs:getatts e)))) ("1.10")))
        (ihs:setatts (vlax-ename->vla-object e) (list (cons "SAL" (strcat (cadr eq) " - E.A.F./S.A.C. h=" h "m"))))
        (ihs:eq-put e (car eq))
        (setq n (1+ n)))))
  (if teq
    (progn
      (princ (strcat "\n" (itoa (length teq)) " toma(s) para equipo seleccionada(s); se les pondrán los mismos datos."))
      (setq eq (ihs:pedir-equipo))
      (foreach e teq
        (setq h (cond ((cdr (assoc "H" (ihs:getatts e)))) ("0.30")))
        (ihs:setatts (vlax-ename->vla-object e) (list (cons "SAL" (strcat (cadr eq) " h=" h "m"))))
        (ihs:eq-put e (car eq))
        (setq n (1+ n)))))
  (princ (if (> n 0)
           (strcat "\n" (itoa n) " salida(s) actualizada(s). Vuelva a calcular para que la memoria las tome.")
           "\nNo se seleccionó ninguna salida de calentador (CAL) ni de toma para equipo (TEQ)."))
  (ihs:end))

;;; IHSMONTANTE - cambia la clave de uno o varios montantes (S.T., B.T., P.T., B.A.N., B.A.J., B.A.P.)
(defun c:IHSMONTANTE (/ ss i e l v d n)
  (ihs:start '())
  (princ "\nSeleccione los montantes (subidas, bajadas, pasa tubería) a los que les cambia la clave: ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (member (ihs:blk-ihs e) *ihs-bloques-col*) (assoc "NUM" (ihs:getatts e)))
          (setq l (cons e l))))
      ;; bloques IHS de versiones anteriores: se acomoda la clave (p. ej. B.A.N. con la clave encimada)
      (setq v nil)
      (foreach x l
        (setq n (strcase (cdr (assoc 2 (entget x)))))
        (if (and (member n *ihs-bloques-col*) (not (member n v)))
          (progn (setq v (cons n v)) (ihs:defblk-act n))))
      (setq v nil)
      (if (not l)
        (princ "\nNo seleccionó montantes IHS con clave (atributo NUM).")
        (progn
          (setq d (cdr (assoc "NUM" (ihs:getatts (car l)))))
          (princ (strcat "\n" (itoa (length l)) " montante(s). Clave actual del primero: " d))
          (setq v (strcase (vl-string-trim " " (getstring (strcat "\nClave nueva (SAF-2, BAN-3...); + = siguiente ("
                                                                 (ihs:clave-sig d) ") <" d ">: ")))))
          (cond ((= v "") (setq v d)) ((= v "+") (setq v (ihs:clave-sig d))))
          (setq n 0)
          (foreach e l
            (ihs:setatts (vlax-ename->vla-object e) (list (cons "NUM" v)))
            (setq n (1+ n)))
          (foreach b (list (ihs:blk-ihs (car l))) (ihs:setcfg (strcat "MONT_" b) v))
          (princ (strcat "\n" (itoa n) " montante(s) con la clave " v ". En el cálculo se unen los niveles con la misma clave."))))))
  (ihs:end))

(defun c:IHSAPARATO (/ a cn p)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (if (setq a (ihs:dlg-aparato))
    (progn
      (setq cn (nth 2 a))
      (if (<= cn 0.0)
        (setq cn (getreal "\nConsumo del aparato en m3/h de Gas L.P.: ")))
      (if (and cn (> cn 0))
        (while (setq p (getpoint "\nPunto del aparato <salir>: "))
          (ihs:insertar "IHS_APGAS" (ihs:w p) (ihs:pedir-rot p) (ihs:fe) (ihs:capa-extra "IG-SIMB")
                        (list (cons "APA" (nth 1 a)) (cons "CONS" (rtos cn 2 4)) (cons "DESC" (nth 0 a))))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSNIV - niveles
;;; ---------------------------------------------------------------------------
(defun c:IHSNIV (/ tp pf v p blk)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Planta Corte")
  (setq blk (if (= "Corte" (getkword "\nSímbolo de nivel [Planta/Corte] <Planta>: ")) "IHS_NIVC" "IHS_NIV"))
  (initget "NPT NA NLA NT NSL NIL Otro")
  (setq tp (getkword (strcat "\nTipo [NPT/NA arrastre/NLA lecho alto/NT terreno/NSL/NIL/Otro] <"
                             (ihs:cfg "NIVTIPO" "NPT") ">: ")))
  (if (not tp) (setq tp (ihs:cfg "NIVTIPO" "NPT")))
  (ihs:setcfg "NIVTIPO" tp)
  (setq pf (cond ((= tp "NPT") "N.P.T.") ((= tp "NA") "N.A.") ((= tp "NLA") "N.L.A.")
                 ((= tp "NT") "N.T.") ((= tp "NSL") "N.S.L.") ((= tp "NIL") "N.I.L.")
                 (T (getstring "\nPrefijo del nivel: "))))
  (while (setq p (getpoint "\nUbicación del nivel <salir>: "))
    (if (setq v (getreal (strcat "\nValor del nivel (m) <" (rtos (ihs:cfg "ULTNIV" 0.0) 2 2) ">: ")))
      (ihs:setcfg "ULTNIV" v)
      (setq v (ihs:cfg "ULTNIV" 0.0)))
    (ihs:insertar blk (ihs:w p) (angle '(0 0 0) (getvar "UCSXDIR")) (ihs:fe) (ihs:capa-extra "I-NIVELES")
                  (list (cons "NIV" (strcat pf " " (ihs:nivstr v))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSREG - registros sanitarios (tamaño automático según profundidad)
;;;  0.40x0.60 hasta 1.00 m; 0.50x0.70 de 1.01 a 1.50; 0.60x0.80 de 1.51 a 1.80;
;;;  más de 1.80 m: pozo de visita.
;;; ---------------------------------------------------------------------------
;; medida interior (ancho largo) en cm del nombre de bloque IHS_REG40X60_C
(defun ihs:reg-med (name / m)
  (setq m (car (ihs:str2lst (substr name 8) "_")))
  (mapcar 'atoi (ihs:str2lst m "X")))
(defun ihs:reg-tipo (name) (substr name (strlen name)))
;; «40x60», «40 X 60», «0.40x0.60» -> "40X60" (cm, enteros); nil si no se entiende
(defun ihs:reg-medtxt (s / l)
  (setq l (vl-remove "" (ihs:str2lst (strcase (ihs:subst-all "" " " (ihs:subst-all "X" "*" s))) "X")))
  (if (and (= (length l) 2) (> (atof (car l)) 0) (> (atof (cadr l)) 0))
    (progn
      (setq l (mapcar '(lambda (x) (if (< (atof x) 5.0) (* 100.0 (atof x)) (atof x))) l))
      (strcat (itoa (fix (+ (car l) 0.5))) "X" (itoa (fix (+ (cadr l) 0.5)))))))
;; «40X60» -> «0.40 x 0.60 m»
(defun ihs:reg-medm (med / l)
  (setq l (mapcar 'atoi (ihs:str2lst med "X")))
  (strcat (rtos (/ (car l) 100.0) 2 2) " x " (rtos (/ (cadr l) 100.0) 2 2) " m"))

(defun ihs:blk-registro (name / w l tipo e)
  ;; nombre IHS_REG40X60_C  (medida interior en cm, cualquier tamaño; C = ciego, K = con coladera)
  (setq w (ihs:reg-med name)
        l (/ (cadr w) 100.0) w (/ (car w) 100.0)
        tipo (ihs:reg-tipo name)
        e 0.12)
  (entmake (list '(0 . "BLOCK") (cons 2 name) '(70 . 0) '(10 0.0 0.0 0.0)))
  (ihs:blk-ent (list 'R (- (/ w 2)) (- (/ l 2)) (/ w 2) (/ l 2)))
  (ihs:blk-ent (list 'R (- (+ (/ w 2) e)) (- (+ (/ l 2) e)) (+ (/ w 2) e) (+ (/ l 2) e)))
  (ihs:blk-ent (list 'L 0 (- (/ l 2)) 0 (/ l 2)))
  (if (= tipo "K")
    (progn (ihs:blk-ent (list 'C 0 0 0.08)) (ihs:blk-ent (list 'L -0.08 0 0.08 0)))
    (progn (ihs:blk-ent (list 'L (- (/ w 2)) (- (/ l 2)) (/ w 2) (/ l 2)))))
  (entmake '((0 . "ENDBLK")))
  name)

(defun c:IHSREG (/ tp p ang nt na prof med nm num q ed e lbl lay s x)
  (ihs:start '())
  (setq lay (ihs:capa-extra "IS-REG"))
  (initget "CIego COladera")
  (setq tp (if (= "COLADERA" (strcase (cond ((getkword "\nTipo de registro [CIego/COladera] <CIego>: ")) ("")))) "K" "C"))
  (while (setq p (getpoint "\nCentro del registro <salir>: "))
    (setq ang (ihs:pedir-rot p))
    (if (setq nt (getreal (strcat "\nNivel de tapa N.T. (m) <" (rtos (ihs:cfg "REGNT" 0.0) 2 2) ">: ")))
      (ihs:setcfg "REGNT" nt) (setq nt (ihs:cfg "REGNT" 0.0)))
    (if (setq na (getreal (strcat "\nNivel de arrastre/plantilla N.A. (m) <" (rtos (- nt 0.45) 2 2) ">: ")))
      nil (setq na (- nt 0.45)))
    (setq prof (- nt na))
    (setq med (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80")))
    (if (> prof 1.8) (alert (strcat "Profundidad " (rtos prof 2 2) " m > 1.80 m:\nse recomienda POZO DE VISITA.")))
    ;; medida interior: la sugerida por profundidad, o la que escriba el usuario (cm o m)
    (setq s (getstring (strcat "\nMedida interior ancho x largo en cm (p. ej. 60x80) <"
                               (vl-string-subst "x" "X" med) ">: ")))
    (cond ((= s "") nil)
          ((setq x (ihs:reg-medtxt s)) (setq med x))
          (T (princ (strcat "\nNo entendí la medida; se usa " (vl-string-subst "x" "X" med) "."))))
    (setq num (1+ (ihs:cfg "REGNUM" 0)))
    (ihs:setcfg "REGNUM" num)
    (setq nm (strcat "IHS_REG" med "_" tp))
    (setq e (ihs:insertar nm (ihs:w p) ang (ihs:u) lay nil))
    (setq ed (entget e))
    (entmod (append ed (list (list -3 (list "IHS_REG" (cons 1000 (strcat "R-" (itoa num)))
                                          (cons 1040 nt) (cons 1040 na) (cons 1000 med))))))
    (setq lbl (strcat "R-" (itoa num) "\\P"
                      (ihs:reg-medm med) " (interior)"
                      (if (= tp "K") " c/coladera" "")
                      "\\PN.T. " (ihs:nivstr nt) "\\PN.A. " (ihs:nivstr na)))
    (if (setq q (getpoint p "\nPosición de la etiqueta <junto al registro>: "))
      (progn (ihs:ln (ihs:w p) (ihs:w q) lay)
             (ihs:mtxt (ihs:w q) (* 0.9 (ihs:txh)) 0.0 lbl lay))
      (ihs:mtxt (polar (ihs:w p) 0.0 (* 0.6 (ihs:u))) (* 0.9 (ihs:txh)) 0.0 lbl lay)))
  (ihs:end))
