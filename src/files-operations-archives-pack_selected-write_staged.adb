with Files.Operations.Archives.Adding;
separate (Files.Operations.Archives.Pack_Selected)
function Write_Staged (Stage, Staged : String) return Zlib.Status_Code is
   Status  : Zlib.Status_Code;
   Scratch : constant String := Hostkit.Fs.Join (Stage, "work");
begin
   if Into = "" then
      Files.Operations.Archives.Writing.Write (Format, Input_Paths, Entry_Names, Staged, Status, Password);
   else
      Files.IO.Fs_Primitives.Create_Directory (Scratch);
      Files.Operations.Archives.Adding.Write (Into, Format, Input_Paths, Entry_Names, Staged, Scratch, Status);
   end if;
   return Status;
end Write_Staged;
