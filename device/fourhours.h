#ifndef FOURHOURS_H
#define FOURHOURS_H
#include <stdint.h>

/* Thresholds are stored as integer Wh. Input is interval energy in kWh. */
typedef struct { uint16_t buy_Wh, hold_Wh, solar_Wh; } fh_row;
typedef struct { double next, grid, unserved, spill, ac_flow; } fh_out;

/* Run one 30-minute step for the nominal 5 kWh, 2.5 kW plant.
 * The caller supplies the quarter and clock row. No floating point forecast
 * or network request is needed beyond the current meter reading.
 * A nonzero return means invalid data. Discard the result and invoke the
 * installation's independent inverter fallback. */
int fh_device_step(const fh_row *row, double entry, double load, double pv,
                   int connected, fh_out *out);
#endif
