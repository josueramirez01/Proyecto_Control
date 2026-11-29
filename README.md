# Regulación del ángulo de una puerta mediante ventilación

Proyecto de sistemas automáticos de control que regula la apertura de una puerta de icopor mediante el aire producido por un ventilador instalado en un carro móvil. Se construyó e instrumentó el prototipo, se identificó su dinámica y se implementaron tres controladores en un ESP32: **PID con derivada filtrada, adelanto de fase y atraso de fase**.

La variable controlada es el ángulo de la puerta y la señal de control es el PWM del ventilador. El movimiento del carro modifica la distancia a la puerta y, por tanto, las condiciones de funcionamiento de la planta.

Este README resume el desarrollo y los resultados. Los cálculos completos, gráficas, registros y bibliografía se encuentran en el [informe](Informe_control_PID/main.pdf) y en las carpetas de experimentación.

## 1. Construcción del montaje

El prototipo tiene dos conjuntos principales:

- **Puerta y estructura:** marco de madera y balso, lámina de icopor y eje horizontal situado aproximadamente 1 cm por debajo del borde superior. Un encoder magnético MT6701 mide el ángulo de giro.
- **Carro y ventilación:** vehículo con motor de tracción, ventilador, ESP32 receptor, puente TB6612, baterías y convertidor DC–DC. El carro transporta el ventilador; el ventilador produce el flujo de aire.

El desarrollo físico incluyó el diseño de la pista en Onshape, piezas impresas en 3D y una PCB para integrar la electrónica. Los diseños se conservan en [3D](3D/) y [carrito_pcb](carrito_pcb/).

El ESP32 emisor lee el encoder por I²C, calcula el control y envía las órdenes por ESP-NOW. El receptor aplica el mando al ventilador y acciona la tracción. La interfaz se comunica por USB con el emisor.

| Parámetro de la puerta | Valor utilizado |
|---|---:|
| Largo | 0.168 m |
| Ancho | 0.097 m |
| Espesor | 0.010 m |
| Densidad adoptada del icopor | 10 kg/m³ |
| Área | 0.016296 m² |
| Masa conservada en los scripts | 0.00162 kg |
| Distancia del eje al centro de masa, $d$ | 0.074 m |
| Inercia utilizada, $J$ | $1.268\times10^{-5}$ kg·m² |

La masa se estimó mediante densidad y volumen; no corresponde a una medición con balanza. El cálculo geométrico da 0.0016296 kg, mientras que los scripts conservaron el redondeo del avance. La inercia se obtuvo con el teorema de ejes paralelos:

$$
J=J_{CM}+md^2=\frac{ml^2}{12}+md^2.
$$

## 2. Dinámica de la planta: cómo se obtuvo

### 2.1. Modelo mecánico

Se aplicó el balance de pares alrededor del eje:

$$
J\ddot\theta=\tau_{\mathrm{aire}}(u,x)-b\dot\theta-mgd\sin\theta.
$$

Aquí $u$ es el PWM, $x$ la distancia al ventilador, $b$ el coeficiente de fricción viscosa y $\theta$ el ángulo en radianes. El aire abre la puerta; la gravedad tiende a cerrarla y la fricción disipa energía.

Para identificar el amortiguamiento se soltó la puerta y se registró su caída y oscilación libre. Dos crestas positivas consecutivas fueron 8.13° a 6.063 s y 3.54° a 6.833 s. De ellas se calcularon el periodo amortiguado y el decremento logarítmico:

$$
T_d=0.770\ \mathrm{s},\qquad
\delta=\ln\left(\frac{8.13}{3.54}\right)\approx0.831.
$$

$$
\zeta=\frac{\delta}{\sqrt{4\pi^2+\delta^2}}\approx0.131,\qquad
\omega_n=\frac{2\pi/T_d}{\sqrt{1-\zeta^2}}\approx8.23\ \mathrm{rad/s}.
$$

Con estos valores se estimó:

$$
b=2\zeta\omega_nJ\approx2.74\times10^{-5}\ \mathrm{N\,m\,s/rad}.
$$

### 2.2. Ganancia del ventilador y linealización

La campaña empleada para actualizar la ganancia se realizó a **12 V**, con distancia nominal de **30 cm**. Se aplicó el mando máximo, 255 cuentas PWM, y se analizaron tres registros de 1000 muestras. El promedio de los ángulos finales fue **54.8247°**.

En equilibrio se igualaron el par del aire y el de la gravedad. Suponiendo proporcionalidad local entre par y PWM:

$$
K_u=\frac{mgd\sin(54.8247^\circ)}{255}
\approx3.7632\times10^{-6}\ \mathrm{N\,m/cuenta}.
$$

Alrededor de 30°, con distancia fija, se aproximó la gravedad mediante su pendiente local:

$$
K_\theta=mgd\cos(30^\circ)\approx0.0010167\ \mathrm{N\,m/rad}.
$$

Aplicar la transformada de Laplace a la ecuación incremental, con condiciones iniciales incrementales nulas, permitió pasar de derivadas temporales a una relación algebraica entre entrada y salida. Expresando la salida en grados se obtuvo:

$$
G_{\mathrm{mec}}(s)=\frac{\Delta\Theta(s)}{\Delta U(s)}
\approx\frac{17.00}{s^2+2.1601s+80.18}.
$$

Es un **modelo de segundo orden** porque incluye inercia y amortiguamiento. Su ganancia estática aproximada es 0.212°/cuenta.

### 2.3. Modelos experimentales de primer orden

También se ajustaron modelos reducidos a las respuestas medidas. Describen la misma planta bajo condiciones distintas; no representan puertas diferentes.

| Modelo | Cómo se obtuvo | Resultado y uso |
|---|---|---|
| Arranque desde reposo | Pendiente entre 170 y 180 PWM y tiempos para alcanzar el 28.3 % y el 63.2 % del cambio final | $k=0.217366$ °/cuenta, $T=0.240744$ s, $L=0.558706$ s. Diseño del PID. |
| Ventilador en marcha | Cuatro transiciones de 5 cuentas en el intervalo 185–195 PWM; pendiente estática y ajuste por mínimos cuadrados | $k=0.65149$ °/cuenta, $\tau=1.96$ s, retardo nominal ajustado de 0 s. Diseño del adelanto y atraso. |
| Ensayo alternativo con flujo establecido | Ajuste a otras tres transiciones | $k_2=0.65098$, $\tau_2=0.86$ s, $L_2=0.20$ s. Comprobación de sensibilidad a variaciones de la dinámica. |

El modelo de arranque es:

$$
G_{\mathrm{arr}}(s)=\frac{0.217366e^{-0.558706s}}{1+0.240744s}.
$$

Para una respuesta de primer orden con retardo, los cruces del 28.3 % y 63.2 % satisfacen aproximadamente $t_1=L+T/3$ y $t_2=L+T$. Por ello:

$$
T\approx1.5(t_2-t_1),\qquad L\approx t_2-T.
$$

El modelo nominal con ventilación establecida es:

$$
G(s)=\frac{0.65149}{1+1.96s}
=\frac{0.332393}{s+0.510204}.
$$

Su ganancia procede de las medias finales medidas:

$$
k=\frac{41.1481-34.6332}{195-185}=0.65149\ ^\circ/\mathrm{cuenta}.
$$

El ajuste conjunto de las transiciones produjo un error RMS aproximado de 1.24°. El retardo de 0 s quedó en el límite inferior de la búsqueda: no demuestra ausencia absoluta de retardo físico. Las constantes obtenidas durante el arranque y con el ventilador en marcha no son intercambiables.

## 3. Diseño de los tres controladores

Los tres utilizan realimentación negativa: $e=r-y$, donde $r$ es la referencia y $y$ el ángulo medido. El mando incorpora una **prealimentación de equilibrio** obtenida de la curva experimental ángulo–PWM. El controlador corrige ese mando; no calcula toda la alimentación del ventilador únicamente a partir del error.

### 3.1. PID con derivada filtrada

**Método de diseño: síntesis directa.** Se eligió una respuesta deseada de lazo cerrado:

$$
H(s)=\frac{e^{-Ls}}{1+\lambda s},\qquad \lambda=0.80\ \mathrm{s}.
$$

La elección de $\lambda$, mayor que el retardo identificado, modera la rapidez y el esfuerzo de corrección. De $H=CG/(1+CG)$ se despejó:

$$
C(s)=\frac{H(s)}{G(s)[1-H(s)]}.
$$

Se usó Padé de primer orden para expresar el retardo como un cociente de polinomios y se igualaron los coeficientes con la forma del PID filtrado:

$$
C_{\mathrm{PID}}(s)=K_p+\frac{K_i}{s}+\frac{K_ds}{1+T_fs}.
$$

$$
T_f=\frac{\lambda L}{2(\lambda+L)},\quad
K_i=\frac{1}{k(\lambda+L)},\quad
K_p=K_i(T+L/2-T_f),\quad
K_d=K_iTL/2-K_pT_f.
$$

| Parámetro | Valor final |
|---|---:|
| $K_p$ | 1.20410 cuentas/° |
| $K_i$ | 3.38597 cuentas/(°·s) |
| $K_d$ | 0.02966 cuentas·s/° |
| $T_f$ | 0.16448 s |

La acción proporcional corrige el error actual; la integral acumula el error sostenido; la derivada se opone al movimiento angular. En el programa se deriva **la medición**, con signo negativo, para evitar un impulso derivativo ante cambios de referencia. El filtro limita la amplificación de fluctuaciones rápidas.

El PID **no se calculó mediante Bode**: Bode y LGR se utilizaron como comprobaciones posteriores del modelo continuo. En el arranque, la realimentación se incorpora progresivamente entre 1.20 y 1.60 s; antes predomina el mando de equilibrio.

### 3.2. Compensador de adelanto de fase

**Método de diseño: respuesta en frecuencia, mediante Bode.** Se escogieron una frecuencia de cruce de 1 rad/s y un aporte máximo de fase de 20°. Para la red:

$$
C_{\mathrm{ad}}(s)=K_c\frac{1+Ts}{1+\alpha Ts},\qquad 0<\alpha<1,
$$

se calcularon:

$$
\alpha=\frac{1-\sin20^\circ}{1+\sin20^\circ}=0.490291,\qquad
T=\frac{1}{\omega_c\sqrt{\alpha}}=1.428148\ \mathrm{s}.
$$

La condición $|C(j\omega_c)G(j\omega_c)|=1$ fijó $K_c=2.364904$. El resultado fue:

$$
C_{\mathrm{ad}}(s)=2.364904\frac{1+1.428148s}{1+0.700208s}.
$$

La red aporta fase positiva alrededor de la frecuencia elegida y modifica la respuesta a variaciones del error. El margen de fase calculado fue **137.03°** con el modelo nominal y **84.80°** con el alternativo. Los 20° son el aporte de la red, no el margen total del lazo.

Su ganancia estática es finita: $C_{\mathrm{ad}}(0)=2.364904$. Por ello, necesita un error sostenido para mantener una corrección constante del PWM. No contiene una acción integral que garantice eliminar ese error.

### 3.3. Compensador de atraso de fase

**Método de diseño: lugar geométrico de las raíces, LGR.** Se utilizó la planta normalizada y una red:

$$
G(s)=\frac{b}{s+a},\qquad
a=\frac{1}{1.96}=0.510204,\qquad
b=\frac{0.65149}{1.96}=0.332393,
$$

$$
C_{\mathrm{at}}(s)=K\frac{s+z_c}{s+p_c}.
$$

En esta normalización, $b$ es un coeficiente de la función de transferencia; no es la fricción viscosa del modelo mecánico.

Se seleccionaron polos deseados $s_d=-0.80\pm j0.35$ y un polo del compensador en $-0.10$. La condición de ángulo del LGR determinó $z_c=0.718814$; la condición de magnitud determinó $K=2.977789$:

$$
\angle[C(s_d)G(s_d)]=(2m+1)180^\circ,\qquad |C(s_d)G(s_d)|=1.
$$

El controlador resultante fue:

$$
C_{\mathrm{at}}(s)=2.977789\frac{s+0.718814}{s+0.10}.
$$

La ecuación característica nominal quedó aproximadamente $s^2+1.60s+0.7625=0$, con las raíces deseadas. La ganancia estática es **21.4048**, mientras que la ganancia a alta frecuencia tiende a **2.977789**. Así, la red refuerza la corrección de variaciones lentas sin elevar en igual proporción la respuesta a cambios rápidos.

El atraso reduce el error sostenido respecto del adelanto, pero **no equivale a un integrador**: su polo está en −0.10, no en el origen. Los márgenes de fase calculados fueron 86.94° y 79.07° para los modelos nominal y alternativo.

## 4. Discretización e implementación en el ESP32

Discretizar significa convertir el controlador continuo en operaciones que el procesador ejecuta en instantes separados. En cada actualización se utilizan la muestra actual y estados guardados del ciclo anterior. El periodo nominal es **10 ms**, equivalente a 100 actualizaciones por segundo; el programa emplea el intervalo efectivamente medido, $h=\Delta t$.

### PID: integral rectangular y Euler hacia atrás

El PID se implementó por componentes, no mediante una única transformación de toda su función de transferencia. La parte proporcional se evalúa directamente. La integral utiliza el error actual:

$$
I_n=I_{n-1}+K_i h e_n.
$$

Es una suma rectangular con extremo actual, equivalente a Euler hacia atrás para el integrador. La derivada filtrada también se discretizó con Euler hacia atrás:

$$
v_n=\frac{T_f}{T_f+h}v_{n-1}+\frac{y_n-y_{n-1}}{T_f+h}.
$$

$v_n$ estima la velocidad angular filtrada. El mando ideal, una vez completada la transición de arranque, es:

$$
u_n=u_0+K_pe_n+I_n-K_dv_n.
$$

En el código, el incremento integral se pondera durante el arranque y se limita según el margen disponible del actuador (**anti-windup**). La salida se redondea y se limita entre 10 y 255 cuentas durante el control activo; al detenerlo se ordena cero. El PID **no utiliza integración trapezoidal**.

### Adelanto y atraso: transformación bilineal de Tustin

En ambos compensadores se sustituyó:

$$
s\approx\frac{2}{h}\frac{1-z^{-1}}{1+z^{-1}}.
$$

La variable $z^{-1}$ representa un retraso de una muestra. Tustin relaciona la descripción continua con una ecuación en diferencias y, para un integrador, corresponde a integración trapezoidal. Tras sustituir y despejar la salida actual, cada red requiere el error actual, el error anterior y la corrección anterior.

Para el **adelanto**, con $F=\alpha T$, se implementa:

$$
v_n=\frac{(2F-h)v_{n-1}+K_c[(h+2T)e_n+(h-2T)e_{n-1}]}{h+2F}.
$$

Con $h=0.010$ s:

$$
v_n=0.985820v_{n-1}+4.806042e_n-4.772507e_{n-1}.
$$

Para el **atraso**:

$$
v_n=\frac{(2-p_ch)v_{n-1}+K[(2+z_ch)e_n+(z_ch-2)e_{n-1}]}{2+p_ch}.
$$

Con $h=0.010$ s:

$$
v_n=0.99900050v_{n-1}+2.98699827e_n-2.96560418e_{n-1}.
$$

En estas redes, $v_n$ es una **corrección de PWM**, no la velocidad angular usada en el PID. El mando aplicado es $u_0+v_n$, sujeto a redondeo y límites. Los coeficientes numéricos anteriores corresponden al periodo nominal; el firmware evalúa las expresiones con el intervalo medido.

Un temporizador genera la interrupción de muestreo. La ISR notifica a una tarea y termina; la lectura del sensor, el cálculo y la comunicación se realizan fuera de la ISR. El ciclo de control no depende de un `delay` ni de la velocidad de dibujo de la interfaz.

## 5. Métodos, criterios y aproximaciones

| Recurso | Para qué se utilizó y cómo funciona |
|---|---|
| Linealización local | Aproxima pequeñas variaciones alrededor de un equilibrio mediante pendientes. Permite usar funciones de transferencia, con alcance limitado a las condiciones identificadas. |
| Transformada de Laplace | Convierte las ecuaciones diferenciales del modelo en expresiones algebraicas en $s$; permite obtener polos, ganancias y relaciones entrada–salida. |
| Primer orden con retardo | Resume la respuesta mediante ganancia, constante de tiempo y retardo. El ajuste de arranque se utilizó para el PID. |
| Padé de primer orden | Aproxima $e^{-Ls}$ por $(1-Ls/2)/(1+Ls/2)$. Hace racional el retardo para el álgebra de diseño del PID y el LGR. No elimina el retardo físico ni es el método de discretización. |
| Síntesis directa | Parte de una respuesta deseada de lazo cerrado y despeja el controlador. Se utilizó para el PID. |
| Bode y margen de fase | Analizan magnitud y fase según la frecuencia. Se utilizaron para diseñar el adelanto y comprobar los modelos continuos de los tres lazos. |
| LGR: ángulo y magnitud | Determina qué polos cerrados pueden obtenerse con una estructura y una ganancia. Se utilizó para diseñar el atraso. |
| Derivada filtrada sobre la medición | Se opone al movimiento angular y limita la sensibilidad a fluctuaciones rápidas; evita el impulso derivativo por cambios de consigna. |
| Prealimentación | Estima el PWM de equilibrio a partir de la curva experimental. La realimentación corrige diferencias entre ese valor y el requerido realmente. |
| Anti-windup del PID | Limita el incremento integral cuando el actuador no puede aumentar o reducir más el mando, evitando acumulación innecesaria. |
| Euler hacia atrás | Aproxima derivadas con diferencias entre la muestra actual y la anterior. Se empleó en la derivada filtrada y en la forma rectangular de la integral del PID. |
| Tustin | Sustituye $s$ por una expresión en $z^{-1}$ y genera ecuaciones recursivas. Se aplicó al adelanto y al atraso. |
| Comparación experimental | Usa la misma secuencia de referencias y las mismas ventanas de análisis para las tres estrategias dentro de cada campaña. |

Padé aproxima bien la fase del retardo en un intervalo limitado de frecuencia; la discrepancia aumenta a frecuencias altas. El cero positivo introducido por esa aproximación pertenece al modelo racional del retardo, no demuestra un cero físico medido en la puerta. En las simulaciones temporales y los Bode que lo indican se conservó el retardo explícito.

Se evitó basar el adelanto en una cancelación exacta del polo de la planta porque los ensayos con flujo establecido dieron constantes de tiempo diferentes. Los márgenes nominales tampoco garantizan el mismo comportamiento ante cualquier distancia, tensión o saturación.

## 6. Resultados experimentales

### Seguimiento entre 30° y 50°

Se realizaron dos pasadas por controlador con la secuencia **30° → 40° → 50° → 30°**, durante 20 s por nivel. Cada archivo completo contiene 804 muestras. La tabla muestra el RMSE angular en los últimos 5 s de cada tramo, promediado entre las dos pasadas:

| Controlador | Arranque a 30° | Subida a 40° | Subida a 50° | Retorno a 30° |
|---|---:|---:|---:|---:|
| PID | 0.84° | 1.62° | 1.36° | 0.98° |
| Adelanto | 2.09° | 2.87° | 3.76° | 2.00° |
| Atraso | 1.10° | 1.73° | 1.72° | 1.02° |

El PID obtuvo el menor RMSE final en los cuatro tramos. En el arranque a 30°, el exceso angular máximo medio fue 2.96° con PID, 8.77° con adelanto y 15.45° con atraso. El atraso alcanzó buena precisión final a 30°, aunque con mayor apertura inicial.

En esta campaña, el establecimiento se definió como la última entrada en una banda de **±2°** que se mantuvo hasta el final del tramo, con al menos dos muestras consecutivas. A 50°, solo el PID cumplió esa permanencia en ambas pasadas, desde 16.7 y 19.5 s. El segundo registro solo ofrece aproximadamente medio segundo de permanencia observada.

La banda de ±2° no equivale al criterio del 2 %. En la campaña anterior de tres arranques a 30°, el criterio del 2 % correspondía a ±0.6° y no se observó establecimiento sostenido con el PID, pese a mejorar su respuesta respecto del ajuste anterior.

### Pruebas complementarias a aproximadamente 5 cm

Se mantuvo una referencia de 30°. Los resultados corresponden a una adquisición por controlador y a los últimos 10 s de cada registro:

| Controlador | Ángulo medio | Error medio $r-y$ | RMSE | PWM medio |
|---|---:|---:|---:|---:|
| PID | 29.85° | +0.15° | 0.40° | 99.41 |
| Adelanto | 42.08° | −12.08° | 12.10° | 146.37 |
| Atraso | 32.55° | −2.55° | 2.62° | 123.74 |

**El error del adelanto a corta distancia es una limitación del diseño conservado.** Al acercar el ventilador cambia el PWM necesario para equilibrar la puerta. Como la red tiene ganancia estática finita, necesita un error para mantener una corrección. Con el mando de equilibrio aproximado de 175 cuentas:

$$
v_\infty\approx2.364904(-12.0835)=-28.58,\qquad
u_\infty\approx175-28.58=146.42.
$$

Este valor es próximo a las 146.37 cuentas medidas. El PWM aún podía disminuir: la observación no se explica por saturación inferior. Se conservó el controlador original y se documentó la discrepancia, sin introducir una calibración particular para esa distancia.

El PID modificó el mando mediante la integral y mantuvo menor error. El atraso redujo el sesgo respecto del adelanto, pero mostró un retorno lento: alcanzó 52.82° durante el arranque y el registro terminó con solo 0.1 s de permanencia observada en ±2°. Esto no permite afirmar establecimiento sostenido.

Los registros de PID y adelanto tienen 35 s de control activo y el del atraso 26.7 s. La distancia fue aproximada y no hubo repeticiones a una posición medida, por lo que esta comparación complementa la campaña común sin demostrar regulación universal. Los movimientos manuales del carro tampoco permiten calcular tiempos de recuperación sin posiciones e instantes de movimiento registrados.

## 7. Interfaz y organización del repositorio

La interfaz final está desarrollada en HTML, CSS y JavaScript. Permite elegir referencia y controlador, activar el control, mover el carro por pulsos, detener el mando y exportar CSV. Muestra el **ángulo, el error y el PWM**. El control se ejecuta en el ESP32; el navegador recibe telemetría nominalmente cada 100 ms.

El modelo 3D representa la puerta con el ángulo medido. El giro del ventilador depende visualmente del PWM y el desplazamiento del carro se estima por órdenes: no son mediciones de RPM ni de posición longitudinal.

| Carpeta | Contenido |
|---|---|
| [Proyecto_Control_emisor](Proyecto_Control_emisor/) | Lectura del encoder, cálculo de control, temporización y comunicación. |
| [Proyecto_control_RECEPTOR](Proyecto_control_RECEPTOR/) | Recepción de órdenes y accionamiento del ventilador y la tracción. |
| [Interfaz/HTML](Interfaz/HTML/) | Interfaz final y visualización 3D. |
| [CONTROL_experimental](CONTROL_experimental/) | Códigos de análisis y pruebas experimentales. |
| [Informe_control_PID](Informe_control_PID/) | Informe completo de las tres estrategias, fuentes LaTeX y evidencia. |
| [Validacion_final](Validacion_final/) | Material de validación y estudio. |

Los controladores están separados en [01_PID](Proyecto_Control_emisor/src/controladores/01_PID/PID.h), [02_Adelanto_de_fase](Proyecto_Control_emisor/src/controladores/02_Adelanto_de_fase/Adelanto.h) y [03_Atraso_de_fase](Proyecto_Control_emisor/src/controladores/03_Atraso_de_fase/Atraso.h), dentro de un programa común que permite seleccionarlos.

Para abrir la interfaz, seguir [las instrucciones de uso](LEER_ENTREGA.md) o ejecutar `Interfaz/HTML/Abrir_HTML.cmd`. Para reproducir la comparación, abrir en MATLAB `CONTROL_experimental/Codigos/MATLAB` y ejecutar:

```matlab
r = comparar_tres_controladores;
```

Este análisis utiliza los registros guardados y no acciona el montaje.

## 8. Fuentes y herramientas de apoyo

Las referencias completas están en [referencias.bib](Informe_control_PID/referencias.bib). Incluyen el informe de avance del proyecto, Young y Freedman para la dinámica mecánica, Skogestad como antecedente de sintonización con modelos reducidos y retardo, y la documentación de MATLAB y CTMS para compensadores y discretización.

Se utilizó asistencia de **Codex, de OpenAI**, en programación, análisis de registros, documentación e interfaz. En el informe de avance se utilizó Gemini como apoyo para la revisión y redacción de LaTeX. Los valores experimentales proceden de los registros del prototipo; las predicciones de los modelos se distinguen de las mediciones físicas.
