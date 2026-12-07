;;; ===========================================================================
;;;  IHSCISTERNA : cisterna a contorno real
;;;    - contorno por 2 esquinas o polilínea cerrada existente
;;;    - muro opcional (espesor hacia afuera), diagonales o achurado ligero
;;;    - rótulo CISTERNA + capacidad = área interior × tirante útil
;;;    - equipo: sumergible (dentro), equipo aparte (fuera, succión SUM) o ninguno
;;;    - Modificar: relee el área (si se estiró con pinzamientos) y rehace rótulo y muro
;;;  Los datos van en XDATA "IHS_CIS" del contorno:
;;;    1040 tirante  1040 bordo libre  1040 espesor  1000 relleno  1000 equipo
;;;    1000 rótulo   1000 muro         1000 relleno (handles como texto, "" si no hay)
;;; ===========================================================================

(defun ihs:cis-xd (e / x)
  (if (setq x (cdr (assoc "IHS_CIS" (cdr (assoc -3 (entget e '("IHS_CIS")))))))
    (list (cdr (nth 0 x)) (cdr (nth 1 x)) (cdr (nth 2 x)) (cdr (nth 3 x)) (cdr (nth 4 x))
          (cdr (nth 5 x)) (cdr (nth 6 x)) (cdr (nth 7 x)))))

(defun ihs:cis-put (e tir bl esp rel eq hr hm hh)
  (if (not (tblsearch "APPID" "IHS_CIS")) (regapp "IHS_CIS"))
  (entmod (append (vl-remove-if '(lambda (g) (= (car g) -3)) (entget e))
                  (list (list -3 (list "IHS_CIS" (cons 1040 tir) (cons 1040 bl) (cons 1040 esp)
                                       (cons 1000 rel) (cons 1000 eq)
                                       (cons 1000 hr) (cons 1000 hm) (cons 1000 hh)))))))

(defun ihs:handle (e) (if e (cdr (assoc 5 (entget e))) ""))
(defun ihs:de-handle (h / e) (if (and h (/= h "") (setq e (handent h)) (entget e)) e))

;; borra la entidad del handle h (si existe)
(defun ihs:borra-handle (h / e) (if (setq e (ihs:de-handle h)) (entdel e)))

;; caja (xmin ymin xmax ymax) de una polilínea
(defun ihs:caja-pl (e / v)
  (setq v (ihs:vertices e))
  (list (apply 'min (mapcar 'car v)) (apply 'min (mapcar 'cadr v))
        (apply 'max (mapcar 'car v)) (apply 'max (mapcar 'cadr v))))

;; número con separador de miles: 12000 -> "12,000"
(defun ihs:miles (n / s r)
  (setq s (itoa (fix (+ 0.5 n))) r "")
  (while (> (strlen s) 3)
    (setq r (strcat "," (substr s (- (strlen s) 2)) r) s (substr s 1 (- (strlen s) 3))))
  (strcat s r))

;; litros requeridos por dotación × usuarios × días (nil si no hay datos)
(defun ihs:cis-requerido (/ hab nd dot dias)
  (setq hab (ihs:cfg "HABDEP" 0.0) nd (ihs:cfg "NDEP" 0)
        dot (ihs:cfg "DOTACION" 0.0) dias (ihs:cfg "DIASRES" 0.0))
  (if (and hab (> hab 0) dot (> dot 0) dias (> dias 0))
    (progn
      (if (or (not nd) (<= nd 0)) (setq nd (max 1 (ihs:deptos-contar))))
      (* hab nd dot dias))))

;; muro (offset hacia afuera) del contorno e, espesor esp en m. Devuelve la entidad o nil
(defun ihs:cis-muro (e esp lay / o r a1 a2 x)
  (if (> esp 0)
    (progn
      (setq o (vlax-ename->vla-object e) a1 (vla-get-area o))
      (foreach d (list (* esp (ihs:u)) (- (* esp (ihs:u))))
        (if (not r)
          (progn
            (setq x (vl-catch-all-apply 'vla-offset (list o d)))
            (if (not (vl-catch-all-error-p x))
              (progn
                (setq x (car (vlax-safearray->list (vlax-variant-value x))) a2 (vla-get-area x))
                (if (> a2 a1)
                  (progn (vla-put-layer x lay) (setq r (vlax-vla-object->ename x)))
                  (vla-delete x)))))))
      r)))

;; relleno: "Diagonales" (rectángulo envolvente) o "Achurado"
(defun ihs:cis-relleno (e rel lay / c h o)
  (cond
    ((= rel "Diagonales")
     (setq c (ihs:caja-pl e))
     (ihs:ln (list (nth 0 c) (nth 1 c)) (list (nth 2 c) (nth 3 c)) lay)
     (setq h (entlast))
     (ihs:ln (list (nth 0 c) (nth 3 c)) (list (nth 2 c) (nth 1 c)) lay)
     ;; las dos líneas se agrupan con un handle doble "h1;h2"
     (strcat (ihs:handle h) ";" (ihs:handle (entlast))))
    ((= rel "Achurado")
     (setq o (vl-catch-all-apply 'vla-addhatch (list (ihs:space) 1 "ANSI31" :vlax-true)))
     (if (vl-catch-all-error-p o)
       ""
       (progn
         (vla-appendouterloop o (vlax-make-variant
                                  (vlax-safearray-fill (vlax-make-safearray vlax-vbObject '(0 . 0))
                                                       (list (vlax-ename->vla-object e)))))
         (vla-put-patternscale o (ihs:fe))
         (vla-put-layer o lay)
         (vla-put-color o 8)
         (vl-catch-all-apply 'vla-evaluate (list o))
         (ihs:handle (vlax-vla-object->ename o)))))
    (T "")))

(defun ihs:cis-borra-relleno (hh)
  (foreach h (ihs:str2lst hh ";") (ihs:borra-handle h)))

;; texto del rótulo
(defun ihs:cis-texto (e tir bl / a c lit req s)
  (setq a (/ (vla-get-area (vlax-ename->vla-object e)) (* (ihs:u) (ihs:u)))
        c (ihs:caja-pl e)
        lit (* a tir 1000.0))
  (setq s (strcat "CISTERNA\\PCAP. ÚTIL " (ihs:miles lit) " L"
                  "\\P" (rtos (/ (- (nth 2 c) (nth 0 c)) (ihs:u)) 2 2) " x "
                  (rtos (/ (- (nth 3 c) (nth 1 c)) (ihs:u)) 2 2) " m (interior)"
                  "\\PTIRANTE ÚTIL " (rtos tir 2 2) " m + B.L. " (rtos bl 2 2) " m"))
  (if (and (setq req (ihs:cis-requerido)) (< lit req))
    (princ (strcat "\nAVISO: la cisterna da " (ihs:miles lit) " L y la dotación × días de reserva pide "
                   (ihs:miles req) " L. Aumente área o tirante.")))
  (if req (princ (strcat "\nRequerido por dotación: " (ihs:miles req) " L; colocado: " (ihs:miles lit) " L.")))
  (list s lit))

;; dibuja (o redibuja) muro, relleno y rótulo de la cisterna e
(defun ihs:cis-dibujar (e tir bl esp rel eq hr hm hh pr / lay t1 r m h ro c)
  (setq lay (ihs:capa-extra "IH-CISTERNA"))
  (ihs:borra-handle hm)
  (ihs:cis-borra-relleno hh)
  (setq m (ihs:cis-muro e esp lay)
        h (ihs:cis-relleno e rel lay)
        t1 (ihs:cis-texto e tir bl))
  (if (setq ro (ihs:de-handle hr))
    (vla-put-textstring (vlax-ename->vla-object ro) (car t1))
    (progn
      (setq c (ihs:caja-pl e))
      (if (not pr) (setq pr (list (/ (+ (nth 0 c) (nth 2 c)) 2.0) (/ (+ (nth 1 c) (nth 3 c)) 2.0) 0.0)))
      (ihs:mtxt pr (ihs:txh) (* 45.0 (ihs:fe)) (car t1) lay)
      (setq ro (entlast))
      (vl-catch-all-apply 'vla-put-attachmentpoint (list (vlax-ename->vla-object ro) 5))
      (vl-catch-all-apply 'vla-put-insertionpoint (list (vlax-ename->vla-object ro) (vlax-3d-point pr)))))
  (ihs:cis-put e tir bl esp rel eq (ihs:handle ro) (ihs:handle m) h)
  (cadr t1))

;; equipo de bombeo de la cisterna
(defun ihs:cis-equipo (e eq / c p n)
  (setq c (ihs:caja-pl e))
  (cond
    ((= eq "Sumergible")
     (setq p (getpoint "\nUbicación de la bomba sumergible dentro de la cisterna <centro>: "))
     (setq p (if p (ihs:w p) (list (/ (+ (nth 0 c) (nth 2 c)) 2.0) (+ (nth 1 c) (* 0.25 (- (nth 3 c) (nth 1 c)))) 0.0)))
     (ihs:insertar "IHS_BOMBA" p 0.0 (ihs:fe) (ihs:simb-capa "IHS_BOMBA")
                   (ihs:pedir-bombeo "IHS_BOMBA"
                                     (list (cons "_BOM" (ihs:bom-cambiar (ihs:cfg "BOM_IHS_BOMBA" "") "TIPO" "SUM")))))
     (princ "\nBomba sumergible insertada: es la fuente del cálculo. Arranque la tubería de A.F. desde ella."))
    ((= eq "Aparte")
     (initget "Hidroneumatico Bomba")
     (setq n (if (= (getkword "\nEquipo fuera de la cisterna [Hidroneumatico/Bomba] <Hidroneumatico>: ") "Bomba")
               "IHS_BOMBA" "IHS_HIDRO"))
     (if (setq p (getpoint "\nUbicación del equipo (fuera de la cisterna) <después>: "))
       (progn
         (ihs:insertar n (ihs:w p) 0.0 (ihs:fe) (ihs:simb-capa n) (ihs:pedir-bombeo n nil))
         (princ "\nEquipo insertado: es la fuente del cálculo. Dibuje la succión de la cisterna al equipo como tramo SUM (no se calcula); el desnivel + pérdidas de succión ya quedó en HSUCC."))
       (princ "\nInserte después la bomba o el hidroneumático con IHSSIMB, fuera de la cisterna; la succión va como tramo SUM.")))
    (T (princ "\nSin equipo: la cisterna queda como dibujo y capacidad (abastecimiento por gravedad o tinaco)."))))

;; número con valor actual v (bits de initget: 6 = positivo, 4 = admite cero)
(defun ihs:cis-num (msg k v bits / r)
  (initget bits)
  (setq r (getreal (strcat msg " <" (rtos v 2 2) ">: ")))
  (if (not r) (setq r v))
  (ihs:setcfg k r)
  r)

(defun ihs:cis-pedir (tir bl esp rel / v k)
  (setq tir (ihs:cis-num "\nTirante útil de agua en m" "CISTIR" tir 6)
        bl (ihs:cis-num "\nBordo libre en m" "CISBL" bl 4)
        esp (ihs:cis-num "\nEspesor del muro en m (0 = sin muro)" "CISESP" esp 4))
  (initget "Diagonales Achurado Nada")
  (setq k (getkword (strcat "\nRelleno [Diagonales/Achurado/Nada] <" rel ">: ")))
  (if k (setq rel k))
  (ihs:setcfg "CISREL" rel)
  (list tir bl esp rel))

(defun ihs:cis-nueva (/ k p1 p2 e s d eq lit)
  (initget "Rectangulo Seleccionar")
  (setq k (getkword "\nContorno interior de la cisterna [Rectangulo/Seleccionar polilinea cerrada] <Rectangulo>: "))
  (cond
    ((= k "Seleccionar")
     (if (and (setq s (entsel "\nSeleccione la polilínea cerrada (contorno interior): "))
              (= (cdr (assoc 0 (entget (car s)))) "LWPOLYLINE")
              (= 1 (logand 1 (cdr (assoc 70 (entget (car s)))))))
       (progn (setq e (car s)) (vla-put-layer (vlax-ename->vla-object e) (ihs:capa-extra "IH-CISTERNA")))
       (princ "\nNo es una polilínea cerrada.")))
    ((and (setq p1 (getpoint "\nPrimera esquina interior: ")) (setq p2 (getcorner p1 "\nEsquina opuesta: ")))
     (setq e (ihs:rect (ihs:w p1) (ihs:w p2) (ihs:capa-extra "IH-CISTERNA")))))
  (if e
    (progn
      (if (ihs:cis-xd e)
        (princ "\nEsa polilínea ya es una cisterna IHS: use la opción Modificar.")
        (progn
          (setq d (ihs:cis-pedir (ihs:cfg "CISTIR" 1.5) (ihs:cfg "CISBL" 0.3) (ihs:cfg "CISESP" 0.15)
                                 (ihs:cfg "CISREL" "Diagonales")))
          (initget "Sumergible Aparte Ninguno")
          (setq eq (getkword (strcat "\nEquipo de bombeo [Sumergible/Aparte (fuera de la cisterna)/Ninguno] <"
                                     (ihs:cfg "CISEQ" "Aparte") ">: ")))
          (if (not eq) (setq eq (ihs:cfg "CISEQ" "Aparte")))
          (ihs:setcfg "CISEQ" eq)
          (setq p1 (getpoint "\nUbicación del rótulo <centro>: "))
          (setq lit (ihs:cis-dibujar e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) eq "" "" "" (if p1 (ihs:w p1))))
          (princ (strcat "\nCisterna de " (ihs:miles lit) " L útiles en la capa IH-CISTERNA."))
          (ihs:cis-equipo e eq))))))

;; todas las cisternas IHS del dibujo
(defun ihs:cis-todas (/ ss i r)
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE") (-3 ("IHS_CIS")))))
    (progn (setq i 0) (repeat (sslength ss) (setq r (cons (ssname ss i) r) i (1+ i)))))
  r)

;; cisterna a la que pertenece la entidad e (contorno, rótulo, muro o relleno)
(defun ihs:cis-de (e / h r)
  (if (ihs:cis-xd e)
    e
    (progn
      (setq h (ihs:handle e))
      (foreach c (ihs:cis-todas)
        (if (and (not r) (member h (append (list (nth 5 (ihs:cis-xd c)) (nth 6 (ihs:cis-xd c)))
                                          (ihs:str2lst (nth 7 (ihs:cis-xd c)) ";"))))
          (setq r c)))
      r)))

(defun ihs:cis-modificar (/ s e x d lit k l)
  (setq s (entsel "\nSeleccione la cisterna (contorno, muro o rótulo) <Enter = recalcular todas>: "))
  (cond
    ((not s)
     (setq l (ihs:cis-todas))
     (foreach c l
       (setq x (ihs:cis-xd c))
       (ihs:cis-dibujar c (nth 0 x) (nth 1 x) (nth 2 x) (nth 3 x) (nth 4 x) (nth 5 x) (nth 6 x) (nth 7 x) nil))
     (princ (strcat "\n" (itoa (length l)) " cisterna(s) recalculada(s) con su área actual.")))
    ((not (setq e (ihs:cis-de (car s)))) (princ "\nEso no es una cisterna IHS."))
    (T
     (setq x (ihs:cis-xd e))
     (setq d (ihs:cis-pedir (nth 0 x) (nth 1 x) (nth 2 x) (nth 3 x)))
     (setq lit (ihs:cis-dibujar e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 x) (nth 5 x) (nth 6 x) (nth 7 x) nil))
     (princ (strcat "\nCisterna actualizada: " (ihs:miles lit) " L útiles."))
     (initget "Si No")
     (if (= "Si" (getkword "\n¿Cambiar el equipo de bombeo? [Si/No] <No>: "))
       (progn
         (initget "Sumergible Aparte Ninguno")
         (if (setq k (getkword "\nEquipo [Sumergible/Aparte/Ninguno]: "))
           (progn
             (ihs:cis-put e (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) k (nth 5 (ihs:cis-xd e))
                          (nth 6 (ihs:cis-xd e)) (nth 7 (ihs:cis-xd e)))
             (princ "\nBorre a mano el equipo anterior si ya no va.")
             (ihs:cis-equipo e k))))))))

(defun c:IHSCISTERNA (/ k)
  (ihs:start '("OSMODE"))
  (initget "Nueva Modificar")
  (setq k (getkword "\nCisterna [Nueva/Modificar (o recalcular tras estirar)] <Nueva>: "))
  (if (= k "Modificar") (ihs:cis-modificar) (ihs:cis-nueva))
  (ihs:end))
