{ config, lib, pkgs, ... }:

let
  shellAliases = {
    fv = ''fzf --bind "enter:execute(nvim {})"'';
    gci = "git commit";
    gco = "git checkout";
    gl = "git pull --all --prune";
    gp = "git push";
    gst = "git status";
    lzd = "lazydocker";
    lzg = "lazygit";
    oc = "opencode";
    # v = "nvim";
    # vv = "nvim '+colorscheme dracula'";
    # vl = "nvim '+colorscheme vscode' '+set background=light'";
    tma = "tmux attach -t ";
    tml = "tmux ls";
    tmk = "tmux kill-server";
    llms = "llama-server -c 131072 -ngl 99 --reasoning-budget 32768";
  };

  # ~/.zshrc is deliberately kept as an ordinary file that home-manager does
  # not manage, so changes made outside this dotfiles logic (e.g. a tool
  # appending a PATH line) survive switches. The activation step below
  # creates it when missing and otherwise only ensures it sources:
  #   - ~/.zshrc.hm    : home-manager generated config (programs.zsh
  #                      initContent), refreshed on every switch
  #   - ~/.zshrc.local : symlink to home/dotfiles/.zshrc from this repo
  zshrcWrapper = pkgs.writeText "zshrc" ''
    # ~/.zshrc -- ordinary file on purpose; do not turn into a symlink.
    # The real configuration is sourced from the files below.
    [[ -f "$HOME/.zshrc.hm" ]] && source "$HOME/.zshrc.hm"
    [[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
  '';

  # The content home-manager would have placed in ~/.zshrc: the zsh module
  # assigns home.file."<homeDirectory>/.zshrc".text = cfg.initContent.
  hmZshrc = pkgs.writeText "zshrc.hm" config.programs.zsh.initContent;
in {
  programs.keychain = {
    enable = true;
    keys = [ "id_ed25519" ];
    enableZshIntegration = true;
  };

  programs.zsh = {
    inherit shellAliases;
    enable = true;
    envExtra = ''
      if [ -d "/Applications/1Password.app/Contents/MacOS" ]; then
        export PATH="$PATH:/Applications/1Password.app/Contents/MacOS"
      fi

      if [ -d "/opt/1Password" ]; then
        export PATH="$PATH:/opt/1Password"
      fi

      if [ -d "$HOME/.local/bin" ]; then
        export PATH="$PATH:$HOME/.local/bin"
      fi

      if [ -d "$HOME/.opencode/bin" ]; then
        export PATH="$PATH:$HOME/.opencode/bin"
      fi

      if [ -d "$HOME/.pi/agent/bin" ]; then
        export PATH="$PATH:$HOME/.pi/agent/bin"
      fi

      if [ -f /etc/arch-release ]; then
        path=(/usr/local/bin /usr/bin /bin $path)
      fi
    '';
    autosuggestion.enable = true;
    enableCompletion = true;
    history = {
      extended = true;
      share = true;
      ignoreDups = false;
      ignoreSpace = true;
      expireDuplicatesFirst = true;
    };

    oh-my-zsh = {
      enable = true;
      plugins =
        [ "fzf" "git" "git-extras" "kube-ps1" "man" "sudo" "systemd" ];
      # ref: https://github.com/ohmyzsh/ohmyzsh/wiki/Themes
      theme = "kuznero";
      custom = "$HOME/.local/share/zsh-custom";
    };

    # ref: https://nix-community.github.io/home-manager/options.xhtml#opt-programs.zsh.initContent
    initContent = lib.mkOrder 1500 ''
      command -v brew >/dev/null 2>&1 && {
        FPATH="$(brew --prefix)/share/zsh/site-functions:$FPATH"
      }
      if [ -e ${config.home.homeDirectory}/.nix-profile/etc/profile.d/nix.sh ]; then
        source ${config.home.homeDirectory}/.nix-profile/etc/profile.d/nix.sh;
      fi
      if [ -f /etc/arch-release ]; then
        path=(/usr/local/bin /usr/bin /bin $path)
      fi
      ${lib.fileContents ./dotfiles/zsh-functions.zsh}
    '';
  };

  # Repo-managed zshrc fragment, materialized as a symlink.
  home.file.".zshrc.local".source = ./dotfiles/.zshrc;

  # Take ~/.zshrc out of home-manager's management entirely: the zsh module
  # would otherwise symlink it into the read-only Nix store on every switch.
  # The activation below owns it from here on. The key must match the one
  # the zsh module uses ("<homeDirectory>/.zshrc") for the merge to apply.
  home.file."${config.home.homeDirectory}/.zshrc".enable = false;

  # Keep ~/.zshrc.hm in sync and make sure ~/.zshrc exists as an ordinary
  # file that sources it and ~/.zshrc.local. An existing ~/.zshrc is never
  # overwritten: its content is preserved and the source lines are only
  # prepended when missing.
  home.activation.zshrcEnsure = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    dest="$HOME/.zshrc"

    # Refresh the home-manager generated fragment.
    run rm -f "$HOME/.zshrc.hm"
    run cp "${hmZshrc}" "$HOME/.zshrc.hm"
    run chmod 0644 "$HOME/.zshrc.hm"

    if [ -L "$dest" ] || [ ! -e "$dest" ]; then
      # Missing, or a leftover symlink: install the wrapper.
      run rm -f "$dest"
      run cp "${zshrcWrapper}" "$dest"
      run chmod 0644 "$dest"
    elif ! grep -qF 'source "$HOME/.zshrc.hm"' "$dest"; then
      # Ordinary file maintained outside this dotfiles logic: keep its
      # content intact and only add the source lines when missing.
      tmp="$(mktemp)"
      cat "${zshrcWrapper}" "$dest" > "$tmp"
      run cp "$tmp" "$dest"
      run rm -f "$tmp"
      run chmod 0644 "$dest"
    fi
  '';
}
