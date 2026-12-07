# pe_tile / base, 2026-12-07 09:39, built at WC

## Stages

| stage     | status    | die (um)    | cell area (um2) | utilization |
|-----------|-----------|-------------|-----------------|-------------|
| floorplan | done      | 38.0 x 38.0 | 1060            | 82%         |
| place     | done      | 38.0 x 38.0 | 1074            | 83%         |
| cts       | done      | 38.0 x 38.0 | 1113            | 86%         |
| grt       | done      | 38.0 x 38.0 | 1114            | 86%         |
| route     | not saved |             |                 |             |
| final     | not saved |             |                 |             |

## Timing

| corner | stage     | wires                  | setup WNS (ps) | setup TNS (ps) | setup fails | hold WNS (ps) | hold TNS (ps) | hold fails | slew violations | cap violations | clock skew (ps) |
|--------|-----------|------------------------|----------------|----------------|-------------|---------------|---------------|------------|-----------------|----------------|-----------------|
| BC     | floorplan | none, cells not placed | 50.6           | 0.0            | 0           | 6.3           | 0.0           | 0          | 0               | 0              | -               |
| BC     | place     | placement estimate     | 48.0           | 0.0            | 0           | 22.2          | 0.0           | 0          | 0               | 0              | -               |
| BC     | cts       | placement estimate     | 61.6           | 0.0            | 0           | 13.4          | 0.0           | 0          | 0               | 0              | 28.0            |
| BC     | grt       | global routes          | 66.1           | 0.0            | 0           | 12.8          | 0.0           | 0          | 0               | 0              | 30.0            |
| TC     | floorplan | none, cells not placed | 26.4           | 0.0            | 0           | 3.0           | 0.0           | 0          | 0               | 0              | -               |
| TC     | place     | placement estimate     | 22.6           | 0.0            | 0           | 26.4          | 0.0           | 0          | 0               | 0              | -               |
| TC     | cts       | placement estimate     | 40.8           | 0.0            | 0           | 12.0          | 0.0           | 0          | 0               | 0              | 38.4            |
| TC     | grt       | global routes          | 45.5           | 0.0            | 0           | 11.2          | 0.0           | 0          | 0               | 0              | 40.8            |
| WC     | floorplan | none, cells not placed | -16.6          | -66.4          | 4           | 0.2           | 0.0           | 0          | 0               | 0              | -               |
| WC     | place     | placement estimate     | -22.6          | -90.1          | 4           | 29.5          | 0.0           | 0          | 0               | 0              | -               |
| WC     | cts       | placement estimate     | 2.8            | 0.0            | 0           | 8.0           | 0.0           | 0          | 0               | 0              | 57.8            |
| WC     | grt       | global routes          | -10.6          | -10.6          | 1           | 7.6           | 0.0           | 0          | 0               | 0              | 61.0            |

## Power and IR drop

| corner | stage     | activity                 | total (mW) | switching (mW) | leakage (uW) | VDD worst (mV) | VDD average (mV) | VSS worst (mV) | VSS average (mV) |
|--------|-----------|--------------------------|------------|----------------|--------------|----------------|------------------|----------------|------------------|
| BC     | floorplan | default, no ACTIVITY_VCD | 12.05      | 4.41           | 0.8          | -              | -                | -              | -                |
| BC     | place     | default, no ACTIVITY_VCD | 13.04      | 5.29           | 0.8          | 4.69           | 1.45             | 4.75           | 1.45             |
| BC     | cts       | default, no ACTIVITY_VCD | 15.02      | 6.22           | 0.8          | 4.42           | 1.47             | 4.87           | 1.46             |
| BC     | grt       | default, no ACTIVITY_VCD | 15.53      | 6.71           | 0.8          | 4.51           | 1.52             | 4.90           | 1.51             |
| TC     | floorplan | default, no ACTIVITY_VCD | 9.08       | 3.29           | 0.9          | -              | -                | -              | -                |
| TC     | place     | default, no ACTIVITY_VCD | 9.89       | 4.01           | 0.9          | 3.95           | 1.21             | 3.81           | 1.21             |
| TC     | cts       | default, no ACTIVITY_VCD | 11.40      | 4.74           | 1.0          | 3.65           | 1.23             | 3.91           | 1.22             |
| TC     | grt       | default, no ACTIVITY_VCD | 11.81      | 5.15           | 1.0          | 3.79           | 1.27             | 3.94           | 1.27             |
| WC     | floorplan | default, no ACTIVITY_VCD | 7.13       | 2.48           | 12.7         | -              | -                | -              | -                |
| WC     | place     | default, no ACTIVITY_VCD | 7.78       | 3.07           | 12.9         | 3.47           | 1.06             | 3.31           | 1.05             |
| WC     | cts       | default, no ACTIVITY_VCD | 8.96       | 3.63           | 13.7         | 3.18           | 1.07             | 3.37           | 1.07             |
| WC     | grt       | default, no ACTIVITY_VCD | 9.30       | 3.96           | 13.7         | 3.31           | 1.11             | 3.41           | 1.11             |

## Limits

| stage     | setup WNS (ps)     | IR drop (mV)     |
|-----------|--------------------|------------------|
| floorplan | ok, -16.6 vs -90.0 | -                |
| place     | ok, -22.6 vs -90.0 | ok, 3.47 vs 31.5 |
| cts       | ok, 2.8 vs -45.0   | -                |
| grt       | ok, -10.6 vs -45.0 | -                |

## Routing

| stage | M2 usage | M3 usage | M4 usage | M5 usage | overflow | wirelength (um) |
|-------|----------|----------|----------|----------|----------|-----------------|
| place | 32.70%   | 37.71%   | 1.62%    | 2.88%    | 0        | 28165           |
| cts   | 37.65%   | 40.14%   | 4.13%    | 4.72%    | 0        | 31460           |
| grt   | 38.29%   | 40.03%   | 4.45%    | 4.62%    | 0        | 31739           |

## Timing at the furthest stage

```
timing at grt, BC, ΔWNS since cts
  check  clock    period    WNS  TNS  failing  ΔWNS  status
  setup  all           -   66.1  0.0        0  +4.4  met
  setup  clk_adv     900   66.1  0.0        0  +4.4  met
  setup  clk_w0      900  190.1  0.0        0  -1.4  met
  setup  clk_w1      900  190.1  0.0        0  -1.8  met
  hold   all           -   12.8  0.0        0  -0.6  met
  hold   clk_adv     900   17.3  0.0        0  +1.7  met
  hold   clk_w0      900   12.8  0.0        0  -0.9  met
  hold   clk_w1      900   12.8  0.0        0  -0.6  met
  slew violations 0, capacitance violations 0

setup: no failing endpoints at grt, BC

hold: no failing endpoints at grt, BC

timing at grt, TC, ΔWNS since cts
  check  clock    period    WNS  TNS  failing  ΔWNS  status
  setup  all           -   45.5  0.0        0  +4.6  met
  setup  clk_adv     900   45.5  0.0        0  +4.6  met
  setup  clk_w0      900  173.0  0.0        0  -4.6  met
  setup  clk_w1      900  171.6  0.0        0  -6.4  met
  hold   all           -   11.2  0.0        0  -0.8  met
  hold   clk_adv     900   20.8  0.0        0  +0.1  met
  hold   clk_w0      900   11.2  0.0        0  -1.0  met
  hold   clk_w1      900   11.2  0.0        0  -0.8  met
  slew violations 0, capacitance violations 0

setup: no failing endpoints at grt, TC

hold: no failing endpoints at grt, TC

timing at grt, WC, ΔWNS since cts
  check  clock    period    WNS    TNS  failing   ΔWNS  status
  setup  all           -  -10.6  -10.6        1  -13.4  VIOL
  setup  clk_adv     900  -10.6  -10.6        1  -13.4  VIOL
  setup  clk_w0      900   83.1    0.0        0  -22.8  met
  setup  clk_w1      900   83.6    0.0        0  -21.7  met
  hold   all           -    7.6    0.0        0   -0.3  met
  hold   clk_adv     900   23.2    0.0        0   -1.1  met
  hold   clk_w0      900    7.8    0.0        0   -0.4  met
  hold   clk_w1      900    7.6    0.0        0   -0.3  met
  slew violations 0, capacitance violations 0

setup violators at grt, WC: 1 endpoints in 1 groups
  worst    TNS  ends  type    cells  before  after  endpoint                            from
  -10.6  -10.6     1  in2reg     12     8.5  114.0  g_rows[3].g_cols[0].u_pe.o_psum[*]  i_a_sel_left[*]
  before/after: worst slack into the launching registers / out of the capturing ones, or at a port the neighbouring tile's mirrored one.
  Positive: room for useful skew or an SDC budget shift. Negative or -: none, the logic itself must get faster.

hold: no failing endpoints at grt, WC

```

## Notes
- status: stale = older than an earlier stage's database, so left over from an earlier run;
  missed a limit = stopped by flow.mk's limits (hooks.tcl), saved for a look.
- The flow corner is the one the run was built at: limits, design size and routing are measured there.
- wires: where the timing's wire RC came from at that stage.
- WNS: worst slack, negative fails. TNS: sum of negative slacks. fails: failing endpoints.
- slew/cap violations: against the libraries' max transition and max capacitance.
- clock skew: worst launch/capture latency difference on a timing path, uncertainty excluded.
- activity: where switching activity came from, ACTIVITY_VCD's instance or the default.
  IR drop: static, on the cells' supply pins, with that activity.
- Routing before route: a trial global route on the placement (no pin access), an estimate.
- Timing at the furthest stage: sta_summary per clock and sta_violators, failing endpoints grouped
  by register or bus. before/after: the slack next to a group, what useful skew or an SDC budget
  shift could move to it. make open_<stage> gives the same commands in a shell (helpers.tcl).
- The worst paths and violators: stage_report/<stage>_<corner>.rpt next to this file.
