#pragma once
#include <Arduino.h>

// Un temporizador por ESP32. La tarea del loop consume las notificaciones.
static TaskHandle_t tareaControl;
static void IRAM_ATTR marcarMuestra() {
  BaseType_t despertar = pdFALSE;
  vTaskNotifyGiveFromISR(tareaControl, &despertar);
  if (despertar) portYIELD_FROM_ISR();
}

static bool iniciarReloj() {
  tareaControl = xTaskGetCurrentTaskHandle();
  hw_timer_t *timer = timerBegin(0, 80, true);
  if (!timer) return false;
  timerAttachInterrupt(timer, marcarMuestra, true);
  timerAlarmWrite(timer, 10000, true);
  timerAlarmEnable(timer);
  return true;
}
