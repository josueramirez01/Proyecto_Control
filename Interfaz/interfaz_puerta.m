function ventana = interfaz_puerta
% Panel serie para el emisor ESP32. Ejecutar interfaz_puerta en MATLAB.
puerto = [];
datos = zeros(0,7);
ultimoDato = [];
reloj = [];
pendiente = '';
movimientoPendiente = [];
ventana = uifigure('Name','Control de la puerta','Position',[80 60 1200 780]);
ventana.CloseRequestFcn = @cerrar;
panel = uigridlayout(ventana,[1 2],'ColumnWidth',{280,'1x'},'Padding',[16 16 16 16]);
controles = uigridlayout(panel,[17 1],'RowHeight',{30,30,30,34,25,34,25,34,34,34,28,34,34,34,55,40,'1x'});
uilabel(controles,'Text','CONTROL DE LA PUERTA','FontSize',18,'FontWeight','bold');
selectorPuerto = uidropdown(controles,'Items',{'COM8'},'Editable','on');
uibutton(controles,'Text','Buscar puertos','ButtonPushedFcn',@buscarPuertos);
uibutton(controles,'Text','Conectar / desconectar','ButtonPushedFcn',@conectar);
uilabel(controles,'Text','Ángulo solicitado (grados)');
referencia = uieditfield(controles,'numeric','Value',30,'Limits',[0.1 70]);
uilabel(controles,'Text','Controlador');
controlador = uidropdown(controles,'Items',{'PID','Adelanto','Atraso'});
uibutton(controles,'Text','Aplicar ángulo y controlador','ButtonPushedFcn',@aplicar);
uibutton(controles,'Text','Activar controlador','ButtonPushedFcn',@activar);
uilabel(controles,'Text','Movimiento del carro · pulsos de 0,4 s');
uibutton(controles,'Text','Avanzar','ButtonPushedFcn',@(~,~)mover(1));
uibutton(controles,'Text','Retroceder','ButtonPushedFcn',@(~,~)mover(2));
uibutton(controles,'Text','DETENER TODO','BackgroundColor',[0.8 0.2 0.16],...
    'FontColor',[1 1 1],'ButtonPushedFcn',@(~,~)enviar('STOP'));
estado = uilabel(controles,'Text','Desconectado','WordWrap','on');
estadoMovimiento = uilabel(controles,'Text','Movimiento sin orden','WordWrap','on');
uibutton(controles,'Text','Guardar registro CSV','ButtonPushedFcn',@guardar);
graficas = uigridlayout(panel,[3 1]);
ax = gobjects(1,3);
lineas = gobjects(1,4);
titulos = {'Ángulo medido y referencia','Error de seguimiento','Señal de control'};
unidades = {'Grados','Grados','PWM (cuentas)'};
for k=1:3
    ax(k)=uiaxes(graficas);
    title(ax(k),titulos{k}); ylabel(ax(k),unidades{k}); xlabel(ax(k),'Tiempo (s)');
    grid(ax(k),'on'); hold(ax(k),'on');
    lineas(k)=plot(ax(k),NaN,NaN,'LineWidth',1.4,'Color',[0.05 0.35 0.65]);
end
lineas(4)=plot(ax(1),NaN,NaN,'--','LineWidth',1.2,'Color',[0.85 0.35 0.1]);
legend(ax(1),{'Ángulo','Referencia'},'Location','northwest');
ylim(ax(3),[0 260]);
reloj=timer('ExecutionMode','fixedSpacing','Period',0.2,'TimerFcn',@actualizar);
start(reloj);
buscarPuertos([],[]);

    function buscarPuertos(~,~)
        lista=cellstr(serialportlist("available"));
        if isempty(lista), lista={'COM8'}; end
        selectorPuerto.Items=lista;
        selectorPuerto.Value=lista{1};
    end

    function mover(sentido)
        if enviar(sprintf('MOVE=%d',sentido))
            movimientoPendiente=tic;
            estadoMovimiento.Text='Esperando confirmación del emisor…';
        end
    end

    function conectar(~,~)
        if ~isempty(puerto)
            desconectar;
            return
        end
        if ~isempty(datos)
            opcion=uiconfirm(ventana,'La conexión nueva inicia otro registro. Guarda antes el CSV si lo necesitas.',...
                'Nueva sesión','Options',{'Continuar','Cancelar'},'DefaultOption',2,'CancelOption',2);
            if strcmp(opcion,'Cancelar'), return; end
        end
        try
            puerto=serialport(selectorPuerto.Value,115200,'Timeout',0.2);
            configureTerminator(puerto,"LF");
            flush(puerto);
            datos=zeros(0,7);
            pendiente='';
            ultimoDato=tic;
            enviar('STOP'); enviar('CSV');
            estado.Text='Conectado · esperando telemetría';
        catch err
            desconectar;
            estado.Text=err.message;
        end
    end

    function correcto = enviar(comando)
        correcto=false;
        if isempty(puerto)
            estado.Text='Conecta el emisor para enviar órdenes.';
            return
        end
        try
            writeline(puerto,comando);
            correcto=true;
        catch err
            desconectar;
            estado.Text=err.message;
        end
    end

    function correcto = aplicar(~,~)
        correcto=false;
        if ~isfinite(referencia.Value) || referencia.Value<=0 || referencia.Value>70
            estado.Text='Introduce un ángulo mayor que 0 y hasta 70°.';
            return
        end
        id=find(strcmp(controlador.Items,controlador.Value),1);
        correcto=enviar(sprintf('CTRL=%d',id)) && enviar(sprintf('%.2f',referencia.Value));
    end

    function activar(~,~)
        if aplicar([],[]), enviar('START'); end
    end

    function actualizar(~,~)
        if isempty(puerto), return; end
        try
            enviar('PING');
            if isempty(puerto), return; end
            disponibles=puerto.NumBytesAvailable;
            if disponibles>0
                pendiente=[pendiente char(read(puerto,disponibles,'uint8'))];
            end
            for n=1:50
                fin=find(pendiente==newline,1);
                if isempty(fin), break; end
                mensaje=strtrim(string(pendiente(1:fin-1)));
                pendiente=pendiente(fin+1:end);
                muestra=sscanf(mensaje,'%f,%f,%f,%f,%f,%f,%f');
                if numel(muestra)==7 && all(isfinite(muestra)) && ismember(muestra(2),1:3) && ismember(muestra(3),[0 1])
                    if ~isempty(datos) && muestra(1)<datos(end,1)
                        desconectar;
                        estado.Text='El emisor se reinició. Guarda el registro y reconecta.';
                        return
                    end
                    datos(end+1,:)=muestra'; %#ok<AGROW>
                    ultimoDato=tic;
                    modos={'PID','Adelanto','Atraso'};
                    actividad={'Apagado','Activo'};
                    estado.Text=sprintf('%s · %s\nRef %.2f° · Ángulo %.2f° · Error %.2f° · PWM %.0f',...
                        actividad{1+logical(muestra(3))},modos{muestra(2)},muestra(4),muestra(5),muestra(6),muestra(7));
                elseif startsWith(mensaje,"MOVE,")
                    movimientoPendiente=[];
                    estadoMovimiento.Text='Orden recibida por el emisor · pulso 0,4 s';
                elseif strlength(mensaje)>0
                    estado.Text=char(mensaje);
                end
            end
            if ~isempty(movimientoPendiente) && toc(movimientoPendiente)>1
                movimientoPendiente=[];
                estadoMovimiento.Text='Sin confirmación MOVE. Revisa el firmware cargado.';
            end
            if toc(ultimoDato)>3
                desconectar;
                estado.Text='Sin telemetría. Conexión cerrada y parada solicitada.';
                return
            end
            if isempty(datos), return; end
            t=(datos(:,1)-datos(1,1))/1000;
            visible=t>=max(0,t(end)-60);
            columnas=[5 6 7 4];
            for curva=1:4
                lineas(curva).XData=t(visible);
                lineas(curva).YData=datos(visible,columnas(curva));
            end
            drawnow limitrate;
        catch err
            desconectar;
            estado.Text=err.message;
        end
    end

    function guardar(~,~)
        if isempty(datos), estado.Text='Todavía no hay muestras para guardar.'; return; end
        [archivo,carpeta]=uiputfile('*.csv','Guardar medición','registro_puerta.csv');
        if isequal(archivo,0), return; end
        tabla=array2table(datos,'VariableNames',{'tiempo_ms','controlador','activo',...
            'referencia_deg','angulo_deg','error_deg','pwm'});
        writetable(tabla,fullfile(carpeta,archivo));
    end

    function desconectar
        movimientoPendiente=[];
        if ~isempty(puerto)
            try
                writeline(puerto,'STOP');
            catch
                % El emisor también supervisa la pérdida de PING.
            end
            delete(puerto);
            puerto=[];
        end
        estado.Text='Desconectado';
    end

    function cerrar(~,~)
        if ~isempty(reloj), stop(reloj); delete(reloj); end
        desconectar;
        delete(ventana);
    end
end
