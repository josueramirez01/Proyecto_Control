"""Captura un escalón a distancia fija indicada por el operador."""
import csv
import sys
import time
from pathlib import Path
from datetime import datetime
from statistics import mean
import serial


def ejecutar(puerto, etiqueta, controlador=2, referencia=30):
    carpeta=Path(__file__).resolve().parents[1]/'Pruebas_experimentales'/'Adelanto_5cm'
    carpeta.mkdir(parents=True,exist_ok=True)
    archivo=carpeta/(datetime.now().strftime('%Y%m%d_%H%M%S')+'_'+etiqueta+'_parcial.csv')
    filas=[]
    with serial.Serial(puerto,115200,timeout=.15) as s:
        def enviar(c): s.write((c+'\n').encode())
        def leer():
            l=s.readline().decode(errors='replace').strip()
            if 'Fallo' in l or 'detenido' in l: raise RuntimeError(l)
            p=l.split(',')
            if len(p)==7 and p[0].isdigit(): return list(map(float,p))
        try:
            time.sleep(1.5)
            enviar('STOP');enviar('CSV');enviar(f'CTRL={controlador}');enviar(str(referencia))
            limite=time.monotonic()+15
            reposo=0
            while reposo<10:
                if time.monotonic()>limite: raise RuntimeError('No se confirmó reposo')
                m=leer()
                reposo=reposo+1 if m and m[1]==controlador and m[2]==0 and abs(m[4])<3 and m[6]==0 else 0
            with archivo.open('x',newline='') as f:
                w=csv.writer(f);w.writerow(['tiempo_ms','controlador','activo','referencia_deg','angulo_deg','error_deg','pwm'])
                enviar('START');inicio=ultimo=ping=time.monotonic()
                while time.monotonic()-inicio<35:
                    ahora=time.monotonic()
                    if ahora-ping>.3: enviar('PING');ping=ahora
                    if ahora-ultimo>1.3: raise RuntimeError('Sin telemetría activa')
                    m=leer()
                    if not m or m[1]!=controlador or m[2]!=1: continue
                    ultimo=time.monotonic();w.writerow(m);filas.append(m)
                    if abs(m[4])>65: raise RuntimeError('Ángulo fuera de ventana')
                    if ahora-inicio>4 and max(r[4] for r in filas)<5: raise RuntimeError('La puerta no responde')
                    if len(filas)%50==0: f.flush();print('muestra',len(filas),'angulo',m[4],'PWM',m[6],flush=True)
            archivo.rename(archivo.with_name(archivo.name.replace('_parcial','_completo')))
            final=[r for r in filas if r[0]>=filas[-1][0]-10000]
            print('RESULTADO',{'angulo':mean(r[4] for r in final),'error':mean(r[5] for r in final),'pwm':mean(r[6] for r in final),'pico_pico':max(r[4] for r in final)-min(r[4] for r in final),'maximo':max(r[4] for r in filas)},flush=True)
        finally:
            enviar('STOP');fin=time.monotonic()+2
            while time.monotonic()<fin:
                m=leer()
                if m and m[2]==0 and m[6]==0: print('Parada confirmada',flush=True);break
            else: raise RuntimeError('Sin confirmación de parada')


if __name__=='__main__':
    ejecutar(sys.argv[1],sys.argv[2],int(sys.argv[3]) if len(sys.argv)>3 else 2)
