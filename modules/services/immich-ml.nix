# Immich machine-learning worker only, as the upstream CUDA container.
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
#   - Immich requires the ML worker to run the same version as the server.
#     The server comes from the upstream docker images and moves ahead of
#     nixpkgs (server 4.0.0 vs nixpkgs immich-machine-learning 3.4.3 when this
#     was written), so the native module drifts out of step with it.
#   - nixpkgs' onnxruntime is now built with openvinoSupport, so the native
#     worker silently switched to OpenVINO on the CPU, and OpenVINO cannot
#     compile the PP-OCRv5 recognition model: every OCR job failed with
#     "Model wasn't fully converted" (Concat/Conv shape inference).
#   - The -cuda image runs ONNX Runtime on CUDA, so the GTX 1050 Ti
#     (compute 6.1, legacy_580 driver from modules/nvidia) finally does the
#     inference instead of sitting idle.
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
  # Exposes the GPU to containers via CDI (nvidia.com/gpu=all).
  hardware.nvidia-container-toolkit.enable = true;

  virtualisation.podman.enable = true;

  virtualisation.oci-containers = {
    backend = "podman";
    containers.immich-ml = {
      image = "ghcr.io/immich-app/immich-machine-learning:${immichVersion}-cuda";
      # Bound to the static LAN address rather than all interfaces: the ML
      # endpoint has no authentication and this host runs with
      # networking.firewall.enable = false, so 0.0.0.0 would expose inference
      # to anything that can route here, wireguard included.
      ports = [ "192.168.4.200:3003:3003" ];
      # Downloaded models; survives container recreation and image bumps.
      volumes = [ "${cacheDir}:/cache" ];
      environment = {
        # The GPU has 4 GB shared with jellyfin's NVENC transcodes, and each
        # model's ONNX Runtime CUDA arena only grows. Unloading idle models
        # after 60 s (default 300) hands their VRAM back sooner, so CLIP, face
        # detection and OCR are less often all resident at once.
        MACHINE_LEARNING_MODEL_TTL = "60";
        # The CUDA provider is given no gpu_mem_limit and its arena keeps its
        # peak, so batch size sets how big each model's arena grows. Upstream
        # defaults are 4 faces / 6 text regions per batch; one at a time keeps
        # the peak low at a small cost on crowded or text-heavy photos.
        # ("__" maps to the nested max_batch_size setting.)
        MACHINE_LEARNING_MAX_BATCH_SIZE__FACIAL_RECOGNITION = "1";
        MACHINE_LEARNING_MAX_BATCH_SIZE__OCR = "1";
      };
      # Left at the default of 1 worker on purpose: each one loads its own
      # copy of the models, the 1050 Ti has 4 GB of VRAM, and this host has
      # swapDevices = [ ].
      extraOptions = [ "--device=nvidia.com/gpu=all" ];
    };
  };

  systemd.tmpfiles.rules = [ "d ${cacheDir} 0755 root root -" ];
}
