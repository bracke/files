package body Files.IO.Durable_Writes.Testing is
   function Outcome_Of
     (File_Sync      : Hostkit.Durability.Outcome;
      Replaced       : Boolean;
      Directory_Sync : Hostkit.Durability.Outcome)
      return Publication_Result
   is
   begin
      return Files.IO.Durable_Writes.Outcome_Of
        (File_Sync, Replaced, Directory_Sync);
   end Outcome_Of;

   procedure Write_Private_File
     (Temporary : String;
      Write     : not null access procedure (Stream : not null access Ada.Streams.Root_Stream_Type'Class);
      Identity  : out Files.Types.UString;
      Max_Bytes : Long_Long_Integer := Long_Long_Integer'Last)
      renames Files.IO.Durable_Writes.Write_Private_File;
end Files.IO.Durable_Writes.Testing;
