;;; ===========================================================================
;;;  INTERFAZ: CUADROS DE DIÁLOGO, CONFIGURACIÓN, CAPAS, BIBLIOTECA, MENÚ, AYUDA
;;; ===========================================================================
(defun iel:dcl-id (/ fh)
  (if (or (not *iel-dcl-file*) (not (findfile *iel-dcl-file*)))
    (progn
      (setq *iel-dcl-file* (vl-filename-mktemp "iel" nil ".dcl"))
      (setq fh (open *iel-dcl-file* "w"))
      (foreach l *iel-dcl* (write-line l fh))
      (close fh)))
  (load_dialog *iel-dcl-file*))
(defun iel:fill (k l) (start_list k) (mapcar 'add_list l) (end_list))

;; lista para escoger; devuelve el índice o nil
(defun iel:dlg-lista (tit items info / id r)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_lista" id)) (exit))
  (set_tile "tit" tit)
  (set_tile "info" (if info info ""))
  (iel:fill "lst" items)
  (set_tile "lst" "0")
  (action_tile "lst" "(if (= $reason 4) (progn (setq r (atoi $value)) (done_dialog 1)))")
  (action_tile "accept" "(setq r (atoi (get_tile \"lst\"))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  r)

;;; ---------------------------------------------------------------------------
;;;  IELCONFIG
;;; ---------------------------------------------------------------------------
(setq *iel-escalas* '("5" "10" "15" "20" "25" "30" "40" "50" "75" "100" "125" "150" "200" "250" "300" "400" "500" "750" "1000"))
(setq *iel-cfg-txt* '("PROY" "UBIC" "PROP" "DISENO"))
(defun iel:dlg-cfg (/ id ok)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_cfg" id)) (exit))
  (iel:fill "esc" *iel-escalas*)
  (set_tile "esc" (itoa (cond ((iel:pos (itoa (fix (iel:esc))) *iel-escalas*)) ((iel:pos "75" *iel-escalas*)))))
  (iel:fill "uni" '("Metros" "Milímetros"))
  (set_tile "uni" (if (= (iel:cfg "UNI" "m") "mm") "1" "0"))
  (set_tile "txh" (rtos (iel:cfg "TXH" 2.0) 2 2))
  (set_tile "fsimb" (rtos (iel:cfg "FSIMB" 1.0) 2 2))
  (set_tile "sepcto" (iel:cfg "SEPCTO" "."))
  (set_tile "rgb" (if (iel:cfg "RGB" T) "1" "0"))
  (iel:fill "sis" (mapcar 'cadr *iel-sistemas*))
  (set_tile "sis" (itoa (cond ((iel:pos (iel:cfg "SISTEMA" "1F-3H") (mapcar 'car *iel-sistemas*))) (1))))
  (set_tile "vfn" (rtos (iel:cfg "VFN" 127.0) 2 0))
  (set_tile "vff" (rtos (iel:cfg "VFF" 220.0) 2 0))
  (foreach k *iel-cfg-txt* (set_tile k (iel:cfg k "")))
  (action_tile "accept"
    (strcat "(progn"
            " (iel:setcfg \"ESC\" (atof (nth (atoi (get_tile \"esc\")) *iel-escalas*)))"
            " (iel:setcfg \"UNI\" (if (= (get_tile \"uni\") \"1\") \"mm\" \"m\"))"
            " (iel:setcfg \"TXH\" (max 1.0 (atof (get_tile \"txh\"))))"
            " (iel:setcfg \"FSIMB\" (max 0.1 (atof (get_tile \"fsimb\"))))"
            " (iel:setcfg \"SEPCTO\" (get_tile \"sepcto\"))"
            " (iel:setcfg \"RGB\" (= (get_tile \"rgb\") \"1\"))"
            " (iel:setcfg \"SISTEMA\" (car (nth (atoi (get_tile \"sis\")) *iel-sistemas*)))"
            " (iel:setcfg \"VFN\" (atof (get_tile \"vfn\")))"
            " (iel:setcfg \"VFF\" (atof (get_tile \"vff\")))"
            " (foreach k *iel-cfg-txt* (iel:setcfg k (get_tile k)))"
            " (setq ok T) (done_dialog 1))"))
  (start_dialog)
  (unload_dialog id)
  ok)
(defun c:IELCONFIG (/ h0 fs0)
  (iel:start '())
  (setq h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0)) fs0 (iel:fsimb))
  (if (iel:dlg-cfg)
    (progn
      (iel:escala-vars)
      ;; si cambió la altura de texto o la escala, las etiquetas de circuito se ajustan solas
      (if (not (equal h0 (list (iel:cfg "TXH" 2.0) (iel:esc) (iel:cfg "UNI" "m") (iel:cfg "FSIMB" 1.0))))
        (princ (strcat "\n" (iel:cambio-escala fs0))))
      (princ (strcat "\nConfiguración guardada en el dibujo. Escala 1:" (itoa (fix (iel:esc)))
                     ", sistema " (iel:cfg "SISTEMA" "1F-3H") " " (iel:num (iel:cfg "VFF" 220.0)) "/"
                     (iel:num (iel:cfg "VFN" 127.0)) " V."))))
  (iel:end))

;;; IELCAPAS - crea todas las capas y estilos
(defun c:IELCAPAS ()
  (iel:start '())
  (foreach c *iel-capas* (iel:capa-k (car c)))
  (iel:escala-vars)
  (princ (strcat "\n" (itoa (length *iel-capas*)) " capas IE-, estilos IEL_TXT / IEL_TIT listos. LTSCALE="
                 (rtos (getvar "LTSCALE") 2 4)))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  IELBIBLIO - biblioteca de símbolos
;;; ---------------------------------------------------------------------------
(defun iel:dlg-bib (f blks / id r)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_bib" id)) (exit))
  (set_tile "file" f)
  (iel:fill "lst" blks)
  (set_tile "lst" "0")
  (action_tile "otra" "(setq r (list \"OTRA\")) (done_dialog 2)")
  (action_tile "ins" "(setq r (list \"INS\" (nth (atoi (get_tile \"lst\")) blks))) (done_dialog 1)")
  (start_dialog)
  (unload_dialog id)
  r)
(defun c:IELBIBLIO (/ f blks res sel)
  (iel:start '("ATTREQ"))
  (setq f (cond ((iel:bib-archivo)) ((iel:bib-preparar))))
  (if (not f)
    (setq f (getfiled "Seleccione su biblioteca de bloques eléctricos (DWG)" "" "dwg" 0)))
  (if f
    (progn
      (if (setq blks (iel:bib-bloques f))
        (progn
          (setq res (iel:dlg-bib f blks))
          (cond
            ((= (car res) "OTRA")
             (if (setq f (getfiled "Seleccione su biblioteca de bloques eléctricos (DWG)" "" "dwg" 0))
               (progn (iel:reg-put "BIBDWG" f) (princ (strcat "\nBiblioteca: " f)))))
            ((= (car res) "INS")
             (setq sel (cadr res))
             (if (iel:bib-importar (list sel))
               (progn
                 (setvar "ATTREQ" 0)
                 (princ (strcat "\nInsertando " sel " a escala " (rtos (iel:fsimb) 2 3)))
                 (command "_.-INSERT" sel "_S" (iel:fsimb))
                 (while (> (getvar "CMDACTIVE") 0) (command pause)))))))
        (princ "\nLa biblioteca no contiene bloques o no se pudo leer."))))
  (iel:end))

;;; ---------------------------------------------------------------------------
;;;  Menú desplegable
;;; ---------------------------------------------------------------------------
(setq *iel-menu*
  '(("&Menú principal IEL..." "IEL") ("--")
    ("&Proyecto" (("&Configurar proyecto..." "IELCONFIG") ("Crear &capas y estilos" "IELCAPAS")
                  ("&Biblioteca de símbolos..." "IELBIBLIO") ("&Reconocer plano ya dibujado" "IELRECONOCER")))
    ("--")
    ("&Tablero / centro de carga" "IELTABLERO") ("Tablero de &referencia (otra planta)" "IELTABREF")
    ("&Luminarias" "IELLUM") ("&Apagadores y zonas" "IELAPAG")
    ("Contactos y &salidas" "IELSALIDA") ("--")
    ("Cambiar &datos de salidas" "IELDATOS") ("Actualizar &etiquetas de circuito" "IELETQ")
    ("Res&umen por tablero y circuito" "IELRESUMEN") ("--")
    ("Cuadro de &simbología" "IELSIMBOLOGIA") ("Punto base de apagadores al &centro" "IELCENTRAR")
    ("Textos a&notativos..." "IELANOTATIVO")
    ("--") ("Ayuda" "IELAYUDA")))
(defun iel:menu-llenar (pm l / r sm)
  (setq r 0)
  (foreach it l
    (cond
      ((= (car it) "--") (vla-addseparator pm r))
      ((listp (cadr it))
       (setq sm (vla-addsubmenu pm r (car it)))
       (iel:menu-llenar sm (cadr it)))
      (T (vla-addmenuitem pm r (car it) (strcat "\003\003" (cadr it) " "))))
    (setq r (1+ r))))
(defun iel:menu-construir (barra / mg menus pm r)
  (setq mg (vla-item (vla-get-menugroups *iel-acad*) 0))
  (setq menus (vla-get-menus mg))
  (setq r (vl-catch-all-apply 'vla-item (list menus "IEL Eléctricas")))
  (if (vl-catch-all-error-p r)
    (setq pm (vla-add menus "IEL Eléctricas"))
    (progn
      (setq pm r)
      (while (and (> (vla-get-count pm) 0)
                  (not (vl-catch-all-error-p (vl-catch-all-apply 'vla-delete (list (vla-item pm 0)))))))))
  (iel:menu-llenar pm *iel-menu*)
  (if (and barra (= (vla-get-onmenubar pm) :vlax-false))
    (vla-insertinmenubar pm (vla-get-count (vla-get-menubar *iel-acad*))))
  (iel:reg-put "MENUVER" *iel-ver*)
  pm)
(defun c:IELBARRA ()
  (iel:menu-construir T)
  (setvar "MENUBAR" 1)
  (princ "\nMenú \"IEL Eléctricas\" en la barra de menús.")
  (princ))
(defun iel:menu-al-cargar ()
  (if (/= (iel:reg-get "MENUVER" "") *iel-ver*)
    (progn
      (vl-catch-all-apply 'iel:menu-construir (list T))
      (if (= (getvar "MENUBAR") 0) (setvar "MENUBAR" 1)))))

;;; ---------------------------------------------------------------------------
;;;  Comando principal IEL y ayuda
;;; ---------------------------------------------------------------------------
(defun c:IEL (/ id cmd)
  (setq id (iel:dcl-id))
  (if (not (new_dialog "iel_main" id)) (exit))
  (foreach b '("IELCONFIG" "IELCAPAS" "IELBIBLIO" "IELRECONOCER" "IELBARRA" "IELTABLERO" "IELLUM" "IELAPAG"
               "IELSALIDA" "IELDATOS" "IELETQ" "IELRESUMEN" "IELSIMBOLOGIA" "IELAYUDA")
    (action_tile b (strcat "(setq cmd \"" b "\") (done_dialog 2)")))
  (set_tile "info1" (strcat "Escala 1:" (itoa (fix (iel:esc))) "   Unidades: " (if (= (iel:cfg "UNI" "m") "mm") "mm" "metros")
                            "   Sistema: " (iel:cfg "SISTEMA" "1F-3H")))
  (set_tile "info2" (strcat "Proyecto: " (iel:cfg "PROY" "(sin configurar)") "   Tablero activo: " (iel:tab-act)))
  (set_tile "info3" (strcat "IEL v" *iel-ver* "  -  AutoCAD " (substr (getvar "ACADVER") 1 4)
                            "   Biblioteca: " (cond ((iel:bib-archivo)) ("(símbolos de respaldo)"))))
  (start_dialog)
  (unload_dialog id)
  (if cmd (eval (list (read (strcat "C:" cmd)))))
  (princ))

(defun c:IELAYUDA ()
  (textscr)
  (foreach l
    '("IEL v0.5 - Instalaciones eléctricas en baja tensión"
      ""
      " IELCONFIG      Escala, unidades, altura de texto, sistema y tensiones, datos del proyecto."
      " IELCAPAS       Crea las capas IE- y los estilos de texto."
      " IELBIBLIO      Biblioteca de símbolos (IEL-Simbolos.dwg, con sus bloques) o una propia."
      " IELRECONOCER   Da datos IEL a un plano ya dibujado: luminarias (NOMBRE/ZONA/CTO),"
      "                apagadores (ZONA), contactos (toma el texto TB.15 más cercano) y tableros."
      " IELTABLERO     Tablero con clave (TA, TB...), sistema y de qué tablero se alimenta."
      " IELTABREF      El mismo tablero en otra planta (solo se ve; no cuenta dos veces)."
      " IELLUM         Luminarias: tipo, W, tablero, circuito y zona de apagado."
      " IELAPAG        Apagadores: zona (o Igual a otro, para escalera) y las luminarias que controla."
      " IELSALIDA      Contactos, 220 V, equipos, voz y datos, cajas, varilla de tierra."
      " IELDATOS       Cambia potencia, tablero, circuito, zona o descripción de varias salidas."
      " IELETQ         Vuelve a escribir las etiquetas de circuito (TB.15) de todo el dibujo."
      " IELRESUMEN     Salidas y W por tablero y circuito; guarda <dibujo>_circuitos.csv."
      " IELSIMBOLOGIA  Cuadro SÍMBOLO / CANTIDAD / DESCRIPCIÓN de alumbrado, contactos o fuerza."
      " IELANOTATIVO   Textos anotativos (escala IEL 1:xx en cada ventana): convertir, agregar escala o desactivar."
      " IELCENTRAR     Punto base de apagadores, control de ventilador y fotocelda al centro del círculo."
      "")
    (princ (strcat "\n" l)))
  (princ))

;;; ---------------------------------------------------------------------------
;;;  Al cargar
;;; ---------------------------------------------------------------------------
(vl-catch-all-apply 'iel:menu-al-cargar nil)
(princ (strcat "\nIEL v" *iel-ver* " cargado. Escriba IEL para el menú principal."))
(princ)
