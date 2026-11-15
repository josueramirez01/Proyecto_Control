"""Panel de escritorio para el emisor ESP32. Python, Tk y pyserial."""
import csv
import math
import sys
import time
from collections import deque
from pathlib import Path
import tkinter as tk
from tkinter import ttk, filedialog, messagebox

sys.path.insert(0, str(Path(__file__).parent / 'dependencias'))
import serial
from serial.tools import list_ports
from escena import Escena


class Panel:
    def __init__(self, root):
        self.root = root
        self.port = None
        self.buffer = bytearray()
        self.rows = []
        self.visible = deque(maxlen=600)
        self.last_rx = self.last_ping = 0
        root.title('Control de la puerta')
        root.geometry('1280x800')
        root.minsize(1050,740)
        root.configure(bg='#102b3c')
        style = ttk.Style()
        style.theme_use('clam')
        style.configure('TFrame', background='#102b3c')
        style.configure('TButton', font=('Segoe UI', 11), padding=5, background='#234858', foreground='white')
        style.map('TButton', background=[('active','#31726e')])
        style.configure('TLabel', font=('Segoe UI', 11), background='#102b3c', foreground='#e6f3f5')
        style.configure('Stop.TButton', background='#a63f48', foreground='white')
        style.configure('Start.TButton', background='#217d73', foreground='white')
        left = ttk.Frame(root, padding=18)
        left.pack(side='left', fill='y')
        ttk.Label(left, text='Control de la puerta', font=('Segoe UI', 18, 'bold')).pack(pady=12)
        self.port_name = tk.StringVar(value='COM8')
        self.ports = ttk.Combobox(left, textvariable=self.port_name, values=[p.device for p in list_ports.comports()])
        self.ports.pack(fill='x', pady=5)
        ttk.Button(left, text='Conectar / desconectar', command=self.connect).pack(fill='x', pady=5)
        ttk.Label(left, text='Referencia (grados)').pack(anchor='w', pady=(14, 3))
        self.reference = tk.StringVar(value='30')
        ttk.Entry(left, textvariable=self.reference).pack(fill='x')
        ttk.Label(left, text='Controlador').pack(anchor='w', pady=(14, 3))
        self.controller = ttk.Combobox(left, values=['PID', 'Adelanto', 'Atraso'], state='readonly')
        self.controller.current(0)
        self.controller.pack(fill='x')
        ttk.Button(left, text='Aplicar selección', command=self.apply).pack(fill='x', pady=(10, 4))
        ttk.Button(left, text='Activar controlador', command=self.start, style='Start.TButton').pack(fill='x', pady=4)
        ttk.Label(left, text='Carro · un pulso de 0,4 s por clic').pack(pady=(15, 4))
        ttk.Button(left, text='Avanzar', command=lambda: self.send('MOVE=1')).pack(fill='x', pady=3)
        ttk.Button(left, text='Retroceder', command=lambda: self.send('MOVE=2')).pack(fill='x', pady=3)
        ttk.Button(left, text='DETENER TODO', command=lambda: self.send('STOP'), style='Stop.TButton').pack(fill='x', pady=10)
        ttk.Button(left, text='Guardar CSV', command=self.save).pack(fill='x')
        self.status = tk.StringVar(value='Desconectado')
        ttk.Label(left, textvariable=self.status, wraplength=260).pack(pady=8)
        self.movimiento_estado=tk.StringVar(value='Carro detenido · posición virtual estimada')
        ttk.Label(left,textvariable=self.movimiento_estado,wraplength=260).pack(pady=8)
        right = ttk.Frame(root, padding=12)
        right.pack(side='right', fill='both', expand=True)
        self.scene=Escena(right)
        self.scene.configure(height=220)
        self.scene.pack(fill='x',pady=(0,10))
        self.charts = []
        for title in ['Ángulo (azul) y referencia (naranja) · grados', 'Error de seguimiento (°)', 'Mando PWM (0–255)']:
            ttk.Label(right, text=title, font=('Segoe UI', 12, 'bold')).pack(anchor='w')
            canvas = tk.Canvas(right, bg='#f3f7fa', height=85, highlightthickness=0)
            canvas.pack(fill='both', expand=True, pady=(4, 8))
            self.charts.append(canvas)
        root.protocol('WM_DELETE_WINDOW', self.close)
        self.job = root.after(100, self.tick)

    def connect(self):
        if self.port:
            self.disconnect()
            return
        if self.rows and not messagebox.askyesno('Nuevo registro', 'La sesión anterior sigue disponible para guardar. ¿Iniciar un registro nuevo?'):
            return
        try:
            self.port = serial.Serial(self.port_name.get(), 115200, timeout=0, write_timeout=0.2)
            self.rows.clear()
            self.visible.clear()
            self.buffer.clear()
            self.last_rx = time.monotonic()
            self.send('STOP')
            self.send('CSV')
            self.status.set('Esperando telemetría…')
        except serial.SerialException as exc:
            self.disconnect(str(exc))

    def send(self, command):
        if not self.port:
            self.status.set('Conecta el emisor primero.')
            return False
        try:
            self.port.write((command + '\n').encode())
            if command == 'STOP':
                self.scene.movimiento(0)
            if command.startswith('MOVE='):
                self.movimiento_estado.set('Esperando confirmación del emisor…')
            return True
        except (serial.SerialException, OSError) as exc:
            self.disconnect(str(exc))
            return False

    def apply(self):
        try:
            reference = float(self.reference.get().replace(',', '.'))
            if not math.isfinite(reference) or not 0 < reference <= 70:
                raise ValueError()
        except ValueError:
            self.status.set('Introduce un ángulo mayor que 0 y hasta 70°.')
            return False
        return self.send(f'CTRL={self.controller.current()+1}') and self.send(f'{reference:.2f}')

    def start(self):
        if self.apply():
            self.send('START')

    def consume(self, line):
        if line in ('MOVE,0','MOVE,1','MOVE,2'):
            sentido=int(line[-1])
            self.scene.movimiento(sentido)
            self.movimiento_estado.set('Orden recibida · posición virtual estimada')
            return
        try:
            row = list(map(float, line.split(',')))
        except ValueError:
            return
        if len(row) != 7 or not all(map(math.isfinite, row)) or row[1] not in (1, 2, 3) or row[2] not in (0, 1):
            return
        if self.rows and row[0] < self.rows[-1][0]:
            self.disconnect('Emisor reiniciado. Guarda los datos y reconecta.')
            return
        self.rows.append(row)
        self.visible.append(row)
        self.last_rx = time.monotonic()
        name = ['PID', 'Adelanto', 'Atraso'][int(row[1])-1]
        self.status.set(f'{name} · {"Activo" if row[2] else "Apagado"}\nÁngulo {row[4]:.2f}° · PWM {row[6]:.0f}')

    def tick(self):
        if self.port:
            try:
                now = time.monotonic()
                if now-self.last_ping >= .3:
                    self.last_ping = now
                    self.send('PING')
                if self.port:
                    self.buffer.extend(self.port.read(self.port.in_waiting))
                    while b'\n' in self.buffer:
                        line, _, self.buffer = self.buffer.partition(b'\n')
                        self.consume(line.decode(errors='replace').strip())
                    if now-self.last_rx > 3:
                        self.disconnect('Sin telemetría. Parada solicitada.')
            except (serial.SerialException, OSError) as exc:
                self.disconnect(str(exc))
        self.draw()
        self.job = self.root.after(100, self.tick)

    def draw(self):
        en_vivo=bool(self.port) and bool(self.rows) and time.monotonic()-self.last_rx<3
        self.scene.actualizar(self.rows[-1][4] if self.rows else 0,
                              self.rows[-1][6] if self.rows else 0,en_vivo)
        if not self.visible:
            return
        rows = list(self.visible)
        start, end = rows[0][0], rows[-1][0]
        span = max(1000, end-start)
        for canvas, columns in zip(self.charts, [(4, 3), (5,), (6,)]):
            canvas.delete('all')
            w, h = max(200, canvas.winfo_width()), max(100, canvas.winfo_height())
            vals = [r[c] for r in rows for c in columns]
            lo, hi = min(vals), max(vals)
            pad = max(1, (hi-lo)*.12)
            lo, hi = (0, 255) if columns == (6,) else (lo-pad, hi+pad)
            for i in range(5):
                y = 15+(h-45)*i/4
                canvas.create_line(48, y, w-12, y, fill='#e4ebf1')
                canvas.create_text(44, y, text=f'{hi-(hi-lo)*i/4:.1f}', anchor='e', fill='#526476')
            for c, color in zip(columns, ['#176b9a', '#de7a27']):
                points = []
                for r in rows:
                    points.extend([48+(w-60)*(r[0]-start)/span, 15+(h-45)*(hi-r[c])/(hi-lo)])
                if len(points) >= 4:
                    canvas.create_line(*points, fill=color, width=2)
            canvas.create_text(48, h-12, text=f'{(start-self.rows[0][0])/1000:.1f} s', anchor='w')
            canvas.create_text(w-12, h-12, text=f'{(end-self.rows[0][0])/1000:.1f} s', anchor='e')

    def save(self):
        if not self.rows:
            self.status.set('Todavía no hay muestras.')
            return
        path = filedialog.asksaveasfilename(defaultextension='.csv', filetypes=[('CSV', '*.csv')])
        if path:
            try:
                with open(path, 'w', newline='', encoding='utf-8') as f:
                    writer = csv.writer(f)
                    writer.writerow(['tiempo_ms','controlador','activo','referencia_deg','angulo_deg','error_deg','pwm'])
                    writer.writerows(self.rows)
            except OSError as exc:
                messagebox.showerror('Guardar registro', str(exc))

    def disconnect(self, message='Desconectado'):
        self.scene.movimiento(0)
        if self.port:
            try:
                self.port.write(b'STOP\n')
            except (serial.SerialException, OSError):
                pass
            self.port.close()
            self.port = None
        self.status.set(message)

    def close(self):
        self.root.after_cancel(self.job)
        self.disconnect()
        self.root.destroy()


if __name__ == '__main__':
    if sys.platform == 'win32':
        import ctypes
        ctypes.windll.shcore.SetProcessDpiAwareness(1)
    app = tk.Tk()
    Panel(app)
    app.mainloop()
