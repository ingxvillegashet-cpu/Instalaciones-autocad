;;; ===========================================================================
;;;  COPIAR Y REFLEJAR INSTALACIONES (departamentos iguales)
;;;   IHSCOPIAR : copia la instalación seleccionada a uno o varios puntos
;;;   IHSESPEJO : refleja (mirror) la instalación respecto a un eje
;;;   IHSCLAVE  : agrega o cambia la clave de departamento en los IDs de muebles
;;;  En la copia cada mueble recibe un ID nuevo (las salidas A.F., A.C. y desagüe
;;;  de un mismo mueble siguen compartiendo ID), los registros se renumeran, las
;;;  etiquetas se ligan a la tubería copiada y se forman las tees con lo existente.
;;; ===========================================================================

;; reflejo de un punto respecto a la recta a-b (plano XY)
(defun ihs:refl (p a b)
  (polar (ihs:3d a) (- (* 2.0 (angle (ihs:2d a) (ihs:2d b))) (angle (ihs:2d a) (ihs:2d p)))
         (distance (ihs:2d a) (ihs:2d p))))

;; clave siguiente: D-102 -> D-103, A3 -> A4
(defun ihs:pad (s n) (while (< (strlen s) n) (setq s (strcat "0" s))) s)
(defun ihs:clave-sig (s / i)
  (setq i (strlen s))
  (while (and (> i 0) (wcmatch (substr s i 1) "#")) (setq i (1- i)))
  (if (< i (strlen s))
    (strcat (substr s 1 i) (ihs:pad (itoa (1+ (atoi (substr s (1+ i))))) (- (strlen s) i)))
    s))

;; ID sin clave de departamento: "LAV-01 D-102" -> "LAV-01"
(defun ihs:id-base (id / p) (if (setq p (vl-string-search " " id)) (substr id 1 p) id))
;; abreviatura a partir del ID: "LAV-01" -> "LAV"
(defun ihs:id-abr (id / p) (if (setq p (vl-string-search "-" id)) (substr id 1 p) id))

;; ¿hay alguna salida con ese ID (sin contar las de la lista excl)?
(defun ihs:id-existe (id excl / ss i e r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (not r) (not (member e excl))
                 (= (strcase (cond ((cdr (assoc "ID" (ihs:getatts e)))) (""))) (strcase id)))
          (setq r T)))))
  r)

;; ID nuevo para un mueble copiado
(defun ihs:id-nuevo (id abr clave excl / n)
  (if (or (not abr) (= abr "")) (setq abr (ihs:id-abr id)))
  (cond
    ((and clave (/= clave ""))
     (setq n (strcat (ihs:id-base id) " " clave))
     (if (ihs:id-existe n excl) (strcat (ihs:id-base (ihs:id-siguiente abr)) " " clave) n))
    (T (ihs:id-siguiente abr))))

(defun ihs:pedir-clave (/ d s)
  (setq d (ihs:cfg "ULTCLAVE" ""))
  (if (/= d "") (setq d (ihs:clave-sig d)))
  (setq s (getstring (strcat "\nClave del departamento para los IDs de esta copia (ej. D-102)"
                             (if (/= d "") (strcat " <" d ">") "") ", escriba - para no usar clave: ")))
  (cond ((= s "-") (setq s "")) ((= s "") (setq s d)))
  (setq s (strcase s))
  (if (/= s "") (ihs:setcfg "ULTCLAVE" s))
  s)

;; selección: todo menos puntos de revisión, marcas del cálculo y marcos de planta
(defun ihs:sel-instalacion ()
  (princ "\nSeleccione la instalación (tuberías, salidas, símbolos, registros, etiquetas y textos): ")
  (ssget '((-4 . "<NOT") (8 . "IHS-NUDOS,IHS-REVISAR,I-MARCOS") (-4 . "NOT>"))))

;; punto de referencia de un objeto (para moverlo a su reflejo)
(defun ihs:pto-ref (o typ)
  (if (and (= typ "AcDbText") (/= (vla-get-alignment o) 0))
    (vlax-get o 'TextAlignmentPoint)
    (vlax-get o 'InsertionPoint)))

;; copia un objeto. modo "C": desplazado v; "M": reflejado en el eje a-b. Devuelve el objeto nuevo.
(defun ihs:copiar-obj (o modo v a b / typ n p q r r2)
  (setq typ (vla-get-objectname o))
  (cond
    ((= modo "C")
     (setq n (vla-copy o))
     (vla-move n (vlax-3d-point '(0.0 0.0 0.0)) (vlax-3d-point v))
     n)
    ((member typ '("AcDbBlockReference" "AcDbText" "AcDbMText"))
     ;; textos y bloques no se espejean: se llevan al punto reflejado y se giran, para que se lean derecho
     (setq n (vla-copy o) p (ihs:pto-ref n typ) q (ihs:refl p a b))
     (vla-move n (vlax-3d-point p) (vlax-3d-point q))
     (setq r (vla-get-rotation n) r2 (- (* 2.0 (angle (ihs:2d a) (ihs:2d b))) r))
     (if (or (/= typ "AcDbBlockReference") (= (vla-get-hasattributes n) :vlax-true))
       (setq r2 (ihs:legible r2)))
     (vla-rotate n (vlax-3d-point q) (- r2 r))
     n)
    (T (vla-mirror o (vlax-3d-point (ihs:3d a)) (vlax-3d-point (ihs:3d b))))))

;; IDs nuevos para las salidas copiadas (agrupadas por su ID original)
(defun ihs:copia-ids (map clave / grupos e a id nid n todos)
  (setq n 0)
  (foreach x map
    (setq e (cdr x))
    (if (and (entget e) (= (cdr (assoc 0 (entget e))) "INSERT") (= (ihs:blk-ihs e) "IHS_SAM")
             (setq a (ihs:getatts e)) (setq id (cdr (assoc "ID" a))) (/= id ""))
      (setq grupos (if (assoc id grupos)
                     (subst (cons id (cons e (cdr (assoc id grupos)))) (assoc id grupos) grupos)
                     (cons (list id e) grupos)))))
  (foreach g grupos (setq todos (append (cdr g) todos)))
  (foreach g (reverse grupos)
    (setq nid (ihs:id-nuevo (car g) (cdr (assoc "ABR" (ihs:getatts (cadr g)))) clave todos))
    (foreach e (cdr g)
      (ihs:setatts (vlax-ename->vla-object e) (list (cons "MUEBLE" nid) (cons "ID" nid))))
    (setq todos (vl-remove-if '(lambda (x) (member x (cdr g))) todos) n (1+ n)))
  n)

;; registros copiados: número nuevo en sus datos y en su etiqueta
(defun ihs:copia-regs (map / e x old new num t1 s n)
  (setq n 0)
  (foreach p map
    (setq e (cdr p))
    (if (and (entget e) (setq x (cdr (assoc "IHS_REG" (cdr (assoc -3 (entget e '("IHS_REG"))))))))
      (progn
        (setq old (cdr (car x)) num (1+ (ihs:cfg "REGNUM" 0)) new (strcat "R-" (itoa num)) n (1+ n))
        (ihs:setcfg "REGNUM" num)
        (entmod (append (entget e) (list (list -3 (cons "IHS_REG" (cons (cons 1000 new) (cdr x)))))))
        (foreach q map
          (setq t1 (cdr q))
          (if (and (entget t1) (= (cdr (assoc 0 (entget t1))) "MTEXT")
                   (setq s (cdr (assoc 1 (entget t1))))
                   (= (substr s 1 (+ 2 (strlen old))) (strcat old "\\P")))
            (entmod (subst (cons 1 (strcat new (substr s (1+ (strlen old))))) (assoc 1 (entget t1)) (entget t1))))))))
  n)

;; etiquetas copiadas: se ligan a la tubería copiada (en el reflejo se vuelven a colocar)
(defun ihs:copia-etqs (map modo / t1 x h e0 np pt)
  (foreach p map
    (setq t1 (cdr p))
    (if (and (entget t1) (setq x (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ"))))))))
      (progn
        (setq h (cdr (assoc 1005 x)) e0 (if h (handent h)) np (if e0 (cdr (assoc e0 map))))
        (cond
          ((not (and np (entget np))) (entdel t1))
          ((and (= modo "M") (ihs:etq-lon-p x)) (entdel t1))   ; la vuelve a poner la etiqueta principal
          ((= modo "M")
           (setq pt (cdr (assoc 11 (entget t1))))
           (if (or (not pt) (equal (ihs:2d pt) '(0.0 0.0) 1e-9)) (setq pt (cdr (assoc 10 (entget t1)))))
           (entdel t1)
           (ihs:etiquetar np pt))
          (T (entmod (append (entget t1) (list (list -3 (append (list "IHS_ETQ" (cons 1005 (cdr (assoc 5 (entget np)))))
                                                  (if (ihs:etq-lon-p x) (list (cons 1000 "L")))))))))))))
  T)

;; texto de clave ligado (nicho): la tubería copiada se liga al texto copiado, o se desliga
(defun ihs:copia-cltxt (map / x h e0 nt)
  (foreach p map
    (if (and (entget (cdr p))
             (setq x (cdr (assoc "IHS_CLTXT" (cdr (assoc -3 (entget (cdr p) '("IHS_CLTXT"))))))))
      (progn
        (setq h (cdr (assoc 1005 x)) e0 (if h (handent h)) nt (if e0 (cdr (assoc e0 map))))
        (entmod (append (entget (cdr p))
                        (list (list -3 (if (and nt (entget nt))
                                         (list "IHS_CLTXT" (cons 1005 (cdr (assoc 5 (entget nt)))))
                                         (list "IHS_CLTXT"))))))))))

;; copia la selección ss. Devuelve el número de objetos copiados.
(defun ihs:copiar-inst (ss modo v a b / clave i e n map nm nr nt d)
  (setq clave (ihs:pedir-clave) i 0 nt 0)
  (ihs:paso "copiar objetos")
  (repeat (sslength ss)
    (setq e (ssname ss i) i (1+ i))
    (setq n (vl-catch-all-apply 'ihs:copiar-obj (list (vlax-ename->vla-object e) modo v a b)))
    (if (and n (not (vl-catch-all-error-p n)))
      (setq map (cons (cons e (vlax-vla-object->ename n)) map))))
  (ihs:paso "IDs de muebles")
  (setq nm (ihs:copia-ids map clave))
  (ihs:paso "registros")
  (setq nr (ihs:copia-regs map))
  (ihs:paso "etiquetas")
  (ihs:copia-etqs map modo)
  (ihs:copia-cltxt map)
  ;; tuberías de distribución y ramaleo: la clave del departamento nuevo
  (if (/= clave "")
    (foreach x map
      (if (and (entget (cdr x)) (setq d (ihs:getdata (cdr x))) (/= (nth 6 d) ""))
        (ihs:settramo (cdr x) (nth 5 d) clave))))
  (ihs:paso "tees")
  (foreach x map
    (if (and (entget (cdr x)) (member (cdr (assoc 0 (entget (cdr x)))) '("LINE" "LWPOLYLINE"))
             (ihs:getdata (cdr x)))
      (setq nt (+ nt (ihs:nudos (cdr x))))))
  (ihs:actualizar-etq T)
  (ihs:marcar-nudos)
  (ihs:paso nil)
  (princ (strcat "\n" (itoa (length map)) " objeto(s) copiado(s): " (itoa nm) " mueble(s) con ID nuevo"
                 (if (/= clave "") (strcat " (clave " clave ")") "")
                 ", " (itoa nr) " registro(s) renumerado(s), " (itoa nt) " tee(s) con la red existente."))
  (length map))

(defun c:IHSCOPIAR (/ ss base dest)
  (ihs:start '())
  (if (and (setq ss (ihs:sel-instalacion))
           (setq base (getpoint "\nPunto base (por ejemplo una esquina o un eje del departamento): ")))
    (while (setq dest (getpoint base "\nPunto de destino de la copia <terminar>: "))
      (ihs:copiar-inst ss "C" (mapcar '- (ihs:3d (ihs:w dest)) (ihs:3d (ihs:w base))) nil nil)))
  (ihs:end))

(defun c:IHSESPEJO (/ ss a b)
  (ihs:start '("MIRRTEXT"))
  (setvar "MIRRTEXT" 0)
  (if (and (setq ss (ihs:sel-instalacion))
           (setq a (getpoint "\nPrimer punto del eje de simetría: "))
           (setq b (getpoint a "\nSegundo punto del eje de simetría: ")))
    (ihs:copiar-inst ss "M" nil (ihs:w a) (ihs:w b)))
  (ihs:end))

;;; IHSCLAVE - pone la clave de departamento a los muebles seleccionados (y a sus otras salidas)
(defun c:IHSCLAVE (/ ss i e id ids clave n ss2 j nid)
  (ihs:start '())
  (princ "\nSeleccione las salidas a mueble del departamento: ")
  (if (setq ss (ssget '((0 . "INSERT") (66 . 1))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (if (and (= (ihs:blk-ihs e) "IHS_SAM") (setq id (cdr (assoc "ID" (ihs:getatts e)))) (/= id "")
                 (not (member id ids)))
          (setq ids (cons id ids))))
      (if (not ids)
        (progn
          (princ "\nNo seleccionó salidas a mueble IHS (las que pone IHSMUEBLE, con ID como LAV-01 o CAL-01).")
          (princ "\nUn símbolo insertado con IHSSIMB no lleva ID ni clave: para el calentador use IHSMUEBLE, opción Calentador.")
          (exit)))
      (setq clave (strcase (getstring (strcat "\nClave del departamento (ej. D-101) <" (ihs:cfg "ULTCLAVE" "D-101") ">: "))))
      (if (= clave "") (setq clave (ihs:cfg "ULTCLAVE" "D-101")))
      (ihs:setcfg "ULTCLAVE" clave)
      (setq n 0 ss2 (ssget "_X" '((0 . "INSERT") (66 . 1))))
      (foreach id ids
        (setq nid (strcat (ihs:id-base id) " " clave) j 0)
        (repeat (sslength ss2)
          (setq e (ssname ss2 j) j (1+ j))
          (if (= (cdr (assoc "ID" (ihs:getatts e))) id)
            (ihs:setatts (vlax-ename->vla-object e) (list (cons "MUEBLE" nid) (cons "ID" nid)))))
        (setq n (1+ n)))
      (princ (strcat "\n" (itoa n) " mueble(s) con la clave " clave "."))))
  (ihs:end))
