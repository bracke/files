with Hostkit.Durability;

package Files.IO.Durable_Writes.Testing is
   --  Expose the pure publication-state classifier for fault-path tests without
   --  adding environment-controlled behavior to the application.
   --  @param File_Sync Temporary-file synchronization outcome.
   --  @param Replaced Whether the atomic replacement occurred.
   --  @param Directory_Sync Parent-directory synchronization outcome.
   --  @return The corresponding externally observable publication state.
   function Outcome_Of
     (File_Sync      : Hostkit.Durability.Outcome;
      Replaced       : Boolean;
      Directory_Sync : Hostkit.Durability.Outcome)
      return Publication_Result;

   --  Write a private file to be published, raising when the name is taken
   --  (the private Write_Private_File).
   --  @param Temporary Path to create; nothing may exist there.
   --  @param Write Writes the record to the stream given.
   --  @param Identity Set to the file's identity token, for Remove_Owned.
   --  @param Max_Bytes The most the record may hold.
   procedure Write_Private_File
     (Temporary : String;
      Write     : not null access procedure (Stream : not null access Ada.Streams.Root_Stream_Type'Class);
      Identity  : out Files.Types.UString;
      Max_Bytes : Long_Long_Integer := Long_Long_Integer'Last);
end Files.IO.Durable_Writes.Testing;
