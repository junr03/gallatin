{
  mattpocock = {
    source = builtins.fetchGit {
      url = "https://github.com/junr03/skills.git";
      rev = "22a6d8cdec752316c67cc761ceb73a25c0d1eb9b";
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
