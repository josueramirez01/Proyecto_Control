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
const float kp = 1.20410f, ki = 3.38597f, kd = 0.02966f, tf = 0.16448f;
const float pwmMin = 10, pwmMax = 255;
float referencia = 30, cero, angulo, anterior, velocidad, integral;
bool activo = false, calibrado = false, radioLista = false;
unsigned long inicio, muestra, envio, registro;

float equilibrio(float r) {
  const float grados[] = {0,25.07536f,28.53421f,28.91306f,31.08672f,33.64538f,54.82f};
  const float pwm[] = {0,150,160,170,180,190,255};
  for (int i=1; i<7; ++i) {
    if (r <= grados[i])
      return pwm[i-1]+(pwm[i]-pwm[i-1])*(r-grados[i-1])/(grados[i]-grados[i-1]);
  }
  return pwmMax;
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
  paquete.traccion = 0;
  if (radioLista) esp_now_send(receptor, (uint8_t*)&paquete, sizeof(paquete));
}

void apagar() {
  activo = false;
  paquete.pwm_ventilador = 0;
  enviar();
}

bool manual = false;
bool integralSuave = false;
unsigned long ultimoPC = 0;
void leerReferencia(unsigned long ms) {
  static char linea[24]; static unsigned n=0;
  while (Serial.available()) {
    char c=Serial.read();
    if(c=='\r') continue;
    if(c!='\n') { if(n<sizeof(linea)-1) linea[n++]=c; continue; }
    linea[n]=0; n=0;
    if(!n && !linea[0]) continue;
    if (!activo && (!strcmp(linea,"A") || !strcmp(linea,"B"))) {
      integralSuave = linea[0] == 'B';
      Serial.printf("AJUSTE,%s\n",linea); continue;
    }
    if(!strcmp(linea,"STOP")) { apagar(); Serial.println("OFF"); continue; }
    if(!strcmp(linea,"PING")) { ultimoPC=ms; continue; }
    if(!strcmp(linea,"INFO")) { Serial.printf("BANCO,%d,%d,%.2f\n",calibrado,radioLista,angulo); continue; }
    char *fin; long val=strtol(linea+1,&fin,10);
    bool pid=linea[0]=='P' && val>=30 && val<=50;
    bool fijo=linea[0]=='U' && val>=150 && val<=240;
    if((*fin==0) && (pid || fijo) && calibrado && radioLista) {
      if(!activo) { inicio=ms; anterior=angulo; integral=velocidad=0; }
      activo=true; manual=fijo; ultimoPC=ms;
      if(fijo) paquete.pwm_ventilador=val;
      else referencia=val;
      Serial.printf("OK,%s\n",linea);
    }
  }
}
void setup() {
  Serial.begin(115200);
  Wire.begin();
  Wire.setTimeOut(20);
  pinMode(adelante, INPUT_PULLUP);
  pinMode(atras, INPUT_PULLUP);
  pinMode(ventilador, INPUT_PULLUP);
  delay(500);
  calibrado = leer(cero); // Encender con la puerta en reposo.
  if (!calibrado) Serial.println("Fallo de tara. Revisar sensor y reiniciar.");
  WiFi.mode(WIFI_STA);
  esp_now_peer_info_t peer = {};
  memcpy(peer.peer_addr, receptor, 6);
  radioLista = esp_now_init()==ESP_OK && esp_now_add_peer(&peer)==ESP_OK;
  Serial.println(radioLista ? "Formato: referencia,angulo,pwm" : "Fallo ESP-NOW");
}

void actualizarPID(float dt, unsigned long ms) {
  float e = referencia-angulo;
  velocidad += dt/(tf+dt)*((angulo-anterior)/dt-velocidad);
  anterior = angulo;
  // Durante el retardo de arranque predomina el equilibrio medido.
  float peso = constrain(((ms-inicio)*0.001f-1.20f)/0.40f, 0.0f, 1.0f);
  float base = equilibrio(referencia) + peso*(kp*e-kd*velocidad);
  float fraccion = constrain((referencia-30.0f)/5.0f,0.0f,1.0f);
  float kiLocal = integralSuave ? ki*(1.0f-0.5f*fraccion) : ki;
  float cambio = peso*kiLocal*dt*e;
  // Limitar el incremento sin borrar el estado que permite salir de saturación.
  float salida = base+integral;
  if (cambio>0) integral += min(cambio,max(0.0f,pwmMax-salida));
  else integral += max(cambio,min(0.0f,pwmMin-salida));
  paquete.pwm_ventilador = lroundf(constrain(base+integral,pwmMin,pwmMax));
}

void loop() {
  unsigned long ms = millis();
  leerReferencia(ms);
  if (activo && ms-ultimoPC>1500) apagar();
  if (ms-muestra >= 10) {
    float dt = (ms-muestra)*0.001f;
    muestra = ms;
    float raw;
    if (leer(raw)) {
      angulo = remainderf(raw-cero,360.0f);
      if (activo && dt<=0.1f) { if(!manual) actualizarPID(dt,ms); }
      else if (activo) { apagar(); Serial.println("Control detenido: intervalo de lectura"); }
    } else if (activo) { apagar(); Serial.println("Control detenido: sensor"); }
  }
  if (ms-envio >= (activo ? 10UL : 100UL)) { envio = ms; enviar(); }
  if (activo && ms-registro >= 100) {
    registro = ms;
    Serial.printf("M,%lu,%s,%.2f,%.2f,%d\n",ms,manual?"U":"P",referencia,angulo,paquete.pwm_ventilador);
  }
}



