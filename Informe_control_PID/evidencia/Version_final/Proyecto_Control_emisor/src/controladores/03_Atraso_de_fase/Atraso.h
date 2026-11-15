#pragma once

struct AtrasoDeFase {
  float errorPrevio = 0;
  float salidaPrevia = 0;

  float actualizar(float error, float dt) {
    constexpr float k = 2.977789375f, polo = 0.10f, cero = 0.718814433f;
    float salida = ((2 - polo*dt)*salidaPrevia
                   + k*(2*(error-errorPrevio) + cero*dt*(error+errorPrevio)))
                   / (2 + polo*dt);
    errorPrevio = error;
    salidaPrevia = salida;
    return salida;
  }
};
