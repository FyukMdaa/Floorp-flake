# Floorp Flake

An independently maintained Nix flake for Floorp, with an overlay and optional declarative Natsumi integration through Home Manager. Floorp is packaged independently of nixpkgs' removed Floorp package, using its Firefox wrapper utilities. For the official distribution, see [Floorp-Nix](https://github.com/Floorp-Projects/Floorp-Nix).

It also ships an optional home-manager module for integrating [Natsumi Browser](https://github.com/greeeen-dev/natsumi-browser), a userChrome skin, with support for JS-powered features via fx-autoconfig.

## Features

- **Latest Floorp releases** - Hourly update checks with pre-publication CI
- **Multi-architecture support** - x86_64-linux, aarch64-linux, x86_64-darwin, aarch64-darwin (currently CI-tested on x86_64-linux only; other targets are unverified)
- **Natsumi Browser integration** - Optional home-manager module for userChrome theming
- **fx-autoconfig support** - Unlock Natsumi's advanced features (Miniplayer, custom themes, Single Toolbar, etc.)

## Quick Start

```sh
nix run github:FyukMdaa/Floorp-flake
```

For existing Home Manager installations, retain your original `home.stateVersion`.

### NixOS (with overlay)

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    floorp.url = "github:FyukMdaa/Floorp-flake";
  };

  outputs = { self, nixpkgs, floorp, ... }: {
    nixosConfigurations.yourhostname = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ({ pkgs, ... }: {
          nixpkgs.overlays = [ floorp.overlays.default ];
          environment.systemPackages = [ pkgs.floorp-bin ];
        })
      ];
    };
  };
}
```

### Home-manager (with overlay)

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    floorp.url = "github:FyukMdaa/Floorp-flake";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { nixpkgs, floorp, home-manager, ... }: {
    homeConfigurations."yourusername" = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        { home.username = "yourusername"; home.homeDirectory = "/home/yourusername"; home.stateVersion = "26.05"; }
        ({ pkgs, ... }: {
          nixpkgs.overlays = [ floorp.overlays.default ];
          home.packages = [ pkgs.floorp-bin ];
        })
      ];
    };
  };
}
```

### Direct package reference (without overlay)

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    floorp.url = "github:FyukMdaa/Floorp-flake";
  };

  outputs = { self, nixpkgs, floorp, ... }: {
    nixosConfigurations.yourhostname = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        {
          environment.systemPackages = [ floorp.packages.x86_64-linux.default ];
        }
      ];
    };
  };
}
```

## Natsumi Browser

This flake includes a home-manager module for installing Natsumi Browser and optionally enabling its JS-powered features via fx-autoconfig.

### Basic Setup (theme only)

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    floorp.url = "github:FyukMdaa/Floorp-flake";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { nixpkgs, floorp, home-manager, ... }: {
    homeConfigurations."yourusername" = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;

      modules = [
        { home.username = "yourusername"; home.homeDirectory = "/home/yourusername"; home.stateVersion = "26.05"; }
        floorp.homeModules.floorp
        {
          nixpkgs.overlays = [ floorp.overlays.default ];

          programs.floorp-bin = {
            enable = true;
            natsumi = {
              enable = true;
              profiles = [ "abcd1234.default-release" ];
            };
          };
        }
      ];
    };
  };
}
```

### Advanced Setup (with fx-autoconfig)

```nix
programs.floorp-bin = {
  enable = true;
  natsumi = {
    enable = true;
    profiles = [ "abcd1234.default-release" ];
    
    # Enable JS-powered features: Miniplayer, custom themes, Single Toolbar, etc.
    append.enable = true;
    
    # Optional: configure Natsumi preferences per-profile
    settings = {
      "abcd1234.default-release" = {
        "natsumi.theme.type" = "gradient";
        "natsumi.theme.accent-color" = "sky-blue";
      };
    };
  };
};
```

**Note**: Find your profile directory name under `~/.floorp` — it's the folder containing `prefs.js`.

See [`modules/floorp.nix`](./modules/floorp.nix) for complete option documentation.

## Project Structure

- `flake.nix`: packages, overlay and Home Manager module exports
- `packages/floorp-bin-unwrapped.nix`: independent binary package
- `sources.json`, `natsumi-sources.json`: pinned upstream sources
- `modules/floorp.nix`: Home Manager integration
- `.github/workflows/ci.yml`, `update.yml`: build checks and automated updates

## Automated Updates

The update workflow checks upstream releases and the fx-autoconfig commit hourly (at minute 17 UTC), or on manual dispatch. Only changed sources are downloaded and hashed. Candidate pins are tested using the reusable CI workflow against locked and current unstable nixpkgs on x86_64-linux. Successful candidates can be published directly to the default branch; failures leave the existing pins unchanged. GitHub scheduling may be delayed.

To receive updated pins in your own configuration, update the Floorp flake input.

## License

Project code is licensed under the [MIT License](./LICENSE). Upstream software retains its respective licenses. The Floorp package definition is derived from the MIT-licensed nixpkgs package; see [its removal PR and history](https://github.com/NixOS/nixpkgs/pull/594421).

## Acknowledgments

- **[Floorp](https://github.com/Floorp-Projects/Floorp)** - The best browser
- **[Natsumi Browser](https://github.com/greeeen-dev/natsumi-browser)** - A userChrome skin for Firefox and Floorp
- **[fx-autoconfig](https://github.com/MrOtherGuy/fx-autoconfig)** - Autoloads JS files for browser UI customization
- **[nixpkgs/floorp-bin-unwrapped](https://github.com/NixOS/nixpkgs/tree/9d7102a8cdbb9bdfe126b940d03b79a7c93ab22d/pkgs/by-name/fl/floorp-bin-unwrapped)** - Floorp package in nixpkgs
- **[nixpkgs/firefox-wrapper.nix](https://github.com/NixOS/nixpkgs/blob/HEAD/pkgs/applications/networking/browsers/firefox/wrapper.nix)** - Firefox wrapper utilities
