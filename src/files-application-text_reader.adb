with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.Operations.Archives.Listing;

package body Files.Application.Text_Reader is
   use Ada.Strings.Unbounded;
   use Files.File_System.Readable_Text;
   use Files.File_System_Types;

   type Request is record
      Stamp : Unbounded_String;
      Kind  : Held_Text := No_Text;
   end record;

   function Read_Text (Path : String; Asked : Request) return Text_Read is
     (case Asked.Kind is
         when No_Text                   => (others => <>),
         when Book_Text | Document_Text => Read (Path),
         when Archive_Listing           => Files.Operations.Archives.Listing.Read (Path));

   function Was_Read (Text : Text_Read) return Boolean is (not Text.Lines.Is_Empty);

   function No_Lines return Text_Read is (others => <>);

   package Reader is new Files.Application.Background_Slots
     (Parameters  => Request,
      Result      => Text_Read,
      Work        => Read_Text,
      Failed      => No_Lines,
      Handed_Once => Was_Read);

   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Stamp : String;
      Kind  : Held_Text;
      Text  : out Text_Read;
      Ready : out Boolean)
   is
      Wanted : constant Request := (To_Unbounded_String (Stamp), Kind);
      Asked  : Boolean;
   begin
      Reader.Take (Owner, Path, Wanted, Text, Ready, Asked);
      if not Asked then
         Reader.Request (Owner, Path, Wanted);
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Reader.Release (Owner);
   end Release;

end Files.Application.Text_Reader;
