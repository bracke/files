with Ada.Calendar;
with Ada.Containers.Vectors;
with Files.Types;

--  What the palette's prompts work out from what was typed: which names a
--  pattern matches (Select Matching), and the names a rename of many items
--  gives (Rename Many). Pure text; the model and the controller act on it.
package Files.Prompts is

   --  Whether Name matches Pattern: "*" any run of characters, "?" any one,
   --  letters in any case; several patterns apart by ";" match when any
   --  does. A pattern with neither wildcard matches a name holding it.
   --
   --  @param Name An item's name.
   --  @param Pattern What was typed.
   --  @return True when it matches; never for an empty pattern.
   function Matches (Name : String; Pattern : String) return Boolean;

   --  Why a rename of many items cannot be done as typed.
   type Rename_Problem is
     (No_Problem,
      --  Nothing typed yet.
      Rename_Empty,
      --  A name would be empty, or hold a folder separator.
      Rename_Invalid,
      --  Two items would get the same name.
      Rename_Duplicate,
      --  A name would be one another item in the folder already has.
      Rename_Taken);

   --  The names Template gives Names, in order. A template holding "/" is a
   --  replacement: the text before it, wherever a name holds it, becomes the
   --  text after it. Otherwise it is the new name: a run of "#" is the
   --  item's number, from 1 and with at least as many digits as the run,
   --  "*" the old name without its extension, and a template without a dot
   --  keeps the old extension.
   --
   --  @param Names The items' names.
   --  @param Template What was typed.
   --  @param Taken The names of the folder's other items, which a new name
   --    may not take.
   --  @param Problem Why it cannot be done; No_Problem when it can.
   --  @return The new names, one an old name.
   function Renamed
     (Names    : Files.Types.String_Vectors.Vector;
      Template : String;
      Taken    : Files.Types.String_Vectors.Vector;
      Problem  : out Rename_Problem)
      return Files.Types.String_Vectors.Vector;

   --  What Connect to Server is asked to reach, as a URL: smb://server/share
   --  and sftp://user@server/folder as typed (the scheme in lower case,
   --  ssh:// as sftp://), \\server\share and //server/share as smb, and a
   --  bare server/share or server as smb too.
   --
   --  @param Text What was typed.
   --  @return The address, or "" when Text is none (empty, a local path, a
   --    space in the server's name).
   function Server_Address (Text : String) return String;

   --  Address as it may be shown and kept: a password typed in it
   --  (ftp://user:password@host) left out, the user kept.
   --
   --  @param Address A server's address.
   --  @return It without its password.
   function Without_Password (Address : String) return String;

   --  Text a host's tool gave about an address, as it may be shown: the
   --  password left out of the address wherever the text repeats it, as it
   --  was given or spelled otherwise.
   --
   --  @param Text What the tool said.
   --  @param Address The address it was given.
   --  @return The text without the password.
   function Without_Password_In (Text : String; Address : String) return String;

   --  The digits of a checksum as typed or pasted: bare, after the name of
   --  its kind ("sha256:..."), or as the tools list one, with the file's
   --  name behind it.
   --
   --  @param Text What was typed.
   --  @return Its hex digits in lower case -- as many as an MD5, SHA-1,
   --    SHA-256, SHA-384 or SHA-512 has -- or "" when Text is no checksum.
   function Checksum_Digits (Text : String) return String;

   --  @param Hex What Checksum_Digits gave.
   --  @return The name of the kind of checksum with that many digits, or "".
   function Checksum_Name (Hex : String) return String is
     (case Hex'Length is
         when 32     => "MD5",
         when 40     => "SHA-1",
         when 64     => "SHA-256",
         when 96     => "SHA-384",
         when 128    => "SHA-512",
         when others => "");

   --  A local date and time as typed: 2026-12-31, 2026-12-31 18:30 (with
   --  seconds too, and T between the two), or 31.12.2026 18:30. Without a
   --  time of day it is that day's start.
   --
   --  @param Text What was typed.
   --  @param Value The time; unspecified when the result is False.
   --  @return Whether Text is one, from 1970 on.
   function Typed_Time (Text : String; Value : out Ada.Calendar.Time) return Boolean;

   --  @param Value A time.
   --  @return It as Typed_Time reads it: 2026-12-31 18:30:05, local.
   function Time_Text (Value : Ada.Calendar.Time) return String;

   --  The longest side a resized picture may have.
   Max_Picture_Side : constant := 16_384;

   --  How large a picture is to be.
   type Picture_Size_Kind is
     (No_Size,
      --  Its longest side Width pixels.
      Longest_Side,
      --  As large as fits into Width by Height.
      Fit_Within,
      --  Width percent of its size.
      Percent);

   type Picture_Size is record
      Kind   : Picture_Size_Kind := No_Size;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  A picture's size as typed: 1920, 1920x1080 or 50%.
   --
   --  @param Text What was typed.
   --  @return The size; No_Size when Text is none, or one out of bounds.
   function Typed_Picture_Size (Text : String) return Picture_Size;

   --  The size a picture gets, its proportions kept.
   --
   --  @param Size What was asked for.
   --  @param Width The picture's width.
   --  @param Height The picture's height.
   --  @param New_Width Its width then, at least 1.
   --  @param New_Height Its height then, at least 1.
   procedure Resized
     (Size       : Picture_Size;
      Width      : Positive;
      Height     : Positive;
      New_Width  : out Positive;
      New_Height : out Positive);

   --  Which part of a picture is kept.
   type Crop_Kind is
     (No_Crop,
      --  The largest part in the middle whose sides are as Width to Height.
      Shape,
      --  Width by Height pixels, in the middle.
      Middle,
      --  Width by Height pixels, Left and Top pixels in.
      Placed);

   type Crop_Area is record
      Kind   : Crop_Kind := No_Crop;
      Width  : Natural := 0;
      Height : Natural := 0;
      Left   : Natural := 0;
      Top    : Natural := 0;
   end record;

   --  A part of a picture as typed: 16:9, 800x600 or 800x600+100+50.
   --
   --  @param Text What was typed.
   --  @return The part; No_Crop when Text is none, or one out of bounds.
   function Typed_Crop (Text : String) return Crop_Area;

   --  Where that part lies in a picture, held to it.
   --
   --  @param Area What was asked for.
   --  @param Width The picture's width.
   --  @param Height The picture's height.
   --  @param Left The part's first column, from 0.
   --  @param Top Its first row, from 0.
   --  @param New_Width Its width, at least 1.
   --  @param New_Height Its height, at least 1.
   procedure Place_Crop
     (Area       : Crop_Area;
      Width      : Positive;
      Height     : Positive;
      Left       : out Natural;
      Top        : out Natural;
      New_Width  : out Positive;
      New_Height : out Positive)
     with Pre  => Area.Kind /= No_Crop,
          Post => Left + New_Width <= Width and then Top + New_Height <= Height;

   --  The permissions of files as typed for everything in a folder: three
   --  octal digits, such as 644, which the owner must be able to read by.
   --
   --  @param Text What was typed.
   --  @param Mode The permissions; 0 when the result is False.
   --  @return Whether Text is some.
   function Typed_Mode (Text : String; Mode : out Natural) return Boolean;

   --  What an item gets when a tree's files are to have Mode: a folder is
   --  entered by all who may read it, and a file its owner could run stays
   --  one for all who may read it.
   --
   --  @param Mode What the files are to have, 0 .. 8#777#.
   --  @param Old The item's permissions, 0 .. 8#7777#.
   --  @param Folder Whether it is a folder.
   --  @return Its new permissions, the bits above 8#777# as they were.
   function Mode_In_Tree (Mode, Old : Natural; Folder : Boolean) return Natural;

   --  @enum No_Pages What was typed names none.
   --  @enum Each_Page Every page as a document of its own.
   --  @enum One_Document The ranges together as one document.
   --  @enum Each_Part Each range as a document of its own.
   type Page_Choice_Kind is (No_Pages, Each_Page, One_Document, Each_Part);

   --  @field First The first page.
   --  @field Last The last page; 0 for the document's last.
   type Page_Range is record
      First : Positive := 1;
      Last  : Natural := 0;
   end record;

   package Page_Range_Vectors is new Ada.Containers.Vectors (Positive, Page_Range);

   --  @field Kind What is made of the pages.
   --  @field Ranges The pages, in the order they were typed; none for Each_Page.
   type Page_Choice is record
      Kind   : Page_Choice_Kind := No_Pages;
      Ranges : Page_Range_Vectors.Vector;
   end record;

   --  What is typed for every page on its own, and what in front of ranges
   --  asks for a document of each.
   Each_Page_Mark : constant String := "*";
   Each_Part_Mark : constant String := "/";

   --  Pages of a document as typed: "1-3, 5" for some together, "5-" for
   --  those from one on, with Each_Part_Mark in front for a document of each,
   --  or Each_Page_Mark.
   --
   --  @param Text What was typed.
   --  @return The pages; No_Pages when Text names none.
   function Typed_Pages (Text : String) return Page_Choice;

end Files.Prompts;
