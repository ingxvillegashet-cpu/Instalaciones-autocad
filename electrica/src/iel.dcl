// IEL - cuadros de diálogo (se escriben a un archivo temporal al cargar IEL.lsp)
ielbtn : button { fixed_width = true; width = 36; }

iel_main : dialog {
  label = "IEL - Instalaciones Eléctricas en Baja Tensión";
  : row {
    : column {
      : boxed_column { label = "Proyecto";
        : ielbtn { key = "IELCONFIG";   label = "Configurar proyecto..."; }
        : ielbtn { key = "IELCAPAS";    label = "Crear capas y estilos"; }
        : ielbtn { key = "IELBIBLIO";   label = "Biblioteca de símbolos..."; }
        : ielbtn { key = "IELRECONOCER"; label = "Reconocer plano ya dibujado"; }
        : ielbtn { key = "IELBARRA";    label = "Agregar menú IEL a la barra"; }
      }
      : boxed_column { label = "Dibujar";
        : ielbtn { key = "IELTABLERO";  label = "Tablero / centro de carga..."; }
        : ielbtn { key = "IELLUM";      label = "Luminarias..."; }
        : ielbtn { key = "IELAPAG";     label = "Apagadores y zonas..."; }
        : ielbtn { key = "IELSALIDA";   label = "Contactos y salidas..."; }
      }
    }
    : column {
      : boxed_column { label = "Datos";
        : ielbtn { key = "IELDATOS";    label = "Cambiar datos de salidas..."; }
        : ielbtn { key = "IELETQ";      label = "Actualizar etiquetas de circuito"; }
        : ielbtn { key = "IELRESUMEN";  label = "Resumen por tablero y circuito"; }
      }
      : boxed_column { label = "Documentación";
        : ielbtn { key = "IELSIMBOLOGIA"; label = "Cuadro de simbología"; }
      }
      : boxed_column { label = "Próximas etapas";
        : text { label = "2: circuitos automáticos, balanceo, cuadro de cargas"; }
        : text { label = "3: cálculo NOM (calibre, ITM, caída, tierra)"; }
        : text { label = "4: canalización y cédula de cableado"; }
      }
      : ielbtn { key = "IELAYUDA"; label = "Ayuda"; }
    }
  }
  : text { key = "info1"; width = 70; }
  : text { key = "info2"; width = 70; }
  : text { key = "info3"; width = 70; }
  cancel_button;
}

iel_cfg : dialog {
  label = "IEL - Configurar proyecto";
  width = 90;
  : row {
    : boxed_column { label = "Dibujo";
      : popup_list { key = "esc"; label = "Escala del plano 1:"; width = 30; }
      : popup_list { key = "uni"; label = "Unidades de dibujo"; width = 30; }
      : edit_box { key = "txh"; label = "Altura de texto (mm de papel)"; edit_width = 6; }
      : edit_box { key = "fsimb"; label = "Factor de tamaño de símbolos"; edit_width = 6; }
      : edit_box { key = "sepcto"; label = "Separador del circuito (TB.15)"; edit_width = 3; }
      : toggle { key = "rgb"; label = "Capas en True Color (RGB)"; }
    }
    : boxed_column { label = "Alimentación";
      : text { label = "Sistema por omisión"; }
      : popup_list { key = "sis"; width = 36; fixed_width = true; }
      : edit_box { key = "vfn"; label = "Tensión fase-neutro (V)"; edit_width = 6; }
      : edit_box { key = "vff"; label = "Tensión entre fases (V)"; edit_width = 6; }
    }
  }
  : boxed_column { label = "Datos del proyecto (cajetín y memoria)";
    : edit_box { key = "PROY"; label = "Proyecto"; edit_width = 50; }
    : edit_box { key = "UBIC"; label = "Ubicación"; edit_width = 50; }
    : edit_box { key = "PROP"; label = "Propietario"; edit_width = 50; }
    : edit_box { key = "DISENO"; label = "Diseñó"; edit_width = 50; }
  }
  ok_cancel;
}

iel_lista : dialog {
  label = "IEL";
  : text { key = "tit"; width = 70; }
  : list_box { key = "lst"; height = 20; width = 100; tabs = "10 22 30 42"; }
  : text { key = "info"; width = 90; }
  ok_cancel;
}

iel_bib : dialog {
  label = "IEL - Biblioteca de símbolos";
  : text { key = "file"; width = 80; }
  : list_box { key = "lst"; label = "Bloques de la biblioteca"; height = 20; width = 50; }
  : row {
    : button { key = "otra"; label = "Elegir otra biblioteca (DWG)..."; }
    : button { key = "ins"; label = "Insertar el bloque"; }
    cancel_button;
  }
}
