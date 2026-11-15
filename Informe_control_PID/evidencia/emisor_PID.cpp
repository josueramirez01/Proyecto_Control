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
  paquete.traccion = !digitalRead(adelante) ? 1 : (!digitalRead(atras) ? 2 : 0);
  if (radioLista) esp_now_send(receptor, (uint8_t*)&paquete, sizeof(paquete));
}

void apagar() {
  activo = false;
  paquete.pwm_ventilador = 0;
  enviar();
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
  float cambio = peso*ki*dt*e;
  // Limitar el incremento sin borrar el estado que permite salir de saturación.
  float salida = base+integral;
  if (cambio>0) integral += min(cambio,max(0.0f,pwmMax-salida));
  else integral += max(cambio,min(0.0f,pwmMin-salida));
  paquete.pwm_ventilador = lroundf(constrain(base+integral,pwmMin,pwmMax));
}

void loop() {
  unsigned long ms = millis();
  leerReferencia(ms);
  static bool bruto = HIGH, estable = HIGH;
  static unsigned long cambio;
  bool boton = digitalRead(ventilador);
  if (boton != bruto) { bruto = boton; cambio = ms; }
  if (bruto != estable && ms-cambio >= 35) {
    estable = bruto;
    if (!estable && activo) apagar();
    else if (!estable && calibrado && radioLista) {
      activo = true;
      inicio = ms;
      anterior = angulo;
      integral = velocidad = 0;
      paquete.pwm_ventilador = lroundf(constrain(equilibrio(referencia),pwmMin,pwmMax));
    }
  }
  if (ms-muestra >= 10) {
    float dt = (ms-muestra)*0.001f;
    muestra = ms;
    float raw;
    if (leer(raw)) {
      angulo = remainderf(raw-cero,360.0f);
      if (activo && dt<=0.1f) actualizarPID(dt,ms);
      else if (activo) { apagar(); Serial.println("Control detenido: intervalo de lectura"); }
    } else if (activo) { apagar(); Serial.println("Control detenido: sensor"); }
  }
  if (ms-envio >= (activo ? 10UL : 100UL)) { envio = ms; enviar(); }
  if (activo && ms-registro >= 100) {
    registro = ms;
    Serial.printf("%.2f,%.2f,%d\n",referencia,angulo,paquete.pwm_ventilador);
  }
}

