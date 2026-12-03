separate (Files.File_System)
function Expand_User_Path (Path : String; Home : String) return String is
begin
   if Path = "~" then
      return (if Home = "" then Path else Home);
   elsif Path'Length >= 2
     and then Path (Path'First) = '~'
     and then
       Hostkit.Fs.Is_Separator (Path (Path'First + 1))
   then
      return
        (if Home = "" then Path
         else Home & Path (Path'First + 1 .. Path'Last));
   else
      return Path;
   end if;
end Expand_User_Path;
