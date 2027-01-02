with Files.File_System.Sound_Tags;
with Files.Media_Facts;
with Files.Application.Background_Slots;

package body Files.Application.Archive_Reader is
   use Files.Operations.Archives.Listing;

   --  Nothing else is asked by: the answer is taken once, and asked for anew
   --  when the prompt opens again.
   type Asked_Of is (An_Archive, A_Song);

   function Read_Names (Path : String; Asked : Asked_Of) return Entry_Names is
      Details : Files.Media_Facts.Sound_Details;
   begin
      if Asked = An_Archive then
         return Names_In (Path);
      end if;
      return Found : Entry_Names do
         Found.Read := Files.File_System.Sound_Tags.Read (Path, Details);
         for Text of Details loop
            Found.Names.Append (Text);
         end loop;
      end return;
   end Read_Names;

   function Unread return Entry_Names is (others => <>);

   function Always (Value : Entry_Names) return Boolean is
      pragma Unreferenced (Value);
   begin
      return True;
   end Always;

   package Reader is new Files.Application.Background_Slots
     (Parameters  => Asked_Of,
      Result      => Entry_Names,
      Work        => Read_Names,
      Failed      => Unread,
      Handed_Once => Always);

   procedure Poll
     (Owner   : Window_Key;
      Path    : String;
      Is_Song : Boolean;
      Found   : out Entry_Names;
      Ready   : out Boolean)
   is
      What  : constant Asked_Of := (if Is_Song then A_Song else An_Archive);
      Asked : Boolean;
   begin
      Reader.Take (Owner, Path, What, Found, Ready, Asked);
      if not Asked then
         Reader.Request (Owner, Path, What);
      end if;
   end Poll;

   procedure Release (Owner : Window_Key) is
   begin
      Reader.Release (Owner);
   end Release;

end Files.Application.Archive_Reader;
