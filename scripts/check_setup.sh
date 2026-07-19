#!/bin/bash
# run this inside wsl2 before blaming ros for anything.
# checks docker, checks the gpu, prints the ip isaac sim needs.

echo "== docker =="
if docker info > /dev/null 2>&1; then
  echo "ok, docker is up"
else
  echo "docker isn't running. start docker desktop (with wsl2 integration on) and try again."
  exit 1
fi

echo ""
echo "== gpu =="
if nvidia-smi > /dev/null 2>&1; then
  nvidia-smi --query-gpu=name,driver_version --format=csv,noheader
else
  echo "nvidia-smi failed. no gpu passthrough = no gazebo rendering worth watching."
  echo "check your windows nvidia driver — wsl2 picks it up from there, don't install one inside wsl."
  exit 1
fi

echo ""
echo "== wsl2 ip (point isaac sim's DDS at this) =="
ip addr show eth0 | grep 'inet ' | awk '{print $2}' | cut -d/ -f1

echo ""
echo "all good. go run docker compose up."
