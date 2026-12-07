# pe_tile / base, 2026-12-06 21:04, built at WC

## Stages

| stage     | status         | die (um)    | cell area (um2) | utilization |
|-----------|----------------|-------------|-----------------|-------------|
| floorplan | done           | 39.4 x 39.4 | 1063            | 76%         |
| place     | done           | 39.4 x 39.4 | 1075            | 77%         |
| cts       | missed a limit | 39.4 x 39.4 | 1127            | 81%         |
| grt       | not saved      |             |                 |             |
| route     | not saved      |             |                 |             |
| final     | not saved      |             |                 |             |

## Timing

| corner | stage     | wires                  | setup WNS (ps) | setup TNS (ps) | setup fails | hold WNS (ps) | hold TNS (ps) | hold fails | slew violations | cap violations | clock skew (ps) |
|--------|-----------|------------------------|----------------|----------------|-------------|---------------|---------------|------------|-----------------|----------------|-----------------|
| BC     | floorplan | none, cells not placed | 48.8           | 0.0            | 0           | 9.3           | 0.0           | 0          | 0               | 0              | -               |
| BC     | place     | placement estimate     | 42.0           | 0.0            | 0           | 22.2          | 0.0           | 0          | 0               | 0              | -               |
| BC     | cts       | placement estimate     | 39.5           | 0.0            | 0           | 16.0          | 0.0           | 0          | 0               | 0              | 10.0            |
| TC     | floorplan | none, cells not placed | 23.9           | 0.0            | 0           | 8.8           | 0.0           | 0          | 0               | 0              | -               |
| TC     | place     | placement estimate     | 13.7           | 0.0            | 0           | 36.4          | 0.0           | 0          | 0               | 0              | -               |
| TC     | cts       | placement estimate     | 11.8           | 0.0            | 0           | 21.7          | 0.0           | 0          | 0               | 0              | 12.8            |
| WC     | floorplan | none, cells not placed | -20.5          | -998.4         | 189         | 9.7           | 0.0           | 0          | 0               | 0              | -               |
| WC     | place     | placement estimate     | -36.5          | -6370.5        | 188         | 50.4          | 0.0           | 0          | 0               | 0              | -               |
| WC     | cts       | placement estimate     | -74.6          | -6343.7        | 198         | 29.6          | 0.0           | 0          | 0               | 0              | 17.3            |

## Power and IR drop

| corner | stage     | activity                 | total (mW) | switching (mW) | leakage (uW) | VDD worst (mV) | VDD average (mV) | VSS worst (mV) | VSS average (mV) |
|--------|-----------|--------------------------|------------|----------------|--------------|----------------|------------------|----------------|------------------|
| BC     | floorplan | default, no ACTIVITY_VCD | 12.20      | 4.56           | 0.8          | -              | -                | -              | -                |
| BC     | place     | default, no ACTIVITY_VCD | 13.25      | 5.49           | 0.8          | 4.42           | 1.43             | 4.27           | 1.41             |
| BC     | cts       | default, no ACTIVITY_VCD | 15.47      | 6.51           | 0.8          | 4.37           | 1.46             | 4.91           | 1.43             |
| TC     | floorplan | default, no ACTIVITY_VCD | 9.21       | 3.42           | 0.9          | -              | -                | -              | -                |
| TC     | place     | default, no ACTIVITY_VCD | 10.06      | 4.18           | 0.9          | 3.71           | 1.19             | 3.57           | 1.17             |
| TC     | cts       | default, no ACTIVITY_VCD | 11.75      | 4.97           | 1.0          | 3.70           | 1.22             | 4.16           | 1.20             |
| WC     | floorplan | default, no ACTIVITY_VCD | 7.23       | 2.58           | 12.8         | -              | -                | -              | -                |
| WC     | place     | default, no ACTIVITY_VCD | 7.92       | 3.20           | 12.9         | 3.23           | 1.04             | 3.09           | 1.03             |
| WC     | cts       | default, no ACTIVITY_VCD | 9.24       | 3.82           | 14.1         | 3.28           | 1.06             | 3.65           | 1.05             |

## Limits

| stage     | setup WNS (ps)         | IR drop (mV)     |
|-----------|------------------------|------------------|
| floorplan | ok, -20.5 vs -90.0     | -                |
| place     | ok, -36.5 vs -90.0     | ok, 3.23 vs 31.5 |
| cts       | MISSED, -74.6 vs -45.0 | -                |

## Routing

| stage | M2 usage | M3 usage | M4 usage | M5 usage | overflow | wirelength (um) |
|-------|----------|----------|----------|----------|----------|-----------------|
| place | 30.17%   | 35.29%   | 1.83%    | 2.31%    | 0        | 28384           |
| cts   | 35.86%   | 38.21%   | 4.21%    | 4.24%    | 0        | 32329           |

## Failing paths

```
setup at WC after cts: 198 failing endpoints, worst -74.6 ps, total -6343.8 ps
  in2reg                           10 ends  worst    -74.6  total     -358.6
  └─ g_rows[*].g_cols[*].u_pe      10 ends  worst    -74.6  total     -358.6
     └─ o_psum[*]                  10 ends  worst    -74.6  total     -358.6
           from i_a_sel_left[*] (100%)
           worst g_rows[3].g_cols[0].u_pe.o_psum[16]$_DFF_P_/D
           256.5 ps input delay + 767.6 ps in 12 cells, 6 of them buffers + 22.1 ps wire; clock latency 0.0 ps at launch, 149.4 ps at capture
           -> cell delay, 12 cells deep: logic depth, for the RTL (pipelining) or synthesis
  reg2out                         188 ends  worst    -38.3  total    -5985.2
  └─ (ports)                      188 ends  worst    -38.3  total    -5985.2
     ├─ o_psum_bottom[*]          152 ends  worst    -38.3  total    -4926.6
     │     from g_rows[*].g_cols[*].u_pe.o_psum[*]/Q (100%)
     │     worst o_psum_bottom[26]
     │     113.2 ps clock-to-Q + 30.3 ps in 1 cells, 1 of them buffers + 2.0 ps wire
     │     -> cell delay, 1 cells deep: logic depth, for the RTL (pipelining) or synthesis
     ├─ o_a_right[*]               32 ends  worst    -31.3  total     -942.9
     │     from g_rows[*].g_cols[*].u_pe.o_a[*]/Q (100%)
     │     worst o_a_right[25]
     │     110.5 ps clock-to-Q + 28.8 ps in 1 cells, 1 of them buffers + 1.0 ps wire
     │     -> cell delay, 1 cells deep: logic depth, for the RTL (pipelining) or synthesis
     └─ o_a_sel_right[*]            4 ends  worst    -29.3  total     -115.7
           from g_rows[*].g_cols[*].u_pe.o_a_sel/Q (100%)
           worst o_a_sel_right[0]
           109.4 ps clock-to-Q + 28.0 ps in 1 cells, 1 of them buffers + 0.5 ps wire
           -> cell delay, 1 cells deep: logic depth, for the RTL (pipelining) or synthesis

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
- Failing paths: endpoints whose names differ only in indices are one group, under its path
  type and module; each group's worst path is split into where the time goes.
- The worst paths and violators: stage_report/<stage>_<corner>.rpt next to this file.
