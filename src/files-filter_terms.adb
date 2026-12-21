with Ada.Strings.Fixed;
with Ada.Strings.Maps;
with Ada.Strings.Unbounded;

with Files.Text_Case;
with Files.Timing;

package body Files.Filter_Terms is

   use Ada.Strings.Unbounded;

   function Has_Terms (Filter : Terms) return Boolean is
     (Filter.Min_Size >= 0 or else Filter.Max_Size >= 0 or else Filter.Newer_Than >= 0
      or else Filter.Older_Than >= 0 or else Filter.Of_Type /= Any_Type);

   --  Digits, then a unit from Units (its factor), the whole of Text; False
   --  when Text is not that.
   procedure Amount
     (Text   : String;
      Is_Age : Boolean;
      Value  : out Long_Long_Integer;
      Valid  : out Boolean)
   is
      Last   : Natural := Text'First - 1;
      Number : Long_Long_Integer := 0;
      Factor : Long_Long_Integer;
   begin
      Value := 0;
      Valid := False;
      while Last < Text'Last and then Text (Last + 1) in '0' .. '9' loop
         Last := Last + 1;
         if Number > Long_Long_Integer'Last / 100 then
            return;
         end if;
         Number := Number * 10 + Character'Pos (Text (Last)) - Character'Pos ('0');
      end loop;
      if Last < Text'First then
         return;
      end if;
      declare
         Unit : constant String := Files.Text_Case.To_Lower_Ascii (Text (Last + 1 .. Text'Last));
      begin
         if Is_Age then
            if Unit = "h" then
               Factor := 3600;
            elsif Unit = "d" or else Unit = "" then
               Factor := 86_400;
            elsif Unit = "w" then
               Factor := 7 * 86_400;
            elsif Unit = "m" then
               Factor := 30 * 86_400;
            elsif Unit = "y" then
               Factor := 365 * 86_400;
            else
               return;
            end if;
         else
            if Unit = "" or else Unit = "b" then
               Factor := 1;
            elsif Unit in "k" | "kb" | "kib" then
               Factor := 1024;
            elsif Unit in "m" | "mb" | "mib" then
               Factor := 1024 ** 2;
            elsif Unit in "g" | "gb" | "gib" then
               Factor := 1024 ** 3;
            elsif Unit in "t" | "tb" | "tib" then
               Factor := 1024 ** 4;
            else
               return;
            end if;
         end if;
      end;
      if Number > Long_Long_Integer'Last / Factor then
         return;
      end if;
      Value := Number * Factor;
      Valid := True;
   end Amount;

   function Type_Named (Word : String) return Item_Type is
     (if Word in "folder" | "folders" | "dir" then Folder_Type
      elsif Word in "file" | "files" then File_Type
      elsif Word in "image" | "images" | "picture" | "pictures" | "photo" then Image_Type
      elsif Word in "audio" | "music" | "sound" then Audio_Type
      elsif Word in "video" | "videos" | "movie" then Video_Type
      elsif Word in "document" | "documents" | "doc" | "text" then Document_Type
      elsif Word in "archive" | "archives" then Archive_Type
      else Any_Type);

   --  Read Word into Result as a term; False when it is none.
   function Read_Term (Word : String; Result : in out Terms) return Boolean is
      Lower : constant String := Files.Text_Case.To_Lower_Ascii (Word);
      Colon : constant Natural := Ada.Strings.Fixed.Index (Lower, ":");
      Sign  : constant Natural := Ada.Strings.Fixed.Index (Lower, Ada.Strings.Maps.To_Set ("<>"));
   begin
      if Colon > Lower'First and then Lower (Lower'First .. Colon - 1) in "type" | "kind" then
         declare
            Wanted : constant Item_Type := Type_Named (Lower (Colon + 1 .. Lower'Last));
         begin
            if Wanted = Any_Type then
               return False;
            end if;
            Result.Of_Type := Wanted;
            return True;
         end;
      elsif Sign > Lower'First and then Sign < Lower'Last then
         declare
            Key    : constant String := Lower (Lower'First .. Sign - 1);
            Is_Age : constant Boolean := Key in "modified" | "date" | "changed";
            Value  : Long_Long_Integer;
            Valid  : Boolean;
         begin
            if not Is_Age and then Key /= "size" then
               return False;
            end if;
            Amount (Lower (Sign + 1 .. Lower'Last), Is_Age, Value, Valid);
            if not Valid then
               return False;
            end if;
            if Is_Age then
               if Lower (Sign) = '<' then
                  Result.Newer_Than := Value;
               else
                  Result.Older_Than := Value;
               end if;
            elsif Lower (Sign) = '<' then
               Result.Max_Size := Value;
            else
               Result.Min_Size := Value;
            end if;
            return True;
         end;
      end if;
      return False;
   end Read_Term;

   function Parse (Text : String) return Terms is
      Result : Terms;
      First  : Positive := Text'First;
   begin
      while First <= Text'Last loop
         if Text (First) = ' ' then
            First := First + 1;
         else
            declare
               Stop : Natural := Ada.Strings.Fixed.Index (Text (First .. Text'Last), " ");
            begin
               if Stop = 0 then
                  Stop := Text'Last + 1;
               end if;
               if not Read_Term (Text (First .. Stop - 1), Result) then
                  if Length (Result.Name) > 0 then
                     Append (Result.Name, ' ');
                  end if;
                  Append (Result.Name, Text (First .. Stop - 1));
               end if;
               First := Stop + 1;
            end;
         end if;
      end loop;
      return Result;
   end Parse;

   function Passes
     (Filter         : Terms;
      Kind           : Item_Type;
      Size_Known     : Boolean;
      Size           : Long_Long_Integer;
      Modified_Known : Boolean;
      Modified       : Ada.Calendar.Time;
      Now            : Ada.Calendar.Time)
      return Boolean
   is
   begin
      case Filter.Of_Type is
         when Any_Type =>
            null;
         when File_Type =>
            if Kind = Folder_Type then
               return False;
            end if;
         when others =>
            if Kind /= Filter.Of_Type then
               return False;
            end if;
      end case;
      if Filter.Min_Size >= 0 or else Filter.Max_Size >= 0 then
         --  A folder has no size of its own here.
         if not Size_Known or else Kind = Folder_Type
           or else (Filter.Min_Size >= 0 and then Size <= Filter.Min_Size)
           or else (Filter.Max_Size >= 0 and then Size >= Filter.Max_Size)
         then
            return False;
         end if;
      end if;
      if Filter.Newer_Than >= 0 or else Filter.Older_Than >= 0 then
         if not Modified_Known then
            return False;
         end if;
         declare
            Age : constant Long_Long_Integer := Long_Long_Integer (Files.Timing.Time_Since (Now, Modified));
         begin
            if (Filter.Newer_Than >= 0 and then Age >= Filter.Newer_Than)
              or else (Filter.Older_Than >= 0 and then Age <= Filter.Older_Than)
            then
               return False;
            end if;
         end;
      end if;
      return True;
   end Passes;

end Files.Filter_Terms;
