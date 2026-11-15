% =========================================================
% SCRIPT: CÁLCULO DE FRICCIÓN VISCOSA (b) (SIN TOOLBOXES)
% =========================================================
clc; clear; close all;

% 1. Cargar datos saltando el problema de la configuración regional
fid = fopen(fullfile(fileparts(mfilename('fullpath')),'..','..','Pruebas_experimentales','Datos_previos','datos_puerta.csv'), 'r');
if fid == -1
    error('No se encontró el archivo datos_puerta.csv. Verifica que esté en la carpeta actual.');
end

% Leer estrictamente 2 columnas separadas por coma, saltando la cabecera
C = textscan(fid, '%f %f', 'Delimiter', ',', 'HeaderLines', 1);
fclose(fid);

% Asignar las columnas
tiempo_s = C{1} / 1000; % Convertir ms a segundos
angulo = C{2};

% 2. Aislar la respuesta libre (Ignorar cuando la sostenías con la mano)
[~, idx_max] = max(angulo); % Encuentra el momento de los 42.69 grados

% Encuentra el momento en que la puerta cae y cruza el 0 por primera vez
idx_cruce_cero = idx_max + find(angulo(idx_max:end) <= 0, 1) - 1;

% Separar solo los datos de oscilación libre
ang_libre = angulo(idx_cruce_cero:end);

% 3. Graficar la señal completa (Línea en negro 'k-')
figure('Name', 'Respuesta Libre de la Puerta', 'NumberTitle', 'off');
plot(tiempo_s, angulo, 'k-', 'LineWidth', 1.5); hold on;
grid on;
title('Prueba de Decaimiento Logarítmico - Puerta de Icopor');
xlabel('Tiempo (segundos)');
ylabel('Ángulo (grados)');

% 4. ENCONTRAR PICOS MANUALMENTE (Reemplazo de findpeaks)
picos = [];
indices_libre = [];
for k = 2:(length(ang_libre)-1)
    % Si el punto es mayor que el anterior Y mayor que el siguiente (es una cresta)
    if ang_libre(k) > ang_libre(k-1) && ang_libre(k) > ang_libre(k+1)
        % Y si además es mayor a 1.0 grado (para filtrar el ruido del piso)
        if ang_libre(k) > 1.0
            picos(end+1) = ang_libre(k);
            indices_libre(end+1) = k; % Guardamos su posición
        end
    end
end

% 5. Cálculos del sistema
if length(picos) >= 2
    % Ajustar los índices al tiempo original para graficarlos
    indices_reales = indices_libre + idx_cruce_cero - 1;

    % Marcar los picos con círculos rojos en la gráfica
    plot(tiempo_s(indices_reales), picos, 'ro', 'MarkerSize', 8, 'LineWidth', 2);

    % Extraer los datos físicos de los dos primeros picos
    theta1 = picos(1);
    theta2 = picos(2);
    Td = tiempo_s(indices_reales(2)) - tiempo_s(indices_reales(1));

    % ---------------------------------------------------------
    % ECUACIONES DEL SISTEMA (DECREMENTO LOGARÍTMICO)
    % ---------------------------------------------------------
    delta = log(theta1 / theta2);
    zeta = delta / sqrt(4*pi^2 + delta^2);
    wd = (2*pi) / Td;
    wn = wd / sqrt(1 - zeta^2);

    % !!! IMPORTANTE: REEMPLAZA ESTE VALOR LUEGO !!!
    % Inercia temporal para que el código corra (kg * m^2)
    I_puerta = 1.268e-5; 

    % Cálculo final del coeficiente de fricción
    b = 2 * zeta * wn * I_puerta;

    % Imprimir resultados en la terminal
    fprintf('\n=== EXTRACCIÓN DE DATOS ===\n');
    fprintf('Primer Pico (Theta 1) : %.2f°\n', theta1);
    fprintf('Segundo Pico (Theta 2): %.2f°\n', theta2);
    fprintf('Período (Td)          : %.3f s\n', Td);
    fprintf('\n=== RESULTADOS DEL SISTEMA ===\n');
    fprintf('Amortiguamiento (zeta): %.4f\n', zeta);
    fprintf('Frecuencia Nat (Wn)   : %.4f rad/s\n', wn);
    fprintf('Fricción Viscosa (b)  : %.6f N*m*s\n', b);
    fprintf('==============================\n');
else
    disp('No se encontraron suficientes picos. Verifica los datos.');
end