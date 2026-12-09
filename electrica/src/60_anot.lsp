;;; ===========================================================================
;;;  TEXTOS ANOTATIVOS Y CAMBIO DE ESCALA
;;;   - Con ANOT activado (por omisión desde v0.4.0) los textos IEL del plano (circuito de contactos,
;;;     letreros de tablero, etiquetas de canalización) se crean anotativos con la escala «IEL 1:xx»:
;;;     en cada ventana del layout toman el tamaño de su escala.
;;;   - Los símbolos y sus atributos (ZONA, CTO, NOMBRE) no son anotativos (AutoCAD no deja atributos
;;;     anotativos en bloques normales): al cambiar la escala del dibujo se reescalan solos.
;;;   - Los cuadros (IE-TABLAS) no son anotativos: van a la escala del dibujo.
;;;   IELANOTATIVO: Convertir lo ya dibujado / agregar Escala / Desactivar
;;; ===========================================================================

(defun iel:anot-p () (and (iel:cfg "ANOT" T) (= (getvar "TILEMODE") 1)))
(defun iel:esc-nombre (esc) (strcat "IEL 1:" (itoa (fix (+ 0.5 esc)))))
(defun iel:escala-existe (nm / d e r)
  (if (setq d (dictsearch (namedobjdict) "ACAD_SCALELIST"))
    (foreach g d
      (if (and (= (car g) 350) (setq e (entget (cdr g))) (cdr (assoc 300 e))
               (= (strcase (cdr (assoc 300 e))) (strcase nm)))
        (setq r T))))
  r)
;; escala de anotación «IEL 1:esc»: 1 mm de papel = esc × unidades por mm. Devuelve el nombre o nil.
;; Se escribe directo en el diccionario ACAD_SCALELIST (objeto SCALE), sin comandos: funciona igual
;; desde IELAPI, desde un cuadro de diálogo o en un layout. Si eso falla, se intenta con -SCALELISTEDIT.
(defun iel:escala-dic ()
  (cdr (assoc -1 (dictsearch (namedobjdict) "ACAD_SCALELIST"))))
(defun iel:escala-crear-dic (nm du / d e k i)
  (if (setq d (iel:escala-dic))
    (progn
      (setq i 0)
      (while (dictsearch d (setq k (strcat "IEL" (itoa i)))) (setq i (1+ i)))
      (setq e (entmakex (list '(0 . "SCALE") '(100 . "AcDbScale") '(70 . 0)
                              (cons 300 nm) '(140 . 1.0) (cons 141 du) '(290 . 0))))
      (if e (dictadd d k e)))))
(defun iel:escala-crear (esc / nm du)
  (setq nm (iel:esc-nombre esc) du (* esc (iel:u) 0.001))
  (if (not (iel:escala-existe nm))
    (vl-catch-all-apply 'iel:escala-crear-dic (list nm du)))
  (if (and (not (iel:escala-existe nm)) (= (getvar "CMDACTIVE") 0))
    (progn
      (vl-catch-all-apply 'vl-cmdf
        (list "_.-SCALELISTEDIT" "_A" nm (strcat "1:" (rtos du 2 6)) "_E"))
      (iel:cmd-fin)))
  (if (iel:escala-existe nm) nm))

;; todas las escalas de anotación «IEL 1:xx» (como IHS): se crean de una vez las que falten
(setq *iel-escalas-anot* '(1 2 5 10 15 20 25 30 40 50 75 100 125 150 200 250 300 400 500 750 1000))
(defun iel:escalas-crear-todas (/ n)
  (setq n 0)
  (foreach x *iel-escalas-anot*
    (if (or (iel:escala-existe (iel:esc-nombre x))
            (and (not (vl-catch-all-error-p
                        (vl-catch-all-apply 'iel:escala-crear-dic (list (iel:esc-nombre x) (* x (iel:u) 0.001)))))
                 (iel:escala-existe (iel:esc-nombre x))))
      (setq n (1+ n))))
  n)

(defun iel:es-anot (e / r)
  (and e (entget e)
       (or (assoc -3 (entget e '("AcadAnnotative")))
           (progn (setq r (vl-catch-all-apply 'getpropertyvalue (list e "Annotative")))
                  (and (not (vl-catch-all-error-p r)) (equal r 1))))))

;; escala del dibujo como escala de anotación actual (una vez por comando)
(defun iel:anot-preparar (/ nm)
  (if (not *iel-anot-listo*)
    (progn
      (iel:escalas-crear-todas)
      (setq nm (iel:escala-crear (iel:esc)))
      (if (and nm (/= (strcase (getvar "CANNOSCALE")) (strcase nm)))
        (vl-catch-all-apply 'setvar (list "CANNOSCALE" nm)))
      (setq *iel-anot-listo* (if (and nm (= (strcase (getvar "CANNOSCALE")) (strcase nm))) T 'NO))))
  (= *iel-anot-listo* T))

;; vuelve anotativo un texto conservando su tamaño en el modelo a la escala actual
(defun iel:anot-texto (e / h)
  (if (and e (not (iel:es-anot e)) (iel:anot-preparar))
    (progn
      (setq h (cdr (assoc 40 (entget e))))
      (vl-catch-all-apply 'setpropertyvalue (list e "Annotative" 1))
      (if (and h (iel:es-anot e)) (vl-catch-all-apply 'vla-put-height (list (vlax-ename->vla-object e) h)))))
  (iel:es-anot e))
;; ¿va anotativo un texto nuevo en esta capa?
(defun iel:anot-capa-p (lay) (and (iel:anot-p) lay (wcmatch (strcase lay) "IE-*") (/= (strcase lay) "IE-TABLAS")))

;; textos IEL del modelo que deben ser anotativos (estilo IEL_TXT en capas IE-, sin los cuadros)
(defun iel:textos-iel (/ ss i e r)
  (if (setq ss (ssget "_X" '((0 . "TEXT") (410 . "Model") (7 . "IEL_TXT") (8 . "IE-*"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (/= (strcase (cdr (assoc 8 (entget e)))) "IE-TABLAS") (setq r (cons e r)))))
  r)
(defun iel:anot-convertir (/ n)
  (setq n 0)
  (foreach e (iel:textos-iel)
    (if (and (not (iel:es-anot e)) (iel:anot-texto e)) (setq n (1+ n))))
  n)
;; agrega la escala nm a los textos anotativos IEL
(defun iel:anot-agregar-escala (nm / ss)
  (setq ss (ssadd))
  (foreach e (iel:textos-iel) (if (iel:es-anot e) (ssadd e ss)))
  (if (> (sslength ss) 0)
    (progn
      (vl-catch-all-apply 'vl-cmdf (list "_.-OBJECTSCALE" ss "" "_A" nm ""))
      (iel:cmd-fin)))
  (sslength ss))

;; símbolos IEL del modelo (no anotativos) reescalados por k desde su punto de inserción
(defun iel:reescalar-simbolos (k / ss i e o n)
  (setq n 0)
  (if (and (> k 0) (not (equal k 1.0 1e-9))
           (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (-3 ("IEL"))))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) o (vlax-ename->vla-object e))
      (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
      (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-scaleentity (list o (vla-get-insertionpoint o) k))))
        (setq n (1+ n)))))
  n)

;; después de cambiar escala o unidades (fs0 = factor de símbolos anterior). Devuelve un mensaje.
(defun iel:cambio-escala (fs0 / ns nt na nm)
  (setq *iel-anot-listo* nil)
  (setq ns (iel:reescalar-simbolos (/ (iel:fsimb) fs0)))
  (setq nt (iel:etq-todas))
  (if (and (iel:anot-p) (iel:anot-preparar))
    (setq nm (iel:esc-nombre (iel:esc)) na (iel:anot-agregar-escala nm)))
  (strcat (itoa ns) " símbolo(s) reescalados, " (itoa nt) " etiqueta(s) ajustadas"
          (if na (strcat ", escala " nm " agregada a " (itoa na) " texto(s) anotativos") "") "."))

(defun c:IELANOTATIVO (/ k s nm n)
  (iel:start '())
  (initget "Convertir Escala Desactivar")
  (setq k (getkword "\nTextos IEL anotativos [Convertir el dibujo/agregar Escala/Desactivar] <Convertir>: "))
  (cond
    ((= k "Desactivar")
     (iel:setcfg "ANOT" nil)
     (princ "\nLos textos nuevos ya no serán anotativos. Los que ya lo son se quedan así."))
    ((= k "Escala")
     (if (and (setq s (getint "\nEscala adicional  1:")) (> s 0) (setq nm (iel:escala-crear s)))
       (princ (strcat "\nEscala " nm " agregada a " (itoa (iel:anot-agregar-escala nm)) " texto(s). Úsela en la ventana del detalle."))))
    (T
     (iel:setcfg "ANOT" T)
     (setq *iel-anot-listo* nil)
     (if (iel:anot-preparar)
       (progn
         (setq n (iel:anot-convertir))
         (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
         (princ (strcat "\n" (itoa n) " texto(s) convertidos a anotativos. En cada ventana del layout elija la escala «"
                        (iel:esc-nombre (iel:esc)) "».")))
       (progn
         (iel:setcfg "ANOT" nil)
         (princ "\nNo se pudo crear la escala de anotación; se deja como estaba.")))))
  (iel:end))
