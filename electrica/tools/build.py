#!/usr/bin/env python3
"""Construye IEL.lsp (Windows-1252, CRLF) a partir de src/*.lsp y src/iel.dcl, y revisa paréntesis."""
import glob, os, re, sys
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = os.path.join(base, 'src')

def lisp_str(s):
    return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'

def check(text, name):
    """Recorre el código: devuelve lista de formas de nivel superior (línea, primer símbolo)."""
    i, n, depth, line = 0, len(text), 0, 1
    forms, start = [], None
    errs = []
    while i < n:
        c = text[i]
        if c == '\n': line += 1
        if c == ';':
            if text[i:i+2] == ';|':
                j = text.index('|;', i); line += text[i:j].count('\n'); i = j + 2; continue
            j = text.find('\n', i); i = n if j < 0 else j; continue
        if c == '"':
            i += 1
            while text[i] != '"':
                if text[i] == '\\': i += 1
                if text[i] == '\n': line += 1
                i += 1
            i += 1; continue
        if c == '(':
            if depth == 0:
                m = re.match(r'\(\s*([^\s()]+)', text[i:]); start = (line, m.group(1) if m else '?')
            depth += 1
        elif c == ')':
            depth -= 1
            if depth < 0: errs.append(f'{name}:{line}: paréntesis de cierre sobrante'); depth = 0
            elif depth == 0: forms.append(start)
        i += 1
    if depth != 0: errs.append(f'{name}: faltan {depth} paréntesis de cierre (forma iniciada en línea {start[0]})')
    return forms, errs

parts, allerr = [], []
for f in sorted(glob.glob(os.path.join(src, '*.lsp'))):
    t = open(f, encoding='utf-8').read()
    forms, errs = check(t, os.path.basename(f))
    allerr += errs
    bad = [x for x in forms if x[1].lower() not in ('defun', 'setq', 'vl-load-com', 'if', 'princ', 'vl-catch-all-apply')]
    for b in bad: allerr.append(f'{os.path.basename(f)}:{b[0]}: forma de nivel superior inesperada "{b[1]}" (¿paréntesis desbalanceado?)')
    parts.append(f';;; ---- {os.path.basename(f)} ----\n' + t)
dcl = open(os.path.join(src, 'iel.dcl'), encoding='utf-8').read().splitlines()
dcl_lsp = ';;; ---- cuadros de diálogo DCL (embebidos) ----\n(setq *iel-dcl* (list\n' + \
          '\n'.join('  ' + lisp_str(l) for l in dcl) + '))\n'
# DCL antes de la interfaz
idx = next(i for i, p in enumerate(parts) if '70_interfaz' in p.splitlines()[0])
parts.insert(idx, dcl_lsp)
# revisión de llaves DCL
txt = '\n'.join(dcl); txt_nc = re.sub(r'"[^"]*"', '', re.sub(r'//.*', '', txt))
if txt_nc.count('{') != txt_nc.count('}'): allerr.append('iel.dcl: llaves desbalanceadas')
full = '\n'.join(parts)
# funciones iel:* usadas pero no definidas
defs = set(m.lower() for m in re.findall(r'\(defun\s+([^\s(]+)', full))
used = set(m.lower() for m in re.findall(r"[(']\s*(iel:[\w\-#]+)", full))
for u in sorted(used - defs): allerr.append(f'función usada y no definida: {u}')
txt = full.replace('\r\n', '\n').replace('\n', '\r\n')
# AutoCAD 2021 en adelante (2027 incluido): UTF-8.  AutoCAD 2017-2020: Windows-1252.
data = txt.encode('utf-8')
open(os.path.join(base, 'IEL.lsp'), 'wb').write(data)
open(os.path.join(base, 'IEL_AutoCAD2017-2020.lsp'), 'wb').write(txt.encode('cp1252'))
print(f'IEL.lsp: {len(data)//1024} KB, {full.count(chr(10))} líneas, {len(defs)} funciones, comandos: ' +
      ' '.join(sorted(d[2:].upper() for d in defs if d.startswith('c:'))))
for e in allerr: print('ERROR', e)
sys.exit(1 if allerr else 0)
