# pe_tile / u87, 2026-12-07 01:54, built at WC

## Stages

| stage     | status    | die (um)    | cell area (um2) | utilization |
|-----------|-----------|-------------|-----------------|-------------|
| floorplan | done      | 36.7 x 36.7 | 1060            | 88%         |
| place     | done      | 36.7 x 36.7 | 1074            | 90%         |
| cts       | not saved |             |                 |             |
| grt       | not saved |             |                 |             |
| route     | not saved |             |                 |             |
| final     | not saved |             |                 |             |

## Timing

| stage     | wires                  | setup WNS (ps) | setup TNS (ps) | setup fails | hold WNS (ps) | hold TNS (ps) | hold fails | slew violations | cap violations |
|-----------|------------------------|----------------|----------------|-------------|---------------|---------------|------------|-----------------|----------------|
| floorplan | none, cells not placed | -16.6          | -66.4          | 4           | 0.2           | 0.0           | 0          | 0               | 0              |
| place     | placement estimate     | -77.9          | -256.9         | 9           | 29.5          | 0.0           | 0          | 0               | 0              |

## Power and IR drop

| stage     | activity                 | total (mW) | switching (mW) | leakage (uW) | VDD worst (mV) | VDD average (mV) | VSS worst (mV) | VSS average (mV) |
|-----------|--------------------------|------------|----------------|--------------|----------------|------------------|----------------|------------------|
| floorplan | default, no ACTIVITY_VCD | 7.13       | 2.48           | 12.7         | -              | -                | -              | -                |
| place     | default, no ACTIVITY_VCD | 7.89       | 3.17           | 12.9         | 3.29           | 1.11             | 3.38           | 1.09             |

## Limits

| stage     | setup WNS (ps)     | IR drop (mV)     |
|-----------|--------------------|------------------|
| floorplan | ok, -16.6 vs -90.0 | -                |
| place     | ok, -77.9 vs -90.0 | ok, 3.38 vs 31.5 |

## Routing

| stage | M2 usage | M3 usage | M4 usage | M5 usage | overflow | wirelength (um) |
|-------|----------|----------|----------|----------|----------|-----------------|
| place | 36.32%   | 41.52%   | 2.57%    | 3.64%    | 0        | 29152           |

## Timing at the furthest stage

```
timing at place, WC, ΔWNS since floorplan
  check  clock    period    WNS     TNS  failing    ΔWNS  status
  setup  all           -  -77.9  -256.9        9   -61.3  VIOL
  setup  clk_adv     900  -77.9  -256.9        9   -61.3  VIOL
  setup  clk_w0      900   89.8     0.0        0  -103.0  met
  setup  clk_w1      900   89.8     0.0        0  -103.0  met
  hold   all           -   29.5     0.0        0   +29.3  met
  hold   clk_adv     900   46.3     0.0        0   +46.1  met
  hold   clk_w0      900   29.5     0.0        0   +29.3  met
  hold   clk_w1      900   29.5     0.0        0   +29.3  met
  slew violations 0, capacitance violations 0

setup violators at place, WC: 9 endpoints in 3 groups
  worst     TNS  ends  type     cells  before  after  endpoint                            from
  -77.9  -118.4     4  reg2reg     12   715.8  115.9  g_rows[3].g_cols[3].u_pe.o_psum[*]  g_rows[3].g_cols[2].u_pe.o_a_sel
  -45.1   -45.1     1  in2reg      13   -24.9  120.1  g_rows[3].g_cols[0].u_pe.o_psum[*]  i_a_sel_left[*]
  -24.9   -93.4     4  reg2out      1   704.7  -45.1  o_a_sel_right[*]                    g_rows[3].g_cols[3].u_pe.o_a_sel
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
