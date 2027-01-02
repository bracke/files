with Files.Images.Turning;
with Files.Types;
with Hostkit.Metadata_Copy;

--  What an undo entry keeps for a permission or ownership change, and how it
--  is written into the entry's text fields (and so into the history journal).
--  One encoder and one decoder for each, used by the operation that records
--  the change, the undo and redo that apply it, and the model's check of a
--  journal entry, which had each spelled it themselves.
package Files.Undo.Payloads is

   --  An owner and group, by id, with the names they had when recorded.
   type Ownership is record
      User_Id    : Files.Types.Account_Id := 0;
      Group_Id   : Files.Types.Account_Id := 0;
      User_Name  : Files.Types.UString;
      Group_Name : Files.Types.UString;
   end record;

   --  @param Value The ownership.
   --  @return "uid gid", then the two names each after a NUL.
   function Ownership_Text (Value : Ownership) return String;

   --  Read what Ownership_Text wrote: both ids (any 32-bit value), and the
   --  names when present. Refuses a missing id, a sign, a third NUL.
   --
   --  @param Text Recorded text.
   --  @param Value The ownership read; defaults when the result is False.
   --  @return True when Text is an ownership payload.
   function Parse_Ownership (Text : String; Value : out Ownership) return Boolean;

   --  @param Mode Permission bits.
   --  @param Access_Text The entry's whole access record where the bits
   --    cannot hold it all (a Windows DACL as SDDL,
   --    Files.File_System.Permissions.Change_Access), or "" where they are all of it.
   --  @return Them as recorded: the bits, then the record after a NUL when
   --    there is one.
   function Mode_Text (Mode : Natural; Access_Text : String := "") return String;

   --  Read the bits Mode_Text wrote (blanks around them allowed). A record
   --  after them must hold no NUL.
   --
   --  @param Text Recorded text.
   --  @param Mode The bits read; 0 when the result is False.
   --  @return True when Text is a mode payload.
   function Parse_Mode (Text : String; Mode : out Natural) return Boolean;

   --  The access record Mode_Text wrote after the bits.
   --
   --  @param Text Recorded text.
   --  @return The record, or "" when none was recorded.
   function Mode_Access (Text : String) return String;

   --  @param Text Recorded text.
   --  @return Whether Parse_Mode would read it.
   function Is_Mode_Text (Text : String) return Boolean;

   --  @param Text Recorded text.
   --  @return Whether Parse_Ownership would read it.
   function Is_Ownership_Text (Text : String) return Boolean;

   --  @param Turns Quarter turns clockwise a picture was given.
   --  @return Them as recorded.
   function Turn_Text (Turns : Files.Images.Turning.Quarter_Turns) return String is
     ([1 => Character'Val (Character'Pos ('0') + Turns)]);

   --  @param Text Recorded text.
   --  @return Whether Turn_Text wrote it.
   function Is_Turn_Text (Text : String) return Boolean is
     (Text'Length = 1 and then Text (Text'First) in '1' .. '3');

   --  @param Text Recorded text.
   --  @return The quarter turns Turn_Text wrote.
   function Turns_In (Text : String) return Files.Images.Turning.Quarter_Turns is
     (Character'Pos (Text (Text'First)) - Character'Pos ('0'))
     with Pre => Is_Turn_Text (Text);

   --  @param Times An entry's times.
   --  @return Them as recorded.
   function Times_Text (Times : Hostkit.Metadata_Copy.Entry_Times) return String;

   --  @param Text Recorded text.
   --  @param Times The times Times_Text wrote; zero when the result is False.
   --  @return Whether Times_Text wrote it.
   function Parse_Times (Text : String; Times : out Hostkit.Metadata_Copy.Entry_Times) return Boolean;

   --  @param Text Recorded text.
   --  @return Whether Parse_Times would read it.
   function Is_Times_Text (Text : String) return Boolean;

end Files.Undo.Payloads;
