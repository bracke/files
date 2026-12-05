separate (Check_All)
   procedure Check_Catalog_Unique_Keys is
      package String_Sets is new Ada.Containers.Indefinite_Hashed_Sets
        (Element_Type        => String,
         Hash                => Ada.Strings.Hash,
         Equivalent_Elements => "=");

      --  Every catalog: the default one and each share/locales one, where a
      --  key written twice is as silently shadowed.
      Locales : constant Project_Tools.Files.Path_List :=
        Project_Tools.Files.List_Tree (Root & "/share/locales", "*.catalog", Generated_Directories);

      procedure Check_Catalog (Catalog : String) is
         Content : constant String := To_String (Project_Tools.Text.Read_Text_File (Catalog));
         Seen    : String_Sets.Set;

         procedure Check_Line (Raw : String; Number : Positive) is
            Line   : constant String := Ada.Strings.Fixed.Trim (Raw, Ada.Strings.Both);
            Equals : constant Natural := Ada.Strings.Fixed.Index (Line, "=");
         begin
            if Line = "" or else Starts_With (Line, "#") then
               return;
            elsif Equals = 0 then
               return;
            end if;

            declare
               Key : constant String :=
                 Ada.Strings.Fixed.Trim (Line (Line'First .. Equals - 1), Ada.Strings.Both);
            begin
               if Seen.Contains (Key) then
                  Report (Catalog & ":" & Natural'Image (Number) & ": duplicate localization key: " & Key);
               end if;

               Seen.Include (Key);
            end;
         end Check_Line;
      begin
         For_Each_Line (Content, Check_Line'Access);
      end Check_Catalog;
   begin
      Check_Catalog (Root & "/share/files.catalog");
      --  Fewer than this and the locales folder is no longer found.
      if Locales'Length < 10 then
         Report ("Check_Catalog_Unique_Keys found" & Natural'Image (Locales'Length)
                 & " locale catalogs under share/locales; the scan is broken");
      end if;
      for Catalog of Locales loop
         Check_Catalog (To_String (Catalog));
      end loop;
   end Check_Catalog_Unique_Keys;
