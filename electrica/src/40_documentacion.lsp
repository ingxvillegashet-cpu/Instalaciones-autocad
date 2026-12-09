;;; ===========================================================================
;;;  RECONOCER PLANOS EXISTENTES, RESUMEN POR CIRCUITO Y SIMBOLOGÍA
;;;   IELRECONOCER  : da datos IEL a los bloques de un plano ya dibujado (Altillo 55)
;;;   IELRESUMEN    : salidas y carga por tablero y circuito (y CSV junto al DWG)
;;;   IELSIMBOLOGIA : cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN con lo que hay en el dibujo
;;; ===========================================================================

;;; «TB.15» -> ("TB" "15");  «TG.1,3» -> ("TG" "1,3");  «A3» -> ("A" "3");  si no parece circuito -> nil
(defun iel:parse-cto (s / s2 i c tab num ok)
  (setq s2 (strcase (iel:trim s)))
  (if (and (> (strlen s2) 1) (< (strlen s2) 12) (not (vl-string-search " " s2)))
    (progn
      (setq i 1 tab "" num "")
      (while (and (<= i (strlen s2)) (wcmatch (setq c (substr s2 i 1)) "@")) (setq tab (strcat tab c) i (1+ i)))
      (if (and (<= i (strlen s2)) (= (substr s2 i 1) ".")) (setq i (1+ i)))
      (setq num (substr s2 i) ok (and (> (strlen num) 0) (wcmatch (substr num 1 1) "#")))
      (setq i 1)
      (while (and ok (<= i (strlen num)))
        (if (not (wcmatch (substr num i 1) "#,`,,-")) (setq ok nil))
        (setq i (1+ i)))
      (if (and ok (> (strlen tab) 0) (< (strlen tab) 4)) (list tab num)))))
;; etiqueta de circuito de plano: el tablero empieza con T (TB.15, TG.1,3); FC.2, LJ03, A29 no cuentan
(defun iel:parse-etq (s / c)
  (if (and (setq c (iel:parse-cto s)) (> (strlen (car c)) 1) (= (substr (car c) 1 1) "T")) c))
;; punto donde se VE el símbolo: centro de su contorno (muchos bloques tienen el punto base lejos del dibujo)
(defun iel:pos-simbolo (e / o mn mx)
  (setq o (vlax-ename->vla-object e))
  (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list o 'mn 'mx)))
    (iel:2d (cdr (assoc 10 (entget e))))
    (progn
      (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
      (list (/ (+ (car mn) (car mx)) 2.0) (/ (+ (cadr mn) (cadr mx)) 2.0)))))
;; la etiqueta de circuito más cercana a e dentro de r: (punto texto ename) o nil
(defun iel:etq-cercana (e textos r / pc best d)
  (setq pc (iel:pos-simbolo e))
  (foreach x textos
    (if (< (setq d (distance pc (car x))) r) (setq r d best x)))
  best)
;; liga el texto de etiqueta con su símbolo y devuelve los datos ETQ
(defun iel:ligar-etq (e best)
  (entmod (append (entget (caddr best)) (list (list -3 (list "IEL_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
  (list (cons "ETQ" (cdr (assoc 5 (entget (caddr best)))))))

;; textos del modelo que parecen etiqueta de circuito: ((punto texto ename) ...)
(defun iel:textos-cto (/ ss i e d s r)
  (if (setq ss (ssget "_X" '((0 . "TEXT,MTEXT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (entget e))
      (setq s (if (= (cdr (assoc 0 d)) "MTEXT") (vla-get-textstring (vlax-ename->vla-object e)) (cdr (assoc 1 d))))
      (if (and (not (iel:etq-dueno e)) (iel:parse-etq (iel:limpiar-mtext s)))
        (setq r (cons (list (iel:2d (cdr (assoc 10 d))) (iel:limpiar-mtext s) e) r)))))
  r)
(defun iel:etq-dueno (t1 / x)
  (setq x (cdr (assoc "IEL_ETQ" (cdr (assoc -3 (entget t1 '("IEL_ETQ")))))))
  (cdr (assoc 1005 x)))
;; quita códigos de formato de MText ({\fArial|b0;TB.15} -> TB.15)
(defun iel:limpiar-mtext (s / p q)
  (setq s (vl-string-trim "{}" s))
  (while (and (= (substr s 1 1) "\\") (setq p (vl-string-search ";" s))) (setq s (substr s (+ p 2))))
  (while (setq q (vl-string-search "}" s)) (setq s (vl-string-subst "" "}" s)))
  (iel:trim s))

;; datos IEL para un bloque que todavía no los tiene; devuelve T si lo reconoció
(defun iel:reconocer-uno (e textos / n tp a d k pc best dmin r c w nom)
  (setq n (iel:blk-nombre e) tp (iel:tipo-de-bloque n) a (iel:getatts e))
  (if (and (not tp) (assoc "ZONA" a) (assoc "CTO" a)) (setq tp "LUM"))
  (if (and tp (not (iel:es-iel e)))
    (progn
      (setq d (list (cons "TIPO" tp) (cons "BLK" n)))
      (cond
        ((= tp "LUM")
         (setq w (iel:cfg (strcat "W:" n) (if (iel:lum n) (nth 3 (iel:lum n)) 10)))
         ;; manda la etiqueta TB.x del plano; el atributo CTO solo si no hay etiqueta cerca
         (setq best (iel:etq-cercana e textos (* 0.9 (iel:fsimb))))
         (setq c (if best (iel:parse-cto (cadr best)) (iel:parse-cto (cond ((cdr (assoc "CTO" a))) ("")))))
         (if (and c (not best) (= (strlen (car c)) 1)) (setq c (list (strcat "T" (car c)) (cadr c))))
         (setq d (append d (list (cons "NOMBRE" (cond ((cdr (assoc "NOMBRE" a))) (n))) (cons "ZONA" (cond ((cdr (assoc "ZONA" a))) ("")))
                                 (cons "W" (iel:num w)) (cons "POL" "1") (cons "TAB" (if c (car c) "")) (cons "CTO" (if c (cadr c) "")))))
         (if best (setq d (append d (iel:ligar-etq e best)))))
        ((= (nth 2 (iel:tipo tp)) "APA")
         (setq d (append d (list (cons "ZONA" (cond ((cdr (assoc "ZONA" a))) ("")))))))
        ((= tp "TABLERO")
         ;; solo los que tienen cerca su letrero TABLERO "B" (los de cuadros y detalles se ignoran)
         (setq pc (iel:pos-simbolo e) dmin (* 2.5 (iel:fsimb)) best nil)
         (foreach x (iel:textos-tablero)
           (if (< (setq r (distance pc (car x))) dmin) (setq dmin r best x)))
         (cond
           ((not best) (setq d nil))
           ;; el mismo tablero dibujado otra vez (otra planta, diagrama): referencia, no se duplica
           ((member (setq nom (cadr best)) (mapcar 'car (iel:tableros)))
            (setq d (list (cons "TIPO" "TABREF") (cons "BLK" n) (cons "NOMBRE" nom))))
           (T (setq d (append d (list (cons "NOMBRE" nom) (cons "SIS" (iel:cfg "SISTEMA" "1F-3H"))))))))
        ((nth 4 (iel:cat (nth 2 (iel:tipo tp))))
         ;; contacto / equipo: la etiqueta de circuito más cercana
         (setq k (iel:tipo tp) best (iel:etq-cercana e textos (* 0.9 (iel:fsimb))))
         (setq c (if best (iel:parse-cto (cadr best))))
         (setq d (append d (list (cons "W" (iel:num (iel:cfg (strcat "W:" tp) (nth 5 k)))) (cons "POL" (itoa (if (and c (vl-string-search "," (cadr c))) (max 2 (nth 6 k)) (nth 6 k))))
                                 (cons "TAB" (if c (car c) "")) (cons "CTO" (if c (cadr c) "")))))
         (if best (setq d (append d (iel:ligar-etq e best))))))
      (if d (progn (iel:dat-put e d) T)))))
;; letreros de tablero del modelo: ((punto clave) ...)  TABLERO "B" -> TB
(defun iel:textos-tablero (/ ss i e d s r c)
  (if (not *iel-txtab*)
    (progn
      (if (setq ss (ssget "_X" '((0 . "TEXT,MTEXT") (410 . "Model"))))
        (repeat (setq i (sslength ss))
          (setq e (ssname ss (setq i (1- i))) d (entget e))
          (setq s (strcase (iel:limpiar-mtext (if (= (cdr (assoc 0 d)) "MTEXT") (vla-get-textstring (vlax-ename->vla-object e)) (cdr (assoc 1 d))))))
          (if (wcmatch s "TABLERO *")
            (progn
              (setq c (iel:trim (vl-string-trim "\" '" (substr s 9))))
              (if (and (> (strlen c) 0) (< (strlen c) 4))
                (setq r (cons (list (iel:2d (cdr (assoc 10 d))) (if (= (strlen c) 1) (strcat "T" c) c)) r)))))))
      (setq *iel-txtab* (if r r (list nil)))))
  (vl-remove nil *iel-txtab*))
(defun iel:reconocer-ss (ss / i n textos)
  (setq n 0 textos (iel:textos-cto) *iel-txtab* nil)
  (if ss
    (repeat (setq i (sslength ss))
      (if (iel:reconocer-uno (ssname ss (setq i (1- i))) textos) (setq n (1+ n)))))
  n)

(defun c:IELRECONOCER (/ ss n)
  (iel:start '())
  (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
  (princ "\nSeleccione los símbolos a reconocer (Enter = todo el modelo): ")
  (setq ss (ssget '((0 . "INSERT"))))
  (if (not ss) (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model")))))
  (setq n (iel:reconocer-ss ss))
  (princ (strcat "\n" (itoa n) " símbolo(s) reconocidos y con datos IEL. Revise potencias con IELRESUMEN y cámbielas con IELDATOS."))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Salidas del dibujo con su información: ((ename datos) ...)
;;; ---------------------------------------------------------------------------
(defun iel:salidas (/ ss i e d r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (iel:dat e))
      (setq r (cons (list e d) r))))
  r)
(defun iel:desc-salida (d / tp)
  (setq tp (iel:dat-v d "TIPO" ""))
  (cond ((= tp "LUM") (strcat "Luminaria " (iel:dat-v d "NOMBRE" (iel:dat-v d "BLK" ""))))
        ((and (member tp '("EQUIPO" "MINISPLIT")) (iel:dat-v d "DESC" nil)) (iel:dat-v d "DESC" ""))
        ((iel:tipo tp) (nth 1 (iel:tipo tp)))
        (T tp)))
(defun iel:num-cto (s) (if (wcmatch s "#*") (atoi s) 9999))

;;; ---------------------------------------------------------------------------
;;;  IELRESUMEN
;;; ---------------------------------------------------------------------------
(defun iel:resumen-filas (/ l grupos k g w filas tabs)
  ;; agrupa por tablero y circuito las salidas con carga
  (foreach x (iel:salidas)
    (if (member (iel:cat-de (cadr x)) '("CON" "LUM" "FZA"))
      (progn
        (setq k (list (iel:dat-v (cadr x) "TAB" "") (iel:dat-v (cadr x) "CTO" "")))
        (if (setq g (assoc k grupos))
          (setq grupos (subst (cons k (cons (cadr x) (cdr g))) g grupos))
          (setq grupos (cons (list k (cadr x)) grupos))))))
  (setq grupos (vl-sort grupos '(lambda (a b) (if (= (car (car a)) (car (car b)))
                                               (< (iel:num-cto (cadr (car a))) (iel:num-cto (cadr (car b))))
                                               (< (car (car a)) (car (car b)))))))
  (foreach g grupos
    (setq w 0.0 l nil)
    (foreach d (cdr g)
      (setq w (+ w (iel:dat-num d "W" 0.0)))
      (setq k (iel:desc-salida d))
      (setq l (if (assoc k l) (subst (cons k (1+ (cdr (assoc k l)))) (assoc k l) l) (cons (cons k 1) l))))
    (setq filas (cons (list (car (car g)) (cadr (car g)) (length (cdr g)) w
                            (iel:join (mapcar '(lambda (x) (strcat (itoa (cdr x)) " " (car x))) (reverse l)) ", "))
                      filas)))
  (reverse filas))

(defun c:IELRESUMEN (/ filas items tot sin f fh)
  (iel:start '())
  (setq filas (iel:resumen-filas) tot 0.0 sin 0)
  (foreach r filas
    (setq tot (+ tot (nth 3 r)))
    (if (= (nth 1 r) "") (setq sin (+ sin (nth 2 r)))))
  (setq items (mapcar '(lambda (r) (strcat (if (= (nth 0 r) "") "(sin tablero)" (nth 0 r)) "\t"
                                           (if (= (nth 1 r) "") "sin circuito" (nth 1 r)) "\t"
                                           (itoa (nth 2 r)) "\t" (iel:num (nth 3 r)) " W\t" (nth 4 r)))
                      filas))
  (if (null filas)
    (alert "No hay salidas IEL en el dibujo. Use IELSALIDA / IELLUM, o IELRECONOCER en un plano ya dibujado.")
    (progn
      (if (and (iel:dlg-lista "Resumen por tablero y circuito   (tablero, circuito, salidas, carga, detalle)" items
                              (strcat "Carga total " (iel:num tot) " W.  Salidas sin circuito: " (itoa sin)
                                      ".  Aceptar guarda un CSV junto al dibujo."))
               (= (getvar "DWGTITLED") 1)
               (setq f (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")) "_circuitos.csv"))
               (setq fh (iel:open f "w")))
        (progn
          (write-line "Tablero,Circuito,Salidas,Carga W,Detalle" fh)
          (foreach r filas
            (write-line (strcat (nth 0 r) "," (nth 1 r) "," (itoa (nth 2 r)) "," (iel:num (nth 3 r)) ",\"" (nth 4 r) "\"") fh))
          (close fh)
          (princ (strcat "\nResumen guardado en " f))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELSIMBOLOGIA
;;; ---------------------------------------------------------------------------
(defun iel:ajustar-en (obj c w h / mn mx bw bh f cc)
  (vla-getboundingbox obj 'mn 'mx)
  (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
  (setq bw (- (car mx) (car mn)) bh (- (cadr mx) (cadr mn)))
  (setq f (min (if (> bw 0) (/ w bw) 1.0) (if (> bh 0) (/ h bh) 1.0)))
  (setq cc (iel:mid mn mx))
  (vla-scaleentity obj (vlax-3d-point cc) f)
  (vla-move obj (vlax-3d-point cc) (vlax-3d-point (iel:3d c))))

;; cuadro de simbología del plano pl ("Alumbrado" "Contactos" "Fuerza" o nil = todo) con esquina superior
;; izquierda en p (WCS); con p nil lo pide. Devuelve el número de renglones, o nil si no hay símbolos.
(defun iel:simbologia (pl p / cats k filas key x fe rh lay x0 y e ref)
  (setq cats (cond ((= pl "Alumbrado") '("LUM" "APA" "CAJ" "TAB" "CAN"))
                   ((= pl "Contactos") '("CON" "VYD" "CAJ" "TAB" "CAN"))
                   ((= pl "Fuerza") '("FZA" "TAB" "TIE" "CAN"))
                   (T '("LUM" "APA" "CON" "FZA" "VYD" "CAJ" "TIE" "TAB" "CAN"))))
  ;; filas: ((categoría clave descripción bloque escala cantidad) ...)
  (foreach s (iel:salidas)
    (setq x (cadr s) k (iel:cat-de x))
    (if (= (iel:dat-v x "TIPO" "") "TABLERO") (setq k "TAB"))
    (if (member k cats)
      (progn
        ;; la referencia de un tablero (TABREF) se dibuja pero no se cuenta otra vez
        (setq key (cond ((= k "LUM") (strcat "LUM:" (iel:dat-v x "BLK" ""))) ((= (iel:dat-v x "TIPO" "") "TABREF") "TABLERO") (T (iel:dat-v x "TIPO" ""))))
        (setq ref (= (iel:dat-v x "TIPO" "") "TABREF"))
        (cond
          ((and ref (assoc key filas)))
          ((setq e (assoc key filas))
           (setq filas (subst (append (reverse (cdr (reverse e))) (list (1+ (last e)))) e filas)))
          (T
           (setq filas (cons (list key k (if ref (nth 1 (iel:tipo "TABLERO")) (iel:desc-salida x)) (iel:blk-nombre (car s))
                                   (abs (cdr (assoc 41 (entget (car s))))) (if ref 0 1))
                             filas)))))))
  (setq filas (vl-sort filas '(lambda (a b) (if (= (cadr a) (cadr b)) (< (caddr a) (caddr b))
                                              (< (iel:pos (cadr a) cats) (iel:pos (cadr b) cats))))))
  (if filas
    (if (or p (and (setq p (getpoint "\nEsquina superior izquierda del cuadro de simbología: ")) (setq p (iel:w p))))
      (progn
        (setq fe (iel:fe) rh (* 7.0 fe) lay (iel:capa-k "TABLA") x0 (car p) y (cadr p))
        (iel:rect (list x0 y) (list (+ x0 (* 120 fe)) (- y (* 8 fe))) lay)
        (iel:txt (list (+ x0 (* 60 fe)) (- y (* 4 fe))) (* 1.2 (iel:txh)) 0.0
                 (strcat "SIMBOLOGÍA" (cond ((= pl "Alumbrado") " DE ALUMBRADO") ((= pl "Contactos") " DE CONTACTOS")
                                            ((= pl "Fuerza") " DE FUERZA") (T "")))
                 lay "MC")
        (setq y (- y (* 8 fe)))
        (iel:rect (list x0 y) (list (+ x0 (* 120 fe)) (- y (* 6 fe))) lay)
        (iel:txt (list (+ x0 (* 11 fe)) (- y (* 3 fe))) (* 0.8 (iel:txh)) 0.0 "SÍMBOLO" lay "MC")
        (iel:txt (list (+ x0 (* 30 fe)) (- y (* 3 fe))) (* 0.8 (iel:txh)) 0.0 "CANTIDAD" lay "MC")
        (iel:txt (list (+ x0 (* 40 fe)) (- y (* 3 fe))) (* 0.8 (iel:txh)) 0.0 "DESCRIPCIÓN" lay "ML")
        (setq y (- y (* 6 fe)))
        (foreach r filas
          (iel:rect (list x0 y) (list (+ x0 (* 120 fe)) (- y rh)) lay)
          (iel:ln (list (+ x0 (* 22 fe)) (+ y (* 6 fe))) (list (+ x0 (* 22 fe)) (- y rh)) lay)
          (iel:ln (list (+ x0 (* 38 fe)) (+ y (* 6 fe))) (list (+ x0 (* 38 fe)) (- y rh)) lay)
          (if (setq e (iel:insertar (nth 3 r) (list (+ x0 (* 11 fe)) (- y (/ rh 2))) 0.0 (nth 4 r) lay
                                    (list (cons "NOMBRE" (if (= (cadr r) "LUM") (nth 3 r) "")) '("ZONA" . "") '("CTO" . ""))))
            (iel:ajustar-en (vlax-ename->vla-object e) (list (+ x0 (* 11 fe)) (- y (/ rh 2))) (* 18 fe) (* 5.5 fe)))
          (iel:txt (list (+ x0 (* 30 fe)) (- y (/ rh 2))) (* 0.85 (iel:txh)) 0.0 (itoa (last r)) lay "MC")
          (iel:txt (list (+ x0 (* 40 fe)) (- y (/ rh 2))) (* 0.85 (iel:txh)) 0.0 (strcase (nth 2 r)) lay "ML")
          (setq y (- y rh)))
        (length filas))
      0)))

(defun c:IELSIMBOLOGIA (/ pl)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Alumbrado Contactos Fuerza Todo")
  (setq pl (getkword "\n¿Simbología de qué plano? [Alumbrado/Contactos/Fuerza/Todo] <Todo>: "))
  (if (not (iel:simbologia pl nil))
    (alert "No hay símbolos IEL de ese tipo en el dibujo."))
  (iel:end))
