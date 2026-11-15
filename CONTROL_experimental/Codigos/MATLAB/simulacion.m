% =========================================================================
% SCRIPT MATLAB: CAÍDA LIBRE DE LA PUERTA (TEÓRICO VS EXPERIMENTAL)
% =========================================================================
clc; clear; close all;

%% 1. PARÁMETROS FÍSICOS DEL MODELO
I = 1.268e-5;      % Inercia de la puerta (kg*m^2)
b = 2.739e-5;      % Fricción viscosa (N*m*s)
Kg = 0.001174;     % Resorte gravitacional original (m*g*d) en N*m/rad

% Ajuste estricto al Modelo Teórico linealizado en 30 grados
K_theta = Kg * cos(30 * pi/180); 

%% 2. CAÍDA LIBRE (SINCRONIZADA VISUALMENTE)
figure('Name', 'Caída Libre: Teórico vs Experimental', 'NumberTitle', 'off', 'Position', [100, 100, 700, 450]);

try
    % Cargar datos experimentales de la caída libre
    datos_caida = readmatrix(fullfile(fileparts(mfilename('fullpath')),'..','..','Pruebas_experimentales','Datos_previos','datos_puerta.csv'));
    t_exp = datos_caida(:, 1) / 1000; % Convertir de ms a segundos
    ang_exp = datos_caida(:, 2);
    
    % Graficar toda la señal real en rojo (SE ELIMINÓ EL '%' COMENTARIO)
    plot(t_exp, ang_exp, 'r-', 'LineWidth', 1.5, 'DisplayName', 'Experimental (MT6701)'); hold on;
    
    % --- SINCRONIZACIÓN AUTOMÁTICA ---
    [theta_max, idx_pico] = max(ang_exp);
    idx_caida_relativo = find(ang_exp(idx_pico:end) < (theta_max - 0.5), 1);
    idx_soltar = idx_pico + idx_caida_relativo - 2; 
    
    if isempty(idx_soltar)
        idx_soltar = idx_pico;
    end
    t_inicio_caida = t_exp(idx_soltar);
    theta_0 = ang_exp(idx_soltar);
    
    % --- SIMULACIÓN DEL MODELO TEÓRICO ---
    t_teo_caida = 0:0.01:7; 
    
    % Se usa K_theta en lugar de Kg para concordar con la función de transferencia
    w_n = sqrt(K_theta/I);
    zeta = b / (2*sqrt(I*K_theta));
    wd = w_n * sqrt(1 - zeta^2);
    
    ang_teo = theta_0 * exp(-zeta*w_n*t_teo_caida) .* (cos(wd*t_teo_caida) + (zeta/sqrt(1-zeta^2))*sin(wd*t_teo_caida));
    
    % Desplazar el tiempo teórico
    t_teo_grafica = t_teo_caida + t_inicio_caida;
    
    % Graficar el modelo teórico en azul discontinuo
    plot(t_teo_grafica, ang_teo, 'b--', 'LineWidth', 2.5, 'DisplayName', 'Modelo Teórico Lineal (30°)');
    
    % --- ESTÉTICA DE LA GRÁFICA ---
    title('Caída Libre de la Puerta (Tiempo Sincronizado)', 'FontSize', 14, 'FontWeight', 'bold');
    xlabel('Tiempo (s)', 'FontSize', 12); 
    ylabel('Ángulo (grados)', 'FontSize', 12);
    legend('Location', 'northeast', 'FontSize', 11); 
    grid on; 
    xlim([0, max(t_exp)]);
    ylim([-30, 50]);
catch
    fprintf('Error: No se encontró el archivo "datos_puerta.csv". Verifica que esté en la misma carpeta.\n');
end