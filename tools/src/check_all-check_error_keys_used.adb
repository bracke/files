separate (Check_All)
   procedure Check_Error_Keys_Used is
      Catalog : constant String := Root & "/share/files.catalog";
      Content : constant String := To_String (Project_Tools.Text.Read_Text_File (Catalog));

      --  Error keys the catalog keeps although no source names them as a
      --  literal: none today. A key built at run time would be listed here
      --  with why.
      Exempt : constant String := "";

      --  Every src/ source's code, comments removed and strings kept: a key
      --  only mentioned in a comment is not used.
      Code : Unbounded_String;

      Keys        : Natural := 0;
      Line_First  : Natural := Content'First;
      Line_Last   : Natural;

      procedure Check_Line (Line : String) is
         Separator : Natural;
      begin
         if not Starts_With (Line, "en.error.") then
            return;
         end if;
         Separator := Ada.Strings.Fixed.Index (Line, " = ");
         if Separator = 0 then
            return;
         end if;
         declare
            Key : constant String := Line (Line'First + 3 .. Separator - 1);
         begin
            Keys := Keys + 1;
            if not Has_Line (Exempt, Key)
              and then Ada.Strings.Unbounded.Index (Code, """" & Key & """") = 0
            then
               Report
                 (Catalog & ": error key " & Key
                  & " is named by no source in src/; use it where that error is said, or remove it");
            end if;
         end;
      end Check_Line;
   begin
      for Item of Ada_Sources loop
         Append (Code, Code_Of (Project_Tools.Files.Read_Raw_File (To_String (Item))));
         Append (Code, ASCII.LF);
      end loop;
      while Line_First <= Content'Last loop
         Line_Last := Line_First;
         while Line_Last <= Content'Last and then Content (Line_Last) /= ASCII.LF loop
            Line_Last := Line_Last + 1;
         end loop;
         if Line_Last > Line_First then
            Check_Line (Content (Line_First .. Line_Last - 1));
         end if;
         Line_First := Line_Last + 1;
      end loop;
      --  A catalog read as empty, or a key spelling this no longer
      --  recognises, must not pass for every key used.
      if Keys < 50 then
         Report
           ("Check_Error_Keys_Used: found only" & Keys'Image & " en.error.* keys in " & Catalog
            & "; the check is broken");
      end if;
   end Check_Error_Keys_Used;
