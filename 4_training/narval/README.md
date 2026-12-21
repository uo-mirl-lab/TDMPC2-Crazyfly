# How to train on Narval

Narval is a supercomputer of the Digital Research Alliance of Canada. We use it to train many models at the
same time: one training takes about 1 hour there, and 11 of them can run side by side.

## How it works

You do not run the training yourself. You log in to a **login node**, a shared computer that is only for
preparing things. There you hand a **job** to a waiting list (a program called Slurm). When a GPU is free,
Slurm runs your job on a **compute node**. You can log out in the meantime.

| File here | What it does | You run it? |
|---|---|---|
| `setup_env.sh` | Installs Python and the packages | yes, once |
| `launch.sh` | Sends all the jobs of one recipe | yes, for each training |
| `pull_results.sh` | Copies the results to your computer | yes, on your computer |
| `job.sh` | What one job does: train one model, or test it | no, `launch.sh` uses it |
| `python.sh` | Starts the project's Python on Narval | no, `job.sh` uses it |
| `requirements-lock.txt` | The exact package versions | no |

## Step 1. Get access (once)

You need an Alliance account, sponsored by your professor, with Duo (the phone confirmation) set up.

On your computer, add this to the file `~/.ssh/config`. It lets you write `ssh narval`, and it keeps the
connection open so you do not confirm on your phone every time.

```
Host narval
    HostName narval.alliancecan.ca
    User <your username>
    ControlMaster auto
    ControlPath ~/.ssh/%r@%h:%p
    ControlPersist 8h
```

Then:

```bash
ssh narval        # password, then Duo
```

## Step 2. Install on Narval (once)

On Narval, in your home folder:

```bash
git clone --single-branch -b clean-structure https://github.com/MounirZouhari/crazyfly.git
cd crazyfly
bash 4_training/narval/setup_env.sh
```

It ends with `Environment ready`. Do this on the login node, because the compute nodes have no internet.

If you are not in Prof. Bellinger's group, change the `--account` line at the top of `job.sh` to your group's account.

## Step 3. Try one small job first

It trains for only 4096 steps, to check that everything works before sending many jobs.

```bash
export REPO=$PWD
cd $SCRATCH
sbatch --array=0 --time=0:30:00 --job-name=quick_test \
  --export=ALL,MODE=train,CONFIG=delay4,BATCH=quick_test,STEPS=4096,EXTRA="eval_interval_steps=2048" \
  $REPO/4_training/narval/job.sh
sq                               # your jobs: PD = waiting, R = running
```

When it is finished, the last line of `quick_test-<job number>_0.out` should say `seed 0 trained to 4096 steps`.

## Step 4. Launch the real training

```bash
cd ~/crazyfly
SEEDS=0-2 bash 4_training/narval/launch.sh delay4       # 3 models
bash 4_training/narval/launch.sh delay4                 # or 11 models (seeds 0 to 10)
```

`delay4` is the recipe, a file of `4_training/configs/`. For each seed, the script sends five jobs, and each
one waits for the one it needs:

1. train to 500,000 steps
2. continue to 1,000,000 steps
3. then three test jobs: normal tests, hard tests, and tests with the real drone's delay

The training is cut in two so each piece stays well under the 3 hour limit.

## Step 5. Follow the jobs

```bash
sq                                                  # what is waiting or running
sacct -j <job number> -X -o JobID,State,Elapsed     # did it finish? how long did it take?
tail -f $SCRATCH/delay4-<job number>_0.out          # what seed 0 is printing (Ctrl+C to leave)
scancel <job number>                                # stop a job
```

The results are in `$SCRATCH/tdmpc2/delay4/seed_00/`, `seed_01/`, and so on.

## Step 6. Bring the results home

On **your computer**, from the main folder of the project:

```bash
bash 4_training/narval/pull_results.sh
```

This copies the test results and learning curves to `outputs/`, but not the models, which are large.
Compare the seeds with the test results, choose the best one, and copy only that model (here seed 3):

```bash
SEED=delay4/seed_03
FROM=$(ssh narval 'echo $SCRATCH')/tdmpc2/$SEED
mkdir -p outputs/$SEED
rsync -a --exclude='buffer_state/' narval:$FROM/checkpoint narval:$FROM/.hydra outputs/$SEED/
```

Then fly it in the simulator:

```bash
.venv/bin/python 7_real_drone/fly_tdmpc2.py --sim-test --sim-lag 3 --hold-height 1.3 --run-dir outputs/delay4/seed_03
```

**Do not wait too long.** Files in `$SCRATCH` are deleted after about 60 days. Copy what you want to keep to your
group's `/project` folder.

## If something goes wrong

| Problem | What to do |
|---|---|
| A job waits a long time | Normal when Narval is busy. `squeue -u $USER --start` gives an estimate |
| A job failed | Read the end of its `.out` file in `$SCRATCH` |
| A job stopped before the end | Run the same `launch.sh` command again. It continues from the last save |
| The tests never start and say `DependencyNeverSatisfied` | The training of that seed failed. Cancel them with `scancel` and launch again |
| It tries to download something and fails | Run `setup_env.sh` again, on the login node |
