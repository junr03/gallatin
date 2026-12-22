{
  cloudflare = {
    source = builtins.fetchGit {
      url = "https://github.com/cloudflare/skills.git";
      rev = "632f781b4a1f889050af7dbf70e83375135ba1ad";
    };
    directories = [ "skills" ];
  };
  diagram-design = {
    source = builtins.fetchGit {
      url = "https://github.com/cathrynlavery/diagram-design.git";
      rev = "aadb0331b392a43329d6bae45f5976e22a519a24";
    };
    directories = [ "skills" ];
  };
  junr03 = {
    source = builtins.fetchGit {
      url = "https://github.com/junr03/skills.git";
      rev = "2c09f435024cec3e3b3340697fe93b110d80ba42";
    };
    directories = [ "skills" ];
  };
  mattpocock = {
    source = builtins.fetchGit {
      url = "https://github.com/mattpocock/skills.git";
      rev = "de544d8daf3a6da0c6e55fee8b0c136bef0b1b8e";
    };
    directories = [ "skills" ];
  };
  philosopher = {
    source = builtins.fetchGit {
      url = "https://github.com/frypan05/philosopher-OKF.git";
      rev = "cdc752b2c4a93187db08e6e755d46f7350b5f1c2";
    };
    directories = [ "." ];
  };
}
