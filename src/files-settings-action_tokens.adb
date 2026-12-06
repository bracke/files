with Ada.Strings.Fixed;
with Ada.Strings.Unbounded;
with Files.Text_Basics;
with Files.Text_Case;

package body Files.Settings.Action_Tokens is
   use Ada.Strings.Unbounded;

   function Trim (Text : String) return String renames Files.Text_Basics.Trim_Blanks;

   function Modifier_Name_Is_Known (Name : String) return Boolean is
      Clean : constant String := Files.Text_Case.To_Lower_Ascii (Trim (Name));
   begin
      return Clean = "shift"
        or else Clean = "control"
        or else Clean = "alt"
        or else Clean = "meta";
   end Modifier_Name_Is_Known;

   function Structured_Filetype_Suffix_Is_Known (Name : String) return Boolean is
      Clean : constant String := Files.Text_Case.To_Lower_Ascii (Trim (Name));
   begin
      return Clean = "json"
        or else Clean = "xml"
        or else Clean = "zip"
        or else Clean = "gzip";
   end Structured_Filetype_Suffix_Is_Known;

   function Plus_Suffix_Is_Structured_Filetype (Token : String) return Boolean is
      Clean : constant String := Trim (Token);
      Plus  : Natural := 0;
   begin
      for Index in Clean'Range loop
         if Clean (Index) = '+' then
            Plus := Index;
         end if;
      end loop;

      return Plus > Clean'First
        and then Plus < Clean'Last
        and then Structured_Filetype_Suffix_Is_Known (Clean (Plus + 1 .. Clean'Last));
   end Plus_Suffix_Is_Structured_Filetype;

   function Modifier_Suffix_Start (Token : String) return Natural is separate;

   function Normalize_Action_Token (Token : String) return String is separate;

   function Action_Token_Modifiers_Are_Known (Token : String) return Boolean is separate;

   function Open_Action_Base_Key_Is_Valid (Text : String) return Boolean is
      Clean : constant String := Trim (Text);
   begin
      if not Mapping_Key_Is_Valid (Clean) then
         return False;
      end if;

      for Character_Value of Clean loop
         if Character_Value = ' '
           or else Character_Value = ASCII.HT
           or else Character_Value = '"'
           or else Character_Value = '['
           or else Character_Value = ']'
         then
            return False;
         end if;
      end loop;

      return True;
   end Open_Action_Base_Key_Is_Valid;

   function Open_Action_Token_Is_Valid (Token : String) return Boolean is
      Key  : constant String := Normalize_Action_Token (Token);
      Plus : constant Natural := Modifier_Suffix_Start (Key);
   begin
      return Key /= ""
        and then Plus /= Key'First
        and then Open_Action_Base_Key_Is_Valid ((if Plus = 0 then Key else Key (Key'First .. Plus - 1)))
        and then Action_Token_Modifiers_Are_Known (Token);
   end Open_Action_Token_Is_Valid;

   function Modifier_Token
     (Modifiers : Guikit.Input.Modifier_Set)
      return String is separate;

end Files.Settings.Action_Tokens;
