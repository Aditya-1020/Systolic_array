# pe_tile / u84, 2026-12-07 01:54, built at WC

## Stages

| stage     | status    | die (um)    | cell area (um2) | utilization |
|-----------|-----------|-------------|-----------------|-------------|
| floorplan | done      | 37.4 x 37.4 | 1060            | 86%         |
| place     | done      | 37.4 x 37.4 | 1074            | 87%         |
| cts       | not saved |             |                 |             |
| grt       | not saved |             |                 |             |
| route     | not saved |             |                 |             |
| final     | not saved |             |                 |             |

## Timing

| stage     | wires                  | setup WNS (ps) | setup TNS (ps) | setup fails | hold WNS (ps) | hold TNS (ps) | hold fails | slew violations | cap violations |
|-----------|------------------------|----------------|----------------|-------------|---------------|---------------|------------|-----------------|----------------|
| floorplan | none, cells not placed | -16.6          | -66.4          | 4           | 0.2           | 0.0           | 0          | 0               | 0              |
| place     | placement estimate     | -22.7          | -91.2          | 5           | 29.4          | 0.0           | 0          | 0               | 0              |

## Power and IR drop

| stage     | activity                 | total (mW) | switching (mW) | leakage (uW) | VDD worst (mV) | VDD average (mV) | VSS worst (mV) | VSS average (mV) |
|-----------|--------------------------|------------|----------------|--------------|----------------|------------------|----------------|------------------|
| floorplan | default, no ACTIVITY_VCD | 7.13       | 2.48           | 12.7         | -              | -                | -              | -                |
| place     | default, no ACTIVITY_VCD | 7.82       | 3.11           | 12.9         | 3.08           | 1.09             | 3.01           | 1.06             |

## Limits

| stage     | setup WNS (ps)     | IR drop (mV)     |
|-----------|--------------------|------------------|
| floorplan | ok, -16.6 vs -90.0 | -                |
| place     | ok, -22.7 vs -90.0 | ok, 3.08 vs 31.5 |

## Routing

| stage | M2 usage | M3 usage | M4 usage | M5 usage | overflow | wirelength (um) |
|-------|----------|----------|----------|----------|----------|-----------------|
| place | 34.84%   | 39.70%   | 1.52%    | 3.14%    | 0        | 28743           |

## Timing at the furthest stage

```
timing at place, WC, ΔWNS since floorplan
  check  clock    period    WNS    TNS  failing    ΔWNS  status
  setup  all           -  -22.7  -91.2        5    -6.1  VIOL
  setup  clk_adv     900  -22.7  -91.2        5    -6.1  VIOL
  setup  clk_w0      900   90.6    0.0        0  -102.2  met
  setup  clk_w1      900   90.6    0.0        0  -102.2  met
  hold   all           -   29.4    0.0        0   +29.2  met
  hold   clk_adv     900   45.4    0.0        0   +45.2  met
  hold   clk_w0      900   29.4    0.0        0   +29.2  met
  hold   clk_w1      900   29.4    0.0        0   +29.2  met
  slew violations 0, capacitance violations 0

setup violators at place, WC: 5 endpoints in 2 groups
  worst    TNS  ends  type     cells  before  after  endpoint                            from
  -22.7  -90.4     4  reg2out      1   705.7   -0.8  o_a_sel_right[*]                    g_rows[2].g_cols[3].u_pe.o_a_sel
   -0.8   -0.8     1  in2reg      13   -22.7  119.2  g_rows[3].g_cols[0].u_pe.o_psum[*]  i_a_sel_left[*]
  before/after: worst slack into the launching registers / out of the capturing ones, or at a port the neighbouring tile's mirrored one.
  Positive: room for useful skew or an SDC budget shift. Negative or -: none, the logic itself must get faster.

hold: no failing endpoints at place, WC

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
