{
  config,
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ../../system/system.nix
    ../meta.nix
    ../../extras/ssh.nix
    ../../extras/ai.nix
  ];

  config = {
    networking.hostName = "thinker"; # Define your hostname.
    res = "1920x1080";

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      backupFileExtension = "backup";
      users.synchronous.imports = [../../home/home.nix];
    };

    # Bootloader.
    # boot.loader.grub.enable = true;
    # boot.loader.grub.device = "/dev/nvme0n1";
    # boot.loader.grub.useOSProber = true;
    # services.logind.lidSwitchExternalPower = "ignore";

    boot.loader.systemd-boot.enable = true;
    boot.loader.efi.canTouchEfiVariables = true;
    boot.loader.grub.enable = false;
    boot.kernelModules = ["mt7921e"];

    ##
    ## local AI server (../../extras/ai.nix)
    ## framework desktop: ryzen ai max+ 395 (strix halo, radeon 8060s = gfx1151), 128GB unified memory
    ##
    ## BIOS: set the iGPU's dedicated VRAM / UMA frame buffer to the minimum (512MB). the GPU then
    ## takes memory dynamically through GTT, capped by ttm.pages_limit below.
    ## check after boot: `cat /sys/module/ttm/parameters/pages_limit`, `amdgpu_top`, `vulkaninfo --summary`
    ##

    boot.kernelParams = [
      # let the iGPU map up to 120GiB (counted in 4KiB pages); ~8GiB stays with the host
      "ttm.pages_limit=31457280"
      # ~5-15% faster prompt processing / memory bandwidth on strix halo; costs DMA isolation and the NPU
      "amd_iommu=off"
      # amdgpu kills any GPU job running longer than 2s by default, which long-context vulkan
      # prefill can hit ("device lost", ggml-org/llama.cpp#21724). costs slower recovery from real hangs
      "amdgpu.lockup_timeout=10000"
    ];

    assertions = [
      {
        assertion = lib.versionAtLeast config.boot.kernelPackages.kernel.version "6.18.4";
        message = "thinker (strix halo) needs linux >= 6.18.4 for working amdgpu KFD/ROCm";
      }
    ];

    ai = {
      enable = true;
      tailscaleAddress = "100.74.123.109";
      ollama.models = ["hf.co/sergiogmn/Qwen4-35B-A3B-Cyber-GGUF:Q6_K"];

      # chat models live in ollama and are managed from open webui:
      #   admin panel -> settings -> models -> "pull a model": an ollama.com name
      #   (gpt-oss:120b, gpt-oss:20b, qwen3-coder-next, ...) or any GGUF on hugging face as
      #   hf.co/<user>/<repo>:<quant>. progress shows there; delete from the same page.
      # ollama loads models on demand and unloads idle ones. the RAG embedding model is pulled
      # automatically.

      # default context for every model (each is capped at its own maximum). 262K is native for
      # qwen3.8 (flash-next and 27B) and what qwen ran its claude code benchmarks at; claude-local
      # then compacts around 229K instead of ~98K. memory is cheap on these hybrid models (~9GB of
      # context cache for the 27B at 262K); the cost is that resuming a session re-reads it all
      ollama.contextLength = 262144;

      # models `ollama pull` can't fetch (hugging face refuses split GGUFs) are imported here:
      # downloaded in the background after a switch, `ollama create`d, download deleted.
      # progress: `journalctl -fu ai-ollama-import`. importing needs ~190GB free for a moment.
      #
      # qwen3.8-flash-next: 125B MoE, 6B active per token (+51B n-gram embeddings), the strongest
      # model that fits here; unsloth's UD-IQ4_XS is 94GB in four shards. ollama's own library
      # build is a 120GB q4_K_M that doesn't fit. no MTP drafting for it in ollama yet (mainline
      # llama.cpp lacks the qwen4exp MTP graph: ggml-org/llama.cpp#27836).
      ollama.imports."qwen3.8-flash-next:ud-iq4_xs" = {
        files = [
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00002-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00003-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-IQ4_XS/Qwen3.8-Flash-Next-UD-IQ4_XS-00004-of-00004.gguf"
        ];
        # renderer/parser/sampling copied from ollama's official qwen3.8-flash-next config + params
        renderer = "qwen3.8";
        parser = "qwen3.5";
        parameters = {
          temperature = 1;
          top_p = 0.95;
          top_k = 20;
          min_p = 0;
          presence_penalty = 0;
          repeat_penalty = 1;
          # bigger prompt-processing batches (ollama's default is 512): ~20-40% faster prefill on
          # MoE models in strix halo / RDNA tests, where 1024 beat 2048 for an A3B model
          num_batch = 1024;
        };
      };

      llms."qwen3.8-flash-next" = {
        files = [
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00002-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00003-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00004-of-00004.gguf"
          "https://huggingface.co/unsloth/Qwen3.8-Flash-Next-GGUF/resolve/main/MTP/mtp-Qwen3.8-Flash-Next-Q8_0.gguf"
        ];
        model = "Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf";
        draft = "mtp-Qwen3.8-Flash-Next-Q8_0.gguf";
        args = ["-c" "262144" "-np" "1" "-ngl" "999" "-fa" "on" "-ctk" "q8_0" "-ctv" "q8_0" "-b" "2048" "-ub" "1024" "--jinja" "--no-webui" "--spec-type" "draft-mtp" "--spec-draft-n-max" "3" "--spec-draft-p-min" "0.75" "--temp" "1.0" "--top-p" "0.95" "--top-k" "20" "--min-p" "0"];
      };

      # stable-diffusion.cpp behind llama-swap, wired into open webui's image button
      images.default = "z-image-turbo";
      images.models."z-image-turbo" = {
        files = {
          diffusion-model = "https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/diffusion_models/z_image_turbo_bf16.safetensors";
          vae = "https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/vae/ae.safetensors";
          llm = "https://huggingface.co/Comfy-Org/z_image_turbo/resolve/main/split_files/text_encoders/qwen_3_4b.safetensors";
        };
        # request defaults; open webui only sends prompt + size. seed -1 = random per image
        args = ["--cfg-scale" "1.0" "--steps" "8" "--diffusion-fa" "--seed" "-1" "-W" "1024" "-H" "1024"];
      };

      # sandboxed coding agents: `ssh -p 2222 coder@100.74.123.109`, then
      #   opencode       every model ollama has (pull more in open webui); /models to switch
      #   claude-local   claude code on `model` below (or CLAUDE_LOCAL_MODEL=...), no permission prompts
      #                  (unsupported by anthropic, best effort)
      #   claude         claude code on your anthropic account
      #   aider / codex --oss -m <model>
      # no sudo inside; `nix shell nixpkgs#foo` for tools.
      coding = {
        enable = true;
        model = "qwen3.8-flash-next:ud-iq4_xs"; # imported above
      };

      # node-based image/video workflows (kyuz0's ROCm container, ~20GB image). put weights in
      # /var/lib/ai-models/comfyui/<kind>/; UI at http://100.74.123.109:8188
      comfyui.enable = false;

      # https://thinker.<tailnet>.ts.net (needed for voice input); enable HTTPS in the tailnet admin first
      tailscaleServe = false;
    };
  };
}
