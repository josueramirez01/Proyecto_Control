#include "Reloj.h"
#include "controladores/01_PID/PID.h"
#include "controladores/02_Adelanto_de_fase/Adelanto.h"
#include "controladores/03_Atraso_de_fase/Atraso.h"
#include <Arduino.h>
#include <WiFi.h>
#include <esp_now.h>
#include <Wire.h>
#include <stdlib.h>
#include <ctype.h>

const uint8_t receptor[] = {0xB4, 0xBF, 0xE9, 0x62, 0x60, 0xC8};
struct Comando { int traccion; int pwm_ventilador; };
Comando paquete = {};
const int adelante = 12, atras = 14, ventilador = 27;
float referencia = 30, cero, angulo, errorActual;
bool activo = false, calibrado = false, radioLista = false;
unsigned long inicio, muestra, envio, registro, arranque;
bool taraIntentada=false, extendida=false;
bool ensayoSerie = false;
unsigned long ultimoPing = 0;
int traccionSerie = 0;
unsigned long ultimoMovimiento = 0;
int controlador = 1;
AdelantoDeFase adelanto;
AtrasoDeFase atraso;

float equilibrio(float r) {
  const float grados[] = {0,25.07536f,28.53421f,28.91306f,31.08672f,33.64538f,54.82f};
  const float pwm[] = {0,150,160,170,180,190,255};
  for (int i=1; i<7; ++i) {
    if (r <= grados[i])
      return pwm[i-1]+(pwm[i]-pwm[i-1])*(r-grados[i-1])/(grados[i]-grados[i-1]);
  }
  return 255.0f;
}

bool leer(float &valor) {
  Wire.beginTransmission(0x06);
  Wire.write(0x03);
  if (Wire.endTransmission(false) != 0 || Wire.requestFrom(0x06, 2) != 2) return false;
  uint16_t alto = Wire.read();
  uint16_t raw = (alto << 6) | (Wire.read() >> 2);
  valor = 360.0f - raw*(360.0f/16384.0f);
  return true;
}


void enviar() {
  // El sentido físico del cableado requiere invertir las órdenes de la interfaz.
  paquete.traccion = traccionSerie ? 3-traccionSerie :
      (!digitalRead(adelante) ? 1 : (!digitalRead(atras) ? 2 : 0));
  if (radioLista) esp_now_send(receptor, (uint8_t*)&paquete, sizeof(paquete));
}

void apagar() {
  activo = false;
  ensayoSerie = false;
  traccionSerie = 0;
  paquete.pwm_ventilador = 0;
  enviar();
}

void activar(unsigned long ms) {
  activo = true;
  inicio = ms;
  PID::iniciar(angulo);
  adelanto = AdelantoDeFase{};
  atraso = AtrasoDeFase{};
  paquete.pwm_ventilador = lroundf(constrain(equilibrio(referencia),PID::pwmMin,PID::pwmMax));
}

void leerReferencia(unsigned long ms) {
  static char buffer[20];
  static size_t n = 0;
  static bool invalida = false;
  static unsigned long ultimo;
  for (int i=0; i<32; ++i) {
    bool disponible = Serial.available() > 0;
    if (!disponible && ((!n && !invalida) || ms-ultimo < 100)) break;
    char c = disponible ? Serial.read() : '\n';
    ultimo = ms;
    if (isspace((unsigned char)c)) {
      buffer[n] = 0;
      if (!invalida && (!strcmp(buffer,"MOVE=0") || !strcmp(buffer,"MOVE=1") || !strcmp(buffer,"MOVE=2"))) {
        traccionSerie=buffer[5]-'0';
        ultimoMovimiento=ms;
        enviar();
        Serial.printf("MOVE,%d\n",traccionSerie);
        n=0; continue;
      }
      if (!invalida && !strcmp(buffer,"STOP")) {
        apagar(); Serial.println("OFF"); n=0; continue;
      }
      if (!invalida && !strcmp(buffer,"PING")) {
        ultimoPing=ms; n=0; continue;
      }
      if (!invalida && !strcmp(buffer,"START")) {
        if (!activo && calibrado && radioLista) {
          activar(ms); ensayoSerie=true; ultimoPing=ms; Serial.println("ON");
        } else Serial.println("Inicio no disponible");
        n=0; continue;
      }
      if (!invalida && n && (!strcmp(buffer,"CSV") || !strcmp(buffer,"LEGACY") ||
          !strncmp(buffer,"CTRL=",5))) {
        if (!strcmp(buffer,"CSV")) {
          extendida=true;
          Serial.println("tiempo_ms,controlador,activo,referencia_deg,angulo_deg,error_deg,pwm");
        } else if (!strcmp(buffer,"LEGACY")) extendida=false;
        else if (!strcmp(buffer,"CTRL=1") || !strcmp(buffer,"CTRL=2") || !strcmp(buffer,"CTRL=3")) {
          int elegido = buffer[5]-'0';
          if (elegido != controlador && activo) {
            float salida = paquete.pwm_ventilador - equilibrio(referencia);
            if (elegido == 1) {
              PID::iniciar(angulo);
              PID::integral = salida;
              inicio = ms;
            } else if (elegido == 2) {
              adelanto.errorPrevio = referencia-angulo;
              adelanto.salidaPrevia = salida;
            } else {
              atraso.errorPrevio = referencia-angulo;
              atraso.salidaPrevia = salida;
            }
          }
          controlador = elegido;
          Serial.println(elegido == 1 ? "OK PID" : (elegido == 2 ? "OK ADELANTO" : "OK ATRASO"));
        }
        else Serial.println("Controlador no habilitado");
        n=0;
        continue;
      }
      char *fin;
      float r = strtof(buffer,&fin);
      if (!invalida && n && !*fin && r>0 && r<=70) {
        referencia = r;
        if (r>54.82f) Serial.println("Referencia superior al equilibrio medido a 12 V");
      }
      n = 0;
      invalida = false;
    } else if (n < sizeof(buffer)-1) buffer[n++]=c;
    else invalida = true;
  }
}

void setup() {
  Serial.begin(115200);
  Wire.begin();
  Wire.setTimeOut(20);
  pinMode(adelante, INPUT_PULLUP);
  pinMode(atras, INPUT_PULLUP);
  pinMode(ventilador, INPUT_PULLUP);
  arranque=millis();
  WiFi.mode(WIFI_STA);
  esp_now_peer_info_t peer = {};
  memcpy(peer.peer_addr, receptor, 6);
  radioLista = esp_now_init()==ESP_OK && esp_now_add_peer(&peer)==ESP_OK;
  if (!iniciarReloj()) Serial.println("Fallo temporizador");
  Serial.println(radioLista ? "Formato: referencia,angulo,pwm" : "Fallo ESP-NOW");
}

void loop() {
  ulTaskNotifyTake(pdTRUE, portMAX_DELAY);
  unsigned long ms = millis();
  if (!taraIntentada && ms-arranque>=500) {
    taraIntentada=true;
    calibrado=leer(cero);
    if (!calibrado) Serial.println("Fallo de tara");
  }
  leerReferencia(ms);
  if (traccionSerie && ms-ultimoMovimiento>400) { traccionSerie=0; enviar(); }
  if (ensayoSerie && ms-ultimoPing>1500) apagar();
  static bool bruto = HIGH, estable = HIGH;
  static unsigned long cambio;
  bool boton = digitalRead(ventilador);
  if (boton != bruto) { bruto = boton; cambio = ms; }
  if (bruto != estable && ms-cambio >= 35) {
    estable = bruto;
    if (!estable && activo) apagar();
    else if (!estable && calibrado && radioLista) {
      activar(ms);
    }
  }
  if (calibrado) {
    float dt = (ms-muestra)*0.001f;
    muestra = ms;
    float raw;
    if (leer(raw)) {
      angulo = remainderf(raw-cero,360.0f);
      errorActual = referencia-angulo;
      if (activo && dt>0 && dt<=0.1f) {
        float base = equilibrio(referencia);
        if (controlador == 1) {
          paquete.pwm_ventilador = PID::actualizar(dt,ms-inicio,referencia,angulo,base);
        } else {
          float correccion = controlador == 2
              ? adelanto.actualizar(errorActual,dt,2.364904f,1.428148f,0.490291f)
              : atraso.actualizar(errorActual,dt);
          paquete.pwm_ventilador = lroundf(constrain(base+correccion,PID::pwmMin,PID::pwmMax));
        }
      }
      else if (activo) { apagar(); Serial.println("Control detenido: intervalo de lectura"); }
    } else if (activo) { apagar(); Serial.println("Control detenido: sensor"); }
  }
  if (ms-envio >= (activo ? 10UL : 100UL)) { envio = ms; enviar(); }
  if (calibrado && (activo || extendida) && ms-registro >= 100) {
    registro = ms;
    if (extendida) Serial.printf("%lu,%d,%d,%.2f,%.2f,%.2f,%d\n",ms,controlador,activo,referencia,angulo,errorActual,paquete.pwm_ventilador);
    else Serial.printf("%.2f,%.2f,%d\n",referencia,angulo,paquete.pwm_ventilador);
  }
}


