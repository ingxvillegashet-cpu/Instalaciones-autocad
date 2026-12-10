;;; ===========================================================================
;;;  PUENTE CON EL MOTOR DE CÁLCULO «INSTALACIONES NTC» (ida y vuelta)
;;;   IHSNIVELES  : marcos de planta (nivel, elevación, altura, punto base común)
;;;   IHSMOTOR    : ubicación de ihs_puente.exe (o ihs_puente.py + Python)
;;;   IHSCALCULAR : exporta la red, calcula con el motor y regresa diámetros,
;;;                 registros, presiones y mensajes al plano; memoria Word y .hidro
;;; ===========================================================================

;;; Sistemas IHS -> motor: (clave-IHS sis-motor retorno)
(setq *ihs-pz-sis*
  '(("AF" "af" nil) ("AC" "ac" nil) ("RAC" "ac" T) ("SAN" "san" nil) ("JAB" "san" nil)
    ("PLU" "pluv" nil) ("GLP" "gas" nil) ("GN" "gas" nil) ("PCI" "pci" nil)))

;;; Símbolos IHS -> elemento del motor: (bloque clase clave sistema)
;;; clase F fuente, M mueble, A accesorio, R regulador, C columna (sube/baja)
(setq *ihs-pz-simb*
  '(("IHS_TINACO" F "tinaco" "af") ("IHS_CIST" F "cisterna" "af") ("IHS_HIDRO" F "hidro" "af")
    ("IHS_BOMBA" F "hidro" "af") ("IHS_TOMA" F "toma" "af") ("IHS_VARED" F "descarga" "")
    ("IHS_CARCAMO" F "carcamo" "san") ("IHS_POZOABS" F "descarga" "pluv") ("IHS_DESPLU" F "descarga" "pluv") ("IHS_TANQUE" F "tanque" "gas")
    ("IHS_CILINDRO" F "tanque" "gas") ("IHS_MEDGAS" F "medidor" "gas") ("IHS_BOMBACI" F "bomba" "pci")
    ("IHS_CALENT" M "cal_d" "") ("IHS_COL" M "col" "") ("IHS_COLPL" M "col_pl" "") ("IHS_REJILLA" M "col_pl" "") ("IHS_GABCI" M "hidr" "")
    ("IHS_VCOMP" A "v_comp" "") ("IHS_VESF" A "v_esf" "") ("IHS_VCHK" A "v_check" "")
    ("IHS_VGLOB" A "v_globo" "") ("IHS_VRP" A "v_red" "") ("IHS_MED" A "medidor" "af")
    ("IHS_FILTRO" A "filtro" "") ("IHS_MEDGASN" A "llave_g" "gas") ("IHS_VGAS" A "llave_g" "gas") ("IHS_POZO" A "registro" "san")
    ("IHS_REGUL2" R "regulador" "gas") ("IHS_REGUL1" R "regulador" "gas") ("IHS_REGUL12" R "regulador" "gas") ("IHS_BOMBAREC" A "bomba_rec" "ac")
    ("IHS_SUBE" C "" "") ("IHS_BAJA" C "" "") ("IHS_BAN" C "" "san") ("IHS_BAJ" C "" "san")
    ("IHS_BAP" C "" "pluv")))

(defun ihs:pz-simb (n)
  (cond ((assoc n *ihs-pz-simb*))
        ;; registro sin sistema: el motor lo pone en el albañal (sanitario o pluvial) que pase por él
        ((wcmatch n "IHS_REG#*") (list n 'A "registro" ""))))

;;; ---------------------------------------------------------------------------
;;;  Utilerías JSON / texto
;;; ---------------------------------------------------------------------------
(defun ihs:jnum (x / s)
  (setq s (rtos (float x) 2 4))
  (cond ((= (substr s 1 1) ".") (strcat "0" s))
        ((wcmatch s "-.*") (strcat "-0" (substr s 2)))
        (T s)))
;; cadena JSON: escapa \ y " carácter a carácter
(defun ihs:jesc (s / r c)
  (setq r "")
  (foreach c (vl-string->list (if s s ""))
    (setq r (strcat r (cond ((= c 92) "\\\\") ((= c 34) "\\\"") ((< c 32) " ") (T (chr c))))))
  (strcat "\"" r "\""))
;; objeto JSON a partir de ((clave . valor) ...): valor cadena, número, T/nil o "@texto-crudo"
(defun ihs:jobj (al / l v)
  (foreach p al
    (setq v (cdr p))
    (setq l (cons (strcat (ihs:jesc (car p)) ":"
                          (cond ((numberp v) (ihs:jnum v))
                                ((= v T) "true")
                                ((not v) "false")
                                ((and (= (type v) 'STR) (= (substr v 1 1) "@")) (substr v 2))
                                (T (ihs:jesc v))))
                  l)))
  (strcat "{" (ihs:join (reverse l) ",") "}"))

;;; ---------------------------------------------------------------------------
;;;  NIVELES: marcos de planta
;;;  xdata IHS_NIV: (1000 id)(1000 nombre)(1040 elev)(1040 altura)(1010 base)
;;; ---------------------------------------------------------------------------
(defun ihs:niv-datos (e / x mn mx o)
  (setq x (cdr (assoc "IHS_NIV" (cdr (assoc -3 (entget e '("IHS_NIV")))))))
  (if x
    (progn
      (setq o (vlax-ename->vla-object e))
      (vla-getboundingbox o 'mn 'mx)
      (list e (cdr (nth 0 x)) (cdr (nth 1 x)) (cdr (nth 2 x)) (cdr (nth 3 x)) (cdr (nth 4 x))
            (vlax-safearray->list mn) (vlax-safearray->list mx)))))

;; lista de niveles (ename id nombre elev altura base min max), ordenada por elevación
(defun ihs:niveles (/ ss i r d)
  (if (not (tblsearch "APPID" "IHS_NIV")) (regapp "IHS_NIV"))
  (if (setq ss (ssget "_X" '((410 . "Model") (-3 ("IHS_NIV")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (if (setq d (ihs:niv-datos (ssname ss i))) (setq r (cons d r)))
        (setq i (1+ i)))))
  (vl-sort r '(lambda (a b) (< (nth 3 a) (nth 3 b)))))

;; nivel que contiene el punto p (WCS). Sin marcos: nivel único con base 0,0
(defun ihs:nivel-de (p nivs / r)
  (if (not nivs)
    (list nil "N1" "Planta" 0.0 2.8 '(0.0 0.0 0.0) nil nil)
    (progn
      (foreach n nivs
        (if (and (not r)
                 (<= (car (nth 6 n)) (car p) (car (nth 7 n)))
                 (<= (cadr (nth 6 n)) (cadr p) (cadr (nth 7 n))))
          (setq r n)))
      r)))

;; coordenada relativa al punto base del nivel, en metros
(defun ihs:pz-xy (p n / b u)
  (setq b (nth 5 n) u (ihs:u))
  (list (/ (- (car p) (car b)) u) (/ (- (cadr p) (cadr b)) u)))
;; de metros relativos a coordenada del dibujo
(defun ihs:pz-dib (x y n / b u)
  (setq b (nth 5 n) u (ihs:u))
  (list (+ (car b) (* x u)) (+ (cadr b) (* y u)) 0.0))

(defun c:IHSNIVELES (/ op e nivs n nom elev alt base p1 p2 lay)
  (ihs:start '())
  (if (not (tblsearch "APPID" "IHS_NIV")) (regapp "IHS_NIV"))
  (setq nivs (ihs:niveles))
  (princ (strcat "\nNiveles definidos: " (itoa (length nivs))))
  (foreach n nivs
    (princ (strcat "\n  " (nth 1 n) "  " (nth 2 n) "  NPT " (ihs:nivstr (nth 3 n))
                   "  entrepiso " (rtos (nth 4 n) 2 2) " m")))
  (initget "Nuevo Borrar Salir")
  (setq op (getkword "\nMarcos de planta para el cálculo [Nuevo/Borrar/Salir] <Nuevo>: "))
  (if (not op) (setq op "Nuevo"))
  (cond
    ((= op "Nuevo")
     (princ "\nCada planta (baja, alta, azotea...) va dentro de un marco. Todas deben tener el MISMO punto base")
     (princ "\n(por ejemplo la intersección de ejes A-1) para que las subidas y bajadas coincidan entre niveles.")
     (initget "Dibujar")
     (setq e (entsel "\nSeleccione el marco de la planta (polilínea cerrada) o [Dibujar] <Dibujar>: "))
     (if (or (not e) (= e "Dibujar"))
       (if (and (setq p1 (getpoint "\nPrimera esquina del marco: "))
                (setq p2 (getcorner p1 "\nEsquina opuesta: ")))
         (progn
           (setq lay (ihs:capa-extra "I-MARCOS"))
           (vl-catch-all-apply 'vla-put-plottable
             (list (vla-item (vla-get-layers (ihs:doc)) lay) :vlax-false))
           (setq e (ihs:rect (ihs:w p1) (ihs:w p2) lay)))
         (setq e nil))
       (setq e (car e)))
     (if (and e (= (cdr (assoc 0 (entget e))) "LWPOLYLINE"))
       (progn
         (setq n (1+ (length nivs)))
         (setq nom (getstring T (strcat "\nNombre del nivel <Nivel " (itoa n) ">: ")))
         (if (= nom "") (setq nom (strcat "Nivel " (itoa n))))
         (setq elev (getreal (strcat "\nElevación del piso terminado (m) <"
                                     (rtos (if nivs (+ (nth 3 (last nivs)) (nth 4 (last nivs))) 0.0) 2 2) ">: ")))
         (if (not elev) (setq elev (if nivs (+ (nth 3 (last nivs)) (nth 4 (last nivs))) 0.0)))
         (setq alt (getreal "\nAltura de entrepiso (m) <2.80>: "))
         (if (not alt) (setq alt 2.8))
         (setq base (getpoint "\nPunto base común de esta planta (mismo eje en todas): "))
         (if base
           (progn
             (setq base (ihs:w base))
             (entmod (append (entget e)
                             (list (list -3 (list "IHS_NIV" (cons 1000 (strcat "N" (itoa n))) (cons 1000 nom)
                                                  (cons 1040 elev) (cons 1040 alt) (cons 1010 base))))))
             (ihs:txt (list (car base) (+ (cadr base) (* 3.0 (ihs:fe)))) (ihs:txh) 0.0
                      (strcat "BASE " nom " NPT " (ihs:nivstr elev)) (ihs:capa-extra "I-MARCOS") "BL")
             ;; marca en el punto base: círculo con cruz
             (ihs:circ base (* 1.5 (ihs:fe)) (ihs:capa-extra "I-MARCOS"))
             (ihs:ln (polar base pi (* 2.5 (ihs:fe))) (polar base 0.0 (* 2.5 (ihs:fe))) (ihs:capa-extra "I-MARCOS"))
             (ihs:ln (polar base (* 1.5 pi) (* 2.5 (ihs:fe))) (polar base (/ pi 2) (* 2.5 (ihs:fe))) (ihs:capa-extra "I-MARCOS"))
             (princ (strcat "\nNivel «" nom "» guardado.")))))
       (if e (princ "\nEl marco debe ser una polilínea (LWPOLYLINE)."))))
    ((= op "Borrar")
     (if (setq e (car (entsel "\nSeleccione el marco a quitar de los niveles: ")))
       (progn
         (entmod (append (entget e) (list (list -3 (list "IHS_NIV")))))
         (princ "\nMarco quitado de los niveles.")))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  MOTOR: ubicación del puente
;;; ---------------------------------------------------------------------------
;; carpeta donde está IHS.lsp (o la versión ANSI), p. ej. ...\IHS.bundle\Contents
(defun ihs:dir-ihs (/ f)
  (if (setq f (cond ((findfile "IHS.lsp")) ((findfile "IHS_AutoCAD2017-2020.lsp"))))
    (vl-filename-directory f)
    ""))

;; primer archivo que exista de la lista de nombres, dentro de la carpeta de IHS y su subcarpeta motor
(defun ihs:buscar-junto (nombres / d r)
  (setq d (ihs:dir-ihs))
  (if (/= d "")
    (foreach sub '("\\motor\\dist\\" "\\motor\\" "\\dist\\" "\\")
      (foreach n nombres
        (if (not r) (setq r (findfile (strcat d sub n)))))))
  r)

(defun ihs:motor (/ m)
  (setq m (ihs:reg-get "MOTOR" ""))
  (if (or (= m "") (not (findfile m)))
    (setq m (cond ((ihs:buscar-junto '("ihs_puente.exe")))
                  ((findfile "ihs_puente.exe"))
                  ((ihs:buscar-junto '("ihs_puente.py")))
                  ((findfile "ihs_puente.py")) (T ""))))
  m)

(defun ihs:motor-elegir (/ f py)
  (princ (strcat "\nMotor actual: " (if (= (ihs:motor) "") "(no encontrado)" (ihs:motor))))
  (if (setq f (getfiled "Ubique ihs_puente.exe (o ihs_puente.py)" (ihs:motor) "exe;py" 8))
    (progn
      (ihs:reg-put "MOTOR" f)
      (if (wcmatch (strcase f) "*.PY")
        (progn
          (setq py (getstring T (strcat "\nComando de Python <" (ihs:reg-get "PYTHON" "python") ">: ")))
          (if (/= py "") (ihs:reg-put "PYTHON" py))))
      (princ (strcat "\nMotor: " f))))
  (ihs:motor))
(defun c:IHSMOTOR () (ihs:start '()) (ihs:motor-elegir) (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  EXPORTAR LA RED
;;; ---------------------------------------------------------------------------
(defun ihs:pz-exportar (ruta nivs / fh ss i e d sm segs k n p q l ent fuera rep blk nm a at sis cl
                                    hay-gn first x)
  (setq fh (ihs:open ruta "w") rep (list 0 0 0) fuera 0)
  (write-line (strcat "{\"nombre\":" (ihs:jesc (ihs:cfg "PROY" "Proyecto AutoCAD")) ",") fh)
  ;; niveles
  (write-line (strcat "\"niveles\":["
                      (ihs:join (mapcar '(lambda (n)
                                           (ihs:jobj (list (cons "id" (nth 1 n)) (cons "nombre" (nth 2 n))
                                                           (cons "elev" (nth 3 n)) (cons "altura" (nth 4 n)))))
                                        (if nivs nivs (list (ihs:nivel-de '(0 0) nil))))
                                ",")
                      "],")
              fh)
  ;; tuberías
  (write-line "\"tramos\":[" fh)
  (setq first T)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,POLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (or (not *ihs-pz-sel*) (ssmemb e *ihs-pz-sel*))
                 (setq d (ihs:getdata e)) (setq sm (assoc (car d) *ihs-pz-sis*))
                 (/= (nth 5 d) "SUM"))                       ; el suministro municipal no se calcula
          (progn
            (if (= (car d) "GN") (setq hay-gn T))
            (setq segs (ihs:segmentos e) k 0)
            (if (setq n (ihs:nivel-de (nth 1 (car segs)) nivs))
              (progn
                (foreach s segs
                  (setq p (ihs:pz-xy (nth 0 s) n) q (ihs:pz-xy (nth 2 s) n))
                  (write-line
                    (strcat (if first "" ",")
                            (ihs:jobj (list (cons "ref" (cdr (assoc 5 (entget e)))) (cons "seg" k)
                                            (cons "sis" (cadr sm)) (cons "ret" (caddr sm))
                                            (cons "mat" (nth 1 d)) (cons "diam" (nth 2 d)) (cons "fijo" (ihs:fijo-p e))
                                            (cons "pend" (if (ihs:grav-p (car d)) (nth 3 d) 0.0))
                                            (cons "nivel" (nth 1 n))
                                            (cons "x1" (car p)) (cons "y1" (cadr p))
                                            (cons "x2" (car q)) (cons "y2" (cadr q)))))
                    fh)
                  (setq first nil k (1+ k)))
                (setq rep (list (1+ (car rep)) (cadr rep) (caddr rep))))
              (setq fuera (1+ fuera))))))))
  (write-line "]," fh)
  ;; bloques: muebles, fuentes, accesorios, reguladores, columnas
  (setq ent (list nil nil nil nil nil))   ; M F A R C (cadenas JSON)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (setq nm (strcase (ihs:blk-ihs e)) p (cdr (assoc 10 (entget e))))
        (if (and (or (not *ihs-pz-sel*) (ssmemb e *ihs-pz-sel*))
                 (or (member nm '("IHS_SAM" "IHS_APGAS")) (setq blk (ihs:pz-simb nm)))
                 (setq n (ihs:nivel-de p nivs)))
          (progn
            (setq q (ihs:pz-xy p n)
                  at (list (cons "ref" (cdr (assoc 5 (entget e)))) (cons "nivel" (nth 1 n))
                           (cons "x" (car q)) (cons "y" (cadr q))))
            (cond
              ((= nm "IHS_SAM")
               (setq a (ihs:getatts e))
               (setq k (cond ((cdr (assoc "ABR" a))) ((cdr (assoc "MUEBLE" a))) ("")))
               (if (/= k "")
                 (setq ent (ihs:subst-nth 0 ent
                             (ihs:jobj (append at (list (cons "tipo" (strcat "IHS:" k))
                                                        (cons "id" (cond ((cdr (assoc "ID" a))) ("")))
                                                        (cons "sal" (cond ((cdr (assoc "TIPO" a))) ("")))
                                                        (cons "eq" (cond ((ihs:eq-get e)) ("")))
                                                        (cons "h" (if (> (ihs:att# a "H") 0) (ihs:att# a "H") "")))
                                                  ;; calentador escogido antes (ventana de calentadores)
                                                  (if (setq x (ihs:bom-val (ihs:bom-get e) "SEL" nil)) (list (cons "sel" x)))))))))
              ((= nm "IHS_APGAS")
               (setq a (ihs:getatts e))
               (setq ent (ihs:subst-nth 0 ent
                           (ihs:jobj (append at
                                       (list (cons "tipo" (strcat "GAS:" (cond ((cdr (assoc "APA" a))) ("AP"))))
                                             (cons "props"
                                                   (strcat "@" (ihs:jobj
                                                     (append (if (> (ihs:att# a "CONS") 0)
                                                               (list (cons "q_m3h" (ihs:att# a "CONS"))))
                                                             (list (cons "desc" (cond ((cdr (assoc "DESC" a))) (""))))))))))))))
              ((= (cadr blk) 'M)
               ;; el símbolo de calentador manda su tipo / capacidad («PASO 16 L/MIN», «DEPOSITO 114 L»)
               (setq ent (ihs:subst-nth 0 ent (ihs:jobj (append at (list (cons "tipo" (caddr blk))
                                                                     (cons "eq" (cond ((cdr (assoc "TIPO" (ihs:getatts e)))) (""))))
                                                                 (if (setq x (ihs:bom-val (ihs:bom-get e) "SEL" nil)) (list (cons "sel" x)))
                                                                 ;; coladera pluvial o rejilla: área que capta (m2)
                                                                 (if (setq x (ihs:area-get e))
                                                                   (list (cons "props" (strcat "@" (ihs:jobj (list (cons "area" x))))))))))))
              ((= (cadr blk) 'F)
               (setq a (ihs:getatts e))
               (setq ent (ihs:subst-nth 1 ent
                           (ihs:jobj (append at (list (cons "clave" (caddr blk)) (cons "sis" (cadddr blk))
                                                      (cons "props" (strcat "@" (ihs:pz-bombas a e))))
                                             ;; toma con presión disponible capturada (m.c.a.)
                                             (if (and (= nm "IHS_TOMA") (> (ihs:pres-mca (cdr (assoc "PRES" a))) 0))
                                               (list (cons "p0" (ihs:pres-mca (cdr (assoc "PRES" a)))))))))))
              ((= (cadr blk) 'A)
               (setq ent (ihs:subst-nth 2 ent (ihs:jobj (append at (list (cons "acc" (caddr blk))
                                                                     (cons "sis" (cadddr blk)))
                                                                 ;; registro: medida interior escogida (cm)
                                                                 (if (wcmatch nm "IHS_REG#*")
                                                                   (append (list (cons "medida" (car (ihs:str2lst (substr nm 8) "_"))))
                                                                           (if (setq x (ihs:reg-num e)) (list (cons "nombre" x))))))))))
              ((= (cadr blk) 'R)
               (setq ent (ihs:subst-nth 3 ent (ihs:jobj (append at (list (cons "etapa" (cond ((= nm "IHS_REGUL1") 0) ((= nm "IHS_REGUL12") 2) (T 1)))))))))
              ((= (cadr blk) 'C)
               (setq a (ihs:getatts e))
               (setq ent (ihs:subst-nth 4 ent
                           (ihs:jobj (append at (list (cons "nombre" (ihs:col-nombre nm
                                                                       (cond ((cdr (assoc "NUM" a)))
                                                                             ((cdr (assoc "COL" a)))
                                                                             (T ""))))
                                                      (cons "sis" (cadddr blk)))))))))
            (setq rep (list (car rep) (1+ (cadr rep)) (caddr rep))))))))
  (write-line (strcat "\"muebles\":[" (ihs:join (reverse (nth 0 ent)) ",") "],") fh)
  (write-line (strcat "\"fuentes\":[" (ihs:join (reverse (nth 1 ent)) ",") "],") fh)
  (write-line (strcat "\"accesorios\":[" (ihs:join (reverse (nth 2 ent)) ",") "],") fh)
  (write-line (strcat "\"reguladores\":[" (ihs:join (reverse (nth 3 ent)) ",") "],") fh)
  (write-line (strcat "\"columnas\":[" (ihs:join (reverse (nth 4 ent)) ",") "],") fh)
  ;; parámetros y opciones
  (write-line (strcat "\"parametros\":"
                      (ihs:jobj (append (ihs:crit-pares)
                                        (list (cons "gas_tipo" (if hay-gn 1 0))
                                              (cons "gas_medidor" (if (ihs:cfg "GASMED" nil) 1 0))
                                              ;; baja presión: 0 = Dr. Pole (NOM-004), 1 = Renouard lineal
                                              (cons "gas_metodo_baja" (if (ihs:cfg "GASREN" nil) 1 0))
                                              (cons "pmin_proy" (ihs:cfg "PMINPROY" 0.0)))
                                        (ihs:pz-alm)))
                      ",")
              fh)
  (write-line (strcat "\"opciones\":"
                      (ihs:jobj (list (cons "tol" (ihs:cfg "PZTOL" 0.02)) (cons "radio" (ihs:cfg "PZRADIO" 0.5))))
                      "}")
              fh)
  (close fh)
  (list (car rep) (cadr rep) fuera))

;; almacenamiento: habitantes = habitantes por departamento × departamentos (0 = contar las claves D-xx
;; de los IDs de los muebles), dotación y días de reserva. Sin dato se deja el del motor.
(defun ihs:deptos-contar (/ ss i e id p l)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (or (not *ihs-pz-sel*) (ssmemb e *ihs-pz-sel*))
                 (= (ihs:blk-ihs e) "IHS_SAM")
                 (setq id (cdr (assoc "ID" (ihs:getatts e))))
                 (setq p (vl-string-search " " id)))
          (progn
            (setq id (strcase (vl-string-trim " " (substr id (+ p 2)))))
            (if (and (/= id "") (not (member id l))) (setq l (cons id l))))))))
  (length l))
;; uso de cada zona para el almacenamiento: 0 vivienda, 1 comercio (m²), 2 oficinas (personas), 3 otro
(setq *ihs-usos* '(("Vivienda" 0 nil nil) ("Comercio" 1 "Área comercial (m²)" 6.0)
                   ("Oficinas" 2 "Número de personas (empleados)" 50.0) ("Otro" 3 "Número de usuarios" 100.0)))
(defun ihs:zona-k (pre zona) (strcat pre "_" (strcase zona)))
(defun ihs:zona-datos (zona / k uso u zl)
  (setq k (ihs:cfg (ihs:zona-k "ZUSO" zona) "Vivienda"))
  (initget "Vivienda Comercio OFicinas OTro")
  (setq uso (ihs:kw (getkword (strcat "
Uso de " zona " para la dotación [Vivienda/Comercio/OFicinas/OTro] <" k ">: "))
                    '("Oficinas" "Otro")))
  (if (not uso) (setq uso k))
  (ihs:setcfg (ihs:zona-k "ZUSO" zona) uso)
  (setq u (assoc uso *ihs-usos*))
  (if (caddr u)
    (progn
      (ihs:pedir-num (strcat "
" (caddr u)) (ihs:zona-k "ZCANT" zona) 1.0)
      (ihs:pedir-num (strcat "
Dotación (" (cdr (assoc (cadr u) '((1 . "l/m²/día") (2 . "l/persona/día") (3 . "l/usuario/día"))))
                             ")") (ihs:zona-k "ZDOT" zona) (cadddr u))))
  (ihs:pedir-txt "
Cisterna que abastece esta zona (las zonas con la misma cisterna suman su consumo)"
                 (ihs:zona-k "ZCIS" zona) "Cisterna 1")
  (setq zl (ihs:cfg "ZONAS" nil))
  (if (not (listp zl)) (setq zl nil))
  (if (not (member (strcase zona) zl)) (ihs:setcfg "ZONAS" (cons (strcase zona) zl))))
;; consumo de las otras zonas que comparten la cisterna de esta zona (L/día)
(defun ihs:zona-extra (zona / cis tot zl)
  (setq cis (strcase (ihs:cfg (ihs:zona-k "ZCIS" zona) "Cisterna 1")) tot 0.0 zl (ihs:cfg "ZONAS" nil))
  (if (listp zl)
    (foreach z zl
      (if (and (/= z (strcase zona)) (= (strcase (ihs:cfg (ihs:zona-k "ZCIS" z) "Cisterna 1")) cis))
        (setq tot (+ tot (ihs:cfg (ihs:zona-k "ZCONS" z) 0.0))))))
  tot)
(defun ihs:pz-alm (/ hab nd r u zona ex)
  (setq zona *ihs-pz-zona*
        u (if zona (assoc (ihs:cfg (ihs:zona-k "ZUSO" zona) "Vivienda") *ihs-usos*)))
  (if (and u (caddr u))
    (progn
      (setq r (list (cons "alm_uso" (cadr u))
                    (cons "alm_usuarios" (ihs:cfg (ihs:zona-k "ZCANT" zona) 1.0))
                    (cons "alm_dotacion" (ihs:cfg (ihs:zona-k "ZDOT" zona) (cadddr u)))))
      (princ (strcat "
Almacenamiento de " zona " (" (car u) "): " (ihs:num-txt (cdr (nth 1 r))) " × "
                     (ihs:num-txt (cdr (nth 2 r))) " = " (ihs:num-txt (* (cdr (nth 1 r)) (cdr (nth 2 r)))) " L/día.")))
    (progn
      (setq hab (ihs:cfg "HABDEP" 0.0) nd (if zona 0 (ihs:cfg "NDEP" 0)))
      (if (and hab (> hab 0))
        (progn
          (if (or (not nd) (<= nd 0)) (setq nd (max 1 (ihs:deptos-contar))))
          (setq r (list (cons "alm_usuarios" (* hab nd))))
          (princ (strcat "
Almacenamiento: " (ihs:num-txt hab) " habitantes × " (itoa nd) " departamento(s) = "
                         (ihs:num-txt (* hab nd)) " habitantes."))))
      (if (and (ihs:cfg "DOTACION" nil) (> (ihs:cfg "DOTACION" 0) 0)) (setq r (cons (cons "alm_dotacion" (ihs:cfg "DOTACION" 150.0)) r)))))
  (if (and zona (> (setq ex (ihs:zona-extra zona)) 0))
    (progn
      (setq r (cons (cons "alm_extra" ex) r))
      (princ (strcat "
La misma cisterna abastece otras zonas: +" (ihs:num-txt ex) " L/día."))))
  (if (and (ihs:cfg "DIASRES" nil) (> (ihs:cfg "DIASRES" 0) 0)) (setq r (cons (cons "alm_dias" (ihs:cfg "DIASRES" 2.0)) r)))
  r)
;; guarda el consumo de la zona calculada y muestra el total de su cisterna
(defun ihs:zona-guardar (l / zona d cis tot zl txt)
  (setq zona *ihs-pz-zona* d (atof (nth 1 l)))
  (if zona
    (progn
      (ihs:setcfg (ihs:zona-k "ZCONS" zona) d)
      (setq cis (ihs:cfg (ihs:zona-k "ZCIS" zona) "Cisterna 1") tot 0.0 zl (ihs:cfg "ZONAS" nil) txt "")
      (if (listp zl)
        (foreach z zl
          (if (= (strcase (ihs:cfg (ihs:zona-k "ZCIS" z) "Cisterna 1")) (strcase cis))
            (setq tot (+ tot (ihs:cfg (ihs:zona-k "ZCONS" z) 0.0))
                  txt (strcat txt "
    " z ": " (ihs:num-txt (ihs:cfg (ihs:zona-k "ZCONS" z) 0.0)) " L/día")))))
      (princ (strcat "
Consumo diario de " cis ":" txt "
    Total: " (ihs:num-txt tot) " L/día ("
                     (ihs:num-txt (* tot (ihs:cfg "DIASRES" 2.0))) " L con " (ihs:num-txt (ihs:cfg "DIASRES" 2.0))
                     " días de reserva)."
                     "
    Las zonas que aún no se calculan no aparecen; calcúlelas y vuelva a calcular esta para sumar todo.")))
    (princ (strcat "
Consumo diario del dibujo: " (nth 1 l) " L/día."))))

;; datos de bombeo capturados en el símbolo (succión, número de bombas, arreglo, reserva)
(defun ihs:pz-bombas (a e / r v b c)
  (foreach x '(("HSUCC" . "h_succ") ("NBOMBAS" . "n_bombas") ("ARREGLO" . "arreglo") ("RESERVA" . "reserva"))
    (if (and (cdr (assoc (car x) a)) (/= (cdr (assoc (car x) a)) ""))
      (setq r (cons (cons (cdr x) (atof (cdr (assoc (car x) a)))) r))))
  (if (and (setq v (cdr (assoc "HP" a))) (> (setq v (ihs:hp-num v)) 0))
    (setq r (cons (cons "hp_col" v) r)))
  ;; control, tipo y fases de la bomba; agua y estación SAR del cárcamo (XDATA IHS_BOM)
  (if (and e (setq b (ihs:bom-get e)))
    (progn
      (setq c (ihs:bom-val b "CTRL" nil))
      (if c (setq r (cons (cons "control" (strcase c T)) r)))
      (if (setq c (ihs:bom-val b "TIPO" nil)) (setq r (cons (cons "tipo" c) r)))
      (if (setq c (ihs:bom-val b "AGUA" nil)) (setq r (cons (cons "agua" (strcase c T)) r)))
      (if (setq c (ihs:bom-val b "SEL" nil)) (setq r (cons (cons "modelo" c) r)))
      (foreach x '(("PAJ" . "p_ajuste") ("FASES" . "fases") ("SAR" . "sar"))
        (if (setq c (ihs:bom-val b (car x) nil)) (setq r (cons (cons (cdr x) (atof c)) r))))))
  (ihs:jobj (reverse r)))

;; «1/2 HP» -> 0.5, «1 1/2 HP» -> 1.5, «3 HP» -> 3.0, «0.75 kW» -> 1.0 (en HP)
(defun ihs:hp-num (s / l n kw)
  (setq s (strcase (vl-string-trim " " s)) kw (wcmatch s "*KW*"))
  (setq s (vl-string-trim " " (ihs:subst-all "" "HP" (ihs:subst-all "" "KW" s))))
  (setq n 0.0)
  (foreach x (ihs:str2lst s " ")
    (setq n (+ n (if (setq l (vl-string-search "/" x))
                   (if (> (atof (substr x (+ l 2))) 0) (/ (atof (substr x 1 l)) (atof (substr x (+ l 2)))) 0.0)
                   (atof x)))))
  (if kw (/ n 0.7457) n))

;; texto de potencia comercial: 0.5 -> «1/2 HP»
(defun ihs:hp-de-num (x / f)
  (setq f '((0.25 . "1/4") (0.33 . "1/3") (0.5 . "1/2") (0.75 . "3/4") (1.5 . "1 1/2")))
  (strcat (cond ((cdr (car (vl-remove-if-not '(lambda (p) (equal (car p) x 0.02)) f)))) ((ihs:num-txt x))) " HP"))

;;; ventana de aviso con lista, instrucción y botones [acción / Seguir / Cancelar].
;;; Devuelve "accion", "seguir" o nil (Cancelar).
(defun ihs:dlg-aviso (tit lineas ins1 ins2 accion / id r)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_aviso" id)) (exit))
  (set_tile "tit" tit)
  (ihs:fill "lst" lineas)
  (set_tile "ins1" (if ins1 ins1 ""))
  (set_tile "ins2" (if ins2 ins2 ""))
  (if accion (set_tile "accion" accion) (mode_tile "accion" 1))
  (action_tile "accion" "(setq r \"accion\") (done_dialog 1)")
  (action_tile "seguir" "(setq r \"seguir\") (done_dialog 1)")
  (action_tile "cancel" "(setq r nil) (done_dialog 0)")
  (start_dialog)
  (unload_dialog id)
  r)

;;; Antes de calcular: salidas a mueble con el texto del plano (MUEBLE) distinto del ID oculto que va al cálculo
(defun ihs:pz-revisar-ids (/ ss i e a mu id l malos r)
  (setq ss (if *ihs-pz-sel* *ihs-pz-sel* (ssget "_X" '((0 . "INSERT") (66 . 1)))) r T)
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (= (cdr (assoc 0 (entget e))) "INSERT") (= (ihs:blk-ihs e) "IHS_SAM"))
          (progn
            (setq a (ihs:getatts e) mu (cdr (assoc "MUEBLE" a)) id (cdr (assoc "ID" a)))
            (if (and mu id (/= (strcase (vl-string-trim " " mu)) (strcase (vl-string-trim " " id))))
              (setq malos (cons (list e mu id) malos))))))))
  (if malos
    (progn
      (setq l (mapcar '(lambda (x) (strcat "En el plano: " (cadr x) "      Para el cálculo: " (caddr x))) malos))
      (setq r (if *ihs-api*
                (ihs:api-ids malos l)
                (ihs:dlg-aviso
                (strcat (itoa (length malos)) " salida(s) a mueble con el texto del plano distinto de su ID")
                l
                "El cálculo y la memoria usan el ID. Corrija con IHSCLAVE: seleccione la salida y vuelva a escribir la clave."
                "«Corregir ahora» pone en el ID lo que se ve en el plano."
                "Corregir ahora")))
      (cond
        ((= r "accion")
         (foreach x malos
           (ihs:setatts (car x) (list (cons "ID" (strcase (vl-string-trim " " (cadr x)))))))
         (princ (strcat "\n" (itoa (length malos)) " ID(s) corregido(s) con el texto del plano."))
         (setq r T))
        ((= r "seguir") (setq r T))
        (T (princ "\nCálculo cancelado para revisar las claves.") (setq r nil)))))
  r)

;;; rótulo MText con el equipo que eligió el cálculo: se crea una vez abajo del símbolo, en su capa; después
;;; cada cálculo solo cambia el texto (se respeta dónde lo movió el usuario, el ancho y los renglones)
(defun ihs:pz-rotulo-bomba (e txt / b m p lay a v o)
  (if (and e (entget e) txt (/= txt ""))
    (progn
      ;; con el MText ya no hace falta el texto previo del símbolo (EQUIPO): se vacía
      (if (and (setq v (cdr (assoc "EQUIPO" (ihs:getatts e)))) (/= v ""))
        (ihs:setatts e (list (cons "EQUIPO" ""))))
      (setq b (ihs:bom-get e) m (ihs:de-handle (ihs:bom-val b "ROT" nil)))
      (if (and m (= (cdr (assoc 0 (entget m))) "MTEXT"))
        (progn
          (setq o (vlax-ename->vla-object m))
          (ihs:capa-desbloquear (vla-get-layer o))
          (vla-put-textstring o txt))
        (progn
          (setq p (cdr (assoc 10 (entget e))) lay (cdr (assoc 8 (entget e))))
          (setq m (ihs:mtxt (list (car p) (- (cadr p) (* 4.0 (ihs:txh))) 0.0) (ihs:txh) 0.0 txt lay))
          (ihs:bom-put e (ihs:bom-cambiar b "ROT" (ihs:handle m)))
          (princ "\nRótulo del equipo puesto abajo del símbolo (MText): muévalo y acomódelo como quiera; al recalcular solo se actualiza su texto."))))))

;;; ventana para escoger la bomba del proyecto entre las que cumplen. ops: renglones OPC ordenados.
;;; Devuelve el renglón escogido (la primera si se cierra con «Dejar la primera»).
(defun ihs:dlg-bombas (b ops / id r)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_bombas" id)) (exit))
  (if (= (nth 2 b) "CAL")
    ;; calentador: BOMBA|ref|CAL|||requerido|unidad|...
    (progn
      (set_tile "tit" "Calentadores que cumplen (primero los de gas, del más chico al más grande; luego los eléctricos)")
      (set_tile "req" (strcat "Requerido por el sistema:  " (nth 5 b) " " (nth 6 b)))
      (ihs:fill "hdr" (list "Modelo\tEnergía\tCapacidad\t% de lo requerido\tPotencia\t\t\tSerie"))
      (set_tile "info1" "% de lo requerido: capacidad del calentador contra lo que pide el sistema (100 % es exacto).")
      (set_tile "info2" "El que escoja queda en el rótulo del plano y en la memoria. Para volver a escoger: IHSCALENTADOR y recalcular."))
    (progn
  (set_tile "tit" (strcat "Bombas que cumplen para " (if (/= (nth 7 b) "") "este equipo" "el equipo")
                          "  (ordenadas de la más ajustada a la más sobrada)"))
  (set_tile "req" (strcat "Requerido por el sistema:  Q = " (nth 5 b) " l/s (" (rtos (* 60.0 (atof (nth 5 b))) 2 0)
                          " l/min)   CDT = " (nth 6 b) " m"))
  (ihs:fill "hdr" (list "Modelo\tPotencia\tGasto\t% gasto\tCarga\t% carga\tEfic.\tNotas"))
  (set_tile "info1" "% gasto: gasto que da la bomba contra el que pide el sistema (por bomba). % carga: carga que da al gasto pedido contra la CDT.")
  (set_tile "info2" "100 % es exacto; arriba de 100 % sobra. La que escoja queda en el plano, el rótulo y la memoria; para volver a escoger use IHSBOMBA.")))
  (ihs:fill "lst" (mapcar '(lambda (o) (nth 3 o)) ops))
  (set_tile "lst" "0")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (atoi $value)) (done_dialog 1)))")
  (action_tile "accept" "(setq r (atoi (get_tile \"lst\"))) (done_dialog 1)")
  (action_tile "cancel" "(setq r 0) (done_dialog 0)")
  (start_dialog)
  (unload_dialog id)
  (nth (if r r 0) ops))

;; opciones OPC de una bomba (ref), en orden, máximo 6
(defun ihs:pz-opciones (ref / l)
  (setq l (vl-sort (vl-remove-if-not '(lambda (o) (= (nth 1 o) ref)) *ihs-pz-opcs*)
                   '(lambda (x y) (< (atoi (nth 2 x)) (atoi (nth 2 y))))))
  (if (> (length l) 6) (reverse (member (nth 5 l) (reverse l))) l))

;; la potencia del símbolo es la del modelo escogido (la que va en el plano y con la que se pide la bomba)
(defun ihs:pz-hp-modelo (e o / hp)
  (if (and e (entget e) o (assoc "HP" (ihs:getatts e))
           (setq hp (ihs:hp-num (cond ((cadr (ihs:str2lst (nth 3 o) "\t"))) ("")))) (> hp 0))
    (ihs:setatts e (list (cons "HP" (ihs:hp-de-num hp))))))

;; pregunta la bomba si no hay una escogida o la escogida ya no es la que el cálculo puso primero.
;; Devuelve el texto del rótulo que corresponde.
;; calentadores: con CALENER = ELE (proyecto con calentadores eléctricos) los eléctricos van primero,
;; así el cálculo sin diálogos escoge el eléctrico más chico que cumple y la ventana los muestra arriba
(defun ihs:pz-ops-pref (b ops / all ele)
  (if (and (= (nth 2 b) "CAL") (= (strcase (ihs:cfg "CALENER" "GAS")) "ELE"))
    (progn
      (setq all (vl-sort (vl-remove-if-not '(lambda (o) (= (nth 1 o) (nth 1 b))) *ihs-pz-opcs*)
                         '(lambda (x y) (< (atoi (nth 2 x)) (atoi (nth 2 y)))))
            ele (vl-remove-if-not '(lambda (o) (wcmatch (strcase (nth 3 o)) "*\tEL*CTRICO*")) all))
      (if ele
        (progn
          (setq all (append ele (vl-remove-if '(lambda (o) (member o ele)) all)))
          (if (> (length all) 6) (reverse (member (nth 5 all) (reverse all))) all))
        ops))
    ops))

(defun ihs:pz-escoger-bomba (e b / ops sel o bs hp)
  (setq ops (ihs:pz-ops-pref b (ihs:pz-opciones (nth 1 b))) bs (if e (ihs:bom-get e)) sel (ihs:bom-val bs "SEL" nil))
  (cond
    ((not ops) (nth 10 b))
    ;; la escogida (o la que se escribió en IHSBOMBA, aunque sea solo el inicio del nombre) quedó primero
    ((and sel (or (= (strcase sel) (strcase (nth 4 (car ops))))
                  (= (vl-string-search (strcase sel) (strcase (nth 4 (car ops)))) 0)))
     (ihs:pz-hp-modelo e (car ops))
     (nth 5 (car ops)))
    (T
     (setq o (if *ihs-api* (car ops) (ihs:dlg-bombas b ops)))
     (if (and e (entget e))
       (progn
         (ihs:bom-put e (ihs:bom-cambiar (ihs:bom-get e) "SEL" (nth 4 o)))
         (ihs:pz-hp-modelo e o)
         (princ (strcat "\nBomba del proyecto: " (car (ihs:str2lst (nth 3 o) "\t"))
                        (if (/= o (car ops)) "  (recalcule para que la memoria use esta bomba)" "")))))
     (nth 5 o))))

;;; Después de calcular: bomba del plano contra la requerida
(defun ihs:pz-revisar-bombas (bombas / e a hp hc l r nb arr res)
  (foreach b bombas
    ;; BOMBA|ref|hp|hp_com|hp_col|Q|CDT|sugerida|tanque|equipo sugerido (control / armado)
    (setq e (if (/= (nth 1 b) "") (handent (nth 1 b))) hc (atof (nth 3 b)) hp (atof (nth 4 b)))
    (if (and (nth 9 b) (/= (nth 9 b) "")) (princ (strcat "\nEquipo sugerido: " (nth 9 b))))
    (vl-catch-all-apply 'ihs:pz-rotulo-bomba (list e (ihs:pz-escoger-bomba e b)))
    (if (and e (entget e) (cdr (assoc "HP" (ihs:getatts e))))     ; potencia tal como quedó tras escoger
      (setq hp (ihs:hp-num (cdr (assoc "HP" (ihs:getatts e))))))
    ;; con un modelo del catálogo escogido, el símbolo lleva su potencia (cumple con su curva): no se compara
    ;; contra la potencia estimada con eficiencia supuesta
    (if (and e (entget e) (> hc 0) (< hp (- hc 1e-6)) (not (ihs:pz-opciones (nth 1 b))))
      (progn
        (setq l (list (strcat "Colocada en el plano: " (if (> hp 0) (ihs:hp-de-num hp) "sin potencia"))
                      (strcat "Requerida: " (ihs:hp-de-num hc) " comercial (" (nth 2 b) " HP teóricos)")
                      (strcat "Gasto " (nth 5 b) " l/s,  CDT " (nth 6 b) " m")))
        (if (/= (nth 7 b) "") (setq l (append l (list (strcat "Bomba del catálogo que cumple: " (nth 7 b))))))
        (if (/= (nth 8 b) "") (setq l (append l (list (strcat "Tanque: " (nth 8 b))))))
        (if (and (nth 9 b) (/= (nth 9 b) "")) (setq l (append l (list (strcat "Equipo: " (nth 9 b))))))
        (setq r (if *ihs-api*
                  (progn (ihs:api-aviso (strcat "La bomba del plano es menor que la requerida: " (ihs:join l "; ")))
                         (if (ihs:api-sino (ihs:api-opc "actualizar_bombas" nil)) "accion" "seguir"))
                  (ihs:dlg-aviso "La bomba del plano es menor que la requerida" l
                               "«Actualizar rótulo» pone la potencia requerida en el símbolo (HP y texto del equipo)."
                               "Si va a usar otra bomba, cámbiela después con IHSBOMBA."
                               "Actualizar rótulo")))
        (if (= r "accion")
          (progn
            (setq a (ihs:getatts e)
                  nb (max 1 (atoi (cond ((cdr (assoc "NBOMBAS" a))) ("1"))))
                  arr (atoi (cond ((cdr (assoc "ARREGLO" a))) ("0")))
                  res (atoi (cond ((cdr (assoc "RESERVA" a))) ("0"))))
            (ihs:setatts e (append (list (cons "HP" (ihs:hp-de-num hc)))
                                   (if (not (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))
                                     (list (cons "EQUIPO" (strcat (ihs:equipo-txt (ihs:hp-de-num hc) nb arr res)
                                                                  (if (/= (nth 8 b) "") (strcat " + " (nth 8 b)) "")))))))
            (princ (strcat "\nRótulo del equipo actualizado: " (ihs:hp-de-num hc) ".")))))))
  (princ))

;; número del registro (R-1) guardado en su XDATA IHS_REG
(defun ihs:reg-num (e / x)
  (setq x (cdr (assoc "IHS_REG" (cdr (assoc -3 (entget e '("IHS_REG")))))))
  (if x (cdr (assoc 1000 x))))

;; clave de montante para el cálculo: si en el plano solo dice «01», se le antepone el tipo de bajada
;; (B.A.N. 01 y B.A.J. 01 son bajadas distintas aunque las dos sean del drenaje sanitario)
(defun ihs:col-nombre (nm txt / pf)
  (setq pf (cdr (assoc nm '(("IHS_BAN" . "BAN") ("IHS_BAJ" . "BAJ") ("IHS_BAP" . "BAP")))))
  (if (and pf (/= txt "") (not (wcmatch (strcase txt) "*@*")))
    (strcat pf "-" txt)
    txt))

;; agrega x al inicio de la lista n-ésima de l
(defun ihs:subst-nth (k l x / i r)
  (setq i 0)
  (foreach y l (setq r (cons (if (= i k) (cons x y) y) r) i (1+ i)))
  (reverse r))

;;; ---------------------------------------------------------------------------
;;;  APLICAR RESULTADOS
;;; ---------------------------------------------------------------------------
;; lee el archivo de salida: lista de listas de campos
(defun ihs:pz-leer (ruta / fh l r)
  (if (setq fh (ihs:open ruta "r"))
    (progn
      (while (setq l (read-line fh))
        (if (/= l "") (setq r (cons (ihs:str2lst l "|") r))))
      (close fh)))
  (reverse r))

;; parámetro de curva de la fracción t del segmento k
(defun ihs:pz-param (segs k t1 / s)
  (setq s (nth k segs))
  (if s (+ (nth 4 s) (* t1 (- (nth 5 s) (nth 4 s))))))

;; tramos con diámetro distinto dentro de una entidad: lista ordenada de (p0 p1 dmm)
;; huecos sin resultado conservan el diámetro original
(defun ihs:pz-corridas (e piezas dia0 / segs l p0 fin r a)
  (setq segs (ihs:segmentos e))
  (foreach pz piezas
    (setq a (ihs:pz-param segs (car pz) (cadr pz))
          p0 (ihs:pz-param segs (car pz) (caddr pz)))
    (if (and a p0) (setq l (cons (list (min a p0) (max a p0) (cadddr pz)) l))))
  (setq l (vl-sort l '(lambda (x y) (< (car x) (car y)))))
  (setq p0 (vlax-curve-getstartparam e) fin (vlax-curve-getendparam e))
  (foreach x l
    (if (> (car x) (+ p0 1e-6)) (setq r (cons (list p0 (car x) dia0) r)))
    (setq r (cons x r) p0 (max p0 (cadr x))))
  (if (< p0 (- fin 1e-6)) (setq r (cons (list p0 fin dia0) r)))
  ;; une corridas contiguas con el mismo diámetro
  (setq l nil)
  (foreach x (reverse r)
    (if (and l (= (caddr (car l)) (caddr x)))
      (setq l (cons (list (car (car l)) (cadr x) (caddr x)) (cdr l)))
      (setq l (cons x l))))
  (reverse l))

;; nueva polilínea entre parámetros a y b de e, con las propiedades de e
(defun ihs:pz-trozo (e a b / ed pts k z nw)
  (setq ed (entget e) z (caddr (vlax-curve-getpointatparam e a)))
  (setq pts (list (vlax-curve-getpointatparam e a)) k (1+ (fix (+ a 1e-6))))
  (while (and (= (cdr (assoc 0 ed)) "LWPOLYLINE") (< k (- b 1e-6)))
    (setq pts (cons (vlax-curve-getpointatparam e k) pts) k (1+ k)))
  (setq pts (reverse (cons (vlax-curve-getpointatparam e b) pts)))
  (entmake
    (append
      (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (assoc 8 ed) '(100 . "AcDbPolyline")
            (cons 90 (length pts)) '(70 . 0) (cons 38 (if z z 0.0)))
      (vl-remove nil (list (assoc 6 ed) (assoc 62 ed) (assoc 370 ed) (assoc 48 ed) (assoc 43 ed)))
      (mapcar '(lambda (p) (cons 10 (ihs:2d p))) pts)))
  (entlast))

;; etiquetas IHS_ETQ que apuntan a la entidad
(defun ihs:pz-etqs (e / h ss i r t1 x)
  (setq h (cdr (assoc 5 (entget e))))
  (if (setq ss (ssget "_X" '((0 . "TEXT") (-3 ("IHS_ETQ")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq t1 (ssname ss i) i (1+ i))
        (setq x (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ")))))))
        (if (= (cdr (assoc 1005 x)) h) (setq r (cons t1 r))))))
  r)

;; gasto de cálculo (l/s) guardado en la tubería, para los rótulos (XDATA IHS_Q)
(defun ihs:q-put (e q)
  (if (not (tblsearch "APPID" "IHS_Q")) (regapp "IHS_Q"))
  (entmod (append (entget e) (list (list -3 (list "IHS_Q" (cons 1040 (float q))))))))
(defun ihs:q-get (e / x)
  (setq x (cdr (assoc "IHS_Q" (cdr (assoc -3 (entget e '("IHS_Q")))))))
  (if x (cdr (car x))))
;; mayor gasto de las piezas cuyo tramo de parámetros cruza [a b]; rng = ((p0 p1 q) ...)
(defun ihs:pz-qmax (rng a b / q)
  (setq q 0.0)
  (foreach x rng
    (if (and (< (car x) (- b 1e-6)) (> (cadr x) (+ a 1e-6)) (> (caddr x) q)) (setq q (caddr x))))
  q)

;; aplica las piezas T de una entidad. Devuelve (cambiadas divididas)
(defun ihs:pz-aplicar-ent (e piezas / d runs typ etqs nuevo ch dv mx segs rng fj a b)
  (setq d (ihs:getdata e) ch 0 dv 0 segs (ihs:segmentos e) fj (ihs:fijo-p e))
  (foreach pz piezas
    (setq a (ihs:pz-param segs (car pz) (cadr pz)) b (ihs:pz-param segs (car pz) (caddr pz)))
    (if (and a b) (setq rng (cons (list (min a b) (max a b) (cond ((nth 4 pz)) (0.0))) rng))))
  (setq runs (ihs:pz-corridas e piezas (nth 2 d)))
  (setq typ (cdr (assoc 0 (entget e))))
  (cond
    ((<= (length runs) 1)
     (if (and runs (/= (caddr (car runs)) (nth 2 d)))
       (progn (ihs:setdata e (nth 0 d) (nth 1 d) (caddr (car runs)) (nth 3 d) (nth 4 d)) (setq ch 1)))
     (ihs:q-put e (ihs:pz-qmax rng -1e99 1e99)))
    ((and (member typ '("LWPOLYLINE" "LINE"))
          (equal (cond ((cdr (assoc 210 (entget e)))) ('(0.0 0.0 1.0))) '(0.0 0.0 1.0) 1e-6))
     ;; se divide la tubería en corridas de un mismo diámetro
     (setq etqs (ihs:pz-etqs e))
     (foreach r runs
       (setq nuevo (ihs:pz-trozo e (car r) (cadr r)))
       (ihs:setdata7 nuevo (nth 0 d) (nth 1 d) (caddr r) (nth 3 d) (nth 4 d) (nth 5 d) (nth 6 d))
       (ihs:q-put nuevo (ihs:pz-qmax rng (car r) (cadr r)))
       (if fj (ihs:fijo-put nuevo T))
       (if etqs (ihs:auto-etq nuevo T nil)))
     (foreach x etqs (entdel x))
     (entdel e)
     (setq ch 1 dv 1))
    (T  ;; arcos / polilíneas 3D: el mayor diámetro
     (setq mx (caddr (car runs)))
     (foreach r runs (if (> (atof (caddr r)) (atof mx)) (setq mx (caddr r))))
     (if (/= mx (nth 2 d))
       (progn (ihs:setdata e (nth 0 d) (nth 1 d) mx (nth 3 d) (nth 4 d)) (setq ch 1)))
     (ihs:q-put e (ihs:pz-qmax rng -1e99 1e99))))
  (list ch dv))

;; marca de revisión
(defun ihs:pz-marca (p txt / lay)
  (setq lay (ihs:capa "IHS-REVISAR" 1 "Continuous" 35 "Marcas de revision del calculo (no se imprime)"))
  (vl-catch-all-apply 'vla-put-plottable (list (vla-item (vla-get-layers (ihs:doc)) lay) :vlax-false))
  (ihs:circ p (* 4.0 (ihs:fe)) lay)
  (if txt (ihs:txt (polar p (/ pi 4) (* 4.5 (ihs:fe))) (* 0.8 (ihs:txh)) 0.0 txt lay "BL")))

(defun ihs:pz-borrar-marcas (/ ss i)
  (if (setq ss (ssget "_X" '((8 . "IHS-REVISAR"))))
    (progn (setq i 0) (repeat (sslength ss) (entdel (ssname ss i)) (setq i (1+ i))))))

(defun ihs:pz-nivel-id (id nivs)
  (cond ((not nivs) (ihs:nivel-de '(0 0) nil))
        (T (car (vl-remove-if-not '(lambda (n) (= (nth 1 n) id)) nivs)))))

;;; ---------------------------------------------------------------------------
;;;  Comando IHSCALCULAR
;;; ---------------------------------------------------------------------------
(defun c:IHSCALCULAR () (ihs:start '()) (ihs:simb-actualizar) (ihs:pz-calcular) (vl-catch-all-apply 'ihs:tv-diam nil) (ihs:end))

(defun ihs:pz-calcular (/ ok nivs tmp fin fout docx hidro base motor cmd sh rc res st l porent e
                        piezas ch dv malos regs msgs sisres n p rows tab nmal txt op
                        abrir nod)
  (setq motor (ihs:motor) ok T)
  (if (= motor "")
    (progn (princ "\nNo se encontró ihs_puente.exe. Ubíquelo ahora (queda guardado).")
           (setq motor (ihs:motor-elegir))))
  (if (= motor "") (progn (princ "\nCálculo cancelado: falta el motor.") (setq ok nil)))
  (if ok (ihs:pz-calcular2 motor)))

;; ¿la selección tiene tuberías de agua fría o caliente?
(defun ihs:pz-sel-agua (ss / i r d)
  (setq i 0)
  (repeat (sslength ss)
    (if (and (not r) (setq d (ihs:getdata (ssname ss i))) (member (car d) '("AF" "AC" "RAC" "AT")))
      (setq r T))
    (setq i (1+ i)))
  r)

(defun ihs:pz-calcular2 (motor / ok nivs tmp fin fout base op docx hidro st zona)
  (setq nivs (ihs:niveles) *ihs-pz-sel* nil *ihs-pz-zona* nil)
  (if (and (not *ihs-api*)
           (progn (initget "Todo Seleccionar")
                  (= "Seleccionar" (getkword "\nCalcular [Todo el dibujo/Seleccionar un edificio o zona] <Todo>: "))))
    (progn
      (princ "\nSeleccione la red a calcular (tuberías, salidas, fuente y accesorios de ese edificio): ")
      (setq *ihs-pz-sel* (ssget))
      (if (not *ihs-pz-sel*) (princ "\nNo seleccionó nada: se calcula todo el dibujo."))
      (if *ihs-pz-sel*
        (progn
          (setq zona (getstring T (strcat "\nNombre del edificio o zona para la memoria <" (ihs:cfg "PZZONA" "Edificio A") ">: ")))
          (if (= zona "") (setq zona (ihs:cfg "PZZONA" "Edificio A")))
          (ihs:setcfg "PZZONA" zona)
          (setq *ihs-pz-zona* zona)
          ;; dotación y cisterna solo sirven para el agua: si la selección no tiene A.F./A.C. no se preguntan
          (if (ihs:pz-sel-agua *ihs-pz-sel*)
            (ihs:zona-datos zona)
            (princ "\nLa selección no tiene agua fría ni caliente: no se piden dotación ni cisterna."))))))
  ;; API: zona por handles (opción "seleccion"), con sus datos de dotación sin preguntar
  (if (and *ihs-api* (ihs:api-opc "seleccion" nil)) (progn (ihs:api-zona) (setq zona *ihs-pz-zona*)))
  (if (not (ihs:pz-revisar-ids)) (exit))
  (if (not nivs)
    (princ "\nSin marcos de planta (IHSNIVELES): todo se calcula como un solo nivel con base en 0,0."))
  (if (ihs:cfg "GASREN" nil)
    (princ "\nGas en baja presión: Renouard lineal (no es el método de la NOM-004; se cambia en IHSCONFIG)."))
  (if (> (ihs:cfg "PMINPROY" 0.0) 0)
    (princ (strcat "\nPresión mínima de proyecto en muebles: " (ihs:num-txt (ihs:cfg "PMINPROY" 0.0))
                   " m.c.a. (se cambia en IHSCONFIG).")))
  (setq tmp (strcat (getenv "TEMP") "\\")
        fin (strcat tmp "ihs_red.json")
        fout (strcat tmp "ihs_resultado.txt"))
  (setq base (if (= (getvar "DWGTITLED") 1)
               (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")))
               (strcat tmp "IHS_proyecto")))
  (setq op (if *ihs-api*
             (if (ihs:api-sino (ihs:api-opc "memoria" T)) "Si" "No")
             (progn (initget "Si No")
                    (getkword "\n¿Generar memoria de cálculo Word y archivo .hidro? [Si/No] <Si>: "))))
  (if zona (setq base (strcat base "_" (ihs:nombre-archivo zona))))
  (if (/= op "No")
    (setq docx (strcat base "_memoria.docx") hidro (strcat base ".hidro"))
    (setq docx "-" hidro "-"))
  ;; 1) exportar
  (setq st (ihs:pz-exportar fin nivs))
  (setq *ihs-api-export* st)
  (princ (strcat "\nRed exportada: " (itoa (car st)) " tubería(s), " (itoa (cadr st)) " símbolo(s)."
                 (if (> (caddr st) 0) (strcat " " (itoa (caddr st)) " tubería(s) fuera de los marcos de planta.") "")))
  (setq ok (> (car st) 0))
  (if (not ok) (princ "\nNo hay tuberías IHS que calcular."))
  (if ok (ihs:pz-correr motor fin fout docx hidro nivs))
  (setq *ihs-pz-sel* nil *ihs-pz-zona* nil))

;; presión de una toma: "20 m.c.a." -> 20 ; "2 kg/cm2" -> 20
(defun ihs:pres-mca (s / v)
  (if (and s (/= s ""))
    (progn
      (setq v (atof (vl-string-translate "," "." (vl-string-left-trim "P= " (strcase s)))))
      (if (wcmatch (strcase s) "*KG*") (* v 10.0) v))
    0.0))
;; texto apto para nombre de archivo
(defun ihs:nombre-archivo (s)
  (vl-list->string (mapcar '(lambda (c) (if (member c (vl-string->list "\\/:*?\"<>| ")) 95 c)) (vl-string->list s))))

(defun ihs:pz-correr (motor fin fout docx hidro nivs / ok cmd sh rc res l porent e piezas ch dv malos regs msgs
                      sisres n p rows txt abrir nod nmal)
  ;; 2) ejecutar el motor
  (if (findfile fout) (vl-file-delete fout))
  (setq cmd (if (wcmatch (strcase motor) "*.PY")
              (strcat (ihs:reg-get "PYTHON" "python") " \"" motor "\"")
              (strcat "\"" motor "\"")))
  (setq cmd (strcat cmd " \"" fin "\" \"" fout "\" \"" docx "\" \"" hidro "\""
                    (if (ihs:unicode-p) " utf8" " ansi")))
  (princ "\nCalculando con Instalaciones NTC...")
  (setq sh (vlax-create-object "WScript.Shell"))
  (setq rc (vl-catch-all-apply 'vlax-invoke-method (list sh 'Run cmd 0 :vlax-true)))
  (setq ok (findfile fout))
  (if (not ok) (princ (strcat "\nEl motor no respondió. Revise IHSMOTOR. Comando: " cmd)))
  (if (and (not ok) *ihs-api*) (ihs:api-aviso (strcat "El motor no respondió. Comando: " cmd)))
  ;; 3) leer resultados
  (if ok (setq res (ihs:pz-leer fout)))
  (if (and ok (/= (car (car res)) "OK"))
    (progn
      (setq ok nil)
      (princ (strcat "\nError del motor: " (cadr (car res))))
      (if *ihs-api* (ihs:api-aviso (strcat "Error del motor: " (cadr (car res)))))
      (foreach l (cdr res) (if (= (car l) "MSG") (princ (strcat "\n  " (last l)))))))
  (if ok (ihs:pz-aplicar res nivs sh))
  (vlax-release-object sh))

(defun ihs:pz-aplicar (res nivs sh / l porent e piezas ch dv malos regs msgs sisres n p rows txt abrir nod nmal
                       hidro marks bombas)
  (setq *ihs-pz-opcs* nil)
  (ihs:pz-borrar-marcas)
  (foreach l res
    (cond
      ((= (car l) "T")
       ;; T|ref|seg|t0|t1|diam|mat|Q|v|ok|pend|xa|ya|xb|yb|nivel|L|vertical|dmm|matnombre
       (if (/= (nth 18 l) "")
         (setq porent (ihs:pz-agregar porent (nth 1 l)
                        (list (atoi (nth 2 l)) (atof (nth 3 l)) (atof (nth 4 l)) (nth 18 l) (atof (nth 7 l))))))
       (if (= (nth 9 l) "0")
         (setq malos (cons l malos))))
      ((= (car l) "REG") (setq regs (cons l regs)))
      ((= (car l) "MSG") (setq msgs (cons l msgs)))
      ((= (car l) "SIS") (setq sisres (cons l sisres)))
      ((= (car l) "NOD") (setq nod (cons l nod)))
      ((= (car l) "MARK") (setq marks (cons l marks)))
      ((= (car l) "DOCX") (setq abrir (cons (cadr l) abrir)))
      ((= (car l) "BOMBA") (setq bombas (cons l bombas)))
      ((= (car l) "OPC") (setq *ihs-pz-opcs* (cons l *ihs-pz-opcs*)))
      ((= (car l) "ALM") (ihs:zona-guardar l))
      ((= (car l) "HIDRO") (setq hidro (cadr l)))))
  ;; 4) aplicar diámetros
  (setq ch 0 dv 0)
  (foreach x porent
    (setq e (handent (car x)))
    (if (and e (entget e) (ihs:getdata e))
      (progn
        (setq piezas (ihs:pz-aplicar-ent e (cdr x)))
        (setq ch (+ ch (car piezas)) dv (+ dv (cadr piezas))))))
  (ihs:actualizar-etq T)
  ;; marcas en tramos que no cumplen y en muebles sin presión suficiente
  (setq nmal 0)
  (foreach l malos
    (if (setq n (ihs:pz-nivel-id (nth 15 l) nivs))
      (progn
        (ihs:pz-marca (ihs:mid (ihs:pz-dib (atof (nth 11 l)) (atof (nth 12 l)) n)
                               (ihs:pz-dib (atof (nth 13 l)) (atof (nth 14 l)) n))
                      (strcat "REVISAR v=" (nth 8 l) " m/s"))
        (setq nmal (1+ nmal)))))
  (foreach l nod
    (if (and (= (nth 6 l) "0") (setq n (ihs:pz-nivel-id (nth 2 l) nivs)))
      (progn
        (ihs:pz-marca (ihs:pz-dib (atof (nth 3 l)) (atof (nth 4 l)) n)
                      (strcat "P=" (nth 5 l) " m.c.a."))
        (setq nmal (1+ nmal)))))
  ;; tramos que el informe nombra (sin fuente, sin calentador, retorno sin calentador)
  (foreach l marks
    (if (setq n (ihs:pz-nivel-id (nth 1 l) nivs))
      (progn
        (ihs:pz-marca (ihs:pz-dib (atof (nth 2 l)) (atof (nth 3 l)) n) (nth 4 l))
        (setq nmal (1+ nmal)))))
  (princ (strcat "\nDiámetros aplicados: " (itoa ch) " tubería(s) modificada(s), " (itoa dv)
                 " dividida(s) por cambio de diámetro."
                 (if (> nmal 0) (strcat " " (itoa nmal) " punto(s) a revisar en la capa IHS-REVISAR.") "")))
  ;; 5) tabla de registros
  (if regs
    (progn
      (setq regs (reverse regs) rows nil n 0)
      (foreach r regs
        (setq n (1+ n))
        (setq rows (cons (list (strcat "R-" (itoa n)) (cond ((nth 2 (ihs:pz-nivel-id (nth 2 r) nivs))) ((nth 2 r)))
                               (nth 6 r) (rtos (atof (nth 5 r)) 2 2) (nth 7 r) (nth 8 r))
                         rows)))
      (princ (strcat "\nRegistros calculados: " (itoa n) "."))
      (if (setq p (if *ihs-api* (ihs:api-tabla-pt) (ihs:pedir-tabla)))
        (ihs:tabla p (cond ((vl-every '(lambda (r) (= (nth 1 r) "pluv")) regs) "REGISTROS PLUVIALES (CÁLCULO)")
                           ((vl-some '(lambda (r) (= (nth 1 r) "pluv")) regs) "REGISTROS SANITARIOS Y PLUVIALES (CÁLCULO)")
                           ("REGISTROS SANITARIOS (CÁLCULO)"))
                   '(("REG." 14 "MC") ("NIVEL" 30 "ML") ("MEDIDA (cm)" 24 "MC") ("PROF. (m)" 18 "MC")
                     ("LLEGA A" 26 "MC") ("DIST. (m)" 16 "MC"))
                   (reverse rows)))))
  ;; 6) informe
  (setq txt nil)
  (foreach s (reverse sisres)
    (setq txt (cons (strcat (strcase (nth 1 s)) (if (= (nth 2 s) "1") "  OK  " "  REVISAR  ") (nth 4 s)) txt)))
  (foreach m (reverse msgs)
    (setq txt (cons (strcat "[" (nth 1 m) "] " (nth 2 m) ": " (nth 3 m)) txt)))
  (foreach l (reverse nod)
    (setq txt (cons (strcat "[" (nth 1 l) "] mueble " (nth 7 l) "  P = " (nth 5 l) " m.c.a."
                            (if (= (nth 6 l) "0") "  (insuficiente)" ""))
                    txt)))
  (if (and txt *ihs-api*) (setq *ihs-api-informe* (reverse txt) txt nil))
  (if txt
    (ihs:dlg-lista "Resultados del motor Instalaciones NTC" (reverse txt)
                   (strcat (itoa ch) " tubería(s) con diámetro nuevo"
                           (if (and abrir (findfile (car abrir))) "  |  memoria Word generada" ""))))
  ;; bomba colocada contra la requerida
  (if bombas (ihs:pz-revisar-bombas (reverse bombas)))
  ;; resultado para la API
  (if *ihs-api*
    (setq *ihs-api-calc-res*
           (list (cons "tuberias_cambiadas" ch) (cons "tuberias_divididas" dv) (cons "puntos_revisar" nmal)
                 (cons "registros" (length regs))
                 (cons "memoria" (if (and abrir (findfile (car abrir))) (car abrir)))
                 (cons "hidro" (if (and hidro (findfile hidro)) hidro))
                 (cons "sistemas" (mapcar '(lambda (s) (ihs:api-obj (list (cons "sistema" (nth 1 s))
                                                                          (cons "ok" (if (= (nth 2 s) "1") T 'FALSE))
                                                                          (cons "texto" (nth 4 s)))))
                                          (reverse sisres))))))
  ;; 7) abrir memoria
  (if (and (not *ihs-api*) abrir (findfile (car abrir)))
    (progn
      (initget "Si No")
      (if (= "Si" (getkword (strcat "\n¿Abrir la memoria de cálculo " (car abrir) "? [Si/No] <No>: ")))
        (vlax-invoke-method sh 'Run (strcat "\"" (car abrir) "\"") 1 :vlax-false))))
  (if (and hidro (findfile hidro))
    (progn
      (princ (strcat "\nProyecto para Instalaciones NTC: " hidro))
      (if (not *ihs-api*) (ihs:ntc-abrir sh hidro)))))

;; Instalaciones NTC (interfaz gráfica) junto al puente, en motor\dist o la que se eligió antes
(defun ihs:ntc-exe (/ f m d)
  (setq f (ihs:reg-get "NTCEXE" ""))
  (if (and (/= f "") (findfile f))
    f
    (progn
      (setq m (ihs:motor) d (if (/= m "") (vl-filename-directory m) ""))
      ;; ojo: cada cláusula debe devolver la RUTA (findfile), no T
      (cond ((and (/= d "") (setq f (findfile (strcat d "\\InstalacionesNTC.exe")))) f)
            ((and (/= d "") (setq f (findfile (strcat d "\\dist\\InstalacionesNTC.exe")))) f)
            ((and (/= d "") (wcmatch (strcase m) "*.PY") (setq f (findfile (strcat d "\\app.py")))) f)
            ((ihs:buscar-junto '("InstalacionesNTC.exe")))
            ((findfile "InstalacionesNTC.exe"))))))

;; pregunta si se abre la red recién calculada en Instalaciones NTC para revisarla en forma gráfica
(defun ihs:ntc-abrir (sh hidro / k x)
  (ihs:paso "abrir Instalaciones NTC")
  (initget "Si No Ubicar")
  (setq k (getkword "\n¿Abrir la red en Instalaciones NTC (velocidades, presiones y tablas)? [Si/No/Ubicar el programa] <No>: "))
  (if (= k "Ubicar")
    (if (setq x (getfiled "Ubique InstalacionesNTC.exe" (ihs:motor) "exe" 8))
      (progn (ihs:reg-put "NTCEXE" x) (setq k "Si"))))
  (if (= k "Si")
    (if (setq x (ihs:ntc-exe))
      (progn
        (vl-catch-all-apply 'vlax-invoke-method
          (list sh 'Run
                (if (wcmatch (strcase x) "*.PY")
                  (strcat "\"" (ihs:reg-get "PYTHON" "python") "\" \"" x "\" \"" hidro "\"")
                  (strcat "\"" x "\" \"" hidro "\""))
                1 :vlax-false))
        (princ "\nAbriendo Instalaciones NTC. Los cambios que haga ahí no regresan al dibujo: para eso cambie el dibujo y vuelva a calcular."))
      (princ "\nNo se encontró InstalacionesNTC.exe junto a ihs_puente.exe. Use la opción Ubicar la próxima vez."))))

;; agrega una pieza a la lista por entidad ((handle pieza ...) ...)
(defun ihs:pz-agregar (al h pz / x)
  (if (setq x (assoc h al))
    (subst (cons h (cons pz (cdr x))) x al)
    (cons (list h pz) al)))

;;; IHSCALENTADOR - olvida el calentador escogido para que IHSCALCULAR vuelva a mostrar la ventana
(defun c:IHSCALENTADOR (/ s e n)
  (ihs:start '())
  (setq n 0)
  (while (setq s (entsel "\nSeleccione el calentador (símbolo o salida) <salir>: "))
    (setq e (car s))
    (if (ihs:bom-val (ihs:bom-get e) "SEL" nil)
      (progn (ihs:bom-put e (ihs:bom-cambiar (ihs:bom-get e) "SEL" "")) (setq n (1+ n))
             (princ "\nListo: al recalcular se vuelve a preguntar el modelo."))
      (princ "\nEse objeto no tiene calentador escogido.")))
  (ihs:end))
