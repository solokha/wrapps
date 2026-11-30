{
  pkgs,
  inputs,
  ...
}:
# Информация о теме лежит в ~/.config/btop/btop.conf, который создаёт desktop:
# при --config btop не ищет темы в ~/.config/btop/themes.
inputs.nix-wrapper-modules.wrappers.btop.wrap {
  inherit pkgs;
}
