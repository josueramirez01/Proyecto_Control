function calcular_adelanto
% Desde evidencia. Sin toolboxes adicionales.
base=fullfile(fileparts(mfilename('fullpath')),'Banco_multireferencia');
for f=["002422","000430"]
    d=readtable(fullfile(base,"mediciones_20261110_"+f+".csv"),'TextType','string');
    tramos=["incremento","regreso1","decremento","regreso2"];
    t=[]; y=[]; amplitud=[]; niveles=[];
    for nombre=tramos
        idx=find(d.tramo==nombre);
        if isempty(idx), continue; end
        previo=mean(d.angulo_grados(idx(1)-100:idx(1)-1));
        final=mean(d.angulo_grados(idx(end)-99:idx(end)));
        n=idx(1:30);
        t=[t;(d.tiempo_emisor_ms(n)-d.tiempo_emisor_ms(n(1)))/1000];
        y=[y;d.angulo_grados(n)-previo];
        amplitud=[amplitud;repmat(final-previo,30,1)];
        niveles=[niveles;d.pwm(idx(end)),final];
    end
    [~,hi]=max(niveles(:,1)); [~,lo]=min(niveles(:,1));
    k=(niveles(hi,2)-niveles(lo,2))/(niveles(hi,1)-niveles(lo,1));
    J=inf;
    for ret=0:.02:.8
        for tau=.1:.02:4
            residuo=y-amplitud.*(1-exp(-max(t-ret,0)/tau));
            j=sum(residuo.^2);
            if j<J, J=j; L=ret; Tp=tau; end
        end
    end
    if f=="002422"
        w=1; alpha=(1-sind(20))/(1+sind(20));
        T=1/(w*sqrt(alpha)); F=alpha*T;
        K=sqrt(alpha)*hypot(1,w*Tp)/k;
        h=.01; disp([K T alpha (2*F-h)/(2*F+h) K*(h+2*T)/(h+2*F) K*(h-2*T)/(h+2*F)])
    end
    cruz=fzero(@(v) K*k*hypot(1,v*T)/(hypot(1,v*F)*hypot(1,v*Tp))-1,[.001 100]);
    margen=180+atan2d(cruz*T,1)-atan2d(cruz*F,1)-atan2d(cruz*Tp,1)-rad2deg(cruz*L);
    disp([k Tp L J cruz margen])
end
end
