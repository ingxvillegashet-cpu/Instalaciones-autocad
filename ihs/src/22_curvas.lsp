;;; ===========================================================================
;;;  DOBLECES DE TUBERÍA FLEXIBLE (PEX-a, PEX Coflex, multicapa PE-AL-PE)
;;;  Cambia esquinas de una polilínea por arcos con el radio mínimo de la ficha
;;;  técnica. modo: "R" doblar todas, "P" preguntar en cada esquina.
;;; ===========================================================================

(defun ihs:vunit (a b / d)
  (setq d (distance (ihs:2d a) (ihs:2d b)))
  (if (> d 1e-12) (list (/ (- (car b) (car a)) d) (/ (- (cadr b) (cadr a)) d))))

;; vértices 2D de una LWPOLYLINE y si tiene arcos
(defun ihs:pl-verts (e) (mapcar 'cdr (vl-remove-if-not '(lambda (g) (= (car g) 10)) (entget e))))
(defun ihs:pl-arcos-p (e)
  (vl-some '(lambda (g) (and (= (car g) 42) (/= (cdr g) 0.0))) (entget e)))

;; devuelve (dobleces codos avisos-gas)
(defun ihs:curvar (e mat dia cal modo / ed r v n i pa pv pn u1 u2 cs th d l1 l2 res nd nc ng gas sel cerr o fl)
  (setq ed (entget e) nd 0 nc 0 ng 0)
  (setq r (ihs:radio mat dia cal) gas (wcmatch mat "PE-AL-PE*"))
  (cond
    ((/= (cdr (assoc 0 ed)) "LWPOLYLINE") nil)
    ((not r) (princ (strcat "\nSin radio de doblez en ficha para " mat " Ø" dia " mm: se dejan codos.")))
    ((ihs:pl-arcos-p e) nil)
    (T
     (setq r (* (/ r 1000.0) (ihs:u)) v (ihs:pl-verts e) n (length v) cerr (= 1 (logand 1 (cdr (assoc 70 ed)))))
     (setq res (list (list (car v) 0.0)) i 1)
     (while (< i (1- n))
       (setq pa (nth (1- i) v) pv (nth i v) pn (nth (1+ i) v)
             u1 (ihs:vunit pa pv) u2 (ihs:vunit pv pn))
       (if (and u1 u2)
         (progn
           (setq cs (max -1.0 (min 1.0 (+ (* (car u1) (car u2)) (* (cadr u1) (cadr u2))))))
           (setq th (atan (sqrt (max 0.0 (- 1.0 (* cs cs)))) cs))     ; ángulo de deflexión
           (setq d (* r (/ (sin (/ th 2.0)) (cos (/ th 2.0)))))
           (setq l1 (distance pa pv) l2 (distance pv pn))
           (if (> i 1) (setq l1 (/ l1 2.0)))
           (if (< i (- n 2)) (setq l2 (/ l2 2.0)))
           (setq sel (cond ((< th 0.01) "Nada")
                           ((or (> d l1) (> d l2)) "NoCabe")
                           ((= modo "P")
                            (grdraw (polar (ihs:3d pv) (/ pi 4) (* 3 (ihs:fe))) (polar (ihs:3d pv) (* 1.25 pi) (* 3 (ihs:fe))) 1)
                            (grdraw (polar (ihs:3d pv) (* 0.75 pi) (* 3 (ihs:fe))) (polar (ihs:3d pv) (* 1.75 pi) (* 3 (ihs:fe))) 1)
                            (initget "Radio Codo")
                            (cond ((getkword (strcat "\nEsquina marcada (" (rtos (/ (* th 180.0) pi) 2 0)
                                                     "°): [Radio/Codo] <Radio>: ")))
                                  ("Radio")))
                           (T "Radio")))
           (cond
             ((= sel "Radio")
              (setq res (cons (list (list (+ (car pv) (* (car u2) d)) (+ (cadr pv) (* (cadr u2) d))) 0.0)
                              (cons (list (list (- (car pv) (* (car u1) d)) (- (cadr pv) (* (cadr u1) d)))
                                          (* (if (> (- (* (car u1) (cadr u2)) (* (cadr u1) (car u2))) 0) 1.0 -1.0)
                                             (/ (sin (/ th 4.0)) (cos (/ th 4.0)))))
                                    res))
                    nd (1+ nd))
              (if (and gas (> th (/ pi 4.0))) (setq ng (1+ ng))))
             ((= sel "Nada") (setq res (cons (list pv 0.0) res)))
             (T (setq res (cons (list pv 0.0) res) nc (1+ nc))
                (if (= sel "NoCabe") (princ "\nUna esquina no tiene espacio para el radio mínimo: queda con codo.")))))
         (setq res (cons (list pv 0.0) res)))
       (setq i (1+ i)))
     (redraw)
     (setq res (reverse (cons (list (last v) 0.0) res)))
     (if (> nd 0)
       (progn
         ;; ActiveX: nuevas coordenadas y abombamiento (bulge) de cada vértice
         (setq o (vlax-ename->vla-object e)
               fl (apply 'append (mapcar '(lambda (x) (list (car (car x)) (cadr (car x)))) res)))
         (vla-put-coordinates o (vlax-make-variant
                                  (vlax-safearray-fill (vlax-make-safearray vlax-vbDouble (cons 0 (1- (length fl)))) fl)))
         (setq i 0)
         (foreach x res (vla-setbulge o i (cadr x)) (setq i (1+ i)))
         (entupd e)))
     (if (> ng 0)
       (princ (strcat "\nAVISO GAS: " (itoa ng) " doblez(es) de más de 45° en multicapa. La norma solo los permite"
                      " con la tubería soportada en todo el doblez, sin calor y con doblador.")))))
  (list nd nc ng))

;;; IHSCURVAR - aplica dobleces a tuberías flexibles ya dibujadas
(defun c:IHSCURVAR (/ s e d modo cal r)
  (ihs:start '())
  (initget "Todas Preguntar")
  (setq modo (if (= (getkword "\nDoblar [Todas las esquinas/Preguntar en cada una] <Todas>: ") "Preguntar") "P" "R"))
  (initget "Si No")
  (setq cal (= "Si" (getkword "\n¿Doblado en caliente (solo PEX-a)? [Si/No] <No>: ")))
  (while (setq s (entsel "\nSeleccione tubería PEX o multicapa <salir>: "))
    (setq e (car s))
    (if (and (setq d (ihs:getdata e)) (ihs:flex-p (nth 1 d)))
      (progn
        (setq r (ihs:curvar e (nth 1 d) (nth 2 d) cal modo))
        (princ (strcat "\n" (itoa (car r)) " doblez(es), " (itoa (cadr r)) " codo(s)."))
        (ihs:actualizar-etq T)
        (ihs:marcar-nudos))
      (princ "\nNo es tubería IHS de material flexible (PEX-a, PEX Coflex o multicapa).")))
  (ihs:end))
