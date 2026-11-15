"""Vista del montaje vinculada a telemetría y órdenes confirmadas."""
import math
import time
import tkinter as tk
from pathlib import Path
from PIL import Image, ImageTk, ImageOps


def vertices_puerta(angulo):
    """Prisma articulado sobre Y. El viento recorre el eje X positivo."""
    a = math.radians(angulo)
    return [(d*math.sin(a)+n*math.cos(a), y,
             145-d*math.cos(a)+n*math.sin(a))
            for n, y, d in [(-4,-45,0),(4,-45,0),(4,45,0),(-4,45,0),
                            (-4,-45,115),(4,-45,115),(4,45,115),(-4,45,115)]]


def caras_caja(x0, x1, y0, y1, z0, z1):
    return [(x,y,z) for x,y,z in [(x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1),
                                 (x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0)]]


class Escena(tk.Canvas):
    def __init__(self, parent):
        super().__init__(parent, height=300, bg='#102b3c', highlightthickness=0)
        self.foto = Image.open(Path(__file__).resolve().parents[2] / 'Informe_control_PID' / 'M.jpeg')
        self.fondo = None
        self.tamano = None
        self.posicion = 0.0
        self.sentido = 0
        self.hasta = 0
        self.fase = 0
        self.ultimo = time.monotonic()

    def movimiento(self, sentido):
        self.sentido = sentido
        self.hasta = time.monotonic() + .4 if sentido else 0

    def actualizar(self, angulo, pwm, conectado):
        ahora = time.monotonic()
        dt = min(.15, ahora-self.ultimo)
        self.ultimo = ahora
        if conectado and ahora < self.hasta:
            direccion = 1 if self.sentido == 1 else -1
            self.posicion = max(-65, min(120, self.posicion + direccion*dt*55))
        if conectado:
            self.fase += dt*pwm*.035
        w, h = max(500, self.winfo_width()), max(260, self.winfo_height())
        if self.tamano != (w, h):
            foto=ImageOps.fit(self.foto.convert('RGB'), (w,h))
            self.fondo = ImageTk.PhotoImage(Image.blend(foto,Image.new('RGB',(w,h),'#102b3c'),.70))
            self.tamano = (w,h)
        self.delete('all')
        self.create_image(0,0,image=self.fondo,anchor='nw')
        sx, sy = w/850, h/300

        def punto(x,y):
            return x*sx,y*sy

        def linea(coords, **kw):
            return self.create_line(*[v for x,y in coords for v in punto(x,y)], **kw)

        def poligono(coords, **kw):
            return self.create_polygon(*[v for x,y in coords for v in punto(x,y)], **kw)

        poligono([(40,225),(715,225),(815,275),(140,275)],fill='#183c50',outline='#477187')
        self.dibujar_puerta_3d(angulo, poligono, linea)
        # Carro en perspectiva; desplazamiento expresado en píxeles de escena.
        x=230+self.posicion
        poligono([(x-80,210),(x+50,210),(x+80,230),(x-50,230)],fill='#40b7ad',outline='#b2fff3')
        poligono([(x-50,230),(x+80,230),(x+80,245),(x-50,245)],fill='#176b70')
        for rueda in [x-36,x+60]:
            self.create_oval(*punto(rueda-12,235),*punto(rueda+12,259),fill='#081725',outline='#a3bac9',width=2)
        linea([(x,210),(x,150)],fill='#a8bcc9',width=8)
        self.create_oval(*punto(x-43,105),*punto(x+43,185),fill='#102633',outline='#a8bcc9',width=3)
        for pala in range(4):
            f=self.fase+pala*math.pi/2
            puntos=[(x,145),(x+32*math.cos(f),145+32*math.sin(f)),
                    (x+24*math.cos(f+.6),145+24*math.sin(f+.6))]
            poligono(puntos,fill='#68d6c5' if pwm and conectado else '#6c8799')
        self.create_oval(*punto(x-7,138),*punto(x+7,152),fill='#e4f9fa',outline='')
        if pwm>0 and conectado:
            for j in range(5):
                offset=(ahora*80+j*60)%260
                linea([(x+52+offset,120+j*12),(x+80+offset,120+j*12)],fill='#70d7dd',width=2,arrow='last')
        self.create_text(18,18,anchor='nw',text='VISTA DEL MONTAJE',fill='white',font=('Segoe UI',12,'bold'))
        self.create_text(w-18,18,anchor='ne',text=f'{angulo:.1f}°  ·  PWM {pwm:.0f}' if conectado else 'Sin telemetría en vivo',fill='#bce8e7',font=('Segoe UI',12))
        self.create_text(18,h-10,anchor='sw',text='Puerta medida · Giro según PWM · Posición del carro estimada por órdenes',fill='white',font=('Segoe UI',10))

    def dibujar_puerta_3d(self, angulo, poligono, linea):
        # Proyección perspectiva común para marco, eje y prisma de la puerta.
        def profundidad(v):
            x,y,z=v
            return y-.4*x+.2*z

        def proyectar(v):
            x,y,z=v
            escala=900/(900+profundidad(v))
            return 650+(x+.72*y)*escala, 233+(.18*x+.32*y-z)*escala

        indices=[(0,1,2,3),(4,7,6,5),(0,4,5,1),
                 (3,2,6,7),(0,3,7,4),(1,5,6,2)]
        piezas=[
            (caras_caja(-15,15,-65,-54,0,168),'#ba9063'),
            (caras_caja(-15,15,54,65,0,168),'#ba9063'),
            (caras_caja(-15,15,-65,65,158,170),'#d0aa7b'),
            (caras_caja(-32,32,-72,72,-4,4),'#526e7c'),
            (vertices_puerta(angulo),'#b8e8e6'),
            (caras_caja(-5,5,-59,59,142,148),'#c8d5df')]
        caras=[]
        luz=(-.5,-.6,.62)
        for vertices,color in piezas:
            rgb=tuple(int(color[i:i+2],16) for i in (1,3,5))
            for cara in indices:
                puntos=[vertices[i] for i in cara]
                u=[puntos[1][i]-puntos[0][i] for i in range(3)]
                v=[puntos[2][i]-puntos[0][i] for i in range(3)]
                normal=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
                longitud=math.sqrt(sum(n*n for n in normal))
                brillo=.64+.36*abs(sum(n*l for n,l in zip(normal,luz))/longitud)
                tono='#'+''.join(f'{min(255,round(c*brillo)):02x}' for c in rgb)
                caras.append((sum(map(profundidad,puntos))/4,puntos,tono))
        for _,puntos,tono in sorted(caras,key=lambda f:f[0],reverse=True):
            poligono([proyectar(p) for p in puntos],fill=tono,outline='#507f88',width=1)
        # Referencia vertical y flecha del viento para interpretar el signo.
        linea([proyectar((0,-48,145)),proyectar((0,-48,30))],
              fill='#b0bec5',dash=(3,4),width=1)
        linea([(490,246),(555,246)],fill='#85e2d6',width=2,arrow='last')
