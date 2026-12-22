# Crazyflie hover with TD-MPC2

A small drone (Crazyflie 2) learns to fly to a point and hover there. It learns in a simulator with
**TD-MPC2**, then the trained model flies the real drone.

Mounir Zouhari ([zouharimounir1@gmail.com](mailto:zouharimounir1@gmail.com)), honours project, University of Ottawa.
Supervisor: Prof. Colin Bellinger.

**Main result:** the model `delay4` hovered on the real drone with a median error of **1.3 cm**
(one 16 s flight, Dec 8, 2026). The first model, trained without the real drone's delay, was at 8.8 cm.

## How the repository is organised

The folders are numbered in the order the project works.

| Folder | What it is | Main file |
|---|---|---|
| `1_drone_physics/` | The virtual drone: physics, reward, what the drone senses (the lab's code) | `crazyflie_env.py` |
| `2_flight_conditions/` | What makes each flight different and realistic: random starts, weight, wind and delay, plus a copy of the drone's inner controller | `hover_task.py` |
| `3_tdmpc2_brain/` | The learning algorithm: networks, planner, learning rule, training loop | `tdmpc2_jax/tdmpc2.py` |
| `4_training/` | Start a training. `configs/` holds the settings, `narval/` the cluster scripts | `train_hover.py` |
| `5_testing/` | Test a trained model: normal, hard and moving-target tests, speed | `task_eval.py` |
| `6_trained_models/` | The trained models: the one we use, the best in simulation, the past ones | `README.md` |
| `7_real_drone/` | Fly the real Crazyflie with OptiTrack | `fly_tdmpc2.py` |
| `8_results/` | Logs of every real flight, test scores, videos | `README.md` |
| `checks/` | Automatic checks of the task and the controller | |

**Guides**

| Guide | What it explains |
|---|---|
| [HOW_TO_RUN.md](HOW_TO_RUN.md) | Everything from beginning to end: install, simulate, train, test, fly |
| [SIGNIFICANT_CHANGES.md](SIGNIFICANT_CHANGES.md) | The changes that improved the results most, why they work, key formulas |
| [CODE_TOUR.md](CODE_TOUR.md) | How the code works, folder by folder |
| [4_training/narval/README.md](4_training/narval/README.md) | Training on the Narval supercomputer |
| [7_real_drone/OPTITRACK.md](7_real_drone/OPTITRACK.md) | The cameras: what they do, how to set them up |
| [7_real_drone/FLIGHT_DAY.md](7_real_drone/FLIGHT_DAY.md) | The flight, step by step |

## Install

Linux or WSL, Python 3.11, from the root of the repository:

```bash
uv venv --python 3.11 .venv
uv pip install --python .venv/bin/python -r requirements.txt
.venv/bin/python -c "import mujoco_playground"      # once, with internet: downloads its robot library
```

Do the last line before going to the lab: the lab Wi-Fi has no internet.

An NVIDIA GPU is needed for training. Flying and the simulated flight also run on a CPU.

## Commands

Run everything from the root of the repository.

**1. See the model fly in the simulator** (no hardware; ends with `PASS`)

```bash
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3
```

`--sim-lag 3` adds 60 ms of delay, the simulator setting that matches the real drone best.

**2. Train**

```bash
# quick check that training works (about 4 minutes on an RTX 3060)
.venv/bin/python 4_training/train_hover.py --config-name=delay4 max_steps=4096 eval_interval_steps=2048 hydra.run.dir=outputs/quick_check

# a full training: 1 million steps
.venv/bin/python 4_training/train_hover.py --config-name=delay4 seed=0 hydra.run.dir=outputs/delay4/seed_00

# on Narval: 11 seeds, then all the tests
bash 4_training/narval/setup_env.sh          # once
bash 4_training/narval/launch.sh delay4
```

Starting the same command again continues from the last checkpoint of that folder.

**3. Test a trained model** (any folder of `6_trained_models/` or `outputs/`)

```bash
.venv/bin/python 5_testing/task_eval.py   6_trained_models/delay4_w256_seed03 --final   # normal tests
.venv/bin/python 5_testing/stress_eval.py 6_trained_models/delay4_w256_seed03           # hard tests
.venv/bin/python 5_testing/follow_eval.py 6_trained_models/delay4_w256_seed03           # real delay, still and moving targets
JAX_PLATFORMS=cpu .venv/bin/python 5_testing/bench_latency.py                   # time per decision on this computer
.venv/bin/python 5_testing/render_flights.py 6_trained_models/delay4_w256_seed03 --lag 3 --out outputs/delay4.mp4   # video
```

**4. Fly the real drone** (with the lab's approval; read `7_real_drone/FLIGHT_DAY.md` first)

```bash
.venv/bin/python 7_real_drone/flight_ui.py       # then open http://127.0.0.1:8050
```

The page can also replay past flights without any hardware. The same flight from the terminal, first
as a dry run (motors never start), then for real:

```bash
.venv/bin/python 7_real_drone/fly_tdmpc2.py --mocap-rb-id 86 --mocap-client <laptop IP> --hold-height 1.3 --hover-pct 69 --dry-run
.venv/bin/python 7_real_drone/fly_tdmpc2.py --mocap-rb-id 86 --mocap-client <laptop IP> --hold-height 1.3 --hover-pct 69
```

**5. After changing the task or the controller**

```bash
.venv/bin/python checks/check_hover_task.py
.venv/bin/python checks/check_rate_control.py
```

## Where the code comes from

- `1_drone_physics/`, `ppo_training.py` and `training_plots.py`: the lab's code
  ([uo-mirl-lab/multi-agentCrazyflieLift](https://github.com/uo-mirl-lab/multi-agentCrazyflieLift),
  Michael O'Sullivan and Aydin Yalcinkaya). The drone model in `assets_mjx/` has its own licence file.
- `mocap_stream.py` and `motive_frame.py`: the lab's MAPPO team (Shazia Dewan et al.).
- `3_tdmpc2_brain/`: [ShaneFlandermeyer/tdmpc2-jax](https://github.com/ShaneFlandermeyer/tdmpc2-jax), commit
  `5b05ff4`, MIT licence (`UPSTREAM_LICENSE`). Changed here: learning-rate decay, training from many
  drones at once, resuming, snapshots, test flights during training, and optional fixes that are off.
- The task, the inner controller, the tests, the flight script and the flight page were written for this project.

This repository holds what is needed to understand, train, test and fly the final models. The full research
history (more than 500 trainings, every analysis script and the talk) is not included; it is available from
the author on request.
