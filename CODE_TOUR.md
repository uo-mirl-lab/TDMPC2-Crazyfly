# Code tour

A walk through the code in the order the project works. About 15 minutes.

## The whole project in one picture

```
 TRAINING (GPU, about 1 million steps)

   4_training/configs/delay4.yaml             the settings
              |
   4_training/train_hover.py                  start
              |
   3_tdmpc2_brain/tdmpc2_jax/train.py         the loop:
              |
              |--> 1. agent.act()           plan a command          3_tdmpc2_brain/.../tdmpc2.py
              |--> 2. env.step()            16 drones move 0.02 s   2_flight_conditions/hover_task.py
              |                                 inner controller    2_flight_conditions/rate_control.py
              |                                 physics + reward    1_drone_physics/crazyflie_env.py
              |--> 3. replay_buffer.insert() remember it            3_tdmpc2_brain/.../data/
              |--> 4. agent.update()        learn from the memory   3_tdmpc2_brain/.../tdmpc2.py
              v
   6_trained_models/delay4_w256_seed03        the trained model

 REAL FLIGHT (laptop, 50 times per second)

   OptiTrack (position) + gyro (radio)        7_real_drone/mocap_stream.py, motive_frame.py
              |
   build the same 31 numbers as in training   7_real_drone/deploy_controller.py
              |
   agent.act() with a smaller planner         3_tdmpc2_brain/.../tdmpc2.py   (the same code as in training)
              |
   thrust + 3 turn speeds over the radio      7_real_drone/fly_tdmpc2.py
              |
   the drone's own controller drives the 4 motors
```

## Stop 1. The virtual drone: `1_drone_physics/crazyflie_env.py`

Open `step()`. It moves the drone by 0.02 s (10 physics steps of 0.002 s) and gives the reward:

| Part of the reward | Value per step |
|---|---|
| still flying | +0.001 |
| close to the target | up to +0.01 |
| got closer to the target | + the number of metres gained |
| crash, or too far away | -1 |

Then `_get_obs()`: the 31 numbers the drone senses, with sensor noise added.

| Numbers | Meaning |
|---|---|
| 3 + 3 + 3 | position, speed, turning speed |
| 9 | orientation (rotation matrix) |
| 3 + 3 | direction to the target and speed, seen from the drone |
| 3 | other drones (always 0 here, there is one drone) |
| 4 | an earlier command |

`constants.py` holds the target (0, 0, 1 m) and the reward weights. This folder is the lab's code, unchanged.

## Stop 2. The flight conditions: `2_flight_conditions/`

**`hover_task.py`** turns the virtual drone into a training exercise.

- `TaskOptions`: every option of the exercise in one list.
- `sample_dynamics()`: draws new physics for each flight (weight, motors, wind, delay).
- `HoverTask.step()`: applies the delay. The command goes in a queue and the drone receives an older one.
  It also stacks the last 5 observations, so the model sees 5 x 31 = 155 numbers and can sense the delay.
- `HoverVectorEnv`: runs 16 drones at the same time on the GPU.

**`rate_control.py`** copies the controller inside the real Crazyflie. The model asks for a thrust and three
turn speeds; `controller_step()` turns that into four motor forces, 500 times per second. The real drone
accepts exactly these commands over the radio, so the model can be moved to it without retraining.

**`crazyflie_hover.py`** chooses the random start positions (`sample_training_start()`). One corner is never
used in training, so it can be used to test new places.

## Stop 3. The brain: `3_tdmpc2_brain/tdmpc2_jax/`

**`world_model.py`**: the networks.

| Network | Question it answers |
|---|---|
| encoder | how do I summarise what I sense? |
| dynamics (`next`) | what happens if I do this? |
| reward | how many points does that give? |
| policy (`sample_actions`) | what is a good command, quickly? |
| value (`Q`, 5 copies) | how good is the future after that? |

**`tdmpc2.py`**: how it uses them.

- `plan()`: imagines many command sequences, 3 steps ahead, keeps the best 16, and searches again around
  them. It then sends only the first command and plans again at the next step.
- `estimate_value()`: the score of one imagined sequence = predicted rewards + value of where it ends.
- `update()`: one learning step. It compares the predictions with what really happened and corrects the networks.

**`train.py`**: the loop of the picture above. **`build.py`** builds the model from the settings; training,
testing and flying all call it.

## Stop 4. The settings: `4_training/configs/`

`delay4.yaml` is complete and commented. The other files only list what they change:

| Recipe | Change from `delay4` | Why |
|---|---|---|
| `delay4` | | the model we use |
| `follow4` | the target moves, up to 1 m/s | to follow an object |
| `sim_champion` | network 512, 32 drones, more wind and weight changes, less delay | best in simulation |
| `first_flight_medium` | delay 0 to 20 ms instead of 0 to 80 ms | first real flights |
| `first_flight_small` | same, network 128 and the optional fixes on | first real flights |

## Stop 5. The tests: `5_testing/`

| Script | Question |
|---|---|
| `task_eval.py` | does it hover? 50 starts from the training area, 30 from the unseen corner, 30 from outside |
| `stress_eval.py` | how far can we push it? strong wind, heavy drone, weak motors, long delay |
| `follow_eval.py` | with the real drone's delay, does it hold a still target and follow a moving one? |
| `bench_latency.py` | is it fast enough? the limit is 20 ms per command |
| `baselines/` | the lab's PPO and a hand-tuned PID, to compare |

Success = no crash and an average error under 10 cm over the last 2 seconds (`hover_eval.py`).

## Stop 6. The models: `6_trained_models/`

See [6_trained_models/README.md](6_trained_models/README.md). Each folder holds the trained weights (`checkpoint/`) and the
exact settings used (`.hydra/config.yaml`).

## Stop 7. The real drone: `7_real_drone/`

Open the control loop in `fly_tdmpc2.py` (`main()`, "Control loop"). Every 20 ms:

1. `mocap.read()`: position and orientation from OptiTrack. `motive_frame.py` converts the axes.
2. `radio.gyro()`: turning speed from the drone.
3. Safety checks: too tilted, too high, too far, tracking lost, radio lost, computer too slow. Any of them stops the motors.
4. `controller.decide()`: the model plans. Here it uses 64 plans x 2 rounds instead of 128 x 3, to fit in 20 ms.
5. `radio.send()`: thrust and turn speeds to the drone.

The model always believes its target is (0, 0, 1). To send it elsewhere, the script shifts the position it is
shown. That is how it flies to other points and follows an object without new training.

`flight_ui.py` is the web page that starts these scripts. `FLIGHT_DAY.md` is the step by step for the lab.

## Demo, in this order

```bash
# 1. the model we use, flying in the simulator with 60 ms of extra delay
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3

# 2. the first model with the same delay. It ends with FAIL on purpose: about 12 cm off instead of 1.3 cm
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3 --model medium

# 3. replay the real flights in the browser (http://127.0.0.1:8050)
.venv/bin/python 7_real_drone/flight_ui.py

# 4. show that training runs (about 4 minutes; delete outputs/quick_check before doing it again)
.venv/bin/python 4_training/train_hover.py --config-name=delay4 max_steps=4096 eval_interval_steps=2048 hydra.run.dir=outputs/quick_check
```

The replay page counts the climb too, so it shows 1.4 cm and 9.0 cm for the two flights reported as 1.3 and 8.8 cm.
Commands 1 to 3 need no hardware and no internet once everything is installed. Command 4 needs the GPU.

## Common questions

**Why did the first model bounce on the real drone?** The real drone reacts about 80 ms after a command. In
the simulator it was 20 ms. The model had never practised with that delay. Only two settings changed in
`delay4`: the delay (0 to 80 ms) and the motor reaction time (10 to 100 ms).

**Why not fly the best simulation model?** Its network is larger, and its full planner needs about 175 ms per
decision on the laptop. The limit is 20 ms. `delay4` needs about 11 to 13 ms with the small planner.

**Did you write TD-MPC2?** No. The algorithm is an open-source JAX version, listed in the README with the
changes made here. The task, the inner controller, the tests and the flight code are this project's work.

**Why 5 past observations?** One observation does not show the delay, the weight or the wind. Five in a row
show how the drone reacted to earlier commands.

**What are the limits?** Each real result is one flight, not an average. Fast targets are still hard:
14 cm of error at 0.8 m/s. The random physics are guesses except the delay, which was measured in the flight logs.
