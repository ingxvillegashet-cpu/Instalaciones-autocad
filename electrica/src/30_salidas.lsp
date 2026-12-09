;;; ===========================================================================
;;;  SALIDAS, LUMINARIAS, APAGADORES Y TABLEROS
;;;   IELTABLERO : tablero / centro de carga (clave, sistema, de qué tablero se alimenta)
;;;   IELSALIDA  : contactos, salidas 220 V, equipos, voz y datos, cajas, tierras
;;;   IELLUM     : luminarias (tipo, W, zona de apagado, circuito)
;;;   IELAPAG    : apagadores con su zona; liga las luminarias que controla
;;;   IELDATOS   : cambia potencia, tablero, circuito, zona o descripción de varias salidas
;;; ===========================================================================

;;; ---------------------------------------------------------------------------
;;;  Etiqueta de circuito «TB.15»
;;; ---------------------------------------------------------------------------
(defun iel:cto-txt (tab cto)
  (if (and tab cto (/= tab "") (/= cto "")) (strcat tab (iel:cfg "SEPCTO" ".") cto) ""))
;; texto ligado a la salida (si todavía existe)
(defun iel:etq-ent (e / h t1)
  (if (and (setq h (iel:dat-v (iel:dat e) "ETQ" nil)) (setq t1 (handent h)) (entget t1)) t1))
(defun iel:etq-capa (d / c)
  (setq c (iel:cat (iel:cat-de d)))
  (iel:capa-k (if (and c (nth 3 c)) (nth 3 c) "CTOC")))
(defun iel:cat-de (d / tp)
  (setq tp (iel:dat-v d "TIPO" ""))
  (cond ((= tp "LUM") "LUM") ((= tp "TABREF") "TAB") ((= tp "CAN") "CAN") ((iel:tipo tp) (nth 2 (iel:tipo tp))) (T "CON")))
;; altura de los atributos visibles CTO y ZONA de una luminaria (misma altura que las etiquetas de texto)
(defun iel:atts-altura (e h / o)
  (setq o (vlax-ename->vla-object e))
  (if (= (vla-get-hasattributes o) :vlax-true)
    (foreach a (vlax-invoke o 'GetAttributes)
      (if (and (member (strcase (vla-get-tagstring a)) '("CTO" "ZONA"))
               (= (vla-get-invisible a) :vlax-false))
        (vl-catch-all-apply 'vla-put-height (list a h))))))
;; pone la etiqueta de circuito: en el atributo CTO si el bloque lo tiene, si no en un texto ligado
(defun iel:etq-actualizar (e / d s tx t1 p o ed)
  (setq d (iel:dat e) s (iel:cto-txt (iel:dat-v d "TAB" "") (iel:dat-v d "CTO" "")))
  (setq t1 (iel:etq-ent e))
  (cond
    ((assoc "CTO" (iel:getatts e))
     (iel:setatts e (list (cons "CTO" s)))
     (iel:atts-altura e (iel:txh))
     (if t1 (progn (entdel t1) (iel:dat-set e '(("ETQ" . ""))))))
    ((= s "")
     (if t1 (progn (entdel t1) (iel:dat-set e '(("ETQ" . ""))))))
    (t1
     (setq ed (entget t1))
     (setq ed (subst (cons 1 s) (assoc 1 ed) ed))
     (if (and (assoc 40 ed) (not (iel:es-anot t1))) (setq ed (subst (cons 40 (iel:txh)) (assoc 40 ed) ed)))
     (entmod ed))
    (T
     (setq o (vlax-ename->vla-object e))
     (setq p (cdr (assoc 10 (entget e))))
     (setq p (list (+ (car p) (* 1.6 (iel:txh))) (+ (cadr p) (* 1.6 (iel:txh)))))
     (setq tx (iel:txt p (iel:txh) 0.0 s (iel:etq-capa d) "BL"))
     (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
     (entmod (append (entget tx) (list (list -3 (list "IEL_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
     (iel:dat-set e (list (cons "ETQ" (cdr (assoc 5 (entget tx))))))))
  s)

;;; ---------------------------------------------------------------------------
;;;  Tableros
;;; ---------------------------------------------------------------------------
;; lista de tableros del dibujo: ((clave ename sistema alimentador) ...)
(defun iel:tableros (/ ss i e d r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (iel:dat e))
      (if (= (iel:dat-v d "TIPO" "") "TABLERO")
        (setq r (cons (list (iel:dat-v d "NOMBRE" "?") e (iel:dat-v d "SIS" "1F-3H") (iel:dat-v d "ALIM" "")) r)))))
  (vl-sort r '(lambda (a b) (< (car a) (car b)))))
(defun iel:tab-siguiente (/ l c)
  (setq l (mapcar 'car (iel:tableros)) c 65)
  (while (member (strcat "T" (chr c)) l) (setq c (1+ c)))
  (strcat "T" (chr c)))
(defun iel:tab-letrero (clave)
  (if (and (= (strlen clave) 2) (= (substr clave 1 1) "T"))
    (strcat "TABLERO \"" (substr clave 2) "\"")
    (strcat "TABLERO " clave)))
;; tablero activo para las salidas nuevas
(defun iel:tab-act () (iel:cfg "TABACT" (if (iel:tableros) (car (car (iel:tableros))) "TA")))
(defun iel:pedir-tab (def / l k v)
  (setq l (mapcar 'car (iel:tableros)))
  (setq v (getstring (strcat "\nTablero" (if l (strcat " [" (iel:join l "/") "]") "") " <" def ">: ")))
  (setq v (strcase (iel:trim v)))
  (if (= v "") def v))

(defun c:IELTABLERO (/ p ang clave sis alim desc e tx l k)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (if (setq p (getpoint "\nUbicación del tablero: "))
    (progn
      (setq p (iel:w p) ang (iel:pedir-rot p))
      (setq clave (strcase (iel:pedir-txt "\nClave del tablero (TA, TB...)" (iel:tab-siguiente))))
      (initget "1F-2H 1F-3H 2F-3H 3F-4H")
      (setq sis (getkword (strcat "\nSistema [1F-2H/1F-3H/2F-3H/3F-4H] <" (iel:cfg "SISTEMA" "1F-3H") ">: ")))
      (if (not sis) (setq sis (iel:cfg "SISTEMA" "1F-3H")))
      (setq l (vl-remove clave (mapcar 'car (iel:tableros))))
      (setq alim (strcase (iel:pedir-txt (strcat "\nSe alimenta de" (if l (strcat " [" (iel:join l "/") "]") "")
                                                 " (Enter = acometida / medidor)") "")))
      (setq desc (iel:pedir-txt "\nUbicación o descripción (opcional)" ""))
      (setq k (iel:tipo "TABLERO"))
      (setq e (iel:insertar (iel:bloque-disponible (nth 3 k) (nth 7 k)) p ang (* (nth 4 k) (iel:fsimb))
                            (iel:capa-k "TAB") nil))
      (if e
        (progn
          (iel:dat-put e (list (cons "TIPO" "TABLERO") (cons "NOMBRE" clave) (cons "SIS" sis)
                               (cons "ALIM" alim) (cons "DESC" desc)))
          (setq tx (iel:txt (polar p (+ ang (/ pi 2)) (* 3.0 (iel:txh))) (iel:txh) (iel:legible ang)
                            (iel:tab-letrero clave) (iel:capa-k "TABT") "BC"))
          (entmod (append (entget tx) (list (list -3 (list "IEL_ETQ" (cons 1005 (cdr (assoc 5 (entget e)))))))))
          (iel:dat-set e (list (cons "ETQ" (cdr (assoc 5 (entget tx))))))
          (iel:setcfg "TABACT" clave)
          (princ (strcat "\n" (iel:tab-letrero clave) " " sis
                         (if (/= alim "") (strcat ", alimentado desde " alim) ", desde acometida")
                         ". Es el tablero activo para las salidas nuevas."))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Datos de carga que se piden una vez por comando
;;; ---------------------------------------------------------------------------
;; devuelve (W tablero circuito) con valores por omisión del dibujo
(defun iel:pedir-carga (w0 / w tab cto)
  (setq w (iel:pedir-num "\nPotencia por salida (W o VA)" w0))
  (setq tab (iel:pedir-tab (iel:tab-act)))
  (iel:setcfg "TABACT" tab)
  (setq cto (iel:trim (getstring "\nNúmero de circuito (Enter = sin asignar todavía): ")))
  (list w tab cto))

;;; ---------------------------------------------------------------------------
;;;  IELSALIDA
;;; ---------------------------------------------------------------------------
(setq *iel-tipos-salida* '("CONT" "CONTEB" "GFCI" "GFCIEXT" "CPISO" "CCUB" "CBLOSA" "C220" "PERS"
                           "EQUIPO" "MINISPLIT" "TVD" "VYD" "CAJA" "ISEG" "VARILLA"))
(defun iel:salida-loop (tp / k cat carga blk p ang e d desc pol msg go)
  (setq k (iel:tipo tp) cat (iel:cat (nth 2 k)))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (if (nth 4 cat)
    (progn
      (if (member tp '("EQUIPO" "MINISPLIT"))
        (progn
          (setq desc (iel:pedir-txt "\nDescripción del equipo (MINISPLIT REC. 1, BOMBA...)" (iel:cfg "EQDESC" (if (= tp "MINISPLIT") "MINISPLIT" "EQUIPO"))))
          (iel:setcfg "EQDESC" desc)
          (initget 6)
          (setq pol (getint (strcat "\nPolos (1 = 127 V, 2 = 220 V, 3 = trifásico) <" (itoa (iel:cfg "EQPOL" 2)) ">: ")))
          (if (not pol) (setq pol (iel:cfg "EQPOL" 2)))
          (iel:setcfg "EQPOL" pol)))
      (setq carga (iel:pedir-carga (iel:cfg (strcat "W:" tp) (nth 5 k))))
      (iel:setcfg (strcat "W:" tp) (car carga))))
  (setq msg (strcat "\n" (nth 1 k) ": punto de inserción [Datos] <terminar>: ") go T)
  (while go
    (initget "Datos")
    (setq p (getpoint msg))
    (cond
      ((null p) (setq go nil))
      ((= p "Datos")
       (if (nth 4 cat)
         (progn (setq carga (iel:pedir-carga (car carga))) (iel:setcfg (strcat "W:" tp) (car carga)))
         (princ "\nEste tipo de salida no lleva carga ni circuito.")))
      (T
       (setq p (iel:w p) ang (iel:pedir-rot p))
       (if (setq e (iel:insertar blk p ang (* (nth 4 k) (iel:fsimb)) (iel:capa-k (nth 2 cat)) nil))
         (progn
           (setq d (list (cons "TIPO" tp) (cons "BLK" blk)))
           (if (nth 4 cat)
             (setq d (append d (list (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                                     (cons "POL" (itoa (if (member tp '("EQUIPO" "MINISPLIT")) pol (nth 6 k))))))))
           (if desc (setq d (append d (list (cons "DESC" desc)))))
           (iel:dat-put e d)
           (if (nth 4 cat) (iel:etq-actualizar e))))))))

(defun c:IELSALIDA (/ i)
  (iel:start '("ATTREQ" "OSMODE"))
  (setvar "ATTREQ" 0)
  (setq i (iel:dlg-lista "Tipo de salida"
                         (mapcar '(lambda (k) (strcat (nth 1 (iel:tipo k)) "\t" (nth 3 (iel:tipo k)))) *iel-tipos-salida*)
                         (strcat "Tablero activo: " (iel:tab-act) "   Bloque\t= nombre del bloque que se inserta")))
  (if i (iel:salida-loop (nth i *iel-tipos-salida*)))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELLUM - luminarias
;;; ---------------------------------------------------------------------------
(defun iel:lum-catalogo (/ r ss i n)
  ;; catálogo + bloques del dibujo que tienen atributos NOMBRE/ZONA/CTO (luminarias del usuario)
  (setq r (mapcar 'car *iel-lums*))
  (vlax-for b (vla-get-blocks (iel:doc))
    (if (and (= (vla-get-islayout b) :vlax-false) (= (vla-get-isxref b) :vlax-false)
             (not (wcmatch (vla-get-name b) "`**,_*,IEL_F_*"))
             (not (member (strcase (vla-get-name b)) (mapcar 'strcase r)))
             (iel:blk-tiene-tags (vla-get-name b) '("ZONA" "CTO")))
      (setq r (append r (list (vla-get-name b))))))
  r)
(defun iel:blk-tiene-tags (name tags / e l)
  (setq e (tblobjname "BLOCK" name))
  (while (setq e (entnext e))
    (if (= (cdr (assoc 0 (entget e))) "ATTDEF") (setq l (cons (strcase (cdr (assoc 2 (entget e)))) l))))
  (vl-every '(lambda (x) (member x l)) tags))

(defun iel:zona-siguiente (/ ss i e v mx)
  (setq mx 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (66 . 1))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (setq v (cdr (assoc "ZONA" (iel:getatts e))))
        (setq mx (max mx (atoi v))))))
  (itoa (1+ mx)))

(defun c:IELLUM (/ cat i b l carga zona go p ang e blk msg)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq cat (iel:lum-catalogo))
  (setq i (iel:dlg-lista "Tipo de luminaria"
                         (mapcar '(lambda (n / x) (setq x (iel:lum n)) (strcat n "\t" (if x (cadr x) "(bloque del dibujo)"))) cat)
                         "Los W de cada tipo se recuerdan en el dibujo."))
  (if i
    (progn
      (setq b (nth i cat) l (iel:lum b))
      (setq blk (iel:bloque-disponible b "IEL_F_LUM"))
      (if (/= blk b) (princ (strcat "\nEl bloque " b " no está en el dibujo ni en la biblioteca: se usa el símbolo de respaldo.")))
      (setq carga (iel:pedir-carga (iel:cfg (strcat "W:" b) (if l (nth 3 l) 10))))
      (iel:setcfg (strcat "W:" b) (car carga))
      (setq zona (iel:pedir-txt "\nZona de apagado (la misma clave que el apagador; Enter = sin zona)" ""))
      (setq msg (strcat "\nLuminaria " b ": punto [Datos/Zona] <terminar>: ") go T)
      (while go
        (initget "Datos Zona")
        (setq p (getpoint msg))
        (cond
          ((null p) (setq go nil))
          ((= p "Datos") (setq carga (iel:pedir-carga (car carga))) (iel:setcfg (strcat "W:" b) (car carga)))
          ((= p "Zona") (setq zona (iel:pedir-txt "\nZona de apagado" zona)))
          (T
           (setq p (iel:w p))
           (if (setq e (iel:insertar blk p (if *iel-rot-lum* *iel-rot-lum* 0.0) (* (if l (nth 2 l) 1.0) (iel:fsimb))
                                     (iel:capa-k "LUM") (list (cons "NOMBRE" b) (cons "ZONA" zona))))
             (progn
               (iel:dat-put e (list (cons "TIPO" "LUM") (cons "BLK" b) (cons "NOMBRE" b)
                                    (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                                    (cons "POL" "1") (cons "ZONA" zona)))
               (iel:etq-actualizar e))))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELAPAG - apagadores y zonas de apagado
;;; ---------------------------------------------------------------------------
(setq *iel-tipos-apag* '("APAG1" "APAG3" "APAG4" "CVENT" "FOTOC"))
(defun iel:es-lum (e / d)
  (setq d (iel:dat e))
  (or (= (iel:dat-v d "TIPO" "") "LUM")
      (and (= (cdr (assoc 0 (entget e))) "INSERT")
           (or (iel:lum (iel:blk-nombre e)) (assoc "CTO" (iel:getatts e))))))
;; pone la zona en luminarias (atributo ZONA y datos IEL); devuelve cuántas
(defun iel:zona-a-lums (ss zona / i e n)
  (setq n 0)
  (if ss
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (iel:es-lum e)
        (progn
          (iel:setatts e (list (cons "ZONA" zona)))
          (if (iel:es-iel e) (iel:dat-set e (list (cons "ZONA" zona))))
          (setq n (1+ n))))))
  n)
(defun c:IELAPAG (/ i tp k blk go p ang zona e s ss n otro)
  (iel:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (setq i (iel:dlg-lista "Tipo de apagador"
                         (mapcar '(lambda (x) (strcat (nth 1 (iel:tipo x)) "\t" (nth 3 (iel:tipo x)))) *iel-tipos-apag*)
                         "Cada apagador lleva su zona; las luminarias que controla toman la misma zona."))
  (if i
    (progn
      (setq tp (nth i *iel-tipos-apag*) k (iel:tipo tp))
      (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)) go T)
      (while go
        (setq p (getpoint (strcat "\n" (nth 1 k) ": punto de inserción <terminar>: ")))
        (if (null p)
          (setq go nil)
          (progn
            (setq p (iel:w p) ang (iel:pedir-rot p))
            ;; initget 128: acepta la palabra clave o cualquier clave de zona escrita
            (initget 128 "Igual")
            (setq zona (getkword (strcat "\nZona de apagado [Igual a otro apagador] <" (iel:zona-siguiente) ">: ")))
            (cond
              ((= zona "Igual")
               (setq s (entsel "\nSeleccione el otro apagador (escalera): "))
               (setq zona (if (and s (setq otro (cdr (assoc "ZONA" (iel:getatts (car s)))))) otro (iel:zona-siguiente))))
              ((null zona) (setq zona (iel:zona-siguiente)))
              (T (setq zona (strcase (iel:trim zona)))))
            (if (= zona "") (setq zona (iel:zona-siguiente)))
            (if (setq e (iel:insertar blk p ang (* (nth 4 k) (iel:fsimb)) (iel:capa-k "APA") (list (cons "ZONA" zona))))
              (progn
                (iel:dat-put e (list (cons "TIPO" tp) (cons "BLK" blk) (cons "ZONA" zona)))
                (princ (strcat "\nZona " zona ". Seleccione las luminarias que controla (Enter = ninguna / después): "))
                (setq ss (ssget '((0 . "INSERT"))))
                (setq n (iel:zona-a-lums ss zona))
                (princ (strcat "\n" (itoa n) " luminaria(s) en la zona " zona ".")))))))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELDATOS - cambiar datos de varias salidas
;;; ---------------------------------------------------------------------------
(defun c:IELDATOS (/ ss i e k v n d)
  (iel:start '())
  (princ "\nSeleccione las salidas: ")
  (if (setq ss (ssget '((0 . "INSERT"))))
    (progn
      (iel:reconocer-ss ss)
      (initget "Potencia Tablero Circuito Zona Descripcion")
      (setq k (getkword "\n¿Qué dato cambia? [Potencia/Tablero/Circuito/Zona/Descripcion]: "))
      (cond
        ((= k "Potencia") (setq v (getreal "\nPotencia por salida (W o VA): ")) (if v (setq v (iel:num v)) (setq k nil)))
        ((= k "Tablero") (setq v (iel:pedir-tab (iel:tab-act))))
        ((= k "Circuito") (setq v (iel:trim (getstring "\nNúmero de circuito (Enter = quitar): "))))
        ((= k "Zona") (setq v (iel:trim (getstring T "\nZona de apagado: "))))
        ((= k "Descripcion") (setq v (getstring T "\nDescripción: "))))
      (setq n 0)
      (if k
        (repeat (setq i (sslength ss))
          (setq e (ssname ss (setq i (1- i))) d (iel:dat e))
          (if (and d (not (member (iel:dat-v d "TIPO" "") '("TABLERO" "TABREF"))))
            (progn
              (iel:dat-set e (list (cons (cdr (assoc k '(("Potencia" . "W") ("Tablero" . "TAB") ("Circuito" . "CTO")
                                                          ("Zona" . "ZONA") ("Descripcion" . "DESC"))))
                                         v)))
              (if (= k "Zona") (iel:setatts e (list (cons "ZONA" v))))
              (if (member k '("Tablero" "Circuito")) (iel:etq-actualizar e))
              (setq n (1+ n))))))
      (princ (strcat "\n" (itoa n) " salida(s) actualizadas."))))
  (iel:end))

;;; IELETQ - vuelve a poner las etiquetas de circuito de todo el dibujo
(defun iel:etq-todas (/ ss i e n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IEL")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (member (iel:cat-de (iel:dat e)) '("CON" "LUM" "FZA"))
        (progn (iel:etq-actualizar e) (setq n (1+ n))))))
  n)
(defun c:IELETQ (/ n)
  (iel:start '())
  (setq n (iel:etq-todas))
  (princ (strcat "\n" (itoa n) " etiqueta(s) de circuito actualizadas a " (rtos (iel:cfg "TXH" 2.0) 2 2) " mm."))
  (iel:end))
