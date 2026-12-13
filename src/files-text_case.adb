with Ada.Strings.Fixed;
with Ada.Strings.UTF_Encoding.Wide_Wide_Strings;
with Ada.Wide_Wide_Characters.Handling;
with Guikit.Unicode_Folding;
with Guikit.Utf8;
with I18N.Normalization;

package body Files.Text_Case is

   function To_Lower_Ascii (Text : String) return String is
      Result : String := Text;
   begin
      for Char of Result loop
         Char := To_Lower_Ascii (Char);
      end loop;
      return Result;
   end To_Lower_Ascii;

   function To_Lower_Unicode (Text : String) return String is
   begin
      if (for all C of Text => Character'Pos (C) < 128) or else not Guikit.Utf8.Is_Valid (Text) then
         return To_Lower_Ascii (Text);
      end if;
      return Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Encode
        (Ada.Wide_Wide_Characters.Handling.To_Lower (Ada.Strings.UTF_Encoding.Wide_Wide_Strings.Decode (Text)));
   end To_Lower_Unicode;

   function To_Upper_Ascii (Text : String) return String is
      Result : String := Text;
   begin
      for Char of Result loop
         Char := To_Upper_Ascii (Char);
      end loop;
      return Result;
   end To_Upper_Ascii;

   --  Case folding is guikit's (Guikit.Unicode_Folding), shared with every
   --  guikit application; files brings the composed form from its i18n data.
   function Compose (Text : String) return String is
     (if I18N.Normalization.Available then I18N.Normalization.Normalize (Text, I18N.Normalization.NFC) else Text);

   package Folding is new Guikit.Unicode_Folding (Compose);

   function Fold_Case (Text : String) return String renames Folding.Fold_Case;

   function Is_Ascii (Text : String) return Boolean is
     (for all C of Text => Character'Pos (C) < 128);

   function Contains_Folded (Haystack : String; Folded_Needle : String) return Boolean is
      function Lower (C : Character) return Character renames To_Lower_Ascii;
   begin
      if Folded_Needle = "" then
         return True;
      end if;
      for C of Haystack loop
         if Character'Pos (C) >= 128 then
            return Ada.Strings.Fixed.Index (Fold_Case (Haystack), Folded_Needle) > 0;
         end if;
      end loop;
      --  ASCII folds to its lower case alone; a needle holding anything else
      --  cannot occur in it.
      for Start in Haystack'First .. Haystack'Last - Folded_Needle'Length + 1 loop
         declare
            Matched : Boolean := True;
         begin
            for Offset in 0 .. Folded_Needle'Length - 1 loop
               if Lower (Haystack (Start + Offset)) /= Folded_Needle (Folded_Needle'First + Offset) then
                  Matched := False;
                  exit;
               end if;
            end loop;
            if Matched then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Contains_Folded;
end Files.Text_Case;
