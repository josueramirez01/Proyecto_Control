import csv
import time
from pathlib import Path
from statistics import mean
from datetime import datetime
import serial

out = Path(__file__).resolve().parents[2] / "Pruebas_experimentales" / "Banco_multireferencia" / ("mediciones_" + datetime.now().strftime("%Y%m%d_%H%M%S") + ".csv")
port = serial.Serial("COM9", 115200, timeout=.2)

def send(s):
    port.write((s+"\n").encode())

def line():
    return port.readline().decode(errors="replace").strip()

def ack(cmd, reply):
    send(cmd)
    deadline = time.monotonic()+2
    while time.monotonic()<deadline:
        msg = line()
        if msg.startswith(reply):
            return msg
    raise RuntimeError("Sin respuesta a "+cmd)

def stage(label, cmd, seconds):
    ack(cmd, "OK,"+cmd)
    rows = []
    start = time.monotonic()
    ping = start
    last = start
    while time.monotonic()-start < seconds:
        now = time.monotonic()
        if now-ping>=.35:
            send("PING")
            ping=now
        msg = line()
        if now-last > 1.2:
            raise RuntimeError("Perdida de telemetria")
        if not msg.startswith("M,"):
            continue
        _,ms,mode,r,y,u = msg.split(",")
        y,u=float(y),int(u)
        if abs(y)>65:
            raise RuntimeError("Angulo fuera del ensayo")
        last = time.monotonic()
        rows.append((int(ms),y,u))
        writer.writerow([label,ms,mode,r if mode=="P" else "",y,u])
        if len(rows)%10==0:
            file.flush()
        if cmd=="P30" and len(rows)==40 and max(v[1] for v in rows)<5:
            raise RuntimeError("La puerta no responde al arranque")
    file.flush()
    tail=[v for v in rows if v[0]>=rows[-1][0]-20000]
    ym=mean(v[1] for v in tail)
    um=mean(v[2] for v in tail)
    span=max(v[1] for v in tail)-min(v[1] for v in tail)
    print(label,len(rows),round(ym,2),round(um,2),round(span,2),flush=True)
    return ym,um,span

try:
    time.sleep(2)
    print(ack("INFO","BANCO,1,1,"),flush=True)
    with out.open("x",newline="") as file:
        writer=csv.writer(file)
        writer.writerow(["tramo","tiempo_emisor_ms","modo","referencia_grados","angulo_grados","pwm"])
        print(out,flush=True)
        measured={}
        for tag,r in [("inicio",30),("subida35",35),("subida40",40),("bajada35",35),("retorno",30)]:
            measured[tag]=stage(tag,"P"+str(r),40)
            if tag=="subida35" and measured[tag][2]>15:
                measured["retorno"]=stage("retorno","P30",40)
                break
        tag="subida35"
        if "subida40" in measured and measured["subida40"][2]>measured[tag][2]+1:
            tag="subida40"
        target=35 if tag=="subida35" else 40
        u=round(measured[tag][1])
        if 155<=u<=235:
            y,_,_=stage("fijo_"+str(u),"U"+str(u),40)
            if abs(y-target)>1.5:
                u=max(155,min(235,u+max(-8,min(8,round((target-y)/.25)))))
                stage("fijo_ajustado","U"+str(u),40)
            for label,delta in [("incremento",5),("regreso1",0),("decremento",-5),("regreso2",0)]:
                stage(label,"U"+str(u+delta),20)
finally:
    try:
        print(ack("STOP","OFF"),flush=True)
    finally:
        port.close()
