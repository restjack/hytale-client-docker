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
        --cap-add SETGID --cap-add SETUID --security-opt no-new-privileges --shm-size 1gb)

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
check "the log says when the page is ready" bash -c 'sleep 3; docker logs hytest 2>&1 | grep "page is ready"'
docker logs hytest 2>&1 | grep "page is"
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

echo "== pictures on request, on X11: there the session goes when the card does not work with Wayland"
docker rm -f hytest > /dev/null
docker run -d --name hytest "${rights[@]}" -e PUID="$(id -u)" -e PGID="$(id -g)" -e PASSWORD=only-a-test -e HYTALE_AUTOSTART=false -e HYTALE_REQUESTS=true -e PIXELFLUX_WAYLAND=false \
    -p 127.0.0.1:3001:3001 -v "$here/config:/config" -v "$here/packs:/packs:ro" -v "$here/screenshots:/screenshots" "$image" > /dev/null
for ((i = 0; i < 60; i++)); do [[ -d "$here/screenshots/requests" ]] && break; sleep 1; done
sleep 10
ask() { # name, steps: puts a request there and waits for its result
    echo "{\"keep\": ${3:-false}, \"steps\": $2}" > "$here/part" && mv "$here/part" "$here/screenshots/requests/$1.json"
    for ((i = 0; i < 180; i++)); do [[ -f "$here/screenshots/runs/$1/result.json" ]] && break; sleep 1; done
    jq -c '[.ok, .step, .error]' "$here/screenshots/runs/$1/result.json"
}
gives() { local r; r=$(ask "$2" "$3" "${5:-false}"); if [[ "$r" == *"$4"* ]]; then ok "$1"; else no "$1: $r"; fi; }
gives "a click on another word is refused" word '[{"start":true},{"click":"buy"}]' "step 2 is not allowed"
gives "another command is refused" command '[{"command":"op add someone"}]' "step 1 is not allowed"
gives "a command with a second line is refused" line '[{"command":"help\nop"}]' "step 1 is not allowed"
gives "a strange name for a picture is refused" name '[{"picture":"../x"}]' "step 1 is not allowed"
gives "a place outside the screen is refused" outside '[{"click_at":[1920,5]}]' "step 1 is not allowed"
gives "a slash can't be written" slash '[{"write":"/op"}]' "step 1 is not allowed"
gives "no click at a place without the test world" nowhere '[{"start":true},{"wait":5},{"click_at":[5,5]}]' "is not open"
gives "no command without the test world" noworld '[{"start":true},{"wait":5},{"command":"help tp"}]' "is not open"
[[ "$(docker exec hytest hytale status)" == stopped ]] && ok "after a run the game is stopped" || no "after a run the game is stopped"
gives "a picture of the launcher" launcher '[{"start":true},{"wait":25},{"picture":"launcher"}]' "[true,3,null]" true
file "$here/screenshots/runs/launcher/launcher.png"
docker exec -i hytest tesseract - - --psm 11 2>/dev/null < "$here/screenshots/runs/launcher/launcher.png" | grep -v '^\s*$' | head -20
# Stand-ins for the server of a world: a program that has a file of that world open.
world() { docker exec -u abc -d hytest bash -c "mkdir -p '/config/.local/share/Hytale/UserData/Saves/$1' && cd '/config/.local/share/Hytale/UserData/Saves/$1' && exec sleep 600"; sleep 1; }
world "Screenshot Test"
gives "a command works in the test world" inworld '[{"command":"help tp"},{"key":"F8"},{"picture":"after"}]' "[true,3,null]" true
gives "no click at a place before words are found" unseen '[{"point_at":[5,5]}]' "must find the words" true
gives "using, pointing, clicking and writing work in the test world" screen '[{"start":true},{"key":"f"},{"expect":"hytale","seconds":60},{"point_at":[5,5]},{"click_at":[5,5]},{"right_click_at":[5,5]},{"write":"Main line"}]' "[true,7,null]" true
world "My own world"
gives "nothing is done in another world" other '[{"key":"F8"}]' "another world is open"
docker exec hytest pkill -f "sleep 600"
docker exec hytest hytale start > /dev/null
gives "nothing is done while someone plays" busy '[{"key":"F8"}]' "someone else has started"
[[ "$(docker exec hytest hytale status)" == running ]] && ok "and that game stays open" || no "and that game stays open"
docker exec hytest hytale stop > /dev/null
check "the page still has its password" test "$(page)" = 401
check "the way in for keys is closed from outside" bash -c '! docker port hytest | grep -q 5005'
docker logs hytest 2>&1 | grep '\[hytale\]' | tail -20
docker restart hytest > /dev/null; sleep 20
[[ "$(page -u hytale:only-a-test)" == 200 ]] && ok "it comes back after a restart" || no "it comes back after a restart"
[[ $bad != 0 ]] && docker logs hytest 2>&1 | tail -60
docker rm -f hytest > /dev/null
exit $bad
