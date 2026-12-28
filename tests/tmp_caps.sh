all=(CHOWN DAC_OVERRIDE FOWNER KILL MKNOD SETGID SETUID)
for off in none "${all[@]}"; do
  a=(); for c in "${all[@]}"; do [ $c = $off ] || a+=(--cap-add $c); done
  d=$(mktemp -d); docker run -d --name c1 --cap-drop ALL "${a[@]}" --security-opt no-new-privileges -e PUID=99 -e PGID=100 -e PASSWORD=x -e HYTALE_AUTOSTART=false -p 127.0.0.1:3002:3001 -v $d/c:/config -v $d/s:/screenshots test-image >/dev/null; sleep 25
  echo "without $off: page $(curl -sk -u hytale:x -o /dev/null -w '%{http_code}' https://127.0.0.1:3002/) $(docker exec c1 hytale status) js=$(docker exec c1 sh -c 'ls /dev/input 2>/dev/null | wc -l') owner=$(docker exec c1 stat -c %u /screenshots)"
  docker logs c1 2>&1 | grep -iE 'not permitted|denied|fatal|unable|WARNING' | sort | uniq -c | head -8
  t0=$(date +%s); docker stop -t 30 c1 >/dev/null; echo "  stop took $(( $(date +%s)-t0 ))s"; docker rm -f c1 >/dev/null
done
