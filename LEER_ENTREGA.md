# Entrega del proyecto de control

La versión documental se cerró el 15 de noviembre de 2026. Se conserva el diseño original de los tres controladores y sus resultados medidos, incluidas las limitaciones del adelanto y del atraso.

## Contenido

- `Informe_control_PID/main.pdf`: informe compilado, con figuras, cálculos, resultados, discusión, conclusiones, bibliografía y listados de los reguladores. El nombre de la carpeta es histórico; el informe incluye los tres controladores.
- `Informe_control_PID/main.tex`: documento principal editable. Los demás `.tex`, imágenes y `referencias.bib` son parte del mismo proyecto y deben permanecer juntos.
- `Informe_control_PID/evidencia`: registros y código vinculados al informe. La carpeta `Version_final` conserva la implementación más reciente; `Comparacion_tres` conserva la versión histórica de los ensayos.
- `Proyecto_Control_emisor` y `Proyecto_control_RECEPTOR`: proyectos PlatformIO para los ESP32.
- `Interfaz/HTML`: interfaz final con modelo 3D y las tres gráficas. `Interfaz/Python` y `interfaz_puerta.m` conservan las alternativas anteriores.
- `CONTROL_experimental`: pruebas, programas MATLAB, scripts de adquisición y documentación técnica.
- `Validacion_final/REVISION_RUBRICA.md`: análisis separado frente a los requisitos de entrega.
- `Validacion_final/GUIA_DE_ESTUDIO.md`: tabla de métodos, criterios, aproximaciones, pruebas y preguntas de sustentación.

## Abrir la interfaz

1. Usar un equipo con Python 3 y Chrome o Edge compatible con Web Serial. La interfaz HTML no necesita instalar bibliotecas Python adicionales.
2. Ejecutar `Interfaz/HTML/Abrir_HTML.cmd`. En este equipo utiliza el Python disponible; en otros equipos intenta `py -3`. También se puede ejecutar `python abrir.py` desde esa carpeta.
3. Abrir la dirección local indicada en Chrome o Edge si el navegador predeterminado es otro. Mantener abierta la consola del servidor.
4. Con la puerta en reposo, encender el emisor para la tara. Cerrar otros programas que estén usando el puerto serie.
5. Conectar desde la interfaz, elegir el emisor, seleccionar controlador y referencia y activar. Los pulsadores físicos deben estar liberados al operar desde la interfaz.
6. Detener, guardar el CSV y desconectar al finalizar.

El rango aceptado por el programa es mayor que 0 y hasta 70°. El rango principal validado experimentalmente es de 30 a 50°; la posibilidad de introducir una referencia no asegura que sea alcanzable en todas las condiciones.

## Reproducir las métricas

En MATLAB, abrir `CONTROL_experimental/Codigos/MATLAB` y ejecutar:

```matlab
r = comparar_tres_controladores;
```

Se leen los seis registros completos y se generan las tablas individuales, el resumen por referencia y la gráfica de comparación. No se acciona el hardware. La campaña común usa los últimos 5 s de cada tramo para las métricas finales; la campaña complementaria de 5 cm usa los últimos 10 s.

La auditoría independiente `auditar_resultados_finales.py` necesita NumPy, pandas y Matplotlib. La prueba de navegador `validar_interfaz.cjs` necesita Node.js, Playwright y Chrome; permite especificar `PLAYWRIGHT_PATH` cuando la instalación difiere de la utilizada aquí. Estas herramientas verifican registros y software, no reemplazan la demostración física.

## Firmware y entrega

Abrir cada proyecto en PlatformIO y compilarlo. No es necesario volver a cargar el firmware únicamente para leer el informe o revisar las figuras. Las direcciones ESP-NOW y los pines corresponden al montaje existente; otro montaje requiere comprobarlos. Los controladores están separados en las carpetas `01_PID`, `02_Adelanto_de_fase` y `03_Atraso_de_fase`, con un programa común que permite seleccionarlos.

La rúbrica requiere demostración presencial con las tres estrategias y la interfaz. La revisión documental no acredita que esa demostración ya haya ocurrido. No exige un repositorio GitHub. El paquete conserva los archivos locales sin publicarlos en servicios externos.
