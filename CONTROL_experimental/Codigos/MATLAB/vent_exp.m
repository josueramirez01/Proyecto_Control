% =========================================================
% SCRIPT: CÁLCULO DE Ku, GRÁFICAS DE ESTABILIZACIÓN Y MODELO TEÓRICO (30°)
% =========================================================
clc; clear; close all;

% 1. Parámetros físicos (ya conocidos)
C_grav = 0.001174; % Constante gravitacional (m*g*d) en N*m/rad
pwm_max = 255;     % Señal máxima de control
I = 1.268e-5;      % Inercia de la puerta (kg*m^2)
b = 2.739e-5;      % Fricción viscosa mecánica original (N*m*s)

% Ajuste estricto al Modelo Teórico linealizado en 30 grados
K_theta = C_grav * cos(30 * pi/180);

% Nombres de los archivos generados en tus 3 pruebas a 12V
archivos = {'prueba1.csv', 'prueba2.csv', 'prueba3.csv'};
archivos = fullfile(fileparts(mfilename('fullpath')),'..','..','Pruebas_experimentales','Datos_previos',archivos);
angulos_estacionarios = zeros(1, 3);

% 2. Configuración de la Figura
figure('Name', 'Caracterización Aerodinámica vs Teórico (30°) - 12V', 'NumberTitle', 'off', 'Position', [100, 100, 850, 550]);
colores = {'b', 'g', 'm'}; % Azul, Verde, Magenta para diferenciar las pruebas
hold on;
datos_leidos = 0;
t_max_global = 5; % Tiempo máximo para simular (se actualizará con los datos)
t_arranque = 0;   % Tiempo donde inicia el escalón

% 3. Procesamiento iterativo de cada prueba
for i = 1:length(archivos)
    if isfile(archivos{i})
        % Leer datos (asume formato: tiempo_ms, angulo_grados)
        datos = readmatrix(archivos{i}); 
        tiempo_s = datos(:, 1) / 1000; % Convertir de ms a segundos
        angulo = datos(:, 2);
        
        % Actualizar el tiempo máximo para la simulación teórica
        t_max_global = max(t_max_global, max(tiempo_s));
        
        % Extraer el último 30% de los datos (zona donde ya se estabilizó)
        idx_estabilizacion = round(length(angulo) * 0.7);
        ang_estacionario = angulo(idx_estabilizacion:end);
        
        % Guardar el promedio estacionario de esta prueba específica
        angulos_estacionarios(i) = mean(ang_estacionario);
        datos_leidos = datos_leidos + 1;
        
        % Detectar el momento de arranque (solo usando la primera prueba para alinear la teoría)
        if datos_leidos == 1
            idx_arranque = find(angulo > 1, 1);
            if ~isempty(idx_arranque)
                t_arranque = tiempo_s(idx_arranque) - 0.1; % Ajuste visual para el inicio de la curva
            end
        end
        
        % Graficar la curva de esta prueba
        plot(tiempo_s, angulo, 'Color', colores{i}, 'LineWidth', 1.5, ...
            'DisplayName', sprintf('Prueba %d (Estabilizó en: %.2f°)', i, angulos_estacionarios(i)));
    else
        fprintf('Advertencia: No se encontró el archivo %s en la carpeta.\n', archivos{i});
    end
end

% 4. Cálculos Globales, Simulación Teórica y Estética
if datos_leidos > 0
    % Promedio de todas las pruebas válidas
    angulos_validos = angulos_estacionarios(angulos_estacionarios > 0);
    theta_max_grados = mean(angulos_validos);
    theta_max_rad = theta_max_grados * (pi / 180);
    
    % Calcular la nueva ganancia aerodinámica (Ku) - Aquí SÍ se usa trigonometría real
    tau_aire_max = C_grav * sin(theta_max_rad);
    Ku_12V = tau_aire_max / pwm_max;
    
    % Dibujar la línea de estabilización global (Línea roja punteada)
    yline(theta_max_grados, 'r--', 'LineWidth', 2.5, ...
        'DisplayName', sprintf('Promedio Global (%.2f°)', theta_max_grados));
        
    % --- SIMULACIÓN DEL MODELO TEÓRICO LINEALIZADO A 30° ---
    s = tf('s');
    
    Planta = 1 / (I*s^2 + b*s + K_theta); % Planta matemática lineal a 30°
    G_grados = Planta * (180/pi);         % Salida en grados
    
    % Crear vector de tiempo y señal PWM para la simulación
    t_sim = 0:0.01:t_max_global;
    senal_pwm = zeros(size(t_sim));
    senal_pwm(t_sim >= t_arranque) = pwm_max; 
    
    % Simular el comportamiento
    y_teorico = lsim(Ku_12V * G_grados, senal_pwm, t_sim);
    
    % Graficar el modelo teórico (Línea negra discontinua gruesa)
    plot(t_sim, y_teorico, 'k--', 'LineWidth', 2.5, 'DisplayName', 'Modelo Teórico Lineal (30°)');
    % --------------------------------------------
    
    % Configurar títulos y leyendas de la gráfica
    title('Caracterización Aerodinámica a 12V vs. Modelo Teórico Lineal', 'FontSize', 14, 'FontWeight', 'bold');
    xlabel('Tiempo (segundos)', 'FontSize', 12);
    ylabel('Ángulo (grados)', 'FontSize', 12);
    grid on;
    legend('Location', 'southeast', 'FontSize', 11);
    
    % Ajustar los límites de la gráfica para ver todo, incluyendo la oscilación teórica
    ylim([0, max(max(y_teorico), theta_max_grados) + 10]);
    xlim([0, t_max_global]);
    
    % Imprimir resultados exactos en la Command Window
    fprintf('\n===========================================\n');
    fprintf('       RESULTADO CONSOLIDADO A 12V\n');
    fprintf('===========================================\n');
    fprintf('Ángulo Promedio Global     : %.2f°\n', theta_max_grados);
    fprintf('Torque Aerodinámico Máximo : %.6f N*m\n', tau_aire_max);
    fprintf('Nueva Ganancia Ku (12V)    : %.8e (N*m)/PWM\n', Ku_12V);
    fprintf('===========================================\n');
else
    fprintf('Error: No se pudo procesar ningún archivo para graficar. Verifica los nombres.\n');
end