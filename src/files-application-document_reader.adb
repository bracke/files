with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;

package body Files.Application.Document_Reader is
   use Ada.Strings.Unbounded;

   --  What a page drawn depends on besides the path.
   type Page_Request is record
      Stamp  : Unbounded_String;
      Page   : Positive := 1;
      Width  : Natural := 0;
      Height : Natural := 0;
      Part   : Files.Document_Text.Page_Part;
   end record;

   function Draw (Path : String; Arguments : Page_Request) return Files.Documents.Page_Image is
     (Files.Documents.Draw_Page (Path, Arguments.Page, Arguments.Width, Arguments.Height, Arguments.Part));

   function Drawn_At_All (Value : Files.Documents.Page_Image) return Boolean is (Value.Image.Available);

   function No_Page return Files.Documents.Page_Image is ((others => <>));

   package Page_Slots is new Files.Application.Background_Slots
     (Parameters  => Page_Request,
      Result      => Files.Documents.Page_Image,
      Work        => Draw,
      Failed      => No_Page,
      Handed_Once => Drawn_At_All);

   --  What a read of the text depends on besides the path.
   type Text_Request is record
      Stamp      : Unbounded_String;
      First_Page : Positive := 1;
   end record;

   function Read (Path : String; Arguments : Text_Request) return Files.Documents.Text_Read is
     (Files.Documents.Read_Text (Path, Arguments.First_Page));

   function Was_Read (Value : Files.Documents.Text_Read) return Boolean is (Value.Page_Count > 0);

   function No_Text return Files.Documents.Text_Read is ((others => <>));

   package Text_Slots is new Files.Application.Background_Slots
     (Parameters  => Text_Request,
      Result      => Files.Documents.Text_Read,
      Work        => Read,
      Failed      => No_Text,
      Handed_Once => Was_Read);

   procedure Poll_Page
     (Owner  : Window_Key;
      Path   : String;
      Stamp  : String;
      Page   : Positive;
      Width  : Natural;
      Height : Natural;
      Part   : Files.Document_Text.Page_Part;
      Drawn  : out Files.Documents.Page_Image;
      Ready  : out Boolean)
   is
      Wanted : constant Page_Request := (To_Unbounded_String (Stamp), Page, Width, Height, Part);
      Asked  : Boolean;
   begin
      Page_Slots.Take (Owner, Path, Wanted, Drawn, Ready, Asked);
      if not Asked then
         Page_Slots.Request (Owner, Path, Wanted);
      end if;
   end Poll_Page;

   procedure Poll_Text
     (Owner      : Window_Key;
      Path       : String;
      Stamp      : String;
      First_Page : Positive;
      Text       : out Files.Documents.Text_Read;
      Ready      : out Boolean)
   is
      Wanted : constant Text_Request := (To_Unbounded_String (Stamp), First_Page);
      Asked  : Boolean;
   begin
      Text_Slots.Take (Owner, Path, Wanted, Text, Ready, Asked);
      if not Asked then
         Text_Slots.Request (Owner, Path, Wanted);
      end if;
   end Poll_Text;

   procedure Release (Owner : Window_Key) is
   begin
      Page_Slots.Release (Owner);
      Text_Slots.Release (Owner);
   end Release;

end Files.Application.Document_Reader;
