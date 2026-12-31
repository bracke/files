with Ada.Strings.Unbounded;
with Files.Application.Background_Slots;
with Files.Application.Kept_Documents;
with Files.File_System.Thumbnails;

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

   --  The page asked for: the one drawn while the file was only selected when
   --  it is that one, else drawn from the document kept open.
   function Draw (Path : String; Arguments : Page_Request) return Files.Documents.Page_Image is
      use type Files.Application.Kept_Documents.Page_In_Box;
      Stamp : constant String := To_String (Arguments.Stamp);
      Kept  : constant not null Files.Application.Kept_Documents.Kept_Access :=
        Files.Application.Kept_Documents.Take (Path, Stamp);
   begin
      return Drawn : Files.Documents.Page_Image do
         if Kept.Ready.Image.Available and then Arguments.Part.Width = 0
           and then Kept.Ready_As = (Arguments.Page, Arguments.Width, Arguments.Height)
         then
            Drawn := Kept.Ready;
         else
            Files.Documents.Draw_Page
              (Kept.Document, Path, Stamp, Arguments.Page, Arguments.Width, Arguments.Height, Arguments.Part, Drawn);
         end if;
         --  Its pixels are the preview's now, or no longer wanted.
         Kept.Ready := (others => <>);
         Files.Application.Kept_Documents.Give (Kept);
      end return;
   exception
      when others =>
         Files.Application.Kept_Documents.Give (Kept);
         raise;
   end Draw;

   function Drawn_At_All (Value : Files.Documents.Page_Image) return Boolean is (Value.Image.Available);

   function No_Page return Files.Documents.Page_Image is ((others => <>));

   package Page_Slots is new Files.Application.Background_Slots
     (Parameters  => Page_Request,
      Result      => Files.Documents.Page_Image,
      Work        => Draw,
      Failed      => No_Page,
      Handed_Once => Drawn_At_All);

   --  What getting a selected document ready depends on besides the path.
   type Ready_Request is record
      Stamp : Unbounded_String;
      Page  : Positive := 1;
   end record;

   --  Open a selected document and draw the page its preview would open
   --  with, once it stayed selected for a moment: not each one passed on the
   --  way with the arrow keys. True when done, or not to be done.
   function Get_Ready (Path : String; Arguments : Ready_Request) return Boolean is
      use Files.Application.Kept_Documents;
      Stamp : constant String := To_String (Arguments.Stamp);
      Kept  : Kept_Access;
   begin
      delay 0.25;
      if not Is_Wanted (Selected, Path, Stamp) or else Is_Wanted (Shown, Path, Stamp) then
         return True;
      end if;
      Kept := Take (Path, Stamp);
      if not Files.Documents.Is_Open (Kept.Document)
        and then not Files.File_System.Thumbnails.Is_Postscript_Instead (Path)
      then
         Kept.Ready_As := Likely_Shown (Arguments.Page);
         Files.Documents.Draw_Page
           (Kept.Document, Path, Stamp, Kept.Ready_As.Page, Kept.Ready_As.Width, Kept.Ready_As.Height,
            (others => <>), Kept.Ready);
      end if;
      Give (Kept);
      return True;
   end Get_Ready;

   function Is_Done (Value : Boolean) return Boolean is (not Value);

   function Not_Ready return Boolean is (True);

   --  Its answer stays in its slot, so a document selected is got ready once.
   package Ready_Slots is new Files.Application.Background_Slots
     (Parameters  => Ready_Request,
      Result      => Boolean,
      Work        => Get_Ready,
      Failed      => Not_Ready,
      Handed_Once => Is_Done);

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
         if not Files.Application.Kept_Documents.Is_Wanted (Files.Application.Kept_Documents.Shown, Path, Stamp)
           and then Part.Width = 0 and then Width > 0
         then
            Files.Application.Kept_Documents.Note_Box (Width, Height);
         end if;
         Files.Application.Kept_Documents.Want (Owner, Files.Application.Kept_Documents.Shown, Path, Stamp);
         Page_Slots.Request (Owner, Path, Wanted);
      end if;
   end Poll_Page;

   procedure Get_Ready (Owner : Window_Key; Path : String; Stamp : String; Page : Positive) is
      Wanted : constant Ready_Request := (To_Unbounded_String (Stamp), Page);
      Done   : Boolean;
      Ready  : Boolean;
      Asked  : Boolean;
   begin
      Ready_Slots.Take (Owner, Path, Wanted, Done, Ready, Asked);
      if not Asked then
         Files.Application.Kept_Documents.Want (Owner, Files.Application.Kept_Documents.Selected, Path, Stamp);
         Ready_Slots.Request (Owner, Path, Wanted);
      end if;
   end Get_Ready;

   procedure Forget_Selected (Owner : Window_Key) is
   begin
      Ready_Slots.Release (Owner);
      Files.Application.Kept_Documents.Unwant (Owner, Files.Application.Kept_Documents.Selected);
   end Forget_Selected;

   procedure Forget_Shown (Owner : Window_Key) is
   begin
      Page_Slots.Release (Owner);
      Files.Application.Kept_Documents.Unwant (Owner, Files.Application.Kept_Documents.Shown);
   end Forget_Shown;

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
      Forget_Shown (Owner);
      Forget_Selected (Owner);
      Text_Slots.Release (Owner);
   end Release;

end Files.Application.Document_Reader;
