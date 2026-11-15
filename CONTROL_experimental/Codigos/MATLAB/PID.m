function PID(archivoNuevo)
% PID o PID('captura.txt'). Una activación a 30 grados por archivo.
raiz = fileparts(fileparts(fileparts(mfilename('fullpath'))));
carpeta = fullfile(raiz,'Pruebas_experimentales');
niveles = [150 160 170 180 190];
medias = zeros(size(niveles));
cruces = zeros(2,2);
for j = 1:numel(niveles)
    a = leer(fullfile(carpeta,'pruebas PWM',sprintf('PWM %d.txt',niveles(j))));
    y = a(:,2);
    medias(j) = mean(y(floor(0.7*numel(y))+1:end));
    if ismember(niveles(j),[170 180])
        for h = 1:2
            fracciones = [0.283 0.632];
            nivel = y(1)+fracciones(h)*(medias(j)-y(1));
            n = find(y>=nivel,1);
            cruces(j-2,h) = 0.1*(n-2+(nivel-y(n-1))/(y(n)-y(n-1)));
        end
    end
end
T = mean(1.5*(cruces(:,2)-cruces(:,1)));
L = mean(cruces(:,2))-T;
k = (medias(4)-medias(3))/10;
lambda = 0.8;
Tf = lambda*L/(2*(lambda+L));
Ki = 1/(k*(lambda+L));
Kp = Ki*(T+L/2-Tf);
Kd = Ki*T*L/2-Kp*Tf;
fprintf('T %.6f L %.6f k %.6f Kp %.6f Ki %.6f Kd %.6f Tf %.6f\n',T,L,k,Kp,Ki,Kd,Tf);
% LGR del modelo racional alrededor de 30 grados (Padé de orden uno).
s = tf('s');
G = k*(1-L*s/2)/((1+T*s)*(1+L*s/2));
C = Kp+Ki/s+Kd*s/(1+Tf*s);
figure('Name','LGR local'); rlocus(minreal(C*G)); hold on;
polos = pole(feedback(C*G,1)); plot(real(polos),imag(polos),'kx'); grid on;
disp('Polos de la interconexión racional con ganancia unitaria'); disp(polos);
% Simulación con el retardo explícito y la curva estática por tramos.
dt = 0.01; t = (0:dt:12)'; y = zeros(size(t)); u = y;
tablaU = [0 niveles 255]; tablaY = [0 medias 54.82];
base = interp1(tablaY,tablaU,30); anterior = 0; v = 0; I = 0;
for n=1:numel(t)
    if n>1
        idx = n-1-round(L/dt);
        meta = 0;
        if idx>=1, meta = interp1(tablaU,tablaY,u(idx)); end
        y(n) = meta+(y(n-1)-meta)*exp(-dt/T);
    end
    e = 30-y(n); v = v+dt/(Tf+dt)*((y(n)-anterior)/dt-v);
    w = max(0,min(1,(t(n)-1.20)/0.40));
    parcial = base+w*(Kp*e-Kd*v)+I;
    inc = w*Ki*dt*e;
    I = I+min(max(inc,min(0,10-parcial)),max(0,255-parcial));
    u(n) = round(max(10,min(255,base+w*(Kp*e-Kd*v)+I)));
    anterior = y(n);
end
a = leer(fullfile(carpeta,'Datos_previos','pid_anterior_30.csv'));
figure('Name','Ensayos y predicción'); tiledlayout(2,1);
ax1 = nexttile; hold on; grid on; ylabel('Ángulo (grados)'); yline(30,'--','30°');
ax2 = nexttile; hold on; grid on; ylabel('PWM'); xlabel('Tiempo (s)');
traza(ax1,ax2,(0:size(a,1)-1)'*.1,a(:,2),a(:,3),'PID anterior medido');
traza(ax1,ax2,t,y,u,'PID nuevo simulado');
if nargin>0
    a = leer(archivoNuevo);
    assert(all(abs(a(:,1)-30)<0.01),'Usar un único ensayo a 30 grados.');
    traza(ax1,ax2,(0:size(a,1)-1)'*.1,a(:,2),a(:,3),'PID nuevo medido');
end
legend(ax1,'show'); legend(ax2,'show');
end

function a = leer(ruta)
lineas = splitlines(string(fileread(ruta)));
tokens = regexp(cellstr(lineas),'^\s*([+-]?[\d.]+),([+-]?[\d.]+),(\d+)\s*$','tokens','once');
tokens = tokens(~cellfun('isempty',tokens));
assert(~isempty(tokens),'Registro vacío o formato incompatible');
a = str2double(vertcat(tokens{:}));
end

function traza(ax1,ax2,t,y,u,nombre)
plot(ax1,t,y,'DisplayName',nombre); stairs(ax2,t,u,'DisplayName',nombre);
cola = floor(.7*numel(y))+1:numel(y); e = 30-y;
ultimo = find(abs(e)>.6,1,'last'); ts = NaN;
if isempty(ultimo), ts=0;
elseif t(end)-t(ultimo)>=1 && ultimo<numel(t), ts=t(ultimo+1); end
fprintf('%s: pico %.2f, Mp %.2f%%, Ts2%% %.2f s, error medio %.3f, RMSE %.3f, pico-pico %.2f, PWMmax %.0f\n',...
    nombre,max(y),100*max(0,max(y)-30)/30,ts,mean(e(cola)),sqrt(mean(e(cola).^2)),max(y(cola))-min(y(cola)),max(u));
end


