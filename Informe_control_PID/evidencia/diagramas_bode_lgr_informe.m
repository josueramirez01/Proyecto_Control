function diagramas_bode_lgr_informe
% Reproduce los diagramas del informe con bode y rlocus (Control System Toolbox).
% No conecta puertos ni modifica firmware. Exporta PNG, PDF y FIG.
carpeta = fileparts(mfilename('fullpath'));
proyecto = fileparts(fileparts(fileparts(carpeta)));
salida = fullfile(proyecto,'Informe_control_PID','diagramas_control');
if ~isfolder(salida), mkdir(salida); end
s = tf('s');
w = logspace(-2,1.3,1200);

% PID: parametros documentados; ganancias calculadas sin redondear a priori.
k = 0.217366; T = 0.240744; L = 0.558706; lambda = 0.8;
Tf = lambda*L/(2*(lambda+L));
Ki = 1/(k*(lambda+L)); Kp = Ki*(T+L/2-Tf);
Kd = Ki*T*L/2-Kp*Tf;
Cpid = Kp+Ki/s+Kd*s/(1+Tf*s);
Gpid = tf(k,[T 1],'InputDelay',L);
[np,dp] = pade(L,1);
GpidPade = tf(k,[T 1])*tf(np,dp);
Lpid = Cpid*Gpid;
LpidPade = minreal(Cpid*GpidPade,1e-6);

G1 = 0.65149/(1+1.96*s);
G2 = tf(0.65098,[0.86 1],'InputDelay',0.20);
alpha = (1-sind(20))/(1+sind(20));
Ta = 1/sqrt(alpha); Fa = alpha*Ta;
Kc = sqrt(alpha)*sqrt(1+1.96^2)/0.65149;
Cadelanto = Kc*(1+Ta*s)/(1+Fa*s);

a = 1/1.96; b = 0.65149/1.96; p = 0.1;
sd = -0.8+0.35i;
thetaCero = angle(sd+a)+angle(sd+p)-pi;
zc = 0.8+0.35/tan(thetaCero);
K = abs(sd+a)*abs(sd+p)/(b*abs(sd+zc));
Catraso = K*(s+zc)/(s+p);

crearBode(Lpid,LpidPade,w,'PID: lazo abierto continuo', ...
    {'Retardo exacto','Pade de primer orden'},salida,'bode_pid');
crearBode(Cadelanto*G1,Cadelanto*G2,w,'Adelanto: lazo abierto continuo', ...
    {'Modelo nominal','Modelo alternativo con retardo'},salida,'bode_adelanto');
crearBode(Catraso*G1,Catraso*G2,w,'Atraso: lazo abierto continuo', ...
    {'Modelo nominal','Modelo alternativo con retardo'},salida,'bode_atraso');

% q multiplica el controlador completo; q=1 conserva las ganancias elegidas.
crearLGR(LpidPade,1,linspace(0,8,1601),[-7 4],[-7 7], ...
    'PID: LGR racional con Pade (multiplicador q)',salida,'lgr_pid');
crearLGR(Cadelanto*G1,1,linspace(0,12,1201),[-8 0.2],[-1 1], ...
    'Adelanto: LGR nominal (multiplicador q)',salida,'lgr_adelanto');
% Aqui rlocus varia K: se retira K del compensador antes de trazar.
crearLGR((s+zc)/(s+p)*G1,K,linspace(0,12,1201),[-4.5 0.2],[-0.6 0.6], ...
    'Atraso: LGR nominal (ganancia K)',salida,'lgr_atraso');

polosAtraso = pole(feedback(Catraso*G1,1));
assert(max(abs(sort(imag(polosAtraso))-[-0.35;0.35]))<1e-6);
assert(max(abs(real(polosAtraso)+0.8))<1e-6);
[~,mf1,~,wc1]=margin(Cadelanto*G1);
[~,mf2,~,wc2]=margin(Cadelanto*G2);
[~,mfa1,~,wca1]=margin(Catraso*G1);
[~,mfa2,~,wca2]=margin(Catraso*G2);
fid = fopen(fullfile(salida,'verificacion_matlab.txt'),'w');
assert(fid>=0,'No se pudo abrir el registro de verificacion.');
limpieza = onCleanup(@() fclose(fid));
fprintf(fid,'Generado con MATLAB %s\n',version);
fprintf(fid,'Funciones de trazado: bode y rlocus\n');
fprintf(fid,'PID: Kp=%.9f Ki=%.9f Kd=%.9f Tf=%.9f\n',Kp,Ki,Kd,Tf);
fprintf(fid,'Adelanto: Kc=%.9f T=%.9f F=%.9f\n',Kc,Ta,Fa);
fprintf(fid,'Adelanto nominal: MF=%.6f grados wc=%.6f rad/s\n',mf1,wc1);
fprintf(fid,'Adelanto alternativo: MF=%.6f grados wc=%.6f rad/s\n',mf2,wc2);
fprintf(fid,'Atraso: K=%.9f z=%.9f p=%.9f\n',K,zc,p);
fprintf(fid,'Atraso nominal: MF=%.6f grados wc=%.6f rad/s\n',mfa1,wca1);
fprintf(fid,'Atraso alternativo: MF=%.6f grados wc=%.6f rad/s\n',mfa2,wca2);
fprintf(fid,'Polos atraso: %.6f +/-%0.6fi\n',real(polosAtraso(1)),abs(imag(polosAtraso(1))));
disp('Diagramas generados y polos objetivo verificados.');
disp(salida);
end

function crearBode(lazo1,lazo2,w,titulo,etiquetas,salida,nombre)
f = figure('Name',titulo,'Theme','light','Color','w','Position',[100 100 960 650]);
bode(lazo1,lazo2,w); grid on;
title(titulo); legend(etiquetas,'Location','southwest');
drawnow;
exportgraphics(f,fullfile(salida,[nombre '.png']),'Resolution',200);
exportgraphics(f,fullfile(salida,[nombre '.pdf']),'ContentType','vector');
savefig(f,fullfile(salida,[nombre '.fig']));
end

function crearLGR(lazo,ganancia,vectorGanancias,xlimites,ylimites,titulo,salida,nombre)
f = figure('Name',titulo,'Theme','light','Color','w','Position',[120 120 960 550]);
rlocus(lazo,vectorGanancias); grid on; hold on;
polos = pole(feedback(ganancia*lazo,1));
plot(real(polos),imag(polos),'rp','MarkerSize',13,'LineWidth',2);
xlim(xlimites); ylim(ylimites);
title(sprintf('%s; seleccion = %.6f',titulo,ganancia));
xlabel('Parte real (s^{-1})'); ylabel('Parte imaginaria (s^{-1})');
drawnow;
exportgraphics(f,fullfile(salida,[nombre '.png']),'Resolution',200);
exportgraphics(f,fullfile(salida,[nombre '.pdf']),'ContentType','vector');
savefig(f,fullfile(salida,[nombre '.fig']));
end
