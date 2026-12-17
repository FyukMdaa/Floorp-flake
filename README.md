# Floorp Flake

An independently maintained Nix flake for Floorp, with an overlay and optional declarative Natsumi integration through Home Manager. Floorp is packaged independently of nixpkgs' removed Floorp package, using its Firefox wrapper utilities. For the official distribution, see [Floorp-Nix](https://github.com/Floorp-Projects/Floorp-Nix).

It also ships an optional home-manager module for integrating [Natsumi Browser](https://github.com/greeeen-dev/natsumi-browser), a userChrome skin, with support for JS-powered features via fx-autoconfig.

## Features

- **Latest Floorp releases** - Hourly update checks with pre-publication CI
- **Multi-architecture support** - x86_64-linux, aarch64-linux, x86_64-darwin, aarch64-darwin (currently CI-tested on x86_64-linux only; other targets are unverified)
- **Declarative profiles** - Reuse Home Manager's built-in Floorp profile management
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

## Declarative Profiles (Home Manager)

Use the built-in Home Manager `programs.floorp` module for new configurations.
This flake extends it with per-profile Natsumi options; preferences, profiles.ini,
extensions, bookmarks, search engines, containers and handlers are managed by
Home Manager itself. Use a recent Home Manager version that includes
`programs.floorp` and its Firefox-style profile options.

```nix
{ pkgs, ... }: {
  imports = [ floorp.homeModules.floorp ];
  nixpkgs.overlays = [ floorp.overlays.default ];

  programs.floorp = {
    enable = true;
    profiles = {
      personal = {
        id = 0;
        # Optional: reuse the directory of an existing profile.
        path = "abcd1234.default-release";
        settings = {
          "browser.startup.homepage" = "about:blank";
          "natsumi.theme.type" = "gradient";
        };
        natsumi = {
          enable = true;
          append.enable = true;
        };
        userChrome = ''
          /* Additional CSS after the Natsumi import. */
        '';
      };
      work = {
        id = 1;
        settings."browser.startup.homepage" = "about:blank";
      };
    };
  };
}
```

- Each profile must have a unique ID and path; exactly one must be the default
  (by default, the profile with ID 0). For existing profiles, back up
  `profiles.ini`, `user.js` and `chrome` before switching. Set `path` to
  the existing profile directory name to retain its browser data. Home Manager
  manages the profile registration, not browsing history, passwords or sessions.
- Natsumi can be enabled separately for each profile. Its CSS imports and
  preferences are composed with Home Manager's own `userChrome`, `userContent`
  and `settings`; do not declare those same files separately in `home.file`.
- If any profile enables Append, the selected wrapped Floorp package is
  configured to load fx-autoconfig (including privileged AutoConfig). Only
  profiles with Append receive its loader files. If supplying a custom package,
  it must support nixpkgs' `wrapFirefox` override arguments.
- Natsumi's updater is disabled by default when Append is enabled; update the
  flake instead. Restart Floorp after switching, and clear the startup cache
  from `about:support` if scripts are not loaded.
- For Home Manager profile options, see its
  [Firefox/Floorp options](https://nix-community.github.io/home-manager/options.xhtml).

### Extensions (optional)

Use Home Manager's existing profile extensions support. For example, with NUR
configured:

```nix
programs.floorp.profiles.personal = {
  extensions.packages = with pkgs.nur.repos.rycee.firefox-addons; [
    ublock-origin
  ];
  # Optional: automatically approve profile-installed extensions.
  # "extensions.autoDisableScopes" is a browser preference, not a policy lock.
  settings."extensions.autoDisableScopes" = 0;
};
```

This does not block manually installed extensions. Nix-managed extension files
are managed by Home Manager, so update or remove them through Nix. For extensions
supporting legacy local storage, recent Home Manager versions also expose
`extensions.settings.<extensionId>.settings` (requires explicitly acknowledging
overwrites via `force`). Not every extension supports this mechanism; use its
documented policy or configuration mechanism when appropriate.

## Natsumi Browser (legacy configuration)

Existing users of `programs.floorp-bin` can continue using the legacy module below. It does not manage `profiles.ini`. Do not enable it together with `programs.floorp`. For older Home Manager versions without the built-in Floorp module, import `floorp.homeModules.legacy` instead.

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

**Note**: Find your profile directory name under `~/.floorp` — it's the folder containing `prefs.js`. Back up existing `user.js` and `chrome` files before activating the module.

See [`modules/floorp.nix`](./modules/floorp.nix) for complete option documentation.

## Project Structure

- `flake.nix`: packages, overlay and Home Manager module exports
- `packages/floorp-bin-unwrapped.nix`: independent binary package
- `sources.json`, `natsumi-sources.json`: pinned upstream sources
- `modules/floorp.nix`: legacy Home Manager integration
- `modules/profiles.nix`: per-profile Natsumi extension for Home Manager
- `packages/natsumi-assets.nix`: shared Natsumi sources and fx-autoconfig wrapper
- `tests/home-manager.nix`: Home Manager profile and generated-file tests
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
