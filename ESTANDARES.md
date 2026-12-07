# Estándares de dibujo y cálculo de XAVIER

Reglas que XAVIER ya decidió. Todo proyecto de Claude que dibuje o calcule en su AutoCAD las sigue. Si una obra
pide algo distinto, gana lo que diga XAVIER en esa obra.

## Cómo se trabaja con el MCP
- El MCP está instalado en la app de Claude de su PC, no por proyecto. Trabaja sobre el dibujo **abierto y activo**
  en AutoCAD 2027.
- Antes de dibujar: `autocad_estado` para confirmar qué DWG está abierto, la escala y la versión de la API.
- Debe haber **un solo AutoCAD abierto**: con dos, el MCP se conecta al primero.
- Organización: un proyecto de Claude por disciplina y una conversación por obra.
- Cambios a los programas (IHS, IEL, MCP): solo en rama + PR, que XAVIER aprueba (ver `CLAUDE.md`).

## Prohibido: modelador 3D
En su AutoCAD el modelador ACIS/ASM cierra el programa. Nada de 3DSOLID, REGION, BODY, SURFACE; ni BOX, CYLINDER,
EXTRUDE, PRESSPULL, REVOLVE, SWEEP, LOFT, UNION/SUBTRACT/INTERSECT, REGION, SLICE, SECTION, MASSPROP ni BOUNDARY
como región. Achurados y áreas con HATCH/LWPOLYLINE y cálculo propio.

## Hidráulica (IHS)

### Trazo de tuberías
- Del medidor a la válvula general, por fuera del departamento.
- Dentro: AF, AC y RAC en **paquete paralelo a 10 cm** entre ejes, ortogonal, **pegado al paño del muro**
  (primer tubo a ~5 cm del paño). Orden desde el muro: AF, AC, RAC (se puede cambiar para no cruzar tubos).
- Esto es lo de **por omisión**. Cuando XAVIER indique otro recorrido (p. ej. cruzar a media habitación, por
  plafón o por piso), se sigue su indicación.
- Si el retorno no cabe a 10 cm sin pasar encima de las salidas, va por el otro paño del mismo muro.
- Acomodar trazos existentes con `ihs_modificar_tuberia` / `ihs_lote` "modificar" (conserva handle y datos):
  **no borrar y redibujar**.
- Cuidado: si un extremo movido cae a media tubería existente, `ihs_lote` crea una tee y la parte. Mover primero el
  conector del calentador y las troncales, luego los ramales; usar `conectadas: false` con todos los puntos.
- Departamentos iguales: copiar el acomodo del primero por traslado o espejo.

### Rótulos
- Rótulo de grupo (elipse atravesada a las tuberías, como IHSROTULO) en los paquetes, en lugar de etiquetas sueltas.
- Rótulo de equipo (MText de bomba o calentador): uno por equipo. Si quedan dos encimados, adoptar uno y borrar el
  otro (`ihs_rotulos_equipo` / `ihs_rotulo_equipo`). En equipos vecinos, subir uno para que los textos no se encimen.
- Si se pone un símbolo de equipo nuevo, primero calcular y luego adoptar el rótulo viejo.

### Bombas
- El símbolo y el plano llevan el **modelo y HP escogido del catálogo**, no la potencia de cálculo (con ese modelo
  se piden las bombas).
- Bomba sumergible en cisterna cuando no hay espacio: es decisión de XAVIER (TIPO=SUM). Mismo símbolo; el rótulo
  ya dice que es sumergible.
- **Bomba de recirculación**: sobre el tramo de retorno, **pegada al calentador**, nunca a media habitación.

### Calentadores
- Preguntar en cada obra si son de gas o eléctricos. Eléctricos: `ihs_configurar({"CALENER": "ELE"})` y calcular
  dos veces (la primera escoge el modelo, la segunda lo pasa a la memoria).

### Cálculo
- El motor toma **una fuente por sistema**: con dos bombas da «SIN FUENTE». Calcular cada bomba con toda su red
  como zona aparte (`ihs_calcular` con `seleccion`, `zona`, `uso`, `cantidad`, `cisterna`).
- Vivienda: habitantes por departamento con HABDEP (XAVIER usa 4 + 1 de reserva = 5).
- Comercio: por m².

## Estructural
- Hoja ARCH D 36×24", DWG To PDF.pc3 + ARQUITECTONICOS.ctb. Solapa: cambia en cada proyecto; llenar sus
  atributos (por omisión SOLAPA_DEFAULT de la plantilla).
- Modelo en metros. Cotas: secciones y detalles en cm (DIMLFAC 100, 1 decimal); plantas en m (DIMLFAC 1,
  2 decimales). Texto 2.5 mm, estilos romans.shx.
- Títulos de vista: barra «1 | TÍTULO»; detalles pequeños, solo el nombre centrado debajo.
- Capas propias terminan en «-i» (EJE-i, CONCRETO-i, TRABES-i…).
- Series de planos: S-E-0xx notas, 1xx cimentación, 2xx plantas, 3xx detalles típicos, 4xx particulares.
- Prefijos: TCT trabe, CC columna, K castillo, L losa, N nervadura, ZC/ZL/ZA zapatas, DC dado, DL dala.
- Un DWG por proyecto con todas las hojas como layouts nombrados por clave (S-E-101…).
- Plantilla: `estructural/` (DXF para guardar como .dwt).
