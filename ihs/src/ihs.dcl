// IHS - cuadros de diálogo (se escriben a un archivo temporal al cargar IHS.lsp)
ihsbtn : button { fixed_width = true; width = 34; }

ihs_main : dialog {
  label = "IHS - Instalaciones Hidrosanitarias, Pluviales y Gas";
  : row {
    : column {
      : boxed_column { label = "Proyecto";
        : ihsbtn { key = "IHSCONFIG";  label = "Configurar proyecto..."; }
        : ihsbtn { key = "IHSCAPAS";   label = "Crear capas, estilos y acotación"; }
        : ihsbtn { key = "IHSCAJETIN"; label = "Marco y cajetín"; }
        : ihsbtn { key = "IHSBIBLIO";  label = "Mi biblioteca de bloques..."; }
        : ihsbtn { key = "IHSNIVELES"; label = "Marcos de planta (niveles)..."; }
        : ihsbtn { key = "IHSBARRA";   label = "Agregar menú IHS a la barra"; }
      }
      : boxed_column { label = "Tuberías";
        : ihsbtn { key = "IHSTUB";     label = "Dibujar tubería..."; }
        : ihsbtn { key = "IHSASIGNAR"; label = "Asignar / modificar datos..."; }
        : ihsbtn { key = "IHSETQ";     label = "Etiquetar tubería"; }
        : ihsbtn { key = "IHSFLUJO";   label = "Flecha de sentido de flujo"; }
        : ihsbtn { key = "IHSACTETQ";  label = "Actualizar etiquetas"; }
        : ihsbtn { key = "IHSCURVAR";  label = "Doblar PEX / multicapa"; }
        : ihsbtn { key = "IHSINFO";    label = "Información de tubería"; }
        : ihsbtn { key = "IHSISO";     label = "Isométrico..."; }
        : ihsbtn { key = "IHSQUITAR";  label = "Quitar etiqueta, flecha o nicho"; }
        : ihsbtn { key = "IHSACOMODAR"; label = "Acomodar textos encimados"; }
        : ihsbtn { key = "IHSCOPIAR";  label = "Copiar instalación (departamentos)"; }
        : ihsbtn { key = "IHSESPEJO";  label = "Reflejar instalación (espejo)"; }
        : ihsbtn { key = "IHSCLAVE";   label = "Clave de departamento en muebles"; }
        : ihsbtn { key = "IHSMONTANTE"; label = "Clave de montantes (varios)"; }
      }
    }
    : column {
      : boxed_column { label = "Elementos";
        : ihsbtn { key = "IHSSIMB";    label = "Insertar símbolo..."; }
        : ihsbtn { key = "IHSMUEBLE";  label = "Salida a mueble (UM / UD)..."; }
        : ihsbtn { key = "IHSAPARATO"; label = "Aparato de gas..."; }
        : ihsbtn { key = "IHSBOMBA";   label = "Datos de bombeo"; }
        : ihsbtn { key = "IHSEQUIPO";  label = "Datos de calentador / toma"; }
        : ihsbtn { key = "IHSCISTERNA"; label = "Cisterna a contorno real"; }
        : ihsbtn { key = "IHSNICHO";   label = "Nicho de medidores"; }
        : ihsbtn { key = "IHSREG";     label = "Registro sanitario"; }
        : ihsbtn { key = "IHSNIV";     label = "Nivel (NPT, NA, NT...)"; }
        : ihsbtn { key = "IHSNIVTUB";  label = "Niveles de arrastre en drenaje"; }
        : ihsbtn { key = "IHSPERFIL";  label = "Corte longitudinal sanitario"; }
      }
      : boxed_column { label = "Cálculo";
        : ihsbtn { key = "IHSCALCAF";  label = "Hidráulico (Hunter)"; }
        : ihsbtn { key = "IHSCALCSAN"; label = "Sanitario (unidades de descarga)"; }
        : ihsbtn { key = "IHSCALCPLU"; label = "Pluvial"; }
        : ihsbtn { key = "IHSCALCGAS"; label = "Gas L.P. (fórmula de Pole)"; }
      }
      : boxed_column { label = "Motor Instalaciones NTC";
        : ihsbtn { key = "IHSNUDOS";    label = "Nudos (tees) y puntos de revisión"; }
        : ihsbtn { key = "IHSCALCULAR"; label = "CALCULAR TODO y regresar diámetros"; }
        : ihsbtn { key = "IHSMOTOR";    label = "Ubicar motor de cálculo..."; }
      }
    }
    : column {
      : boxed_column { label = "Documentación del plano";
        : ihsbtn { key = "IHSSIMBOLOGIA"; label = "Cuadro de simbología"; }
        : ihsbtn { key = "IHSNOTAS";      label = "Notas generales"; }
        : ihsbtn { key = "IHSTABLAS";     label = "Tablas de referencia"; }
        : ihsbtn { key = "IHSCEDULA";     label = "Cédula de materiales"; }
        : ihsbtn { key = "IHSREVISION";   label = "Recuadro de revisión"; }
        : ihsbtn { key = "IHSANOTATIVO";  label = "Textos y símbolos anotativos"; }
        : ihsbtn { key = "IHSCOLORES";    label = "Colores RGB de capas"; }
        : ihsbtn { key = "IHSAYUDA";      label = "Ayuda / lista de comandos"; }
      }
      : boxed_column { label = "Proyecto actual";
        : text { key = "info1"; width = 34; }
        : text { key = "info2"; width = 34; }
        : text { key = "info3"; width = 34; }
      }
      spacer_1;
      : button { key = "cancel"; label = "Cerrar"; is_cancel = true; fixed_width = true; width = 14; alignment = centered; }
    }
  }
}

ihs_cfg : dialog {
  label = "IHS - Configuración del proyecto";
  : row {
    : boxed_column { label = "Dibujo y criterios";
      : popup_list { key = "esc";  label = "Escala del plano  1:"; edit_width = 10; }
      : popup_list { key = "uni";  label = "Unidades del dibujo"; edit_width = 14; }
      : popup_list { key = "dfmt"; label = "Formato de diámetros"; edit_width = 14; }
      : edit_box   { key = "txh";  label = "Altura de texto (mm en papel)"; edit_width = 6; }
      : edit_box   { key = "napfx"; label = "Prefijo nivel de arrastre"; edit_width = 6; }
      : popup_list { key = "umc";  label = "Criterio de unidades mueble"; edit_width = 18; }
      : edit_box   { key = "lluvia"; label = "Intensidad de lluvia (mm/h)"; edit_width = 6; }
      : edit_box   { key = "apb";  label = "m2 de azotea por bajada Ø100"; edit_width = 6; }
      : edit_box   { key = "gasconx"; label = "% long. extra por conexiones (gas)"; edit_width = 6; }
      : toggle     { key = "gasmed"; label = "Instalación de gas con medidor"; }
      : toggle     { key = "gasren"; label = "Gas baja presión con Renouard (no NOM; normal: Dr. Pole)"; }
      : edit_box   { key = "desp"; label = "% desperdicio en cédula"; edit_width = 6; }
      : toggle     { key = "rgb";  label = "Colores True Color (RGB) en capas"; }
      : toggle     { key = "anot"; label = "Textos y símbolos anotativos"; }
    }
    : boxed_column { label = "Cálculo con Instalaciones NTC";
      : edit_box { key = "pminproy"; label = "Presión mínima en muebles (m.c.a.)"; edit_width = 6; }
      : edit_box { key = "habdep";   label = "Habitantes por departamento"; edit_width = 6; }
      : edit_box { key = "ndep";     label = "Departamentos (0 = contar claves)"; edit_width = 6; }
      : edit_box { key = "dotacion"; label = "Dotación (l/hab/día)"; edit_width = 6; }
      : edit_box { key = "diasres";  label = "Días de reserva (cisterna)"; edit_width = 6; }
      : text { key = "ndepinfo"; width = 40; }
      : text { label = "Presión 0 = la mínima de cada mueble."; }
      : text { label = "Habitantes 0 = el valor del programa."; }
      : button { key = "crit"; label = "Criterios de cálculo..."; }
    }
    : boxed_column { label = "Datos para el cajetín";
      : edit_box { key = "PROY";  label = "Proyecto / obra"; edit_width = 36; }
      : edit_box { key = "UBIC";  label = "Ubicación"; edit_width = 36; }
      : edit_box { key = "PROP";  label = "Propietario / cliente"; edit_width = 36; }
      : edit_box { key = "EMPRESA"; label = "Empresa / despacho"; edit_width = 36; }
      : edit_box { key = "PROYECTISTA"; label = "Proyectó"; edit_width = 36; }
      : edit_box { key = "CED";   label = "Cédula profesional"; edit_width = 36; }
      : edit_box { key = "DRO";   label = "D.R.O. / corresponsable"; edit_width = 36; }
      : edit_box { key = "CONTACTO"; label = "Teléfono / correo"; edit_width = 36; }
      : edit_box { key = "DIB";   label = "Dibujó"; edit_width = 36; }
      : edit_box { key = "REV";   label = "Revisó"; edit_width = 36; }
      : edit_box { key = "APR";   label = "Aprobó"; edit_width = 36; }
      : edit_box { key = "FECHA"; label = "Fecha"; edit_width = 36; }
      : edit_box { key = "FASE";  label = "Etapa / fase"; edit_width = 36; }
      : edit_box { key = "CLAVE"; label = "Clave de plano"; edit_width = 36; }
    }
  }
  ok_cancel;
}

ihs_tub : dialog {
  label = "IHS - Datos de tubería";
  : text { key = "tit"; width = 50; }
  : boxed_column {
    : text { key = "cinfo"; label = "Marque lo que quiere cambiar (al modificar se deja lo demás como está)"; }
    : row { : popup_list { key = "sis"; label = "Sistema"; edit_width = 34; } : toggle { key = "c_sis"; label = ""; width = 3; fixed_width = true; } }
    : row { : popup_list { key = "mat"; label = "Material"; edit_width = 34; } : toggle { key = "c_mat"; label = ""; width = 3; fixed_width = true; } }
    : row { : popup_list { key = "dia"; label = "Diámetro nominal"; edit_width = 34; } : toggle { key = "c_dia"; label = ""; width = 3; fixed_width = true; } }
    : toggle { key = "fijo"; label = "Diámetro fijo (el cálculo no lo cambia; p. ej. albañal de 6 pulg.)"; }
    : row { : popup_list { key = "via"; label = "Trayectoria"; edit_width = 34; } : toggle { key = "c_via"; label = ""; width = 3; fixed_width = true; } }
    : row { : edit_box   { key = "pend"; label = "Pendiente (%)"; edit_width = 8; } : toggle { key = "c_pend"; label = ""; width = 3; fixed_width = true; } }
  }
  : boxed_row { label = "Clasificación del tramo";
    : popup_list { key = "tramo"; label = "Tipo"; edit_width = 30; }
    : toggle { key = "c_tramo"; label = ""; width = 3; fixed_width = true; }
    : edit_box   { key = "clave"; label = "Depto."; edit_width = 8; }
    : toggle { key = "c_clave"; label = ""; width = 3; fixed_width = true; }
  }
  : toggle { key = "etq"; label = "Etiquetar tramos automáticamente"; }
  : toggle { key = "flu"; label = "Flechas de sentido de flujo (dibuje en el sentido del flujo)"; }
  : toggle { key = "lon"; label = "Poner la longitud del tramo (L= m) abajo del tubo, en todo el plano"; }
  : boxed_column { label = "PEX y multicapa";
    : popup_list { key = "giro"; label = "Cambios de dirección"; edit_width = 30; }
    : toggle { key = "cal"; label = "Doblado en caliente (radio menor, solo PEX-a)"; }
  }
  : text { key = "info"; width = 50; }
  ok_cancel;
}

ihs_simb : dialog {
  label = "IHS - Insertar símbolo";
  : popup_list { key = "cat"; label = "Categoría"; edit_width = 30; }
  : list_box { key = "lst"; height = 16; width = 52; }
  ok_cancel;
}

ihs_aviso : dialog {
  label = "IHS - Revisar";
  : text { key = "tit"; width = 80; }
  : list_box { key = "lst"; height = 10; width = 90; }
  : text { key = "ins1"; width = 90; }
  : text { key = "ins2"; width = 90; }
  : row {
    : button { key = "accion"; label = "Corregir"; is_default = true; width = 24; }
    : button { key = "seguir"; label = "Seguir sin cambiar"; width = 24; }
    : button { key = "cancel"; label = "Cancelar"; is_cancel = true; width = 14; }
  }
}

ihs_bombas : dialog {
  label = "IHS - Bombas que cumplen";
  : text { key = "tit"; width = 110; }
  : text { key = "req"; width = 110; }
  : list_box { key = "hdr"; height = 2; width = 120; tabs = "38 48 60 68 78 86 94"; is_enabled = false; }
  : list_box { key = "lst"; height = 9; width = 120; tabs = "38 48 60 68 78 86 94"; }
  : text { key = "info1"; width = 110; }
  : text { key = "info2"; width = 110; }
  : row {
    : button { key = "accept"; label = "Usar la marcada"; is_default = true; width = 18; }
    : button { key = "cancel"; label = "Dejar la primera"; is_cancel = true; width = 18; }
  }
}

ihs_lista : dialog {
  label = "IHS";
  : text { key = "tit"; width = 60; }
  : list_box { key = "lst"; height = 18; width = 70; tabs = "38 46 54 62"; }
  : text { key = "info"; width = 60; }
  ok_cancel;
}

ihs_bib : dialog {
  label = "IHS - Mi biblioteca de bloques";
  : text { key = "file"; width = 70; }
  : row {
    : list_box { key = "lst"; label = "Bloques de la biblioteca"; height = 20; width = 40; }
    : column {
      : popup_list { key = "simb"; label = "Equivale al símbolo IHS:"; edit_width = 36; }
      : text { key = "info"; width = 40; }
      : button { key = "asg"; label = "Asignar equivalencia"; }
      : button { key = "ins"; label = "Insertar bloque seleccionado"; }
      : button { key = "cambiar"; label = "Cambiar archivo de biblioteca"; }
      spacer_1;
      : text { value = "Con una equivalencia, IHS usará su bloque"; }
      : text { value = "en lugar del suyo (simbología, cédula, etc.)."; }
      spacer_1;
      : button { key = "cancel"; label = "Cerrar"; is_cancel = true; }
    }
  }
}

ihs_crit : dialog {
  label = "IHS - Criterios de cálculo";
  : popup_list { key = "grp"; label = "Grupo"; edit_width = 44; }
  : list_box { key = "lst"; width = 100; height = 20; tabs = "64 80"; tab_truncate = true; }
  : row {
    : edit_box { key = "val"; label = "Valor"; edit_width = 14; }
    : button { key = "cambiar"; label = "Cambiar"; fixed_width = true; }
    : button { key = "omision"; label = "Valor por omisión"; fixed_width = true; }
    : button { key = "todos"; label = "Todos por omisión"; fixed_width = true; }
  }
  : text { key = "info"; width = 100; }
  : text { label = "* = cambiado en este dibujo. Se guardan en el DWG y se usan en IHSCALCULAR."; }
  ok_cancel;
}
