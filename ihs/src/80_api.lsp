;;; ===========================================================================
;;;  API SIN DIÁLOGOS (para el MCP de AutoCAD y para scripts)
;;;
;;;  Todo lo que hacen IHSTUB, salidas a mueble, IHSSIMB, IHSREG e IHSCALCULAR, pero con los datos
;;;  como argumentos: no abre cuadros de diálogo ni pregunta nada en la línea de comandos.
;;;
;;;  Uso desde fuera (MCP):
;;;    1) escribir UNA forma LISP en  %TEMP%\ihs_api\entrada.lsp, por ejemplo
;;;         ("id-123" (ihs:api-tub "AF" "CPVC" "19" ((0 0) (5 0) (5 3)) (("tramo" . "RAM"))))
;;;       (el texto "id-123" es opcional y regresa en la respuesta)
;;;    2) mandar el comando IHSAPI a AutoCAD (SendCommand "IHSAPI\n")
;;;    3) leer %TEMP%\ihs_api\salida.json : {"id":..,"ok":true|false,"result":..,"error":..,"avisos":[..]}
;;;  Desde LISP: (ihs:api-ejecutar '(ihs:api-info nil))  -> cadena JSON
;;;
;;;  Seguridad: solo se ejecutan las funciones de *ihs-api-funcs*, con APPLY (los argumentos
;;;  son datos, nunca se evalúan).
;;;  Coordenadas: SIEMPRE en el SCU universal (WCS), en unidades de dibujo. Ángulos en GRADOS.
;;;  Nada de este archivo usa el modelador 3D (sin sólidos, regiones ni superficies).
;;; ===========================================================================

(setq *ihs-api-ver* "1.11")
(setq *ihs-api* nil)
(setq *ihs-api-opts* nil)
(setq *ihs-api-avisos* nil)
(setq *ihs-api-msg* nil)
(setq *ihs-api-calc* nil)
(setq *ihs-api-calc-res* nil)
(setq *ihs-api-export* nil)
(setq *ihs-api-informe* nil)
(setq *ihs-api-funcs*
  '(ihs:api-version ihs:api-catalogo ihs:api-info ihs:api-config ihs:api-tub ihs:api-mueble
    ihs:api-simb ihs:api-reg ihs:api-borrar ihs:api-mover-tub ihs:api-geom ihs:api-rotulo ihs:api-rotulos
    ihs:api-borrar-rotulo ihs:api-equipos ihs:api-equipo ihs:api-quitar ihs:api-calcular ihs:api-lote
    ihs:api-polis ihs:api-simb-mod ihs:api-areas-trib ihs:api-reg-mod ihs:api-tub-datos))

;;; ---------------------------------------------------------------------------
;;;  Utilerías
;;; ---------------------------------------------------------------------------
;; error controlado: el mensaje llega tal cual en "error"
(defun ihs:api-falla (msg)
  (setq *ihs-api-msg* msg)
  (exit))
(defun ihs:api-aviso (msg)
  (setq *ihs-api-avisos* (cons msg *ihs-api-avisos*))
  msg)
;; objeto JSON: (ihs:api-obj '(("k" . v) ...))
(defun ihs:api-obj (al) (cons 'OBJ al))
;; opción de una lista de asociación (("clave" . valor) ...), clave sin importar mayúsculas
(defun ihs:api-get (al k def / r)
  (foreach p (if (listp al) al nil)
    (if (and (not r) (listp p) (= (type (car p)) 'STR) (= (strcase (car p)) (strcase k)))
      (setq r p)))
  (if r (cdr r) def))
;; opción del cálculo en curso (la usan 45_puente.lsp en modo API)
(defun ihs:api-opc (k def) (ihs:api-get *ihs-api-calc* k def))
;; número o texto -> texto ("19", 19, 19.0 -> "19")
(defun ihs:api-txt (x)
  (cond ((= (type x) 'STR) (vl-string-trim " " x))
        ((= (type x) 'INT) (itoa x))
        ((= (type x) 'REAL) (if (equal x (fix x) 1e-9) (itoa (fix x)) (rtos x 2 2)))
        ((not x) "")
        (T (vl-princ-to-string x))))
(defun ihs:api-num (x def)
  (cond ((numberp x) (float x))
        ((and (= (type x) 'STR) (/= (vl-string-trim " " x) "")) (atof (vl-string-translate "," "." x)))
        (T def)))
;; punto (x y [z]) con números -> (x y z) reales
(defun ihs:api-pt (p)
  (if (and (listp p) (>= (length p) 2) (numberp (car p)) (numberp (cadr p)))
    (list (float (car p)) (float (cadr p)) (if (numberp (caddr p)) (float (caddr p)) 0.0))
    (ihs:api-falla (strcat "Punto no válido: " (vl-prin1-to-string p) ". Use (x y) o (x y z) en el SCU universal."))))
(defun ihs:api-ang (opts / a)
  (setq a (ihs:api-get opts "ang" nil))
  (if (numberp a)
    (* pi (/ (float a) 180.0))
    (angle '(0 0 0) (getvar "UCSXDIR"))))
(defun ihs:api-sino (x)
  (cond ((not x) nil)
        ((= x 'FALSE) nil)
        ((= (type x) 'STR) (not (member (strcase (vl-string-trim " " x)) '("" "NO" "0" "FALSE" "NIL"))))
        ((numberp x) (/= x 0))
        (T T)))
(defun ihs:api-ent (h / e)
  (if (and (= (type h) 'STR) (setq e (handent h)) (entget e)) e
    (ihs:api-falla (strcat "No existe la entidad con handle " (ihs:api-txt h) "."))))
;; dos decimales para que el JSON quede corto
(defun ihs:api-r (x) (/ (fix (+ (* x 1000.0) (if (< x 0) -0.5 0.5))) 1000.0))
(defun ihs:api-ptj (p) (list (ihs:api-r (car p)) (ihs:api-r (cadr p))))

;;; ---------------------------------------------------------------------------
;;;  JSON
;;;  (OBJ ("k" . v) ...) -> objeto ; lista -> arreglo ; cadena, entero, real ; T -> true ; nil -> null
;;;  el símbolo FALSE -> false ; el símbolo VACIO -> [] (lista vacía)
;;; ---------------------------------------------------------------------------
(defun ihs:api-json (x / l)
  (cond
    ((not x) "null")
    ((= x T) "true")
    ((= x 'FALSE) "false")
    ((= x 'VACIO) "[]")
    ((= (type x) 'STR) (ihs:jesc x))
    ((= (type x) 'INT) (itoa x))
    ((= (type x) 'REAL) (ihs:jnum x))
    ((= (type x) 'ENAME) (ihs:jesc (ihs:handle x)))
    ((and (listp x) (= (car x) 'OBJ))
     (foreach p (cdr x)
       (setq l (cons (strcat (ihs:jesc (ihs:api-txt (car p))) ":" (ihs:api-json (cdr p))) l)))
     (strcat "{" (ihs:join (reverse l) ",") "}"))
    ((and (listp x) (cdr x) (atom (cdr x)))          ; par punteado suelto -> [a,b]
     (strcat "[" (ihs:api-json (car x)) "," (ihs:api-json (cdr x)) "]"))
    ((listp x)
     (foreach v x (setq l (cons (ihs:api-json v) l)))
     (strcat "[" (ihs:join (reverse l) ",") "]"))
    (T (ihs:jesc (vl-princ-to-string x)))))

;;; ---------------------------------------------------------------------------
;;;  DESPACHADOR
;;; ---------------------------------------------------------------------------
;; valida y ejecuta una forma (funcion arg1 arg2 ...). Devuelve (ok resultado-o-error)
(defun ihs:api-aplicar (forma / r)
  (cond
    ((not (and (listp forma) forma (member (car forma) *ihs-api-funcs*)))
     (list nil (strcat "Función no permitida: " (vl-prin1-to-string (if (listp forma) (car forma) forma))
                       ". Use una de: " (ihs:join (mapcar 'vl-princ-to-string *ihs-api-funcs*) ", "))))
    (T
     (setq *ihs-api-msg* nil)
     (setq r (vl-catch-all-apply (car forma) (cdr forma)))
     (if (vl-catch-all-error-p r)
       (list nil (cond (*ihs-api-msg*) (T (vl-catch-all-error-message r))))
       (list T r)))))

;; ejecuta la forma dentro de un solo grupo de deshacer y devuelve el texto JSON
(defun ihs:api-ejecutar (forma / id r ok)
  (if (and (listp forma) (= (type (car forma)) 'STR))
    (setq id (car forma) forma (cadr forma)))
  (setq *ihs-api-avisos* nil)
  (ihs:start '("ATTREQ" "OSMODE"))
  (setvar "ATTREQ" 0)
  (setvar "OSMODE" 0)
  (setq *ihs-api* T)
  (setq r (vl-catch-all-apply 'ihs:api-aplicar (list forma)))
  (setq *ihs-api* nil *ihs-api-calc* nil)
  (if (vl-catch-all-error-p r) (setq r (list nil (vl-catch-all-error-message r))))
  (ihs:end)
  (ihs:api-json
    (ihs:api-obj
      (list (cons "id" id)
            (cons "ok" (if (car r) T 'FALSE))
            (cons "result" (if (car r) (cadr r)))
            (cons "error" (if (not (car r)) (cadr r)))
            (cons "avisos" (if *ihs-api-avisos* (reverse *ihs-api-avisos*) 'VACIO))))))

;; carpeta de intercambio %TEMP%\ihs_api\
(defun ihs:api-dir (/ d)
  (setq d (strcat (getenv "TEMP") "\\ihs_api"))
  (if (not (vl-file-directory-p d)) (vl-mkdir d))
  (strcat d "\\"))

;; lee el archivo completo como texto
(defun ihs:api-leer (f / fh l s)
  (setq s "")
  (if (setq fh (ihs:open f "r"))
    (progn
      (while (setq l (read-line fh)) (setq s (strcat s l " ")))
      (close fh)))
  s)

;; escribe el JSON en un temporal y lo renombra, para que quien lee nunca vea un archivo a medias
(defun ihs:api-escribir (f txt / tmp fh)
  (setq tmp (strcat f ".tmp"))
  (if (findfile tmp) (vl-file-delete tmp))
  (if (setq fh (ihs:open tmp "w"))
    (progn
      (write-line txt fh)
      (close fh)
      (if (findfile f) (vl-file-delete f))
      (vl-file-rename tmp f))))

;;; IHSAPI - ejecuta %TEMP%\ihs_api\entrada.lsp y deja la respuesta en salida.json
(defun c:IHSAPI (/ d fin fout s forma r)
  (setq d (ihs:api-dir) fin (strcat d "entrada.lsp") fout (strcat d "salida.json"))
  (setq s (if (findfile fin) (ihs:api-leer fin) ""))
  (setq forma (if (/= (vl-string-trim " " s) "") (vl-catch-all-apply 'read (list s))))
  (setq r
    (cond
      ((= (vl-string-trim " " s) "")
       (ihs:api-json (ihs:api-obj (list (cons "ok" 'FALSE) (cons "error" (strcat "No hay petición en " fin))))))
      ((vl-catch-all-error-p forma)
       (ihs:api-json (ihs:api-obj (list (cons "ok" 'FALSE)
                                        (cons "error" (strcat "La petición no se pudo leer: " (vl-catch-all-error-message forma)))))))
      (T (ihs:api-ejecutar forma))))
  (ihs:api-escribir fout r)
  (vl-file-delete fin)
  (princ (strcat "\nIHSAPI: respuesta en " fout))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  FUNCIONES DE LA API
;;; ---------------------------------------------------------------------------
;; varias formas en un solo grupo de deshacer: (ihs:api-lote ((ihs:api-tub ...) (ihs:api-mueble ...)))
;; cada una se valida contra *ihs-api-funcs*; si una falla, las demás siguen
(defun ihs:api-lote (formas / l)
  (foreach f formas
    (setq l (cons (ihs:api-obj (list (cons "ok" (if (car (setq f (ihs:api-aplicar f))) T 'FALSE))
                                     (cons "result" (if (car f) (cadr f)))
                                     (cons "error" (if (not (car f)) (cadr f)))))
                  l)))
  (reverse l))

(defun ihs:api-version ()
  (ihs:api-obj
    (list (cons "ihs" *ihs-ver*) (cons "api" *ihs-api-ver*)
          (cons "dibujo" (getvar "DWGNAME")) (cons "carpeta" (getvar "DWGPREFIX"))
          (cons "escala" (ihs:esc)) (cons "unidades" (ihs:cfg "UNI" "m"))
          (cons "u_por_metro" (ihs:u)) (cons "u_por_mm_papel" (ihs:fe))
          (cons "motor" (ihs:motor)) (cons "funciones" (mapcar 'vl-princ-to-string *ihs-api-funcs*)))))

;; sistemas, materiales, diámetros, tramos, trayectorias, muebles y símbolos que acepta la API
(defun ihs:api-catalogo ()
  (ihs:api-obj
    (list
      (cons "sistemas"
            (mapcar '(lambda (s)
                       (ihs:api-obj
                         (list (cons "clave" (nth 0 s)) (cons "nombre" (nth 1 s)) (cons "capa" (nth 2 s))
                               (cons "familia" (nth 7 s)) (cons "diametro_def" (nth 8 s))
                               (cons "gravedad" (if (ihs:grav-p (car s)) T 'FALSE))
                               (cons "materiales" (mapcar 'car (ihs:mats (nth 7 s))))
                               (cons "diametros" (ihs:diams (nth 7 s)))
                               (cons "tramos" (ihs:tramos-de (car s))))))
                    *ihs-sis*))
      (cons "trayectorias" (mapcar '(lambda (v) (ihs:api-obj (list (cons "clave" (car v)) (cons "nombre" (cadr v))))) *ihs-via*))
      (cons "muebles"
            (mapcar '(lambda (m)
                       (ihs:api-obj
                         (list (cons "abr" (nth 1 m)) (cons "nombre" (nth 0 m)) (cons "um_priv" (nth 2 m))
                               (cons "um_pub" (nth 3 m)) (cons "agua_caliente" (if (nth 4 m) T 'FALSE))
                               (cons "ud" (nth 6 m)) (cons "desague_mm" (nth 7 m))
                               (cons "altura_def" (cond ((cdr (assoc (nth 1 m) *ihs-mueble-h*))) ("0.60"))))))
                    *ihs-muebles*))
      (cons "simbolos"
            (mapcar '(lambda (s)
                       (ihs:api-obj
                         (list (cons "nombre" (nth 0 s)) (cons "desc" (nth 1 s)) (cons "cat" (nth 2 s))
                               (cons "atributos" (mapcar '(lambda (a) (ihs:api-obj (list (cons "tag" (car a)) (cons "def" (nth 2 a)))))
                                                         (vl-remove-if '(lambda (a) (nth 6 a)) (nth 5 s)))))))
                    *ihs-simbolos*)))))

;; cambia la configuración del dibujo: (("ESC" . 50) ("UNI" . "m") ("UMC" . "PUB") ...). Devuelve los valores anteriores.
(defun ihs:api-config (al / ant esc fe0 uni0 n)
  (setq fe0 (ihs:fe) uni0 (ihs:cfg "UNI" "m"))
  (foreach p al
    (if (and (listp p) (= (type (car p)) 'STR))
      (progn
        (setq ant (cons (cons (strcase (car p)) (ihs:cfg (strcase (car p)) nil)) ant))
        (if (member (strcase (car p)) '("ESC" "UNI")) (setq esc T))
        (ihs:setcfg (strcase (car p)) (cdr p)))))
  (if esc (ihs:escala-vars))
  ;; cambio de escala (mismas unidades): los textos y símbolos no anotativos se ajustan al nuevo tamaño
  (if (and esc (= uni0 (ihs:cfg "UNI" "m")) (not (equal fe0 (ihs:fe) 1e-9)))
    (progn
      (setq n (ihs:reescalar (/ (ihs:fe) fe0)))
      (if (> n 0) (ihs:api-aviso (strcat (itoa n) " texto(s) y símbolo(s) no anotativos ajustados a la escala nueva.")))))
  (ihs:api-obj (reverse ant)))

;;; ---------------------------------------------------------------------------
;;;  TUBERÍA (como IHSTUB)
;;;  (ihs:api-tub sis mat dia pts opts)
;;;   opts: pend (%), via (LO PS MR PL EN), tramo, clave, etq (T), flu (T en gravedad), giro ("C"|"R"),
;;;         cal (agua caliente para el radio de doblez), fijo (el cálculo no cambia el Ø)
;;; ---------------------------------------------------------------------------
(defun ihs:api-mat (fam mat / l r)
  (setq l (ihs:mats fam) mat (ihs:api-txt mat))
  (foreach m l (if (and (not r) (= (strcase (car m)) (strcase mat))) (setq r (car m))))
  (foreach m l (if (and (not r) (= (strcase (cadr m)) (strcase mat))) (setq r (car m))))
  (if r r
    (ihs:api-falla (strcat "Material «" mat "» no existe para la familia " fam ". Opciones: "
                           (ihs:join (mapcar 'car l) " | ")))))

(defun ihs:api-tub (sis mat dia pts opts / fam pend via tp cl etq flu giro cal dat e lay n)
  (setq sis (strcase (ihs:api-txt sis)))
  (if (not (ihs:sis sis))
    (ihs:api-falla (strcat "Sistema «" sis "» no existe. Opciones: " (ihs:join (mapcar 'car *ihs-sis*) " "))))
  (setq fam (ihs:sis-fam sis)
        mat (ihs:api-mat fam mat)
        dia (ihs:api-txt dia))
  (if (not (member dia (ihs:diams fam)))
    (ihs:api-falla (strcat "Ø " dia " mm no es comercial para " fam ". Opciones: " (ihs:join (ihs:diams fam) " "))))
  (if (not (and (listp pts) (> (length pts) 1)))
    (ihs:api-falla "La tubería necesita al menos 2 puntos."))
  (setq pts (mapcar 'ihs:api-pt pts))
  (setq pend (if (ihs:grav-p sis) (ihs:api-num (ihs:api-get opts "pend" nil) (if (= sis "VEN") 0.0 2.0)) 0.0)
        via (if (ihs:grav-p sis) "" (strcase (ihs:api-txt (ihs:api-get opts "via" ""))))
        tp (strcase (ihs:api-txt (ihs:api-get opts "tramo" "")))
        cl (strcase (ihs:api-txt (ihs:api-get opts "clave" "")))
        etq (ihs:api-sino (ihs:api-get opts "etq" T))
        flu (ihs:api-sino (ihs:api-get opts "flu" (ihs:grav-p sis)))
        giro (strcase (ihs:api-txt (ihs:api-get opts "giro" "C")))
        cal (ihs:api-sino (ihs:api-get opts "cal" (member sis '("AC" "RAC")))))
  (if (not (assoc via *ihs-via*))
    (ihs:api-falla (strcat "Trayectoria «" via "» no existe. Opciones: " (ihs:join (mapcar 'car *ihs-via*) " "))))
  (if (not (member tp (ihs:tramos-de sis)))
    (ihs:api-falla (strcat "Tipo de tramo «" tp "» no va en " sis ". Opciones: " (ihs:join (ihs:tramos-de sis) " "))))
  (if (not (member tp '("DIS" "RAM"))) (setq cl ""))
  (if (not (member giro '("C" "R"))) (setq giro "C"))      ; "P" preguntaría en cada esquina
  ;; misma lista que devuelve el cuadro de IHSTUB
  (setq dat (list sis mat dia pend via etq flu (ihs:cfg "ETQLON" nil) giro cal tp cl))
  (setq lay (ihs:capa-sis sis))
  (ihs:paso "API: crear tubería")
  (setq e (ihs:pl pts nil lay))
  (ihs:setdata7 e sis mat dia pend via tp cl)
  (if (ihs:api-sino (ihs:api-get opts "fijo" nil)) (ihs:fijo-put e T))
  (ihs:paso "API: dobleces")
  (ihs:giros e dat)
  (if (not (entget e)) (setq e (entlast)))
  (ihs:paso "API: nudos")
  (setq n (ihs:nudos e))
  (if (> n 0) (ihs:api-aviso "Se creó una tee sobre una tubería existente."))
  (ihs:paso "API: etiquetas")
  (ihs:auto-etq e etq flu)
  (ihs:paso "API: puntos de revisión")
  (ihs:marcar-nudos)
  (ihs:api-obj
    (list (cons "handle" (ihs:handle e)) (cons "capa" lay) (cons "sistema" sis) (cons "material" mat)
          (cons "diametro" dia) (cons "pendiente" pend) (cons "tramo" tp) (cons "clave" cl)
          (cons "largo_m" (ihs:api-r (/ (ihs:largo e) (ihs:u)))) (cons "tees" n))))

;;; ---------------------------------------------------------------------------
;;;  SALIDA A MUEBLE (como el cuadro de muebles)
;;;  (ihs:api-mueble abr punto opts)
;;;   opts: tipo (AF AC AFAC DES), h (m sobre N.P.T.), id (para la 2.ª salida del mismo mueble), ang,
;;;         calentador: cal_tipo (DEP|PASO), cal_cap (litros o l/min)
;;;         toma para equipo: teq_desc, teq_q (l/min), teq_pmin (m.c.a.), teq_d (texto, 1")
;;; ---------------------------------------------------------------------------
(defun ihs:api-mueble (abr p opts / m tipo sinac h id eq ang a e k v ds q pm dd)
  (setq abr (strcase (ihs:api-txt abr)) m (ihs:mueble-abr abr))
  (if (not m)
    (ihs:api-falla (strcat "Mueble «" abr "» no existe. Opciones: " (ihs:join (mapcar 'cadr *ihs-muebles*) " "))))
  (setq p (ihs:api-pt p) sinac (not (nth 4 m))
        tipo (strcase (ihs:api-txt (ihs:api-get opts "tipo" ""))))
  (cond
    ((= abr "COL") (setq tipo "DES"))
    ((= abr "CAL")
     (setq tipo "AF"
           k (strcase (ihs:api-txt (ihs:api-get opts "cal_tipo" "DEP"))))
     (if (wcmatch k "PASO*")
       (setq v (ihs:api-num (ihs:api-get opts "cal_cap" nil) 16.0)
             eq (list (strcat "PASO " (ihs:num-txt v)) (strcat "PASO " (ihs:num-txt v) " L/MIN")))
       (setq v (ihs:api-num (ihs:api-get opts "cal_cap" nil) 114.0)
             eq (list (strcat "DEP " (ihs:num-txt v)) (strcat "DEP. " (ihs:num-txt v) " L")))))
    ((= abr "TEQ")
     (setq ds (vl-string-translate ";=" ",-" (strcase (ihs:api-txt (ihs:api-get opts "teq_desc" "ALBERCA"))))
           q (ihs:api-num (ihs:api-get opts "teq_q" nil) 60.0)
           pm (ihs:api-num (ihs:api-get opts "teq_pmin" nil) 10.0)
           dd (vl-string-translate ";=" ",-" (ihs:api-txt (ihs:api-get opts "teq_d" "1\""))))
     (setq eq (list (strcat "Q=" (rtos q 2 2) ";PMIN=" (rtos pm 2 2) ";D=" dd ";DESC=" ds)
                    (strcat "TOMA P/EQUIPO " ds " %%C" dd " " (ihs:num-txt q) " l/min")))
     (if (not (member tipo '("AF" "AC" "AFAC"))) (setq tipo "AF")))
    ((and sinac (= (nth 6 m) 0)) (setq tipo "AF"))
    (sinac
     (if (not (member tipo '("AF" "DES")))
       (progn (if (/= tipo "") (ihs:api-aviso (strcat (nth 0 m) " no lleva agua caliente: salida de agua fría.")))
              (setq tipo "AF"))))
    ((not (member tipo '("AF" "AC" "AFAC" "DES"))) (setq tipo "AF")))
  (setq h (if (= tipo "DES") "0"
            (ihs:api-txt (ihs:api-get opts "h" (cond ((cdr (assoc abr *ihs-mueble-h*))) ("0.60"))))))
  (setq id (strcase (ihs:api-txt (ihs:api-get opts "id" ""))))
  (if (= id "") (setq id (ihs:id-siguiente abr)))
  (setq ang (ihs:api-ang opts))
  (setq a (ihs:mueble-atts m h tipo id))
  (if (and eq (/= tipo "DES"))
    (setq a (subst (cons "SAL" (if (= abr "CAL")
                                 (strcat (cadr eq) " - " (cdr (assoc "SAL" a)))
                                 (strcat (cadr eq) " h=" h "m")))
                   (assoc "SAL" a) a)))
  (setq e (ihs:insertar "IHS_SAM" p ang (ihs:fe) (ihs:capa-salida tipo) a))
  (if eq (ihs:eq-put e (car eq)))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "id" id) (cons "tipo" tipo) (cons "h" h)
                     (cons "capa" (cdr (assoc 8 (entget e)))))))

;;; ---------------------------------------------------------------------------
;;;  SÍMBOLO (como IHSSIMB)
;;;  (ihs:api-simb nombre punto opts)
;;;   opts: ang, atts (("TAG" . "valor") ...)
;;;         bombas: hp, nbombas, arreglo (1 paralelo, 2 serie), reserva, hsucc, bom (texto IHS_BOM)
;;;         montantes: num (SAF-1, BAN-1...)   coladera pluvial: area (m2)   válvulas: vertical (T)
;;; ---------------------------------------------------------------------------
(defun ihs:api-simb (n p opts / s ang atts v hp nb arr res hs bom e ua)
  (setq n (strcase (ihs:api-txt n)))
  (if (not (wcmatch n "IHS_*")) (setq n (strcat "IHS_" n)))
  (if (not (setq s (ihs:simb n)))
    (ihs:api-falla (strcat "Símbolo «" n "» no existe. Vea ihs:api-catalogo.")))
  (setq p (ihs:api-pt p) ang (ihs:api-ang opts) ua (ihs:api-get opts "atts" nil))
  (if (= n "IHS_CALENT")
    (ihs:api-aviso "IHS_CALENT es solo dibujo: para el cálculo use ihs:api-mueble con CAL."))
  (if (member n *ihs-bloques-bomba*)
    (progn
      (setq hp (ihs:hp-txt (ihs:api-txt (ihs:api-get opts "hp" (ihs:bdef n nil "HP" (if (= n "IHS_BOMBACI") "10 HP" "1/2 HP")))))
            nb (max 1 (fix (ihs:api-num (ihs:api-get opts "nbombas" nil) (atof (ihs:bdef n nil "NBOMBAS" "1")))))
            arr (if (> nb 1) (if (= 2 (fix (ihs:api-num (ihs:api-get opts "arreglo" nil) 1.0))) 2 1) 0)
            res (max 0 (fix (ihs:api-num (ihs:api-get opts "reserva" nil) (atof (ihs:bdef n nil "RESERVA" "0")))))
            hs (ihs:api-num (ihs:api-get opts "hsucc" nil) (atof (ihs:bdef n nil "HSUCC" "2.0")))
            bom (ihs:api-txt (ihs:api-get opts "bom" "")))
      (setq atts (append (list (cons "EQUIPO" (ihs:equipo-txt hp nb arr res)) (cons "HP" hp)
                               (cons "NBOMBAS" (itoa nb)) (cons "ARREGLO" (itoa arr))
                               (cons "RESERVA" (itoa res)) (cons "HSUCC" (rtos hs 2 2)))
                         (if (/= bom "") (list (cons "_BOM" bom)))))))
  (if (member n *ihs-bloques-col*)
    (setq atts (list (cons "NUM" (strcase (ihs:api-txt (ihs:api-get opts "num"
                                   (cond ((ihs:cfg (strcat "MONT_" n) nil))
                                         ((cdr (assoc n '(("IHS_BAN" . "BAN-1") ("IHS_BAJ" . "BAJ-1") ("IHS_BAP" . "BAP-1")))))
                                         ("SAF-1")))))))))
  (foreach a (nth 5 s)
    (if (and (not (nth 6 a)) (not (member (car a) *ihs-tags-bomba*)) (/= (car a) "NUM"))
      (progn
        (setq v (ihs:api-txt (ihs:api-get ua (car a) (ihs:cfg (strcat "ATT_" n "_" (car a)) (nth 2 a)))))
        (if (and (= (car a) "PRES") (/= v "") (not (wcmatch (strcase v) "*[A-Z]*")))
          (setq v (strcat v " m.c.a.")))
        (setq atts (cons (cons (car a) v) atts)))))
  (setq e (ihs:insertar n p ang (ihs:fe) (ihs:simb-capa n) atts))
  (ihs:attr-legible e)
  (if (member n *ihs-captan*)
    (ihs:area-put e (ihs:api-num (ihs:api-get opts "area" nil) (ihs:cfg "AREACP" 50.0))))
  (if (member n *ihs-real-valv*)
    (ihs:vvert-put e (ihs:api-sino (ihs:api-get opts "vertical" nil))))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "nombre" n) (cons "capa" (cdr (assoc 8 (entget e))))
                     (cons "atributos" (ihs:api-obj (ihs:getatts e))))))

;;; ---------------------------------------------------------------------------
;;;  REGISTRO SANITARIO (como IHSREG)
;;;  (ihs:api-reg punto opts)
;;;   opts: tipo (C ciego | K coladera), nt, na (m), med ("60x80"), ang, etq (punto de la etiqueta)
;;; ---------------------------------------------------------------------------
(defun ihs:api-reg (p opts / tp nt na prof med x num nm e lay lbl q ang)
  (setq p (ihs:api-pt p) ang (ihs:api-ang opts)
        lay (ihs:capa-extra "IS-REG")
        tp (strcase (ihs:api-txt (ihs:api-get opts "tipo" "C"))))
  (setq tp (if (wcmatch tp "K*,COL*") "K" "C"))
  (setq nt (ihs:api-num (ihs:api-get opts "nt" nil) (ihs:cfg "REGNT" 0.0)))
  (ihs:setcfg "REGNT" nt)
  (setq na (ihs:api-num (ihs:api-get opts "na" nil) (- nt 0.45))
        prof (- nt na))
  (if (<= prof 0) (ihs:api-falla "El nivel de arrastre N.A. debe quedar abajo del nivel de tapa N.T."))
  (setq med (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80")))
  (if (> prof 1.8)
    (ihs:api-aviso (strcat "Profundidad " (rtos prof 2 2) " m > 1.80 m: se recomienda POZO DE VISITA.")))
  (if (setq x (ihs:api-get opts "med" nil))
    (if (setq x (ihs:reg-medtxt (ihs:api-txt x)))
      (setq med x)
      (ihs:api-aviso (strcat "Medida no entendida; se usa " med "."))))
  (setq num (1+ (ihs:cfg "REGNUM" 0)))
  (ihs:setcfg "REGNUM" num)
  (setq nm (strcat "IHS_REG" med "_" tp))
  (setq e (ihs:insertar nm p ang (ihs:u) lay nil))
  (entmod (append (entget e) (list (list -3 (list "IHS_REG" (cons 1000 (strcat "R-" (itoa num)))
                                                  (cons 1040 nt) (cons 1040 na) (cons 1000 med))))))
  (setq lbl (strcat "R-" (itoa num) "\\P" (ihs:reg-medm med) " (interior)" (if (= tp "K") " c/coladera" "")
                    "\\PN.T. " (ihs:nivstr nt) "\\PN.A. " (ihs:nivstr na)))
  (if (setq q (ihs:api-get opts "etq" nil))
    (progn (setq q (ihs:api-pt q))
           (ihs:ln p q lay)
           (ihs:mtxt q (* 0.9 (ihs:txh)) 0.0 lbl lay))
    (ihs:mtxt (polar p 0.0 (* 0.6 (ihs:u))) (* 0.9 (ihs:txh)) 0.0 lbl lay))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "num" (strcat "R-" (itoa num))) (cons "medida" med)
                     (cons "nt" nt) (cons "na" na) (cons "prof" (ihs:api-r prof)))))

;;; ---------------------------------------------------------------------------
;;;  BORRAR objetos IHS por handle (solo tuberías, salidas, símbolos y registros de IHS)
;;; ---------------------------------------------------------------------------
(defun ihs:api-ihs-p (e)
  (or (ihs:getdata e)
      (and (= (cdr (assoc 0 (entget e))) "INSERT") (wcmatch (strcase (cond ((ihs:blk-ihs e)) (""))) "IHS_*"))))
(defun ihs:api-borrar (handles / e n no)
  (setq n 0)
  (foreach h (if (listp handles) handles (list handles))
    (setq e (if (= (type h) 'STR) (handent h)))
    (cond
      ((not (and e (entget e))) (setq no (cons h no)))
      ((not (ihs:api-ihs-p e)) (setq no (cons h no)) (ihs:api-aviso (strcat h " no es un objeto IHS: no se borró.")))
      (T (entdel e) (setq n (1+ n)))))
  (if (> n 0) (ihs:marcar-nudos))
  (ihs:api-obj (list (cons "borrados" n) (cons "no_borrados" (reverse no)))))

;;; ---------------------------------------------------------------------------
;;;  MODIFICAR EL TRAZO de una tubería existente, conservando todo: handle, datos IHS, fijo, gasto
;;;  (ihs:api-mover-tub handle opts)
;;;   opts (una de las tres formas de cambiar el trazo):
;;;     puntos    : ((x y) ...) trazo completo nuevo (2 o más puntos)
;;;     vertices  : ((i (x y)) ...) mueve solo esos vértices (0 = inicio, -1 = final)
;;;     dx dy     : desplaza toda la tubería
;;;   y además:
;;;     conectadas (T)  : arrastra los extremos de otras tuberías IHS que llegaban a los puntos movidos
;;;     etq, flu        : rehacer etiqueta / flechas (por omisión: las que ya tenía)
;;;     giro ("C"|"R")  : "R" vuelve a hacer los dobleces con radio (tubería flexible)
;;;  Las etiquetas y flechas se rehacen en el trazo nuevo. La tubería a grosor real (IHSREAL) de esa
;;;  tubería se borra: hay que volver a generarla.
;;; ---------------------------------------------------------------------------
;; (etiquetas flechas tenia-etq tenia-flechas) de la tubería e
(defun ihs:api-anot (e / etqs fl)
  (setq etqs (ihs:pz-etqs e) fl (ihs:flechas-de e))
  (list etqs fl
        (vl-some '(lambda (t1) (not (ihs:etq-lon-p (cdr (assoc "IHS_ETQ" (cdr (assoc -3 (entget t1 '("IHS_ETQ"))))))))) etqs)
        (if fl T)))
(defun ihs:api-anot-borrar (an)
  (foreach x (append (car an) (cadr an)) (if (entget x) (entdel x))))

;; lista l con el elemento k cambiado por x
(defun ihs:api-nth-put (l k x / i r)
  (setq i 0)
  (foreach y l (setq r (cons (if (= i k) x y) r) i (1+ i)))
  (reverse r))

;; cambia los vértices de la LWPOLYLINE (o LINE de 2 puntos) e por pts, sin dobleces; conserva capa y XDATA
(defun ihs:api-set-vertices (e pts / ed typ cab nrm)
  (setq ed (entget e) typ (cdr (assoc 0 ed)))
  (cond
    ((= typ "LINE")
     (if (/= (length pts) 2)
       (ihs:api-falla "Esta tubería es una LINE: solo acepta 2 puntos (dibújela de nuevo con ihs_tuberia)."))
     (setq ed (subst (cons 10 (ihs:3d (car pts))) (assoc 10 ed) ed))
     (setq ed (subst (cons 11 (ihs:3d (cadr pts))) (assoc 11 ed) ed))
     (entmod ed))
    ((= typ "LWPOLYLINE")
     (setq nrm (assoc 210 ed))
     (foreach g ed
       (if (not (member (car g) '(10 40 41 42 91 210 -1 330 5)))
         (setq cab (cons (if (= (car g) 90) (cons 90 (length pts)) g) cab))))
     (entmod (append (list (assoc -1 ed)) (reverse cab)
                     (mapcar '(lambda (p) (cons 10 (ihs:2d p))) pts)
                     (if nrm (list nrm)))))
    (T (ihs:api-falla (strcat "La tubería es " typ ": solo se modifican LWPOLYLINE y LINE."))))
  (entupd e))

(defun ihs:api-mover-tub (h opts / e d typ old new vs dx dy cnx tol movs an etq flu giro bul
                                 otras ss i o od oan arr n dat nr)
  (setq e (ihs:api-ent h) d (ihs:getdata e) typ (cdr (assoc 0 (entget e))))
  (if (not (and d (member typ '("LWPOLYLINE" "LINE"))))
    (ihs:api-falla (strcat h " no es una tubería IHS.")))
  (setq old (if (= typ "LINE")
              (list (cdr (assoc 10 (entget e))) (cdr (assoc 11 (entget e))))
              (ihs:vertices e))
        bul (vl-some '(lambda (g) (and (= (car g) 42) (> (abs (cdr g)) 1e-9))) (entget e))
        tol (ihs:tol-nudo)
        cnx (ihs:api-sino (ihs:api-get opts "conectadas" T)))
  ;; trazo nuevo
  (cond
    ((setq new (ihs:api-get opts "puntos" nil))
     (if (not (and (listp new) (> (length new) 1))) (ihs:api-falla "«puntos» necesita al menos 2 puntos."))
     (setq new (mapcar 'ihs:api-pt new))
     ;; puntos que se movieron: los extremos siempre; los intermedios si el número de vértices es igual
     (setq movs (if (= (length new) (length old))
                  (mapcar 'list old new)
                  (list (list (car old) (car new)) (list (last old) (last new))))))
    ((setq vs (ihs:api-get opts "vertices" nil))
     (setq new (mapcar 'ihs:3d old))
     (foreach v (if (listp vs) vs nil)
       (if (not (and (listp v) (numberp (car v)) (cadr v)))
         (ihs:api-falla "«vertices» va como ((i (x y)) ...)."))
       (setq i (fix (car v)))
       (if (< i 0) (setq i (+ (length old) i)))
       (if (not (<= 0 i (1- (length old))))
         (ihs:api-falla (strcat "La tubería tiene " (itoa (length old)) " vértices (0 a " (itoa (1- (length old)))
                                "); no existe el vértice " (itoa (fix (car v))) ".")))
       (setq new (ihs:api-nth-put new i (ihs:api-pt (cadr v)))))
     (setq movs (mapcar 'list old new)))
    ((or (ihs:api-get opts "dx" nil) (ihs:api-get opts "dy" nil))
     (setq dx (ihs:api-num (ihs:api-get opts "dx" nil) 0.0) dy (ihs:api-num (ihs:api-get opts "dy" nil) 0.0))
     (setq new (mapcar '(lambda (p) (list (+ (car p) dx) (+ (cadr p) dy) 0.0)) old)
           movs (mapcar 'list old new)))
    (T (ihs:api-falla "Indique el trazo nuevo: «puntos», «vertices» o «dx»/«dy».")))
  (setq movs (vl-remove-if '(lambda (m) (< (distance (ihs:2d (car m)) (ihs:2d (cadr m))) 1e-8)) movs))
  ;; otras tuberías IHS con un extremo en un punto que se mueve: ((o ini punto-nuevo) ...)
  (if (and cnx movs (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE") (410 . "Model") (-3 ("IHS"))))))
    (progn
      (setq i 0)
      (repeat (sslength ss)
        (setq o (ssname ss i) i (1+ i))
        (if (and (not (eq o e)) (setq od (ihs:getdata o))
                 (or (= (car od) (car d)) (and (member (car od) '("AC" "RAC")) (member (car d) '("AC" "RAC")))))
          (foreach ini '(T nil)
            (foreach m movs
              (if (< (distance (ihs:2d (car m))
                               (ihs:2d (if ini (vlax-curve-getstartpoint o) (vlax-curve-getendpoint o))))
                     tol)
                (setq otras (cons (list o ini (cadr m)) otras)))))))))
  ;; anotaciones de todas las tuberías que cambian (antes de moverlas: las flechas se buscan sobre el trazo)
  (setq an (ihs:api-anot e))
  (foreach x otras (if (not (assoc (car x) oan)) (setq oan (cons (cons (car x) (ihs:api-anot (car x))) oan))))
  (setq etq (ihs:api-sino (ihs:api-get opts "etq" (if (caddr an) T 'FALSE)))
        flu (ihs:api-sino (ihs:api-get opts "flu" (if (cadddr an) T 'FALSE)))
        giro (strcase (ihs:api-txt (ihs:api-get opts "giro" "C"))))
  (ihs:paso "API: mover tubería")
  (ihs:api-anot-borrar an)
  (foreach x oan (ihs:api-anot-borrar (cdr x)))
  (if (> (setq nr (ihs:real-borrar (cons h (mapcar '(lambda (x) (ihs:handle (car x))) oan)))) 0)
    (ihs:api-aviso "Se borró la tubería a grosor real de lo que se movió: vuelva a correr IHSREAL."))
  (if bul (ihs:api-aviso "La tubería tenía dobleces con radio: quedó con esquinas (use giro \"R\" para rehacerlos)."))
  (ihs:api-set-vertices e new)
  (foreach x otras (ihs:mover-extremo (car x) (cadr x) (caddr x)))
  (if (= giro "R")
    (progn
      (setq dat (list (nth 0 d) (nth 1 d) (nth 2 d) (nth 3 d) (nth 4 d) etq flu (ihs:cfg "ETQLON" nil) "R"
                      (member (nth 0 d) '("AC" "RAC")) (nth 5 d) (nth 6 d)))
      (ihs:giros e dat)
      (if (not (entget e))
        (progn (setq e (entlast)) (ihs:api-aviso (strcat "Con los dobleces la tubería quedó con handle " (ihs:handle e) "."))))))
  (ihs:paso "API: nudos")
  (setq n (ihs:nudos e))
  (if (> n 0) (ihs:api-aviso "Se creó una tee sobre una tubería existente."))
  (ihs:paso "API: etiquetas")
  (ihs:auto-etq e etq flu)
  (foreach x oan
    (if (entget (car x)) (ihs:auto-etq (car x) (caddr (cdr x)) (cadddr (cdr x))))
    (setq arr (cons (ihs:handle (car x)) arr)))
  (ihs:paso "API: puntos de revisión")
  (ihs:marcar-nudos)
  (ihs:api-obj
    (list (cons "handle" (ihs:handle e)) (cons "sistema" (nth 0 d)) (cons "diametro" (nth 2 d))
          (cons "largo_m" (ihs:api-r (/ (ihs:largo e) (ihs:u))))
          (cons "puntos" (mapcar 'ihs:api-ptj (if (= (cdr (assoc 0 (entget e))) "LINE")
                                               (list (cdr (assoc 10 (entget e))) (cdr (assoc 11 (entget e))))
                                               (ihs:vertices e))))
          (cons "arrastradas" (if arr (reverse arr) 'VACIO))
          (cons "tees" n))))

;;; ---------------------------------------------------------------------------
;;;  LEER LA ARQUITECTURA (solo lectura): líneas de muros, ejes, etc. en una ventana, para que el MCP
;;;  pueda acomodar las tuberías respecto a los paños. Lee también dentro de bloques y referencias
;;;  externas (capas "XREF|CAPA"), con su inserción, escala y giro.
;;;  (ihs:api-geom opts)
;;;   opts: p1 p2 (esquinas de la ventana, obligatorias), capas (comodín, "*MURO*,*WALL*"; por omisión
;;;         todas menos las de IHS), solo_capas (T: solo cuenta segmentos por capa, sin límite útil), max (3000)
;;;  Devuelve segmentos [x1 y1 x2 y2 "capa"] recortados a los que tocan la ventana. Los arcos van como
;;;  cuerdas. No crea ni cambia nada.
;;; ---------------------------------------------------------------------------
;; transformación afín 2D (a b c d e f): x' = a x + b y + c ; y' = d x + e y + f
(defun ihs:geo-xf (m p)
  (list (+ (* (nth 0 m) (car p)) (* (nth 1 m) (cadr p)) (nth 2 m))
        (+ (* (nth 3 m) (car p)) (* (nth 4 m) (cadr p)) (nth 5 m))))
;; m1 después de m2
(defun ihs:geo-comp (m1 m2 / a b c d e f)
  (setq a (nth 0 m1) b (nth 1 m1) c (nth 2 m1) d (nth 3 m1) e (nth 4 m1) f (nth 5 m1))
  (list (+ (* a (nth 0 m2)) (* b (nth 3 m2))) (+ (* a (nth 1 m2)) (* b (nth 4 m2)))
        (+ (* a (nth 2 m2)) (* b (nth 5 m2)) c)
        (+ (* d (nth 0 m2)) (* e (nth 3 m2))) (+ (* d (nth 1 m2)) (* e (nth 4 m2)))
        (+ (* d (nth 2 m2)) (* e (nth 5 m2)) f)))
;; transformación de una inserción (sin extrusión rara)
(defun ihs:geo-ins (ed / bp ip sx sy r)
  (setq bp (cdr (assoc 10 (tblsearch "BLOCK" (cdr (assoc 2 ed)))))
        ip (cdr (assoc 10 ed)) r (cond ((cdr (assoc 50 ed))) (0.0))
        sx (cond ((cdr (assoc 41 ed))) (1.0)) sy (cond ((cdr (assoc 42 ed))) (1.0)))
  (ihs:geo-comp (list (cos r) (- (sin r)) (car ip) (sin r) (cos r) (cadr ip))
                (list sx 0.0 (- (* sx (car bp))) 0.0 sy (- (* sy (cadr bp))))))
(defun ihs:geo-plano-p (ed)
  (equal (cond ((cdr (assoc 210 ed))) ('(0.0 0.0 1.0))) '(0.0 0.0 1.0) 1e-6))
;; ¿el segmento ab toca la ventana (caja) w = (xmin ymin xmax ymax)?
(defun ihs:geo-en-w (a b w)
  (not (or (< (max (car a) (car b)) (nth 0 w)) (> (min (car a) (car b)) (nth 2 w))
           (< (max (cadr a) (cadr b)) (nth 1 w)) (> (min (cadr a) (cadr b)) (nth 3 w)))))
;; capa visible para el filtro (dentro de un bloque, la capa "0" toma la del bloque)
(defun ihs:geo-capa (ed cpad / c)
  (setq c (cdr (assoc 8 ed)))
  (if (and cpad (= c "0")) cpad c))
(defun ihs:geo-ok-capa (c fil)
  (and (not (wcmatch (strcase c) "IH-*,IS-*,IP-*,IG-*,IHS*,IE-*"))
       (or (not fil) (wcmatch (strcase c) (strcase fil)))))
;; agrega el segmento a la salida global
(defun ihs:geo-seg (a b c / k)
  (if (and (< *ihs-geo-n* *ihs-geo-max*) (ihs:geo-en-w a b *ihs-geo-w*) (ihs:geo-ok-capa c *ihs-geo-fil*)
           (> (distance a b) 1e-6))
    (progn
      (if (setq k (assoc c *ihs-geo-cap*))
        (setq *ihs-geo-cap* (subst (cons c (1+ (cdr k))) k *ihs-geo-cap*))
        (setq *ihs-geo-cap* (cons (cons c 1) *ihs-geo-cap*)))
      (if (not *ihs-geo-solo*)
        (setq *ihs-geo-out* (cons (list (ihs:api-r (car a)) (ihs:api-r (cadr a))
                                        (ihs:api-r (car b)) (ihs:api-r (cadr b)) c)
                                  *ihs-geo-out*)))
      (setq *ihs-geo-n* (1+ *ihs-geo-n*)))
    (if (>= *ihs-geo-n* *ihs-geo-max*) (setq *ihs-geo-trunc* T))))
;; una entidad con la transformación m; cpad = capa del bloque que la contiene; prof = anidamiento
(defun ihs:geo-ent (e m cpad prof / ed typ c pts bn sub a0 a1 r cen n i)
  (setq ed (entget e) typ (cdr (assoc 0 ed)) c (ihs:geo-capa ed cpad))
  (cond
    ((not (ihs:geo-plano-p ed)) nil)
    ((= typ "LINE")
     (ihs:geo-seg (ihs:geo-xf m (cdr (assoc 10 ed))) (ihs:geo-xf m (cdr (assoc 11 ed))) c))
    ((= typ "LWPOLYLINE")
     (setq pts (mapcar '(lambda (g) (ihs:geo-xf m (cdr g))) (vl-remove-if-not '(lambda (g) (= (car g) 10)) ed)))
     (if (= 1 (logand 1 (cdr (assoc 70 ed)))) (setq pts (append pts (list (car pts)))))
     (while (cadr pts) (ihs:geo-seg (car pts) (cadr pts) c) (setq pts (cdr pts))))
    ((= typ "ARC")
     (setq cen (cdr (assoc 10 ed)) r (cdr (assoc 40 ed)) a0 (cdr (assoc 50 ed)) a1 (cdr (assoc 51 ed)))
     (if (< a1 a0) (setq a1 (+ a1 (* 2 pi))))
     (setq n (max 1 (fix (/ (- a1 a0) (/ pi 8)))) i 0)
     (repeat n
       (ihs:geo-seg (ihs:geo-xf m (polar cen (+ a0 (* i (/ (- a1 a0) n))) r))
                    (ihs:geo-xf m (polar cen (+ a0 (* (1+ i) (/ (- a1 a0) n))) r)) c)
       (setq i (1+ i))))
    ((and (= typ "INSERT") (< prof 4)
          (setq bn (cdr (assoc 2 ed))) (not (wcmatch (strcase bn) "IHS*,`*D*"))
          (setq sub (tblobjname "BLOCK" bn)))
     (setq m (ihs:geo-comp m (ihs:geo-ins ed)))
     (while (and (setq sub (entnext sub)) (/= (cdr (assoc 0 (entget sub))) "ENDBLK")
                 (< *ihs-geo-n* *ihs-geo-max*))
       (ihs:geo-ent sub m c (1+ prof))))))

(defun ihs:api-geom (opts / p1 p2 ss i)
  (setq p1 (ihs:api-get opts "p1" nil) p2 (ihs:api-get opts "p2" nil))
  (if (not (and p1 p2)) (ihs:api-falla "Indique la ventana: «p1» y «p2»."))
  (setq p1 (ihs:api-pt p1) p2 (ihs:api-pt p2)
        *ihs-geo-w* (list (min (car p1) (car p2)) (min (cadr p1) (cadr p2))
                          (max (car p1) (car p2)) (max (cadr p1) (cadr p2)))
        *ihs-geo-fil* (if (/= (ihs:api-txt (ihs:api-get opts "capas" "")) "") (ihs:api-txt (ihs:api-get opts "capas" "")))
        *ihs-geo-solo* (ihs:api-sino (ihs:api-get opts "solo_capas" nil))
        *ihs-geo-max* (fix (ihs:api-num (ihs:api-get opts "max" nil) (if *ihs-geo-solo* 200000 3000)))
        *ihs-geo-n* 0 *ihs-geo-out* nil *ihs-geo-cap* nil *ihs-geo-trunc* nil)
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,ARC,INSERT") (410 . "Model"))))
    (progn
      (setq i 0)
      (while (and (< i (sslength ss)) (< *ihs-geo-n* *ihs-geo-max*))
        (ihs:geo-ent (ssname ss i) '(1.0 0.0 0.0 0.0 1.0 0.0) nil 0)
        (setq i (1+ i)))))
  (ihs:api-obj
    (list (cons "segmentos" (cond (*ihs-geo-solo* 'VACIO) ((reverse *ihs-geo-out*)) ('VACIO)))
          (cons "capas" (if *ihs-geo-cap*
                          (ihs:api-obj (vl-sort *ihs-geo-cap* '(lambda (a b) (> (cdr a) (cdr b)))))
                          (ihs:api-obj nil)))
          (cons "total" *ihs-geo-n*)
          (cons "truncado" (if *ihs-geo-trunc* T 'FALSE)))))

;;; ---------------------------------------------------------------------------
;;;  RÓTULO DE GRUPO (como IHSROTULO): elipse atravesada a las tuberías + flecha + texto
;;;  (ihs:api-rotulo p1 p2 p3 opts)
;;;   p1 p2: extremos de la elipse (debe cruzar las tuberías); p3: punto donde va el texto
;;;   opts: quitar_etq (T): borra las etiquetas sueltas de las tuberías que cruza (las que se enciman)
;;;  El gasto (LPS) sale si ya se corrió IHSCALCULAR; al recalcular se actualiza solo.
;;; ---------------------------------------------------------------------------
(defun ihs:api-rotulo (p1 p2 p3 opts / tubos n hs ne ss t1 x)
  (setq p1 (ihs:api-pt p1) p2 (ihs:api-pt p2) p3 (ihs:api-pt p3))
  (setq tubos (ihs:rot-tubos p1 p2))
  (if (not tubos) (ihs:api-falla "La elipse no cruza tuberías IHS: trácela atravesada al grupo."))
  (setq ne 0)
  (if (ihs:api-sino (ihs:api-get opts "quitar_etq" T))
    (foreach e tubos (foreach t1 (ihs:pz-etqs e) (entdel t1) (setq ne (1+ ne)))))
  (ihs:paso "API: rótulo")
  (setq n (ihs:rot-crear p1 p2 p3))
  (setq hs (mapcar 'ihs:handle tubos))
  (ihs:api-obj
    (list (cons "tuberias" hs) (cons "texto" (ihs:rot-texto tubos)) (cons "etiquetas_borradas" ne)
          (cons "con_gasto" (if (vl-some 'ihs:q-get tubos) T 'FALSE)))))

;; rótulos existentes (para no duplicar): handle del texto, extremos de la elipse, punto del texto, texto
(defun ihs:api-rotulos (opts / ss i t1 x pts r)
  (if (setq ss (ssget "_X" '((0 . "MTEXT") (-3 ("IHS_ROT")))))
    (repeat (setq i (sslength ss))
      (setq t1 (ssname ss (setq i (1- i)))
            x (cdr (assoc "IHS_ROT" (cdr (assoc -3 (entget t1 '("IHS_ROT"))))))
            pts (mapcar 'cdr (vl-remove-if-not '(lambda (y) (= (car y) 1010)) x)))
      (setq r (cons (ihs:api-obj (list (cons "handle" (ihs:handle t1))
                                       (cons "p1" (ihs:api-ptj (car pts))) (cons "p2" (ihs:api-ptj (cadr pts)))
                                       (cons "texto_en" (ihs:api-ptj (cdr (assoc 10 (entget t1)))))
                                       (cons "texto" (cdr (assoc 1 (entget t1))))))
                    r))))
  (if r r 'VACIO))

;; borra un rótulo completo (texto, elipse, línea y punta de la flecha) por el handle de su texto
(defun ihs:api-borrar-rotulo (handles / n t1 x ln lay pb pts q ss i o)
  (setq n 0)
  (foreach h (if (listp handles) handles (list handles))
    (if (and (= (type h) 'STR) (setq t1 (ihs:de-handle h))
             (setq x (cdr (assoc "IHS_ROT" (cdr (assoc -3 (entget t1 '("IHS_ROT"))))))))
      (progn
        (setq lay (cdr (assoc 8 (entget t1)))
              pts (mapcar 'cdr (vl-remove-if-not '(lambda (y) (= (car y) 1010)) x))
              ln (ihs:de-handle (cdr (last (vl-remove-if-not '(lambda (y) (= (car y) 1005)) x)))))
        ;; la punta no guarda handle: polilínea que arranca donde acaba la línea, o bloque en la punta
        (if ln
          (progn
            (setq pb (vlax-curve-getendpoint ln))
            (setq q (if (< (distance (ihs:2d pb) (ihs:2d (car pts))) (distance (ihs:2d pb) (ihs:2d (cadr pts))))
                      (car pts) (cadr pts)))
            (if (setq ss (ssget "_X" (list '(0 . "LWPOLYLINE,INSERT") (cons 8 lay))))
              (repeat (setq i (sslength ss))
                (setq o (ssname ss (setq i (1- i))))
                (if (and (not (eq o ln))
                         (or (and (= (cdr (assoc 0 (entget o))) "LWPOLYLINE")
                                  (< (distance (ihs:2d (vlax-curve-getstartpoint o)) (ihs:2d pb)) 1e-6))
                             (and (= (cdr (assoc 0 (entget o))) "INSERT")
                                  (< (distance (ihs:2d (cdr (assoc 10 (entget o)))) (ihs:2d q)) 1e-6))))
                  (entdel o))))))
        (foreach g x (if (= (car g) 1005) (ihs:borra-handle (cdr g))))
        (entdel t1) (setq n (1+ n)))
      (ihs:api-aviso (strcat (ihs:api-txt h) " no es un rótulo IHS."))))
  (ihs:api-obj (list (cons "borrados" n))))

;;; ---------------------------------------------------------------------------
;;;  RÓTULOS DE EQUIPO: MText que el cálculo pone junto a bombas y calentadores (ligado con ROT en IHS_BOM)
;;;  (ihs:api-equipos opts)        lista símbolos con rótulo y rótulos de equipo (huérfano = ningún símbolo lo usa)
;;;  (ihs:api-equipo handle opts)  opts: adoptar (handle de un MText huérfano: pasa a ser el rótulo del símbolo
;;;                                y el que tenía se borra), punto ((x y) mueve el rótulo), borrar (handles de
;;;                                rótulos huérfanos que se borran)
;;; ---------------------------------------------------------------------------
;; símbolos con IHS_BOM: ((ename . ename-del-rotulo-o-nil) ...)
(defun ihs:api-eq-simbolos (/ ss i e r)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (-3 ("IHS_BOM")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (setq r (cons (cons e (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil))) r))))
  r)
;; ¿MText de equipo? (capa de IHS, sin IHS_ROT, texto de bomba o calentador)
(defun ihs:api-eq-mtext-p (m / d)
  (and m (setq d (entget m '("IHS_ROT")))
       (= (cdr (assoc 0 d)) "MTEXT")
       (not (assoc -3 d))
       (wcmatch (strcase (cdr (assoc 8 d))) "IH-*,IS-*,IP-*,IG-*")
       (wcmatch (strcase (cdr (assoc 1 d))) "BOMBA*,2 BOMBAS*,CALENTADOR*,ESTACION*")))
(defun ihs:api-eq-ligados (sim / r)
  (foreach x sim (if (cdr x) (setq r (cons (cdr x) r))))
  r)
(defun ihs:api-equipos (opts / sim lig ss i m r1 r2)
  (setq sim (ihs:api-eq-simbolos) lig (ihs:api-eq-ligados sim))
  (foreach x sim
    (setq r1 (cons (ihs:api-obj (list (cons "handle" (ihs:handle (car x)))
                                      (cons "nombre" (cdr (assoc 2 (entget (car x)))))
                                      (cons "pt" (ihs:api-ptj (cdr (assoc 10 (entget (car x))))))
                                      (cons "rotulo" (if (cdr x) (ihs:handle (cdr x)) 'FALSE))))
                   r1)))
  (if (setq ss (ssget "_X" '((0 . "MTEXT"))))
    (repeat (setq i (sslength ss))
      (setq m (ssname ss (setq i (1- i))))
      (if (ihs:api-eq-mtext-p m)
        (setq r2 (cons (ihs:api-obj (list (cons "handle" (ihs:handle m))
                                          (cons "pt" (ihs:api-ptj (cdr (assoc 10 (entget m)))))
                                          (cons "texto" (cdr (assoc 1 (entget m))))
                                          (cons "huerfano" (if (member m lig) 'FALSE T))))
                       r2)))))
  (ihs:api-obj (list (cons "simbolos" (if r1 r1 'VACIO)) (cons "rotulos" (if r2 r2 'VACIO)))))
(defun ihs:api-equipo (h opts / e b m nv lig p d n)
  (if (not (and (= (type h) 'STR) (setq e (ihs:de-handle h)) (ihs:bom-get e)))
    (ihs:api-falla (strcat (ihs:api-txt h) " no es un símbolo de equipo IHS (bomba o calentador).")))
  (setq lig (ihs:api-eq-ligados (ihs:api-eq-simbolos)) n 0)
  ;; adoptar un rótulo huérfano
  (if (setq nv (ihs:api-get opts "adoptar" nil))
    (progn
      (setq nv (ihs:de-handle nv))
      (if (not (ihs:api-eq-mtext-p nv)) (ihs:api-falla "«adoptar» no es un rótulo de equipo (MText de bomba o calentador)."))
      (if (and (member nv lig) (not (eq nv (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))))
        (ihs:api-falla "«adoptar»: ese rótulo ya es de otro símbolo."))
      (setq b (ihs:bom-get e) m (ihs:de-handle (ihs:bom-val b "ROT" nil)))
      (if (and m (not (eq m nv)) (entget m)) (progn (ihs:capa-desbloquear (cdr (assoc 8 (entget m)))) (entdel m)))
      (ihs:bom-put e (ihs:bom-cambiar b "ROT" (ihs:handle nv)))
      (setq lig (ihs:api-eq-ligados (ihs:api-eq-simbolos)))))
  ;; mover el rótulo
  (setq m (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))
  (if (setq p (ihs:api-get opts "punto" nil))
    (if (and m (entget m))
      (progn
        (setq p (ihs:api-pt p) d (entget m))
        (ihs:capa-desbloquear (cdr (assoc 8 d)))
        (entmod (subst (cons 10 (list (car p) (cadr p) (caddr (cdr (assoc 10 d))))) (assoc 10 d) d)))
      (ihs:api-aviso "El símbolo todavía no tiene rótulo: corra el cálculo primero.")))
  ;; borrar huérfanos
  (foreach x (ihs:api-get opts "borrar" nil)
    (setq nv (ihs:de-handle x))
    (cond ((not (ihs:api-eq-mtext-p nv)) (ihs:api-aviso (strcat (ihs:api-txt x) " no es un rótulo de equipo: no se borró.")))
          ((member nv lig) (ihs:api-aviso (strcat (ihs:api-txt x) " es el rótulo de un símbolo: no se borró.")))
          (T (ihs:capa-desbloquear (cdr (assoc 8 (entget nv)))) (entdel nv) (setq n (1+ n)))))
  (setq m (ihs:de-handle (ihs:bom-val (ihs:bom-get e) "ROT" nil)))
  (ihs:api-obj (list (cons "simbolo" h)
                     (cons "rotulo" (if m (ihs:handle m) 'FALSE))
                     (cons "pt" (if m (ihs:api-ptj (cdr (assoc 10 (entget m)))) 'FALSE))
                     (cons "borrados" n))))


;; quita etiquetas y/o flechas de tuberías (como IHSQUITAR). opts: etq (T), flu (nil)
(defun ihs:api-quitar (handles opts / e n m)
  (setq n 0 m 0)
  (foreach h (if (listp handles) handles (list handles))
    (if (and (setq e (ihs:de-handle h)) (ihs:getdata e))
      (progn
        (if (ihs:api-sino (ihs:api-get opts "etq" T)) (foreach x (ihs:pz-etqs e) (entdel x) (setq n (1+ n))))
        (if (ihs:api-sino (ihs:api-get opts "flu" nil)) (foreach x (ihs:flechas-de e) (entdel x) (setq m (1+ m)))))
      (ihs:api-aviso (strcat (ihs:api-txt h) " no es una tubería IHS."))))
  (ihs:api-obj (list (cons "etiquetas" n) (cons "flechas" m))))

;;; ---------------------------------------------------------------------------
;;;  DATOS DE UNA TUBERÍA YA DIBUJADA (sin moverla ni borrarla)
;;;  (ihs:api-tub-datos handle opts)
;;;   opts: pend (%), o ni y nf (niveles de inicio y final en m: pend = (ni - nf) / largo · 100),
;;;         dia (mm), mat, fijo (T/NO), tramo, clave
;;;  Rehace las etiquetas y flechas que tenía. Avisa si la pendiente queda abajo de 1 % en drenaje.
;;; ---------------------------------------------------------------------------
(defun ihs:api-tub-datos (h opts / e d sis fam mat dia pend via tp cl largo ni nf an etq flu f)
  (setq e (ihs:api-ent h) d (ihs:getdata e))
  (if (not d) (ihs:api-falla (strcat h " no es una tubería IHS.")))
  (setq sis (nth 0 d) fam (ihs:sis-fam sis)
        mat (if (ihs:api-get opts "mat" nil) (ihs:api-mat fam (ihs:api-get opts "mat" nil)) (nth 1 d))
        dia (if (ihs:api-get opts "dia" nil) (ihs:api-txt (ihs:api-get opts "dia" nil)) (nth 2 d))
        via (nth 4 d)
        tp (strcase (ihs:api-txt (ihs:api-get opts "tramo" (nth 5 d))))
        cl (strcase (ihs:api-txt (ihs:api-get opts "clave" (nth 6 d))))
        largo (/ (ihs:largo e) (ihs:u))
        ni (ihs:api-num (ihs:api-get opts "ni" nil) nil)
        nf (ihs:api-num (ihs:api-get opts "nf" nil) nil))
  (if (not (member dia (ihs:diams fam)))
    (ihs:api-falla (strcat "Ø " dia " mm no es comercial para " fam ". Opciones: " (ihs:join (ihs:diams fam) " "))))
  (if (not (member tp (ihs:tramos-de sis)))
    (ihs:api-falla (strcat "Tipo de tramo «" tp "» no va en " sis ". Opciones: " (ihs:join (ihs:tramos-de sis) " "))))
  (cond
    ((and ni nf)
     (if (not (ihs:grav-p sis)) (ihs:api-falla "«ni»/«nf» solo aplican en drenaje (gravedad)."))
     (if (<= largo 0) (ihs:api-falla "La tubería no tiene largo."))
     (setq pend (* 100.0 (/ (- ni nf) largo)))
     (if (<= pend 0) (ihs:api-falla "El nivel final debe quedar abajo del inicial (la tubería va en el sentido del flujo).")))
    ((or ni nf) (ihs:api-falla "Dé los dos niveles: «ni» (inicio) y «nf» (final)."))
    ((ihs:api-get opts "pend" nil)
     (if (not (ihs:grav-p sis)) (ihs:api-falla "La pendiente solo aplica en drenaje (gravedad)."))
     (setq pend (ihs:api-num (ihs:api-get opts "pend" nil) (nth 3 d))))
    (T (setq pend (nth 3 d))))
  (setq pend (/ (fix (+ (* pend 100.0) 0.5)) 100.0))       ; 2 decimales
  (if (and (ihs:grav-p sis) (/= sis "VEN") (< pend 1.0))
    (ihs:api-aviso (strcat "Pendiente " (rtos pend 2 2) " % menor que 1 %: revise velocidad de autolimpieza.")))
  (setq an (ihs:api-anot e)
        etq (if (caddr an) T nil) flu (if (cadddr an) T nil))
  (ihs:capa-desbloquear (cdr (assoc 8 (entget e))))
  (ihs:paso "API: datos de tubería")
  (ihs:api-anot-borrar an)
  (ihs:setdata7 e sis mat dia pend via tp (if (member tp '("DIS" "RAM")) cl ""))
  (if (setq f (ihs:api-get opts "fijo" nil)) (ihs:fijo-put e (ihs:api-sino f)))
  (ihs:auto-etq e etq flu)
  (if (> (ihs:real-borrar (list (ihs:handle e))) 0)
    (ihs:api-aviso "Se borró la tubería a grosor real: vuelva a correr IHSREAL."))
  (ihs:api-obj
    (append
      (list (cons "handle" (ihs:handle e)) (cons "sistema" sis) (cons "material" mat) (cons "diametro" dia)
            (cons "pendiente" pend) (cons "pendiente_anterior" (nth 3 d)) (cons "largo_m" (ihs:api-r largo))
            (cons "tramo" tp) (cons "fijo" (if (ihs:fijo-p e) T 'FALSE)))
      (if (and ni nf) (list (cons "ni" ni) (cons "nf" nf) (cons "desnivel_m" (ihs:api-r (- ni nf))))))))

;;; ---------------------------------------------------------------------------
;;;  MODIFICAR UN REGISTRO YA INSERTADO (conserva handle, punto, giro y número)
;;;  (ihs:api-reg-mod handle opts)
;;;   opts: nt, na (m), med ("50x70"), tipo (C ciego | K coladera)
;;;         limpiar (T): borra las otras etiquetas sueltas con el mismo número a menos de 3 m
;;;  Rehace la etiqueta del registro (la más cercana que empieza con su número) en el mismo lugar.
;;; ---------------------------------------------------------------------------
;; etiquetas MTEXT de la capa lay que empiezan con «R-n\P», ordenadas por distancia a p: ((dist ent) ...)
(defun ihs:api-reg-etqs (num lay p / ss i t1 s r)
  (if (setq ss (ssget "_X" (list '(0 . "MTEXT") '(410 . "Model") (cons 8 lay))))
    (repeat (setq i (sslength ss))
      (setq t1 (ssname ss (setq i (1- i))) s (cdr (assoc 1 (entget t1))))
      (if (= (substr s 1 (+ 2 (strlen num))) (strcat num "\\P"))
        (setq r (cons (list (distance (list (car p) (cadr p)) (list (car (cdr (assoc 10 (entget t1)))) (cadr (cdr (assoc 10 (entget t1)))))) t1) r)))))
  (vl-sort r '(lambda (a b) (< (car a) (car b)))))
(defun ihs:api-reg-mod (h opts / e ed x num nt0 na0 med0 tp0 nt na med tp prof nm lay p etqs lbl n2 q)
  (setq e (ihs:api-ent h) ed (entget e '("IHS_REG"))
        x (cdr (assoc "IHS_REG" (cdr (assoc -3 ed)))))
  (if (not (and (= (cdr (assoc 0 ed)) "INSERT") x))
    (ihs:api-falla (strcat "El handle " (ihs:api-txt h) " no es un registro IHS.")))
  (setq num (cdr (nth 0 x)) nt0 (cdr (nth 1 x)) na0 (cdr (nth 2 x)) med0 (cdr (nth 3 x))
        tp0 (ihs:reg-tipo (cdr (assoc 2 ed))) lay (cdr (assoc 8 ed)) p (cdr (assoc 10 ed)))
  (setq nt (ihs:api-num (ihs:api-get opts "nt" nil) nt0)
        na (ihs:api-num (ihs:api-get opts "na" nil) na0)
        tp (strcase (ihs:api-txt (ihs:api-get opts "tipo" tp0)))
        tp (if (wcmatch tp "K*,COL*") "K" "C")
        prof (- nt na))
  (if (<= prof 0) (ihs:api-falla "El nivel de arrastre N.A. debe quedar abajo del nivel de tapa N.T."))
  (setq med (cond ((ihs:api-get opts "med" nil)
                   (cond ((ihs:reg-medtxt (ihs:api-txt (ihs:api-get opts "med" nil))))
                         (T (ihs:api-falla "Medida no entendida: use «50x70» (cm)."))))
                  (T med0)))
  (if (> prof 1.8)
    (ihs:api-aviso (strcat "Profundidad " (rtos prof 2 2) " m > 1.80 m: se recomienda POZO DE VISITA.")))
  (if (and (not (ihs:api-get opts "med" nil))
           (/= med (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80"))))
    (ihs:api-aviso (strcat num ": con " (rtos prof 2 2) " m de profundidad la medida sugerida es "
                           (cond ((<= prof 1.0) "40X60") ((<= prof 1.5) "50X70") (T "60X80"))
                           "; se conserva " med " (use «med» para cambiarla).")))
  (ihs:capa-desbloquear lay)
  ;; bloque nuevo si cambia la medida o el tipo
  (setq nm (strcat "IHS_REG" med "_" tp))
  (if (/= (strcase nm) (strcase (cdr (assoc 2 ed))))
    (progn (ihs:defblk nm)
           (setq ed (entget e))
           (entmod (subst (cons 2 nm) (assoc 2 ed) ed))))
  (entmod (append (entget e) (list (list -3 (list "IHS_REG" (cons 1000 num) (cons 1040 nt) (cons 1040 na) (cons 1000 med))))))
  (entupd e)
  ;; etiqueta
  (setq lbl (strcat num "\\P" (ihs:reg-medm med) " (interior)" (if (= tp "K") " c/coladera" "")
                    "\\PN.T. " (ihs:nivstr nt) "\\PN.A. " (ihs:nivstr na))
        etqs (ihs:api-reg-etqs num lay p) n2 0)
  (if etqs
    (progn
      (setq q (entget (cadr (car etqs))))
      (entmod (subst (cons 1 lbl) (assoc 1 q) q))
      (if (ihs:api-sino (ihs:api-get opts "limpiar" nil))
        (foreach d (cdr etqs)
          (if (< (car d) (* 3.0 (ihs:u))) (progn (entdel (cadr d)) (setq n2 (1+ n2)))))))
    (progn
      (ihs:mtxt (polar p 0.0 (* 0.6 (ihs:u))) (* 0.9 (ihs:txh)) 0.0 lbl lay)
      (ihs:api-aviso (strcat num ": no se encontró su etiqueta; se puso una nueva junto al registro."))))
  (if (and (cdr etqs) (= n2 0))
    (ihs:api-aviso (strcat num ": hay " (itoa (1- (length etqs))) " etiqueta(s) más con el mismo número; use «limpiar» para borrar las que estén a menos de 3 m.")))
  (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "num" num) (cons "medida" med) (cons "tipo" tp)
                     (cons "nt" nt) (cons "na" na) (cons "prof" (ihs:api-r prof))
                     (cons "nt_anterior" nt0) (cons "na_anterior" na0)
                     (cons "etiqueta" (if etqs (ihs:handle (cadr (car etqs)))))
                     (cons "etiquetas_borradas" n2))))

;;; ---------------------------------------------------------------------------
;;;  POLILÍNEAS DEL DIBUJO (solo lectura): áreas tributarias, zonas, paños
;;;  (ihs:api-polis opts)
;;;   opts: capas (comodín, "*" por omisión), p1 p2 (ventana, opcional), cerradas (T por omisión: solo
;;;         cerradas), vertices (T por omisión), max (500)
;;;  Solo LWPOLYLINE y POLYLINE 2D del espacio modelo del dibujo (no dentro de xrefs ni bloques) y no las
;;;  tuberías IHS. Área con vlax-curve (arcos incluidos), sin el modelador 3D.
;;;  Vértices [x y bulge] en el SCU universal (polilíneas con normal 0,0,1).
;;; ---------------------------------------------------------------------------
;; ((x y bulge) ...) de una LWPOLYLINE o POLYLINE 2D
(defun ihs:api-poli-vs (e / ed r v)
  (setq ed (entget e))
  (if (= (cdr (assoc 0 ed)) "LWPOLYLINE")
    (foreach x ed
      (cond ((= (car x) 10) (setq r (cons (list (cadr x) (caddr x) 0.0) r)))
            ((and (= (car x) 42) r) (setq r (cons (list (car (car r)) (cadr (car r)) (cdr x)) (cdr r))))))
    (progn
      (setq v (entnext e))
      (while (and v (= (cdr (assoc 0 (setq ed (entget v)))) "VERTEX"))
        (if (= 0 (logand 16 (cdr (assoc 70 ed))))      ; sin los vértices de control de spline
          (setq r (cons (list (cadr (assoc 10 ed)) (caddr (assoc 10 ed)) (cond ((cdr (assoc 42 ed))) (0.0))) r)))
        (setq v (entnext v)))))
  (reverse r))
;; ¿cerrada? por la marca o porque el último vértice cae en el primero
(defun ihs:api-poli-cerrada (e vs)
  (or (= 1 (logand 1 (cdr (assoc 70 (entget e)))))
      (and (> (length vs) 2)
           (equal (list (car (car vs)) (cadr (car vs))) (list (car (last vs)) (cadr (last vs))) 1e-6))))
;; contorno como lista de puntos (x y), con cada arco partido en 8 tramos
(defun ihs:api-poli-pts (e vs cer / n i k r p)
  (setq n (length vs) i 0)
  (foreach v vs
    (setq r (cons (list (car v) (cadr v)) r))
    (if (and (/= (caddr v) 0.0) (or (< (1+ i) n) cer))
      (progn
        (setq k 1)
        (repeat 7
          (if (setq p (vlax-curve-getPointAtParam e (+ i (/ k 8.0))))
            (setq r (cons (list (car p) (cadr p)) r)))
          (setq k (1+ k)))))
    (setq i (1+ i)))
  (reverse r))
;; punto dentro de un contorno (rayo horizontal); en la orilla puede quedar de cualquier lado
(defun ihs:api-dentro (p pts / x y c b)
  (setq x (car p) y (cadr p) b (last pts))
  (foreach a pts
    (if (and (/= (if (> (cadr a) y) 1 0) (if (> (cadr b) y) 1 0))
             (< x (+ (car a) (/ (* (- (car b) (car a)) (- y (cadr a))) (- (cadr b) (cadr a))))))
      (setq c (not c)))
    (setq b a))
  c)
;; centroide del contorno (fórmula del área de Gauss); si el área es nula, promedio de los puntos
(defun ihs:api-centro (pts / a cx cy b k)
  (setq a 0.0 cx 0.0 cy 0.0 b (last pts))
  (foreach p pts
    (setq k (- (* (car b) (cadr p)) (* (car p) (cadr b)))
          a (+ a k) cx (+ cx (* (+ (car b) (car p)) k)) cy (+ cy (* (+ (cadr b) (cadr p)) k)) b p))
  (if (> (abs a) 1e-12)
    (list (/ cx (* 3.0 a)) (/ cy (* 3.0 a)))
    (list (/ (apply '+ (mapcar 'car pts)) (length pts)) (/ (apply '+ (mapcar 'cadr pts)) (length pts)))))
;; datos de una polilínea: (e capa cerrada area_m2 perimetro_m contorno vertices caja)
(defun ihs:api-poli-dat (e / vs cer pts u)
  (setq vs (ihs:api-poli-vs e) cer (ihs:api-poli-cerrada e vs) u (ihs:u))
  (setq pts (ihs:api-poli-pts e vs cer))
  (list e (cdr (assoc 8 (entget e))) cer
        (if (and cer (> (length vs) 2)) (/ (abs (vlax-curve-getArea e)) (* u u)))
        (/ (vlax-curve-getDistAtParam e (vlax-curve-getEndParam e)) u)
        pts vs
        (list (apply 'min (mapcar 'car pts)) (apply 'min (mapcar 'cadr pts))
              (apply 'max (mapcar 'car pts)) (apply 'max (mapcar 'cadr pts)))))
;; polilíneas que cumplen el filtro: lista de ihs:api-poli-dat
(defun ihs:api-poli-lista (capas w solo-cer mx / ss i e ed d r n)
  (setq n 0)
  (if (setq ss (ssget "_X" (list '(0 . "LWPOLYLINE,POLYLINE") '(410 . "Model") (cons 8 capas))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) ed (entget e))
      (if (and (< n mx) (not (ihs:getdata e))                       ; las tuberías IHS no cuentan
               (= 0 (logand (+ 8 16 64) (cdr (assoc 70 ed)))))      ; ni 3D, mallas ni caras
        (progn
          (setq d (ihs:api-poli-dat e))
          (if (and (or (not solo-cer) (nth 2 d))
                   (or (not w) (and (<= (car (nth 7 d)) (caddr w)) (>= (caddr (nth 7 d)) (car w))
                                    (<= (cadr (nth 7 d)) (cadddr w)) (>= (cadddr (nth 7 d)) (cadr w)))))
            (setq r (cons d r) n (1+ n)))))))
  r)
(defun ihs:api-polis (opts / p1 p2 w l vs)
  (setq p1 (ihs:api-get opts "p1" nil) p2 (ihs:api-get opts "p2" nil)
        vs (ihs:api-sino (ihs:api-get opts "vertices" T)))
  (if (and p1 p2)
    (setq p1 (ihs:api-pt p1) p2 (ihs:api-pt p2)
          w (list (min (car p1) (car p2)) (min (cadr p1) (cadr p2)) (max (car p1) (car p2)) (max (cadr p1) (cadr p2)))))
  (setq l (ihs:api-poli-lista (ihs:api-txt (ihs:api-get opts "capas" "*")) w
                              (ihs:api-sino (ihs:api-get opts "cerradas" T))
                              (fix (ihs:api-num (ihs:api-get opts "max" nil) 500.0))))
  (if (not l) (ihs:api-aviso "No hay polilíneas que cumplan el filtro (capa, ventana, cerradas)."))
  (if l
    (mapcar '(lambda (d)
               (ihs:api-obj
                 (append
                   (list (cons "handle" (ihs:handle (nth 0 d))) (cons "capa" (nth 1 d))
                         (cons "cerrada" (if (nth 2 d) T 'FALSE))
                         (cons "area_m2" (if (nth 3 d) (ihs:api-r (nth 3 d))))
                         (cons "perimetro_m" (ihs:api-r (nth 4 d)))
                         (cons "centro" (ihs:api-ptj (ihs:api-centro (nth 5 d))))
                         (cons "caja" (list (ihs:api-ptj (nth 7 d)) (ihs:api-ptj (cddr (nth 7 d))))))
                   (if vs (list (cons "vertices" (mapcar '(lambda (v) (list (ihs:api-r (car v)) (ihs:api-r (cadr v))
                                                                            (ihs:api-r (caddr v))))
                                                         (nth 6 d))))))))
            (reverse l))
    'VACIO))

;;; ---------------------------------------------------------------------------
;;;  MODIFICAR UN SÍMBOLO IHS YA INSERTADO (conserva handle, punto y conexiones)
;;;  (ihs:api-simb-mod handle opts)
;;;   opts: area (m2, solo IHS_COLPL o IHS_REJILLA), atts (("TAG" . "valor") ...)
;;; ---------------------------------------------------------------------------
(defun ihs:api-simb-mod (h opts / e nm a ua ant)
  (setq e (ihs:api-ent h) nm (if (= (cdr (assoc 0 (entget e))) "INSERT") (ihs:blk-ihs e)))
  (if (not (and nm (wcmatch (strcase nm) "IHS_*") (ihs:simb nm)))
    (ihs:api-falla (strcat "El handle " (ihs:api-txt h) " no es un símbolo IHS.")))
  (setq a (ihs:api-get opts "area" nil) ua (ihs:api-get opts "atts" nil) ant (ihs:area-get e))
  (if (not (or a ua)) (ihs:api-falla "Indique «area» o «atts»."))
  (ihs:capa-desbloquear (cdr (assoc 8 (entget e))))
  (if ua
    (progn
      (setq ua (mapcar '(lambda (x) (cons (strcase (ihs:api-txt (car x))) (ihs:api-txt (cdr x)))) ua))
      (foreach x ua
        (if (not (assoc (car x) (ihs:getatts e)))
          (ihs:api-aviso (strcat nm " no tiene el atributo " (car x) "."))))
      (ihs:setatts e ua)))
  (if a
    (cond ((not (member nm *ihs-captan*)) (ihs:api-falla "«area» solo aplica a la coladera pluvial IHS_COLPL o a la rejilla IHS_REJILLA."))
          ((<= (setq a (ihs:api-num a 0.0)) 0.0) (ihs:api-falla "«area» debe ser mayor que cero (m2)."))
          (T (ihs:area-put e a))))
  (ihs:api-obj
    (append (list (cons "handle" (ihs:handle e)) (cons "nombre" nm)
                  (cons "atributos" (ihs:api-obj (ihs:getatts e))))
            (if (member nm *ihs-captan*)
              (list (cons "area_anterior_m2" (if ant (ihs:api-r ant)))
                    (cons "area_m2" (if (ihs:area-get e) (ihs:api-r (ihs:area-get e)))))))))

;;; ---------------------------------------------------------------------------
;;;  ÁREAS TRIBUTARIAS DE COLADERAS PLUVIALES
;;;  (ihs:api-areas-trib opts)
;;;   Una polilínea cerrada por coladera en la capa «capa» (IP-AREA-TRIB), con la IHS_COLPL o IHS_REJILLA dentro
;;;   (por su punto de inserción). A cada coladera le toca el área del polígono que la contiene.
;;;   No se asigna si el polígono tiene 0 o varias coladeras, ni si la coladera cae en dos polígonos.
;;;   opts: capa ("IP-AREA-TRIB"), aplicar (T escribe las áreas; por omisión solo informa),
;;;         intensidad (mm/h) y c (0.95): con intensidad se agrega Q = c·I·A/3600 en l/s
;;; ---------------------------------------------------------------------------
(defun ihs:api-areas-trib (opts / capa apl inten cc polis cols ss i e pr pc r1 r2 n x a ant)
  (setq capa (ihs:api-txt (ihs:api-get opts "capa" "IP-AREA-TRIB"))
        apl (ihs:api-sino (ihs:api-get opts "aplicar" nil))
        inten (ihs:api-num (ihs:api-get opts "intensidad" nil) nil)
        cc (ihs:api-num (ihs:api-get opts "c" nil) 0.95)
        n 0)
  (setq polis (reverse (ihs:api-poli-lista capa nil T 100000)))
  (if (not polis)
    (ihs:api-falla (strcat "No hay polilíneas cerradas en la capa «" capa "» del espacio modelo.")))
  ;; coladeras: (e punto)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (member (ihs:blk-ihs e) *ihs-captan*)
        (setq cols (cons (list e (cdr (assoc 10 (entget e)))) cols)))))
  (if (not cols) (ihs:api-falla "No hay coladeras pluviales IHS_COLPL ni rejillas IHS_REJILLA en el dibujo."))
  ;; qué coladeras hay en cada polígono
  (setq pc (mapcar '(lambda (d) (cons d (vl-remove-if-not '(lambda (c) (ihs:api-dentro (cadr c) (nth 5 d))) cols)))
                   polis))
  ;; polígonos
  (foreach x pc
    (setq r1 (cons (ihs:api-obj
                     (list (cons "handle" (ihs:handle (nth 0 (car x)))) (cons "area_m2" (ihs:api-r (nth 3 (car x))))
                           (cons "centro" (ihs:api-ptj (ihs:api-centro (nth 5 (car x)))))
                           (cons "coladeras" (if (cdr x) (mapcar '(lambda (c) (ihs:handle (car c))) (cdr x)) 'VACIO))
                           (cons "estado" (cond ((not (cdr x)) "sin coladera")
                                                ((cddr x) "varias coladeras: divida el polígono")
                                                ("ok")))))
                   r1))
    (cond ((not (cdr x))
           (ihs:api-aviso (strcat "Polígono " (ihs:handle (nth 0 (car x))) " (" (rtos (nth 3 (car x)) 2 2)
                                  " m2) sin coladera dentro.")))
          ((cddr x)
           (ihs:api-aviso (strcat "Polígono " (ihs:handle (nth 0 (car x))) " con " (itoa (length (cdr x)))
                                  " coladeras: no se asigna, divídalo.")))))
  ;; coladeras
  (foreach c cols
    (setq pr (vl-remove-if-not '(lambda (x) (member c (cdr x))) pc)
          a (if (and (= (length pr) 1) (= (length (cdar pr)) 1)) (nth 3 (car (car pr))))
          ant (ihs:area-get (car c)))
    (if (and a apl) (progn (ihs:capa-desbloquear (cdr (assoc 8 (entget (car c))))) (ihs:area-put (car c) a) (setq n (1+ n))))
    (cond ((not pr) (ihs:api-aviso (strcat "Coladera " (ihs:handle (car c)) " fuera de todo polígono.")))
          ((cdr pr) (ihs:api-aviso (strcat "Coladera " (ihs:handle (car c)) " dentro de " (itoa (length pr))
                                           " polígonos encimados: no se asigna."))))
    (setq r2 (cons (ihs:api-obj
                     (append
                       (list (cons "handle" (ihs:handle (car c))) (cons "pt" (ihs:api-ptj (cadr c)))
                             (cons "poligonos" (if pr (mapcar '(lambda (x) (ihs:handle (nth 0 (car x)))) pr) 'VACIO))
                             (cons "area_anterior_m2" (if ant (ihs:api-r ant)))
                             (cons "area_tributaria_m2" (if a (ihs:api-r a)))
                             (cons "asignada" (if (and a apl) T 'FALSE)))
                       (if (and a inten) (list (cons "q_lps" (ihs:api-r (/ (* cc inten a) 3600.0)))))))
                   r2)))
  (ihs:api-obj
    (append
      (list (cons "capa" capa) (cons "poligonos" (reverse r1)) (cons "coladeras" (reverse r2))
            (cons "asignadas" n) (cons "aplicar" (if apl T 'FALSE)))
      (if inten (list (cons "intensidad_mm_h" inten) (cons "c" cc))))))

;;; ---------------------------------------------------------------------------
;;;  INFO: lo que hay de IHS en el espacio modelo
;;;  opts: puntos (T = vértices de cada tubería), sistema ("AF"...) para filtrar
;;; ---------------------------------------------------------------------------
(defun ihs:api-info (opts / ss i e d tubs sals sims regs pts fil x a nm ed)
  (setq pts (ihs:api-sino (ihs:api-get opts "puntos" nil))
        fil (strcase (ihs:api-txt (ihs:api-get opts "sistema" ""))))
  (if (setq ss (ssget "_X" '((0 . "LINE,LWPOLYLINE,POLYLINE,ARC") (410 . "Model") (-3 ("IHS")))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) d (ihs:getdata e))
      (if (and d (or (= fil "") (= fil (car d))))
        (setq tubs (cons (ihs:api-obj
                           (append
                             (list (cons "handle" (ihs:handle e)) (cons "sistema" (nth 0 d)) (cons "material" (nth 1 d))
                                   (cons "diametro" (nth 2 d)) (cons "pendiente" (nth 3 d)) (cons "via" (nth 4 d))
                                   (cons "tramo" (nth 5 d)) (cons "clave" (nth 6 d))
                                   (cons "fijo" (if (ihs:fijo-p e) T 'FALSE))
                                   (cons "largo_m" (ihs:api-r (/ (ihs:largo e) (ihs:u))))
                                   (cons "ini" (ihs:api-ptj (vlax-curve-getstartpoint e)))
                                   (cons "fin" (ihs:api-ptj (vlax-curve-getendpoint e))))
                             (if (and pts (= (cdr (assoc 0 (entget e))) "LWPOLYLINE"))
                               (list (cons "puntos" (mapcar '(lambda (p) (ihs:api-ptj (cdr p)))
                                                            (vl-remove-if-not '(lambda (p) (= (car p) 10)) (entget e))))))))
                         tubs)))))
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))) ed (entget e) nm (ihs:blk-ihs e))
      (cond
        ((setq x (cdr (assoc "IHS_REG" (cdr (assoc -3 (entget e '("IHS_REG")))))))
         (setq regs (cons (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "num" (cdr (nth 0 x)))
                                             (cons "nt" (cdr (nth 1 x))) (cons "na" (cdr (nth 2 x)))
                                             (cons "medida" (cdr (nth 3 x))) (cons "pt" (ihs:api-ptj (cdr (assoc 10 ed))))))
                          regs)))
        ((= nm "IHS_SAM")
         (setq a (ihs:getatts e))
         (setq sals (cons (ihs:api-obj (list (cons "handle" (ihs:handle e)) (cons "id" (cdr (assoc "ID" a)))
                                             (cons "mueble" (cdr (assoc "MUEBLE" a))) (cons "abr" (cdr (assoc "ABR" a)))
                                             (cons "tipo" (cdr (assoc "TIPO" a))) (cons "h" (cdr (assoc "H" a)))
                                             (cons "equipo" (ihs:eq-get e)) (cons "pt" (ihs:api-ptj (cdr (assoc 10 ed))))))
                          sals)))
        ((and nm (wcmatch (strcase nm) "IHS_*") (ihs:simb nm))
         (setq sims (cons (ihs:api-obj (append (list (cons "handle" (ihs:handle e)) (cons "nombre" nm)
                                             (cons "pt" (ihs:api-ptj (cdr (assoc 10 ed))))
                                             (cons "atributos" (ihs:api-obj (ihs:getatts e))))
                                       (if (member nm *ihs-captan*)   ; área que capta (nil = sin capturar)
                                         (list (cons "area_m2" (if (setq x (ihs:area-get e)) (ihs:api-r x)))))))
                          sims))))))
  (ihs:api-obj (list (cons "tuberias" tubs) (cons "salidas" sals) (cons "simbolos" sims) (cons "registros" regs)
                     (cons "niveles" (length (ihs:niveles))))))

;;; ---------------------------------------------------------------------------
;;;  CÁLCULO (como IHSCALCULAR, todo el dibujo, sin preguntas)
;;;  opts: memoria (T: Word + .hidro), corregir_ids (T: pone en el ID lo que dice el plano),
;;;        actualizar_bombas (T: sube la potencia del símbolo a la requerida),
;;;        tabla_registros (punto: inserta la tabla de registros ahí)
;;;  La bomba o calentador del proyecto: la primera opción del cálculo (o la que ya se escogió).
;;; ---------------------------------------------------------------------------
;; ganchos que usa 45_puente.lsp en modo API (en lugar de ventanas y preguntas)
(defun ihs:api-ids (malos l)
  (ihs:api-aviso (strcat (itoa (length malos)) " salida(s) con el texto del plano distinto de su ID: " (ihs:join l "; ")
                         (if (ihs:api-sino (ihs:api-opc "corregir_ids" nil)) " (corregidas con el texto del plano)"
                           " (el cálculo usa el ID)")))
  (if (ihs:api-sino (ihs:api-opc "corregir_ids" nil)) "accion" "seguir"))
(defun ihs:api-tabla-pt (/ p)
  (setq p (ihs:api-opc "tabla_registros" nil))
  (if (and (listp p) (numberp (car p))) (ihs:api-pt p)))

;; renglón del informe «[af] mueble A80B  P = …»: el motor nombra la salida por su handle; se cambia por su ID
(defun ihs:api-nod-id (s / i j h e id)
  (if (and (wcmatch s "`[*`] mueble *") (setq i (vl-string-search "] mueble " s)))
    (progn
      (setq i (+ i 10) j (vl-string-search " " s (1- i)))
      (setq h (if j (substr s i (- j i -1)) ""))
      (if (and (/= h "") (setq e (handent h)) (entget e) (= (ihs:blk-ihs e) "IHS_SAM")
               (setq id (cdr (assoc "ID" (ihs:getatts e)))) (/= id ""))
        (strcat (substr s 1 (1- i)) id (if j (substr s (1+ j)) ""))
        s))
    s))

;; zona del cálculo desde la API: seleccion (handles), zona (nombre), uso (Vivienda/Comercio/Oficinas/Otro),
;; cantidad, dotacion, cisterna. Lo que no venga se toma de lo guardado para esa zona.
(defun ihs:api-zona (/ ss e n zona uso u zl)
  (setq ss (ssadd) n 0)
  (foreach h (ihs:api-opc "seleccion" nil)
    (if (and (= (type h) 'STR) (setq e (ihs:de-handle h))) (progn (ssadd e ss) (setq n (1+ n)))))
  (if (= n 0) (ihs:api-falla "«seleccion» no tiene handles válidos."))
  (setq zona (ihs:api-txt (ihs:api-opc "zona" (ihs:cfg "PZZONA" "Edificio A"))))
  (ihs:setcfg "PZZONA" zona)
  (setq *ihs-pz-sel* ss *ihs-pz-zona* zona)
  (if (ihs:pz-sel-agua ss)
    (progn
      (setq uso (ihs:api-txt (ihs:api-opc "uso" (ihs:cfg (ihs:zona-k "ZUSO" zona) "Vivienda"))))
      (setq u (vl-some '(lambda (x) (if (= (strcase (car x)) (strcase uso)) x)) *ihs-usos*))
      (if (not u) (ihs:api-falla (strcat "Uso «" uso "» no existe: Vivienda, Comercio, Oficinas u Otro.")))
      (ihs:setcfg (ihs:zona-k "ZUSO" zona) (car u))
      (if (ihs:api-opc "cantidad" nil)
        (ihs:setcfg (ihs:zona-k "ZCANT" zona) (ihs:api-num (ihs:api-opc "cantidad" nil) 1.0)))
      (if (ihs:api-opc "dotacion" nil)
        (ihs:setcfg (ihs:zona-k "ZDOT" zona) (ihs:api-num (ihs:api-opc "dotacion" nil) 150.0)))
      (ihs:setcfg (ihs:zona-k "ZCIS" zona)
                  (ihs:api-txt (ihs:api-opc "cisterna" (ihs:cfg (ihs:zona-k "ZCIS" zona) "Cisterna 1"))))
      (setq zl (ihs:cfg "ZONAS" nil))
      (if (not (listp zl)) (setq zl nil))
      (if (not (member (strcase zona) zl)) (ihs:setcfg "ZONAS" (cons (strcase zona) zl)))))
  (ihs:api-aviso (strcat "Zona «" zona "»: " (itoa n) " objeto(s) seleccionado(s).")))

(defun ihs:api-calcular (opts / motor r)
  (setq motor (ihs:motor))
  (if (= motor "")
    (ihs:api-falla "No se encontró ihs_puente.exe (o .py). Ubíquelo una vez con el comando IHSMOTOR."))
  (setq *ihs-api-calc* (if (listp opts) opts nil))
  (setq *ihs-api-calc-res* nil *ihs-api-export* nil *ihs-api-informe* nil)
  (ihs:simb-actualizar)
  (ihs:pz-calcular2 motor)
  (vl-catch-all-apply 'ihs:tv-diam nil)
  (setq r *ihs-api-calc-res*)
  (if (not r)
    (ihs:api-falla (cond (*ihs-api-export*
                          (if (= (car *ihs-api-export*) 0) "No hay tuberías IHS que calcular."
                            "El motor no respondió o regresó un error (vea los avisos y la línea de comandos)."))
                         (T "El cálculo se canceló antes de exportar la red."))))
  (ihs:api-obj
    (append (list (cons "tuberias_exportadas" (car *ihs-api-export*))
                  (cons "simbolos_exportados" (cadr *ihs-api-export*))
                  (cons "fuera_de_marcos" (caddr *ihs-api-export*))
                  (cons "informe" (mapcar 'ihs:api-nod-id *ihs-api-informe*)))
            r)))

(princ)
