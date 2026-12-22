# Significant changes

The changes that improved the results most, in order of how much they mattered. For each one: what was wrong
before, what I changed, why it works, how much it helped and where it is in the code. Numbers are rounded
averages over training seeds, from the final report. The **hard tests** are 20 difficult conditions fixed in
advance: strong wind, gusts, a heavier drone, weaker or slower motors, long delays.

| | Change | Before → after | Setting |
|---|---|---|---|
| 1 | Turn-speed commands through a copy of the drone's own PID controller | hard tests passed: about 25% → 60% | `control: rate` |
| 2 | Command delay and slow motors during training | real drone error: about 9 cm → 1.3 cm | `lag_max: 4`, `motor_tau_range` |
| 3 | Memory of the last 5 moments | test success with randomization: about 70% → 90% | `history_len: 5` |
| 4 | Random starting points | no more crashes from new starting points | `random_starts: True` |
| 5 | Learning rate that slows down at the end | final success: about 65% → 90% | `lr_decay: True` |
| 6 | Many drones at once | training more than 3 times faster | `num_envs: 16` |

## 1. Turn speeds through the drone's own PID controller

**Before.** The lab's simulator took a total thrust and three twisting forces (torques) and applied them straight
to the drone's body, 50 times per second. There were no separate motors and no controller in between, and the
model file scales the twisting forces by 0.00001 (`cf2.xml`), about a thousand times less than the real motors
can produce. So the learned controller had to balance the drone by itself, and if the wind pushed it, nothing
reacted until its next command 20 ms later. The real Crazyflie does not even accept torques over the radio.

**Change.** The controller now sends what the real drone accepts: a total thrust and three turn speeds (roll,
pitch and yaw rates). In every 2 ms physics step, the simulator runs a copy of the Crazyflie firmware: its PID
rate controller with the firmware's gains, the mixer that splits the command over the 4 motors, a measured curve
from motor command to force, and a motor reaction time. The PID, for each axis:

```math
\tau = K_P\, e + K_I \int e\, dt - K_D\, \dot\omega, \qquad e = \omega_\text{cmd} - \omega
```

with K<sub>P</sub> = 250, K<sub>I</sub> = 500, K<sub>D</sub> = 2.5 for roll and pitch, and K<sub>P</sub> = 120,
K<sub>I</sub> = 16.7 for yaw. The mixer gives each motor m<sub>i</sub> = T ± r ± p ± y, and each motor's force
follows its target with the reaction time τ<sub>m</sub>:

```math
f \leftarrow f + \alpha\,(f_\text{cmd} - f), \qquad \alpha = 1 - e^{-\Delta t/\tau_m}, \qquad \Delta t = 2\ \text{ms}
```

**Why it works.** The PID corrects the drone's tilt 10 times between two decisions (500 Hz against 50 Hz), so
the learned controller only has to decide where to go. And because the real drone runs the same PID, the
simulator behaves more like it.

**Effect.** The largest single improvement. On the hard tests that both kinds of controller can run, success
more than doubled, from about 25% to about 60%. Torque controllers failed every wind and gust test; turn-speed
controllers passed almost all of them in 4 m/s wind and 8 to 10 m/s gusts. The hover error also fell from about
4 cm to about 1.4 cm.

**Code.** `2_flight_conditions/rate_control.py` (each step of the firmware chain, with the firmware files it
copies), `checks/check_rate_control.py`.

## 2. Command delay and slow motors during training

**Before.** The first model flown on the real drone hovered at about 1 cm in simulation but bounced on the real
drone, at 9 to 15 cm. The flight logs showed why: the real drone reacted to a command about 80 ms after it was
sent, against 20 ms in the simulator.

**Change.** Each training flight draws a delay of k control steps (20 ms each), and the drone receives the
command sent k steps earlier. The motor reaction time is also drawn at random.

```math
k \sim \mathcal{U}\{0, \dots, k_\text{max}\}, \qquad \text{command applied at step } t = a_{t-k}
```

In `delay4`, k<sub>max</sub> = 4 (0 to 80 ms) and τ<sub>m</sub> is between 10 and 100 ms. The weight and the
motor strength (±5%), the strength of the PID (×0.7 to ×1.4) and a steady wind up to 1 m/s also change from
flight to flight.

**Why it works.** Once the simulator had the real delay, it reproduced the failure: the same kind of model went
from about 1 cm of error to 6 cm at 60 ms and 13 cm at 80 ms, like most real flights. A model that practised with
delays up to 80 ms learned to fly with them.

**Effect.** On the real drone, the median hover error fell from about 9 cm to about 1.3 cm. The seed was chosen
before the flight and is only 6th of 11 in simulation, so it is not a lucky seed. The video
`8_results/videos/sim_medium_delay_ladder.mp4` shows the first model as its commands arrive later and later.

**Code.** `2_flight_conditions/hover_task.py` (`lag_max`, `motor_tau_range`), `4_training/configs/delay4.yaml`.

## 3. Memory of the last 5 moments

**Before.** My first try at randomizing the drone (weight, motors, wind) made test success collapse from about
75% to under 10%. From one snapshot, the model cannot tell how heavy the drone is or how late its commands
arrive, so it learned one average controller that was wrong in every flight. The ranges were also one-sided (the
drone was always heavier or weaker than normal), so I centred them.

**Change.** The model sees the last 5 observations, 0.1 s of flight:

```math
o_t = (s_t,\ s_{t-1},\ s_{t-2},\ s_{t-3},\ s_{t-4})
```

**Why it works.** From how the drone answered its last few commands, the model can tell how heavy the drone is
and how late its commands arrive, and adjust.

**Effect.** With the ranges centred, adding only the memory raised test success from about 70% to about 90%,
mostly from starting points never seen in training (3 seeds per version, so it is suggestive).

**Code.** `history_len: 5`, in `2_flight_conditions/hover_task.py`.

## 4. Random starting points

**Before.** In the lab's task the drone always took off from the same point. Both TD-MPC2 and PPO learned only
that route and crashed in most flights from other points.

**Change.** Every training flight starts somewhere else: x and y from −0.75 to 0.75 m, height from 0.2 to 1.5 m,
except one corner (x and y from 0.25 to 0.75 m) kept for testing.

**Effect.** Trained this way, TD-MPC2 never crashed in the tests. The final models reach the target from 99 to
100% of the 110 test starts, and at least 97% in each region, including the corner they never practised in.

**Code.** `random_starts: True`.

## 5. Learning rate that slows down at the end

**Before.** With a constant learning rate, success rose and then fell during training, so the last model was
often not the best one.

**Change.** The learning rate stays at η<sub>0</sub> for the first half of the K updates, then glides down to
10% along a cosine:

```math
\eta_k = \eta_0 \left[\, 0.1 + 0.45\,(1 + \cos \pi \lambda_k) \,\right], \qquad \lambda_k = \max\!\left(0,\ \frac{2k}{K} - 1\right)
```

**Effect.** Final success of about 90% instead of 65%. When I changed one setting at a time, removing the decay
hurt the most.

**Code.** `lr_decay: True` in the config, `3_tdmpc2_brain/tdmpc2_jax/common/schedule.py`.

## 6. Many drones at once

**Before.** TD-MPC2 learns from one drone at a time, so the GPU simulator, built for thousands, sat almost idle:
a million steps took about 3.6 hours.

**Change.** With `jax.vmap`, N drones are simulated and planned in one GPU call. After each step the agent makes
uN learning updates (u is the number of updates per new step). The time per step is about

```math
T(N, u) = \frac{a}{N} + c_u\, u + c_0
```

where a is the simulation and planning (shared by the N drones), c<sub>u</sub> one update and c<sub>0</sub> the
rest.

**Effect.** With 16 drones, a million steps took about 1 hour, more than 3 times faster. The updates do not shrink
with N, so the speed-up stops near 4 times; with u = 0.25, 128 drones were about 10 times faster. Accuracy drops
a little, about 3 points per doubling of N, so I used 16 to 32 drones.

**Code.** `num_envs` and `utd_ratio` in the config.

## Also worth knowing

**Wider network.** Of all the single settings, a width of 512 instead of 256 helped most. Together with five
other changes, it raised hard-test success from about 50% to over 70%, above the hand-tuned PID's 47%
(`6_trained_models/sim_champion_w512_seed04`). It is not the flown model: on the flight laptop, which has no GPU,
its planner needs 31 to 70 ms per decision, more than the 20 ms between two commands.
