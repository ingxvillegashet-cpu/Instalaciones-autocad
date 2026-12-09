;;; ===========================================================================
;;;  API SIN DIÁLOGOS (para el MCP de AutoCAD y para scripts)
;;;
;;;  Lo que hacen IELTABLERO, IELSALIDA, IELLUM, IELAPAG, IELDATOS, IELRECONOCER, IELRESUMEN,
;;;  IELETQ e IELSIMBOLOGIA, pero con los datos como argumentos: no abre cuadros de diálogo ni
;;;  pregunta nada en la línea de comandos.
;;;
;;;  Uso desde fuera (MCP), igual que IHSAPI pero con su propia carpeta:
;;;    1) escribir UNA forma LISP en  %TEMP%\iel_api\entrada.lsp, por ejemplo
;;;         ("id-123" (iel:api-salida "CONT" (2.5 4.0) (("tab" . "TB") ("cto" . "15"))))
;;;    2) mandar el comando IELAPI a AutoCAD
;;;    3) leer %TEMP%\iel_api\salida.json : {"id":..,"ok":true|false,"result":..,"error":..,"avisos":[..]}
;;;  Desde LISP: (iel:api-ejecutar '(iel:api-info nil))  -> cadena JSON
;;;
;;;  Seguridad: solo se ejecutan las funciones de *iel-api-funcs*, con APPLY (los argumentos son
;;;  datos, nunca se evalúan).
;;;  Coordenadas: SIEMPRE en el SCU universal (WCS), en unidades de dibujo. Ángulos en GRADOS.
;;;  Nada de este archivo usa el modelador 3D.
;;; ===========================================================================

(setq *iel-api-ver* "1.3")
(setq *iel-api* nil)
(setq *iel-api-avisos* nil)
(setq *iel-api-msg* nil)
(setq *iel-api-funcs*
  '(iel:api-version iel:api-catalogo iel:api-config iel:api-info iel:api-tablero iel:api-salida
    iel:api-lum iel:api-apag iel:api-datos iel:api-mover iel:api-borrar iel:api-reconocer
    iel:api-resumen iel:api-etiquetas iel:api-simbologia iel:api-lote
    iel:api-canal iel:api-canales iel:api-mod-canal iel:api-borrar-ent iel:api-tablero-ref iel:api-centrar
    iel:api-tiro iel:api-anotativo iel:api-insertar-archivo))

;;; ---------------------------------------------------------------------------
;;;  Utilerías
;;; ---------------------------------------------------------------------------
(defun iel:api-falla (msg) (setq *iel-api-msg* msg) (exit))
(defun iel:api-aviso (msg) (setq *iel-api-avisos* (cons msg *iel-api-avisos*)) msg)
(defun iel:api-obj (al) (cons 'OBJ al))
(defun iel:api-get (al k def / r)
  (foreach p (if (listp al) al nil)
    (if (and (not r) (listp p) (= (type (car p)) 'STR) (= (strcase (car p)) (strcase k)))
      (setq r p)))
  (if r (cdr r) def))
(defun iel:api-txt (x)
  (cond ((= (type x) 'STR) (vl-string-trim " " x))
        ((= (type x) 'INT) (itoa x))
        ((= (type x) 'REAL) (if (equal x (fix x) 1e-9) (itoa (fix x)) (rtos x 2 2)))
        ((not x) "")
        (T (vl-princ-to-string x))))
(defun iel:api-num (x def)
  (cond ((numberp x) (float x))
        ((and (= (type x) 'STR) (/= (vl-string-trim " " x) "")) (atof (vl-string-translate "," "." x)))
        (T def)))
(defun iel:api-pt (p)
  (if (and (listp p) (>= (length p) 2) (numberp (car p)) (numberp (cadr p)))
    (list (float (car p)) (float (cadr p)) (if (numberp (caddr p)) (float (caddr p)) 0.0))
    (iel:api-falla (strcat "Punto no válido: " (vl-prin1-to-string p) ". Use (x y) en el SCU universal."))))
;; ángulo en grados de opts -> radianes (def: 0)
(defun iel:api-ang (opts def / a)
  (setq a (iel:api-get opts "ang" nil))
  (if (numberp a) (* pi (/ (float a) 180.0)) def))
(defun iel:api-sino (x)
  (cond ((not x) nil)
        ((= x 'FALSE) nil)
        ((= (type x) 'STR) (not (member (strcase (vl-string-trim " " x)) '("" "NO" "0" "FALSE" "NIL"))))
        ((numberp x) (/= x 0))
        (T T)))
(defun iel:handle (e) (if e (cdr (assoc 5 (entget e))) ""))
(defun iel:api-ent (h / e)
  (if (and (= (type h) 'STR) (setq e (handent h)) (entget e)) e
    (iel:api-falla (strcat "No existe la entidad con handle " (iel:api-txt h) "."))))
(defun iel:api-r (x) (/ (fix (+ (* x 1000.0) (if (< x 0) -0.5 0.5))) 1000.0))
(defun iel:api-ptj (p) (list (iel:api-r (car p)) (iel:api-r (cadr p))))
(defun iel:api-grados (a) (iel:api-r (* 180.0 (/ a pi))))

;;; ---------------------------------------------------------------------------
;;;  JSON
;;; ---------------------------------------------------------------------------
(defun iel:jnum (x / s)
  (setq s (rtos (float x) 2 4))
  (cond ((= (substr s 1 1) ".") (strcat "0" s))
        ((wcmatch s "-.*") (strcat "-0" (substr s 2)))
        (T s)))
(defun iel:jesc (s / r)
  (setq r "")
  (foreach c (vl-string->list (if s s ""))
    (setq r (strcat r (cond ((= c 92) "\\\\") ((= c 34) "\\\"") ((< c 32) " ") (T (chr c))))))
  (strcat "\"" r "\""))
(defun iel:api-json (x / l)
  (cond
    ((not x) "null")
    ((= x T) "true")
    ((= x 'FALSE) "false")
    ((= x 'VACIO) "[]")
    ((= (type x) 'STR) (iel:jesc x))
    ((= (type x) 'INT) (itoa x))
    ((= (type x) 'REAL) (iel:jnum x))
    ((= (type x) 'ENAME) (iel:jesc (iel:handle x)))
    ((and (listp x) (= (car x) 'OBJ))
     (foreach p (cdr x)
       (setq l (cons (strcat (iel:jesc (iel:api-txt (car p))) ":" (iel:api-json (cdr p))) l)))
     (strcat "{" (iel:join (reverse l) ",") "}"))
    ((and (listp x) (cdr x) (atom (cdr x)))
     (strcat "[" (iel:api-json (car x)) "," (iel:api-json (cdr x)) "]"))
    ((listp x)
     (foreach v x (setq l (cons (iel:api-json v) l)))
     (strcat "[" (iel:join (reverse l) ",") "]"))
    (T (iel:jesc (vl-princ-to-string x)))))
(defun iel:api-lista (l) (if l l 'VACIO))

;;; ---------------------------------------------------------------------------
;;;  DESPACHADOR
;;; ---------------------------------------------------------------------------
(defun iel:api-aplicar (forma / r)
  (cond
    ((not (and (listp forma) forma (member (car forma) *iel-api-funcs*)))
     (list nil (strcat "Función no permitida: " (vl-prin1-to-string (if (listp forma) (car forma) forma))
                       ". Use una de: " (iel:join (mapcar 'vl-princ-to-string *iel-api-funcs*) ", "))))
    (T
     (setq *iel-api-msg* nil)
     (setq r (vl-catch-all-apply (car forma) (cdr forma)))
     (if (vl-catch-all-error-p r)
       (list nil (cond (*iel-api-msg*) (T (vl-catch-all-error-message r))))
       (list T r)))))

(defun iel:api-ejecutar (forma / id r)
  (if (and (listp forma) (= (type (car forma)) 'STR))
    (setq id (car forma) forma (cadr forma)))
  (setq *iel-api-avisos* nil)
  (iel:start '("ATTREQ" "OSMODE"))
  (setvar "ATTREQ" 0)
  (setvar "OSMODE" 0)
  (setq *iel-api* T)
  (setq r (vl-catch-all-apply 'iel:api-aplicar (list forma)))
  (setq *iel-api* nil)
  (if (vl-catch-all-error-p r) (setq r (list nil (vl-catch-all-error-message r))))
  (iel:end)
  (iel:api-json
    (iel:api-obj
      (list (cons "id" id)
            (cons "ok" (if (car r) T 'FALSE))
            (cons "result" (if (car r) (cadr r)))
            (cons "error" (if (not (car r)) (cadr r)))
            (cons "avisos" (if *iel-api-avisos* (reverse *iel-api-avisos*) 'VACIO))))))

(defun iel:api-dir (/ d)
  (setq d (strcat (getenv "TEMP") "\\iel_api"))
  (if (not (vl-file-directory-p d)) (vl-mkdir d))
  (strcat d "\\"))
(defun iel:api-leer (f / fh l s)
  (setq s "")
  (if (setq fh (iel:open f "r"))
    (progn
      (while (setq l (read-line fh)) (setq s (strcat s l " ")))
      (close fh)))
  s)
(defun iel:api-escribir (f txt / tmp fh)
  (setq tmp (strcat f ".tmp"))
  (if (findfile tmp) (vl-file-delete tmp))
  (if (setq fh (iel:open tmp "w"))
    (progn
      (write-line txt fh)
      (close fh)
      (if (findfile f) (vl-file-delete f))
      (vl-file-rename tmp f))))

;;; IELAPI - ejecuta %TEMP%\iel_api\entrada.lsp y deja la respuesta en salida.json
(defun c:IELAPI (/ d fin fout s forma r)
  (setq d (iel:api-dir) fin (strcat d "entrada.lsp") fout (strcat d "salida.json"))
  (setq s (if (findfile fin) (iel:api-leer fin) ""))
  (setq forma (if (/= (vl-string-trim " " s) "") (vl-catch-all-apply 'read (list s))))
  (setq r
    (cond
      ((= (vl-string-trim " " s) "")
       (iel:api-json (iel:api-obj (list (cons "ok" 'FALSE) (cons "error" (strcat "No hay petición en " fin))))))
      ((vl-catch-all-error-p forma)
       (iel:api-json (iel:api-obj (list (cons "ok" 'FALSE)
                                        (cons "error" (strcat "La petición no se pudo leer: " (vl-catch-all-error-message forma)))))))
      (T (iel:api-ejecutar forma))))
  (iel:api-escribir fout r)
  (vl-file-delete fin)
  (princ (strcat "\nIELAPI: respuesta en " fout))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  FUNCIONES DE LA API
;;; ---------------------------------------------------------------------------
;; varias formas en un solo grupo de deshacer; si una falla, las demás siguen
(defun iel:api-lote (formas / l)
  (foreach f formas
    (setq l (cons (iel:api-obj (list (cons "ok" (if (car (setq f (iel:api-aplicar f))) T 'FALSE))
                                     (cons "result" (if (car f) (cadr f)))
                                     (cons "error" (if (not (car f)) (cadr f)))))
                  l)))
  (reverse l))

(defun iel:api-version ()
  (iel:api-obj
    (list (cons "iel" *iel-ver*) (cons "api" *iel-api-ver*)
          (cons "dibujo" (getvar "DWGNAME")) (cons "carpeta" (getvar "DWGPREFIX"))
          (cons "escala" (iel:esc)) (cons "unidades" (iel:cfg "UNI" "m"))
          (cons "u_por_metro" (iel:u)) (cons "u_por_mm_papel" (iel:fe)) (cons "factor_simbolos" (iel:fsimb))
          (cons "altura_texto_mm" (iel:cfg "TXH" 2.0))
          (cons "sistema" (iel:cfg "SISTEMA" "1F-3H")) (cons "tension_ff" (iel:cfg "VFF" 220.0))
          (cons "tension_fn" (iel:cfg "VFN" 127.0)) (cons "separador_circuito" (iel:cfg "SEPCTO" "."))
          (cons "tablero_activo" (iel:tab-act)) (cons "tableros" (iel:api-lista (mapcar 'car (iel:tableros))))
          (cons "biblioteca" (iel:bib-archivo))
          (cons "funciones" (mapcar 'vl-princ-to-string *iel-api-funcs*)))))

(defun iel:api-catalogo (/ dib)
  (setq dib (vl-remove-if '(lambda (b) (iel:lum b)) (iel:lum-catalogo)))
  (iel:api-obj
    (list
      (cons "salidas"
            (mapcar '(lambda (k / x)
                       (setq x (iel:tipo k))
                       (iel:api-obj (list (cons "tipo" k) (cons "nombre" (nth 1 x)) (cons "categoria" (nth 2 x))
                                          (cons "bloque" (nth 3 x)) (cons "w" (iel:cfg (strcat "W:" k) (nth 5 x)))
                                          (cons "polos" (nth 6 x))
                                          (cons "lleva_circuito" (if (nth 4 (iel:cat (nth 2 x))) T 'FALSE)))))
                    *iel-tipos-salida*))
      (cons "apagadores"
            (mapcar '(lambda (k / x) (setq x (iel:tipo k))
                       (iel:api-obj (list (cons "tipo" k) (cons "nombre" (nth 1 x)) (cons "bloque" (nth 3 x)))))
                    *iel-tipos-apag*))
      (cons "luminarias"
            (append
              (mapcar '(lambda (l) (iel:api-obj (list (cons "bloque" (nth 0 l)) (cons "nombre" (nth 1 l))
                                                      (cons "w" (iel:cfg (strcat "W:" (nth 0 l)) (nth 3 l)))
                                                      (cons "del_dibujo" 'FALSE))))
                      *iel-lums*)
              (mapcar '(lambda (b) (iel:api-obj (list (cons "bloque" b) (cons "nombre" "(bloque del dibujo)")
                                                      (cons "w" (iel:cfg (strcat "W:" b) 10)) (cons "del_dibujo" T))))
                      dib)))
      (cons "sistemas" (mapcar '(lambda (s) (iel:api-obj (list (cons "clave" (car s)) (cons "nombre" (cadr s))
                                                              (cons "fases" (caddr s)))))
                               *iel-sistemas*))
      (cons "categorias" (mapcar '(lambda (c) (iel:api-obj (list (cons "clave" (nth 0 c)) (cons "nombre" (nth 1 c))
                                                                (cons "capa" (nth 1 (assoc (nth 2 c) *iel-capas*))))))
                                 *iel-cats*))
      (cons "config" '("ESC" "UNI" "TXH" "FSIMB" "SEPCTO" "RGB" "SISTEMA" "VFF" "VFN" "PROY" "UBIC" "PROP" "DISENO" "TABACT" "ANOT")))))

;; (iel:api-config (("ESC" . 75) ("TXH" . 2.0) ...)) -> valores anteriores
(defun iel:api-config (al / ant k v h0 fs0)
  (setq h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0)) fs0 (iel:fsimb))
  (foreach p al
    (if (and (listp p) (= (type (car p)) 'STR))
      (progn
        (setq k (strcase (car p)) v (cdr p))
        (if (not (member k '("ESC" "UNI" "TXH" "FSIMB" "SEPCTO" "RGB" "SISTEMA" "VFF" "VFN"
                             "PROY" "UBIC" "PROP" "DISENO" "TABACT" "ANOT")))
          (iel:api-falla (strcat "Dato de configuración «" k "» no existe. Vea iel:api-catalogo (config).")))
        (cond
          ((member k '("ESC" "TXH" "FSIMB" "VFF" "VFN")) (setq v (iel:api-num v nil))
           (if (not (and v (> v 0))) (iel:api-falla (strcat k " debe ser un número mayor que 0."))))
          ((= k "UNI") (setq v (if (= (strcase (iel:api-txt v)) "MM") "mm" "m")))
          ((member k '("RGB" "ANOT")) (setq v (iel:api-sino v)))
          ((= k "SISTEMA") (setq v (strcase (iel:api-txt v)))
           (if (not (assoc v *iel-sistemas*))
             (iel:api-falla (strcat "Sistema «" v "» no existe: " (iel:join (mapcar 'car *iel-sistemas*) " ")))))
          ((= k "TABACT") (setq v (strcase (iel:api-txt v))))
          (T (setq v (iel:api-txt v))))
        (setq ant (cons (cons k (iel:cfg k nil)) ant))
        (iel:setcfg k v))))
  (iel:escala-vars)
  (if (not (equal h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0))))
    (iel:api-aviso (iel:cambio-escala fs0)))
  (iel:api-obj (reverse ant)))

;; datos de una salida para el JSON
(defun iel:api-salida-obj (e / d ed)
  (setq d (iel:dat e) ed (entget e))
  (iel:api-obj
    (append
      (list (cons "handle" (iel:handle e)) (cons "tipo" (iel:dat-v d "TIPO" ""))
            (cons "categoria" (if (= (iel:dat-v d "TIPO" "") "TABLERO") "TAB" (iel:cat-de d)))
            (cons "bloque" (iel:blk-nombre e)) (cons "pt" (iel:api-ptj (cdr (assoc 10 ed))))
            (cons "ang" (iel:api-grados (cdr (assoc 50 ed)))) (cons "capa" (cdr (assoc 8 ed))))
      (vl-remove nil
        (mapcar '(lambda (k / v) (if (setq v (iel:dat-v d (car k) nil)) (cons (cdr k) (if (= (car k) "W") (atof v) v))))
                '(("W" . "w") ("POL" . "polos") ("TAB" . "tablero") ("CTO" . "circuito") ("ZONA" . "zona")
                  ("NOMBRE" . "nombre") ("DESC" . "desc") ("SIS" . "sistema") ("ALIM" . "alimenta_de")
                  ("CTOS" . "circuitos") ("CAB" . "cables") ("D" . "diametro") ("DEST" . "destino")))))))

;; dentro de la ventana opcional (p1 p2)
(defun iel:api-en-ventana (e p1 p2 / p)
  (or (not p1)
      (progn (setq p (cdr (assoc 10 (entget e))))
             (and (<= (min (car p1) (car p2)) (car p) (max (car p1) (car p2)))
                  (<= (min (cadr p1) (cadr p2)) (cadr p) (max (cadr p1) (cadr p2)))))))

;; (iel:api-info opts)  opts: p1 p2 (ventana), categoria ("LUM" "CON" "APA" "FZA" "VYD" "CAJ" "TIE" "TAB"), tablero
(defun iel:api-info (opts / p1 p2 cat tab tbs sal n ss i e d c)
  (setq p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil))
  (if (or p1 p2) (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2)))
  (setq cat (strcase (iel:api-txt (iel:api-get opts "categoria" "")))
        tab (strcase (iel:api-txt (iel:api-get opts "tablero" ""))))
  (foreach x (iel:salidas)
    (setq e (car x) d (cadr x))
    (setq c (if (= (iel:dat-v d "TIPO" "") "TABLERO") "TAB" (iel:cat-de d)))
    (if (and (iel:api-en-ventana e p1 p2) (or (= cat "") (= cat c))
             (or (= tab "") (= tab (strcase (iel:dat-v d (if (= c "TAB") "NOMBRE" "TAB") "")))))
      (if (= c "TAB")
        (setq tbs (cons (iel:api-salida-obj e) tbs))
        (setq sal (cons (iel:api-salida-obj e) sal)))))
  ;; símbolos en capas IE- sin datos IEL (para IELRECONOCER)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model") (8 . "IE-*"))))
    (repeat (setq i (sslength ss))
      (setq e (ssname ss (setq i (1- i))))
      (if (and (not (iel:es-iel e)) (iel:api-en-ventana e p1 p2)) (setq n (1+ n)))))
  (iel:api-obj
    (list (cons "tableros" (iel:api-lista (reverse tbs)))
          (cons "salidas" (iel:api-lista (reverse sal)))
          (cons "sin_datos_iel" n))))

;; etiqueta ligada (texto) a e por la clave ETQ
(defun iel:api-ligar-etq (e tx)
  (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
  (entmod (append (entget tx) (list (list -3 (list "IEL_ETQ" (cons 1005 (iel:handle e)))))))
  (iel:dat-set e (list (cons "ETQ" (iel:handle tx)))))

;; (iel:api-tablero punto opts)  opts: clave, sistema, alimenta_de, desc, ang, activo
(defun iel:api-tablero (p opts / clave sis alim desc ang k e tx)
  (setq p (iel:api-pt p) ang (iel:api-ang opts 0.0))
  (setq clave (strcase (iel:api-txt (iel:api-get opts "clave" (iel:tab-siguiente)))))
  (if (= clave "") (setq clave (iel:tab-siguiente)))
  (if (member clave (mapcar 'car (iel:tableros)))
    (iel:api-falla (strcat "Ya hay un tablero " clave ". Use otra clave o iel:api-mover.")))
  (setq sis (strcase (iel:api-txt (iel:api-get opts "sistema" (iel:cfg "SISTEMA" "1F-3H")))))
  (if (not (assoc sis *iel-sistemas*))
    (iel:api-falla (strcat "Sistema «" sis "» no existe: " (iel:join (mapcar 'car *iel-sistemas*) " "))))
  (setq alim (strcase (iel:api-txt (iel:api-get opts "alimenta_de" "")))
        desc (iel:api-txt (iel:api-get opts "desc" "")))
  (if (and (/= alim "") (not (member alim (mapcar 'car (iel:tableros)))))
    (iel:api-aviso (strcat "El tablero " alim " todavía no está en el dibujo.")))
  (setq k (iel:tipo "TABLERO"))
  (if (not (setq e (iel:insertar (iel:bloque-disponible (nth 3 k) (nth 7 k)) p ang (* (nth 4 k) (iel:fsimb))
                                 (iel:capa-k "TAB") nil)))
    (iel:api-falla "No se pudo insertar el tablero."))
  (iel:dat-put e (list (cons "TIPO" "TABLERO") (cons "NOMBRE" clave) (cons "SIS" sis) (cons "ALIM" alim) (cons "DESC" desc)))
  (setq tx (iel:txt (polar p (+ ang (/ pi 2)) (* 3.0 (iel:txh))) (iel:txh) (iel:legible ang)
                    (iel:tab-letrero clave) (iel:capa-k "TABT") "BC"))
  (iel:api-ligar-etq e tx)
  (if (iel:api-sino (iel:api-get opts "activo" T)) (iel:setcfg "TABACT" clave))
  (iel:api-salida-obj e))

;; datos de carga de opts: (W tablero circuito)
(defun iel:api-carga (opts w0 / w tab cto)
  (setq w (iel:api-num (iel:api-get opts "w" nil) w0)
        tab (strcase (iel:api-txt (iel:api-get opts "tablero" (iel:tab-act))))
        cto (iel:api-txt (iel:api-get opts "circuito" "")))
  (if (= tab "") (setq tab (iel:tab-act)))
  (if (not (member tab (mapcar 'car (iel:tableros))))
    (iel:api-aviso (strcat "El tablero " tab " no está dibujado todavía (póngalo con iel:api-tablero).")))
  (list w tab cto))

;; (iel:api-salida tipo punto opts)  opts: ang, w, tablero, circuito, desc, polos
(defun iel:api-salida (tp p opts / k cat blk carga e d desc pol)
  (setq tp (strcase (iel:api-txt tp)))
  (if (not (member tp *iel-tipos-salida*))
    (iel:api-falla (strcat "Tipo de salida «" tp "» no existe. Opciones: " (iel:join *iel-tipos-salida* " ")
                           (if (member tp *iel-tipos-apag*) ". Los apagadores van con iel:api-apag." ""))))
  (setq p (iel:api-pt p) k (iel:tipo tp) cat (iel:cat (nth 2 k)))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (nth 4 k) (iel:fsimb)) (iel:capa-k (nth 2 cat)) nil)))
    (iel:api-falla (strcat "No se pudo insertar " blk ".")))
  (setq d (list (cons "TIPO" tp) (cons "BLK" blk)))
  (if (nth 4 cat)
    (progn
      (setq carga (iel:api-carga opts (iel:cfg (strcat "W:" tp) (nth 5 k))))
      (setq pol (if (= tp "EQUIPO")
                  (fix (iel:api-num (iel:api-get opts "polos" nil) (iel:cfg "EQPOL" 2)))
                  (fix (iel:api-num (iel:api-get opts "polos" nil) (nth 6 k)))))
      (setq d (append d (list (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                              (cons "POL" (itoa pol)))))))
  (setq desc (iel:api-txt (iel:api-get opts "desc" (cond ((= tp "EQUIPO") (iel:cfg "EQDESC" "EQUIPO")) ((= tp "MINISPLIT") "MINISPLIT") (T "")))))
  (if (/= desc "") (setq d (append d (list (cons "DESC" desc)))))
  (iel:dat-put e d)
  (if (nth 4 cat) (iel:etq-actualizar e))
  (iel:api-salida-obj e))

;; (iel:api-lum bloque punto opts)  opts: ang, w, tablero, circuito, zona
(defun iel:api-lum (b p opts / l blk carga zona e)
  (setq b (iel:api-txt b) p (iel:api-pt p))
  (if (= b "") (iel:api-falla "Falta el bloque de la luminaria (vea luminarias en iel:api-catalogo)."))
  (setq l (iel:lum b))
  (if (and (not l) (not (tblsearch "BLOCK" b)))
    (iel:api-aviso (strcat "La luminaria " b " no está en el catálogo ni en el dibujo: se busca en la biblioteca.")))
  (setq blk (iel:bloque-disponible (if l (car l) b) "IEL_F_LUM"))
  (if (/= (strcase blk) (strcase (if l (car l) b)))
    (iel:api-aviso (strcat "El bloque " b " no está en el dibujo ni en la biblioteca: se usó el símbolo de respaldo.")))
  (setq carga (iel:api-carga opts (iel:cfg (strcat "W:" b) (if l (nth 3 l) 10)))
        zona (strcase (iel:api-txt (iel:api-get opts "zona" ""))))
  (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (if l (nth 2 l) 1.0) (iel:fsimb))
                                 (iel:capa-k "LUM") (list (cons "NOMBRE" b) (cons "ZONA" zona)))))
    (iel:api-falla (strcat "No se pudo insertar " blk ".")))
  (iel:dat-put e (list (cons "TIPO" "LUM") (cons "BLK" b) (cons "NOMBRE" b)
                       (cons "W" (iel:num (car carga))) (cons "TAB" (cadr carga)) (cons "CTO" (caddr carga))
                       (cons "POL" "1") (cons "ZONA" zona)))
  (iel:etq-actualizar e)
  (iel:api-salida-obj e))

;; (iel:api-apag tipo punto opts)  opts: ang, zona (o "igual" = handle de otro apagador), luminarias (handles)
(defun iel:api-apag (tp p opts / k blk zona igual e n ss)
  (setq tp (strcase (iel:api-txt tp)))
  (if (not (member tp *iel-tipos-apag*))
    (iel:api-falla (strcat "Tipo de apagador «" tp "» no existe. Opciones: " (iel:join *iel-tipos-apag* " "))))
  (setq p (iel:api-pt p) k (iel:tipo tp))
  (setq blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
  (setq zona (strcase (iel:api-txt (iel:api-get opts "zona" "")))
        igual (iel:api-get opts "igual" nil))
  (if igual (setq zona (cond ((cdr (assoc "ZONA" (iel:getatts (iel:api-ent igual))))) (zona))))
  (if (= zona "") (setq zona (iel:zona-siguiente)))
  (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (nth 4 k) (iel:fsimb)) (iel:capa-k "APA")
                                 (list (cons "ZONA" zona)))))
    (iel:api-falla (strcat "No se pudo insertar " blk ".")))
  (iel:dat-put e (list (cons "TIPO" tp) (cons "BLK" blk) (cons "ZONA" zona)))
  (setq ss (ssadd))
  (foreach h (iel:api-get opts "luminarias" nil) (ssadd (iel:api-ent h) ss))
  (setq n (iel:zona-a-lums ss zona))
  (if (< n (sslength ss)) (iel:api-aviso (strcat (itoa (- (sslength ss) n)) " de las entidades dadas no son luminarias.")))
  (iel:api-obj (append (cdr (iel:api-salida-obj e)) (list (cons "luminarias_en_zona" n)))))

;; (iel:api-datos (handles) opts)  opts: w, tablero, circuito, zona, desc, nombre, polos
(defun iel:api-datos (hs opts / cam n e d etq w v)
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (foreach k '(("w" . "W") ("tablero" . "TAB") ("circuito" . "CTO") ("zona" . "ZONA") ("desc" . "DESC")
               ("nombre" . "NOMBRE") ("polos" . "POL"))
    (if (setq v (iel:api-get opts (car k) nil))
      (setq cam (cons (cons (cdr k)
                            (cond ((= (cdr k) "W") (iel:num (iel:api-num v 0.0)))
                                  ((member (cdr k) '("TAB" "ZONA")) (strcase (iel:api-txt v)))
                                  (T (iel:api-txt v))))
                      cam))))
  (if (not cam) (iel:api-falla "No hay datos que cambiar: w, tablero, circuito, zona, desc, nombre o polos."))
  (setq n 0 etq (or (assoc "TAB" cam) (assoc "CTO" cam)))
  (foreach h hs
    (setq e (iel:api-ent h) d (iel:dat e))
    (cond
      ((not d) (iel:api-aviso (strcat h ": no tiene datos IEL (use iel:api-reconocer).")))
      ((member (iel:dat-v d "TIPO" "") '("TABLERO" "TABREF")) (iel:api-aviso (strcat h ": es un tablero; no se cambia aquí.")))
      ((= (iel:dat-v d "TIPO" "") "CAN") (iel:api-aviso (strcat h ": es una canalización; use iel:api-mod-canal.")))
      (T
       (iel:dat-set e cam)
       (if (assoc "ZONA" cam) (iel:setatts e (list (assoc "ZONA" cam))))
       (if (assoc "NOMBRE" cam) (iel:setatts e (list (assoc "NOMBRE" cam))))
       (if etq (iel:etq-actualizar e))
       (setq n (1+ n)))))
  n)

;; (iel:api-mover handle opts)  opts: punto | dx dy, ang. La etiqueta ligada se mueve igual.
(defun iel:api-mover (h opts / e o p0 p1 dx dy t1 a)
  (setq e (iel:api-ent h) o (vlax-ename->vla-object e) p0 (iel:3d (cdr (assoc 10 (entget e)))))
  (cond
    ((iel:api-get opts "punto" nil) (setq p1 (iel:api-pt (iel:api-get opts "punto" nil))))
    (T (setq dx (iel:api-num (iel:api-get opts "dx" nil) 0.0) dy (iel:api-num (iel:api-get opts "dy" nil) 0.0)
             p1 (list (+ (car p0) dx) (+ (cadr p0) dy) (caddr p0)))))
  (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
  (vla-move o (vlax-3d-point p0) (vlax-3d-point p1))
  (if (setq t1 (iel:etq-ent e))
    (vla-move (vlax-ename->vla-object t1) (vlax-3d-point p0) (vlax-3d-point p1)))
  (if (and (setq a (iel:api-get opts "ang" nil)) (= (cdr (assoc 0 (entget e))) "INSERT"))
    (vla-put-rotation o (* pi (/ (iel:api-num a 0.0) 180.0))))
  (if (= (iel:dat-v (iel:dat e) "TIPO" "") "CAN") (iel:canal-obj e) (iel:api-salida-obj e)))

;; borra salidas y su etiqueta ligada
(defun iel:api-borrar (hs / n e t1)
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (setq n 0)
  (foreach h hs
    (setq e (iel:api-ent h))
    (iel:capa-desbloquear (cdr (assoc 8 (entget e))))
    (if (and (iel:es-iel e) (setq t1 (iel:etq-ent e))) (entdel t1))
    (entdel e)
    (setq n (1+ n)))
  n)

;; (iel:api-reconocer opts)  opts: handles (si no, todo el modelo) o p1 p2 (ventana)
(defun iel:api-reconocer (opts / hs p1 p2 ss i e)
  (if (not (tblsearch "APPID" "IEL_ETQ")) (regapp "IEL_ETQ"))
  (setq hs (iel:api-get opts "handles" nil) p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil))
  (cond
    (hs (setq ss (ssadd)) (foreach h hs (ssadd (iel:api-ent h) ss)))
    (T
     (if (or p1 p2) (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2)))
     (if (setq ss (ssget "_X" '((0 . "INSERT") (410 . "Model"))))
       (if p1
         (repeat (setq i (sslength ss))
           (setq e (ssname ss (setq i (1- i))))
           (if (not (iel:api-en-ventana e p1 p2)) (ssdel e ss)))))))
  (if (and (not hs) (not p1))
    (iel:api-aviso "Se revisó todo el modelo: los símbolos de simbologías y detalles también cuentan; use una ventana (p1 p2) para solo las plantas."))
  (iel:reconocer-ss ss))

;; resumen por tablero y circuito; opts: csv (T = guarda <dibujo>_circuitos.csv)
(defun iel:api-resumen (opts / filas tot sin f fh)
  (setq filas (iel:resumen-filas) tot 0.0 sin 0)
  (foreach r filas
    (setq tot (+ tot (nth 3 r)))
    (if (= (nth 1 r) "") (setq sin (+ sin (nth 2 r)))))
  (if (and (iel:api-sino (iel:api-get opts "csv" nil)) (= (getvar "DWGTITLED") 1)
           (setq f (strcat (getvar "DWGPREFIX") (vl-filename-base (getvar "DWGNAME")) "_circuitos.csv"))
           (setq fh (iel:open f "w")))
    (progn
      (write-line "Tablero,Circuito,Salidas,Carga W,Detalle" fh)
      (foreach r filas
        (write-line (strcat (nth 0 r) "," (nth 1 r) "," (itoa (nth 2 r)) "," (iel:num (nth 3 r)) ",\"" (nth 4 r) "\"") fh))
      (close fh))
    (setq f nil))
  (iel:api-obj
    (list (cons "circuitos" (iel:api-lista (mapcar '(lambda (r) (iel:api-obj (list (cons "tablero" (nth 0 r)) (cons "circuito" (nth 1 r))
                                                                                  (cons "salidas" (nth 2 r)) (cons "w" (nth 3 r))
                                                                                  (cons "detalle" (nth 4 r)))))
                                                   filas)))
          (cons "carga_total_w" tot) (cons "salidas_sin_circuito" sin) (cons "csv" f))))

(defun iel:api-etiquetas () (iel:etq-todas))

;; (iel:api-simbologia punto opts)  opts: plano ("Alumbrado" "Contactos" "Fuerza" o "Todo")
(defun iel:api-simbologia (p opts / pl n)
  (setq p (iel:api-pt p) pl (iel:api-txt (iel:api-get opts "plano" "Todo")))
  (setq pl (cond ((wcmatch (strcase pl) "ALUM*") "Alumbrado") ((wcmatch (strcase pl) "CONT*") "Contactos")
                 ((wcmatch (strcase pl) "FUER*") "Fuerza") (T nil)))
  (if (not (setq n (iel:simbologia pl p)))
    (iel:api-falla "No hay símbolos IEL de ese tipo en el dibujo."))
  n)

;;; ---------------------------------------------------------------------------
;;;  CANALIZACIONES (API 1.1)
;;; ---------------------------------------------------------------------------
;; texto de una lista o cadena: ("TA.3" "TA.5") -> "TA.3, TA.5"
(defun iel:api-txt-lista (v sep)
  (if (and v (listp v) (not (and (cdr v) (atom (cdr v)))))
    (iel:join (mapcar 'iel:api-txt v) sep)
    (iel:api-txt v)))
(defun iel:api-canal-pts (pts / l)
  (if (not (and (listp pts) (listp (car pts))))
    (iel:api-falla "puntos debe ser una lista de puntos ((x y) (x y) ...)."))
  (setq l (mapcar 'iel:api-pt pts))
  (if (< (length l) 2) (iel:api-falla "Una canalización necesita al menos 2 puntos."))
  l)
;; datos de la canalización: los de d0 (o los de omisión) cambiados por opts
(defun iel:canal-datos (opts d0 / d v x)
  (setq d (if d0 d0 (list (cons "TIPO" "CAN") (cons "CAN" "LOSA") (cons "D" (itoa (iel:cfg "CAND" 16)))
                          (cons "CURVAS" "RADIO") (cons "ETQON" "1"))))
  (if (setq v (iel:api-get opts "tipo" nil))
    (progn
      (setq x (strcase (iel:api-txt v)))
      (if (not (member x '("LOSA" "PISO"))) (iel:api-falla "tipo debe ser LOSA o PISO."))
      (setq d (iel:dat-sub d "CAN" x))))
  (if (and (setq v (iel:api-get opts "diametro" nil)) (not (and (= (type v) 'STR) (wcmatch (strcase v) "AUTO*"))))
    (progn
      (setq x (fix (+ 0.5 (iel:api-num v 0.0))))
      (if (not (member x *iel-diam-tubo*))
        (iel:api-falla (strcat "Diámetro " (itoa x) " mm no está en la tabla: "
                               (iel:join (mapcar 'itoa *iel-diam-tubo*) ", ") " mm.")))
      (iel:setcfg "CAND" x)
      (setq d (iel:dat-sub d "D" (itoa x)))))
  (if (setq v (assoc "circuitos" (mapcar '(lambda (p) (if (and (listp p) (= (type (car p)) 'STR)) (cons (strcase (car p) T) (cdr p)) p))
                                         (if (listp opts) opts nil))))
    (setq d (iel:dat-sub d "CTOS" (strcase (iel:api-txt-lista (cdr v) ", ")))))
  (if (setq v (assoc "cables" (mapcar '(lambda (p) (if (and (listp p) (= (type (car p)) 'STR)) (cons (strcase (car p) T) (cdr p)) p))
                                      (if (listp opts) opts nil))))
    (setq d (iel:dat-sub d "CAB" (iel:api-txt-lista (cdr v) " + "))))
  (if (setq v (iel:api-get opts "curvas" nil))
    (progn
      (setq x (strcase (iel:api-txt v)))
      (setq x (cond ((wcmatch x "RADIO*") "RADIO") ((wcmatch x "ARCO*") "ARCO") ((wcmatch x "NO,RECT*,NINGUNA,SIN") "NO")
                    (T (iel:api-falla "curvas debe ser RADIO, ARCO o NO."))))
      (setq d (iel:dat-sub d "CURVAS" x))))
  (if (setq v (iel:api-get opts "bulge" nil))
    (setq d (iel:dat-sub d "BULGE" (if (listp v) (iel:join (mapcar '(lambda (b) (rtos (iel:api-num b 0.0) 2 4)) v) ",")
                                     (rtos (iel:api-num v 0.25) 2 4)))))
  (if (assoc "etiqueta" (mapcar '(lambda (p) (if (and (listp p) (= (type (car p)) 'STR)) (cons (strcase (car p) T) (cdr p)) p))
                                (if (listp opts) opts nil)))
    (setq d (iel:dat-sub d "ETQON" (if (iel:api-sino (iel:api-get opts "etiqueta" nil)) "1" "0"))))
  (if (setq v (iel:api-get opts "texto" nil)) (setq d (iel:dat-sub d "TXT" (iel:api-txt v))))
  ;; diámetro por llenado: automático si no se dio (y hay cables) o si se pidió AUTO; si se dio y no alcanza, aviso
  (setq v (iel:api-get opts "diametro" nil))
  (iel:canal-diam-auto d (or (and (= (type v) 'STR) (wcmatch (strcase v) "AUTO*"))
                             (and (not v) (iel:api-get opts "cables" nil)))))
;; revisa (y si auto, fija) el diámetro de d por el llenado de sus cables; devuelve d
(defun iel:canal-diam-auto (d auto / cl ar dm)
  (setq cl (iel:cables-lista (iel:dat-v d "CAB" "")))
  (if (cadr cl) (iel:api-aviso (strcat "No se entendieron estos cables (use «2-12, 1-12d»): " (iel:join (cadr cl) ", "))))
  (if (car cl)
    (progn
      (setq ar (iel:cables-area (car cl)) dm (iel:diam-min (car ar) (cadr ar)))
      (cond
        ((not dm) (iel:api-aviso (strcat "Los cables (" (rtos (car ar) 2 1) " mm²) no caben ni en tubo de 53 mm: divida la ruta."))
                  (if auto (setq d (iel:dat-sub d "D" "53"))))
        (auto (setq d (iel:dat-sub d "D" (itoa dm))))
        ((< (atoi (iel:dat-v d "D" "0")) dm)
         (iel:api-aviso (strcat "Con esos cables el tubo debe ser de " (itoa dm) " mm como mínimo (llenado NOM)."))))))
  d)
;; % de llenado del tubo con sus cables (nil si no hay cables legibles)
(defun iel:canal-llenado (d / cl ar t1)
  (setq cl (car (iel:cables-lista (iel:dat-v d "CAB" ""))))
  (if (and cl (setq t1 (assoc (atoi (iel:dat-v d "D" "0")) *iel-area-tubo*)))
    (progn (setq ar (iel:cables-area cl)) (iel:api-r (* 100.0 (/ (car ar) (cdr t1)))))))

;; datos de una canalización para el JSON
(defun iel:canal-obj (e / d vs)
  (setq d (iel:dat e) vs (iel:canal-verts e))
  (iel:api-obj
    (list (cons "handle" (iel:handle e)) (cons "tipo" (iel:dat-v d "CAN" ""))
          (cons "diametro" (atoi (iel:dat-v d "D" "0"))) (cons "circuitos" (iel:dat-v d "CTOS" ""))
          (cons "cables" (iel:dat-v d "CAB" "")) (cons "curvas" (iel:dat-v d "CURVAS" ""))
          (cons "capa" (cdr (assoc 8 (entget e))))
          (cons "longitud" (iel:api-r (vlax-curve-getdistatparam e (vlax-curve-getendparam e))))
          (cons "puntos" (mapcar 'iel:api-ptj (iel:canal-puntos e)))
          (cons "vertices" (mapcar '(lambda (v) (append (iel:api-ptj (car v)) (list (iel:api-r (cadr v))))) vs))
          (cons "etiqueta" (iel:handle (iel:etq-ent e))) (cons "texto" (iel:canal-texto d))
          (cons "llenado_pct" (iel:canal-llenado d)))))

;; (iel:api-canal puntos opts)  opts: tipo (LOSA|PISO), diametro (16 21 27 35 41 53), circuitos, cables,
;;   curvas (RADIO = curvas con el radio de la NOM en cada quiebre | ARCO = tramos curvos con bulge | NO),
;;   bulge (número o lista, para ARCO), etiqueta (T|NO), texto (etiqueta propia)
(defun iel:api-canal (pts opts)
  (setq pts (iel:api-canal-pts pts))
  (iel:canal-obj (iel:canal-hacer nil pts (iel:canal-datos opts nil))))

;; (iel:api-mod-canal handle opts)  opts: puntos | dx dy, y los mismos datos que iel:api-canal.
;; Conserva el handle; sin puntos rehace la geometría desde sus puntos de control actuales.
(defun iel:api-mod-canal (h opts / e d pts dx dy)
  (setq e (iel:api-ent h) d (iel:dat e))
  (if (/= (iel:dat-v d "TIPO" "") "CAN") (iel:api-falla (strcat h ": no es una canalización IEL.")))
  (setq pts (if (iel:api-get opts "puntos" nil) (iel:api-canal-pts (iel:api-get opts "puntos" nil)) (iel:canal-puntos e)))
  (setq dx (iel:api-num (iel:api-get opts "dx" nil) 0.0) dy (iel:api-num (iel:api-get opts "dy" nil) 0.0))
  (if (or (/= dx 0.0) (/= dy 0.0))
    (setq pts (mapcar '(lambda (p) (list (+ (car p) dx) (+ (cadr p) dy))) pts)))
  (iel:canal-obj (iel:canal-hacer e pts (iel:canal-datos opts d))))

;; (iel:api-canales opts)  opts: handles | p1 p2 (algún vértice dentro), circuito (texto que contenga)
(defun iel:api-canales (opts / hs p1 p2 cto l r ss i e n)
  (setq hs (iel:api-get opts "handles" nil) p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil)
        cto (strcase (iel:api-txt (iel:api-get opts "circuito" ""))))
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (if (or p1 p2) (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2)))
  (setq l (if hs (mapcar 'iel:api-ent hs) (iel:canales)))
  (foreach e l
    (if (and (= (iel:dat-v (iel:dat e) "TIPO" "") "CAN")
             (or (= cto "") (vl-string-search cto (strcase (iel:dat-v (iel:dat e) "CTOS" ""))))
             (or (not p1)
                 (vl-some '(lambda (v) (and (<= (min (car p1) (car p2)) (car (car v)) (max (car p1) (car p2)))
                                            (<= (min (cadr p1) (cadr p2)) (cadr (car v)) (max (cadr p1) (cadr p2)))))
                          (iel:canal-verts e))))
      (setq r (cons (iel:canal-obj e) r))))
  ;; polilíneas en capas de canalización sin datos IEL (dibujadas a mano)
  (setq n 0)
  (if (setq ss (ssget "_X" '((0 . "LWPOLYLINE,POLYLINE,LINE,ARC") (410 . "Model") (8 . "IE-CANLZ*"))))
    (repeat (setq i (sslength ss))
      (if (not (iel:es-iel (ssname ss (setq i (1- i))))) (setq n (1+ n)))))
  (iel:api-obj (list (cons "canalizaciones" (iel:api-lista (reverse r))) (cons "sin_datos_iel" n))))

;;; ---------------------------------------------------------------------------
;;;  BORRAR ENTIDADES CUALESQUIERA (limpieza de tuberías y textos que no son IEL)
;;; ---------------------------------------------------------------------------
;; contorno de e dentro de la ventana (cruce = T: basta que la toque)
(defun iel:ent-en-ventana (e p1 p2 cruce / o mn mx x1 y1 x2 y2 p)
  (setq x1 (min (car p1) (car p2)) x2 (max (car p1) (car p2)) y1 (min (cadr p1) (cadr p2)) y2 (max (cadr p1) (cadr p2)))
  (setq o (vlax-ename->vla-object e))
  (if (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list o 'mn 'mx)))
    (and (setq p (cdr (assoc 10 (entget e)))) (<= x1 (car p) x2) (<= y1 (cadr p) y2))
    (progn
      (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
      (if cruce
        (and (<= (car mn) x2) (>= (car mx) x1) (<= (cadr mn) y2) (>= (cadr mx) y1))
        (and (>= (car mn) x1) (<= (car mx) x2) (>= (cadr mn) y1) (<= (cadr mx) y2))))))

;; (iel:api-borrar-ent opts)  opts: handles | capas ("A,B" o lista, con comodines) + p1 p2,
;;   modo (DENTRO = completa dentro | CRUCE = la toca), tipos ("LWPOLYLINE,TEXT"...), contar (T = solo cuenta)
(defun iel:api-borrar-ent (opts / hs capas p1 p2 modo tipos contar fl ss i e l n nb cuenta tp t1)
  (setq hs (iel:api-get opts "handles" nil) p1 (iel:api-get opts "p1" nil) p2 (iel:api-get opts "p2" nil)
        capas (iel:api-txt-lista (iel:api-get opts "capas" nil) ",")
        tipos (strcase (iel:api-txt-lista (iel:api-get opts "tipos" nil) ","))
        modo (strcase (iel:api-txt (iel:api-get opts "modo" "DENTRO")))
        contar (iel:api-sino (iel:api-get opts "contar" nil)))
  (if (= (type hs) 'STR) (setq hs (list hs)))
  (cond
    (hs (setq l (mapcar 'iel:api-ent hs)))
    ((= capas "") (iel:api-falla "Indique handles, o capas con una ventana p1 p2."))
    ((not (and p1 p2)) (iel:api-falla "Con capas hace falta la ventana p1 p2 (para no borrar la capa completa por error)."))
    (T
     (setq p1 (iel:api-pt p1) p2 (iel:api-pt p2))
     (setq fl (list (cons 8 capas) '(410 . "Model")))
     (if (/= tipos "") (setq fl (cons (cons 0 tipos) fl)))
     (if (setq ss (ssget "_X" fl))
       (repeat (setq i (sslength ss))
         (setq e (ssname ss (setq i (1- i))))
         (if (iel:ent-en-ventana e p1 p2 (= modo "CRUCE")) (setq l (cons e l)))))))
  (setq n 0 nb 0)
  (foreach e l
    (if (entget e)
      (progn
        (setq tp (cdr (assoc 0 (entget e))))
        (setq cuenta (if (assoc tp cuenta) (subst (cons tp (1+ (cdr (assoc tp cuenta)))) (assoc tp cuenta) cuenta)
                       (cons (cons tp 1) cuenta)))
        (if (not contar)
          (progn
            (setq t1 (if (iel:es-iel e) (iel:etq-ent e)))
            (if (entdel e)
              (progn (setq n (1+ n)) (if (and t1 (entget t1)) (entdel t1)))
              (setq nb (1+ nb))))))))
  (if (> nb 0) (iel:api-aviso (strcat (itoa nb) " entidad(es) no se borraron (capa bloqueada).")))
  (iel:api-obj (list (cons "encontradas" (length l)) (cons "borradas" n) (cons "solo_contar" (if contar T 'FALSE))
                     (cons "por_tipo" (if cuenta (iel:api-obj (reverse cuenta)) 'VACIO)))))

;;; ---------------------------------------------------------------------------
;;;  TABLERO DE REFERENCIA Y PUNTO BASE DE BLOQUES
;;; ---------------------------------------------------------------------------
;; (iel:api-tablero-ref clave punto opts)  opts: ang. El mismo tablero en otra planta: solo se ve.
(defun iel:api-tablero-ref (clave p opts / e)
  (setq clave (strcase (iel:api-txt clave)) p (iel:api-pt p))
  (if (not (member clave (mapcar 'car (iel:tableros))))
    (iel:api-falla (strcat "No hay tablero " clave " en el dibujo: póngalo primero con iel:api-tablero.")))
  (if (not (setq e (iel:tabref-insertar clave p (iel:api-ang opts 0.0))))
    (iel:api-falla "No se pudo insertar la referencia del tablero."))
  (iel:api-salida-obj e))

;; (iel:api-centrar opts)  opts: bloques (nombres; por omisión los de apagadores, control de ventilador y fotocelda)
(defun iel:api-centrar (opts / bs)
  (setq bs (iel:api-get opts "bloques" nil))
  (if (= (type bs) 'STR) (setq bs (list bs)))
  (if (not bs) (setq bs (iel:blk-centrar-def)))
  (iel:api-lista
    (mapcar '(lambda (b / r) (setq r (iel:blk-centrar (iel:api-txt b)))
               (iel:api-obj (list (cons "bloque" (nth 0 r)) (cons "estado" (nth 1 r))
                                  (cons "desplazamiento" (iel:api-r (nth 2 r))) (cons "inserciones" (nth 3 r)))))
            bs)))

;;; ---------------------------------------------------------------------------
;;;  TUBERÍA QUE SUBE O BAJA ENTRE PLANTAS (API 1.2)
;;; ---------------------------------------------------------------------------
;; texto de la etiqueta del tiro: «SUBE A AZOTEA  TA.14-16  2-12, 1-12d  Ø16 mm»
(defun iel:tiro-texto (d / tx)
  (setq tx (iel:dat-v d "TXT" ""))
  (if (/= tx "") tx
    (iel:join (vl-remove "" (list (iel:trim (strcat (iel:dat-v d "TIPO" "") " " (iel:dat-v d "DEST" "")))
                                  (iel:dat-v d "CTOS" "") (iel:dat-v d "CAB" "")
                                  (strcat "%%c" (iel:dat-v d "D" "16") " mm")))
              "  ")))
(defun iel:tiro-etq (e / d t1 p o)
  (setq d (iel:dat e))
  (if (setq t1 (iel:etq-ent e)) (entdel t1))
  (if (= (iel:dat-v d "ETQON" "1") "1")
    (progn
      (setq p (cdr (assoc 10 (entget e))))
      (setq t1 (iel:txt (list (+ (car p) (* 0.4 (iel:fsimb))) (+ (cadr p) (* 0.3 (iel:fsimb))))
                        (iel:txh) 0.0 (iel:tiro-texto d) (iel:capa-k "CANT") "BL"))
      (iel:api-ligar-etq e t1))
    (if t1 (iel:dat-set e '(("ETQ" . "")))))
  e)

;; (iel:api-tiro punto opts)  opts: sentido (SUBE|BAJA), destino («A AZOTEA», «DE PLANTA BAJA»), circuitos, cables,
;;   diametro (o AUTO), ang, etiqueta, texto, handle (cambia uno ya puesto en vez de poner otro)
(defun iel:api-tiro (p opts / h e d sen k blk d0)
  (setq h (iel:api-get opts "handle" nil))
  (if h
    (progn
      (setq e (iel:api-ent h) d0 (iel:dat e))
      (if (not (member (iel:dat-v d0 "TIPO" "") '("SUBE" "BAJA"))) (iel:api-falla (strcat h ": no es una subida o bajada.")))
      (if (and (iel:api-get opts "sentido" nil)
               (/= (strcase (iel:api-txt (iel:api-get opts "sentido" nil))) (iel:dat-v d0 "TIPO" "")))
        (iel:api-falla "Para cambiar de SUBE a BAJA bórrelo y póngalo otra vez.")))
    (progn
      (setq p (iel:api-pt p) sen (strcase (iel:api-txt (iel:api-get opts "sentido" "SUBE"))))
      (if (not (member sen '("SUBE" "BAJA"))) (iel:api-falla "sentido debe ser SUBE o BAJA."))
      (setq k (iel:tipo sen) blk (iel:bloque-disponible (nth 3 k) (nth 7 k)))
      (if (not (setq e (iel:insertar blk p (iel:api-ang opts 0.0) (* (nth 4 k) (iel:fsimb)) (iel:capa-k "CANS") nil)))
        (iel:api-falla (strcat "No se pudo insertar " blk ".")))
      (setq d0 (list (cons "TIPO" sen) (cons "BLK" blk) (cons "D" (itoa (iel:cfg "CAND" 16))) (cons "ETQON" "1")))))
  (setq d (iel:canal-datos opts d0))
  (if (iel:api-get opts "destino" nil) (setq d (iel:dat-sub d "DEST" (strcase (iel:api-txt (iel:api-get opts "destino" nil))))))
  (iel:dat-put e d)
  (iel:tiro-etq e)
  (iel:api-salida-obj e))

;; (iel:api-anotativo opts)  opts: escala (agrega «IEL 1:n» a los textos anotativos) | desactivar T.
;; Sin opciones: activa y convierte a anotativos los textos IEL ya dibujados.
(defun iel:api-anotativo (opts / s nm)
  (cond
    ((iel:api-sino (iel:api-get opts "desactivar" nil))
     (iel:setcfg "ANOT" nil)
     (iel:api-obj (list (cons "anotativo" 'FALSE))))
    ((setq s (iel:api-get opts "escala" nil))
     (if (not (setq nm (iel:escala-crear (iel:api-num s 0.0)))) (iel:api-falla "No se pudo crear esa escala."))
     (iel:api-obj (list (cons "escala" nm) (cons "textos" (iel:anot-agregar-escala nm)))))
    (T
     (iel:setcfg "ANOT" T)
     (setq *iel-anot-listo* nil)
     (if (not (iel:anot-preparar)) (iel:api-falla "No se pudo crear la escala de anotación."))
     (setq s (iel:anot-convertir))
     (vl-catch-all-apply 'setvar (list "ANNOALLVISIBLE" 0))
     (iel:api-obj (list (cons "anotativo" T) (cons "escala" (iel:esc-nombre (iel:esc))) (cons "convertidos" s)
                        (cons "escalas_iel" (iel:escalas-crear-todas)))))))

;;; ---------------------------------------------------------------------------
;;;  INSERTAR UN DXF O DWG (cuadros, unifilares y detalles armados fuera) (API 1.3)
;;; ---------------------------------------------------------------------------
;; inserta el archivo como bloque temporal; devuelve el objeto o nil
(defun iel:archivo-insertar (f p sc ang / ins0 o r e0)
  (setq ins0 (getvar "INSUNITS"))
  (setvar "INSUNITS" 0)
  (setq o (vl-catch-all-apply 'vla-insertblock (list (iel:space) (vlax-3d-point p) f sc sc sc ang)))
  (if (vl-catch-all-error-p o)
    ;; DXF: -INSERT también lo acepta en AutoCAD reciente
    (progn
      (setq e0 (entlast) o nil)
      (setq r (vl-catch-all-apply 'vl-cmdf
                (list "_.-INSERT" f "_S" (rtos sc 2 8) "_R" (angtos ang 0 8) "_non" (trans p 0 1))))
      (iel:cmd-fin)
      (if (and (not (vl-catch-all-error-p r)) (entlast) (not (eq (entlast) e0))
               (= (cdr (assoc 0 (entget (entlast)))) "INSERT"))
        (setq o (vlax-ename->vla-object (entlast))))))
  (setvar "INSUNITS" ins0)
  o)
;; DXF -> DWG temporal abriéndolo en AutoCAD (último recurso)
(defun iel:dxf-a-dwg (f / docs cur d dwg)
  (setq dwg (vl-filename-mktemp "ielins" nil ".dwg") docs (vla-get-documents *iel-acad*) cur (iel:doc))
  (setq d (vl-catch-all-apply 'vla-open (list docs f :vlax-true)))
  (if (not (vl-catch-all-error-p d))
    (progn
      (vl-catch-all-apply 'vla-saveas (list d dwg))
      (vl-catch-all-apply 'vla-close (list d :vlax-false))
      (vl-catch-all-apply 'vla-activate (list cur))))
  (if (findfile dwg) dwg))

;; (iel:api-insertar-archivo ruta punto opts)  opts: escala (1), ang (grados), explotar (T), capa (para lo que
;; venga en la capa 0). Inserta el DXF/DWG con su origen en punto, lo explota (cada objeto conserva su capa) y
;; borra la definición de bloque temporal. Devuelve cuántos objetos, sus capas y el contorno.
(defun iel:api-insertar-archivo (f p opts / ext sc ang o objs nb blk capas mn mx x0 y0 x1 y1 tmp lay0 n)
  (setq f (iel:api-txt f) ext (strcase (cond ((vl-filename-extension f)) (""))))
  (if (not (member ext '(".DWG" ".DXF"))) (iel:api-falla "Solo se insertan archivos .dwg o .dxf."))
  (if (not (findfile f)) (iel:api-falla (strcat "No existe el archivo " f)))
  (setq p (iel:api-pt p) sc (iel:api-num (iel:api-get opts "escala" nil) 1.0) ang (iel:api-ang opts 0.0)
        lay0 (iel:api-txt (iel:api-get opts "capa" "")))
  (setq nb (vl-filename-base f))
  (if (tblsearch "BLOCK" nb)
    ;; copia con otro nombre para no tomar una definición vieja del mismo nombre
    (progn
      (setq tmp (vl-filename-mktemp "ielins" nil ext))
      (vl-file-copy f tmp)
      (setq f tmp nb (vl-filename-base tmp))))
  (if (not (setq o (iel:archivo-insertar f p sc ang)))
    (if (and (= ext ".DXF") (setq tmp (iel:dxf-a-dwg f)))
      (setq nb (vl-filename-base tmp) o (iel:archivo-insertar tmp p sc ang))))
  (if (not o) (iel:api-falla (strcat "AutoCAD no pudo insertar " f ". Pruebe guardarlo como DWG.")))
  (if (/= lay0 "") (progn (iel:capa lay0 7 "Continuous" -3 "Insertado por IEL") (vla-put-layer o lay0)))
  (setq blk (vla-get-name o))
  (cond
    ((iel:api-sino (iel:api-get opts "explotar" T))
     (setq objs (vl-catch-all-apply 'vlax-invoke (list o 'Explode)))
     (if (vl-catch-all-error-p objs)
       (progn (iel:api-aviso "No se pudo explotar: queda como bloque.") (setq objs (list o)))
       (progn
         (vla-delete o)
         (vl-catch-all-apply 'vla-delete (list (vla-item (vla-get-blocks (iel:doc)) blk))))))
    (T (setq objs (list o))))
  (if (and tmp (findfile tmp)) (vl-file-delete tmp))
  (setq n 0)
  (foreach x objs
    (setq n (1+ n))
    (if (not (member (vla-get-layer x) capas)) (setq capas (cons (vla-get-layer x) capas)))
    (if (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-getboundingbox (list x 'mn 'mx))))
      (progn
        (setq mn (vlax-safearray->list mn) mx (vlax-safearray->list mx))
        (setq x0 (if x0 (min x0 (car mn)) (car mn)) y0 (if y0 (min y0 (cadr mn)) (cadr mn))
              x1 (if x1 (max x1 (car mx)) (car mx)) y1 (if y1 (max y1 (cadr mx)) (cadr mx))))))
  (iel:api-obj
    (list (cons "objetos" n) (cons "explotado" (if (and objs (not (equal objs (list o)))) T 'FALSE))
          (cons "capas" (iel:api-lista (acad_strlsort capas)))
          (cons "p1" (if x0 (iel:api-ptj (list x0 y0)))) (cons "p2" (if x1 (iel:api-ptj (list x1 y1)))))))
