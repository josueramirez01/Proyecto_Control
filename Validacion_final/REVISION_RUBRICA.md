# Revisión de cierre frente a la rúbrica

Fecha de cierre: 15 de noviembre de 2026. Fuente: `Proyecto_Control_Entregas_Rubricas.pdf`, páginas 2–4. Esta revisión se entrega aparte y no pertenece al informe técnico. No asigna una nota ni sustituye la evaluación del profesor.

| Criterio | Peso | Evidencia en el informe y los anexos | Alcance del cierre |
|---|---:|---|---|
| Resumen | 5 % | Planta, identificación, tres estrategias, resultados comparativos e interfaz | Integrado en la versión final de las fuentes. |
| Introducción | 10 % | Problema, variable controlada y manipulada, influencia de distancia, objetivo y rango ensayado | No promete regulación universal entre 0 y 70°. |
| Metodología | 30 % | Construcción, cálculo de masa e inercia, modelo mecánico, identificación libre y forzada, diseños PID/Bode/LGR, discretización, temporizadores, interfaz y protocolos | Las elecciones de diseño se distinguen de valores medidos. Se conserva la geometría y la ganancia corregida de la campaña de 12 V. |
| Resultados | 25 % | Modelos, figuras, seis pasadas de comparación, error final, RMSE, sobreimpulso, establecimiento y ensayo adicional a 5 cm | La captura de interfaz reproduce un CSV real y está rotulada. No se presenta como nueva adquisición física. |
| Discusión | 15 % | Modelos frente a mediciones, diferencias entre estrategias, error del adelanto, lentitud del atraso y restricciones de la comparación | No se atribuyen cambios a batería o distancia sin medición sincronizada. No se oculta el error estacionario. |
| Conclusiones | 10 % | Ventaja observada del PID, resultado intermedio del atraso, limitación del adelanto e integración de la interfaz | Conclusiones limitadas a las condiciones y repeticiones disponibles. |
| Bibliografía | 5 % | Mecánica, diseño basado en modelo, compensadores, Tustin, métricas, Web Serial, avance, rúbrica y declaración de IA | Las herramientas de IA se identifican como apoyo, no como evidencia experimental. |

## Requisitos técnicos

| Requisito | Evidencia disponible | Estado y límite |
|---|---|---|
| Planta construida y operativa | Fotografías del avance y registros físicos posteriores | Documentado históricamente; en este cierre no se volvió a accionar el montaje. |
| Tres controladores distintos | PID, adelanto y atraso, módulos separados y selección común | Diseño, código y pruebas físicas conservados. |
| Interfaz interactiva | Selección, referencia, activación, movimiento, parada, tres gráficas, CSV y representación 3D | Software validado con transporte simulado; uso físico previo reportado durante el proyecto. |
| Demostración con los tres y la interfaz | Ensayos previos y programas preparados | La demostración ante el profesor debe realizarse; no puede darse por cumplida desde una revisión documental. |
| Informe integral | Construcción, modelos, controles, resultados, discusión, conclusiones y anexos | No es necesario incorporar literalmente todo el avance; se integran sus datos pertinentes y se referencia el original. |
| Repositorio GitHub | No se solicita en la rúbrica proporcionada | Opcional. No se ha creado ni publicado uno. |

## Comprobaciones de este cierre

- Compilación satisfactoria de emisor y receptor con PlatformIO; sin cargar firmware ni modificar las ganancias.
- Doce comprobaciones del programa de interfaz aprobadas. Resultado detallado en `validacion_software.json`.
- Reproducción de las 292 muestras del atraso y exportación del registro con todas sus filas.
- Reejecución del programa MATLAB: 24 tramos procesados correctamente. Auditoría independiente de los 4824 datos de la campaña y de los coeficientes de los tres controladores.
- Revisión del uso de timer/ISR en ambos ESP32 y ausencia de `delay` en sus ciclos de control. El cálculo se realiza en la tarea notificada, fuera de la ISR.
- Copia de la versión final del emisor, receptor y las interfaces en los anexos, conservando por separado el código histórico de adquisición.
- Informe PDF compilado y revisado visualmente: 25 páginas, sin referencias cruzadas sin resolver ni ecuaciones fuera del margen.
- Eliminación de comentarios editoriales impropios, incluida la frase sobre el TXT 178. El archivo recuperado se conserva en la evidencia sin cambiar retrospectivamente la sintonización.
- Guía de estudio separada con métodos, criterios, aproximaciones y preguntas de sustentación.

## Límites que permanecen y cómo presentarlos

1. **Atraso a 5 cm:** el registro activo dura 26.7 s. La entrada final en ±2° solo tiene 0.1 s de permanencia observada. No se informa como establecimiento robusto. Una captura más larga sería necesaria para esa afirmación, pero no para describir los resultados existentes.
2. **Desplazamiento del carro:** faltan posiciones e instantes sincronizados para cuantificar recuperación ante una perturbación conocida. El informe no afirma haberla medido.
3. **Condiciones de comparación:** la campaña común tiene igual secuencia y duración, pero no registra distancia y tensión bajo carga. La campaña de 5 cm usa distancia aproximada y duraciones distintas; se presenta como evidencia complementaria.
4. **Rango de referencia:** admitir hasta 70° en el programa no demuestra alcance experimental completo. El rango principal ensayado es 30–50°.
5. **Tiempo real:** los periodos son nominales. No existe una medición instrumental de jitter o de latencia completa del sistema.
6. **Seguridad operativa:** los temporizadores de pérdida de comunicación se revisaron en el código; la prueba de navegador no certifica el tiempo de parada del hardware. Los pulsadores físicos de tracción deben estar liberados al usar la parada desde la interfaz.

Estos límites son parte del análisis técnico. No se eliminan para presentar un cumplimiento que la evidencia no demuestra.

## Guion de demostración final

1. Preparar la puerta en reposo, comprobar alimentación y mantener el mismo punto marcado para comparar las estrategias.
2. Encender para realizar la tara, abrir la interfaz HTML y conectar el emisor. Mostrar referencia, ángulo, error y PWM.
3. Para cada controlador, partir de una condición conocida y aplicar la misma secuencia 30 → 40 → 50 → 30°. Guardar un CSV distinto por pasada. No mezclar esta demostración futura con los CSV históricos.
4. Mostrar avance y retroceso con pulsos breves y confirmar el sentido físico. Si se pretende medir rechazo cuantitativo, anotar distancia inicial, final e instante de movimiento.
5. Mostrar parada y desconexión con los pulsadores físicos liberados. La puerta y el ventilador deben responder de acuerdo con el montaje real, no solo con la animación.
6. Explicar las limitaciones del adelanto y del atraso sin cambiar ganancias para ocultarlas.
7. Entregar el informe, los códigos y los registros. La fecha indicada por la rúbrica para la entrega final es el 3 de diciembre.

