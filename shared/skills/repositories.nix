{
  junr03 = {
    source = builtins.fetchGit {
      url = "https://github.com/junr03/skills.git";
      rev = "1e880cc92bc29f6591df61018eb4d3c3119d0190";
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
}
