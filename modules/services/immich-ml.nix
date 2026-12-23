# Immich machine-learning worker only, as the upstream OpenVINO container on
# kayda's Intel iGPU (UHD Graphics 630).
#
# The server, postgres and redis stay on the Proxmox docker stack
# (jagadam97/Donnager, others/immich.yml). Only the ML worker runs here: it is
# stateless - no database, no redis, no access to the media library - and the
# server reaches it over plain HTTP via IMMICH_MACHINE_LEARNING_URL.
#
# The LXC side needs, in others/immich.yml:
#   - the immich_machine_learning service block deleted
#   - IMMICH_MACHINE_LEARNING_URL=http://192.168.4.200:3003 on immich_server
#
# Why a container and not services.immich.machine-learning from nixpkgs:
#   Immich requires the ML worker to run the same version as the server. The
#   server comes from the upstream docker images and moves ahead of nixpkgs
#   (server 4.0.0 vs nixpkgs immich-machine-learning 3.4.3 when this was
#   written), so the native module drifts out of step with it.
#
# Why the iGPU and not the GTX 1050:
#   The -cuda image was tried first. Immich v4.0.0 gives the CUDA provider no
#   gpu_mem_limit and ONNX Runtime's arena keeps its peak, so the ML process
#   filled the card's 4 GB on its own and face detection and CLIP failed with
#   BFCArena / CUBLAS allocation errors, even with batch size 1 and a 60 s
#   model TTL. The UHD 630 has no VRAM of its own - it allocates from system
#   RAM (~31 GB here) - so there is no such wall, and the 1050 is left to
#   jellyfin's NVENC transcodes.
#
# OCR is switched off in Immich's admin settings: OpenVINO could not compile
# the PP-OCRv5 recognition model ("Model wasn't fully converted", seen with
# the nixpkgs build). Check the logs before turning it back on.
#
# Bump the image tag together with the server's IMMICH_VERSION.
{
  config,
  pkgs,
  lib,
  ...
}:

let
  immichVersion = "v4.0.0";
  cacheDir = "/var/cache/immich-ml";
in
{
  # Not used by this container any more; kept so other containers on kayda can
  # be given the 1050 via CDI (nvidia.com/gpu=all).
  hardware.nvidia-container-toolkit.enable = true;

  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";
    containers.immich-ml = {
      image = "ghcr.io/immich-app/immich-machine-learning:${immichVersion}-openvino";
      # Bound to the static LAN address rather than all interfaces: the ML
      # endpoint has no authentication and this host runs with
      # networking.firewall.enable = false, so 0.0.0.0 would expose inference
      # to anything that can route here, wireguard included.
      ports = [ "192.168.4.200:3003:3003" ];
      # Downloaded models and OpenVINO's compiled-model cache; survives
      # container recreation and image bumps.
      volumes = [ "${cacheDir}:/cache" ];
      environment = {
        # Unload a model after 60 s idle (default 300), handing its memory
        # back between bursts of uploads.
        MACHINE_LEARNING_MODEL_TTL = "60";
        # One face / text region per batch (upstream defaults 4 / 6). Set while
        # fighting the 1050's 4 GB; kept because it bounds peak memory per
        # request at a small cost on crowded or text-heavy photos.
        # ("__" maps to the nested max_batch_size setting.)
        MACHINE_LEARNING_MAX_BATCH_SIZE__FACIAL_RECOGNITION = "1";
        MACHINE_LEARNING_MAX_BATCH_SIZE__OCR = "1";
      };
      # Intel render node for OpenVINO's GPU plugin. Left at the default of 1
      # worker on purpose: each one loads its own copy of the models and this
      # host has swapDevices = [ ].
      extraOptions = [ "--device=/dev/dri" ];
    };
  };

  systemd.tmpfiles.rules = [ "d ${cacheDir} 0755 root root -" ];
}
