# pe_tile / u81, 2026-12-07 01:54, built at WC

## Stages

| stage     | status    | die (um)    | cell area (um2) | utilization |
|-----------|-----------|-------------|-----------------|-------------|
| floorplan | done      | 38.0 x 38.0 | 1060            | 82%         |
| place     | done      | 38.0 x 38.0 | 1074            | 83%         |
| cts       | not saved |             |                 |             |
| grt       | not saved |             |                 |             |
| route     | not saved |             |                 |             |
| final     | not saved |             |                 |             |

## Timing

| stage     | wires                  | setup WNS (ps) | setup TNS (ps) | setup fails | hold WNS (ps) | hold TNS (ps) | hold fails | slew violations | cap violations |
|-----------|------------------------|----------------|----------------|-------------|---------------|---------------|------------|-----------------|----------------|
| floorplan | none, cells not placed | -16.6          | -66.4          | 4           | 0.2           | 0.0           | 0          | 0               | 0              |
| place     | placement estimate     | -22.6          | -90.1          | 4           | 29.5          | 0.0           | 0          | 0               | 0              |

## Power and IR drop

| stage     | activity                 | total (mW) | switching (mW) | leakage (uW) | VDD worst (mV) | VDD average (mV) | VSS worst (mV) | VSS average (mV) |
|-----------|--------------------------|------------|----------------|--------------|----------------|------------------|----------------|------------------|
| floorplan | default, no ACTIVITY_VCD | 7.13       | 2.48           | 12.7         | -              | -                | -              | -                |
| place     | default, no ACTIVITY_VCD | 7.78       | 3.07           | 12.9         | 3.47           | 1.06             | 3.31           | 1.05             |

## Limits

| stage     | setup WNS (ps)     | IR drop (mV)     |
|-----------|--------------------|------------------|
| floorplan | ok, -16.6 vs -90.0 | -                |
| place     | ok, -22.6 vs -90.0 | ok, 3.47 vs 31.5 |

## Routing

| stage | M2 usage | M3 usage | M4 usage | M5 usage | overflow | wirelength (um) |
|-------|----------|----------|----------|----------|----------|-----------------|
| place | 32.70%   | 37.71%   | 1.62%    | 2.88%    | 0        | 28165           |

## Timing at the furthest stage

```
timing at place, WC, ΔWNS since floorplan
  check  clock    period    WNS    TNS  failing   ΔWNS  status
  setup  all           -  -22.6  -90.1        4   -6.0  VIOL
  setup  clk_adv     900  -22.6  -90.1        4   -6.0  VIOL
  setup  clk_w0      900  106.3    0.0        0  -86.5  met
  setup  clk_w1      900  106.3    0.0        0  -86.5  met
  hold   all           -   29.5    0.0        0  +29.3  met
  hold   clk_adv     900   46.0    0.0        0  +45.8  met
  hold   clk_w0      900   29.5    0.0        0  +29.3  met
  hold   clk_w1      900   29.5    0.0        0  +29.3  met
  slew violations 0, capacitance violations 0

setup violators at place, WC: 4 endpoints in 1 groups
  worst    TNS  ends  type     cells  before  after  endpoint          from
  -22.6  -90.1     4  reg2out      1   705.5   28.6  o_a_sel_right[*]  g_rows[2].g_cols[3].u_pe.o_a_sel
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
