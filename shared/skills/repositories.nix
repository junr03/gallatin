{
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
}
