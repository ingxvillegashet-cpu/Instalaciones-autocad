;;; ===========================================================================
;;;  RÓTULOS DE GRUPO: elipse sobre varias tuberías + flecha + un renglón por tubo
;;;  «TAF-Ø 3/4" - 0.46 LPS», «TAN-Ø 4" PEND. 2%». Se actualizan al recalcular.
;;;  MTEXT con XDATA IHS_ROT: (1010 p1) (1010 p2) = extremos de la elipse (WCS),
;;;  (1005 elipse) (1005 flecha)
;;; ===========================================================================

;; prefijo del rótulo por sistema
(setq *ihs-rot-pfx*
  '(("AF" . "TAF") ("AC" . "TAC") ("RAC" . "TAR") ("AT" . "TAT") ("SAN" . "TAN") ("JAB" . "TAJ")
    ("VEN" . "TV") ("PLU" . "TAP") ("GLP" . "TG") ("GN" . "TGN") ("PCI" . "TCI")))

(defun ihs:rot-diam (d / p)
  (if (setq p (ihs:pulg d)) (strcat "%%c " p "\"") (strcat "%%c " d " mm")))

;; renglón de una tubería
(defun ihs:rot-linea (e / d q s)
  (setq d (ihs:getdata e))
  (setq s (strcat (cond ((cdr (assoc (car d) *ihs-rot-pfx*))) ((car d))) "-" (ihs:rot-diam (nth 2 d))))
  (cond
    ((ihs:grav-p (car d))
     (if (and (/= (car d) "VEN") (> (nth 3 d) 0)) (setq s (strcat s " PEND. " (ihs:pendstr (nth 3 d)) "%"))))
    ((and (setq q (ihs:q-get e)) (> q 0.0005))
     ;; gas: el cálculo da el consumo en m3/h
     (setq s (strcat s " - " (rtos q 2 2) (if (= (ihs:sis-fam (car d)) "GAS") " M3/H" " LPS")))))
  s)

;; tuberías IHS que cruza la línea p1-p2 (WCS), ordenadas por sistema y luego por posición.
;; Se usa IntersectWith con una línea temporal (sirve aunque la zona no esté en pantalla).
(defun ihs:rot-tubos (p1 p2 / ss i e l ln x0 x1 y0 y1 bb mn mx)
  (setq x0 (min (car p1) (car p2)) x1 (max (car p1) (car p2))
        y0 (min (cadr p1) (cadr p2)) y1 (max (cadr p1) (cadr p2)))
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (progn
      (setq ln (vlax-ename->vla-object (ihs:ln p1 p2 "0")) i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i))
        (setq bb (vl-catch-all-apply 'vla-getboundingbox (list (vlax-ename->vla-object e) 'mn 'mx)))
        (if (and (not (vl-catch-all-error-p bb))
                 (<= (car (vlax-safearray->list mn)) x1) (>= (car (vlax-safearray->list mx)) x0)
                 (<= (cadr (vlax-safearray->list mn)) y1) (>= (cadr (vlax-safearray->list mx)) y0)
                 (ihs:getdata e)
                 (vlax-invoke ln 'IntersectWith (vlax-ename->vla-object e) acExtendNone))
          (setq l (cons (list (cond ((ihs:pos (car (ihs:getdata e)) (mapcar 'car *ihs-sis*))) (99))
                              (distance (ihs:2d p1) (ihs:2d (vlax-curve-getclosestpointto e p1)))
                              e)
                        l))))
      (vla-delete ln)
      (setq l (vl-sort l '(lambda (a b) (if (= (car a) (car b)) (< (cadr a) (cadr b)) (< (car a) (car b))))))
      (mapcar 'caddr l))))

;; texto del rótulo (renglones sin repetir, separados con \P)
(defun ihs:rot-texto (tubos / ls s)
  (foreach e tubos
    (setq s (ihs:rot-linea e))
    (if (not (member s ls)) (setq ls (cons s ls))))
  (if ls (ihs:join (reverse ls) "\\P")))

(defun ihs:rot-crear (p1 p2 p3 / tubos str lay c hv ratio el fl tx tip izq h)
  (setq tubos (ihs:rot-tubos p1 p2))
  (if (not tubos)
    (progn (princ "\nLa elipse no cruza tuberías IHS.") nil)
    (progn
      (setq str (ihs:rot-texto tubos)
            lay (ihs:capa-extra "I-ROTULOS")
            c (ihs:mid p1 p2)
            hv (mapcar '(lambda (a b) (* 0.5 (- b a))) (ihs:3d p1) (ihs:3d p2))
            ratio (min 1.0 (/ (* 1.0 (ihs:fe)) (max 1e-9 (distance p1 c)))))
      (entmake (list '(0 . "ELLIPSE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbEllipse")
                     (cons 10 (ihs:3d c)) (cons 11 hv) '(210 0.0 0.0 1.0) (cons 40 ratio)
                     '(41 . 0.0) (cons 42 (* 2 pi))))
      (setq el (entlast))
      ;; flecha: del texto al extremo de la elipse más cercano
      (setq tip (if (< (distance p3 p1) (distance p3 p2)) p1 p2)
            izq (< (car p3) (car tip)) h (ihs:txh))
      (setq fl (ihs:rot-flecha p3 tip lay))
      ;; texto a un lado del arranque de la flecha
      (entmake (list '(0 . "MTEXT") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbMText")
                     (cons 10 (ihs:3d (polar p3 (if izq pi 0.0) (* 1.0 (ihs:fe))))) (cons 40 h) '(41 . 0.0)
                     (cons 71 (if izq 6 4)) '(7 . "IHS_TXT") (cons 1 str)))
      (setq tx (entlast))
      (if (ihs:anot-en lay) (vl-catch-all-apply 'ihs:anot-mtexto (list tx)))
      (if (not (tblsearch "APPID" "IHS_ROT")) (regapp "IHS_ROT"))
      (entmod (append (entget tx)
                      (list (list -3 (list "IHS_ROT" (cons 1010 (ihs:3d p1)) (cons 1010 (ihs:3d p2))
                                           (cons 1005 (cdr (assoc 5 (entget el))))
                                           (cons 1005 (cdr (assoc 5 (entget fl)))))))))
      (length tubos))))

;; flecha: línea del texto a la elipse + punta de ancho variable. Con anotativos, la punta va en un bloque
;; anotativo con base en la punta (toma el tamaño de cada escala); la línea llega a la elipse.
;; Devuelve la línea (su handle se guarda en el rótulo).
(defun ihs:rot-flecha (p q lay / L a pb ln)
  (setq L (* 2.5 (ihs:fe)) a (angle p q))
  (if (< (distance p q) (* 1.5 L)) (setq L (* 0.5 (distance p q))))
  (setq pb (polar q (+ a pi) L))
  (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
                 '(90 . 2) '(70 . 0) (cons 10 (ihs:2d p)) (cons 10 (ihs:2d pb))))
  (setq ln (entlast))
  (entmake (list '(0 . "LWPOLYLINE") '(100 . "AcDbEntity") (cons 8 lay) '(100 . "AcDbPolyline")
                 '(90 . 2) '(70 . 0)
                 (cons 10 (ihs:2d pb)) (cons 40 (* 0.9 (ihs:fe))) '(41 . 0.0)
                 (cons 10 (ihs:2d q))))
  (ihs:anot-agrupar (list (entlast)) q lay)
  ln)

;; vuelve a escribir los rótulos con los datos actuales de las tuberías. Devuelve cuántos.
(defun ihs:rot-actualizar (/ ss i t1 x pts tubos str n)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "MTEXT") (-3 ("IHS_ROT")))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq t1 (ssname ss i) i (1+ i))
        (setq x (cdr (assoc "IHS_ROT" (cdr (assoc -3 (entget t1 '("IHS_ROT"))))))
              pts (mapcar 'cdr (vl-remove-if-not '(lambda (y) (= (car y) 1010)) x)))
        (if (and (= (length pts) 2) (setq tubos (ihs:rot-tubos (car pts) (cadr pts)))
                 (setq str (ihs:rot-texto tubos)))
          (progn
            (entmod (subst (cons 1 str) (assoc 1 (entget t1)) (entget t1)))
            (setq n (1+ n)))))))
  n)

;;; IHSROTULO - rótulo de grupo con elipse
(defun c:IHSROTULO (/ p1 p2 p3 n)
  (ihs:start '())
  (princ "\nRótulo con elipse: trace la elipse ATRAVESADA a las tuberías (de un lado al otro del grupo).")
  (while (and (setq p1 (getpoint "\nPrimer extremo de la elipse <salir>: "))
              (setq p2 (getpoint p1 "\nSegundo extremo de la elipse: "))
              (setq p3 (getpoint (ihs:mid p1 p2) "\nPunto donde va el texto: ")))
    (if (setq n (ihs:rot-crear (ihs:w p1) (ihs:w p2) (ihs:w p3)))
      (princ (strcat "\nRótulo de " (itoa n) " tubería(s). El gasto (LPS) sale después de IHSCALCULAR."))))
  (ihs:end))
