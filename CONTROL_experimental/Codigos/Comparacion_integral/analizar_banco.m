function analizar_banco(archivo)
% Analizar un registro de la secuencia automática conservando ambos sentidos.
d = readtable(archivo,'TextType','string');
t = (d.tiempo_emisor_ms-d.tiempo_emisor_ms(1))/1000;
tramos = unique(d.tramo,'stable');
filas = cell(numel(tramos),12);
for j=1:numel(tramos)
    idx=find(d.tramo==tramos(j));
    % En escalones de 20 s se descartan los primeros 10 s del nuevo nivel.
    ventana=min(20,round((t(idx(end))-t(idx(1)))/2));
    cola=idx(t(idx)>=t(idx(end))-ventana);
    y=d.angulo_grados(cola); u=d.pwm(cola); r=d.referencia_grados(cola(1));
    enBanda=NaN; rmse=NaN;
    if isfinite(r)
        enBanda=100*mean(abs(y-r)<=3); rmse=sqrt(mean((r-y).^2));
    end
    filas(j,:)={tramos(j),numel(idx),ventana,r,mean(y),min(y),max(y), ...
        max(y)-min(y),rmse,enBanda,mean(u),max(d.pwm(idx))};
end
res=cell2table(filas,'VariableNames',{'Tramo','N','Ventana_s','Ref_deg','Media_deg',...
    'Min_deg','Max_deg','PicoPico_deg','RMSE_deg','Dentro3_pct','PWM_medio','PWM_max'});
[ruta,nombre]=fileparts(archivo);
writetable(res,fullfile(ruta,[nombre '_resumen.csv'])); disp(res)
fig=figure('Color','w','Position',[100 100 1250 750]); tiledlayout(2,1);
ax=nexttile; plot(t,d.angulo_grados,'Color',[.1 .38 .63]); hold on;
stairs(t,d.referencia_grados,'--','Color',[.72 .27 .12]); ylabel('Ángulo (°)');
legend('Puerta','Referencia PID','Location','best'); grid on;
title('Ensayo físico de la puerta'); ax2=nexttile; stairs(t,d.pwm,'Color',[.18 .45 .30]);
ylabel('Mando PWM'); xlabel('Tiempo del emisor (s)'); grid on;
for j=2:numel(tramos)
    x=t(find(d.tramo==tramos(j),1)); xline(ax,x,':'); xline(ax2,x,':');
end
linkaxes([ax ax2],'x'); xlim([0 t(end)]);
exportgraphics(fig,fullfile(ruta,[nombre '.png']),'Resolution',150);
end
