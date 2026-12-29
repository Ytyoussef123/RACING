#!/usr/bin/env python3
"""Compares two dumps of tests/speed_lab (dump=x.bin) of the same match: every bone of every player at every picture.

    python3 tools/speed/same.py before.bin after.bin      "different 0" = not one number changed
"""
import sys, numpy as np
def rows(p):
    b=np.fromfile(p,dtype=np.uint8); o=0; out=[]
    while o+4<=len(b):
        n=int(b[o:o+4].view(np.uint32)[0]); o+=4
        if o+4*n>len(b): break
        out.append(b[o:o+4*n].view(np.float32)); o+=4*n
    return out
a,b=rows(sys.argv[1]),rows(sys.argv[2]); n=min(len(a),len(b))
worst=0; first=None; diff=0
for i in range(n):
    if len(a[i])!=len(b[i]): print("sizes differ at",i); break
    d=np.nanmax(np.abs(a[i]-b[i]));
    if np.isnan(a[i]).any()!=np.isnan(b[i]).any(): d=9
    if d>0: diff+=1; first=i if first is None else first
    worst=max(worst,d)
print("pictures",len(a),len(b),"different",diff,"first",first,"largest difference",worst)
if first is not None and len(a[first])==len(b[first]):
    w=np.where(a[first]!=b[first])[0]; print("where", w[:12], "of", len(a[first]), a[first][w[:6]], b[first][w[:6]])
