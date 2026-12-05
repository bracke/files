with Files.Path_Checks;
separate (Files.File_System.Trash)
function Valid_Original_Path (Path : String) return Boolean is
begin
   return Files.Path_Checks.Valid_Absolute_Path (Path);
end Valid_Original_Path;
