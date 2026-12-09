;;; ===========================================================================
;;;  INTERFAZ: CUADROS DE DIÁLOGO, CONFIGURACIÓN, CAPAS, MENÚ, AYUDA
;;; ===========================================================================
(defun ihs:dcl-id (/ fh)
  (if (or (not *ihs-dcl-file*) (not (findfile *ihs-dcl-file*)))
    (progn
      (setq *ihs-dcl-file* (vl-filename-mktemp "ihs" nil ".dcl"))
      (setq fh (open *ihs-dcl-file* "w"))
      (foreach l *ihs-dcl* (write-line l fh))
      (close fh)))
  (load_dialog *ihs-dcl-file*))

(defun ihs:fill (k l) (start_list k) (mapcar 'add_list l) (end_list))

;;; ---------------------------------------------------------------------------
;;;  Diálogo de tubería -> (sis mat dia pend via etq flu)
;;; ---------------------------------------------------------------------------
(defun ihs:tub-refresh (/ fam mats dias i)
  (ihs:paso "cuadro: actualizar lista")
  (setq fam (ihs:sis-fam sis))
  (setq mats (mapcar 'car (ihs:mats fam)) dias (ihs:diams fam))
  (if (not (member mat mats)) (setq mat (car mats)))
  (if (not (member dia dias)) (setq dia (nth 8 (ihs:sis sis))))
  (ihs:fill "mat" mats) (set_tile "mat" (itoa (cond ((ihs:pos mat mats)) (0))))
  (ihs:fill "dia" (mapcar '(lambda (d) (strcat d " mm  (" (cond ((ihs:pulg d)) ("-")) "\")")) dias))
  (set_tile "dia" (itoa (cond ((ihs:pos dia dias)) (0))))
  (mode_tile "pend" (if (ihs:grav-p sis) 0 1))
  (mode_tile "via" (if (ihs:grav-p sis) 1 0))
  (ihs:paso "cuadro: opciones PEX")
  (mode_tile "giro" (if (ihs:flex-p mat) 0 1))
  (mode_tile "cal" (if (and (ihs:flex-p mat) (wcmatch mat "PEX-a*")) 0 1))
  ;; clasificación del tramo: la lista cambia con el sistema (sanitario/pluvial: colector, bajada…)
  (if (and tkeys (setq i (get_tile "tramo")) (/= i "")) (setq tp (nth (atoi i) tkeys)))
  (setq tkeys (ihs:tramos-de sis))
  (if (not (member tp tkeys)) (setq tp ""))
  (if (and (= sis "VEN") (= tp "")) (setq tp "VEN"))       ; tubo del sistema de ventilación
  (ihs:fill "tramo" (mapcar 'ihs:tramo-nombre tkeys))
  (set_tile "tramo" (itoa (ihs:pos tp tkeys)))
  (ihs:paso "cuadro: pendiente e info")
  (if (and (ihs:grav-p sis) (<= (atof (get_tile "pend")) 0.0)) (set_tile "pend" "2"))
  (set_tile "info" (strcat "Capa: " (ihs:sis-capa sis) "    Familia: "
                           (cdr (assoc fam '(("PRES" . "a presión") ("GRAV" . "por gravedad")
                                             ("GAS" . "gas") ("PCI" . "contra incendio")))))))

;; marca la casilla «cambiar» k (solo al modificar)
(defun ihs:tub-marca (k) (if *ihs-tub-modif* (set_tile k "1")))

(defun ihs:dlg-tub (d0 tit / id sis mat dia pend via etq flu res keys giro cal giros tp cl tkeys ck cam m0 d1)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_tub" id)) (progn (alert "No se pudo cargar el cuadro de diálogo.") (exit)))
  (ihs:paso "cuadro: datos anteriores")
  (if (not d0) (setq d0 (ihs:cfg "ULTTUB" '("AF" "CPVC" "19" 0.0 "" T nil))))
  (if (not (and (listp d0) (>= (length d0) 5))) (setq d0 '("AF" "CPVC" "19" 0.0 "" T nil)))
  (setq keys (mapcar 'car *ihs-sis*))
  (setq sis (nth 0 d0) mat (nth 1 d0) dia (nth 2 d0) pend (nth 3 d0) via (nth 4 d0)
        etq (if (> (length d0) 5) (nth 5 d0) T) flu (if (> (length d0) 6) (nth 6 d0) (ihs:grav-p sis)))
  (if (not (member sis keys)) (setq sis "AF"))
  (ihs:paso "cuadro: llenar")
  (set_tile "tit" tit)
  (ihs:fill "sis" (mapcar 'cadr *ihs-sis*))
  (set_tile "sis" (itoa (ihs:pos sis keys)))
  (ihs:fill "via" (mapcar 'cadr *ihs-via*))
  (set_tile "via" (itoa (cond ((ihs:pos via (mapcar 'car *ihs-via*))) (0))))
  (set_tile "pend" (ihs:pendstr (if pend pend 0.0)))
  (set_tile "etq" (if etq "1" "0"))
  (set_tile "flu" (if flu "1" "0"))
  (ihs:paso "cuadro: opciones nuevas")
  (set_tile "lon" (if (ihs:cfg "ETQLON" nil) "1" "0"))
  (setq giros '("C" "R" "P")
        giro (if (and (> (length d0) 8) (member (nth 8 d0) giros)) (nth 8 d0) "R")
        cal (if (> (length d0) 9) (nth 9 d0) nil))
  (ihs:fill "giro" '("Codo de 90° (esquina)" "Doblar con radio de ficha" "Preguntar en cada esquina"))
  (set_tile "giro" (itoa (cond ((ihs:pos giro giros)) (1))))
  (set_tile "cal" (if cal "1" "0"))
  (set_tile "fijo" (if *ihs-tub-fijo0* "1" "0"))
  (setq *ihs-tub-fijo0* nil *ihs-tub-fijo* nil)
  (action_tile "fijo" "(ihs:tub-marca \"c_dia\")")
  ;; clasificación: la de la tubería que se modifica, o la última usada
  (setq tkeys nil)
  (cond
    (*ihs-tub-tramo* (setq tp (car *ihs-tub-tramo*) cl (cadr *ihs-tub-tramo*)))
    ((> (length d0) 11) (setq tp (nth 10 d0) cl (nth 11 d0))))
  (setq *ihs-tub-tramo* nil)
  (if (not (assoc tp *ihs-tramos*)) (setq tp ""))
  (if (/= (type cl) 'STR) (setq cl ""))
  (set_tile "clave" cl)
  (ihs:paso "cuadro: actualizar")
  (ihs:tub-refresh)
  ;; casillas «cambiar»: solo al modificar tuberías que ya tienen datos. Se marcan solas al tocar un dato.
  (setq ck '("c_sis" "c_mat" "c_dia" "c_via" "c_pend" "c_tramo" "c_clave"))
  (foreach k ck (set_tile k "0") (mode_tile k (if *ihs-tub-modif* 0 1)))
  (mode_tile "cinfo" (if *ihs-tub-modif* 0 1))
  (if (not *ihs-tub-modif*) (set_tile "cinfo" ""))
  (action_tile "sis" (strcat "(setq sis (nth (atoi $value) keys) m0 mat d1 dia) (set_tile \"flu\" (if (ihs:grav-p sis) \"1\" \"0\")) (ihs:tub-refresh) "
                             "(ihs:tub-marca \"c_sis\") (if (/= m0 mat) (ihs:tub-marca \"c_mat\")) (if (/= d1 dia) (ihs:tub-marca \"c_dia\"))"))
  (action_tile "mat" "(setq mat (nth (atoi $value) (mapcar 'car (ihs:mats (ihs:sis-fam sis)))) d1 dia) (ihs:tub-refresh) (ihs:tub-marca \"c_mat\") (if (/= d1 dia) (ihs:tub-marca \"c_dia\"))")
  (action_tile "dia" "(setq dia (nth (atoi $value) (ihs:diams (ihs:sis-fam sis)))) (ihs:tub-marca \"c_dia\")")
  (action_tile "via" "(ihs:tub-marca \"c_via\")")
  (action_tile "pend" "(ihs:tub-marca \"c_pend\")")
  (action_tile "tramo" "(ihs:tub-marca \"c_tramo\")")
  (action_tile "clave" "(ihs:tub-marca \"c_clave\")")
  (action_tile "accept"
    (strcat "(setq res (list sis mat dia "
            "(if (ihs:grav-p sis) (atof (get_tile \"pend\")) 0.0) "
            "(if (ihs:grav-p sis) \"\" (car (nth (atoi (get_tile \"via\")) *ihs-via*))) "
            "(= (get_tile \"etq\") \"1\") (= (get_tile \"flu\") \"1\") "
            "(= (get_tile \"lon\") \"1\") (nth (atoi (get_tile \"giro\")) giros) (= (get_tile \"cal\") \"1\") "
            "(nth (atoi (get_tile \"tramo\")) tkeys) "
            "(if (member (nth (atoi (get_tile \"tramo\")) tkeys) '(\"DIS\" \"RAM\")) (strcase (get_tile \"clave\")) \"\"))) "
            "(setq cam (mapcar '(lambda (k) (= (get_tile k) \"1\")) ck) *ihs-tub-fijo* (= (get_tile \"fijo\") \"1\")) "
            "(done_dialog 1)"))
  (ihs:paso "cuadro: abierto")
  (start_dialog)
  (unload_dialog id)
  (ihs:paso "cuadro: guardar opciones")
  (if res (progn (ihs:setcfg "ULTTUB" res) (ihs:setcfg "ETQLON" (nth 7 res))))
  ;; al modificar, qué datos se cambian: (sis mat dia via pend tramo clave) como T/nil en el 13.º elemento
  (if (and res *ihs-tub-modif*) (setq res (append res (list cam))))
  (ihs:paso "pedir puntos")
  res)

;;; ---------------------------------------------------------------------------
;;;  Lista genérica -> índice elegido
;;; ---------------------------------------------------------------------------
(defun ihs:dlg-lista (tit items info / id r)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_lista" id)) (exit))
  (ihs:paso "cuadro: llenar")
  (set_tile "tit" tit)
  (set_tile "info" (if info info ""))
  (ihs:fill "lst" items)
  (set_tile "lst" "0")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (atoi $value)) (done_dialog 1)))")
  (action_tile "accept" "(setq r (atoi (get_tile \"lst\"))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  r)

(defun ihs:dlg-mueble (/ pub i)
  (setq pub (= (ihs:cfg "UMC" "PRIV") "PUB"))
  (if (setq i (ihs:dlg-lista "Seleccione el mueble   (UM = unidades mueble Hunter, UD = unidades de descarga)"
                             (mapcar '(lambda (m) (strcat (car m) "\tUM " (itoa (if pub (nth 3 m) (nth 2 m)))
                                                          "\t" (if (nth 4 m) "AF+AC" "AF") "\tUD " (itoa (nth 6 m))
                                                          "\tØ" (itoa (nth 7 m))))
                                     *ihs-muebles*)
                             (strcat "Criterio: Hunter uso " (if pub "público" "privado") " (cambiar en IHSCONFIG)")))
    (nth i *ihs-muebles*)))

(defun ihs:dlg-aparato (/ i)
  (if (setq i (ihs:dlg-lista "Aparato de consumo de Gas L.P. (consumo según Coflex PRO Gas)"
                             (mapcar '(lambda (a) (strcat (car a) "\t" (if (> (caddr a) 0) (strcat (rtos (caddr a) 2 4) " m3/h") ""))) *ihs-aparatos*)
                             nil))
    (nth i *ihs-aparatos*)))

;;; ---------------------------------------------------------------------------
;;;  Diálogo de símbolos -> nombre de bloque
;;; ---------------------------------------------------------------------------
(defun ihs:dlg-simb (/ id cat lst r ver)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_simb" id)) (exit))
  (setq cat (ihs:cfg "ULTCAT" "H"))
  (setq ver
    (lambda ()
      (setq lst (vl-remove-if-not '(lambda (s) (and (= (caddr s) cat)
                                                    (not (member (car s) '("IHS_SAM" "IHS_APGAS" "IHS_PUNTO" "IHS_FLECHA"
                                                                           "IHS_NIV" "IHS_NIVC")))))
                                  *ihs-simbolos*))
      (ihs:fill "lst" (mapcar '(lambda (s) (strcat (cadr s) (if (/= (cadddr s) "") (strcat "   (" (cadddr s) ")") ""))) lst))
      (set_tile "lst" "0")))
  (ihs:fill "cat" (mapcar 'cadr *ihs-cat*))
  (set_tile "cat" (itoa (ihs:pos cat (mapcar 'car *ihs-cat*))))
  (ver)
  (action_tile "cat" "(setq cat (car (nth (atoi $value) *ihs-cat*))) (ver)")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (car (nth (atoi $value) lst))) (done_dialog 1)))")
  (action_tile "accept" "(setq r (car (nth (atoi (get_tile \"lst\")) lst))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  (ihs:setcfg "ULTCAT" cat)
  r)

;;; ---------------------------------------------------------------------------
;;;  Diálogo de biblioteca
;;; ---------------------------------------------------------------------------
(defun ihs:dlg-biblio (f blks / id res simbs ver)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_bib" id)) (exit))
  (setq simbs (vl-remove-if '(lambda (s) (member (car s) '("IHS_SAM" "IHS_APGAS" "IHS_PUNTO" "IHS_FLECHA")))
                            *ihs-simbolos*))
  (set_tile "file" f)
  (ihs:fill "lst" blks)
  (ihs:fill "simb" (cons "(ninguno)" (mapcar 'cadr simbs)))
  (set_tile "lst" "0")
  (setq ver
    (lambda (/ b m)
      (setq b (nth (atoi (get_tile "lst")) blks))
      (setq m (vl-remove-if-not '(lambda (x) (= (cdr x) b)) (ihs:mapa)))
      (set_tile "info" (if m (strcat "Equivale a: " (ihs:desc-blk (caar m))) "Sin equivalencia"))))
  (ver)
  (action_tile "lst" "(ver) (if (= $reason 4) (progn (setq res (list \"INS\" (nth (atoi $value) blks))) (done_dialog 1)))")
  (action_tile "ins" "(setq res (list \"INS\" (nth (atoi (get_tile \"lst\")) blks))) (done_dialog 1)")
  (action_tile "cambiar" "(setq res (list \"CAMBIAR\")) (done_dialog 1)")
  (action_tile "asg"
    "(ihs:asignar-equiv (nth (atoi (get_tile \"lst\")) blks) (atoi (get_tile \"simb\")) simbs) (ver)")
  (start_dialog)
  (unload_dialog id)
  res)

(defun ihs:asignar-equiv (blk idx simbs / n)
  (ihs:mapa)
  (setq *ihs-mapa* (vl-remove-if '(lambda (x) (= (cdr x) blk)) *ihs-mapa*))
  (if (> idx 0)
    (progn
      (setq n (car (nth (1- idx) simbs)))
      (setq *ihs-mapa* (cons (cons n blk) (vl-remove-if '(lambda (x) (= (car x) n)) *ihs-mapa*)))))
  (ihs:mapa-guardar))

;;; ---------------------------------------------------------------------------
;;;  IHSCONFIG
;;; ---------------------------------------------------------------------------
(setq *ihs-escalas* '("20" "25" "50" "75" "100" "125" "150" "200" "250" "500" "1000"))
(setq *ihs-cfg-txt* '("PROY" "UBIC" "PROP" "EMPRESA" "PROYECTISTA" "CED" "DRO" "CONTACTO" "DIB" "REV" "APR" "FECHA" "FASE" "CLAVE"))

(defun ihs:dlg-cfg (/ id ok)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_cfg" id)) (exit))
  (ihs:fill "esc" *ihs-escalas*)
  (set_tile "esc" (itoa (cond ((ihs:pos (itoa (fix (ihs:esc))) *ihs-escalas*)) (3))))
  (ihs:fill "uni" '("Metros" "Milímetros"))
  (set_tile "uni" (if (= (ihs:cfg "UNI" "m") "mm") "1" "0"))
  (ihs:fill "dfmt" '("Pulgadas  (Ø 3/4\")" "Milímetros  (Ø 19 mm)" "mm y pulgadas"))
  (set_tile "dfmt" (itoa (cond ((ihs:pos (ihs:cfg "DFMT" "PULG") '("PULG" "MM" "AMBOS"))) (0))))
  (set_tile "txh" (rtos (ihs:cfg "TXH" 2.0) 2 2))
  (set_tile "napfx" (ihs:cfg "NAPFX" "NA"))
  (ihs:fill "umc" '("Hunter uso privado" "Hunter uso público"))
  (set_tile "umc" (if (= (ihs:cfg "UMC" "PRIV") "PUB") "1" "0"))
  (set_tile "lluvia" (rtos (ihs:cfg "LLUVIA" 100.0) 2 0))
  (set_tile "apb" (rtos (ihs:cfg "APB" 100.0) 2 0))
  (set_tile "gasconx" (rtos (ihs:cfg "GASCONX" 20.0) 2 0))
  (set_tile "gasmed" (if (ihs:cfg "GASMED" nil) "1" "0"))
  (set_tile "gasren" (if (ihs:cfg "GASREN" nil) "1" "0"))
  (set_tile "desp" (rtos (ihs:cfg "DESP" 0.0) 2 0))
  (set_tile "rgb" (if (ihs:cfg "RGB" T) "1" "0"))
  (set_tile "anot" (if (ihs:cfg "ANOT" nil) "1" "0"))
  (foreach k *ihs-cfg-txt* (set_tile k (ihs:cfg k "")))
  (set_tile "pminproy" (rtos (ihs:cfg "PMINPROY" 0.0) 2 1))
  (set_tile "habdep" (rtos (ihs:cfg "HABDEP" 0.0) 2 1))
  (set_tile "ndep" (itoa (ihs:cfg "NDEP" 0)))
  (set_tile "dotacion" (rtos (ihs:cfg "DOTACION" 150.0) 2 0))
  (set_tile "diasres" (rtos (ihs:cfg "DIASRES" 2.0) 2 1))
  (set_tile "ndepinfo" (strcat "Claves de departamento en los muebles: " (itoa (ihs:deptos-contar))))
  (action_tile "crit" "(ihs:dlg-criterios)")
  (action_tile "accept"
    (strcat "(progn"
            " (ihs:setcfg \"PMINPROY\" (max 0.0 (atof (get_tile \"pminproy\"))))"
            " (ihs:setcfg \"HABDEP\" (max 0.0 (atof (get_tile \"habdep\"))))"
            " (ihs:setcfg \"NDEP\" (max 0 (atoi (get_tile \"ndep\"))))"
            " (ihs:setcfg \"DOTACION\" (max 0.0 (atof (get_tile \"dotacion\"))))"
            " (ihs:setcfg \"DIASRES\" (max 0.0 (atof (get_tile \"diasres\"))))"
            " (ihs:setcfg \"ESC\" (atof (nth (atoi (get_tile \"esc\")) *ihs-escalas*)))"
            " (ihs:setcfg \"UNI\" (if (= (get_tile \"uni\") \"1\") \"mm\" \"m\"))"
            " (ihs:setcfg \"DFMT\" (nth (atoi (get_tile \"dfmt\")) '(\"PULG\" \"MM\" \"AMBOS\")))"
            " (ihs:setcfg \"TXH\" (max 1.0 (atof (get_tile \"txh\"))))"
            " (ihs:setcfg \"NAPFX\" (get_tile \"napfx\"))"
            " (ihs:setcfg \"UMC\" (if (= (get_tile \"umc\") \"1\") \"PUB\" \"PRIV\"))"
            " (ihs:setcfg \"LLUVIA\" (atof (get_tile \"lluvia\")))"
            " (ihs:setcfg \"APB\" (max 1.0 (atof (get_tile \"apb\"))))"
            " (ihs:setcfg \"GASCONX\" (atof (get_tile \"gasconx\")))"
            " (ihs:setcfg \"GASMED\" (= (get_tile \"gasmed\") \"1\"))"
            " (ihs:setcfg \"GASREN\" (= (get_tile \"gasren\") \"1\"))"
            " (ihs:setcfg \"DESP\" (atof (get_tile \"desp\")))"
            " (ihs:setcfg \"RGB\" (= (get_tile \"rgb\") \"1\"))"
            " (setq *ihs-cfg-anot* (= (get_tile \"anot\") \"1\"))"
            " (foreach k *ihs-cfg-txt* (ihs:setcfg k (get_tile k)))"
            " (setq ok T) (done_dialog 1))"))
  (start_dialog)
  (unload_dialog id)
  ok)

(defun c:IHSCONFIG (/ fe0 uni0 rgb0 an0 k)
  (ihs:start '())
  (setq fe0 (ihs:fe) uni0 (ihs:cfg "UNI" "m") rgb0 (ihs:cfg "RGB" T) an0 (ihs:anot-p) *ihs-cfg-anot* an0)
  (if (ihs:dlg-cfg)
    (progn
      (if (and (not (equal fe0 (ihs:fe) 1e-9)) (= uni0 (ihs:cfg "UNI" "m")))
        (ihs:cambio-escala fe0))
      (if (not (equal rgb0 (ihs:cfg "RGB" T)))
        (princ (strcat "\n" (itoa (ihs:colores-capas (ihs:cfg "RGB" T))) " capa(s) IHS cambiadas a "
                       (if (ihs:cfg "RGB" T) "True Color (RGB)." "color índice."))))
      (cond
        ((and *ihs-cfg-anot* (not an0))
         (ihs:setcfg "ANOT" T)
         (setq *ihs-anot-listo* nil)
         (initget "Si No")
         (if (/= "No" (getkword "\n¿Convertir a anotativos los textos y símbolos ya dibujados? [Si/No] <Si>: "))
           (progn (setq k (ihs:anot-convertir))
                  (princ (strcat "\n" (itoa (car k)) " texto(s) y " (itoa (cadr k)) " símbolo(s) anotativos.")))))
        ((and an0 (not *ihs-cfg-anot*)) (ihs:setcfg "ANOT" nil)))
      (ihs:escala-vars)
      (ihs:dimestilo)
      (ihs:actualizar-etq T)
      (princ (strcat "\nConfiguración guardada en el dibujo. Escala 1:" (itoa (fix (ihs:esc)))
                     ", LTSCALE=" (rtos (getvar "LTSCALE") 2 4)))))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  IHSCRITERIOS: criterios de cálculo del motor (velocidades, pérdidas, retorno, calentador, bombas,
;;;  cárcamo, gas, alturas, colores). Tabla en 46_criterios.lsp; cada cambio queda en el dibujo como «P:clave».
;;; ---------------------------------------------------------------------------
(defun ihs:crit-lista (/ r) (foreach g *ihs-criterios* (setq r (append r (cdr g)))) r)
(defun ihs:crit-def (k / r) (foreach c (ihs:crit-lista) (if (= (car c) k) (setq r (caddr c)))) r)
;; valor guardado en el dibujo o nil (= el del programa)
(defun ihs:crit-get (k / v) (setq v (ihs:cfg (strcat "P:" k) nil)) (if (numberp v) (float v)))
(defun ihs:crit-set (k v / d)
  (setq d (ihs:crit-def k))
  (ihs:setcfg (strcat "P:" k) (if (and (numberp v) d (not (equal (float v) d (* 1e-9 (max 1.0 (abs d)))))) (float v))))
;; número sin perder decimales (viscosidades 1e-6): texto para el cuadro y para el JSON
(defun ihs:crit-txt (x / s)
  (setq x (float x))
  (if (and (/= x 0.0) (< (abs x) 0.001))
    (setq s (rtos x 1 6))
    (progn
      (setq s (rtos x 2 6))
      (if (vl-string-search "." s) (setq s (vl-string-right-trim "." (vl-string-right-trim "0" s))))))
  (cond ((= (substr s 1 1) ".") (strcat "0" s))
        ((wcmatch s "-.*") (strcat "-0" (substr s 2)))
        (T s)))
;; pares para «parametros» del motor: criterios cambiados + lluvia y % de conexiones de gas de IHSCONFIG
(defun ihs:crit-pares (/ r v)
  (setq r (list (cons "lluvia_i" (strcat "@" (ihs:crit-txt (ihs:cfg "LLUVIA" 100.0))))
                (cons "gas_leq" (strcat "@" (ihs:crit-txt (ihs:cfg "GASCONX" 20.0))))))
  (foreach c (ihs:crit-lista)
    (if (setq v (ihs:crit-get (car c))) (setq r (cons (cons (car c) (strcat "@" (ihs:crit-txt v))) r))))
  (reverse r))

;; número escrito por el usuario: decimal o científico (1.01e-6); nil si no es número
(defun ihs:crit-num (s) (setq s (vl-string-trim " " s)) (cond ((distof s 2)) ((distof s 1))))
(defun ihs:dlg-criterios (/ id tmp g ver sel ok)
  ;; tmp: valores de trabajo (clave . valor o nil); se guardan al Aceptar
  (setq tmp (mapcar '(lambda (c) (cons (car c) (ihs:crit-get (car c)))) (ihs:crit-lista)) g 0 sel 0)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_crit" id)) (progn (unload_dialog id) (exit)))
  (ihs:fill "grp" (mapcar 'car *ihs-criterios*))
  (defun ver (/ cs)
    (setq cs (cdr (nth g *ihs-criterios*)))
    (ihs:fill "lst" (mapcar '(lambda (c / v)
                               (setq v (cdr (assoc (car c) tmp)))
                               (strcat (if v "* " "   ") (cadr c) "\t" (ihs:crit-txt (if v v (caddr c)))
                                       "\t(omisión " (ihs:crit-txt (caddr c)) ")"))
                            cs))
    (setq sel (min sel (1- (length cs))))
    (set_tile "lst" (itoa sel))
    (set_tile "val" (ihs:crit-txt (cond ((cdr (assoc (car (nth sel cs)) tmp))) ((caddr (nth sel cs))))))
    (set_tile "info" (cadr (nth sel cs))))
  (defun ihs:crit-actual () (nth sel (cdr (nth g *ihs-criterios*))))
  (set_tile "grp" "0")
  (ver)
  (action_tile "grp" "(setq g (atoi $value) sel 0) (ver)")
  (action_tile "lst" "(setq sel (atoi $value)) (ver)")
  (action_tile "cambiar"
    (strcat "(if (ihs:crit-num (get_tile \"val\"))"
            " (progn (setq tmp (subst (cons (car (ihs:crit-actual)) (ihs:crit-num (get_tile \"val\")))"
            "                         (assoc (car (ihs:crit-actual)) tmp) tmp))"
            "        (if (equal (cdr (assoc (car (ihs:crit-actual)) tmp)) (caddr (ihs:crit-actual)) 1e-12)"
            "          (setq tmp (subst (cons (car (ihs:crit-actual)) nil) (assoc (car (ihs:crit-actual)) tmp) tmp)))"
            "        (ver))"
            " (set_tile \"info\" \"Escriba un número (por ejemplo 2.5 o 1.01e-6).\"))"))
  (action_tile "omision"
    "(setq tmp (subst (cons (car (ihs:crit-actual)) nil) (assoc (car (ihs:crit-actual)) tmp) tmp)) (ver)")
  (action_tile "todos" "(setq tmp (mapcar '(lambda (x) (cons (car x) nil)) tmp)) (ver)")
  (action_tile "accept" "(setq ok T) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  (if ok
    (progn
      (foreach x tmp (ihs:crit-set (car x) (cdr x)))
      (princ (strcat "\nCriterios de cálculo guardados en el dibujo: "
                     (itoa (length (vl-remove-if-not 'cdr tmp))) " distinto(s) del valor del programa."))))
  ok)

(defun c:IHSCRITERIOS ()
  (ihs:start '())
  (ihs:dlg-criterios)
  (ihs:end))

;;; Estilo de acotación IHS
(defun ihs:dimestilo (/ fe)
  (setq fe (ihs:fe))
  (ihs:estilos)
  (foreach v (list (cons "DIMSCALE" fe) '("DIMTXT" . 2.0) '("DIMASZ" . 1.5) '("DIMTSZ" . 1.2)
                   '("DIMEXO" . 1.0) '("DIMEXE" . 1.5) '("DIMDLI" . 6.0) '("DIMGAP" . 0.8)
                   '("DIMTAD" . 1) '("DIMTIH" . 0) '("DIMTOH" . 0) '("DIMLUNIT" . 2)
                   (cons "DIMDEC" (if (= (ihs:cfg "UNI" "m") "mm") 0 2)) '("DIMZIN" . 0))
    (vl-catch-all-apply 'setvar (list (car v) (cdr v))))
  (vl-catch-all-apply 'setvar (list "DIMTXSTY" "IHS_TXT"))
  (if (tblsearch "DIMSTYLE" "IHS")
    (command "_.-DIMSTYLE" "_S" "IHS" "_Y")
    (command "_.-DIMSTYLE" "_S" "IHS"))
  (while (> (getvar "CMDACTIVE") 0) (command ""))
  T)

;;; IHSCAPAS - crea todas las capas, estilos y tipos de línea
(defun c:IHSCAPAS ()
  (ihs:start '())
  (foreach s *ihs-sis* (ihs:capa-sis (car s)) (ihs:capa-etq (car s)))
  (foreach c *ihs-capas-extra* (apply 'ihs:capa c))
  (ihs:escala-vars)
  (ihs:dimestilo)
  (princ (strcat "\nCapas, estilos de texto (IHS_TXT/IHS_TIT), tipos de línea y estilo de cota IHS listos. "
                 "LTSCALE=" (rtos (getvar "LTSCALE") 2 4)))
  (ihs:end))

;;; ---------------------------------------------------------------------------
;;;  Menú desplegable en la barra de menús
;;; ---------------------------------------------------------------------------
(setq *ihs-menu*
  '(("&Menú principal IHS..." "IHS") ("--")
    ("&Proyecto" (("&Configurar proyecto..." "IHSCONFIG") ("Crear &capas y estilos" "IHSCAPAS") ("Marco y ca&jetín" "IHSCAJETIN")
                  ("Mi &biblioteca de bloques..." "IHSBIBLIO") ("Marcos de &planta (niveles)..." "IHSNIVELES")))
    ("--")
    ("&Dibujar tubería..." "IHSTUB") ("Asignar / modificar datos..." "IHSASIGNAR") ("&Etiquetar tubería" "IHSETQ")
    ("Flecha de &flujo" "IHSFLUJO") ("Actualizar etiquetas" "IHSACTETQ") ("Doblar PEX / multicapa" "IHSCURVAR")
    ("Información de tubería" "IHSINFO") ("&Isométrico..." "IHSISO")
    ("&Quitar etiqueta, flecha o nicho" "IHSQUITAR") ("Acomodar textos encimados" "IHSACOMODAR") ("--")
    ("C&opiar instalación (departamentos)" "IHSCOPIAR") ("Reflejar instalación (espejo)" "IHSESPEJO")
    ("Clave de departamento en muebles" "IHSCLAVE") ("Clave de montantes (varios)" "IHSMONTANTE") ("--")
    ("Insertar &símbolo..." "IHSSIMB") ("Válvula en vertical (sí/no)" "IHSVERTICAL") ("Salida a &mueble..." "IHSMUEBLE") ("Aparato de &gas..." "IHSAPARATO")
    ("Datos de &bombeo" "IHSBOMBA") ("Datos de calentador o toma para equipo" "IHSEQUIPO") ("Cis&terna a contorno real" "IHSCISTERNA") ("Nicho de medi&dores" "IHSNICHO")
    ("&Registro sanitario" "IHSREG") ("&Nivel" "IHSNIV") ("Niveles de arrastre en drenaje" "IHSNIVTUB")
    ("Corte longitudinal sanitario" "IHSPERFIL") ("--")
    ("Rótulo con &elipse (Ø y gasto)" "IHSROTULO") ("Tubería a grosor &real (plano final)" "IHSREAL") ("De&talles tipo..." "IHSDETALLE") ("--")
    ("Cálculos por &sistema" (("Cálculo hidráulico (Hunter)" "IHSCALCAF") ("Cálculo sanitario (UD)" "IHSCALCSAN")
                              ("Cálculo pluvial" "IHSCALCPLU") ("Cálculo gas L.P. (Pole)" "IHSCALCGAS")))
    ("&Nudos (tees) y puntos de revisión" "IHSNUDOS") ("C&riterios de cálculo..." "IHSCRITERIOS") ("&CALCULAR TODO con Instalaciones NTC" "IHSCALCULAR")
    ("Ubicar motor de cálculo..." "IHSMOTOR") ("--")
    ("Doc&umentación" (("Cuadro de simbología" "IHSSIMBOLOGIA") ("Notas generales" "IHSNOTAS") ("Tablas de referencia" "IHSTABLAS")
                       ("Cédula de materiales" "IHSCEDULA") ("Recuadro de re&visión" "IHSREVISION")
                       ("&Llamada a detalle" "IHSLLAMADA")))
    ("--")
    ("Textos y símbolos anotativos" "IHSANOTATIVO") ("Colores RGB de capas" "IHSCOLORES") ("--") ("Ayuda" "IHSAYUDA")))

;; llena un menú; un renglón (etiqueta (renglones...)) es un submenú con flechita
(defun ihs:menu-llenar (pm l / r sm)
  (setq r 0)
  (foreach it l
    (cond
      ((= (car it) "--") (vla-addseparator pm r))
      ((listp (cadr it))
       (setq sm (vla-addsubmenu pm r (car it)))
       (ihs:menu-llenar sm (cadr it)))
      (T (vla-addmenuitem pm r (car it) (strcat "\003\003" (cadr it) " "))))
    (setq r (1+ r))))

;; crea el menú «IHS Instalaciones» o, si ya existe, lo vuelve a llenar en el orden de esta versión
(defun ihs:menu-construir (barra / mg menus pm r)
  (setq mg (vla-item (vla-get-menugroups *ihs-acad*) 0))
  (setq menus (vla-get-menus mg))
  (setq r (vl-catch-all-apply 'vla-item (list menus "IHS Instalaciones")))
  (if (vl-catch-all-error-p r)
    (setq pm (vla-add menus "IHS Instalaciones"))
    (progn
      (setq pm r)
      (while (and (> (vla-get-count pm) 0)
                  (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-delete (list (vla-item pm 0)))))))))
  (ihs:menu-llenar pm *ihs-menu*)
  (if (and barra (= (vla-get-onmenubar pm) :vlax-false))
    (vla-insertinmenubar pm (vla-get-count (vla-get-menubar *ihs-acad*))))
  (ihs:reg-put "MENUVER" *ihs-ver*)
  pm)

(defun c:IHSBARRA ()
  (ihs:menu-construir T)
  (setvar "MENUBAR" 1)
  (princ "\nMenú \"IHS Instalaciones\" en la barra de menús (con el orden de esta versión).")
  (princ))

;; al cargar: la primera vez (o con versión nueva) arma el menú solo
(defun ihs:menu-al-cargar ()
  (if (/= (ihs:reg-get "MENUVER" "") *ihs-ver*)
    (progn
      (ihs:menu-construir T)
      (if (= (getvar "MENUBAR") 0) (setvar "MENUBAR" 1))
      (princ "\nMenú «IHS Instalaciones» actualizado en la barra de menús."))))

;;; ---------------------------------------------------------------------------
;;;  Comando principal IHS y ayuda
;;; ---------------------------------------------------------------------------
(defun c:IHS (/ id cmd)
  (setq id (ihs:dcl-id))
  (if (not (new_dialog "ihs_main" id)) (exit))
  (foreach b '("IHSCONFIG" "IHSCAPAS" "IHSCAJETIN" "IHSBIBLIO" "IHSBARRA" "IHSTUB" "IHSASIGNAR" "IHSETQ"
               "IHSFLUJO" "IHSCALENTADOR" "IHSACTETQ" "IHSNUDOS" "IHSCURVAR" "IHSINFO" "IHSISO" "IHSSIMB" "IHSMUEBLE" "IHSAPARATO" "IHSREG" "IHSNIV"
               "IHSNIVTUB" "IHSPERFIL" "IHSCOPIAR" "IHSESPEJO" "IHSCLAVE" "IHSBOMBA" "IHSNICHO" "IHSANOTATIVO" "IHSCOLORES" "IHSCALCAF" "IHSCALCSAN" "IHSCALCPLU" "IHSCALCGAS" "IHSNIVELES" "IHSCALCULAR" "IHSMOTOR" "IHSSIMBOLOGIA"
               "IHSNOTAS" "IHSTABLAS" "IHSCEDULA" "IHSAYUDA" "IHSQUITAR" "IHSMONTANTE" "IHSCISTERNA" "IHSREVISION" "IHSEQUIPO" "IHSACOMODAR")
    (action_tile b (strcat "(setq cmd \"" b "\") (done_dialog 2)")))
  (set_tile "info1" (strcat "Escala 1:" (itoa (fix (ihs:esc))) "   Unidades: " (if (= (ihs:cfg "UNI" "m") "mm") "mm" "metros")))
  (set_tile "info2" (strcat "Proyecto: " (ihs:cfg "PROY" "(sin configurar)")))
  (set_tile "info3" (strcat "IHS v" *ihs-ver* "  -  AutoCAD " (substr (getvar "ACADVER") 1 4)))
  (start_dialog)
  (unload_dialog id)
  (if cmd (eval (list (read (strcat "C:" cmd)))))
  (princ))

(defun c:IHSAYUDA ()
  (textscr)
  (foreach l
    '("=================== IHS - Instalaciones Hidrosanitarias, Pluviales y Gas ==================="
      "IHS            Menú principal (cuadro con todos los botones)"
      "IHSCONFIG      Escala, unidades, formato de diámetros, criterios, datos del cajetín y del cálculo"
      "               (presión mínima de proyecto, habitantes por departamento, dotación, días de reserva)"
      "IHSCAPAS       Crea capas por sistema (colores NOM-026), textos, tipos de línea y cotas"
      "IHSCAJETIN     Marco y cajetín (clave = nombre del layout; Actualizar = datos generales en todos)"
      "IHSBIBLIO      Usa su biblioteca DWG de bloques y define equivalencias con IHS"
      "IHSBARRA       Agrega el menú 'IHS Instalaciones' a la barra de menús"
      "IHSTUB         Dibuja tubería con sistema, material, Ø, trayectoria y pendiente"
      "IHSASIGNAR     Convierte líneas existentes en tubería IHS o cambia sus datos"
      "IHSETQ         Etiqueta una tubería en el punto indicado (paralela al tramo)"
      "IHSFLUJO       Flecha de sentido de flujo"
      "IHSACTETQ      Actualiza todas las etiquetas si cambió diámetro/material/formato"
      "IHSROTULO      Rótulo con elipse sobre un grupo de tubos: TAF-Ø 3/4\" - 0.46 LPS (se actualiza al calcular)"
      "IHSDETALLE     Inserta un detalle tipo (coladera, registro, WC, lavabo...) de IHS-Detalles.dwg"
      "IHSREAL        Plano final: tubería a grosor real (capas *-REAL) con codos, tees, yees de 45° y reducciones"
      "IHSNUDOS       Crea las tees donde una tubería llega a otra del mismo sistema y pone puntos"
      "               de revisión en la capa IHS-NUDOS (no se imprime): punto = nudo, círculo gris = extremo"
      "               en mueble o símbolo, círculo naranja con cruz = extremo SUELTO (opción de recorrerlos)"
      "IHSQUITAR      Quita la etiqueta o las flechas de una tubería, o borra un nicho de medidores completo"
      "IHSCURVAR      Dobla con el radio de ficha las esquinas de tuberías PEX / multicapa ya dibujadas"
      "IHSINFO        Muestra datos y longitud de una tubería"
      "IHSISO         Isométrico: Automático desde la planta o Manual por direcciones"
      "IHSSIMB        Inserta válvulas, medidores, coladeras, bajadas, gas, contra incendio..."
      "IHSMUEBLE      Salida a mueble AF / AC / ambas / desagüe con ID (LAV-01); opción Igual para la"
      "               otra salida del mismo mueble. UM (Hunter), UD, Ø de desagüe y altura h"
      "               Calentador: tipo (paso / depósito) y capacidad. Toma para equipo (alberca, riego):"
      "               gasto en l/min, presión mínima y diámetro; su gasto se suma como gasto continuo"
      "IHSAPARATO     Aparato de gas con su consumo en m3/h"
      "IHSCISTERNA    Cisterna a contorno real: capacidad = área × tirante útil; equipo sumergible o aparte;"
      "               opción Modificar (medidas, tirante, equipo) y recalcula al estirar el contorno"
      "IHSBOMBA       Cambia potencia, número de bombas, arreglo y reserva de un equipo de bombeo; control"
      "               (hidroneumático, Easy o variador), superficie o sumergible, fases; en el cárcamo,"
      "               tipo de agua y estación prefabricada SAR 40/250/550"
      "IHSCALENTADOR  Olvida el calentador escogido para volver a escoger modelo al recalcular"
      "IHSNICHO       Nicho de medidores (agua o gas): cabezal, un medidor y clave por departamento"
      "IHSCOPIAR      Copia la instalación de un departamento: IDs nuevos, registros renumerados, tees"
      "IHSESPEJO      Igual que IHSCOPIAR pero reflejada (espejo); los textos quedan derechos"
      "IHSCLAVE       Pone la clave de departamento (D-101) en los IDs de los muebles seleccionados"
      "IHSMONTANTE    Cambia la clave (SAF-1, BAN-2...) de varios montantes a la vez"
      "IHSACOMODAR    Separa textos y rótulos IHS encimados; los que no caben quedan marcados en IHS-REVISAR"
      "IHSEQUIPO      Datos de calentador (paso L/min o depósito L) o de toma para equipo en salidas ya colocadas"
      "IHSREG         Registro sanitario con tamaño automático por profundidad y etiqueta N.T./N.A."
      "IHSNIV         Niveles N.P.T., N.A., N.T., etc."
      "IHSNIVTUB      Niveles de arrastre y longitudes en una red de drenaje (desde el inicio o la descarga)"
      "IHSPERFIL      Corte longitudinal de línea sanitaria con bandas de niveles"
      "IHSCALCAF      Cálculo hidráulico por Hunter (INIFED tablas 2.3/2.4) y asigna Ø"
      "IHSCALCSAN     Cálculo sanitario por unidades de descarga (INIFED tabla 3.3)"
      "IHSCALCPLU     Cálculo pluvial por área tributaria (INIFED tabla 3.2)"
      "IHSAREA        Área de azotea (m2) que capta cada coladera pluvial, para el cálculo con IHSCALCULAR"
      "IHSCALCGAS     Caída de presión gas L.P. por tramos, fórmula de Pole (NOM-004-SEDG)"
      "IHSNIVELES     Marcos de planta: nombre, N.P.T., entrepiso y punto base común por nivel"
      "IHSCRITERIOS   Criterios de cálculo (velocidades, pérdidas, retorno, calentador, bombas, gas...) guardados en el dibujo"
      "IHSCALCULAR    Calcula TODA la red con Instalaciones NTC y regresa Ø, registros, presiones,"
      "               marcas de revisión, memoria Word y proyecto .hidro"
      "IHSMOTOR       Ubica ihs_puente.exe (o ihs_puente.py y el comando de Python)"
      "IHSSIMBOLOGIA  Cuadro de simbología y nomenclatura con lo que hay en el dibujo"
      "IHSNOTAS       Notas generales por especialidad (personalizables con IHS_NOTAS_xxx.txt)"
      "IHSTABLAS      Tablas de equivalencias, UM/UD por mueble y factores de Pole"
      "IHSCEDULA      Cédula de materiales (metros de tubería por Ø y piezas) + CSV"
      "IHSREVISION    Recuadro (esquinas redondeadas), nube o polilínea de revisión en rojo con triángulo, nota"
      "               y renglón en la tabla REVISIONES del cajetín"
      "IHSLLAMADA     Llamada a detalle: recuadro, círculo o nube en negro (grueso en la polilínea) con burbuja, flecha o texto: DETALLE D-1, título, VER PLANO IH-05"
      "IHSVERTICAL    Marca válvulas ya puestas como verticales (en subida o bajada): IHSREAL las dibuja vistas desde arriba"
      "IHSANOTATIVO   Textos y símbolos anotativos (escalas IHS 1:xx por ventana) y convierte lo dibujado"
      "IHSCOLORES     Capas IHS en True Color (RGB, salen en color con monochrome.ctb) o color índice"
      "===========================================================================================")
    (princ (strcat "\n" l)))
  (princ))

;;; Inicialización al cargar
;; al recargar IHS se regenera el archivo de diálogos (por si cambió la versión)
(setq *ihs-dcl-file* nil)
(if (not (vl-catch-all-error-p (vl-catch-all-apply 'ihs:dcl-id '()))) nil)
(if (vl-catch-all-error-p (vl-catch-all-apply 'ihs:menu-al-cargar '())) (princ "\nNo se pudo crear el menú IHS: use IHSBARRA."))
(princ (strcat "\nIHS v" *ihs-ver* " cargado. Escriba IHS para el menú principal o IHSAYUDA para la lista de comandos."))
(princ)
