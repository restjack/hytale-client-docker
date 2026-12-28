#!/bin/bash
# Starts the image without a graphics card and without a login, and checks what can be checked that way.
# Use: tests/smoke.sh IMAGE
set -uo pipefail
image=$1
here=$(mktemp -d)
bad=0
ok() { echo "ok    $1"; }
no() { echo "WRONG $1"; bad=1; }
check() { if "${@:2}" > /dev/null 2>&1; then ok "$1"; else no "$1"; fi; }

# The same rights as in the guide and in the template for Unraid.
rights=(--cap-drop ALL --cap-add CHOWN --cap-add DAC_OVERRIDE --cap-add FOWNER --cap-add KILL
        --cap-add MKNOD --cap-add SETGID --cap-add SETUID --security-opt no-new-privileges --shm-size 1gb)

echo "== without a password"
timeout 90 docker run --rm --name nopass "${rights[@]}" "$image" > "$here/nopass.log" 2>&1
code=$?
if [[ $code != 0 && $code != 124 ]] && grep -q "set PASSWORD first" "$here/nopass.log"; then ok "it does not start (code $code)"; else no "it does not start (code $code)"; tail -20 "$here/nopass.log"; fi
docker rm -f nopass > /dev/null 2>&1

echo "== with a password, without autostart"
mkdir -p "$here"/{config,packs/Test.Pack,screenshots}
echo '{"Group":"Test","Name":"Pack","Version":"1.0.0"}' > "$here/packs/Test.Pack/manifest.json"
docker run -d --name hytest "${rights[@]}" -e PUID="$(id -u)" -e PGID="$(id -g)" -e PASSWORD=only-a-test -e HYTALE_AUTOSTART=false \
    -p 127.0.0.1:3001:3001 -v "$here/config:/config" -v "$here/packs:/packs:ro" -v "$here/screenshots:/screenshots" "$image" > /dev/null
page() { curl -sk -o /dev/null -w '%{http_code}' "$@" https://127.0.0.1:3001/; }
for ((i = 0; i < 60; i++)); do [[ "$(page)" != 000 ]] && break; sleep 1; done
[[ "$(page)" == 401 ]] && ok "the page asks for a password" || no "the page asks for a password ($(page))"
[[ "$(page -u hytale:wrong)" == 401 ]] && ok "a wrong password is refused" || no "a wrong password is refused"
[[ "$(page -u hytale:only-a-test)" == 200 ]] && ok "the right password works" || no "the right password works ($(page -u hytale:only-a-test))"
sleep 10
[[ "$(docker exec hytest hytale status)" == stopped ]] && ok "the game is not started by itself" || no "the game is not started by itself"
check "no Hytale files in the image" docker run --rm --entrypoint bash "$image" -c '! find / -xdev -iname "*hytale-launcher*" | grep -q .'
check "sudo is off" docker exec -u abc hytest bash -c '! sudo -n true'
check "packs are copied" docker exec hytest bash -c 'hytale packs && test -f /config/.local/share/Hytale/UserData/Mods/Test.Pack/manifest.json'
check "packs are read only" docker exec hytest bash -c '! touch /packs/x'
check "screenshots can be saved" docker exec -u abc hytest bash -c 'touch /config/Pictures/x && rm /screenshots/x'

echo "== the launcher, up to its window; nobody logs in"
docker exec hytest hytale start
for ((i = 0; i < 90; i++)); do docker exec hytest hytale log 2>/dev/null | grep -q 'starting the launcher\|STOP' && break; sleep 1; done
sleep 25
docker exec hytest hytale log
[[ "$(docker exec hytest hytale status)" == running ]] && ok "the launcher runs without Flatpak and without more rights" || no "the launcher runs without Flatpak and without more rights"
check "no missing libraries" docker exec hytest bash -c '! ldd /config/.local/share/Hytale/hytale-launcher | grep "not found"'
check "its window is made by webkit" docker exec hytest pgrep -f WebKitWebProcess
docker exec hytest ps -eo user:12,rss,comm --sort=-rss | head -12
# The login opens in a browser inside the container, with the same settings as the launcher has.
docker exec -u abc hytest bash -c 'while IFS= read -r -d "" v; do export "$v"; done < /proc/$(pgrep -x hytale-launcher)/environ; xdg-open https://hytale.com > /tmp/open.log 2>&1 &'
sleep 15
check "a link opens in the browser for the login" docker exec hytest pgrep -f firefox-esr
docker exec hytest hytale stop
check "after stop nothing of it runs" docker exec hytest bash -c '! ps -eo comm | grep -iE "^(hytale-launch|WebKit|firefox)"'
docker restart hytest > /dev/null; sleep 20
[[ "$(page -u hytale:only-a-test)" == 200 ]] && ok "it comes back after a restart" || no "it comes back after a restart"
[[ $bad != 0 ]] && docker logs hytest 2>&1 | tail -60
docker rm -f hytest > /dev/null
exit $bad
