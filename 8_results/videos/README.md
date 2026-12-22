# Videos

## Real drone

| File | What it shows |
|---|---|
| `real_hover_three_points.mp4` | The real drone hovering at three points |
| `real_follow_object.mp4` | The real drone following an object |

## Simulation (MuJoCo)

The two models of the first real flights, before the delay fix: **medium** (`6_trained_models/past/medium_w256_seed04`,
width 256) and **small** (`6_trained_models/past/small_w128_seed03`, width 128), both with the laptop planner
(64 samples, 2 iterations). Each flight starts at rest on the target, 1 m up.

In the videos the target is red, the green ball is the 10 cm zone, the dark blue dots are the path, the blue
particles are the wind (slowed down 3 times) and the yellow arrows show its direction. The text gives the time,
the wind speed, the distance, the lean and any delay or weight change.

| File | Model | What happens | Length |
|---|---|---|---|
| `sim_medium_wind_on_off.mp4` | medium | Steady 3 m/s wind from 2 s to 6 s, then calm | 10 s |
| `sim_medium_gust.mp4` | medium | 8 m/s gust for 1 s at 3 s | 10 s |
| `sim_medium_turning_wind.mp4` | medium | 2.5 m/s wind turning a full circle every 8 s, from 1 s | 10 s |
| `sim_medium_delay40_wind.mp4` | medium | Commands arrive 40 ms late, 3 m/s wind from 2 s to 6 s | 10 s |
| `sim_medium_delay_ladder.mp4` | medium | 3 m/s wind; commands 0, 20, 40, 60, then 80 ms late (6 s each). In this flight the average distance grew from about 3 cm with no delay to about 10 cm at 80 ms | 30 s |
| `sim_small_strong_wind.mp4` | small | Steady 5 m/s wind from 2 s to 6 s, stronger than anything in training | 10 s |
| `sim_small_gusty.mp4` | small | 2 m/s wind with random gusts in every direction, from 1 s | 10 s |
| `sim_small_everything.mp4` | small | 40 ms delay, 10% heavier, 10% weaker motors and gusty 2 m/s wind, all at once | 10 s |

To make a video of any trained model, for example the final one:

```bash
.venv/bin/python 5_testing/render_flights.py 6_trained_models/delay4_w256_seed03 --lag 3 --out outputs/delay4.mp4
```
