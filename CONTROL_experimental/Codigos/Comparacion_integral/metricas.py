import csv,sys
from itertools import groupby
from statistics import mean
from math import sqrt
from pathlib import Path
path=Path(sys.argv[1])
with path.open() as f:
    rows=list(csv.DictReader(f))
with path.with_name(path.stem+"_metricas.csv").open("w",newline="") as f:
    w=csv.writer(f)
    w.writerow(["tramo","n","media_grados","RMSE_grados","dentro_3_pct","pico_pico","primera_entrada_3_s","pwm_max"])
    for key,g in groupby(rows,lambda row:row["tramo"]):
        b=list(g)
        start=int(b[0]["tiempo_emisor_ms"])
        end=int(b[-1]["tiempo_emisor_ms"])
        r=float(b[0]["referencia_grados"])
        tail=[float(v["angulo_grados"]) for v in b if int(v["tiempo_emisor_ms"])>=end-20000]
        first=next(((int(v["tiempo_emisor_ms"])-start)/1000 for v in b if abs(float(v["angulo_grados"])-r)<=3),None)
        w.writerow([key,len(b),round(mean(tail),3),round(sqrt(mean((v-r)**2 for v in tail)),3),round(100*mean(abs(v-r)<=3 for v in tail),2),round(max(tail)-min(tail),2),first,max(int(v["pwm"]) for v in b)])
