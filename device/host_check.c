/* A host-only driver. Compile with an ISO C11 compiler, no vendor SDK. */
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "fourhours.h"

static int selfcheck(void)
{
    fh_row good={1300, 2000, 5000}, bad={2100, 2000, 5000};
    fh_out y;
    if (!fh_device_step(&bad,2,0.5,0,1,&y)) return 1;
    if (!fh_device_step(&good,-0.1,0.5,0,1,&y)) return 2;
    if (!fh_device_step(&good,5,NAN,0,1,&y)) return 3;
    if (!fh_device_step(&good,5,0,0,2,&y)) return 4;
    if (!fh_device_step(NULL,5,0,0,1,&y)) return 5;
    if (fh_device_step(&good,1,2.5,0,0,&y) || fabs(y.unserved-0.05)>1e-12 ||
        y.grid!=0 || fabs(y.next)>1e-12) return 6;
    if (fh_device_step(&good,5,0,2,0,&y) || fabs(y.spill-2)>1e-12) return 7;
    return 0;
}
int main(void)
{
    const int ok=selfcheck();
    if (ok) { fprintf(stderr,"Self-check %d failed\n",ok); return 1; }
    fprintf(stderr,"bytes_per_table=%zu\n",sizeof(fh_row)*192);
    fh_row r;
    int online;
    double E,d,pv;
    int n;
    while ((n=scanf("%lf %lf %lf %d %hu %hu %hu", &E,&d,&pv,&online,
                    &r.buy_Wh,&r.hold_Wh,&r.solar_Wh))!=EOF) {
        fh_out z;
        if (n!=7 || fh_device_step(&r,E,d,pv,online,&z)) return 2;
        printf("%.15g %.15g %.15g %.15g %.15g\n",z.next,z.grid,z.unserved,z.spill,z.ac_flow);
    }
    return 0;
}
