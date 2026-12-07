;;; ---------------------------------------------------------------------------
;;;  IHSACOMODAR: separa textos IHS encimados (textos, rótulos y atributos visibles)
;;; ---------------------------------------------------------------------------

;; caja (xmin ymin xmax ymax) de un objeto, o nil
(defun ihs:ac-caja (o / a b r)
  (setq r (vl-catch-all-apply 'vla-getboundingbox (list o 'a 'b)))
  (if (not (vl-catch-all-error-p r))
    (progn
      (setq a (vlax-safearray->list a) b (vlax-safearray->list b))
      (list (car a) (cadr a) (car b) (cadr b)))))

(defun ihs:ac-cruza (p q g)
  (and (< (+ (car p) g) (caddr q)) (< (+ (car q) g) (caddr p))
       (< (+ (cadr p) g) (cadddr q)) (< (+ (cadr q) g) (cadddr p))))

(defun ihs:ac-mover-caja (c dx dy)
  (list (+ (car c) dx) (+ (cadr c) dy) (+ (caddr c) dx) (+ (cadddr c) dy)))

;; ¿la caja c choca con alguna de la lista (menos la del índice propio)?
(defun ihs:ac-choca (c items yo g / r)
  (foreach it items
    (if (and (not r) (not (eq (car it) yo)) (ihs:ac-cruza c (cadr it) g)) (setq r T)))
  r)

;; textos y atributos IHS del conjunto
(defun ihs:ac-items (ss / i e o c r ty)
  (setq i 0)
  (repeat (sslength ss)
    (setq e (ssname ss i) i (1+ i) ty (cdr (assoc 0 (entget e))))
    (cond
      ((wcmatch ty "TEXT,MTEXT")
       (if (and (wcmatch (strcase (cdr (assoc 8 (entget e)))) "IH-*,IS-*,IP-*,IG-*")
                (setq o (vlax-ename->vla-object e)) (setq c (ihs:ac-caja o)))
         (setq r (cons (list o c) r))))
      ((and (= ty "INSERT") (ihs:blk-ihs e))
       (foreach a (vlax-invoke (vlax-ename->vla-object e) 'GetAttributes)
         (if (and (= (vla-get-invisible a) :vlax-false)
                  (/= (vl-string-trim " " (vla-get-textstring a)) "")
                  (setq c (ihs:ac-caja a)))
           (setq r (cons (list a c) r)))))))
  (reverse r))

(defun c:IHSACOMODAR (/ op ss items g h dirs mov sin it c w hh ok k d dx dy nc r)
  (ihs:start '())
  (initget "Seleccionar Todo")
  (setq op (getkword "\nAcomodar textos encimados [Seleccionar/Todo el dibujo] <Seleccionar>: "))
  (setq ss (if (= op "Todo")
             (ssget "_X" '((0 . "TEXT,MTEXT,INSERT")))
             (progn (princ "\nSeleccione la zona (ventana) con los textos a acomodar: ")
                    (ssget '((0 . "TEXT,MTEXT,INSERT"))))))
  (if (not ss) (princ "\nNo hay nada que acomodar.")
    (progn
      (setq items (ihs:ac-items ss) g (* 0.3 (ihs:fe)) h (ihs:txh) mov 0 sin 0
            dirs '((0 1) (0 -1) (1 0) (-1 0) (1 1) (-1 1) (1 -1) (-1 -1)))
      (princ (strcat "\nRevisando " (itoa (length items)) " texto(s)..."))
      (foreach it items
        (setq c (cadr it))
        (if (ihs:ac-choca c items (car it) g)
          (progn
            (setq w (- (caddr c) (car c)) hh (- (cadddr c) (cadr c)) ok nil k 1)
            ;; prueba posiciones alrededor, cada vez más lejos
            (while (and (not ok) (<= k 3))
              (foreach d dirs
                (if (not ok)
                  (progn
                    (setq dx (* (car d) k (+ w g g)) dy (* (cadr d) k (+ hh g g))
                          nc (ihs:ac-mover-caja c dx dy))
                    (if (not (ihs:ac-choca nc items (car it) g)) (setq ok (list dx dy nc))))))
              (setq k (1+ k)))
            (if ok
              (progn
                (setq r (vl-catch-all-apply 'vla-move
                          (list (car it) (vlax-3d-point '(0 0 0)) (vlax-3d-point (list (car ok) (cadr ok) 0.0)))))
                (if (vl-catch-all-error-p r)
                  (setq ok nil)
                  (setq items (subst (list (car it) (caddr ok)) it items) mov (1+ mov)))))
            (if (not ok)
              (progn
                (ihs:pz-marca (list (/ (+ (car c) (caddr c)) 2.0) (/ (+ (cadr c) (cadddr c)) 2.0)) "TEXTO ENCIMADO")
                (setq sin (1+ sin)))))))
      (princ (strcat "\nTextos movidos: " (itoa mov) "."
                     (if (> sin 0)
                       (strcat " " (itoa sin) " sin lugar libre: quedaron marcados en la capa IHS-REVISAR"
                               " para moverlos a mano (la marca se borra con el siguiente IHSCALCULAR).")
                       "")
                     " Si algo no le gusta, U lo regresa todo."))))
  (ihs:end))
