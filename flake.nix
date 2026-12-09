{
  description = "Portable desktop environment and wrapped packages";

  outputs = {
    self,
    nixpkgs,
    nixpkgs-master,
    nix-wrapper-modules,
    ...
  } @ inputs: let
    systems = ["x86_64-linux" "aarch64-linux"];
    overlay = import ./overlay.nix {inherit inputs;};
    mkFirefox = {
      pkgs,
      sitePolicies ? [],
    }:
      import ./modules/firefox.nix {inherit pkgs sitePolicies;};
    forAllSystems = f:
      nixpkgs.lib.genAttrs systems (system:
        f {
          inherit system;
          pkgs =
            (import nixpkgs {
              inherit system;
              config.allowUnfree = true;
            }).extend
            overlay;
        });
  in {
    packages = forAllSystems (
      {
        system,
        pkgs,
      }: let
        callModule = name:
          import (./modules + "/${name}.nix") {
            inherit pkgs inputs self;
            lib = nixpkgs.lib;
          };
        env = import ./env {inherit pkgs inputs self;};
        shell = import ./env {inherit pkgs inputs self;};
      in {
        opencode = callModule "opencode";
        atuin = callModule "atuin";
        btop = callModule "btop";
        starship = callModule "starship";
        tmux = callModule "tmux";
        bat = callModule "bat";
        eza = callModule "eza";
        chromium = callModule "chromium";
        foot = callModule "foot";
        fuzzel = callModule "fuzzel";
        zed = callModule "zed";
        niri = callModule "niri";
        firefox = mkFirefox {inherit pkgs;};
        tg-web = callModule "tg-web";
        noctalia = import ./noctalia {inherit pkgs inputs;};
        desktop = import ./desktop {inherit pkgs inputs self;};
        nixos-anywhere = callModule "nixos-anywhere";
        env = env;
        shell = shell;
        denv = env;
      }
    );

    checks = forAllSystems ({
      system,
      pkgs,
    }: {
      env = self.packages.${system}.env;
      desktop = self.packages.${system}.desktop;
      opencode = self.packages.${system}.opencode;
      tg-web = self.packages.${system}.tg-web;
    });

    formatter = forAllSystems ({pkgs, ...}: pkgs.alejandra);

    overlays.default = overlay;

    nixosModules = {
      default = {
        config,
        lib,
        pkgs,
        ...
      }: {
        options.wrapps.firefox.sitePolicies = lib.mkOption {
          type = lib.types.listOf lib.types.attrs;
          default = [];
          description = ''
            Правила Firefox SitePolicies (Policies.Container). Порядок важен:
            первое совпадение выигрывает. В публичном репозитории пусто; хостовые
            домены задаются в infra.
          '';
        };

        config = {
          environment.systemPackages =
            (with pkgs; [
              gvfs
              udisks
              xdg-desktop-portal-gtk
            ])
            ++ [
              self.packages.${pkgs.stdenv.hostPlatform.system}.env
              self.packages.${pkgs.stdenv.hostPlatform.system}.desktop
              (import ./modules/firefox.nix {
                inherit pkgs;
                inherit (config.wrapps.firefox) sitePolicies;
              })
              self.packages.${pkgs.stdenv.hostPlatform.system}.foot
            ];

          environment.sessionVariables.GIO_EXTRA_MODULES = lib.mkDefault "${pkgs.gvfs}/lib/gio/modules";
        };
      };

      desktop = {
        pkgs,
        ...
      }: {
        imports = [self.nixosModules.default];

        environment.systemPackages = [
          self.packages.${pkgs.stdenv.hostPlatform.system}.tg-web
          pkgs.pcmanfm
          pkgs.engrampa
          self.packages.${pkgs.stdenv.hostPlatform.system}.chromium
          (pkgs.makeDesktopItem {
            name = "telegram-web";
            desktopName = "Telegram Web";
            exec = "${self.packages.${pkgs.stdenv.hostPlatform.system}.chromium}/bin/chromium --app=https://web.telegram.org/a/";
            categories = ["Network" "Chat"];
            terminal = false;
          })
          (pkgs.makeDesktopItem {
            name = "max-web";
            desktopName = "MAX Web";
            exec = "${self.packages.${pkgs.stdenv.hostPlatform.system}.chromium}/bin/chromium --app=https://web.max.ru/";
            categories = ["Network" "Chat"];
            terminal = false;
          })
        ];
        xdg.mime.defaultApplications = {
          "x-scheme-handler/tg" = "tg-web.desktop";
          "inode/directory" = "pcmanfm.desktop";
          # Browser by default is Firefox, not the alphabetically-first
          # chromium-browser.desktop from mimeinfo.cache.
          "x-scheme-handler/http" = "firefox.desktop";
          "x-scheme-handler/https" = "firefox.desktop";
          "x-scheme-handler/ftp" = "firefox.desktop";
          "text/html" = "firefox.desktop";
          "application/xhtml+xml" = "firefox.desktop";
        };

        services.greetd = {
          enable = true;
          settings.default_session = {
            user = "greeter";
            command = "${pkgs.tuigreet}/bin/tuigreet --time --asterisks --remember --cmd 'dbus-run-session ${self.packages.${pkgs.stdenv.hostPlatform.system}.desktop}/bin/desktop'";
          };
        };
      };
    };
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-master.url = "github:NixOS/nixpkgs/master";
    nix-wrapper-modules = {
      url = "github:nix-community/nix-wrapper-modules";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };
}
