{ lib, namespace }: with lib.${namespace};
{
  tailscale = {
    advertiseRoutes = [ ];
    encryptState = false;
  };

  bird = enabled // {
    config = builtins.readFile ./bird.conf;
  };
}
