"""Recalcula métricas publicadas y genera figuras, sin conectar al montaje."""
from pathlib import Path
import json, re
import numpy as np
import pandas as pd
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

ROOT=Path(__file__).resolve().parents[2]
DATA=ROOT/'CONTROL_experimental/Pruebas_experimentales'
OUT=ROOT/'Validacion_final'
REPORT=ROOT/'Informe_control_PID'
OUT.mkdir(exist_ok=True)
records=[]
published=pd.read_csv(DATA/'Tres_controladores/Resultados/metricas_por_tramo.csv')
for file in sorted((DATA/'Tres_controladores').glob('*_completo.csv')):
    d=pd.read_csv(file)
    assert len(d)==804 and (np.diff(d.tiempo_ms)>0).all()
    assert np.max(np.abs(d.error_deg-(d.referencia_deg-d.angulo_deg)))<0.021
    for tramo,q in d.groupby('tramo'):
        t=(q.tiempo_ms-q.tiempo_ms.iloc[0])/1000
        e=q.error_deg.to_numpy();final=t>=t.iloc[-1]-5
        rmse=float(np.sqrt(np.mean(e[final]**2)))
        old=published[(published.archivo==file.name)&(published.tramo==tramo)].iloc[0]
        assert abs(rmse-old.RMSE_final_deg)<1e-8
        records.append({'archivo':file.name,'tramo':int(tramo),'rmse_final':rmse})

fig,axes=plt.subplots(3,1,figsize=(9,7.5),sharex=True,constrained_layout=True)
close=DATA/'Adelanto_5cm'
sources=[('PID','20261114_180545_equilibrio_pid_repeticion_completo.csv','#167cac'),('Adelanto','20261114_180354_original_completo.csv','#d17e25'),('Atraso','atraso_5cm_20261114.csv','#21876d')]
summary=[]
for name,file,color in sources:
    d=pd.read_csv(close/file);d=d[d.activo==1]
    t=(d.tiempo_ms-d.tiempo_ms.iloc[0])/1000; f=t>=t.iloc[-1]-10
    summary.append({'controlador':name,'muestras_activas':len(d),'duracion_s':float(t.iloc[-1]),'media_final':float(d.angulo_deg[f].mean()),'error_final':float(d.error_deg[f].mean()),'rmse_final':float(np.sqrt(np.mean(d.error_deg[f]**2)))})
    for ax,col in zip(axes,['angulo_deg','error_deg','pwm']):ax.plot(t,d[col],label=name,color=color,lw=1.2)
axes[0].axhline(30,color='black',ls='--',lw=1,label='Referencia')
axes[1].axhspan(-2,2,color='gray',alpha=.12,label='Banda de ±2°')
for ax,ylabel in zip(axes,['Ángulo (°)','Error (°)','PWM (cuentas)']):ax.set_ylabel(ylabel);ax.grid(alpha=.25);ax.legend(loc='upper right',ncol=2,fontsize=8)
axes[-1].set_xlabel('Tiempo desde la primera muestra activa (s)')
fig.savefig(REPORT/'comparacion_5cm.png',dpi=180);plt.close(fig)

lines=(DATA/'pruebas PWM/PWM 178.txt').read_text(encoding='utf-8-sig').splitlines()
numeric=[]
for line in lines:
    try:
        vals=[float(x) for x in line.split(',')]
        if len(vals)==3:numeric.append(vals)
    except ValueError:pass
a=np.asarray(numeric);tail=a[int(.7*len(a)):]
assert len(a)>0
p178={'muestras':len(a),'media_final':float(tail[:,1].mean()),'desviacion_final':float(tail[:,1].std(ddof=1)),'pwm_final':np.unique(tail[:,2]).tolist()}
result={'resultado':'APROBADO','tramos_comprobados':len(records),'muestras_comparacion':6*804,'comparacion_5cm':summary,'PWM178':p178,'alcance':'Reanálisis de registros existentes; no nuevas adquisiciones físicas.'}
(OUT/'auditoria_numerica.json').write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(result,ensure_ascii=True))
