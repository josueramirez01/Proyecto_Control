% Comparación de las tres activaciones a 30 grados y 30 cm.
raiz = fileparts(fileparts(fileparts(mfilename('fullpath'))));
carpeta = fullfile(raiz,'Pruebas_experimentales');
fig = figure('Color','w','Position',[100 100 1000 760]);
tiledlayout(3,1,'TileSpacing','compact');
for j = 1:3
    a = readmatrix(fullfile(carpeta,'pruebas 30° 30cm',sprintf('ensayo%d.txt',j)), ...
        'Delimiter',',','NumHeaderLines',1);
    assert(size(a,2)==3 && all(isfinite(a),'all') && all(a(:,1)==30));
    t = (0:size(a,1)-1)*0.1;
    nexttile; yyaxis left;
    plot(t,a(:,2)); hold on; yline(29.4,'--'); yline(30.6,'--'); ylim([-5 38]);
    ylabel('Ángulo (°)'); yyaxis right; stairs(t,a(:,3)); ylim([160 205]);
    ylabel('PWM'); xlim([0 38]); grid on; title(sprintf('Ensayo %d',j));
end
xlabel('Tiempo nominal desde la primera muestra (s)');
exportgraphics(fig,fullfile(raiz,'Figuras','PID_30_medido.png'),'Resolution',150);
