Ejecuta interfaz_puerta desde esta carpeta en MATLAB.

1. Carga Proyecto_Control_emisor en el ESP32 emisor.
2. Deja la puerta en reposo al encender para establecer el cero.
3. Enciende el receptor, selecciona el puerto y pulsa Conectar.
4. Elige ángulo y controlador. Aplicar envía los ajustes. Activar los envía y comienza el control.
5. Avanzar y Retroceder ordenan pulsos de 0,4 s. El sentido depende del cableado.
6. Detener todo apaga el ventilador y cancela el movimiento serie. Los botones físicos conservan su funcionamiento.
7. Guarda el CSV antes de reconectar. Cada conexión comienza un registro nuevo.

Las gráficas muestran los últimos 60 s. El CSV guarda toda la sesión. El PWM mostrado es el mando ordenado por el emisor, de 0 a 255.
Cerrar o desconectar solicita STOP. El emisor supervisa PING y apaga el control serie tras 1,5 s sin comunicación.

Actualización de la pantalla
Buscar puertos actualiza la lista de puertos disponibles. El estado muestra referencia, ángulo, error, PWM y controlador recibido.
Los botones de tracción esperan la respuesta MOVE del emisor. Si falta, aparece un aviso de firmware. La respuesta confirma recepción por el emisor; el desplazamiento del carro se comprueba físicamente.
Para abrir Python con doble clic utiliza Python/Abrir_interfaz.cmd. Conecta una sola interfaz al puerto serie a la vez.
