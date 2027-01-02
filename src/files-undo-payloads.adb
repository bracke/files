with Files.Diagnostics;
with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Interfaces;

package body Files.Undo.Payloads is
   use Ada.Strings.Unbounded;

   function Ownership_Text (Value : Ownership) return String is
     (Files.Types.Account_Image (Value.User_Id) & " " & Files.Types.Account_Image (Value.Group_Id)
      & ASCII.NUL & To_String (Value.User_Name)
      & ASCII.NUL & To_String (Value.Group_Name));

   function Parse_Ownership (Text : String; Value : out Ownership) return Boolean is
      First_Nul  : constant Natural := Ada.Strings.Fixed.Index (Text, [1 => ASCII.NUL]);
      Second_Nul : constant Natural :=
        (if First_Nul = 0 then 0 else Ada.Strings.Fixed.Index (Text (First_Nul + 1 .. Text'Last), [1 => ASCII.NUL]));
      Numeric    : constant String :=
        Ada.Strings.Fixed.Trim
          (Text (Text'First .. (if First_Nul = 0 then Text'Last else First_Nul - 1)), Ada.Strings.Both);
      Space      : constant Natural := Ada.Strings.Fixed.Index (Numeric, " ");
   begin
      Value := (others => <>);
      --  The names come as a pair, and neither holds a NUL.
      if Space = 0
        or else (First_Nul /= 0 and then Second_Nul = 0)
        or else (Second_Nul /= 0
                 and then Ada.Strings.Fixed.Index (Text (Second_Nul + 1 .. Text'Last), [1 => ASCII.NUL]) /= 0)
      then
         return False;
      end if;
      declare
         User  : constant Files.Types.Parsed_Account_Id :=
           Files.Types.Parse_Account_Id (Numeric (Numeric'First .. Space - 1));
         Group : constant Files.Types.Parsed_Account_Id :=
           Files.Types.Parse_Account_Id (Numeric (Space + 1 .. Numeric'Last));
      begin
         if not User.Valid or else not Group.Valid then
            return False;
         end if;
         Value.User_Id := User.Id;
         Value.Group_Id := Group.Id;
      end;
      if First_Nul /= 0 then
         Value.User_Name := To_Unbounded_String (Text (First_Nul + 1 .. Second_Nul - 1));
         Value.Group_Name := To_Unbounded_String (Text (Second_Nul + 1 .. Text'Last));
      end if;
      return True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Undo.Payloads");
         Value := (others => <>);
         return False;
   end Parse_Ownership;

   function Mode_Text (Mode : Natural; Access_Text : String := "") return String is
     (Natural'Image (Mode) & (if Access_Text = "" then "" else ASCII.NUL & Access_Text));

   function Parse_Mode (Text : String; Mode : out Natural) return Boolean is
      Nul   : constant Natural := Ada.Strings.Fixed.Index (Text, [1 => ASCII.NUL]);
      Clean : constant String :=
        Ada.Strings.Fixed.Trim (Text (Text'First .. (if Nul = 0 then Text'Last else Nul - 1)), Ada.Strings.Both);
   begin
      Mode := 0;
      if Clean = ""
        or else (for some C of Clean => C not in '0' .. '9')
        or else (Nul /= 0 and then Ada.Strings.Fixed.Index (Text (Nul + 1 .. Text'Last), [1 => ASCII.NUL]) /= 0)
      then
         return False;
      end if;
      Mode := Natural'Value (Clean);
      return True;
   exception
      when Swallowed : others =>
         Files.Diagnostics.Note (Swallowed, "Files.Undo.Payloads");
         Mode := 0;
         return False;
   end Parse_Mode;

   function Mode_Access (Text : String) return String is
      Nul : constant Natural := Ada.Strings.Fixed.Index (Text, [1 => ASCII.NUL]);
   begin
      return (if Nul = 0 then "" else Text (Nul + 1 .. Text'Last));
   end Mode_Access;

   function Is_Mode_Text (Text : String) return Boolean is
      Mode : Natural;
   begin
      return Parse_Mode (Text, Mode);
   end Is_Mode_Text;

   function Is_Ownership_Text (Text : String) return Boolean is
      Value : Ownership;
   begin
      return Parse_Ownership (Text, Value);
   end Is_Ownership_Text;

   function Times_Text (Times : Hostkit.Metadata_Copy.Entry_Times) return String is
     (Times (1)'Image & " " & Times (2)'Image & " " & Times (3)'Image & " " & Times (4)'Image);

   function Parse_Times (Text : String; Times : out Hostkit.Metadata_Copy.Entry_Times) return Boolean is
      First : Positive := Text'First;
      Last  : Natural;
   begin
      Times := [others => 0];
      for Value of Times loop
         while First <= Text'Last and then Text (First) = ' ' loop
            First := First + 1;
         end loop;
         Last := First - 1;
         while Last < Text'Last and then Text (Last + 1) in '-' | '0' .. '9' loop
            Last := Last + 1;
         end loop;
         --  No number there raises.
         Value := Interfaces.Integer_64'Value (Text (First .. Last));
         First := Last + 1;
      end loop;
      if First <= Text'Last then
         Times := [others => 0];
         return False;
      end if;
      return True;
   exception
      when Constraint_Error =>
         Times := [others => 0];
         return False;
   end Parse_Times;

   function Is_Times_Text (Text : String) return Boolean is
      Unused : Hostkit.Metadata_Copy.Entry_Times;
   begin
      return Parse_Times (Text, Unused);
   end Is_Times_Text;

end Files.Undo.Payloads;
