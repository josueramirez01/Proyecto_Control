#include "Reloj.h"
#include <esp_now.h>
#include <WiFi.h>

// ==========================================
// 1. ESTRUCTURA DE DATOS (IDÉNTICA AL EMISOR)
// ==========================================
typedef struct struct_message {
  int traccion;      
  int pwm_ventilador; // Ahora recibe el esfuerzo de control del PID
} struct_message;

struct_message datosRecibidos;
portMUX_TYPE bloqueo = portMUX_INITIALIZER_UNLOCKED;

// ==========================================
// 2. PROTECCIÓN DEL MOTOR (WATCHDOG)
// ==========================================
unsigned long ultima_vez_recibido = 0;
const unsigned long TIMEOUT_MS = 500; 

// ==========================================
// 3. PINES DEL TB6612
// ==========================================
// CANAL A: Motor de Tracción
const int PWMA = 32;
const int AIN1 = 25;
const int AIN2 = 33;

// CANAL B: Ventilador+
const int BIN1 = 26;
const int BIN2 = 27;
const int PWMB = 14;

void OnDataRecv(const uint8_t * mac, const uint8_t *incomingData, int len) {
  if (len == sizeof(datosRecibidos)) {
    portENTER_CRITICAL(&bloqueo);
    memcpy(&datosRecibidos, incomingData, sizeof(datosRecibidos));
    ultima_vez_recibido = millis();
    portEXIT_CRITICAL(&bloqueo); 
  }
}

void setup() {
  Serial.begin(115200);
  
  pinMode(PWMA, OUTPUT);
  pinMode(AIN1, OUTPUT);
  pinMode(AIN2, OUTPUT);
  pinMode(BIN1, OUTPUT);
  pinMode(BIN2, OUTPUT);
  pinMode(PWMB, OUTPUT);

  analogWrite(PWMA, 0);
  analogWrite(PWMB, 0);
  digitalWrite(AIN1, LOW);
  digitalWrite(AIN2, LOW);
  digitalWrite(BIN1, LOW);
  digitalWrite(BIN2, LOW);

  if (!iniciarReloj()) return;
  WiFi.mode(WIFI_STA);
  if (esp_now_init() != ESP_OK) return;
  esp_now_register_recv_cb(OnDataRecv);
}

void loop() {
  ulTaskNotifyTake(pdTRUE, portMAX_DELAY);
  portENTER_CRITICAL(&bloqueo);
  struct_message orden = datosRecibidos;
  unsigned long recibido = ultima_vez_recibido;
  portEXIT_CRITICAL(&bloqueo);
  if (millis()-recibido > TIMEOUT_MS) orden = {};
  // --- TRACCIÓN ---
  if (orden.traccion == 1) { 
    digitalWrite(AIN1, HIGH);
    digitalWrite(AIN2, LOW);
    analogWrite(PWMA, 85); 
  } 
  else if (orden.traccion == 2) { 
    digitalWrite(AIN1, LOW);
    digitalWrite(AIN2, HIGH);
    analogWrite(PWMA, 85);
  } 
  else { 
    digitalWrite(AIN1, LOW);
    digitalWrite(AIN2, LOW);
    analogWrite(PWMA, 0);
  }

  // --- VENTILADOR (Controlado por el PID) ---
  // Asegurar que el PWM esté en rango válido por hardware
  int pwm_seguro = constrain(orden.pwm_ventilador, 0, 255);
  
  if (pwm_seguro > 0) {
    digitalWrite(BIN1, HIGH);
    digitalWrite(BIN2, LOW);
    analogWrite(PWMB, pwm_seguro); 
  } 
  else {
    digitalWrite(BIN1, LOW);
    digitalWrite(BIN2, LOW);
    analogWrite(PWMB, 0);
  }

 
}