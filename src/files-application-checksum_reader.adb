with Files.Application.Background_Slots;

package body Files.Application.Checksum_Reader is

   --  A request is its path alone.
   type No_Parameters is null record;

   function Read (Path : String; Arguments : No_Parameters) return Files.File_System.Checksums.Checksum is
      pragma Unreferenced (Arguments);
   begin
      return Files.File_System.Checksums.SHA256_Of (Path);
   end Read;

   function Unread return Files.File_System.Checksums.Checksum is ((others => <>));

   --  Every answer, a failed read included, is handed out once: the model
   --  records it and does not ask again.
   function Always (Value : Files.File_System.Checksums.Checksum) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Reader is new Files.Application.Background_Slots
     (Parameters  => No_Parameters,
      Result      => Files.File_System.Checksums.Checksum,
      Work        => Read,
      Failed      => Unread,
      Handed_Once => Always);

   procedure Request (Owner : Window_Key; Path : String) is
   begin
      Reader.Request (Owner, Path, (null record));
   end Request;

   procedure Take
     (Owner : Window_Key;
      Path  : String;
      Value : out Files.File_System.Checksums.Checksum;
      Ready : out Boolean;
      Asked : out Boolean) is
   begin
      Reader.Take (Owner, Path, (null record), Value, Ready, Asked);
   end Take;

   procedure Release (Owner : Window_Key) is
   begin
      Reader.Release (Owner);
   end Release;

end Files.Application.Checksum_Reader;
