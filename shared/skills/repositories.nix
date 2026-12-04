{
  mattpocock = {
    source = builtins.fetchGit {
      url = "https://github.com/junr03/skills.git";
      rev = "22a6d8cdec752316c67cc761ceb73a25c0d1eb9b";
    };
    directories = [ "skills" ];
  };
}
