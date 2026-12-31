# Hytale Client Docker

Runs the Hytale game client in a container with an NVIDIA graphics card, on a virtual screen that you open in your browser.
It is made for modders who want to look at an asset pack in the game.

**Status: it works on one real computer** (Unraid): log in, install, and play in a Creative world. The game is drawn there by the
processor, without the card. Drawing on the card is **not tested yet**. Of the pictures on request, only starting the game and taking a picture were tried in the real game.

## What it does and doesn't do

- You need your own Hytale account that owns the game. You log in yourself, in the container's own window.
- The image contains no Hytale files. On the first start it downloads the official launcher from `launcher.hytale.com`, checks it
  with the checksum Hytale gives, and runs it as it is. The launcher installs the game into your own folder.
- It does not skip the login or the check that you own the game.
- No passwords or login data belong in this repository, in an issue or in a log.

## What the host needs

- A 64-bit PC (x86_64) with Docker, an NVIDIA card and the NVIDIA Container Toolkit. On Unraid the **Nvidia Driver** plugin has both.
- **Driver 595.80 or newer** is easiest: nothing else to set. Drivers 580 to 594 need `nvidia-drm.modeset=1 nvidia_drm.fbdev=1` at the start
  of the host's kernel, and sometimes a dummy plug in the card. This comes from the
  [guide of LinuxServer](https://docs.linuxserver.io/selkies/user-guide/gpu/), whose image this one is built on.
- The device `/dev/nvidia-modeset`. If it is missing, run this once on the host: `nvidia-modprobe --modeset`

If the log of the container says `unusable: Failed to allocate GBM buffer`, the page and the game do work, but the processor draws everything and the card does nothing. Then look at the driver first.
With such a driver the page can also take two minutes or more to come up at each start. The log says which step it is at.

The card is shared. Other containers keep using it, but they have to share its memory while the game runs.

## Unraid

1. Open a terminal on Unraid and type `nvidia-smi`. The first line shows the version of the driver. Then type `ls /dev/nvidia-modeset`.
   If that says "No such file", see above.
2. In the same terminal, get the template:

   ```
   wget -O /boot/config/plugins/dockerMan/templates-user/my-hytale-client.xml https://raw.githubusercontent.com/restjack/hytale-client-docker/main/unraid/hytale-client.xml
   ```

3. Go to **Docker**, click **Add Container**, and choose **hytale-client** at **Template**.
4. Fill in a **password**, and the folders for your packs and screenshots. Click **Apply**.
5. Wait about a minute: the first start takes longer. Click the container's icon and choose **WebUI**. The browser warns about the certificate, because the container made it itself. Go on.
6. Log in with the name `hytale` and your password. The Hytale launcher should appear.
7. Log in to Hytale there. A browser inside the container opens for it. Then install the game and play.
8. Does the mouse only spin the view? Open the side bar of the page and turn on **Gaming mode** (or press Ctrl+Shift+M). The page then holds the
   mouse, as a game needs. Press Escape three times to leave it.

**Without a graphics card:** take `--runtime nvidia --gpus all --device /dev/nvidia-modeset` out of **Extra Parameters** and add the variable `PIXELFLUX_WAYLAND`
with the value `false`. The processor then draws the game: not smooth, but good enough for pictures. `--cpus=12 --memory=16g` there keeps the rest of the computer usable.

More than one NVIDIA card? Change `--gpus all` to `--gpus device=` and the number of the card, at **Extra Parameters** (advanced view).

## Without Unraid

```
docker run -d --name hytale-client \
  --runtime nvidia --gpus all --device /dev/nvidia-modeset --shm-size=1gb \
  --security-opt no-new-privileges --cap-drop ALL \
  --cap-add CHOWN --cap-add DAC_OVERRIDE --cap-add FOWNER --cap-add KILL --cap-add SETGID --cap-add SETUID \
  -p 3011:3001 \
  -e PASSWORD='choose one' -e PUID=1000 -e PGID=1000 \
  -v /path/to/game:/config \
  -v /path/to/packs:/packs:ro \
  -v /path/to/screenshots:/screenshots \
  ghcr.io/restjack/hytale-client-docker:latest
```

Then open `https://` and the address of the host, with `:3011` behind it. Is that port taken? Change only the first number of `3011:3001`.

## Packs

Put each pack in the packs folder, as a folder with a `manifest.json` in it, or as a `.zip` or `.jar`. Each time the launcher starts, they are
copied into the game's `Mods` folder. The container can't change your originals. A pack you take out of the folder is also taken
out of the game; mods you installed another way stay.

To copy them again without a restart: `docker exec hytale-client hytale packs`. Turn a pack on in the settings of the world.

## Only run the game when you need it

Set `HYTALE_AUTOSTART` to `false`. The container then shows an empty screen until you ask for the game:

| What | Command |
|---|---|
| start | `docker exec hytale-client hytale start` |
| stop | `docker exec hytale-client hytale stop` |
| does it run? | `docker exec hytale-client hytale status` |
| messages of the launcher | `docker exec hytale-client hytale log` |

A right click on the empty screen also has **Start Hytale** and **Stop Hytale**. Save and leave your world before you stop the game.
After a stop, the memory of the game is free again, on the card too. The empty screen itself still uses a little. Stop the container to free everything.

Look through the messages before you share them: they can say something about your account.

## Pictures on request

For comparing a pack after each change. You put a small file in the screenshots folder; the container starts the game, does the steps in the file,
saves the pictures and stops the game. Whoever makes the file needs no password and no Docker.

**Set it up once**
1. Make a world with the name `Screenshot Test`, only for this: **Creative**, as flat as possible. Turn on your packs for it. Leave the world.
2. Set `HYTALE_REQUESTS` to `true` and `HYTALE_AUTOSTART` to `false`. Both are in the Unraid template.

**Use it:** write a request, for example `first.json`, somewhere else and then move it to `requests` in the screenshots folder.
The pictures and a `result.json` come in `runs/first`. If something is not as expected, the run stops; `result.json` says at which step and why,
and `error.png` shows the screen. Each request needs a new name.

```json
{"steps": [{"start": true}, {"expect": "play", "seconds": 120}, {"picture": "launcher"}]}
```

| Step | What it does |
|---|---|
| `{"start": true}`, `{"stop": true}` | starts the launcher, stops everything. A run always stops the game at its end |
| `{"wait": 5}` | waits, at most 120 seconds |
| `{"expect": "words", "seconds": 60}` | waits until these words are on the screen |
| `{"click": "Play", "which": 1}` | clicks on words, only on a few that belong to opening and leaving a world. `which` is needed if they are there more than once, counted from the top |
| `{"key": "F8"}` | presses `F8`, `F12`, `Escape`, `Return` or `v`, and in the test world `f`: use the block you look at |
| `{"click_at": [960, 540]}` | clicks on that place of the 1920 x 1080 screen. `right_click_at` and `point_at` (only move the mouse) work the same |
| `{"write": "Main line"}` | writes in the text field you clicked on: letters, numbers, spaces and `. _ -` |
| `{"command": "time ..."}` | a command of the game, without the `/`. Only `tp`, `time`, `weather`, `block set` and a few others |
| `{"picture": "front"}` | saves the screen as `front.png`, 1920 x 1080 |

`click_at`, `right_click_at`, `point_at` and `write` are for the screens of your own blocks. They only work in the test world, and only after an
`expect` has found words of that screen. After a `key`, `click` or `command` a new `expect` is needed.

With `"keep": true` next to `steps` the game stays open for the next request, for ten minutes.

**What it can't do:** it runs no programs, and refuses the whole file if one step is not in the table. Commands only work while `Screenshot Test` is open.
With any other world open, or while you play yourself, it does nothing. It never types a password. It is off unless you turn it on.
The screen can show your account name, so look at the pictures before you share them.

## Safety

- **The page is for your home network.** Don't open its port in your router: whoever gets in can use your Hytale login.
  From outside, use a VPN such as WireGuard or Tailscale.
- **It does not start without a password.** Only the encrypted `https` page can be reached. Choose a password you use nowhere else.
- **It is not `privileged`,** and does not use Flatpak. Flatpak builds a second sandbox and needs far more rights for that; here the container is the sandbox.
- Sudo, terminals, sending files, webcam, microphone, printing, gamepads and sharing links are off.

These rights are left. All others are taken away:

| Right | Why |
|---|---|
| `CHOWN` | gives the folders to the user the game runs as; without it the page does not start |
| `SETUID`, `SETGID` | switch from root to that user; without them nothing starts |
| `DAC_OVERRIDE` | lets the start-up write its settings in folders that belong to that user |
| `FOWNER` | lets the start-up make its start file in those folders executable |
| `KILL` | stops the game's processes when the container stops; without it a stop takes 30 seconds and is not clean |
| the NVIDIA card and `/dev/nvidia-modeset` | drawing the game and sending the picture |

Only the start-up runs as root. The game, the launcher and the page run as a normal user. I found out what is needed by leaving out one right at a time,
without a graphics card.

## Is this allowed?

This is how I read Hytale's [licence](https://hytale.com/eula) (version 2.3) and [terms](https://hytale.com/terms-of-service). It is not legal advice; read them yourself.

- You may install and use the game on devices you own or control, for personal, non-commercial use (2.1). Nothing there forbids a container.
  So don't run this on someone else's computer, and don't sell it as a service.
- The game may only be installed and authenticated with the Hytale Launcher (5.1). That is what happens here.
- Cheats, bots and unauthorized third-party tools are forbidden (4.1 and 4.2 of the terms). There is no bot that plays in this image. Pictures on request press a few keys
  in your own local test world, never on a server. Whether that counts as a bot is not clear from the text, so it is off by default and your own choice.

## For whoever works on it

- `root/usr/local/bin` has the scripts: `hytale` (the commands), `hytale-session` (starts and stops), `hytale-launch` (gets the launcher), `hytale-packs`, `hytale-requests` (pictures), `hytale-wait` (messages at the start).
- `tests/smoke.sh IMAGE` starts the image without a graphics card and checks the password, the packs, the rights, and that the launcher shows its window.
  GitHub runs it before each new image. Nobody logs in there.
- The base image has a fixed version in the `Dockerfile`. Change that line to update it.

## Not official

This is a hobby project. It is not made, supported or approved by Hypixel Studios. Hytale is their trademark.
