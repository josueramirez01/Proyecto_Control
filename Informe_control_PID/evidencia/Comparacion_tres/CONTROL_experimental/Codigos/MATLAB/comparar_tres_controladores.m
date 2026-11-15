function resumen = comparar_tres_controladores(carpeta)
% Compara capturas del protocolo 30 -> 40 -> 50 -> 30 grados.
raiz = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if nargin < 1
    carpeta = fullfile(raiz,'Pruebas_experimentales','Tres_controladores');
end
salida = fullfile(carpeta,'Resultados');
if ~isfolder(salida), mkdir(salida); end
archivos = dir(fullfile(carpeta,'*_completo.csv'));
assert(~isempty(archivos),'No se encontraron secuencias completas.');
nombres = ["PID","Adelanto","Atraso"];
colores = lines(3);
resumen = table();
for n = 1:numel(archivos)
    d = readtable(fullfile(carpeta,archivos(n).name));
    id = unique(d.controlador);
    rep = unique(d.repeticion);
    assert(isscalar(id) && isscalar(rep) && all(d.activo==1));
    assert(isequal(unique(d.tramo),(1:4)') && all(diff(d.tiempo_ms)>0));
    refs = [30 40 50 30];
    saltos = diff([0 refs]); % El primer arranque parte del cero nominal de la puerta.
    for j = 1:4
        q = d(d.tramo==j,:);
        t = (q.tiempo_ms-q.tiempo_ms(1))/1000;
        assert(all(q.referencia_deg==refs(j)) && t(end)>=20);
        fin = t>=t(end)-5;
        e = q.error_deg;
        assert(all(isfinite([e,q.angulo_deg,q.pwm]),'all') && ...
            all(abs(e-(refs(j)-q.angulo_deg))<0.021),'Registro angular inconsistente.');
        exceso = max(0,max(sign(saltos(j))*(q.angulo_deg-refs(j))));
        fuera = find(abs(e)>2,1,'last');
        ts = NaN; % Sin establecimiento observado en la ventana.
        if isempty(fuera), ts=0;
        elseif fuera+1<height(q), ts=t(fuera+1); end % Una muestra aislada no acredita permanencia.
        fila = table(string(archivos(n).name),nombres(id),rep,j,refs(j),height(q), ...
            sqrt(mean(e.^2)), mean(e(fin)),max(q.angulo_deg(fin))-min(q.angulo_deg(fin)), ...
            sqrt(mean(e(fin).^2)),mean(abs(e(fin))<=2)*100,ts,mean(q.pwm), ...
            mean(q.pwm==10 | q.pwm==255)*100,'VariableNames', ...
            {'archivo','controlador','repeticion','tramo','referencia_deg','muestras',...
             'RMSE_deg','sesgo_final_deg','pico_pico_final_deg','RMSE_final_deg',...
             'en_banda_final_pct','establecimiento_2deg_s','PWM_medio','saturacion_pct'});
        fila.sobreimpulso_deg = exceso;
        fila.sobreimpulso_pct = 100*exceso/abs(saltos(j));
        fila.establecimiento_observado = isfinite(ts);
        resumen = [resumen;fila]; %#ok<AGROW>
    end
    if n==1
        fig=figure('Visible','off','Color','w','Position',[100 100 1050 850]);
        tiledlayout(3,1);
        etiquetas=["Ángulo (°)","Error (°)","PWM (cuentas)"];
        for k=1:3
            ax(k)=nexttile; hold(ax(k),'on'); grid(ax(k),'on'); ylabel(ax(k),etiquetas(k));
        end
        xlabel(ax(3),'Tiempo desde la primera muestra activa (s)');
    end
    t=(d.tiempo_ms-d.tiempo_ms(1))/1000;
    if n==1, stairs(ax(1),t,d.referencia_deg,'k--','DisplayName','Referencia'); end
    valores=[d.angulo_deg,d.error_deg,d.pwm];
    estilos=["-","--"];
    for k=1:3
        plot(ax(k),t,valores(:,k),'Color',colores(id,:),'LineStyle',estilos(1+mod(rep-1,2)), ...
            'DisplayName',sprintf('%s R%d',nombres(id),rep));
    end
end
legend(ax(1),'Location','eastoutside');
linkaxes(ax,'x');
writetable(resumen,fullfile(salida,'metricas_por_tramo.csv'));
comparacion = groupsummary(resumen,{'controlador','tramo','referencia_deg'},'mean',...
    {'RMSE_deg','RMSE_final_deg','sesgo_final_deg','pico_pico_final_deg','en_banda_final_pct',...
     'saturacion_pct','sobreimpulso_deg','sobreimpulso_pct'});
for g=1:height(comparacion)
    grupo=resumen.controlador==comparacion.controlador(g) & resumen.tramo==comparacion.tramo(g);
    comparacion.pasadas_con_establecimiento(g)=sum(resumen.establecimiento_observado(grupo));
end
writetable(comparacion,fullfile(salida,'comparacion_por_referencia.csv'));
exportgraphics(fig,fullfile(salida,'comparacion.png'),'Resolution',150);
close(fig);
end
