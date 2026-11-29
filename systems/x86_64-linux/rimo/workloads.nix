{ lib, namespace }: with lib.${namespace};
{
  tailscale = {
    advertiseRoutes = [ ];
    encryptState = false;
  };

  bird = enabled // {
    config = builtins.readFile ./bird.conf;
  };

  wireguard = enabled // {
    interfaces.wg-manaslu = enabled // {
      configFile = "secrets/wireguard/ams-del.conf";
    };
  };
}
