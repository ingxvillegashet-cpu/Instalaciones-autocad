"""Traducción de datos de Python a texto LISP para la API de IHS.

Solo produce DATOS (cadenas, números, listas, pares punteados); la API de IHS los recibe con APPLY y nunca
los evalúa. Diccionarios -> lista de asociación (("clave" . valor) ...).
"""
from __future__ import annotations

import math
from typing import Any


def _num(v: float) -> str:
    if not math.isfinite(v):
        raise ValueError(f"Número no válido: {v}")
    if float(v).is_integer() and abs(v) < 1e15:
        return f"{v:.1f}"
    s = f"{v:.8f}".rstrip("0")
    return s + "0" if s.endswith(".") else s


def lisp(v: Any) -> str:
    """Valor de Python -> texto LISP."""
    if v is None or v is False:
        return "nil"
    if v is True:
        return "T"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return _num(v)
    if isinstance(v, str):
        limpio = v.replace("\r", " ").replace("\n", " ")
        return '"' + limpio.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, dict):
        # lista como valor: ("k" a b) en vez de ("k" . (a b)); es lo mismo en LISP y no depende del lector
        partes = [f"({lisp(str(k))} {' '.join(lisp(y) for y in x)})" if isinstance(x, (list, tuple)) and x
                  else f"({lisp(str(k))} . {lisp(x)})" for k, x in v.items() if x is not None]
        return "(" + " ".join(partes) + ")"
    if isinstance(v, (list, tuple)):
        return "(" + " ".join(lisp(x) for x in v) + ")"
    raise TypeError(f"Tipo no soportado para LISP: {type(v).__name__}")


def forma(funcion: str, *args: Any) -> str:
    """(funcion arg1 arg2 ...) con funcion de la API de IHS (ihs:api-*) o de IEL (iel:api-*)."""
    if not funcion.startswith(("ihs:api-", "iel:api-")):
        raise ValueError("Solo se llaman funciones ihs:api-* o iel:api-*")
    return "(" + " ".join([funcion] + [lisp(a) for a in args]) + ")"


def opciones(**kw: Any) -> dict:
    """Quita las opciones que vienen en None para que la API use sus valores por omisión."""
    return {k: v for k, v in kw.items() if v is not None}
