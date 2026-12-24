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

end Files.Prompts;
