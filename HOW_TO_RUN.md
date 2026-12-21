# How to run everything, from beginning to end

Start at step 1 and follow the steps in order. Every command is run from the main folder of the project.

| I want to | Go to | Needs |
|---|---|---|
| Install | Step 1 | internet, once |
| See the drone fly in the simulator | Step 2 | any computer |
| Train a model | Step 3 | an NVIDIA GPU |
| Train with my own settings | Step 3, "Train something new" | an NVIDIA GPU |
| Test a model | Step 4 | an NVIDIA GPU |
| Fly my new model in the simulator | Step 5 | any computer |
| Train on the Narval supercomputer | Step 6 | an Alliance account |
| Fly the real drone | Step 7 | the lab, and the lab's approval |

## Step 1. Install (once)

You need Linux, or WSL on Windows (a Linux terminal inside Windows).

```bash
# uv is a tool that installs Python and its packages
curl -LsSf https://astral.sh/uv/install.sh | sh
```

Close the terminal and open it again, then:

```bash
git clone --single-branch -b clean-structure https://github.com/MounirZouhari/crazyfly.git
cd crazyfly

uv venv --python 3.11 .venv
uv pip install --python .venv/bin/python -r requirements.txt
.venv/bin/python -c "import mujoco_playground"
```

The last line downloads a robot library (1.4 GB) the first time. Do it before going to the lab, because the
lab Wi-Fi has no internet.

`.venv/bin/python` is the project's own Python. Always use it, not plain `python`.

## Step 2. See the drone fly in the simulator

```bash
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3
```

This is the script that flies the real drone, but the simulator plays the part of the drone. It uses
`delay4`, the model we use. `--sim-lag 3` adds 60 ms of delay, like the real drone.

**You should see:** about 1.3 cm of error, then `PASS`.

To see why the delay matters, fly the first model the same way. It ends with `FAIL` on purpose (about 12 cm):

```bash
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3 --model medium
```

## Step 3. Train a model

**First, a quick check that training works** (about 4 minutes on an RTX 3060). This model is far too young to fly well.

```bash
.venv/bin/python 4_training/train_hover.py --config-name=delay4 max_steps=4096 eval_interval_steps=2048 hydra.run.dir=outputs/quick_check
```

**Then a full training**, 1 million steps:

```bash
.venv/bin/python 4_training/train_hover.py --config-name=delay4 seed=0 hydra.run.dir=outputs/delay4/seed_00
```

- `--config-name` is the recipe, a file of `4_training/configs/`.
- `seed` is the starting point of the randomness. Train several (0, 1, 2...) because one run can be lucky.
- `hydra.run.dir` is the folder where the model is saved.

**If it stops**, run the same command again. It continues from the last save.

**To follow the progress**, open `learning_curve.csv` in the model's folder. Every 25,000 steps it gets the results of
21 test flights. The column `late_error_m` is the distance to the target in metres, and it should go down.

### Train something new, with your own settings

Most changes need no code, only one small settings file. Example: stronger wind and bigger weight changes.

**1. Add a file** `4_training/configs/windy.yaml`. Write only what changes, the rest comes from `delay4`:

```yaml
defaults:
  - delay4        # start from the model we use
  - _self_        # then apply the changes below

env:
  task:
    wind_max: 3.0              # was 1.0 m/s
    mass_range: [0.85, 1.15]   # was 5 %, now 15 %
```

**2. Train it**, using the name of the file:

```bash
.venv/bin/python 4_training/train_hover.py --config-name=windy seed=0 hydra.run.dir=outputs/windy/seed_00
```

**3. Test it and watch it fly** with steps 4 and 5, using the folder `outputs/windy/seed_00`.

What to change, and where:

| I want to change | Where |
|---|---|
| Wind, weight, delay, motors | settings file, `env: task:` |
| Number of drones at once | settings file, `env: num_envs` |
| Length of the training | settings file, `max_steps`, and the same number in `world_model: lr_decay_total_steps` |
| Size of the networks | settings file, `encoder: encoder_dim` and `world_model: latent_dim` (bigger is slower to fly) |
| How much it plans | settings file, `tdmpc2: population_size` and `horizon` |
| The reward | code, `1_drone_physics/constants.py` and `crazyflie_env.py` |
| A new kind of task or disturbance | code, `2_flight_conditions/hover_task.py` |
| The learning algorithm | code, `3_tdmpc2_brain/tdmpc2_jax/` |

`delay4.yaml` lists every setting with a comment. `follow4.yaml` is a real example: `delay4` with a target that moves.
For a quick try, a setting can also go at the end of the training command, for example `env.task.wind_max=2.0`.
After changing the code, run the scripts in `checks/`.

## Step 4. Test a model

Put the folder of the model at the end. This works for the models in `6_trained_models/` and for yours in `outputs/`.

```bash
.venv/bin/python 5_testing/task_eval.py   6_trained_models/delay4_w256_seed03 --final   # normal tests
.venv/bin/python 5_testing/stress_eval.py 6_trained_models/delay4_w256_seed03           # hard tests
.venv/bin/python 5_testing/follow_eval.py 6_trained_models/delay4_w256_seed03           # real delay, still and moving targets
```

The results are saved in the model's folder. A flight succeeds if the drone does not crash and stays within
10 cm of the target on average over the last 2 seconds.

Two more:

```bash
JAX_PLATFORMS=cpu .venv/bin/python 5_testing/bench_latency.py    # is this computer fast enough? limit: 20 ms per decision
.venv/bin/python 5_testing/render_flights.py 6_trained_models/delay4_w256_seed03 --lag 3 --out outputs/delay4.mp4    # video
```

## Step 5. Fly your new model in the simulator

Use `--run-dir` with your model's folder. Do this before thinking about the real drone.

```bash
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3 --run-dir outputs/delay4/seed_00
```

## Step 6. Train on Narval

Narval trains many models at the same time. See **[4_training/narval/README.md](4_training/narval/README.md)**.

## Step 7. Fly the real drone

Only with the lab's approval. Follow **[7_real_drone/FLIGHT_DAY.md](7_real_drone/FLIGHT_DAY.md)**, which covers
the cameras, the radio and the safety steps. The short version:

1. Plug in the laptop. Connect the Crazyradio and join the lab's Wi-Fi.
2. Set up the drone in Motive, the camera software, and write down its ID.
3. Open the flight page, then http://127.0.0.1:8050 in a browser:

   ```bash
   .venv/bin/python 7_real_drone/flight_ui.py
   ```

4. Do a dry run first (the motors never start). Then fly, with a spotter.

Space, Esc or the STOP button cuts the motors. The page also replays past flights, with no drone needed.

## If something goes wrong

| Problem | What to do |
|---|---|
| `No module named ...` | Use `.venv/bin/python`, not `python`, and check that step 1 finished |
| It tries to download something and fails | Run the last line of step 1 once with internet |
| The training is extremely slow | It is probably not using the GPU. `nvidia-smi` should show it |
| The first seconds do nothing | Normal. The code is compiled the first time it runs |
| The test says the results already exist and skips them | Add `--overwrite` |
| `decisions are slow` when flying | Plug in the laptop and close other programs |
