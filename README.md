# Hytale Client Docker

Runs the Hytale game client in a container with an NVIDIA graphics card, on a virtual screen that you open in your browser.
It is made for modders who want to look at an asset pack in the game.

**Status: first version.** The launcher starts and shows its window. Logging in and playing on a graphics card are **not tested yet**.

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

If the log of the container says `unusable: Failed to allocate GBM buffer`, the page does work, but without the card. Then look at the driver first.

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
- Cheats, bots and unauthorized third-party tools are forbidden (4.1 and 4.2 of the terms). There is no bot in this image. Whether a script that takes
  pictures in your own test world counts as one is not clear.

## For whoever works on it

- `root/usr/local/bin` has the scripts: `hytale` (the commands), `hytale-session` (starts and stops), `hytale-launch` (gets the launcher), `hytale-packs`.
- `tests/smoke.sh IMAGE` starts the image without a graphics card and checks the password, the packs, the rights, and that the launcher shows its window.
  GitHub runs it before each new image. Nobody logs in there.
- The base image has a fixed version in the `Dockerfile`. Change that line to update it.

## Not official

This is a hobby project. It is not made, supported or approved by Hypixel Studios. Hytale is their trademark.
