;;; ===========================================================================
;;;  DATOS: SISTEMAS, MATERIALES, DIÁMETROS, MUEBLES Y TABLAS NORMATIVAS
;;; ===========================================================================

;;; (clave nombre capa color tipolinea grosor abreviatura familia diam-default descripción-simbología)
(setq *ihs-sis*
  '(("AF"  "Agua fría"                       "IH-AF"  5  "Continuous" 35 "A.F."   "PRES" "19"  "TUBERÍA DE AGUA FRÍA")
    ("AC"  "Agua caliente"                   "IH-AC"  1  "IHS_AC"     35 "A.C."   "PRES" "13"  "TUBERÍA DE AGUA CALIENTE")
    ("RAC" "Retorno de agua caliente"        "IH-RAC" 6  "IHS_RAC"    25 "R.A.C." "PRES" "13"  "TUBERÍA DE RETORNO DE AGUA CALIENTE")
    ("AT"  "Agua tratada / riego"            "IH-AT"  92 "IHS_AT"     25 "A.T."   "PRES" "19"  "TUBERÍA DE AGUA TRATADA / RIEGO")
    ("SAN" "Drenaje sanitario (aguas negras)" "IS-SAN" 34 "Continuous" 50 "A.N."   "GRAV" "100" "TUBERÍA DE AGUAS NEGRAS")
    ("JAB" "Aguas jabonosas / grises"        "IS-JAB" 42 "IHS_JAB"    35 "A.J."   "GRAV" "50"  "TUBERÍA DE AGUAS JABONOSAS")
    ("VEN" "Ventilación sanitaria"           "IS-VEN" 8  "IHS_VEN"    25 "T.V."   "GRAV" "50"  "TUBERÍA DE VENTILACIÓN")
    ("PLU" "Drenaje pluvial"                 "IP-PLU" 4  "IHS_PLU"    50 "A.P."   "GRAV" "100" "TUBERÍA DE AGUAS PLUVIALES")
    ("GLP" "Gas L.P."                        "IG-GLP" 52 "IHS_GAS"    35 "G.L.P." "GAS"  "13"  "TUBERÍA DE GAS L.P.")
    ("GN"  "Gas natural"                     "IG-GN"  50 "IHS_GN"     35 "G.N."   "GAS"  "13"  "TUBERÍA DE GAS NATURAL")
    ("PCI" "Red contra incendio"             "IH-PCI" 10 "IHS_PCI"    50 "R.C.I." "PCI"  "50"  "TUBERÍA DE RED CONTRA INCENDIO")))

;;; Colores True Color (RGB) por sistema: salen en color aun con monochrome.ctb
;;; (los 256 colores índice se imprimen negros con ese estilo). Se pueden cambiar aquí.
(setq *ihs-rgb*
  '(("AF" 0 90 200) ("AC" 210 30 30) ("RAC" 190 0 150) ("AT" 0 150 130) ("SAN" 130 80 30)
    ("JAB" 180 120 40) ("VEN" 120 120 120) ("PLU" 0 255 255) ("GLP" 190 160 0) ("GN" 230 100 0)
    ("PCI" 230 0 0)))
;;; capas de símbolos y anotaciones -> sistema cuyo color toman
(setq *ihs-rgb-capas*
  '(("I-REVISION" . "PCI") ("IH-SIMB" . "AF") ("IH-SIMB-AC" . "AC") ("IS-SIMB" . "SAN") ("IP-SIMB" . "PLU") ("IG-SIMB" . "GLP")
    ("IH-PCI-SIMB" . "PCI") ("IS-REG" . "SAN") ("IS-PERFIL" . "SAN")))

(defun ihs:sis (k) (assoc k *ihs-sis*))
(defun ihs:sis-capa (k) (nth 2 (ihs:sis k)))
(defun ihs:sis-fam (k) (nth 7 (ihs:sis k)))
(defun ihs:sis-abr (k) (nth 6 (ihs:sis k)))
(defun ihs:grav-p (k) (= (ihs:sis-fam k) "GRAV"))

;; crea (si falta) la capa de tubería del sistema y devuelve su nombre
(defun ihs:capa-sis (k / s)
  (setq s (ihs:sis k))
  (ihs:capa (nth 2 s) (nth 3 s) (nth 4 s) (nth 5 s) (strcat "Tuberia " (nth 1 s))))
;; capa de etiquetas del sistema
;; sistemas cuyas etiquetas van en blanco (color 7, imprime negro) y no en el color del sistema
(setq *ihs-etq-negro* '("PLU"))
(defun ihs:capa-etq (k / s)
  (setq s (ihs:sis k))
  (ihs:capa (strcat (nth 2 s) "-ETQ") (if (member k *ihs-etq-negro*) 7 (nth 3 s)) "Continuous" 18 (strcat "Etiquetas " (nth 1 s))))
;; capa de isométrico del sistema
(defun ihs:capa-iso (k / s)
  (setq s (ihs:sis k))
  (ihs:capa (strcat (nth 2 s) "-ISO") (nth 3 s) "Continuous" (nth 5 s) (strcat "Isometrico " (nth 1 s))))

;;; Materiales por familia: (nombre abreviatura)
(setq *ihs-mat*
  '(("PRES" ("CPVC" "CPVC") ("PP-R (Tuboplus)" "PP-R") ("PEX-a Tuboplus Ultraflex (Rotoplas)" "PEX-a") ("PEX Coflex PRO Agua" "PEX")
            ("Cobre tipo M" "Cu M") ("Cobre tipo L" "Cu L") ("PVC hidráulico RD-26" "PVC-H")
            ("Fierro galvanizado C-40" "FoGo") ("Polietileno alta densidad" "PEAD"))
    ("GRAV" ("PVC sanitario" "PVC") ("PVC sanitario norma NMX" "PVC") ("Fierro fundido" "FoFo")
            ("Concreto simple" "C.S.") ("PEAD corrugado" "PEAD") ("Polipropileno sanitario" "PP"))
    ("GAS"  ("Cobre tipo L" "Cu L") ("Cobre tipo K" "Cu K") ("PE-AL-PE multicapa (Coflex PRO Gas)" "PE-AL-PE")
            ("Acero cédula 40" "Ac C-40") ("Polietileno PE (enterrado)" "PE"))
    ("PCI"  ("Acero cédula 40 ranurado" "Ac C-40") ("CPVC contra incendio" "CPVC-CI")
            ("PP-R contra incendio (Tuboplus)" "PP-R CI"))))
(defun ihs:mats (fam) (cdr (assoc fam *ihs-mat*)))
(defun ihs:mat-abr (mat / r)
  (foreach f *ihs-mat* (foreach m (cdr f) (if (= (car m) mat) (setq r (cadr m)))))
  (cond (r) ((cdr (assoc mat '(("PEX-a (Coflex PRO / Rotoplas)" . "PEX-a"))))) (T mat)))

;;; Radio mínimo de doblez (mm) de tuberías flexibles, según fichas técnicas:
;;;  Tuboplus Ultraflex PEX-a (Rotoplas): 16 mm 35/35, 20 mm 90 frío / 45 caliente, 25 mm 125 / 55
;;;  Coflex PRO Agua PEX: 1/2" 5", 3/4" 7", 1" 9"
;;;  Coflex PRO Gas PE-AL-PE: 5 x diámetro exterior (16, 20, 25, 32 mm)
;;; (patrón-material ((Ø-IHS frío caliente) ...))
(setq *ihs-radios*
  '(("PEX-a*" (("9" 35 35) ("13" 90 45) ("19" 125 55)))
    ("PEX Coflex*" (("13" 127 127) ("19" 178 178) ("25" 229 229)))
    ("PE-AL-PE*" (("9" 80 80) ("13" 100 100) ("19" 125 125) ("25" 160 160)))))
(defun ihs:flex-p (mat / r)
  (foreach x *ihs-radios* (if (and mat (wcmatch mat (car x))) (setq r x)))
  r)
;; radio en mm, o nil si el material o el Ø no admiten doblez
(defun ihs:radio (mat dia cal / x d)
  (if (and (setq x (ihs:flex-p mat)) (setq d (assoc dia (cadr x))))
    (if cal (caddr d) (cadr d))))

;;; Diámetros nominales (mm) por familia
(setq *ihs-diam*
  '(("PRES" "13" "19" "25" "32" "38" "50" "64" "75" "100" "150")
    ("GRAV" "38" "50" "75" "100" "150" "200" "250" "300" "380" "450")
    ("GAS"  "9" "13" "19" "25" "32" "38" "50")
    ("PCI"  "25" "32" "38" "50" "64" "75" "100" "150")))
(defun ihs:diams (fam) (cdr (assoc fam *ihs-diam*)))

;;; Equivalencias mm -> pulgadas y PP-R (diámetro exterior)
(setq *ihs-pulg*
  '(("9" "3/8") ("13" "1/2") ("19" "3/4") ("25" "1") ("32" "1 1/4") ("38" "1 1/2")
    ("50" "2") ("64" "2 1/2") ("75" "3") ("89" "3 1/2") ("100" "4") ("150" "6") ("200" "8")
    ("250" "10") ("300" "12") ("380" "15") ("450" "18")))
(setq *ihs-ppr*
  '(("13" "20") ("19" "25") ("25" "32") ("32" "40") ("38" "50") ("50" "63")
    ("64" "75") ("75" "90") ("100" "110") ("150" "160")))
(defun ihs:pulg (d) (cadr (assoc d *ihs-pulg*)))

;; Texto de diámetro según formato configurado
(defun ihs:dtxt (d mat / f p s)
  (setq f (ihs:cfg "DFMT" "PULG") p (ihs:pulg d))
  (setq s
    (cond ((or (= f "MM") (not p)) (strcat "%%c " d " mm"))
          ((= f "PULG") (strcat "%%c " p "\""))
          (T (strcat "%%c " d " mm (" p "\")"))))
  (if (and mat (wcmatch (strcase mat) "PP-R*") (assoc d *ihs-ppr*))
    (setq s (strcat s " [PP-R " (cadr (assoc d *ihs-ppr*)) "]")))
  s)

;;; ---------------------------------------------------------------------------
;;;  MUEBLES SANITARIOS
;;;  (nombre abreviatura UM-privado UM-público lleva-AC fluxómetro UD Ø-desagüe-mm)
;;;  UM: método de Hunter (unidades mueble). UD y Ø desagüe: INIFED Tomo II tabla 3.1
;;; ---------------------------------------------------------------------------
(setq *ihs-muebles*
  '(("Inodoro (WC) con tanque"        "WC"   3 5  nil nil 6 100)
    ("Inodoro (WC) con fluxómetro"    "WCF"  6 10 nil T   6 100)
    ("Lavabo"                         "LAV"  1 2  T   nil 1 38)
    ("Regadera"                       "REG"  2 4  T   nil 3 50)
    ("Tina"                           "TINA" 2 4  T   nil 3 50)
    ("Fregadero"                      "FR"   2 4  T   nil 2 50)
    ("Lavadero"                       "LDO"  3 3  nil nil 2 38)
    ("Lavadora"                       "LVA"  2 4  T   nil 3 50)
    ("Lavavajillas"                   "LVV"  1 2  T   nil 2 38)
    ("Mingitorio con fluxómetro"      "MGF"  5 5  nil T   3 50)
    ("Mingitorio con llave"           "MG"   2 3  nil nil 3 50)
    ("Bebedero"                       "BEB"  1 1  nil nil 1 32)
    ("Vertedero / tarja de aseo"      "VER"  3 3  T   nil 3 50)
    ("Llave de nariz (jardín)"        "LLN"  1 2  nil nil 0 0)
    ("Coladera de piso"               "COL"  0 0  nil nil 3 50)
    ("Calentador (entrada A.F. / salida A.C.)" "CAL" 0 0 nil nil 0 0)
    ("Toma para equipo (alberca, riego, lavandería...)" "TEQ" 0 0 T nil 0 0)))

;;; ---------------------------------------------------------------------------
;;;  TABLAS NORMATIVAS (INIFED Vol.5 Tomo II, rev. 2014)
;;; ---------------------------------------------------------------------------
;; Tabla 2.3: red interior sin fluxómetro (UM  Q l/s  Ø mm)
(setq *ihs-hunter-tq*
  '((1 0.10 13) (2 0.20 19) (3 0.26 19) (4 0.32 19) (5 0.38 25) (6 0.42 25) (7 0.46 25)
    (8 0.49 25) (9 0.53 32) (10 0.57 32) (12 0.63 32) (14 0.70 32) (15 0.73 38) (16 0.76 38)
    (18 0.83 38) (20 0.89 38) (22 0.96 38) (24 1.04 38) (26 1.11 38) (28 1.19 38) (29 1.23 50)
    (30 1.26 50) (35 1.39 50) (40 1.52 50) (45 1.66 50) (50 1.80 50) (53 1.88 50) (54 1.91 64)
    (60 2.08 64) (70 2.27 64) (80 2.40 64) (90 2.57 64) (95 2.68 64) (96 2.70 75) (110 2.97 75)
    (120 3.15 75) (150 3.54 75) (200 4.15 75) (250 4.64 75) (255 4.71 100) (800 11.20 100)))
;; Tabla 2.4: red interior con fluxómetro
(setq *ihs-hunter-fx*
  '((1 1.00 25) (2 1.13 25) (3 1.26 25) (4 1.38 32) (5 1.51 32) (8 1.67 32) (10 1.77 32)
    (12 1.86 32) (14 1.95 32) (16 2.03 32) (17 2.08 38) (20 2.21 38) (24 2.36 38) (30 2.59 38)
    (35 2.75 38) (38 2.84 38) (40 2.90 50) (50 3.22 50) (60 3.47 50) (70 3.66 50) (80 3.91 50)
    (90 4.10 50) (100 4.29 50) (120 4.61 50) (138 4.90 50) (140 4.92 64) (160 5.24 64)
    (200 5.63 64) (240 6.20 64) (300 6.94 64) (365 7.57 64) (380 7.71 75) (400 7.90 75)
    (500 8.85 75) (600 9.72 75) (700 10.55 75) (730 10.80 75) (740 10.93 100) (1000 13.10 100)
    (1500 17.00 100) (1740 18.82 100)))

;; Tabla 3.3: ramales y bajadas, edificios de 1 a 3 plantas (Ø mm, UD ramal, UD bajada)
(setq *ihs-ud-tabla*
  '((32 1 2) (38 3 4) (51 6 10) (76 32 48) (102 160 240) (152 640 960)
    (204 1200 1620) (254 1800 2820)))
;; Tabla 3.2: colectores pluviales a 100 mm/h, área drenada m2 a pendiente 1% 2% 4%
(setq *ihs-plu-tabla*
  '((76 0 95 140) (102 150 200 290) (152 390 560 780) (204 810 1100 1620) (254 1410 1820 2820)))
;; nominal comercial de un diámetro de tabla
(defun ihs:nom (d)
  (cond ((= d 51) "50") ((= d 76) "75") ((= d 102) "100") ((= d 152) "150")
        ((= d 204) "200") ((= d 254) "250") (T (itoa d))))

;; Factores Fb para la fórmula de Pole, Gas L.P. baja presión regulada
;; (Coflex PRO Gas, Tabla 9 / NOM-004-SEDG-2004). (Ø mm  sin-medidor  con-medidor)
(setq *ihs-pole*
  '(("ACERO"    ("9" 1.67776 1.60336) ("13" 0.51999 0.49685) ("19" 0.0321 0.03067) ("25" 0.00984 0.00941))
    ("COBRE"    ("9" 3.2943 3.13185)  ("13" 1.00724 0.95757) ("19" 0.0416 0.03955) ("25" 0.01096 0.01042))
    ("MULTICAPA" ("9" 1.7118 1.6369)  ("13" 0.49291 0.47105) ("19" 0.04046 0.03866) ("25" 0.01178 0.01126))))

;; Aparatos de gas L.P. típicos (nombre abreviatura consumo m3/h) - Coflex PRO Gas
(setq *ihs-aparatos*
  '(("Estufa 4 quemadores"                  "EST"  0.2876)
    ("Estufa 4 quemadores y horno"          "EST"  0.5578)
    ("Estufa 4 Q, comal, horno y asador"    "EST"  0.7561)
    ("Parrilla 1 quemador"                  "PAR"  0.0719)
    ("Horno"                                "HOR"  0.1983)
    ("Calentador de almacenamiento 100 L"   "CAL"  0.7212)
    ("Calentador de almacenamiento 200 L"   "CAL"  0.8887)
    ("Calentador de paso 4 L/min"           "CAP"  2.8855)
    ("Calentador de paso 7 L/min"           "CAP"  4.4158)
    ("Calentador de paso 16 L/min"          "CAP"  6.181)
    ("Secadora de ropa doméstica"           "SEC"  1.0241)
    ("Calefactor"                           "CLF"  0.3091)
    ("Otro (capturar consumo)"              "AP"   0.0)))

;;; Trayectoria de tubería a presión (nomenclatura de planos: TAF/LO, TAF/PS, SAF/MR)
(setq *ihs-via* '(("" "Sin indicar") ("LO" "Por losa") ("PS" "Por piso") ("MR" "Por muro") ("PL" "Por plafón") ("EN" "Enterrada")))
