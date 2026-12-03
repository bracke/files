separate (Files.Operations.Archives.Compress_Selected)
function Write_Staged (Staged : String) return Zlib.Status_Code is
   Status : Zlib.Status_Code;
begin
   Files.Operations.Archives.Writing.Write (Format, Input_Paths, Entry_Names, Staged, Status);
   return Status;
end Write_Staged;
