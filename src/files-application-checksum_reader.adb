with Ada.Calendar;
with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.Types;

package body Files.Application.Checksum_Reader is
   use Ada.Strings.Unbounded;

   --  What the checksum depends on besides the path: the file as listed.
   type Item_Facts is record
      Modified_Available : Boolean := False;
      Modified_Time      : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Size_Available     : Boolean := False;
      Size               : Long_Long_Integer := 0;
      Hex_Length         : Positive := 64;
   end record;

   function Facts_Of (Item : Files.Items.Directory_Item; Hex_Length : Positive) return Item_Facts is
     ((Modified_Available => Item.Modified_Available,
       Modified_Time      => Item.Modified_Time,
       Size_Available     => Item.Size_Available,
       Size               => Item.Size,
       Hex_Length         => Hex_Length));

   function Read (Path : String; Facts : Item_Facts) return Files.File_System.Checksums.Checksum is
     (Files.File_System.Checksums.Checksum_Of (Path, Facts.Hex_Length));

   function Unread return Files.File_System.Checksums.Checksum is ((others => <>));

   --  Every answer, a failed read included, is handed out once: the model
   --  records it and does not ask again.
   function Always (Value : Files.File_System.Checksums.Checksum) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Reader is new Files.Application.Background_Slots
     (Parameters  => Item_Facts,
      Result      => Files.File_System.Checksums.Checksum,
      Work        => Read,
      Failed      => Unread,
      Handed_Once => Always);

   procedure Request (Owner : Window_Key; Item : Files.Items.Directory_Item; Hex_Length : Positive) is
   begin
      Reader.Request (Owner, To_String (Item.Full_Path), Facts_Of (Item, Hex_Length));
   end Request;

   procedure Take
     (Owner : Window_Key;
      Item  : Files.Items.Directory_Item;
      Hex_Length : Positive;
      Value : out Files.File_System.Checksums.Checksum;
      Ready : out Boolean;
      Asked : out Boolean) is
   begin
      Reader.Take (Owner, To_String (Item.Full_Path), Facts_Of (Item, Hex_Length), Value, Ready, Asked);
   end Take;

   procedure Release (Owner : Window_Key) is
   begin
      Reader.Release (Owner);
   end Release;

end Files.Application.Checksum_Reader;
