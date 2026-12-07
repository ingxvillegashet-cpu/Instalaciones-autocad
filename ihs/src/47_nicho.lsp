;;; ===========================================================================
;;;  IHSNICHO - centro / nicho de medidores para edificios (agua fría o gas)
;;;  Dibuja el cabezal común, una salida por departamento con su medidor y su
;;;  clave (D-101, D-102...) y el marco del nicho. Para el cálculo, cada medidor
;;;  es un accesorio con su pérdida al inicio de la línea del departamento; la
;;;  alimentación del cabezal debe venir de la toma, el tinaco o el tanque.
;;;  Opción Ampliar: agrega medidores a un nicho ya dibujado.
;;;  El texto de la clave queda ligado a su salida: al cambiar la clave del
;;;  tramo (IHSASIGNAR, IHSCLAVE...) el texto se actualiza solo.
;;; ===========================================================================

;; "D-101, D-104 ,L-3" -> ("D-101" "D-104" "L-3")
(defun ihs:nicho-split (s / r p)
  (setq r '())
  (while (setq p (vl-string-search "," s))
    (setq r (cons (substr s 1 p) r) s (substr s (+ p 2))))
  (setq r (reverse (cons s r)))
  (vl-remove "" (mapcar '(lambda (x) (strcase (vl-string-trim " " x))) r)))

;; lista de n claves: las escritas (separadas por coma) y, si faltan, las siguientes en orden
(defun ihs:nicho-claves (s n / l r)
  (setq l (ihs:nicho-split s) r '())
  (if (not l) (setq l (list "D-101")))
  (while (< (length r) n)
    (setq r (cons (if l (car l) (ihs:clave-sig (car r))) r)
          l (cdr l)))
  (reverse r))

(defun ihs:pedir-claves (n / d s)
  (setq d (ihs:cfg "NICHOCL" "D-101"))
  (setq s (getstring T (strcat "\nClave del primer departamento, o la lista separada por comas (D-101,D-104,L-3) <" d ">: ")))
  (ihs:nicho-claves (if (= (vl-string-trim " " s) "") d s) n))

;; liga el texto de la clave con su tubería (XDATA IHS_CLTXT en la tubería)
(defun ihs:clave-ligar (st tx)
  (if (not (tblsearch "APPID" "IHS_CLTXT")) (regapp "IHS_CLTXT"))
  (entmod (append (entget st) (list (list -3 (list "IHS_CLTXT" (cons 1005 (cdr (assoc 5 (entget tx))))))))))

;; si la tubería tiene un texto de clave ligado, lo pone igual a la clave cl
(defun ihs:clave-sync (e cl / x h tx ed)
  (if (and cl (/= cl "")
           (setq x (cdr (assoc "IHS_CLTXT" (cdr (assoc -3 (entget e '("IHS_CLTXT")))))))
           (setq h (cdr (assoc 1005 x)))
           (setq tx (handent h))
           (setq ed (entget tx))
           (= (cdr (assoc 0 ed)) "TEXT")
           (/= (cdr (assoc 1 ed)) cl))
    (vl-catch-all-apply 'vla-put-textstring (list (vlax-ename->vla-object tx) cl))))

;; una salida: tubería DIS, medidor y texto de clave ligado
(defun ihs:nicho-salida (hi v lon dat clave lay slay blk / ei st tx)
  (setq ei (polar hi v lon))
  (setq st (ihs:pl (list hi ei) nil lay))
  (ihs:setdata7 st (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) "DIS" clave)
  (ihs:insertar blk (polar hi v (* 0.3 lon)) v (ihs:fe) slay nil)
  (setq tx (ihs:txt (polar (polar hi v (* 0.75 lon)) (+ (ihs:legible v) (/ pi 2.0)) (* 0.8 (ihs:fe)))
                    (ihs:txh) (ihs:legible v) clave slay "BC"))
  (ihs:clave-ligar st tx)
  (ihs:nudos st)
  st)

;; marco y título; el marco guarda los datos del nicho para poder ampliarlo
(defun ihs:nicho-marco (p0 ang v lado sep n lon sis sig hdr slay / w0 w1 fr tt)
  (setq w0 (polar p0 v (* -3.0 (ihs:fe)))
        w1 (polar (polar p0 ang (* sep n)) v (+ (* 0.3 lon) (* 3.5 (ihs:fe)))))
  (setq fr (ihs:pl (list w0 (polar w0 ang (* sep n)) w1 (polar w1 (+ ang pi) (* sep n))) T slay))
  (setq tt (ihs:txt (polar (polar w0 ang (/ (* sep n) 2.0)) v (* -1.5 (ihs:fe)))
                    (ihs:txh) (ihs:legible ang)
                    (strcat "NICHO DE MEDIDORES (" (itoa n) ")") slay (if (> lado 0) "TC" "BC")))
  (if (not (tblsearch "APPID" "IHS_NICHO")) (regapp "IHS_NICHO"))
  (entmod (append (entget fr)
                  (list (list -3 (list "IHS_NICHO" (cons 1000 sis) (cons 1070 n) (cons 1040 lon)
                                       (cons 1000 sig) (cons 1000 (cdr (assoc 5 (entget tt))))
                                       (cons 1000 (if hdr (cdr (assoc 5 (entget hdr))) "")))))))
  fr)

(defun ihs:nicho-crear (/ dat sis n claves sep0 sep lon0 lon p0 a ang lado v lay slay blk hdr hs i lado-txt sig)
  (if (setq dat (ihs:dlg-tub nil "Nicho de medidores - cabezal común"))
    (progn
      (setq sis (car dat))
      (if (not (member sis '("AF" "GLP" "GN")))
        (princ "\nEl nicho es para agua fría o para gas: elija A.F., Gas L.P. o Gas natural.")
        (progn
          (initget 6)
          (setq n (getint (strcat "\nNúmero de medidores <" (itoa (ihs:cfg "NICHON" 4)) ">: ")))
          (if (not n) (setq n (ihs:cfg "NICHON" 4)))
          (ihs:setcfg "NICHON" n)
          (setq claves (ihs:pedir-claves n))
          (setq sep0 (ihs:cfg "NICHOSEP" (max (* 0.30 (ihs:u)) (* 8.0 (ihs:fe))))
                lon0 (ihs:cfg "NICHOLON" (max (* 0.60 (ihs:u)) (* 16.0 (ihs:fe)))))
          (initget 6)
          (setq sep (getdist (strcat "\nSeparación entre medidores <" (rtos sep0 2 2) ">: ")))
          (if (not sep) (setq sep sep0))
          (initget 6)
          (setq lon (getdist (strcat "\nLongitud de cada salida (del cabezal al final de la línea) <" (rtos lon0 2 2) ">: ")))
          (if (not lon) (setq lon lon0))
          (ihs:setcfg "NICHOSEP" sep) (ihs:setcfg "NICHOLON" lon)
          (if (setq p0 (getpoint "\nPunto donde llega la alimentación al cabezal: "))
            (progn
              (setq a (getangle p0 "\nDirección del cabezal <0>: "))
              (setq ang (+ (if a a 0.0) (angle '(0 0 0) (getvar "UCSXDIR"))))
              (initget "Izquierda Derecha")
              (setq lado-txt (getkword "\nLas salidas van a la [Izquierda/Derecha] del cabezal <Izquierda>: "))
              (setq lado (if (= lado-txt "Derecha") -1.0 1.0)
                    v (+ ang (* lado (/ pi 2.0)))
                    p0 (ihs:3d (ihs:w p0))
                    lay (ihs:capa-sis sis)
                    slay (ihs:capa-extra (if (= sis "AF") "IH-SIMB" "IG-SIMB"))
                    blk (if (= sis "AF") "IHS_MED" "IHS_MEDGASN"))
              ;; cabezal
              (ihs:paso "nicho: cabezal")
              (setq hs nil i 0)
              (repeat n (setq hs (cons (polar p0 ang (* sep (+ i 0.5))) hs) i (1+ i)))
              (setq hs (reverse hs))
              (setq hdr (ihs:pl (list p0 (last hs)) nil lay))
              (ihs:setdata7 hdr (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) "GEN" "")
              (if (nth 5 dat) (ihs:etiquetar hdr (polar p0 ang (* 0.25 sep))))
              ;; salidas por departamento
              (ihs:paso "nicho: salidas")
              (setq i 0)
              (foreach hi hs
                (ihs:nicho-salida hi v lon dat (nth i claves) lay slay blk)
                (setq i (1+ i)))
              (setq sig (ihs:clave-sig (last claves)))
              (ihs:setcfg "NICHOCL" sig)
              (ihs:paso "nicho: marco")
              (ihs:nicho-marco p0 ang v lado sep n lon sis sig hdr slay)
              (ihs:marcar-nudos)
              (princ (strcat "\nNicho con " (itoa n) " medidores (" (car claves) " a " (last claves) ")."
                             " Continúe cada línea con IHSTUB desde el extremo de su salida."
                             (if (= sis "AF")
                               " La alimentación del cabezal debe venir de la toma, el tinaco o el equipo de bombeo."
                               " La alimentación del cabezal debe venir del tanque (L.P.) o de la acometida / medidor de la compañía (G.N.)."))))))))))

;; agrega medidores a un nicho existente (seleccionando su marco)
(defun ihs:nicho-ampliar (/ s fr ed x pts p0 ang v lado sep n lon sis sig tt hdr dat m claves lay slay blk hs i ext)
  (setq s (entsel "\nSeleccione el marco del nicho de medidores: "))
  (cond
    ((not s) nil)
    ((not (setq x (cdr (assoc "IHS_NICHO" (cdr (assoc -3 (entget (car s) '("IHS_NICHO"))))))))
     (princ "\nEso no es el marco de un nicho dibujado con IHSNICHO (versión 1.4 o posterior). Para un nicho anterior bórrelo y vuelva a dibujarlo con el número total de medidores."))
    (T
     (setq fr (car s) ed (entget fr)
           pts (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= (car g) 10)) ed))
           pts (mapcar '(lambda (p) (list (car p) (cadr p) 0.0)) pts))
     (setq sis (cdr (nth 0 x)) n (cdr (nth 1 x)) lon (cdr (nth 2 x)) sig (cdr (nth 3 x))
           tt (handent (cdr (nth 4 x))) hdr (if (/= (cdr (nth 5 x)) "") (handent (cdr (nth 5 x)))))
     ;; geometría a partir del marco (sigue al nicho si lo movieron, giraron o reflejaron)
     (setq ang (angle (nth 0 pts) (nth 1 pts))
           sep (/ (distance (nth 0 pts) (nth 1 pts)) n)
           v (angle (nth 1 pts) (nth 2 pts))
           lado (if (equal (rem (+ (- v ang) (* 4 pi)) (* 2 pi)) (/ pi 2.0) 0.1) 1.0 -1.0)
           p0 (polar (nth 0 pts) v (* 3.0 (ihs:fe))))
     ;; datos del cabezal
     (setq dat (if (and hdr (entget hdr)) (ihs:getdata hdr)))
     (if (not dat)
       (setq dat (ihs:dlg-tub nil "Nicho de medidores - datos del cabezal")))
     (if dat
       (progn
         (initget 6)
         (setq m (getint "\nMedidores a agregar <2>: "))
         (if (not m) (setq m 2))
         (ihs:setcfg "NICHOCL" sig)
         (setq claves (ihs:pedir-claves m))
         (setq lay (ihs:capa-sis sis)
               slay (ihs:capa-extra (if (= sis "AF") "IH-SIMB" "IG-SIMB"))
               blk (if (= sis "AF") "IHS_MED" "IHS_MEDGASN"))
         (setq hs nil i n)
         (repeat m (setq hs (cons (polar p0 ang (* sep (+ i 0.5))) hs) i (1+ i)))
         (setq hs (reverse hs))
         ;; prolonga el cabezal desde la última salida
         (ihs:paso "nicho: ampliar cabezal")
         (setq ext (ihs:pl (list (polar p0 ang (* sep (- n 0.5))) (last hs)) nil lay))
         (ihs:setdata7 ext (nth 0 dat) (nth 1 dat) (nth 2 dat) (nth 3 dat) (nth 4 dat) "GEN" "")
         (ihs:paso "nicho: salidas nuevas")
         (setq i 0)
         (foreach hi hs
           (ihs:nicho-salida hi v lon dat (nth i claves) lay slay blk)
           (setq i (1+ i)))
         (setq sig (ihs:clave-sig (last claves)))
         (ihs:setcfg "NICHOCL" sig)
         ;; marco y título nuevos
         (entdel fr)
         (if (and tt (entget tt)) (entdel tt))
         (ihs:nicho-marco p0 ang v lado sep (+ n m) lon sis sig (if (and hdr (entget hdr)) hdr ext) slay)
         (ihs:marcar-nudos)
         (princ (strcat "\nNicho ampliado a " (itoa (+ n m)) " medidores (nuevos: " (car claves) " a " (last claves) ")."
                        " Revise que nada estorbe donde se alargó el cabezal.")))))))

(defun c:IHSNICHO (/ k)
  (ihs:start '("ATTREQ"))
  (setvar "ATTREQ" 0)
  (initget "Nuevo Ampliar")
  (setq k (getkword "\nNicho de medidores [Nuevo/Ampliar uno existente] <Nuevo>: "))
  (if (= k "Ampliar")
    (ihs:nicho-ampliar)
    (progn
      (princ "\nElija en el cuadro el sistema (A.F., Gas L.P. o Gas natural), el material y el Ø del cabezal.")
      (ihs:nicho-crear)))
  (ihs:end))
