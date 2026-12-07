;;; ===========================================================================
;;;  ESCALA DEL DIBUJO: OBJETOS ANOTATIVOS, REESCALADO Y COLORES RGB
;;;   - Anotativo (IHSANOTATIVO o IHSCONFIG): textos de etiquetas y niveles y los
;;;     símbolos se crean anotativos con la escala «IHS 1:xx» (1 mm de papel =
;;;     escala × unidades). En cada ventana del layout se elige su escala IHS y
;;;     los textos y símbolos toman el tamaño correcto (planta 1:75, detalle 1:15).
;;;   - Sin anotativo: al cambiar la escala en IHSCONFIG se reescalan los textos y
;;;     símbolos ya dibujados.
;;;   - IHSCOLORES: capas IHS en True Color (RGB) o en color índice.
;;; ===========================================================================

;; *ihs-anot-no*: mientras se dibujan las piezas de un grupo que después se vuelve bloque anotativo
(defun ihs:anot-p () (and (not *ihs-anot-no*) (ihs:cfg "ANOT" nil)))

;; capas IHS cuyos textos y símbolos van a escala (no tablas, notas ni cajetín)
(setq *ihs-capas-escala* "IH-*,IS-*,IP-*,IG-*,I-NIVELES,I-ANOTA,I-DETALLE,I-REVISION,I-ROTULOS")
(defun ihs:capa-escala-p (lay) (and lay (wcmatch (strcase lay) *ihs-capas-escala*)))
;; ¿se crea anotativo un objeto en esta capa?
(defun ihs:anot-en (lay) (and (ihs:anot-p) (= (getvar "TILEMODE") 1) (ihs:capa-escala-p lay)))

;;; ---------------------------------------------------------------- escalas --
(defun ihs:esc-nombre (esc) (strcat "IHS 1:" (itoa (fix esc))))
(defun ihs:escala-existe (nm / d e r)
  (if (setq d (dictsearch (namedobjdict) "ACAD_SCALELIST"))
    (foreach g d
      (if (and (= (car g) 350) (setq e (entget (cdr g))) (cdr (assoc 300 e))
               (= (strcase (cdr (assoc 300 e))) (strcase nm)))
        (setq r T))))
  r)
;; crea la escala de anotación «IHS 1:esc»: 1 mm de papel = esc × unidades por mm
(defun ihs:escala-crear (esc / nm)
  (setq nm (ihs:esc-nombre esc))
  (if (not (ihs:escala-existe nm))
    (progn
      (vl-catch-all-apply 'vl-cmdf
        (list "_.-SCALELISTEDIT" "_A" nm (strcat "1:" (rtos (* esc (ihs:u) 0.001) 2 6)) "_E"))
      (ihs:cmd-fin)))
  nm)

;;; ------------------------------------------------------- anotatividad --
(defun ihs:anot-xd ()
  '((-3 ("AcadAnnotative" (1000 . "AnnotativeData") (1002 . "{") (1070 . 1) (1070 . 1) (1002 . "}")))))
(defun ihs:es-anot (e) (and e (assoc -3 (entget e '("AcadAnnotative")))))

;; estilo IHS_TXT anotativo (altura en papel 0: la da cada texto)
(defun ihs:estilo-anot (/ e ts)
  (ihs:estilos)
  (setq e (tblobjname "STYLE" "IHS_TXT") ts (getvar "TEXTSTYLE"))
  (if (not (ihs:es-anot e))
    (progn
      (vl-catch-all-apply 'vl-cmdf
        (list "_.-STYLE" "IHS_TXT" (cond ((cdr (assoc 3 (entget e)))) ("arial.ttf"))
              "_Y" "_N" "0" "0.85" "0" "_N" "_N"))
      (ihs:cmd-fin)
      (if (not (ihs:es-anot e))
        (progn
          (if (not (tblsearch "APPID" "AcadAnnotative")) (regapp "AcadAnnotative"))
          (vl-catch-all-apply 'entmod (list (append (entget e) (ihs:anot-xd))))))))
  (vl-catch-all-apply 'setvar (list "TEXTSTYLE" ts))
  (ihs:es-anot e))

;; definición de bloque anotativa
(defun ihs:blk-anot (name / b br ed)
  (if (and (setq b (tblobjname "BLOCK" name)) (setq br (cdr (assoc 330 (entget b)))))
    (progn
      (setq ed (entget br '("AcadAnnotative")))
      (if (not (assoc -3 ed))
        (progn
          (if (not (tblsearch "APPID" "AcadAnnotative")) (regapp "AcadAnnotative"))
          (vl-catch-all-apply 'entmod (list (append (entget br) (ihs:anot-xd)))))))))

;; deja listo el dibujo para crear anotativos (una vez por comando)
(defun ihs:anot-preparar (/ nm)
  (if (not *ihs-anot-listo*)
    (progn
      (setq *ihs-anot-ok* (ihs:estilo-anot))
      (setq nm (ihs:escala-crear (ihs:esc)))
      (if (and (ihs:escala-existe nm) (/= (strcase (getvar "CANNOSCALE")) (strcase nm)))
        (vl-catch-all-apply 'setvar (list "CANNOSCALE" nm)))
      (setq *ihs-anot-listo* T)))
  *ihs-anot-ok*)

;; texto anotativo con el comando TEXT. h = altura en el modelo (se convierte a papel)
(defun ihs:txt-anot (pt h ang str lay j / e0 ts r e)
  (if (ihs:anot-preparar)
    (progn
      (setq e0 (entlast) ts (getvar "TEXTSTYLE"))
      (setvar "TEXTSTYLE" "IHS_TXT")
      (setq r (vl-catch-all-apply
                '(lambda ()
                   (command "_.TEXT")
                   (if (not (member j '("L" ""))) (command "_J" (strcat "_" j)))
                   (command "_non" (trans pt 0 1) (rtos (/ h (ihs:fe)) 2 4)
                            "_non" (trans (polar pt ang (ihs:fe)) 0 1) str))))
      (ihs:cmd-fin)
      (setvar "TEXTSTYLE" ts)
      (setq e (entlast))
      (cond
        ((and (not (vl-catch-all-error-p r)) e (not (eq e e0)) (= (cdr (assoc 0 (entget e))) "TEXT"))
         (entmod (subst (cons 8 lay) (assoc 8 (entget e)) (entget e)))
         e)
        (T (if (and e (not (eq e e0))) (entdel e)) nil)))))

;; símbolo anotativo con -INSERT (escala 1: la geometría del bloque está en mm de papel)
(defun ihs:insertar-anot (blk p ang / e0 av r e o)
  (if (ihs:anot-preparar)
    (progn
      (ihs:capa-desbloquear (getvar "CLAYER"))
      (ihs:blk-anot blk)
      (setq e0 (entlast) av (getvar "ATTREQ"))
      (setvar "ATTREQ" 0)
      (setq r (vl-catch-all-apply 'vl-cmdf
                (list "_.-INSERT" blk "_S" "1" "_R" "0" "_non" (trans p 0 1))))
      (ihs:cmd-fin)
      (setvar "ATTREQ" av)
      (setq e (entlast))
      (if (and e (not (eq e e0)) (= (cdr (assoc 0 (entget e))) "INSERT"))
        (progn
          (setq o (vlax-ename->vla-object e))
          (vla-rotate o (vlax-3d-point p) (- ang (vla-get-rotation o)))
          o)))))

;;; --------------------------------------------- convertir lo ya dibujado --
(defun ihs:just-de (ed / h v)
  (setq h (cond ((cdr (assoc 72 ed))) (0)) v (cond ((cdr (assoc 73 ed))) (0)))
  (cond ((= v 0) (cond ((= h 1) "C") ((= h 2) "R") ((= h 4) "M") (T "L")))
        (T (strcat (nth v '("" "B" "M" "T")) (nth (min h 2) '("L" "C" "R"))))))

(defun ihs:anot-texto (e / ed j p n xd)
  (setq ed (entget e '("*")) j (ihs:just-de ed))
  (setq p (if (= j "L") (cdr (assoc 10 ed)) (cdr (assoc 11 ed))))
  (if (setq n (ihs:txt-anot p (cdr (assoc 40 ed)) (cdr (assoc 50 ed)) (cdr (assoc 1 ed)) (cdr (assoc 8 ed)) j))
    (progn
      (if (assoc 62 ed) (entmod (append (entget n) (list (assoc 62 ed)))))
      (if (setq xd (assoc -3 ed)) (entmod (append (entget n) (list xd))))
      (entdel e)
      T)))

;; ¿se va a agrupar en un bloque anotativo lo que se dibuje en lay? (se pregunta ANTES de dibujar)
(defun ihs:anot-grupo-p (lay) (and (ihs:cfg "ANOT" nil) (= (getvar "TILEMODE") 1) (ihs:capa-escala-p lay)))
;; anotaciones de varias piezas (líneas, polilíneas con ancho, círculos, textos) que tienen tamaño de papel:
;; se juntan en un bloque anotativo «IHSANO_<handle>» con base en p, para que en cada ventana tomen el tamaño
;; de su escala igual que los textos. Las piezas deben dibujarse con *ihs-anot-no* = T (textos normales).
;; Devuelve el inserto, o nil (y deja las piezas como están) si no se pudo.
(defun ihs:anot-agrupar (ents p lay / doc nm blk arr objs r xd ins)
  (setq ents (vl-remove-if-not '(lambda (e) (and e (entget e))) ents))
  (if (and ents (ihs:anot-grupo-p lay) (ihs:anot-preparar))
    (progn
      (setq doc (ihs:doc) nm (strcat "IHSANO_" (cdr (assoc 5 (entget (car ents))))))
      (setq r (vl-catch-all-apply
                '(lambda ()
                   (setq blk (vla-add (vla-get-blocks doc) (vlax-3d-point '(0.0 0.0 0.0)) nm)
                         objs (mapcar 'vlax-ename->vla-object ents)
                         arr (vlax-make-safearray vlax-vbObject (cons 0 (1- (length objs)))))
                   (vlax-safearray-fill arr objs)
                   (vla-copyobjects doc arr blk)
                   (vlax-for o blk
                     (vla-move o (vlax-3d-point (ihs:3d p)) (vlax-3d-point '(0.0 0.0 0.0)))
                     (vla-scaleentity o (vlax-3d-point '(0.0 0.0 0.0)) (/ 1.0 (ihs:fe)))))))
      (if (not (vl-catch-all-error-p r))
        (progn
          (setq xd (assoc -3 (entget (car ents) '("*"))))
          (setq ins (vl-catch-all-apply 'ihs:insertar-anot (list nm (ihs:3d p) 0.0)))
          (if (= (type ins) 'VLA-OBJECT)
            (progn
              (vl-catch-all-apply 'vla-put-layer (list ins lay))
              (setq ins (vlax-vla-object->ename ins))
              (if xd (entmod (append (entget ins) (list xd))))
              (foreach e ents (entdel e))
              ins)))))))

;; texto de varios renglones (MText: etiqueta de registro, rótulos de bomba...) a anotativo, conservando su tamaño
(defun ihs:anot-mtexto (e / h)
  (if (and e (not (ihs:es-anot e)) (ihs:anot-preparar))
    (progn
      (setq h (cdr (assoc 40 (entget e))))
      (vl-catch-all-apply 'setpropertyvalue (list e "Annotative" 1))
      (if (and (ihs:es-anot e) h)
        (vl-catch-all-apply 'vla-put-height (list (vlax-ename->vla-object e) h)))))
  (ihs:es-anot e))

(defun ihs:anot-bloque (e / ed o blk n xd atts)
  (setq ed (entget e '("*")) o (vlax-ename->vla-object e))
  (if (and (= (vla-get-isdynamicblock o) :vlax-false)
           (equal (abs (vla-get-xscalefactor o)) (ihs:fe) (* 1e-6 (ihs:fe)))
           (not (wcmatch (ihs:blk-ihs e) "IHS_REG*")))
    (progn
      (setq blk (cdr (assoc 2 ed)) atts (ihs:getatts e))
      (if (setq n (ihs:insertar-anot blk (cdr (assoc 10 ed)) (cdr (assoc 50 ed))))
        (progn
          (vla-put-layer n (cdr (assoc 8 ed)))
          (if atts (ihs:setatts n atts))
          (if (< (vla-get-xscalefactor o) 0) (vla-put-xscalefactor n (- (vla-get-xscalefactor n))))
          (if (setq xd (assoc -3 ed)) (entmod (append (entget (vlax-vla-object->ename n)) (list xd))))
          (entdel e)
          T)))))

;; convierte a anotativos los textos IHS_TXT y los símbolos de las capas IHS del modelo
(defun ihs:anot-convertir (/ ss i e ed nt nb)
  (setq nt 0 nb 0)
  (if (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) ed (entget e))
        (if (not (ihs:es-anot e))
          (cond
            ((= (cdr (assoc 0 ed)) "MTEXT")
             (if (ihs:anot-mtexto e) (setq nt (1+ nt))))
            ((and (= (cdr (assoc 0 ed)) "TEXT") (= (strcase (cdr (assoc 7 ed))) "IHS_TXT"))
             (if (ihs:anot-texto e) (setq nt (1+ nt))))
            ((= (cdr (assoc 0 ed)) "INSERT")
             (if (vl-catch-all-apply 'ihs:anot-bloque (list e)) (setq nb (1+ nb)))))))))
  (list nt nb))

;;; IHSANOTATIVO - activa los objetos anotativos y convierte lo ya dibujado
(defun c:IHSANOTATIVO (/ k r nm s ss)
  (ihs:start '())
  (initget "Convertir Escala Quitar Desactivar")
  (setq k (getkword "\nTextos y símbolos anotativos [Convertir el dibujo/agregar Escala/Quitar escala/Desactivar] <Convertir>: "))
  (cond
    ((= k "Quitar")
     (setq s (getint (strcat "\nEscala que se quita a los objetos  1:<" (itoa (fix (ihs:esc))) ">: ")))
     (if (not s) (setq s (fix (ihs:esc))))
     (setq nm (ihs:esc-nombre s))
     (princ (strcat "\nSeleccione los textos y símbolos que ya NO deben verse a " nm ": "))
     (if (setq ss (ssget))
       (progn
         (vl-catch-all-apply 'vl-cmdf (list "_.-OBJECTSCALE" ss "" "_D" nm ""))
         (ihs:cmd-fin)
         (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
         (princ (strcat "\nEscala " nm " quitada. Con ANNOALLVISIBLE = 0 esos objetos ya no se ven en las ventanas a " nm "."
                        " (Un objeto que solo tenía esa escala la conserva: AutoCAD no deja un anotativo sin escala.)")))))
    ((= k "Desactivar")
     (ihs:setcfg "ANOT" nil)
     (ihs:escala-vars)
     (princ "\nLos textos y símbolos nuevos ya no serán anotativos. Los que ya lo son se quedan así."))
    ((= k "Escala")
     (if (and (setq s (getint "\nEscala adicional  1:"))
              (> s 0))
       (progn
         (setq nm (ihs:escala-crear s))
         (princ "\nSeleccione los textos y símbolos que también se verán a esa escala <todos>: ")
         (if (not (setq ss (ssget (list (cons 8 *ihs-capas-escala*)))))
           (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*)))))
         (if ss
           (progn
             (vl-catch-all-apply 'vl-cmdf (list "_.-OBJECTSCALE" ss "" "_A" nm ""))
             (ihs:cmd-fin)
             (princ (strcat "\nEscala " nm " agregada. Úsela en la ventana del detalle.")))))))
    (T
     (ihs:setcfg "ANOT" T)
     (setq *ihs-anot-listo* nil)
     (if (ihs:anot-preparar)
       (progn
         (foreach x *ihs-escalas* (ihs:escala-crear (atof x)))
         (ihs:escala-vars)
         ;; cada ventana muestra solo lo que tiene su escala
         (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
         (setq r (ihs:anot-convertir))
         (ihs:marcar-nudos)
         (princ (strcat "\n" (itoa (car r)) " texto(s) y " (itoa (cadr r)) " símbolo(s) convertidos a anotativos."
                        "\nEn cada ventana del layout elija la escala «" (ihs:esc-nombre (ihs:esc))
                        "» (o la del detalle, por ejemplo «IHS 1:15») y use IHSANOTATIVO > Escala para"
                        " agregar esa escala a los objetos que se ven en el detalle.")))
       (progn
         (ihs:setcfg "ANOT" nil)
         (princ "\nNo se pudo hacer anotativo el estilo IHS_TXT en esta versión de AutoCAD; se deja como estaba.")))))
  (ihs:end))

;;; ------------------------------------------------------------ reescalar --
;; cambia el tamaño de los textos y símbolos IHS del modelo (no los registros, que van a tamaño real)
(defun ihs:reescalar (k / ss i e ed o p n typ)
  (setq n 0)
  (if (setq ss (ssget "_X" (list '(410 . "Model") '(0 . "TEXT,MTEXT,INSERT") (cons 8 *ihs-capas-escala*))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq e (ssname ss i) i (1+ i) ed (entget e) typ (cdr (assoc 0 ed)) o (vlax-ename->vla-object e))
        (if (not (or (ihs:es-anot e) (and (= typ "INSERT") (wcmatch (ihs:blk-ihs e) "IHS_REG*"))))
          (progn
            (setq p (if (and (= typ "TEXT") (/= (vla-get-alignment o) 0))
                      (vlax-get o 'TextAlignmentPoint)
                      (vlax-get o 'InsertionPoint)))
            (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-scaleentity (list o (vlax-3d-point p) k))))
              (setq n (1+ n))))))))
  n)

;; se llama desde IHSCONFIG cuando cambia la escala
(defun ihs:cambio-escala (fe0 / k)
  (cond
    ((ihs:anot-p)
     (setq *ihs-anot-listo* nil)
     (ihs:anot-preparar)
     (princ (strcat "\nEscala de anotación actual: " (ihs:esc-nombre (ihs:esc))
                    ". Los objetos que ya están dibujados conservan sus escalas; agregue la nueva con IHSANOTATIVO > Escala.")))
    (T
     (initget "Si No")
     (if (/= "No" (getkword "\n¿Ajustar al nuevo tamaño los textos y símbolos ya dibujados? [Si/No] <Si>: "))
       (progn
         (princ (strcat "\n" (itoa (ihs:reescalar (/ (ihs:fe) fe0))) " texto(s) y símbolo(s) ajustados."))
         (ihs:marcar-nudos))))))

;;; --------------------------------------------------------- colores RGB --
(defun ihs:rgb-capa (nm / k u)
  (setq u (strcase nm))
  (foreach s *ihs-sis*
    (if (and (not k) (member u (list (nth 2 s) (strcat (nth 2 s) "-ETQ") (strcat (nth 2 s) "-ISO") (strcat (nth 2 s) "-REAL") (strcat (nth 2 s) "-REAL-CNX")))
             (not (and (member (car s) *ihs-etq-negro*) (= u (strcat (nth 2 s) "-ETQ")))))
      (setq k (car s))))
  (if (not k) (setq k (cdr (assoc u *ihs-rgb-capas*))))
  (if k (cdr (assoc k *ihs-rgb*))))

(defun ihs:aci-capa (nm / u r)
  (setq u (strcase nm))
  (foreach s *ihs-sis*
    (if (and (not r) (member u (list (nth 2 s) (strcat (nth 2 s) "-ETQ") (strcat (nth 2 s) "-ISO") (strcat (nth 2 s) "-REAL") (strcat (nth 2 s) "-REAL-CNX"))))
      (setq r (if (and (member (car s) *ihs-etq-negro*) (= u (strcat (nth 2 s) "-ETQ"))) 7 (nth 3 s)))))
  (cond (r) ((nth 1 (assoc u *ihs-capas-extra*)))))

(defun ihs:capa-rgb (nm / c lay tc)
  (if (and (setq c (ihs:rgb-capa nm)) (tblsearch "LAYER" nm))
    (progn
      (setq lay (vla-item (vla-get-layers (ihs:doc)) nm) tc (vla-get-truecolor lay))
      (vla-setrgb tc (car c) (cadr c) (caddr c))
      (vla-put-truecolor lay tc)
      T)))

;; aplica RGB (rgb = T) o color índice (nil) a las capas IHS que ya existen. Devuelve cuántas.
(defun ihs:colores-capas (rgb / nm n c r)
  (setq n 0)
  (vlax-for lay (vla-get-layers (ihs:doc))
    (setq nm (vla-get-name lay))
    (if (ihs:rgb-capa nm)
      (progn
        (setq r (if rgb
                  (vl-catch-all-apply 'ihs:capa-rgb (list nm))
                  (if (setq c (ihs:aci-capa nm)) (vl-catch-all-apply 'vla-put-color (list lay c)))))
        (if (not (vl-catch-all-error-p r)) (setq n (1+ n)))))
    ;; etiquetas que van en blanco (pluvial)
    (if (vl-some '(lambda (k) (= (strcase nm) (strcat (ihs:sis-capa k) "-ETQ"))) *ihs-etq-negro*)
      (progn (vl-catch-all-apply 'vla-put-color (list lay 7)) (setq n (1+ n)))))
  n)

;;; IHSCOLORES - capas IHS en True Color o en color índice
(defun c:IHSCOLORES (/ k rgb)
  (ihs:start '())
  (princ "\nTrue Color (RGB): las tuberías y símbolos salen en color aun al plotear con monochrome.ctb.")
  (initget "Rgb Indice")
  (setq k (getkword "\nColores de las capas IHS [Rgb/Indice] <Rgb>: "))
  (setq rgb (/= k "Indice"))
  (ihs:setcfg "RGB" rgb)
  (princ (strcat "\n" (itoa (ihs:colores-capas rgb)) " capa(s) IHS en " (if rgb "True Color (RGB)." "color índice.")))
  (ihs:end))
