{ lib, ... }:
{
  imports = [
    ../../shared/skills
    (lib.mkAliasOptionModule [ "blacktail" "skills" "repositories" ] [ "gallatin" "skills" "repositories" ])
    (lib.mkAliasOptionModule [ "blacktail" "skills" "individual" ] [ "gallatin" "skills" "individual" ])
  ];
  gallatin.skills.enable = true;
}
