# Sourced by the host launchers. Call stop_weston on exit, including startup errors.
WESTON_PID=
stop_weston() {
  if [[ -n $WESTON_PID ]]; then
    kill "$WESTON_PID" 2>/dev/null || true
    wait "$WESTON_PID" 2>/dev/null || true
  fi
}

prepare_graphics() {
  local gpu=$1 headless=$2 node socket name i
  GRAPHICS_ARGS=()
  [[ -d /etc/fonts ]] && GRAPHICS_ARGS+=(-v /etc/fonts:/etc/fonts:ro)
  if [[ $gpu == 1 ]]; then
    node=${CLAUDE_DOCKER_RENDER_NODE:-/dev/dri/renderD128}
    if [[ ! $node =~ ^/dev/dri/renderD[0-9]+$ || ! -c $node ]]; then
      echo "Expected a DRM render node, got $node" >&2
      exit 1
    fi
    GRAPHICS_ARGS+=(
      "--device=$node:$node:rw" --shm-size=256m
      -e "DOCKER_GPU_DEVICE=$node"
      -v "$SCRIPT_DIR/docker-gui:$HOME/.local/bin/docker-gui:ro"
    )
  fi
  if [[ $headless == 1 ]]; then return; fi

  socket=${WAYLAND_DISPLAY:-}
  if [[ -n $socket && $socket != /* && -n ${XDG_RUNTIME_DIR:-} ]]; then
    socket=$XDG_RUNTIME_DIR/$socket
  fi
  if [[ $socket != /* || ! -S $socket ]]; then
    echo "Run this from a terminal on the host Wayland desktop." >&2
    exit 1
  fi

  # In rootless Docker, group 0 maps to the host user's primary group.
  # Always nest GPU sessions. A display-only client can also use a group-writable socket.
  # Only this temporary socket gets group write access.
  if [[ $gpu == 1 || $(stat -Lc '%g:%A' "$socket") != "$(id -g)":?????w* ]]; then
    if ! command -v weston >/dev/null; then
      echo "Install weston on the host for a private Wayland window." >&2
      exit 1
    fi
    name=claude-docker-$$
    socket=${XDG_RUNTIME_DIR:?}/$name
    echo "Using a nested Weston window for the container user." >&2
    (umask 007; exec weston --backend=wayland --socket="$name" --no-config \
      --idle-time=0 --width=1280 --height=800 --log=/dev/null) &
    WESTON_PID=$!
    for ((i=0; i<100; i++)); do
      [[ -S $socket ]] && break
      kill -0 "$WESTON_PID" 2>/dev/null || break
      sleep 0.05
    done
    if [[ ! -S $socket ]]; then
      echo "Weston could not open a window on your desktop." >&2
      exit 1
    fi
  fi

  GRAPHICS_ARGS+=(--mount "type=bind,src=$socket,dst=/tmp/wayland-0,readonly")
  if [[ $gpu == 1 ]]; then
    GRAPHICS_ARGS+=(-e DOCKER_GUI_WAYLAND=/tmp/wayland-0)
  else
    GRAPHICS_ARGS+=(-e WAYLAND_DISPLAY=/tmp/wayland-0 -e XDG_SESSION_TYPE=wayland -e QT_QPA_PLATFORM=wayland)
  fi
}
