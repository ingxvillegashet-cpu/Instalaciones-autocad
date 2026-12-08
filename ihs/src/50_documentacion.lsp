;;; ===========================================================================
;;;  DOCUMENTACIÓN DEL PLANO: SIMBOLOGÍA, NOTAS, TABLAS, CÉDULA, CORTE, CAJETÍN
;;; ===========================================================================

;;; Ajusta un objeto VLA dentro de una celda (centro c, ancho w, alto h)
(defun ihs:ajustar-en (obj c w h / mn mx bw bh f cc)
  (vla-getboundingbox obj 'mn 'mx)
  (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
  (setq bw (- (car mx) (car mn)) bh (- (cadr mx) (cadr mn)))
  (setq f (min 1.0 (if (> bw 0) (/ w bw) 1.0) (if (> bh 0) (/ h bh) 1.0)))
  (setq cc (ihs:mid mn mx))
  (if (< f 1.0) (vla-scaleentity obj (vlax-3d-point cc) f))
  (vla-move obj (vlax-3d-point cc) (vlax-3d-point (ihs:3d c))))

(setq *ihs-no-material*
  '("IHS_FLECHA" "IHS_PUNTO" "IHS_NIV" "IHS_NIVC" "IHS_NORTE" "IHS_SUBE" "IHS_BAJA" "IHS_PASA"
    "IHS_VARED" "IHS_DESPLU" "IHS_BAN" "IHS_BAJ" "IHS_BAP" "IHS_TV" "IHS_CONEX"))

(defun ihs:desc-blk (n / s)
  (cond
    ((setq s (ihs:simb n)) (cadr s))
    ((wcmatch n "IHS_REG*")
     (strcat "Registro sanitario " (ihs:reg-medm (car (ihs:str2lst (substr n 8) "_"))) " interior"
             (if (= (ihs:reg-tipo n) "K") " con coladera" " ciego")))
    (T n)))

;;; ---------------------------------------------------------------------------
;;;  IHSSIMBOLOGIA - cuadro de simbología y nomenclatura del dibujo
;;; ---------------------------------------------------------------------------
(defun c:IHSSIMBOLOGIA (/ ss i e d sis blks n p fe x0 y rh lay o c rows nom)
  (ihs:start '())
  (setq sis '() blks '())
  (if (setq ss (ssget "_X" '((-3 ("IHS")))))
    (progn (setq i 0)
      (repeat (sslength ss)
        (if (setq d (ihs:getdata (ssname ss i)))
          (if (not (member (car d) sis)) (setq sis (cons (car d) sis))))
        (setq i (1+ i)))))
  (if (setq ss (ssget "_X" '((0 . "INSERT"))))
    (progn (setq i 0)
      (repeat (sslength ss)
        (setq n (ihs:blk-ihs (ssname ss i)))
        (if (and (wcmatch n "IHS_*") (not (member n blks)) (not (member n '("IHS_PUNTO" "IHS_FLECHA"))) (not (wcmatch n "IHS_CAJ*")))
          (setq blks (cons n blks)))
        (setq i (1+ i)))))
  ;; ordenar sistemas según tabla y bloques por categoría
  (setq sis (vl-remove-if-not '(lambda (k) (member k sis)) (mapcar 'car *ihs-sis*)))
  (setq blks (append (vl-remove-if-not '(lambda (k) (member k blks)) (mapcar 'car *ihs-simbolos*))
                     (vl-remove-if-not '(lambda (k) (wcmatch k "IHS_REG*")) blks)))
  (if (and (null sis) (null blks))
    (alert "No hay tuberías ni símbolos IHS en el dibujo.")
    (if (setq p (getpoint "\nEsquina superior izquierda del cuadro de simbología: "))
      (progn
        (setq p (ihs:w p) fe (ihs:fe) rh (* 7.0 fe) lay (ihs:capa-extra "I-TABLAS")
              x0 (car p) y (cadr p))
        (ihs:rect (list x0 y) (list (+ x0 (* 95 fe)) (- y (* 8 fe))) lay)
        (ihs:txt (list (+ x0 (* 47.5 fe)) (- y (* 4 fe))) (* 1.2 (ihs:txh)) 0.0 "SIMBOLOGÍA" lay "MC")
        (setq y (- y (* 8 fe)))
        (foreach k sis
          (ihs:rect (list x0 y) (list (+ x0 (* 95 fe)) (- y rh)) lay)
          (ihs:ln (list (+ x0 (* 24 fe)) y) (list (+ x0 (* 24 fe)) (- y rh)) lay)
          (ihs:ln (list (+ x0 (* 2 fe)) (- y (/ rh 2))) (list (+ x0 (* 22 fe)) (- y (/ rh 2))) (ihs:capa-sis k))
          (ihs:txt (list (+ x0 (* 26 fe)) (- y (/ rh 2))) (* 0.85 (ihs:txh)) 0.0
                   (strcat (nth 9 (ihs:sis k)) " (" (ihs:sis-abr k) ")") lay "ML")
          (setq y (- y rh)))
        (foreach n blks
          (ihs:rect (list x0 y) (list (+ x0 (* 95 fe)) (- y rh)) lay)
          (ihs:ln (list (+ x0 (* 24 fe)) y) (list (+ x0 (* 24 fe)) (- y rh)) lay)
          (setq e (ihs:insertar n (list (+ x0 (* 12 fe)) (- y (/ rh 2)) 0.0) 0.0
                                (if (wcmatch n "IHS_REG*") (ihs:u) fe)
                                (if (wcmatch n "IHS_REG*") (ihs:capa-extra "IS-REG") (ihs:simb-capa n))
                                (if (member n *ihs-bloques-col*) '(("NUM" . "")) nil)))
          (ihs:ajustar-en (vlax-ename->vla-object e) (list (+ x0 (* 12 fe)) (- y (/ rh 2))) (* 20 fe) (* 5.5 fe))
          (ihs:txt (list (+ x0 (* 26 fe)) (- y (/ rh 2))) (* 0.85 (ihs:txh)) 0.0 (strcase (ihs:desc-blk n)) lay "ML")
          (setq y (- y rh)))
        ;; nomenclatura
        (setq nom (mapcar '(lambda (k) (list (ihs:sis-abr k) (strcase (cadr (ihs:sis k))))) sis))
        (setq nom (append nom
                          '(("Ø" "DIÁMETRO") ("N.P.T." "NIVEL DE PISO TERMINADO") ("N.A." "NIVEL DE ARRASTRE (PLANTILLA)")
                            ("N.T." "NIVEL DE TAPA") ("S.A.F." "SALIDA DE AGUA FRÍA") ("S.A.C." "SALIDA DE AGUA CALIENTE")
                            ("h=" "ALTURA DE SALIDA SOBRE N.P.T.") ("/LO" "TUBERÍA POR LOSA") ("/PS" "TUBERÍA POR PISO")
                            ("/MR" "TUBERÍA POR MURO") ("Pend." "PENDIENTE")
                            ("SAF-1" "MONTANTE (CLAVE QUE UNE LOS NIVELES)"))))
        (setq y (- y (* 3 fe)))
        (ihs:tabla (list x0 y) "NOMENCLATURA" '(("ABREV." 24 "MC") ("SIGNIFICADO" 71 "ML")) nom))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSNOTAS - notas generales (editables con archivos IHS_NOTAS_xxx.txt)
;;; ---------------------------------------------------------------------------
(setq *ihs-notas*
  (list
   (list "HID" "INSTALACIÓN HIDRÁULICA"
    '("COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm). LAS COTAS RIGEN AL DIBUJO; VERIFICAR MEDIDAS EN OBRA. LOS PLANOS ARQUITECTÓNICOS RIGEN SOBRE ÉSTE."
      "LA TUBERÍA Y CONEXIONES SERÁN DEL MATERIAL INDICADO EN PLANO, DEL MISMO FABRICANTE, INSTALADAS CONFORME A SU MANUAL TÉCNICO."
      "TODA LA RED SE PROBARÁ A 1.5 VECES LA PRESIÓN DE DISEÑO, SIN SER MENOR DE 7.0 kg/cm2 (700 kPa), DURANTE 3 HORAS COMO MÍNIMO SIN ABATIMIENTO (NMX-AA-176-SCFI-2015), ANTES DE CUBRIR LAS TUBERÍAS Y ANTES DE LA ENTREGA. LAS TUBERÍAS SE DEJARÁN CARGADAS HASTA LA COLOCACIÓN DE LOS MUEBLES."
      "ALTURAS DE SALIDAS SOBRE N.P.T.: W.C. 0.20 m; LAVABO Y FREGADERO 0.60 m; MEZCLADORA DE REGADERA Y LAVADORA 1.15 m, SALVO INDICACIÓN EN DETALLES."
      "SEPARACIÓN ENTRE SALIDAS DE AGUA FRÍA Y CALIENTE 0.20 m; AGUA CALIENTE A LA IZQUIERDA."
      "LA PRESIÓN DE SERVICIO EN MUEBLES NO SERÁ MENOR DE 0.20 kg/cm2 (0.70 kg/cm2 EN FLUXÓMETROS). CON PRESIONES MAYORES DE 4.0 kg/cm2 SE INSTALARÁ VÁLVULA REDUCTORA DE PRESIÓN (INIFED TOMO II)."
      "CUANDO EL DESARROLLO DE LA TUBERÍA DEL CALENTADOR AL MUEBLE MÁS ALEJADO EXCEDA 25 m SE PROYECTARÁ RETORNO DE AGUA CALIENTE."
      "LAS TUBERÍAS VISIBLES SE IDENTIFICARÁN CON COLOR Y SENTIDO DE FLUJO CONFORME A NOM-026-STPS-2008."
      "LA SOPORTERÍA Y SEPARACIÓN ENTRE SOPORTES SERÁ LA RECOMENDADA POR EL FABRICANTE DE LA TUBERÍA."))
   (list "SAN" "INSTALACIÓN SANITARIA"
    '("COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm). LAS COTAS RIGEN AL DIBUJO; VERIFICAR MEDIDAS EN OBRA."
      "TUBERÍA Y CONEXIONES SANITARIAS DEL MATERIAL INDICADO EN PLANO, CEMENTADAS E INSTALADAS SEGÚN EL FABRICANTE."
      "SALVO INDICACIÓN, LA PENDIENTE MÍNIMA EN RAMALES Y ALBAÑALES SERÁ DE 2%."
      "LA INSTALACIÓN SE PROBARÁ A UNA PRESIÓN MÍNIMA DE 50 kPa (0.5 kg/cm2) DURANTE 3 HORAS COMO MÍNIMO (NMX-AA-176-SCFI-2015), ANTES DEL RELLENO DE CEPAS Y DE CUBRIR TUBERÍAS EN MUROS."
      "TODOS LOS MUEBLES Y COLADERAS LLEVARÁN CÉSPOL O TRAMPA HIDRÁULICA."
      "EL DIÁMETRO DE LAS TUBERÍAS DE VENTILACIÓN NO SERÁ MENOR A LA MITAD DEL DIÁMETRO DE LA BAJADA QUE SIRVE (INIFED TOMO II)."
      "REGISTROS: 0.40x0.60 m HASTA 1.00 m DE PROFUNDIDAD; 0.50x0.70 m DE 1.01 A 1.50 m; 0.60x0.80 m DE 1.51 A 1.80 m; MAYOR DE 1.80 m POZO DE VISITA. SE COLOCARÁN EN CAMBIOS DE DIRECCIÓN Y A CADA 10.00 m COMO MÁXIMO."
      "N.A. = NIVEL DE ARRASTRE (PLANTILLA DEL TUBO). N.T. = NIVEL DE TAPA DEL REGISTRO."))
   (list "PLU" "INSTALACIÓN PLUVIAL"
    '("COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm)."
      "LA RED PLUVIAL SERÁ INDEPENDIENTE DE LA RED SANITARIA (SISTEMA SEPARADO)."
      "DISEÑO PARA UNA INTENSIDAD DE LLUVIA DE @LLUVIA mm/h (INIFED TOMO II, TABLA 3.2)."
      "LAS COLADERAS DE AZOTEA LLEVARÁN CÚPULA O REJILLA DE PROTECCIÓN; LAS PENDIENTES DE AZOTEA SERÁN LAS INDICADAS EN EL PROYECTO ARQUITECTÓNICO."
      "LA RED SE PROBARÁ POR ESTANQUEIDAD ANTES DE CUBRIR LAS TUBERÍAS."))
   (list "GAS" "INSTALACIÓN DE GAS"
    '("INSTALACIÓN DE APROVECHAMIENTO DE GAS L.P. CONFORME A NOM-004-SEDG-2004 (GAS NATURAL: NOM-002-SECRE-2010)."
      "COTAS Y NIVELES EN METROS. DIÁMETROS NOMINALES INDICADOS EN PULGADAS (mm)."
      "CAÍDA DE PRESIÓN CALCULADA CON LA FÓRMULA DEL DR. POLE (%H = Q2 x F x L): MÁXIMO 5% SIN MEDIDOR (PRESIÓN NOMINAL 2.737 kPa) Ó 9% CON MEDIDOR (2.86 kPa)."
      "PRUEBA DE HERMETICIDAD EN BAJA PRESIÓN REGULADA: 3.43 A 3.92 kPa (0.035 A 0.040 kg/cm2); EN ALTA PRESIÓN REGULADA: 1.5 A 2 VECES LA PRESIÓN DE SERVICIO. MÍNIMO 30 min POR CADA 14 m3 DE VOLUMEN DE TUBERÍA. USAR AIRE, CO2 O GAS INERTE; PROHIBIDO OXÍGENO O GAS L.P."
      "LA HERMETICIDAD DE TUBERÍAS OCULTAS O ENTERRADAS SE REVISARÁ ANTES DE CUBRIRLAS, EN PRESENCIA DE UNA UNIDAD DE VERIFICACIÓN."
      "CADA APARATO DE CONSUMO TENDRÁ LLAVE DE PASO INDIVIDUAL; SE INSTALARÁ VÁLVULA DE CORTE GENERAL A LA SALIDA DEL REGULADOR."
      "LAS TUBERÍAS VISIBLES SE PINTARÁN EN COLOR AMARILLO E INDICARÁN SENTIDO DE FLUJO (NOM-026-STPS-2008)."
      "LOS CALENTADORES Y APARATOS CON PRODUCTOS DE COMBUSTIÓN DESCARGARÁN AL EXTERIOR CON SU DUCTO DE EVACUACIÓN."))
   (list "GEN" "GENERALES"
    '("LOS PLANOS ARQUITECTÓNICOS RIGEN SOBRE TODOS LOS DEMÁS."
      "NIVELES Y COTAS EN METROS. LAS COTAS RIGEN AL DIBUJO. NO SE TOMARÁN MEDIDAS A ESCALA."
      "VERIFICAR MEDIDAS EN OBRA."))))

(defun ihs:leer-notas (k / f fh l r)
  (setq f (strcat "IHS_NOTAS_" k ".txt"))
  (setq f (cond ((findfile (strcat (getvar "DWGPREFIX") f)))
                ((and *ihs-dir* (findfile (strcat *ihs-dir* "\\" f))) (findfile (strcat *ihs-dir* "\\" f)))
                ((findfile f))))
  (if f
    (progn
      (setq fh (ihs:open f "r"))
      (while (setq l (read-line fh)) (if (/= (vl-string-trim " \t" l) "") (setq r (cons l r))))
      (close fh)
      (reverse r))
    (caddr (assoc k *ihs-notas*))))

(defun c:IHSNOTAS (/ k n lst p fe w s i mt h lay tit)
  (ihs:start '())
  (initget "Hidraulica Sanitaria Pluvial GAs GEnerales")
  (setq k (ihs:kw (getkword "\nNotas de [Hidraulica/Sanitaria/Pluvial/GAs/GEnerales] <Hidraulica>: ") '("Gas" "Generales")))
  (setq k (cdr (assoc (if k k "Hidraulica") '(("Hidraulica" . "HID") ("Sanitaria" . "SAN") ("Pluvial" . "PLU") ("Gas" . "GAS") ("Generales" . "GEN")))))
  (setq lst (ihs:leer-notas k) tit (cadr (assoc k *ihs-notas*)))
  (if (setq p (getpoint "\nEsquina superior izquierda de las notas: "))
    (progn
      (setq p (ihs:w p) fe (ihs:fe) w (* 95 fe) lay (ihs:capa-extra "I-NOTAS") i 1 s "")
      (foreach n lst
        (setq n (vl-string-subst (rtos (ihs:cfg "LLUVIA" 100.0) 2 0) "@LLUVIA" n))
        (setq s (strcat s (if (= s "") "" "\\P") (itoa i) ".- " n) i (1+ i)))
      (ihs:rect p (list (+ (car p) w) (- (cadr p) (* 8 fe))) lay)
      (ihs:txt (list (+ (car p) (/ w 2)) (- (cadr p) (* 4 fe))) (* 1.2 (ihs:txh)) 0.0
               (strcat "NOTAS GENERALES - " tit) lay "MC")
      (setq mt (ihs:mtxt (list (+ (car p) (* 2 fe)) (- (cadr p) (* 10 fe))) (* 0.85 (ihs:txh)) (- w (* 4 fe)) s lay))
      (setq h (cond ((cdr (assoc 43 (entget mt)))) ((* (length lst) 8 fe))))
      (ihs:rect (list (car p) (- (cadr p) (* 8 fe))) (list (+ (car p) w) (- (cadr p) (* 12 fe) h)) lay)
      (princ (strcat "\nPara personalizar, cree el archivo IHS_NOTAS_" k ".txt (una nota por línea) en la carpeta del dibujo o de IHS."))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSTABLAS - tablas de referencia para el plano
;;; ---------------------------------------------------------------------------
(defun c:IHSTABLAS (/ k p rows pub)
  (ihs:start '())
  (initget "Equivalencias Muebles Pole")
  (setq k (getkword "\nTabla [Equivalencias de diámetros/Muebles UM-UD/Pole factores gas] <Equivalencias>: "))
  (if (not k) (setq k "Equivalencias"))
  (if (setq p (getpoint "\nEsquina superior izquierda de la tabla: "))
    (progn
      (setq p (ihs:w p))
      (cond
        ((= k "Equivalencias")
         (setq rows (mapcar '(lambda (x) (list (strcat (cadr x) "\"") (car x)
                                               (cond ((cadr (assoc (car x) *ihs-ppr*))) ("-"))))
                            (vl-remove-if '(lambda (x) (> (atoi (car x)) 150)) *ihs-pulg*)))
         (ihs:tabla p "TABLA DE EQUIVALENCIAS" '(("Ø NOMINAL (pulg)" 30 "MC") ("Ø NOMINAL (mm)" 30 "MC") ("Ø EXT. PP-R (mm)" 30 "MC")) rows))
        ((= k "Muebles")
         (setq pub (= (ihs:cfg "UMC" "PRIV") "PUB"))
         (setq rows (mapcar '(lambda (m) (list (nth 0 m) (itoa (if pub (nth 3 m) (nth 2 m)))
                                               (if (nth 4 m) "SI" "NO") (itoa (nth 6 m))
                                               (if (> (nth 7 m) 0) (itoa (nth 7 m)) "-")))
                            (vl-remove-if '(lambda (m) (= (nth 1 m) "CAL")) *ihs-muebles*)))
         (ihs:tabla p (strcat "UNIDADES MUEBLE (HUNTER, USO " (if pub "PÚBLICO" "PRIVADO") ") Y DE DESCARGA")
                    '(("MUEBLE" 50 "ML") ("U.M." 14 "MC") ("A.C." 12 "MC") ("U.D." 14 "MC") ("Ø DESAGÜE mm" 24 "MC")) rows))
        (T
         (setq rows '())
         (foreach c *ihs-pole*
           (foreach r (cdr c)
             (setq rows (cons (list (car c) (strcat (car r) " mm (" (ihs:pulg (car r)) "\")")
                                    (rtos (cadr r) 2 5) (rtos (caddr r) 2 5)) rows))))
         (ihs:tabla p "FACTORES F - FÓRMULA DE POLE (GAS L.P. BAJA PRESIÓN)"
                    '(("TUBERÍA" 26 "MC") ("Ø" 26 "MC") ("SIN MEDIDOR" 24 "MC") ("CON MEDIDOR" 24 "MC"))
                    (reverse rows))))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSCEDULA - cédula / cuantificación de materiales (+ CSV para Excel)
;;; ---------------------------------------------------------------------------
(defun c:IHSCEDULA (/ modo ss i e d k tub blk n x desp rows p csv fh num a nm trm k2 rows2)
  (ihs:start '())
  (initget "Todo Seleccionar")
  (setq modo (getkword "\nCuantificar [Todo el dibujo/Seleccionar] <Todo>: "))
  (setq ss (if (= modo "Seleccionar") (ssget '((0 . "LINE,LWPOLYLINE,ARC,POLYLINE,INSERT"))) (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC,POLYLINE,INSERT")))))
  (setq desp (/ (ihs:cfg "DESP" 0.0) 100.0) tub '() blk '())
  (if ss
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (cond
          ((setq d (ihs:getdata e))
           (setq k (list (car d) (cadr d) (caddr d)))
           (if (setq x (assoc k tub))
             (setq tub (subst (cons k (+ (cdr x) (ihs:largo e))) x tub))
             (setq tub (cons (cons k (ihs:largo e)) tub)))
           ;; metros por tipo de tramo y departamento
           (if (/= (nth 5 d) "")
             (progn
               (setq k2 (list (nth 5 d) (nth 6 d) (car d)))
               (if (setq x (assoc k2 trm))
                 (setq trm (subst (cons k2 (+ (cdr x) (ihs:largo e))) x trm))
                 (setq trm (cons (cons k2 (ihs:largo e)) trm))))))
          ((= (cdr (assoc 0 (entget e))) "INSERT")
           (setq nm (ihs:blk-ihs e))
           (if (and (wcmatch nm "IHS_*") (not (member nm *ihs-no-material*)) (not (wcmatch nm "IHS_CAJ*")))
             (progn
               (setq n (cond ((= nm "IHS_SAM")
                              (setq a (ihs:getatts e))
                              (strcat (cond ((cdr (assoc (cdr (assoc "TIPO" a))
                                                         '(("AF" . "SALIDA DE AGUA FRÍA PARA ")
                                                           ("AC" . "SALIDA DE AGUA CALIENTE PARA ")
                                                           ("AFAC" . "SALIDA DE AGUA FRÍA Y CALIENTE PARA ")
                                                           ("DES" . "SALIDA SANITARIA PARA ")))))
                                            ("SALIDA HIDROSANITARIA PARA "))
                                      (strcase (cond ((cdr (assoc "NOMBRE" a))) ("MUEBLE")))))
                             ((= nm "IHS_APGAS")
                              (strcat "SALIDA DE GAS PARA " (strcase (cond ((cdr (assoc "DESC" (ihs:getatts e)))) ("APARATO")))))
                             (T (strcase (ihs:desc-blk nm)))))
               (if (setq x (assoc n blk))
                 (setq blk (subst (cons n (1+ (cdr x))) x blk))
                 (setq blk (cons (cons n 1) blk))))))))))
  (if (and (null tub) (null blk))
    (alert "No se encontraron tuberías ni elementos IHS.")
    (progn
      (setq num 0 rows '())
      (foreach k (mapcar 'car *ihs-sis*)
        (foreach x (vl-sort (vl-remove-if-not '(lambda (y) (= (car (car y)) k)) tub)
                            '(lambda (a b) (< (atoi (caddr (car a))) (atoi (caddr (car b))))))
          (setq num (1+ num))
          (setq rows (cons (list (itoa num) (nth 9 (ihs:sis k)) (cadr (car x))
                                 (strcat (caddr (car x)) " mm (" (cond ((ihs:pulg (caddr (car x)))) ("-")) "\")")
                                 "m" (rtos (* (/ (cdr x) (ihs:u)) (+ 1.0 desp)) 2 2))
                           rows))))
      (foreach x (vl-sort blk '(lambda (a b) (< (car a) (car b))))
        (setq num (1+ num))
        (setq rows (cons (list (itoa num) (car x) "" "" "pza" (itoa (cdr x))) rows)))
      (setq rows (reverse rows))
      (if (setq p (ihs:pedir-tabla))
        (ihs:tabla p (strcat "CÉDULA DE MATERIALES" (if (> desp 0) (strcat " (INCLUYE " (rtos (* desp 100) 2 0) "% DE DESPERDICIO EN TUBERÍA)") ""))
                   '(("No." 10 "MC") ("CONCEPTO" 70 "ML") ("MATERIAL" 40 "ML") ("Ø" 26 "MC") ("UNIDAD" 14 "MC") ("CANTIDAD" 18 "MR"))
                   rows))
      ;; resumen por tipo de tramo (suministro, general, distribución, ramaleo) y departamento
      (if trm
        (progn
          (setq rows2 '())
          (foreach x (vl-sort trm '(lambda (a b) (< (strcat (ihs:tramo-orden (car (car a))) (cadr (car a)) (caddr (car a)))
                                                    (strcat (ihs:tramo-orden (car (car b))) (cadr (car b)) (caddr (car b))))))
            (setq rows2 (cons (list (strcase (ihs:tramo-nombre (car (car x))))
                                    (if (= (cadr (car x)) "") "-" (cadr (car x)))
                                    (nth 6 (ihs:sis (caddr (car x))))
                                    (rtos (/ (cdr x) (ihs:u)) 2 2))
                              rows2)))
          (initget "Si No")
          (if (and (/= "No" (getkword "\n¿Insertar resumen de metros por tipo de tramo y departamento? [Si/No] <Si>: "))
                   (setq p (ihs:pedir-tabla)))
            (ihs:tabla p "TUBERÍA POR TIPO DE TRAMO Y DEPARTAMENTO (m, sin desperdicio)"
                       '(("TIPO DE TRAMO" 60 "ML") ("DEPTO." 20 "MC") ("SISTEMA" 18 "MC") ("METROS" 20 "MR"))
                       (reverse rows2)))))
      (initget "Si No")
      (if (= "Si" (getkword "\n¿Exportar cédula a CSV (Excel)? [Si/No] <No>: "))
        (progn
          (setq csv (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")) "_CEDULA.csv"))
          (if (setq fh (open csv "w"))
            (progn
              (write-line "No.,Concepto,Material,Diametro,Unidad,Cantidad" fh)
              (foreach r rows
                (write-line (ihs:join (mapcar '(lambda (c) (strcat "\"" (ihs:subst-all "in" "\"" (ihs:subst-all "" "%%c" c)) "\"")) r) ",") fh))
              (close fh)
              (alert (strcat "Cédula exportada a:\n" csv)))
            (alert "No se pudo escribir el archivo CSV (guarde primero el dibujo)."))))))
  (ihs:end))

;; nivel -> Y del corte (usa p0 datum u ex del comando)
(defun ihs:yv (lv) (+ (cadr p0) (* (- lv datum) u ex)))

;;; ---------------------------------------------------------------------------
;;;  IHSPERFIL - corte longitudinal de línea sanitaria / pluvial
;;; ---------------------------------------------------------------------------
(defun ihs:cad (d / km m s)
  (setq km (fix (/ d 1000.0)) m (- d (* km 1000.0)) s (rtos m 2 2))
  (while (< (strlen s) 6) (setq s (strcat "0" s)))
  (strcat (itoa km) "+" s))

(defun c:IHSPERFIL (/ s e d inv na0 pend nt ex p0 lst fe u datum lay x y yb pts diam prev tot hrow k xprev xv)
  (ihs:start '())
  (if (and (setq s (entsel "\nSeleccione la tubería de drenaje (sanitario o pluvial): "))
           (setq d (ihs:getdata (car s))))
    (progn
      (setq e (car s) fe (ihs:fe) u (ihs:u) lay (ihs:capa-extra "IS-PERFIL"))
      (initget "Si No")
      (setq inv (= "Si" (getkword "\n¿El flujo va en sentido contrario al dibujo? [Si/No] <No>: ")))
      (if (not (setq na0 (getreal (strcat "\nN.A. al inicio (m) <" (rtos (ihs:cfg "ULTNA" 0.0) 2 2) ">: "))))
        (setq na0 (ihs:cfg "ULTNA" 0.0)))
      (if (not (setq pend (getreal (strcat "\nPendiente % <" (ihs:pendstr (nth 3 d)) ">: ")))) (setq pend (nth 3 d)))
      (if (<= pend 0) (setq pend 2.0))
      (if (not (setq nt (getreal "\nNivel de terreno / piso terminado (m) <0.00>: "))) (setq nt 0.0))
      (if (not (setq ex (getreal "\nExageración vertical <5>: "))) (setq ex 5.0))
      (if (setq p0 (getpoint "\nPunto de inserción del corte (extremo inferior izquierdo de la rasante): "))
        (progn
          (setq p0 (ihs:w p0))
          (setq lst (ihs:niveles-tub e na0 pend inv) tot (ihs:largo e))
          (setq datum (- (fix (apply 'min (mapcar 'cadr lst))) 1.0))
          (setq diam (/ (atof (nth 2 d)) 1000.0))
          ;; rasante, terreno, tubería
          (ihs:ln p0 (list (+ (car p0) tot) (cadr p0)) lay)
          (ihs:ln (list (car p0) (ihs:yv nt)) (list (+ (car p0) tot) (ihs:yv nt)) lay)
          (ihs:txt (list (car p0) (+ (ihs:yv nt) fe)) (* 0.8 (ihs:txh)) 0.0 (strcat "TERRENO / N.P.T. " (ihs:nivstr nt)) lay "BL")
          (setq pts (mapcar '(lambda (x) (list (+ (car p0) (caddr x)) (ihs:yv (cadr x)))) lst))
          (ihs:pl pts nil (ihs:capa-sis (car d)))
          (ihs:pl (mapcar '(lambda (x) (list (+ (car p0) (caddr x)) (ihs:yv (+ (cadr x) diam)))) lst) nil (ihs:capa-sis (car d)))
          ;; verticales y bandas
          (setq hrow (* 7.0 fe) yb (cadr p0))
          (setq k 0)
          (foreach r '("CADENAMIENTO" "NIVEL DE TERRENO" "NIVEL DE ARRASTRE" "PROFUNDIDAD")
            (ihs:rect (list (- (car p0) (* 38 fe)) (- yb (* k hrow))) (list (+ (car p0) tot) (- yb (* (1+ k) hrow))) lay)
            (ihs:txt (list (- (car p0) (* 37 fe)) (- yb (* (+ k 0.5) hrow))) (* 0.75 (ihs:txh)) 0.0 r lay "ML")
            (setq k (1+ k)))
          (setq xprev nil)
          (foreach x lst
            (setq xv (+ (car p0) (caddr x)))
            (ihs:ln (list xv (- yb (* 4 hrow))) (list xv (ihs:yv nt)) lay)
            (if (or (not xprev) (> (- xv xprev) (* 3.5 fe)))
              (progn
                (ihs:txt (list xv (- yb (* 0.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (ihs:cad (/ (caddr x) u)) lay "MC")
                (ihs:txt (list xv (- yb (* 1.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (ihs:nivstr nt) lay "MC")
                (ihs:txt (list xv (- yb (* 2.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (ihs:nivstr (cadr x)) lay "MC")
                (ihs:txt (list xv (- yb (* 3.5 hrow))) (* 0.6 (ihs:txh)) (/ pi 2) (rtos (- nt (cadr x)) 2 2) lay "MC")
                (setq xprev xv))))
          ;; datos por tramo
          (setq prev nil)
          (foreach x lst
            (if prev
              (if (> (- (caddr x) (caddr prev)) (* 15 fe))
                (ihs:txt (list (+ (car p0) (/ (+ (caddr x) (caddr prev)) 2.0)) (+ (ihs:yv (/ (+ (cadr x) (cadr prev)) 2.0)) (* 2.5 fe)))
                         (* 0.75 (ihs:txh)) 0.0
                         (strcat "L=" (rtos (/ (- (caddr x) (caddr prev)) u) 2 2) " m  "
                                 (ihs:dtxt (nth 2 d) (nth 1 d)) "  P=" (ihs:pendstr pend) "%")
                         lay "BC")))
            (setq prev x))
          (ihs:txt (list (+ (car p0) (/ tot 2.0)) (+ (ihs:yv nt) (* 8 fe))) (* 1.3 (ihs:txh)) 0.0
                   (strcat "CORTE LONGITUDINAL - " (strcase (cadr (ihs:sis (car d))))) lay "BC")
          (ihs:txt (list (+ (car p0) (/ tot 2.0)) (+ (ihs:yv nt) (* 4.5 fe))) (* 0.8 (ihs:txh)) 0.0
                   (strcat "ESC. HORIZONTAL 1:" (itoa (fix (ihs:esc))) "   ESC. VERTICAL 1:" (rtos (/ (ihs:esc) ex) 2 1)) lay "BC"))))
    (princ "\nSeleccione una tubería IHS de drenaje."))
  (ihs:end))
