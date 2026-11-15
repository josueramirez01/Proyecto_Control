#pragma once
#include <Arduino.h>
namespace PID {
const float kp = 1.20410f, ki = 3.38597f, kd = 0.02966f, tf = 0.16448f;
const float pwmMin = 10, pwmMax = 255;
static float anterior, velocidad, integral;
void iniciar(float y) { anterior=y; velocidad=0; integral=0; }
int actualizar(float dt, unsigned long transcurrido, float referencia, float angulo, float equilibrioPWM) {
  float e = referencia-angulo;
  velocidad += dt/(tf+dt)*((angulo-anterior)/dt-velocidad);
  anterior = angulo;
  // Durante el retardo de arranque predomina el equilibrio medido.
  float peso = constrain((transcurrido*0.001f-1.20f)/0.40f, 0.0f, 1.0f);
  float base = equilibrioPWM + peso*(kp*e-kd*velocidad);
  float cambio = peso*ki*dt*e;
  // Limitar el incremento sin borrar el estado que permite salir de saturación.
  float salida = base+integral;
  if (cambio>0) integral += min(cambio,max(0.0f,pwmMax-salida));
  else integral += max(cambio,min(0.0f,pwmMin-salida));
  return lroundf(constrain(base+integral,pwmMin,pwmMax));
}

}
