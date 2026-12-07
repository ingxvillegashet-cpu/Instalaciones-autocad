#!/usr/bin/env python3
"""Revisión estructural de AutoLISP: if con más de 3 argumentos, setq impar, while/repeat vacíos, etc."""
import sys, re
def tokenize(t):
    i=0; n=len(t); line=1; out=[]
    while i<n:
        c=t[i]
        if c=='\n': line+=1; i+=1; continue
        if c in ' \t\r': i+=1; continue
        if c==';':
            j=t.find('\n',i); i=n if j<0 else j; continue
        if c=='"':
            j=i+1
            while t[j]!='"':
                if t[j]=='\\': j+=1
                j+=1
            out.append(('S',t[i:j+1],line)); line+=t[i:j+1].count('\n'); i=j+1; continue
        if c in "()'": out.append((c,c,line)); i+=1; continue
        j=i
        while j<n and t[j] not in ' \t\r\n()\'";': j+=1
        out.append(('A',t[i:j],line)); i=j
    return out
def parse(toks):
    stack=[[]]
    for k,v,l in toks:
        if k=='(':
            stack.append([('LINE',l)])
        elif k==')':
            x=stack.pop(); stack[-1].append(x)
        elif k=="'": stack[-1].append(('Q',l))
        else: stack[-1].append(v)
    return stack[0]
errs=[]
def walk(x, quoted=False):
    if not isinstance(x,list): return
    line=x[0][1] if x and isinstance(x[0],tuple) and x[0][0]=='LINE' else '?'
    body=[e for e in x[1:] if not (isinstance(e,tuple))] if x and isinstance(x[0],tuple) and x[0][0]=='LINE' else x
    # handle quote markers: element after ('Q',l) is quoted
    items=x[1:] if x and isinstance(x[0],tuple) and x[0][0]=='LINE' else x
    q=False; elems=[]
    for e in items:
        if isinstance(e,tuple) and e[0]=='Q': q=True; continue
        elems.append((e,q)); q=False
    if not quoted and elems:
        head=elems[0][0] if isinstance(elems[0][0],str) else None
        args=elems[1:]
        if head:
            h=head.lower()
            if h=='if' and not (2<=len(args)<=3): errs.append(f'línea {line}: if con {len(args)} argumentos')
            if h=='setq' and len(args)%2: errs.append(f'línea {line}: setq con número impar de argumentos')
            if h in ('while','repeat','foreach') and len(args)<2: errs.append(f'línea {line}: {h} sin cuerpo')
            if h=='defun' and len(args)>=2 and not isinstance(args[1][0],list): errs.append(f'línea {line}: defun sin lista de argumentos')
            if h=='cond':
                for a,qq in args:
                    if not isinstance(a,list): errs.append(f'línea {line}: cláusula cond no es lista')
            if h=='lambda' and (not args or not isinstance(args[0][0],list)): errs.append(f'línea {line}: lambda sin argumentos')
    for e,qq in elems:
        walk(e, quoted or qq)
for f in sys.argv[1:]:
    t=open(f,encoding='utf-8',errors='replace').read()
    tree=parse(tokenize(t))
    for x in tree: walk(x)
    for e in errs: print(f'{f}: {e}')
    errs.clear()
