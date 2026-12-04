with Files.IO.Capped_Files;
separate (Files.File_System)
function Read_Preview_Text
  (Path : String; Max_Bytes : Natural; Success, Complete : out Boolean) return String
is
   --  A preview deliberately accepts a leading prefix; Complete tells the
   --  caller whether that prefix is the whole file.
   use type Files.IO.Capped_Files.Read_Status;
   Status : Files.IO.Capped_Files.Read_Status;
   Bytes  : constant String :=
     Files.IO.Capped_Files.Read_Capped
       (Path, Max_Bytes, Files.IO.Capped_Files.Refuse_Links, Status, Keep_Prefix => True);
begin
   Success := Status /= Files.IO.Capped_Files.Read_Failed;
   Complete := Status = Files.IO.Capped_Files.Read_Complete;
   return Bytes;
end Read_Preview_Text;
