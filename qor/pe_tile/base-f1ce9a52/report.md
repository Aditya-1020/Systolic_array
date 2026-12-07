# pe_tile / base, 2026-12-07 01:44, built at WC

## Stages

| stage     | status | die (um)    | cell area (um2) | utilization |
|-----------|--------|-------------|-----------------|-------------|
| floorplan | done   | 39.4 x 39.4 | 1061            | 76%         |
| place     | done   | 39.4 x 39.4 | 1075            | 77%         |
| cts       | done   | 39.4 x 39.4 | 1113            | 80%         |
| grt       | done   | 39.4 x 39.4 | 1113            | 80%         |
| route     | done   | 39.4 x 39.4 | 1113            | 80%         |
| final     | done   | 39.4 x 39.4 | 1113            | 80%         |

## Timing

| corner | stage     | wires                   | setup WNS (ps) | setup TNS (ps) | setup fails | hold WNS (ps) | hold TNS (ps) | hold fails | slew violations | cap violations | clock skew (ps) |
|--------|-----------|-------------------------|----------------|----------------|-------------|---------------|---------------|------------|-----------------|----------------|-----------------|
| BC     | floorplan | none, cells not placed  | 50.6           | 0.0            | 0           | 6.3           | 0.0           | 0          | 0               | 0              | -               |
| BC     | place     | placement estimate      | 48.0           | 0.0            | 0           | 22.3          | 0.0           | 0          | 0               | 0              | -               |
| BC     | cts       | placement estimate      | 45.8           | 0.0            | 0           | 14.3          | 0.0           | 0          | 0               | 0              | 8.1             |
| BC     | grt       | global routes           | 43.5           | 0.0            | 0           | 13.1          | 0.0           | 0          | 0               | 0              | 12.7            |
| BC     | route     | extracted, OpenRCX      | 47.3           | 0.0            | 0           | 14.1          | 0.0           | 0          | 0               | 0              | 6.1             |
| BC     | final     | extracted, 6_final.spef | 43.8           | 0.0            | 0           | 12.1          | 0.0           | 0          | 0               | 0              | 14.6            |
| TC     | floorplan | none, cells not placed  | 26.4           | 0.0            | 0           | 3.0           | 0.0           | 0          | 0               | 0              | -               |
| TC     | place     | placement estimate      | 22.5           | 0.0            | 0           | 26.5          | 0.0           | 0          | 0               | 0              | -               |
| TC     | cts       | placement estimate      | 19.8           | 0.0            | 0           | 12.8          | 0.0           | 0          | 0               | 0              | 10.4            |
| TC     | grt       | global routes           | 16.9           | 0.0            | 0           | 11.1          | 0.0           | 0          | 0               | 0              | 14.5            |
| TC     | route     | extracted, OpenRCX      | 21.8           | 0.0            | 0           | 13.3          | 0.0           | 0          | 0               | 0              | 8.6             |
| TC     | final     | extracted, 6_final.spef | 18.2           | 0.0            | 0           | 10.3          | 0.0           | 0          | 0               | 0              | 16.6            |
| WC     | floorplan | none, cells not placed  | -16.6          | -66.4          | 4           | 0.2           | 0.0           | 0          | 0               | 0              | -               |
| WC     | place     | placement estimate      | -22.8          | -90.3          | 4           | 29.5          | 0.0           | 0          | 0               | 0              | -               |
| WC     | cts       | placement estimate      | -27.0          | -102.5         | 4           | 8.7           | 0.0           | 0          | 0               | 0              | 15.8            |
| WC     | grt       | global routes           | -30.5          | -110.5         | 4           | 7.9           | 0.0           | 0          | 0               | 0              | 19.0            |
| WC     | route     | extracted, OpenRCX      | -23.8          | -94.4          | 4           | 8.3           | 0.0           | 0          | 0               | 0              | 14.3            |
| WC     | final     | extracted, 6_final.spef | -27.9          | -101.8         | 4           | 6.1           | 0.0           | 0          | 0               | 0              | 21.4            |

## Power and IR drop

| corner | stage     | activity                 | total (mW) | switching (mW) | leakage (uW) | VDD worst (mV) | VDD average (mV) | VSS worst (mV) | VSS average (mV) |
|--------|-----------|--------------------------|------------|----------------|--------------|----------------|------------------|----------------|------------------|
| BC     | floorplan | default, no ACTIVITY_VCD | 12.05      | 4.41           | 0.8          | -              | -                | -              | -                |
| BC     | place     | default, no ACTIVITY_VCD | 13.05      | 5.29           | 0.8          | 4.09           | 1.43             | 4.18           | 1.41             |
| BC     | cts       | default, no ACTIVITY_VCD | 14.91      | 6.14           | 0.8          | 4.21           | 1.44             | 4.27           | 1.41             |
| BC     | grt       | default, no ACTIVITY_VCD | 15.41      | 6.62           | 0.8          | 4.42           | 1.49             | 4.43           | 1.46             |
| BC     | route     | default, no ACTIVITY_VCD | 13.79      | 5.04           | 0.8          | 3.91           | 1.34             | 3.76           | 1.31             |
| BC     | final     | default, no ACTIVITY_VCD | 14.71      | 5.94           | 0.8          | 4.46           | 1.65             | 5.05           | 1.62             |
| TC     | floorplan | default, no ACTIVITY_VCD | 9.08       | 3.29           | 0.9          | -              | -                | -              | -                |
| TC     | place     | default, no ACTIVITY_VCD | 9.90       | 4.02           | 0.9          | 3.42           | 1.19             | 3.39           | 1.17             |
| TC     | cts       | default, no ACTIVITY_VCD | 11.31      | 4.67           | 1.0          | 3.53           | 1.20             | 3.46           | 1.18             |
| TC     | grt       | default, no ACTIVITY_VCD | 11.71      | 5.07           | 1.0          | 3.72           | 1.24             | 3.60           | 1.22             |
| TC     | route     | default, no ACTIVITY_VCD | 10.39      | 3.76           | 1.0          | 3.26           | 1.11             | 3.06           | 1.09             |
| TC     | final     | default, no ACTIVITY_VCD | 11.14      | 4.50           | 1.0          | 3.73           | 1.37             | 4.22           | 1.35             |
| WC     | floorplan | default, no ACTIVITY_VCD | 7.13       | 2.48           | 12.7         | -              | -                | -              | -                |
| WC     | place     | default, no ACTIVITY_VCD | 7.78       | 3.07           | 12.9         | 3.00           | 1.04             | 2.96           | 1.02             |
| WC     | cts       | default, no ACTIVITY_VCD | 8.89       | 3.58           | 13.6         | 3.09           | 1.05             | 3.02           | 1.03             |
| WC     | grt       | default, no ACTIVITY_VCD | 9.22       | 3.90           | 13.6         | 3.26           | 1.09             | 3.14           | 1.07             |
| WC     | route     | default, no ACTIVITY_VCD | 8.14       | 2.84           | 13.6         | 2.85           | 0.97             | 2.66           | 0.95             |
| WC     | final     | default, no ACTIVITY_VCD | 8.75       | 3.44           | 13.6         | 3.26           | 1.20             | 3.69           | 1.18             |

## Limits

| stage     | setup WNS (ps)     | IR drop (mV)    |
|-----------|--------------------|-----------------|
| floorplan | ok, -16.6 vs -90.0 | -               |
| place     | ok, -22.8 vs -90.0 | ok, 3.0 vs 31.5 |
| cts       | ok, -27.0 vs -45.0 | -               |
| grt       | ok, -30.5 vs -45.0 | -               |

## Routing

| stage | M2 usage | M3 usage | M4 usage | M5 usage | overflow | wirelength (um) | DRC violations |
|-------|----------|----------|----------|----------|----------|-----------------|----------------|
| place | 30.06%   | 34.88%   | 1.52%    | 2.50%    | 0        | 28063           | -              |
| cts   | 33.22%   | 35.93%   | 3.90%    | 3.99%    | 0        | 30484           | -              |
| grt   | 34.07%   | 35.89%   | 3.97%    | 3.84%    | 0        | 30778           | -              |
| route | -        | -        | -        | -        | -        | -               | 0              |
| final | -        | -        | -        | -        | -        | -               | 0              |

## Timing at the furthest stage

```
timing at final, BC, ΔWNS since route
  check  clock    period    WNS  TNS  failing  ΔWNS  status
  setup  all           -   43.8  0.0        0  -3.5  met
  setup  clk_adv     900   43.8  0.0        0  -3.5  met
  setup  clk_w0      900  191.4  0.0        0  -3.7  met
  setup  clk_w1      900  192.2  0.0        0  -2.9  met
  hold   all           -   12.1  0.0        0  -1.9  met
  hold   clk_adv     900   14.2  0.0        0  -1.3  met
  hold   clk_w0      900   12.1  0.0        0  -1.9  met
  hold   clk_w1      900   12.5  0.0        0  -1.5  met
  slew violations 0, capacitance violations 0

setup: no failing endpoints at final, BC

hold: no failing endpoints at final, BC

timing at final, TC, ΔWNS since route
  check  clock    period    WNS  TNS  failing   ΔWNS  status
  setup  all           -   18.2  0.0        0   -3.6  met
  setup  clk_adv     900   18.2  0.0        0   -3.6  met
  setup  clk_w0      900  148.1  0.0        0  -34.6  met
  setup  clk_w1      900  147.2  0.0        0  -35.5  met
  hold   all           -   10.3  0.0        0   -3.0  met
  hold   clk_adv     900   17.7  0.0        0   -0.3  met
  hold   clk_w0      900   10.3  0.0        0   -3.0  met
  hold   clk_w1      900   10.8  0.0        0   -2.5  met
  slew violations 0, capacitance violations 0

setup: no failing endpoints at final, TC

hold: no failing endpoints at final, TC

timing at final, WC, ΔWNS since route
  check  clock    period    WNS     TNS  failing   ΔWNS  status
  setup  all           -  -27.9  -101.8        4   -4.1  VIOL
  setup  clk_adv     900  -27.9  -101.8        4   -4.1  VIOL
  setup  clk_w0      900   60.9     0.0        0  -64.7  met
  setup  clk_w1      900   60.1     0.0        0  -65.5  met
  hold   all           -    6.1     0.0        0   -2.1  met
  hold   clk_adv     900   21.0     0.0        0   +0.7  met
  hold   clk_w0      900    6.1     0.0        0   -2.2  met
  hold   clk_w1      900    6.7     0.0        0   -1.6  met
  slew violations 0, capacitance violations 0

setup violators at final, WC: 4 endpoints in 1 groups
  worst     TNS  ends  type     cells  before  after  endpoint          from
  -27.9  -101.8     4  reg2out      1   697.0   30.0  o_a_sel_right[*]  g_rows[3].g_cols[3].u_pe.o_a_sel
  before/after: worst slack into the launching registers / out of the capturing ones, or at a port the neighbouring tile's mirrored one.
  Positive: room for useful skew or an SDC budget shift. Negative or -: none, the logic itself must get faster.

hold: no failing endpoints at final, WC

```

## Notes
- status: stale = older than an earlier stage's database, so left over from an earlier run;
  missed a limit = stopped by asap7.mk's limits (stage_hooks.tcl), saved for a look.
- The flow corner is the one the run was built at: limits, design size and routing are measured there.
- wires: where the timing's wire RC came from at that stage.
- WNS: worst slack, negative fails. TNS: sum of negative slacks. fails: failing endpoints.
- slew/cap violations: against the libraries' max transition and max capacitance.
- clock skew: worst launch/capture latency difference on a timing path, uncertainty excluded.
- activity: where switching activity came from, ACTIVITY_VCD's instance or the default.
  IR drop: static, on the cells' supply pins, with that activity.
- Routing before route: a trial global route on the placement (no pin access), an estimate.
- Timing at the furthest stage: sta.tcl's summary per clock and failing endpoints, grouped by
  register or bus. before/after: the slack next to a group, what useful skew or an SDC budget
  shift could move to it. make open_<stage> gives the same commands in a shell.
- The worst paths and violators: stage_report/<stage>_<corner>.rpt next to this file.
