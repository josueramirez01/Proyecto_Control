Abre Abrir.ps1 con PowerShell para iniciar la aplicación en este equipo.
También puedes ejecutar puerta.py con Python que incluya Tk y pyserial.

Conecta el emisor, deja la puerta en reposo al encender y cierra el monitor serie y la interfaz MATLAB antes de pulsar Conectar. Selecciona referencia y controlador. Aplicar selección envía los ajustes; Activar controlador inicia el lazo.

Avanzar y Retroceder envían pulsos de 0,4 s al firmware actualizado del emisor. Detener todo envía STOP. El sentido depende del cableado del motor. Los botones físicos mantienen su función.

La vista lateral sigue el ángulo del sensor. La gráfica usa las últimas 600 muestras. Guardar CSV conserva toda la sesión y su controlador confirmado por el emisor. La conexión nueva inicia otro registro.

El programa se probó con datos sintéticos para verificar apertura, trazado y cierre. La prueba física de esta versión queda pendiente de conectar el puerto disponible y cargar el firmware actualizado.
Acceso directo de lanzamiento en Windows: doble clic en Abrir_interfaz.cmd.

Vista del montaje
La escena utiliza la fotografía M.jpeg del proyecto como fondo. La puerta reproduce el ángulo medido. El ventilador gira en función del PWM ordenado; no hay medición de RPM. El carro se desplaza visualmente cuando el emisor confirma MOVE y su posición es una estimación sin escala de distancia. La velocidad y el recorrido visuales no equivalen a centímetros reales. La escena permanece sin animación de giro al desconectar.
