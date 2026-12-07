import sys, ezdxf
from ezdxf import recover
from ezdxf.addons import Importer
from ezdxf.enums import TextEntityAlignment as TA
src,_ = recover.readfile(sys.argv[1]); out=sys.argv[2]
doc = ezdxf.new('R2018', setup=['linetypes'], units=6)
H=doc.header
H['$MEASUREMENT']=1; H['$LUNITS']=2; H['$LUPREC']=3; H['$AUNITS']=0
H['$LTSCALE']=1.0; H['$PSLTSCALE']=1; H['$LWDISPLAY']=1

# ---- capas: (nombre, color, grosor 1/100mm, tipo linea, plot, descripcion)
L=[("EJE-i",1,13,"CENTER2",1,"Ejes de estructura"),
("CONCRETO-i",86,30,"Continuous",1,"Contorno de concreto en corte"),
("ZAPATAS-i",50,35,"Continuous",1,"Zapatas, dados y contratrabes en planta"),
("TRABES-i",7,30,"HIDDEN",1,"Trabes en planta"),
("ARMADURAS Y TRABES -i",5,35,"CENTER2",1,"Eje de trabes"),
("lOSAS-i",2,20,"Continuous",1,"Bordes de losa"),
("MURO BLOCK-i",7,18,"Continuous",1,"Muros de mamposteria"),
("MUROS (ELEVACIONES)-i",2,25,"Continuous",1,"Muros en elevacion"),
("1er PLANO-i",12,40,"Continuous",1,"Corte, primer plano"),
("2do PLANO-i",80,30,"Continuous",1,"Corte, segundo plano"),
("PROYECCION-i",173,9,"HIDDEN",1,"Elementos en proyeccion"),
("ARM_LONGITUDINAL_No.3",2,9,"Continuous",1,"Varilla #3"),
("ARM_LONGITUDINAL_No.4",2,9,"Continuous",1,"Varilla #4"),
("ARM_LONGITUDINAL_No.5",212,9,"Continuous",1,"Varilla #5"),
("ARM_LONGITUDINAL_No.6",30,9,"Continuous",1,"Varilla #6"),
("ARM_LONGITUDINAL_No.8",20,9,"Continuous",1,"Varilla #8"),
("ARM_TRANSVERSAL_No.2",2,9,"Continuous",1,"Estribo #2"),
("ARM_TRANSVERSAL_No.3",4,9,"Continuous",1,"Estribo #3"),
("ARM_TRANSVERSAL_No.4",2,9,"Continuous",1,"Estribo #4"),
("VARILLAS-i",1,15,"Continuous",1,"Varillas en planta"),
("HATCH-i",8,5,"Continuous",1,"Achurados"),
("SIMBOLOGIA-i",1,5,"Continuous",1,"Simbolos, cortes, nubes"),
("COTAS -i",1,15,"Continuous",1,"Cotas"),
("TEXT-i",7,20,"Continuous",1,"Textos"),
("TEXT 2-i",7,20,"Continuous",1,"Etiquetas de elementos"),
("CNOTAS-i",7,35,"Continuous",1,"Notas y tablas (morado)"),
("TITULOS-i",7,35,"Continuous",1,"Titulos de vista"),
("NIVELES 1-i",124,15,"Continuous",1,"Simbolos de nivel"),
("SOLDADURA-i",1,18,"Continuous",1,"Soldadura"),
("REVISIONES-i",1,25,"DASHED",1,"Nubes y triangulos de revision"),
("SOLAPA-i",7,25,"Continuous",1,"Cuadro de referencia"),
("XREF-ARQ-i",252,-3,"Continuous",1,"Referencia arquitectonica"),
("VIEWPORTS-i",190,-3,"Continuous",0,"Ventanas graficas (no imprime)")]
for n,c,lw,lt,p,d in L:
    if lt not in doc.linetypes: lt="Continuous"
    la=doc.layers.add(n, color=c, linetype=lt, lineweight=lw)
    la.dxf.plot=p; la.description=d
doc.layers.get("CNOTAS-i").rgb=(191,64,255)

# ---- estilos de texto
for esc in (5,10,15,20,25,30,40,50,75,100):
    doc.styles.add(f"L-{esc}", font="romans.shx").dxf.height=round(0.0025*esc,5)
doc.styles.add("COTAS", font="romans.shx")
doc.styles.add("TITULOS", font="arial.ttf")
doc.styles.add("NOTAS", font="arial.ttf")

# ---- estilos de cota
def dim(name, esc, lfac, dec):
    s=doc.dimstyles.new(name)
    a=dict(dimscale=esc/1000, dimtxt=2.5, dimasz=1.8, dimexo=1.5, dimexe=1.5, dimgap=0.8,
           dimlfac=lfac, dimdec=dec, dimtad=1, dimtih=0, dimtoh=0, dimtxsty="COTAS",
           dimclrd=256, dimclre=256, dimclrt=256, dimzin=0, dimdsep=ord('.'), dimtfac=1.0,
           dimdli=6.0, dimlunit=2)
    for k,v in a.items(): s.set_dxf_attrib(k,v)
for e in (5,10,15,20,25,30): dim(f"ESC 1-{e}", e, 100, 1)     # secciones y detalles: cm
for e in (50,75,100,200): dim(f"ESC 1-{e}", e, 1, 2)           # plantas: metros
doc.header['$DIMSTYLE']="ESC 1-75"

# ---- bloques importados de GV2B
imp=Importer(src,doc)
mapping={"SOLAPA SM_90x6014":"SOLAPA_DEFAULT","EJEBHR":"EJE","NIV-ALZADO":"NIVEL_ALZADO","NIV-PLANTA":"NIVEL_PLANTA",
 "DET-1":"MARCA_DETALLE","PENDIENTE":"PENDIENTE","3.2.- Cast PB-VG_2A$0$15x15":"CASTILLO_15x15"}
for d in (3,4,5,6,8): mapping[f"2.- Secc-VG_2A$0$D#{d}"]=f"VAR#{d}"
for s in mapping: imp.import_block(s, rename=False)
imp.finalize()
for s,t in mapping.items():
    if s in doc.blocks and s!=t: doc.blocks.rename_block(s,t)


blk=doc.blocks.get("SOLAPA_DEFAULT")
for e in list(blk):
    if e.dxftype()=="TEXT" and e.dxf.text.strip()=="MODEL":
        a=blk.add_attdef("PLANO",insert=e.dxf.insert,text="S-E-101",dxfattribs={"height":e.dxf.height,"style":e.dxf.style,"layer":e.dxf.layer,"color":e.dxf.get("color",256),"prompt":"Clave del plano"})
        a.dxf.halign=e.dxf.get("halign",0); a.dxf.valign=e.dxf.get("valign",0); a.dxf.align_point=e.dxf.get("align_point",e.dxf.insert)
        blk.delete_entity(e)
    elif e.dxftype() in ("TEXT","MTEXT") and "PRINTED" in (e.dxf.text if e.dxftype()=="TEXT" else e.text):
        blk.delete_entity(e)
# ---- bloques nuevos (unidades de papel, mm)
def att(b,tag,prompt,default,ins,h,style="TITULOS",align=TA.LEFT):
    a=b.add_attdef(tag,insert=ins,text=default,dxfattribs={"height":h,"style":style,"layer":"0","prompt":prompt})
    a.set_placement(ins,align=align); return a
b=doc.blocks.new("TITULO_VISTA_BARRA")       # barra "1 | TITULO" estilo EST-0x, 200 mm de largo
W,Hh=200,8
b.add_lwpolyline([(0,0),(W,0),(W,Hh),(0,Hh)],close=True,dxfattribs={"layer":"0","lineweight":35})
b.add_line((9,0),(9,Hh),dxfattribs={"layer":"0","lineweight":35})
att(b,"NUM","Numero de vista","1",(4.5,Hh/2),4.5,align=TA.MIDDLE_CENTER)
att(b,"TITULO","Titulo de la vista","PLANTA ESTRUCTURAL",(12,Hh/2),4.5,align=TA.MIDDLE_LEFT)
att(b,"ESCALA","Escala","ESC. 1:75",(W-2,Hh/2),2.5,align=TA.MIDDLE_RIGHT)
b=doc.blocks.new("TITULO_DETALLE")           # nombre centrado bajo detalles (ALB-4, SECCION 3)
att(b,"TITULO","Nombre del detalle","SECCION 1",(0,0),5.0,align=TA.MIDDLE_CENTER)
att(b,"ESCALA","Escala","ESC. 1:10",(0,-5.5),2.5,align=TA.MIDDLE_CENTER)
b=doc.blocks.new("NOTA_HEX")                 # hexagono de nota importante, 6 mm
import math
pts=[(3.2*math.cos(math.radians(a)),3.2*math.sin(math.radians(a))) for a in range(0,360,60)]
b.add_lwpolyline(pts,close=True,dxfattribs={"layer":"0"})
att(b,"NUM","Numero de nota","1",(0,0),2.5,style="NOTAS",align=TA.MIDDLE_CENTER)
b=doc.blocks.new("REV_TRIANGULO")            # triangulo de revision, 6 mm
b.add_lwpolyline([(-3.5,-2),(3.5,-2),(0,4)],close=True,dxfattribs={"layer":"0","color":1})
att(b,"NUM","Numero de revision","1",(0,-0.2),2.5,style="NOTAS",align=TA.MIDDLE_CENTER)

# ---- layout tipo
lay=doc.layouts.get("Layout1"); doc.layouts.rename("Layout1","S-E-101")
lay.page_setup(size=(914.4,609.6),margins=(0,0,0,0),units="mm",device="DWG To PDF.pc3",
               name="ARCH_full_bleed_D_(36.00_x_24.00_Inches)")
lay.dxf_layout.dxf.current_style_sheet="ARQUITECTONICOS.ctb"
ins=lay.add_blockref("SOLAPA_DEFAULT",(0,0),dxfattribs={"layer":"SOLAPA-i","xscale":0.98468,"yscale":0.98468})
ins.add_auto_attribs({"1":"NOTAS GENERALES","2":"","3":"","4":"","5":"","6":"FECHA","7":"S/E","8":"METROS","9":"CLAVE","PLANO":"S-E-101"})
vp=lay.add_viewport(center=(410,315),size=(780,540),view_center_point=(0,0),view_height=540*75/1000,
                    dxfattribs={"layer":"VIEWPORTS-i"})
t=lay.add_blockref("TITULO_VISTA_BARRA",(25,35),dxfattribs={"layer":"TITULOS-i"})
t.add_auto_attribs({"NUM":"1","TITULO":"PLANTA ESTRUCTURAL","ESCALA":"ESC. 1:75"})
doc.purge() if hasattr(doc,'purge') else None
doc.saveas(out)
print("ok", len(doc.layers), "layers", len(doc.blocks), "blocks", [d.dxf.name for d in doc.dimstyles])
# limpieza de capas importadas con prefijo de xref
d2=ezdxf.readfile(out)
ren={"3.2.- Cast PB-VG_2A$0$HATCH-i":"HATCH-i","3.2.- Cast PB-VG_2A$0$CONCRETO-i":"CONCRETO-i"}
for blk in d2.blocks:
    for e in blk:
        if e.dxf.layer in ren: e.dxf.layer=ren[e.dxf.layer]
for o in ren: d2.layers.remove(o)
d2.saveas(out); print("limpio")
