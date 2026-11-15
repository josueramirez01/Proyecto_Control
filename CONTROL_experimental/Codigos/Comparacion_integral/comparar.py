import csv
import time
from pathlib import Path
from statistics import mean
from datetime import datetime
import serial

out = Path(__file__).resolve().parents[2] / "Pruebas_experimentales" / "Comparacion_integral" / ("mediciones_" + datetime.now().strftime("%Y%m%d_%H%M%S") + ".csv")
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
        for rep,mode in enumerate("ABBA",1):
            ack(mode,"AJUSTE,"+mode)
            for tag,r in [("inicio",30),("subida35",35),("subida40",40),("subida50",50),("bajada35",35),("retorno",30)]:
                stage(f"{rep}_{mode}_{tag}","P"+str(r),40)
            ack("STOP","OFF")
            time.sleep(4)
finally:
    try:
        print(ack("STOP","OFF"),flush=True)
    finally:
        port.close()

