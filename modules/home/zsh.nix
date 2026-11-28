{...}: {
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    shellAliases = {
      ll = "ls -l";
      # `update` picks the host by hostname; the other two force a host.
      update = "sudo nixos-rebuild switch --flake ~/dotfiles";
      update-bemeritus = "sudo nixos-rebuild switch --flake ~/dotfiles#bemeritus";
      update-laptop = "sudo nixos-rebuild switch --flake ~/dotfiles#laptop";
      zed = "zeditor .";
    };
  };
}
