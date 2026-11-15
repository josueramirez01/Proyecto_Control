#pragma once
// C(s)=Kc(1+T*s)/(1+alpha*T*s), discretización bilineal.
// La salida es la corrección incremental antes de prealimentación y saturación.
struct AdelantoDeFase {
  float errorPrevio = 0;
  float salidaPrevia = 0;
  float actualizar(float e, float dt, float kc, float T, float alpha) {
    float denominador = dt + 2*alpha*T;
    float u = ((2*alpha*T-dt)*salidaPrevia
             + kc*((dt+2*T)*e + (dt-2*T)*errorPrevio))/denominador;
    errorPrevio = e;
    salidaPrevia = u;
    return u;
  }
};
