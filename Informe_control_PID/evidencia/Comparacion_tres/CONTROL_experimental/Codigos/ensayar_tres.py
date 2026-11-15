import csv
import sys
import time
from datetime import datetime
from pathlib import Path

import serial


def ensayar(puerto, ctrl, rep):
    carpeta = Path(__file__).resolve().parents[1] / "Pruebas_experimentales" / "Tres_controladores"
    carpeta.mkdir(parents=True, exist_ok=True)
    archivo = carpeta / (datetime.now().strftime("%Y%m%d_%H%M%S") + f"_r{rep}_c{ctrl}_parcial.csv")
    with serial.Serial(puerto, 115200, timeout=0.25) as serie:
        def enviar(texto):
            serie.write((texto + "\n").encode())

        def muestra():
            linea = serie.readline().decode(errors="replace").strip()
            if "detenido" in linea or "Fallo" in linea:
                raise RuntimeError(linea)
            campos = linea.split(",")
            if len(campos) == 7 and campos[0].isdigit():
                return [int(campos[0]), int(campos[1]), int(campos[2]),
                        float(campos[3]), float(campos[4]), float(campos[5]), int(campos[6])]

        time.sleep(2)
        try:
            enviar("STOP")
            enviar("CSV")
            with archivo.open("x", newline="") as f:
                w = csv.writer(f)
                w.writerow(["repeticion","tramo","tiempo_ms","controlador","activo",
                            "referencia_deg","angulo_deg","error_deg","pwm"])
                enviar(f"CTRL={ctrl}")
                enviar("30")
                limite = time.monotonic()+25
                reposo = 0
                while reposo < 15:
                    if time.monotonic() > limite:
                        raise RuntimeError("Sin confirmacion de reposo, tara o seleccion")
                    m = muestra()
                    reposo = reposo+1 if m and m[1:4]==[ctrl,0,30] and abs(m[4])<3 and m[6]==0 else 0
                enviar("START")
                for tramo, ref in enumerate((30,40,50,30), 1):
                    enviar(str(ref))
                    primero = None
                    ultimo = ping = time.monotonic()
                    maximo = 0
                    sin_respuesta = 0
                    while True:
                        ahora = time.monotonic()
                        if ahora-ping > .3:
                            enviar("PING")
                            ping = ahora
                        if ahora-ultimo > 1.3:
                            raise RuntimeError("Sin muestras activas para el tramo")
                        m = muestra()
                        if not m or m[1:4] != [ctrl,1,ref]:
                            continue
                        ultimo = time.monotonic()
                        if primero is None:
                            primero = m[0]
                        w.writerow([rep,tramo,*m])
                        maximo = max(maximo,m[4])
                        sin_respuesta = sin_respuesta+1 if m[4]<5 and m[6]>=200 else 0
                        if sin_respuesta>=25:
                            raise RuntimeError("Sin respuesta angular con mando elevado")
                        if abs(m[4])>65 or (tramo==1 and m[0]-primero>4000 and maximo<5):
                            raise RuntimeError("Respuesta del banco fuera del intervalo esperado")
                        if m[0]-primero >= 20000:
                            break
                    f.flush()
                    print(rep, ctrl, tramo, ref, m[4], flush=True)
                enviar("STOP")
            archivo.rename(archivo.with_name(archivo.name.replace("_parcial","_completo")))
        finally:
            enviar("STOP")
            limite = time.monotonic()+2
            while time.monotonic()<limite:
                m = muestra()
                if m and m[2]==0 and m[6]==0:
                    print("Parada confirmada", flush=True)
                    break
            else:
                raise RuntimeError("Sin confirmacion final de parada")


if __name__ == "__main__":
    faltantes = []
    for rep, orden in enumerate(((2, 3, 1), (1, 3, 2)), 1):
        for ctrl in orden:
            for intento in range(2):
                try:
                    ensayar(sys.argv[1], ctrl, rep)
                    break
                except RuntimeError as exc:
                    print(f"Ensayo interrumpido: {exc}", flush=True)
                    time.sleep(5)
            else:
                faltantes.append((rep, ctrl))
    if faltantes:
        sys.exit(f"Secuencias pendientes (repetición, controlador): {faltantes}")

