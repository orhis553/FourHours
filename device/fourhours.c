#include "fourhours.h"
#include <math.h>
#include <stddef.h>

static double lo(double a, double b) { return a < b ? a : b; }
static double hi(double a, double b) { return a > b ? a : b; }

int fh_device_step(const fh_row *row, double entry, double load, double pv,
                   int connected, fh_out *out)
{
    const double ec=0.95, ed=0.95, cap=5.0, lim=1.25;
    if (row==NULL || out==NULL || !isfinite(entry) || !isfinite(load) ||
        !isfinite(pv) || entry < 0 || entry > cap || load < 0 || pv < 0 ||
        (connected!=0 && connected!=1) || row->buy_Wh > row->hold_Wh ||
        row->hold_Wh > row->solar_Wh || row->solar_Wh > 5000) return 1;

    double net=(connected ? 1.0 : 0.40)*load - pv;
    double buy=connected ? 0.001*row->buy_Wh : 0.0;
    double hold=connected ? 0.001*row->hold_Wh : 0.0;
    double solar=connected ? 0.001*row->solar_Wh : cap;
    double take=hi(0,hi((buy-entry)/ec,lo(-net,(solar-entry)/ec)));
    double give=hi(0,lo(net,(entry-hold)*ed));
    double flow=lo(lim,hi(-lim,take-give));
    flow=lo((cap-entry)/ec,hi(-entry*ed,flow));
    out->next=lo(cap,hi(0,entry+hi(flow,0)*ec+lo(flow,0)/ed));
    out->grid=connected ? net+flow : 0;
    out->unserved=connected ? 0 : hi(net+flow,0);
    out->spill=connected ? 0 : hi(-net-flow,0);
    out->ac_flow=flow;
    return 0;
}
