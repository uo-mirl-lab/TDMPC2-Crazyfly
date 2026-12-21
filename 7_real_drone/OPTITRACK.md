# OptiTrack: what it is and how to set it up

## What it does

The drone cannot tell where it is in the room. OptiTrack can: it is a set of cameras on the walls that see
small shiny balls (markers) stuck on the drone. From several camera views, it works out the drone's position
and angle many times per second. It is like a very precise GPS for one room.

```
markers on the drone -> cameras -> Motive (the lab PC) -> Wi-Fi -> our laptop -> the model
```

- **Motive** is OptiTrack's program, on the lab PC. It sees the markers and calculates the position.
- **Rigid body** is Motive's name for an object it follows. Our drone is one. The markers must not move on it.
- **Streaming ID** is the number of that object. Our drone was **86**, and the object it follows was **90**.
- **NatNet** is the way Motive sends the positions over the Wi-Fi. `mocap_stream.py` receives them.

Motive calls the vertical axis Y. Our model calls it Z. `motive_frame.py` converts one to the other.

## Before the first time, on the laptop

1. Download the NatNet SDK 4.3 from https://optitrack.com/support/downloads/developer-tools.html
2. Unzip it to `~/NatNetSDK`. The scripts look in `~/NatNetSDK/Samples/PythonClient`.

It is not in this repository because of OptiTrack's licence.

## Setup in the lab

**1. Start the cameras.** On the lab PC, plug in the red USB key (the licence) and open Motive. The cameras must be
calibrated, which means Motive knows exactly where each camera is. If the calibration is missing or old, ask the
lab: this guide does not cover it.

**2. Same Wi-Fi.** Connect the laptop and the lab PC to **TP-Link**. This Wi-Fi has no internet, and the laptop may
switch back to eduroam by itself. Find the laptop's address, which looks like `192.168.50.x`:

```bash
ip -4 addr
```

**3. Turn on the streaming.** In Motive: View, then Data Streaming (in Motive 3: Edit, Settings, Streaming).

| Setting | Value |
|---|---|
| Broadcast | On |
| Local Interface | The lab PC's TP-Link address (it was `192.168.50.160`). **Not `loopback`** |
| Transmission Type | Unicast |
| Up axis | Y |

`loopback` means "send only to myself", so the laptop receives nothing. This cost us time on Dec 8.

**4. Put the markers on the drone.** Stick them firmly, in an **uneven pattern**. If the pattern looks the same from the
front and the back, Motive can confuse the two, and the drone then gets a wrong angle.

**5. Create the rigid body.** Put the drone flat on the table with its **front along the red +X arrow** in Motive.
The blue lights are at the back. Select its markers, then Rigid Body, then Create from Selected Markers. Write down
its Streaming ID. Lift the drone: its axes on the screen must move with it.

**6. Check it from the laptop.** This only reads the position. The motors stay off.

```bash
.venv/bin/python 7_real_drone/show_pose.py --mocap-rb-id 86 --mocap-server 192.168.50.160 --mocap-client <laptop address>
```

The same check is on the flight page: **Start live check**. Before flying, you want:

- **tracked** close to 100 %
- **yaw** (the direction the nose points) between -15 and +15 degrees
- **tilt** close to 0 when the drone is flat on the table
- x, y and z that change correctly when you move the drone by hand

**7. Find where the cameras stop seeing it.** Keep the live check open and carry the drone around the area. Fly only
where it stays tracked. On Dec 8 the drone was lost three times near y = -2.1 to -2.6 m.

Then continue with [FLIGHT_DAY.md](FLIGHT_DAY.md).

## If something goes wrong

| Problem | Likely cause |
|---|---|
| No data at all | Local Interface is on `loopback`, Broadcast is off, or the laptop left the TP-Link Wi-Fi |
| `This laptop is not at ...` | Wrong `--mocap-client`. Use the address from `ip -4 addr` |
| Data arrives, but not for our drone | Wrong Streaming ID, or the drone is not ticked in Motive's Assets |
| Yaw near 180 degrees | The rigid body was made with the drone facing backwards. Make it again |
| Sudden impossible tilt | Motive mixed up the markers. Make the pattern more uneven and create the rigid body again |
| `turn opposite ways` | The rigid body does not match the drone's real direction. Create it again |
| The motors stop, `pose frozen` | The cameras lost the drone for 0.25 s. This is a safety stop: stay in the area they see |
