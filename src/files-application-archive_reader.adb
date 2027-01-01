with Files.Application.Background_Slots;

package body Files.Application.Archive_Reader is
   use Files.Operations.Archives.Listing;

   --  Nothing but the path is asked by: the answer is taken once, and asked
   --  for anew when the prompt opens again.
   type Nothing is null record;

   function Read_Names (Path : String; Asked : Nothing) return Entry_Names is
      pragma Unreferenced (Asked);
   begin
      return Names_In (Path);
   end Read_Names;

   function Unread return Entry_Names is (others => <>);

   function Always (Value : Entry_Names) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Reader is new Files.Application.Background_Slots
     (Parameters  => Nothing,
      Result      => Entry_Names,
      Work        => Read_Names,
      Failed      => Unread,
      Handed_Once => Always);

   procedure Poll
     (Owner : Window_Key;
      Path  : String;
      Found : out Entry_Names;
      Ready : out Boolean)
   is
      Asked : Boolean;
   begin
      Reader.Take (Owner, Path, (null record), Found, Ready, Asked);
      if not Asked then
         Reader.Request (Owner, Path, (null record));
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Reader.Release (Owner);
   end Release;

end Files.Application.Archive_Reader;
